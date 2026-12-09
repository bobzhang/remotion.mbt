// Rendering compositions to video files in the browser, like
// `@remotion/web-renderer`. Each frame is serialized to an SVG image
// (`@ui.render_to_svg`), drawn onto a canvas, encoded with WebCodecs and
// muxed into an MP4 by `@mp4`.

///|
/// Progress of `render_media_on_web`.
#derive(Debug)
pub(all) struct RenderProgress {
  /// Frames drawn and handed to the encoder.
  rendered_frames : Int32
  /// Frames the encoder has finished.
  encoded_frames : Int32
  /// Total frames to render.
  total_frames : Int32
  /// From 0 to 1.
  progress : Double
}

///|
/// Why rendering failed.
pub suberror RenderError {
  RenderError(String)
}

///|
pub impl Show for RenderError with fn output(self, logger) {
  let RenderError(message) = self
  logger.write_string(message)
}

///|
fn checked_range(
  frame_range : (Int32, Int32)?,
  duration_in_frames : Int32,
) -> (Int32, Int32) raise RenderError {
  let (first, last) = frame_range.unwrap_or((0, duration_in_frames - 1))
  guard 0 <= first && first <= last && last < duration_in_frames else {
    raise RenderError(
      "Frame range \{first}-\{last} is outside the composition (0-\{duration_in_frames - 1})",
    )
  }
  (first, last)
}

///|
fn scaled(size : Int32, scale : Double) -> Int32 raise RenderError {
  guard scale > 0.0 && scale.is_finite() else {
    raise RenderError("Scale must be positive, got \{scale}")
  }
  (size.to_double() * scale).round().to_int()
}

///|
/// Renders `composition` to an H.264 MP4 file.
///
/// - `frame_range`: first and last frame (inclusive); the whole composition
///   by default.
/// - `scale`: output size relative to the composition, e.g. 0.5 for half.
/// - `video_bitrate`: in bits per second; by default about 0.15 bits per
///   pixel per frame.
/// - `keyframe_interval_in_seconds`: how often a key frame starts, which
///   bounds how far a player decodes to seek.
/// - `muted`: leave out the audio.
/// - `audio_bitrate`: in bits per second.
/// - `on_progress`: called after every frame.
///
/// Frames are drawn by the browser from an SVG image of the frame. Images
/// it uses (`<img>`, SVG `<image>`, CSS `url(...)`) are fetched and
/// embedded, and so are the fonts loaded with `@fonts.load_font`; other web
/// fonts, plain `<video>` and `<canvas>` elements and iframes are missing
/// from the output. Clips made by `@ui.video` show the frame of the file at
/// that moment, and they and the `@ui.audio` elements are mixed into an
/// AAC track at 48 kHz.
pub async fn render_media_on_web(
  composition : @ui.Composition,
  frame_range? : (Int32, Int32),
  scale~ : Double = 1.0,
  video_bitrate? : Int32,
  keyframe_interval_in_seconds~ : Double = 5.0,
  muted~ : Bool = false,
  audio_bitrate~ : Int32 = 128000,
  on_progress~ : (RenderProgress) -> Unit = _ => (),
) -> Bytes {
  let cfg = composition.config
  let (first, last) = checked_range(frame_range, cfg.duration_in_frames)
  let width = scaled(cfg.width, scale)
  let height = scaled(cfg.height, scale)
  guard width % 2 == 0 && height % 2 == 0 else {
    raise RenderError(
      "H.264 needs an even width and height, got \{width}x\{height}",
    )
  }
  let fps = cfg.fps
  let codec = avc_codec_string(width~, height~, fps~)
  let bitrate = video_bitrate.unwrap_or(
    default_video_bitrate(width~, height~, fps~),
  )
  guard is_config_supported(codec, width, height, bitrate, fps).wait() else {
    raise RenderError(
      "This browser cannot encode \{codec} at \{width}x\{height}; WebCodecs H.264 encoding is needed",
    )
  }
  let total_frames = last - first + 1
  let samples : Array[@mp4.Sample] = []
  let mut avc_config : Bytes? = None
  let mut encoder_error : String? = None
  let mut rendered = 0
  let report = () => {
    on_progress({
      rendered_frames: rendered,
      encoded_frames: samples.length(),
      total_frames,
      progress: (rendered + samples.length()).to_double() /
      (2 * total_frames).to_double(),
    })
  }
  let encoder = Encoder::new(
    codec,
    width,
    height,
    bitrate,
    fps,
    (data, is_key) => samples.push({ data, is_key, }),
    description => avc_config = Some(description),
    message => encoder_error = Some(message),
  ).wait()
  defer encoder.close()
  let canvas = Canvas::new(width, height)
  let inliner = Inliner::new()
  let css = @fonts.registered_font_css()
  let audio_frames = []
  let videos = VideoFrames::new(fps)
  let keyframe_every = (keyframe_interval_in_seconds * fps)
    .round()
    .to_int()
    .max(1)
  for frame in first..<=last {
    if encoder_error is Some(e) {
      raise RenderError("Encoding failed: \{e}")
    }
    let node = composition.render_frame(frame)
    audio_frames.push(node.audio_assets(frame))
    canvas.draw_svg(frame_svg(videos.replace(node), cfg, inliner, css)).wait()
    let i = frame - first
    let start = (i.to_double() * 1.0e6 / fps).round()
    let end = ((i + 1).to_double() * 1.0e6 / fps).round()
    encoder.encode(canvas, start, end - start, i % keyframe_every == 0).wait()
    rendered += 1
    report()
    // Keep a few frames in flight, but not the whole video in memory.
    while encoder.queue_size() > 4 {
      encoder.dequeued().wait()
    }
  }
  encoder.flush().wait()
  if encoder_error is Some(e) {
    raise RenderError("Encoding failed: \{e}")
  }
  report()
  guard avc_config is Some(avc_config) else {
    raise RenderError("The encoder produced no decoder configuration")
  }
  let audio = if muted {
    None
  } else {
    render_audio(audio_frames, fps~, bitrate=audio_bitrate)
  }
  @mp4.mux_h264(avc_config~, width~, height~, fps~, audio?, samples)
}

///|
/// Renders one frame to a PNG image.
pub async fn render_still_on_web(
  composition : @ui.Composition,
  frame~ : Int32,
  scale~ : Double = 1.0,
) -> Bytes {
  let cfg = composition.config
  let (frame, _) = checked_range(Some((frame, frame)), cfg.duration_in_frames)
  let canvas = Canvas::new(scaled(cfg.width, scale), scaled(cfg.height, scale))
  let svg = frame_svg(
    VideoFrames::new(cfg.fps).replace(composition.render_frame(frame)),
    cfg,
    Inliner::new(),
    @fonts.registered_font_css(),
  )
  canvas.draw_svg(svg).wait()
  canvas.to_png().wait()
}

///|
/// Offers `data` to the user as a file download.
pub fn download(data : Bytes, filename~ : String, mime~ : String) -> Unit {
  js_download(data, filename, mime)
}

///|
/// A `blob:` URL for `data`, to show it in a `<video>` or `<img>`, or link
/// to it.
pub fn object_url(data : Bytes, mime~ : String) -> String {
  js_object_url(data, mime)
}
