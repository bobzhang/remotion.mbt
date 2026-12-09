// The soundtrack of an export: the `@ui.audio` elements of each frame are
// joined into segments (`@ui.calculate_asset_positions`), their files are
// decoded, mixed here and encoded as AAC.

///|
/// The sample rate of exported audio.
const SAMPLE_RATE : Int32 = 48000

///|
/// Decoded audio: two channels of samples from -1 to 1 at `SAMPLE_RATE`.
priv struct Pcm {
  left : FixedArray[Double]
  right : FixedArray[Double]
}

///|
/// The sample of `channel` at fractional position `at`, interpolated
/// linearly; silence outside the source.
fn sample_at(channel : FixedArray[Double], at : Double) -> Double {
  let i = at.floor()
  let n = channel.length()
  if i < 0.0 || i >= n.to_double() {
    return 0.0
  }
  let i = i.to_int()
  let next = if i + 1 < n { channel[i + 1] } else { 0.0 }
  let t = at - i.to_double()
  channel[i] * (1.0 - t) + next * t
}

///|
/// The number of samples in `frames` video frames.
fn samples_for(frames : Int32, fps : Double) -> Int32 {
  (frames.to_double() * SAMPLE_RATE.to_double() / fps).round().to_int()
}

///|
/// Mixes the segments of a render of `total_frames` frames. Speed changes
/// resample the source, so they change the pitch too.
fn mix(
  assets : Array[@ui.MediaAsset],
  sources : Map[String, Pcm],
  fps~ : Double,
  total_frames~ : Int32,
) -> Pcm {
  let length = samples_for(total_frames, fps)
  let left = FixedArray::make(length, 0.0)
  let right = FixedArray::make(length, 0.0)
  let rate = SAMPLE_RATE.to_double()
  for asset in assets {
    guard sources.get(asset.src) is Some(source) else { continue }
    let source_frames = source.left.length().to_double() * fps / rate
    let end = match asset.trim_after {
      Some(after) if after < source_frames => after
      _ => source_frames
    }
    let first = samples_for(asset.start_in_video, fps)
    let last = samples_for(asset.start_in_video + asset.duration, fps)
    for n in first..<@cmp.minimum(last, length) {
      // Composition frames since the segment started, and the source frame
      // they play.
      let elapsed = n.to_double() * fps / rate -
        asset.start_in_video.to_double()
      let mut position = asset.trim_left + elapsed * asset.playback_rate
      if position >= end {
        guard asset.loop_ && end > asset.trim_before else { break }
        let period = end - asset.trim_before
        let wrapped = position - asset.trim_before
        position = asset.trim_before +
          wrapped -
          period * (wrapped / period).floor()
      }
      let volume = match asset.volume {
        Constant(v) => v
        PerFrame(volumes) => {
          let i = elapsed.floor().to_int()
          volumes[@cmp.minimum(@cmp.maximum(i, 0), volumes.length() - 1)]
        }
      }
      let at = position * rate / fps
      left[n] += sample_at(source.left, at) * volume
      right[n] += sample_at(source.right, at) * volume
    }
  }
  { left, right, }
}

///|
#external
priv type DecodedAudio // AudioBuffer

///|
extern "js" fn decode_audio(
  data : Bytes,
  sample_rate : Int32,
) -> Promise[DecodedAudio] =
  #|async (data, sampleRate) => {
  #|  const context = new OfflineAudioContext(1, 1, sampleRate);
  #|  return await context.decodeAudioData(data.slice().buffer);
  #|}

///|
/// A channel of the decoded audio; mono audio has the same in both.
extern "js" fn DecodedAudio::channel(
  self : DecodedAudio,
  i : Int32,
) -> FixedArray[Double] =
  #|(buffer, i) => Array.from(buffer.getChannelData(Math.min(i, buffer.numberOfChannels - 1)))

///|
extern "js" fn is_aac_supported(
  sample_rate : Int32,
  bitrate : Int32,
) -> Promise[Bool] =
  #|async (sampleRate, bitrate) => typeof AudioEncoder !== 'undefined' &&
  #|  (await AudioEncoder.isConfigSupported({ codec: 'mp4a.40.2', sampleRate, numberOfChannels: 2, bitrate })).supported === true

///|
/// Encodes stereo audio as AAC-LC, a second at a time, calling `on_config`
/// with the `AudioSpecificConfig` and `on_packet` with each packet.
extern "js" fn encode_aac(
  left : FixedArray[Double],
  right : FixedArray[Double],
  sample_rate : Int32,
  bitrate : Int32,
  on_config : (Bytes) -> Unit,
  on_packet : (Bytes) -> Unit,
) -> Promise[Unit] =
  #|async (left, right, sampleRate, bitrate, onConfig, onPacket) => {
  #|  let failure = null;
  #|  const encoder = new AudioEncoder({
  #|    output: (chunk, meta) => {
  #|      const description = meta?.decoderConfig?.description;
  #|      if (description) {
  #|        onConfig(ArrayBuffer.isView(description)
  #|          ? new Uint8Array(description.buffer, description.byteOffset, description.byteLength).slice()
  #|          : new Uint8Array(description.slice(0)));
  #|      }
  #|      const data = new Uint8Array(chunk.byteLength);
  #|      chunk.copyTo(data);
  #|      onPacket(data);
  #|    },
  #|    error: (e) => { failure = e; },
  #|  });
  #|  try {
  #|    encoder.configure({ codec: 'mp4a.40.2', sampleRate, numberOfChannels: 2, bitrate });
  #|    const clamp = (x) => Math.max(-1, Math.min(1, x));
  #|    for (let start = 0; start < left.length; start += sampleRate) {
  #|      const n = Math.min(sampleRate, left.length - start);
  #|      const data = new Float32Array(n * 2);
  #|      for (let i = 0; i < n; i++) {
  #|        data[i] = clamp(left[start + i]);
  #|        data[n + i] = clamp(right[start + i]);
  #|      }
  #|      encoder.encode(new AudioData({
  #|        format: 'f32-planar', sampleRate, numberOfFrames: n, numberOfChannels: 2,
  #|        timestamp: Math.round(start * 1e6 / sampleRate), data,
  #|      }));
  #|      while (encoder.encodeQueueSize > 2) {
  #|        await new Promise((resolve) => encoder.addEventListener('dequeue', resolve, { once: true }));
  #|      }
  #|    }
  #|    await encoder.flush();
  #|  } finally {
  #|    if (encoder.state !== 'closed') encoder.close();
  #|  }
  #|  if (failure) throw failure;
  #|}

///|
/// How many samples the AAC encoder delays its input by: encodes a click,
/// decodes it and finds where it ended up.
extern "js" fn measure_aac_delay(
  sample_rate : Int32,
  bitrate : Int32,
) -> Promise[Int32] =
  #|async (sampleRate, bitrate) => {
  #|  const at = 4096, n = at + 8192;
  #|  const chunks = []; let config = null;
  #|  const encoder = new AudioEncoder({
  #|    output: (chunk, meta) => { if (meta?.decoderConfig) config = meta.decoderConfig; chunks.push(chunk); },
  #|    error: () => {},
  #|  });
  #|  encoder.configure({ codec: 'mp4a.40.2', sampleRate, numberOfChannels: 2, bitrate });
  #|  const data = new Float32Array(n * 2);
  #|  for (let i = at; i < at + 32; i++) { data[i] = 0.9; data[n + i] = 0.9; }
  #|  encoder.encode(new AudioData({ format: 'f32-planar', sampleRate, numberOfFrames: n, numberOfChannels: 2, timestamp: 0, data }));
  #|  await encoder.flush();
  #|  encoder.close();
  #|  const decoded = [];
  #|  const decoder = new AudioDecoder({
  #|    output: (audio) => {
  #|      const samples = new Float32Array(audio.numberOfFrames);
  #|      audio.copyTo(samples, { planeIndex: 0, format: 'f32-planar' });
  #|      decoded.push(samples);
  #|      audio.close();
  #|    },
  #|    error: () => {},
  #|  });
  #|  decoder.configure(config);
  #|  for (const chunk of chunks) decoder.decode(chunk);
  #|  await decoder.flush();
  #|  decoder.close();
  #|  // The middle of the click: where the energy is centred.
  #|  let position = 0, weight = 0, sum = 0;
  #|  for (const samples of decoded) {
  #|    for (const s of samples) { weight += s * s * position; sum += s * s; position++; }
  #|  }
  #|  return Math.max(0, Math.round(weight / sum - (at + 15.5)));
  #|}

///|
/// Fetches and decodes `src`. A video without sound is silent.
async fn load_audio(src : String, kind : @ui.MediaKind) -> Pcm {
  let response = fetch_or_raise(src, "to mix it into the video")
  let decoded = decode_audio(response.data(), SAMPLE_RATE).wait() catch {
    e => {
      if kind is Video {
        return { left: [], right: [], }
      }
      raise RenderError("Could not decode the audio \"\{src}\" (\{e}).")
    }
  }
  { left: decoded.channel(0), right: decoded.channel(1), }
}

///|
/// Mixes and encodes the audio of `frames` (the audio of each rendered
/// frame), or returns `None` if there is none.
async fn render_audio(
  frames : Array[Array[@ui.AudioAsset]],
  fps~ : Double,
  bitrate~ : Int32,
) -> @mp4.AacTrack? {
  let assets = @ui.calculate_asset_positions(frames)
  if assets.is_empty() {
    return None
  }
  guard is_aac_supported(SAMPLE_RATE, bitrate).wait() else {
    raise RenderError(
      "This browser cannot encode AAC audio; WebCodecs AAC encoding is needed. Pass muted=true to export without sound.",
    )
  }
  let sources : Map[String, Pcm] = Map([])
  for asset in assets {
    if !sources.contains(asset.src) {
      sources[asset.src] = load_audio(asset.src, asset.kind)
    }
  }
  let pcm = mix(assets, sources, fps~, total_frames=frames.length())
  let priming = measure_aac_delay(SAMPLE_RATE, bitrate).wait()
  let mut config = b""
  let packets = []
  encode_aac(pcm.left, pcm.right, SAMPLE_RATE, bitrate, c => config = c, p => {
    packets.push(p)
  }).wait() catch {
    e => raise RenderError("Encoding the audio failed: \{e}")
  }
  // The encoder may not delay its output by as much as measured.
  let available = packets.length() * 1024
  let priming = @cmp.minimum(priming, available)
  Some({
    config,
    sample_rate: SAMPLE_RATE,
    channels: 2,
    packets,
    priming,
    length: @cmp.minimum(pcm.left.length(), available - priming),
  })
}
