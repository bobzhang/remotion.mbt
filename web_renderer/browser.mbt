// Bindings to the canvas and WebCodecs APIs. The logic is in render.mbt.
// Every binding that can throw returns a promise, so that a JavaScript
// exception reaches MoonBit as an error raised by `wait()`.

///|
#external
priv type Canvas // OffscreenCanvas

///|
#external
priv type Encoder // VideoEncoder

///|
type Promise[X] = @js_async.Promise[X]

///|
extern "js" fn Canvas::new(width : Int32, height : Int32) -> Canvas =
  #|(w, h) => new OffscreenCanvas(w, h)

///|
/// Draws an SVG image over the whole canvas, on a black background.
/// A `data:` URL, unlike a `blob:` one, leaves the canvas readable when the
/// SVG contains HTML.
extern "js" fn Canvas::draw_svg(self : Canvas, svg : String) -> Promise[Unit] =
  #|async (canvas, svg) => {
  #|  const img = new Image();
  #|  img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
  #|  await img.decode();
  #|  const ctx = canvas.getContext('2d');
  #|  ctx.fillStyle = '#000';
  #|  ctx.fillRect(0, 0, canvas.width, canvas.height);
  #|  ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
  #|}

///|
extern "js" fn Canvas::to_png(self : Canvas) -> Promise[Bytes] =
  #|async (canvas) => new Uint8Array(await (await canvas.convertToBlob({ type: 'image/png' })).arrayBuffer())

///|
extern "js" fn is_config_supported(
  codec : String,
  width : Int32,
  height : Int32,
  bitrate : Int32,
  fps : Double,
) -> Promise[Bool] =
  #|async (codec, width, height, bitrate, framerate) => typeof VideoEncoder !== 'undefined' &&
  #|  (await VideoEncoder.isConfigSupported({ codec, width, height, bitrate, framerate })).supported === true

///|
/// Creates and configures an encoder whose chunks carry length-prefixed
/// NAL units (the format MP4 stores).
extern "js" fn Encoder::new(
  codec : String,
  width : Int32,
  height : Int32,
  bitrate : Int32,
  fps : Double,
  on_chunk : (Bytes, Bool) -> Unit,
  on_config : (Bytes) -> Unit,
  on_error : (String) -> Unit,
) -> Promise[Encoder] =
  #|async (codec, width, height, bitrate, framerate, onChunk, onConfig, onError) => {
  #|  const encoder = new VideoEncoder({
  #|    output: (chunk, meta) => {
  #|      const description = meta?.decoderConfig?.description;
  #|      if (description) {
  #|        onConfig(ArrayBuffer.isView(description)
  #|          ? new Uint8Array(description.buffer, description.byteOffset, description.byteLength).slice()
  #|          : new Uint8Array(description.slice(0)));
  #|      }
  #|      const data = new Uint8Array(chunk.byteLength);
  #|      chunk.copyTo(data);
  #|      onChunk(data, chunk.type === 'key');
  #|    },
  #|    error: (e) => onError(String(e)),
  #|  });
  #|  encoder.configure({ codec, width, height, bitrate, framerate, avc: { format: 'avc' } });
  #|  return encoder;
  #|}

///|
/// Encodes the canvas as the frame shown from `timestamp_us` for
/// `duration_us` microseconds.
extern "js" fn Encoder::encode(
  self : Encoder,
  canvas : Canvas,
  timestamp_us : Double,
  duration_us : Double,
  key_frame : Bool,
) -> Promise[Unit] =
  #|async (encoder, canvas, timestamp, duration, keyFrame) => {
  #|  const frame = new VideoFrame(canvas, { timestamp, duration });
  #|  try {
  #|    encoder.encode(frame, { keyFrame });
  #|  } finally {
  #|    frame.close();
  #|  }
  #|}

///|
/// Frames waiting to be encoded.
extern "js" fn Encoder::queue_size(self : Encoder) -> Int32 =
  #|(encoder) => encoder.encodeQueueSize

///|
/// Resolves when the encoder takes the next frame off its queue.
extern "js" fn Encoder::dequeued(self : Encoder) -> Promise[Unit] =
  #|(encoder) => new Promise((resolve) => encoder.addEventListener('dequeue', () => resolve(), { once: true }))

///|
extern "js" fn Encoder::flush(self : Encoder) -> Promise[Unit] =
  #|(encoder) => encoder.flush()

///|
extern "js" fn Encoder::close(self : Encoder) -> Unit =
  #|(encoder) => { if (encoder.state !== 'closed') encoder.close() }

///|
/// Lets the browser save `data` as a file.
extern "js" fn js_download(
  data : Bytes,
  filename : String,
  mime : String,
) -> Unit =
  #|(data, filename, type) => {
  #|  const url = URL.createObjectURL(new Blob([data], { type }));
  #|  const a = document.createElement('a');
  #|  a.href = url;
  #|  a.download = filename;
  #|  a.click();
  #|  setTimeout(() => URL.revokeObjectURL(url), 1000);
  #|}

///|
extern "js" fn js_object_url(data : Bytes, mime : String) -> String =
  #|(data, type) => URL.createObjectURL(new Blob([data], { type }))

///|
/// A fetched file.
#external
priv type Response

///|
extern "js" fn fetch_resource(url : String) -> Promise[Response] =
  #|async (url) => {
  #|  const res = await fetch(url);
  #|  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  #|  return { data: new Uint8Array(await res.arrayBuffer()), type: res.headers.get('content-type') ?? '' };
  #|}

///|
extern "js" fn Response::data(self : Response) -> Bytes =
  #|(res) => res.data

///|
extern "js" fn Response::content_type(self : Response) -> String =
  #|(res) => res.type
