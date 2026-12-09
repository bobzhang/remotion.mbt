// A small MP4 (ISO base media file format) muxer for an H.264 video track
// and an optional AAC audio track.
//
// The browser's `VideoEncoder` and `AudioEncoder` produce the compressed
// frames; this package wraps them in a playable, "fast start" file (the index
// comes before the data, so players can start before the download ends), with
// the tracks interleaved a second at a time.

///|
/// One compressed video frame, in decode order.
pub(all) struct Sample {
  data : Bytes
  /// Whether the frame can be decoded on its own (an IDR frame).
  is_key : Bool
}

///|
/// An AAC-LC audio track: packets of 1024 samples each, in order.
pub(all) struct AacTrack {
  /// The `AudioSpecificConfig` (the `description` of the encoder's decoder
  /// config).
  config : Bytes
  sample_rate : Int32
  channels : Int32
  packets : Array[Bytes]
  /// Samples of encoder delay at the start, which players skip.
  priming : Int32
  /// Samples to play after the priming; the rest of the last packet is
  /// padding.
  length : Int32
}

///|
/// Why muxing failed.
pub suberror Mp4Error {
  Mp4Error(String)
}

///|
pub impl Show for Mp4Error with fn output(self, logger) {
  let Mp4Error(message) = self
  logger.write_string(message)
}

///|
/// A box: a four-character type, its own fields and its child boxes.
priv struct Box {
  kind : String
  fields : Bytes
  children : Array[Box]
}

///|
fn Box::size(self : Box) -> Int64 {
  let mut size = 8L + self.fields.length().to_int64()
  for child in self.children {
    size += child.size()
  }
  size
}

///|
fn Box::write(self : Box, out : Buffer) -> Unit {
  out.write_uint_be(self.size().to_uint())
  out.write_string_utf8(self.kind)
  out.write_bytesview(self.fields)
  for child in self.children {
    child.write(out)
  }
}

///|
fn box_(kind : String, children : Array[Box]) -> Box {
  { kind, fields: b"", children, }
}

///|
fn leaf(kind : String, fields : (Buffer) -> Unit) -> Box {
  let out = Buffer()
  fields(out)
  { kind, fields: out.to_bytes(), children: [], }
}

///|
/// A "full box": a box whose fields start with a version and flags.
fn full(
  kind : String,
  version~ : Int32 = 0,
  flags~ : Int32 = 0,
  fields : (Buffer) -> Unit,
) -> Box {
  leaf(kind, out => {
    out.write_int_be((version << 24) | flags)
    fields(out)
  })
}

///|
fn zeros(out : Buffer, n : Int32) -> Unit {
  for _ in 0..<n {
    out.write_byte(0)
  }
}

///|
/// The identity transform, in 16.16 and 2.30 fixed point.
fn identity_matrix(out : Buffer) -> Unit {
  for v in [0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000] {
    out.write_int_be(v)
  }
}

///|
/// Run-length encodes the sample durations (the `stts` table).
fn time_to_sample(durations : Array[Int32]) -> Array[(Int32, Int32)] {
  let runs : Array[(Int32, Int32)] = []
  for d in durations {
    match runs.last() {
      Some((count, delta)) if delta == d =>
        runs[runs.length() - 1] = (count + 1, d)
      _ => runs.push((1, d))
    }
  }
  runs
}

///|
/// A track as the index describes it.
priv struct Track {
  handler : String
  name : String
  timescale : Int32
  /// The `tkhd` width and height in 16.16 fixed point, and volume in 8.8.
  width : Int32
  height : Int32
  volume : Int32
  media_header : Box
  sample_entry : Box
  data : Array[Bytes]
  durations : Array[Int32]
  /// 1-based sync samples, or `None` if every sample is one.
  keys : Array[Int32]?
  /// An edit that starts playback `media_time` ticks into the media and
  /// lasts `length` ticks.
  edit : (Int32, Int32)?
  /// The samples of each chunk: (second, first sample, count).
  chunks : Array[(Int32, Int32, Int32)]
}

///|
fn Track::media_duration(self : Track) -> Int64 {
  let mut total = 0L
  for d in self.durations {
    total += d.to_int64()
  }
  total
}

///|
/// The length of the track in the movie's milliseconds.
fn Track::duration_ms(self : Track) -> Int32 {
  let ticks = match self.edit {
    Some((_, length)) => length.to_int64()
    None => self.media_duration()
  }
  ((ticks * 1000L + self.timescale.to_int64() / 2L) / self.timescale.to_int64()).to_int()
}

///|
/// Groups the samples into one chunk per second of decode time.
fn chunk_by_second(
  timescale : Int32,
  durations : Array[Int32],
) -> Array[(Int32, Int32, Int32)] {
  let chunks : Array[(Int32, Int32, Int32)] = []
  let mut time = 0L
  for i, d in durations {
    let second = (time / timescale.to_int64()).to_int()
    match chunks.last() {
      Some((s, first, count)) if s == second =>
        chunks[chunks.length() - 1] = (s, first, count + 1)
      _ => chunks.push((second, i, 1))
    }
    time += d.to_int64()
  }
  chunks
}

///|
fn int_table(kind : String, rows : Array[Array[Int32]]) -> Box {
  full(kind, out => {
    out.write_int_be(rows.length())
    for row in rows {
      for v in row {
        out.write_int_be(v)
      }
    }
  })
}

///|
fn sample_table(track : Track, offsets : Array[Int64], large : Bool) -> Box {
  let tables = [
    {
      kind: "stsd",
      fields: b"\x00\x00\x00\x00\x00\x00\x00\x01",
      children: [track.sample_entry],
    },
    int_table(
      "stts",
      time_to_sample(track.durations).map(run => [run.0, run.1]),
    ),
  ]
  if track.keys is Some(keys) {
    tables.push(int_table("stss", keys.map(k => [k])))
  }
  let stsc : Array[Array[Int32]] = []
  for i, chunk in track.chunks {
    let (_, _, count) = chunk
    match stsc.last() {
      Some(row) if row[1] == count => ()
      _ => stsc.push([i + 1, count, 1])
    }
  }
  tables.push(int_table("stsc", stsc))
  tables.push(
    full("stsz", out => {
      out.write_int_be(0)
      out.write_int_be(track.data.length())
      for d in track.data {
        out.write_int_be(d.length())
      }
    }),
  )
  if large {
    tables.push(
      full("co64", out => {
        out.write_int_be(offsets.length())
        for o in offsets {
          out.write_int64_be(o)
        }
      }),
    )
  } else {
    tables.push(int_table("stco", offsets.map(o => [o.to_int()])))
  }
  box_("stbl", tables)
}

///|
fn track_box(
  track : Track,
  id : Int32,
  offsets : Array[Int64],
  large : Bool,
) -> Box {
  let duration_ms = track.duration_ms()
  let parts = [
    full("tkhd", flags=3, out => {
      zeros(out, 8)
      out.write_int_be(id)
      zeros(out, 4)
      out.write_int_be(duration_ms)
      zeros(out, 8)
      zeros(out, 4) // layer, alternate group
      out.write_uint16_be(track.volume.to_uint16())
      zeros(out, 2)
      identity_matrix(out)
      out.write_int_be(track.width)
      out.write_int_be(track.height)
    }),
  ]
  if track.edit is Some((media_time, _)) {
    parts.push(
      box_("edts", [
        full("elst", out => {
          out.write_int_be(1)
          out.write_int_be(duration_ms)
          out.write_int_be(media_time)
          out.write_int_be(0x10000) // rate 1.0
        }),
      ]),
    )
  }
  parts.push(
    box_("mdia", [
      full("mdhd", out => {
        zeros(out, 8)
        out.write_int_be(track.timescale)
        out.write_int_be(track.media_duration().to_int())
        out.write_uint16_be(0x55C4) // language "und"
        zeros(out, 2)
      }),
      full("hdlr", out => {
        zeros(out, 4)
        out.write_string_utf8(track.handler)
        zeros(out, 12)
        out.write_string_utf8(track.name)
        out.write_byte(0)
      }),
      box_("minf", [
        track.media_header,
        box_("dinf", [
          full("dref", out => {
            out.write_int_be(1)
            full("url ", flags=1, _ => ()).write(out)
          }),
        ]),
        sample_table(track, offsets, large),
      ]),
    ]),
  )
  box_("trak", parts)
}

///|
fn movie(
  tracks : Array[Track],
  offsets : Array[Array[Int64]],
  large : Bool,
) -> Box {
  let mut duration_ms = 0
  for t in tracks {
    duration_ms = if t.duration_ms() > duration_ms {
      t.duration_ms()
    } else {
      duration_ms
    }
  }
  let children = [
    full("mvhd", out => {
      zeros(out, 8) // creation and modification time
      out.write_int_be(1000)
      out.write_int_be(duration_ms)
      out.write_int_be(0x10000) // rate 1.0
      out.write_uint16_be(0x100) // volume 1.0
      zeros(out, 10)
      identity_matrix(out)
      zeros(out, 24)
      out.write_int_be(tracks.length() + 1) // next track id
    }),
  ]
  for i, t in tracks {
    children.push(track_box(t, i + 1, offsets[i], large))
  }
  box_("moov", children)
}

///|
/// The time scale (ticks per second) for `fps`: one where every frame lasts
/// a whole number of ticks, e.g. 30000 for 30 fps (1000 ticks a frame) and
/// for NTSC's 30000/1001 fps (1001 ticks a frame).
fn timescale_for(fps : Double) -> Int32 {
  for ticks_per_frame in [1000, 1001] {
    let scale = fps * ticks_per_frame.to_double()
    if (scale - scale.round()).abs() < 1.0e-6 && scale < 2147483647.0 {
      return scale.round().to_int()
    }
  }
  90000
}

///|
fn video_track(
  avc_config : Bytes,
  width : Int32,
  height : Int32,
  fps : Double,
  samples : Array[Sample],
) -> Track {
  let timescale = timescale_for(fps)
  // Rounding the start of each frame keeps the total exact for any fps.
  let durations = Array::makei(samples.length(), i => {
    let start = (i.to_double() * timescale.to_double() / fps).round()
    let end = ((i + 1).to_double() * timescale.to_double() / fps).round()
    (end - start).to_int()
  })
  let keys = []
  for i, s in samples {
    if s.is_key {
      keys.push(i + 1)
    }
  }
  let avc1 = {
    kind: "avc1",
    fields: {
      let out = Buffer()
      zeros(out, 6)
      out.write_uint16_be(1) // data reference index
      zeros(out, 16)
      out.write_uint16_be(width.to_uint16())
      out.write_uint16_be(height.to_uint16())
      out.write_int_be(0x480000) // 72 dpi
      out.write_int_be(0x480000)
      out.write_int_be(0)
      out.write_uint16_be(1) // frames per sample
      zeros(out, 32) // compressor name
      out.write_uint16_be(0x18) // depth
      out.write_int16_be(-1)
      out.to_bytes()
    },
    children: [leaf("avcC", out => out.write_bytesview(avc_config))],
  }
  {
    handler: "vide",
    name: "VideoHandler",
    timescale,
    width: width << 16,
    height: height << 16,
    volume: 0,
    media_header: full("vmhd", flags=1, out => zeros(out, 8)),
    sample_entry: avc1,
    data: samples.map(s => s.data),
    durations,
    // Without `stss` every sample counts as a sync sample.
    keys: if keys.length() < samples.length() {
      Some(keys)
    } else {
      None
    },
    edit: None,
    chunks: chunk_by_second(timescale, durations),
  }
}

///|
/// An MPEG-4 descriptor: a tag, its size and its contents.
fn descriptor(out : Buffer, tag : Int32, contents : (Buffer) -> Unit) -> Unit {
  let inner = Buffer()
  contents(inner)
  let bytes = inner.to_bytes()
  out.write_byte(tag.to_byte())
  // Sizes use 7 bits a byte, high bit set on all but the last.
  let n = bytes.length()
  for shift in [21, 14, 7] {
    out.write_byte((((n >> shift) & 0x7F) | 0x80).to_byte())
  }
  out.write_byte((n & 0x7F).to_byte())
  out.write_bytesview(bytes)
}

///|
fn audio_track(audio : AacTrack) -> Track raise Mp4Error {
  guard audio.sample_rate > 0 && audio.sample_rate < 65536 else {
    raise Mp4Error("Invalid sample rate \{audio.sample_rate}")
  }
  guard audio.channels > 0 && audio.packets.length() > 0 else {
    raise Mp4Error("No audio to mux")
  }
  let total = audio.packets.length() * 1024
  guard audio.priming >= 0 &&
    audio.length >= 0 &&
    audio.priming + audio.length <= total else {
    raise Mp4Error(
      "The audio has \{total} samples, fewer than its priming (\{audio.priming}) and length (\{audio.length})",
    )
  }
  let mut bytes = 0L
  let mut largest = 0
  for p in audio.packets {
    bytes += p.length().to_int64()
    largest = if p.length() > largest { p.length() } else { largest }
  }
  let bitrate = (bytes * 8L * audio.sample_rate.to_int64() / total.to_int64()).to_int()
  let esds = full("esds", out => {
    descriptor(out, 3, es => {
      es.write_uint16_be(1) // ES id
      es.write_byte(0)
      descriptor(es, 4, dc => {
        dc.write_byte(0x40) // MPEG-4 audio
        dc.write_byte(0x15) // audio stream
        dc.write_byte((largest >> 16).to_byte())
        dc.write_uint16_be((largest & 0xFFFF).to_uint16())
        dc.write_int_be(bitrate) // max
        dc.write_int_be(bitrate) // average
        descriptor(dc, 5, info => info.write_bytesview(audio.config))
      })
      descriptor(es, 6, sl => sl.write_byte(2))
    })
  })
  let mp4a = {
    kind: "mp4a",
    fields: {
      let out = Buffer()
      zeros(out, 6)
      out.write_uint16_be(1) // data reference index
      zeros(out, 8)
      out.write_uint16_be(audio.channels.to_uint16())
      out.write_uint16_be(16) // sample size
      zeros(out, 4)
      out.write_int_be(audio.sample_rate << 16)
      out.to_bytes()
    },
    children: [esds],
  }
  let durations = Array::make(audio.packets.length(), 1024)
  {
    handler: "soun",
    name: "SoundHandler",
    timescale: audio.sample_rate,
    width: 0,
    height: 0,
    volume: 0x100,
    media_header: full("smhd", out => zeros(out, 4)),
    sample_entry: mp4a,
    data: audio.packets,
    durations,
    keys: None,
    edit: Some((audio.priming, audio.length)),
    chunks: chunk_by_second(audio.sample_rate, durations),
  }
}

///|
/// Muxes H.264 frames, and optionally AAC audio, into an MP4 file.
///
/// `avc_config` is the `AVCDecoderConfigurationRecord` (the `description`
/// of the encoder's decoder config, with `avc: { format: "avc" }`), and each
/// sample holds length-prefixed NAL units. Samples are in decode order and
/// must not be reordered (no B-frames), which is what browser encoders
/// produce.
pub fn mux_h264(
  avc_config~ : Bytes,
  width~ : Int32,
  height~ : Int32,
  fps~ : Double,
  audio? : AacTrack,
  samples : Array[Sample],
) -> Bytes raise Mp4Error {
  guard width > 0 && height > 0 && width < 65536 && height < 65536 else {
    raise Mp4Error("Invalid dimensions \{width}x\{height}")
  }
  guard fps > 0.0 && fps.is_finite() else {
    raise Mp4Error("Invalid fps \{fps}")
  }
  guard samples.length() > 0 else { raise Mp4Error("No samples to mux") }
  guard samples[0].is_key else {
    raise Mp4Error("The first sample must be a key frame")
  }
  let tracks = [video_track(avc_config, width, height, fps, samples)]
  if audio is Some(audio) {
    tracks.push(audio_track(audio))
  }
  let ftyp = leaf("ftyp", out => {
    out.write_string_utf8("isom")
    out.write_int_be(0x200)
    for brand in ["isom", "iso2", "avc1", "mp41"] {
      out.write_string_utf8(brand)
    }
  })
  // The chunks in file order: by second, then by track.
  let order : Array[(Int32, Int32, Int32)] = [] // (second, track, chunk)
  for t, track in tracks {
    for c, chunk in track.chunks {
      order.push((chunk.0, t, c))
    }
  }
  order.sort()
  let chunk_size = (t : Int32, c : Int32) => {
    let (_, first, count) = tracks[t].chunks[c]
    let mut size = 0L
    for i in first..<(first + count) {
      size += tracks[t].data[i].length().to_int64()
    }
    size
  }
  let mut data_size = 0L
  for entry in order {
    data_size += chunk_size(entry.1, entry.2)
  }
  let large = data_size + 8L > 0xFFFFFFFFL
  let mdat_header = if large { 16L } else { 8L }
  let offsets_from = (start : Int64) => {
    let offsets = tracks.map(t => Array::make(t.chunks.length(), 0L))
    let mut at = start
    for entry in order {
      let (_, t, c) = entry
      offsets[t][c] = at
      at += chunk_size(t, c)
    }
    offsets
  }
  // The index has the same size whatever offsets it holds.
  let start = ftyp.size() +
    movie(tracks, offsets_from(0L), large).size() +
    mdat_header
  let moov = movie(tracks, offsets_from(start), large)
  let out = Buffer(capacity=(start + data_size).to_int())
  ftyp.write(out)
  moov.write(out)
  if large {
    out.write_int_be(1)
    out.write_string_utf8("mdat")
    out.write_int64_be(data_size + 16L)
  } else {
    out.write_uint_be((data_size + 8L).to_uint())
    out.write_string_utf8("mdat")
  }
  for entry in order {
    let (_, t, c) = entry
    let (_, first, count) = tracks[t].chunks[c]
    for i in first..<(first + count) {
      out.write_bytesview(tracks[t].data[i])
    }
  }
  out.to_bytes()
}
