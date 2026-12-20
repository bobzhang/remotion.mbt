// Video clips in exported frames. An SVG image cannot show a `<video>`, so
// each one made by `@ui.video` is swapped for an `<img>` of the clip's frame
// at that moment, decoded by a hidden video element.

///|
#external
priv type VideoSource // a hidden <video>, a canvas and the last frame

///|
/// Loads `src` far enough to show its first frame.
extern "js" fn VideoSource::load(src : String) -> Promise[VideoSource] =
  #|async (src) => {
  #|  const video = document.createElement('video');
  #|  video.crossOrigin = 'anonymous';
  #|  video.muted = true;
  #|  video.playsInline = true;
  #|  video.preload = 'auto';
  #|  await new Promise((resolve, reject) => {
  #|    video.onloadeddata = resolve;
  #|    video.onerror = () => reject(new Error(video.error?.message || 'the browser could not load it'));
  #|    video.src = src;
  #|  });
  #|  return { video, canvas: new OffscreenCanvas(video.videoWidth, video.videoHeight), time: -1, url: '' };
  #|}

///|
extern "js" fn VideoSource::duration(self : VideoSource) -> Double =
  #|(source) => source.video.duration

///|
/// The frame shown at `time` seconds, as a JPEG `data:` URL.
extern "js" fn VideoSource::frame_at(
  self : VideoSource,
  time : Double,
) -> Promise[String] =
  #|async (source, time) => {
  #|  if (source.time === time) return source.url;
  #|  const video = source.video;
  #|  // A hair later than asked, so that a frame starting exactly at `time`
  #|  // is not missed by rounding.
  #|  const target = Math.max(0, Math.min(time + 1e-4, video.duration - 1e-3));
  #|  if (video.currentTime !== target) {
  #|    await new Promise((resolve, reject) => {
  #|      video.onseeked = resolve;
  #|      video.onerror = () => reject(new Error(video.error?.message || 'decoding failed'));
  #|      video.currentTime = target;
  #|    });
  #|  }
  #|  source.canvas.getContext('2d').drawImage(video, 0, 0);
  #|  const blob = await source.canvas.convertToBlob({ type: 'image/jpeg', quality: 0.92 });
  #|  source.url = await new Promise((resolve, reject) => {
  #|    const reader = new FileReader();
  #|    reader.onload = () => resolve(reader.result);
  #|    reader.onerror = () => reject(reader.error);
  #|    reader.readAsDataURL(blob);
  #|  });
  #|  source.time = time;
  #|  return source.url;
  #|}

///|
/// The attributes of a `<video>` that an `<img>` keeps.
fn kept_attribute(name : String) -> Bool {
  !(name.has_prefix("data-") ||
  [
    "src", "preload", "muted", "playsinline", "loop", "autoplay", "controls", "poster",
  ].contains(name))
}

///|
/// The `<img>` that stands in for `video` showing `url`. It fits the
/// picture into its box like a `<video>` does, unless styled otherwise.
fn video_to_img(video : @ui.Element, url : String) -> @ui.Node {
  let fit = if video.style.iter().any(s => s.0 == "object-fit") {
    []
  } else {
    [("object-fit", "contain")]
  }
  @ui.h(
    "img",
    attrs=[("src", url), ..video.attrs.filter(a => kept_attribute(a.0))],
    style=[..fit, ..video.style],
  )
}

///|
/// Decodes the clips of an export, each loaded once.
priv struct VideoFrames {
  fps : Double
  sources : Map[String, VideoSource]
}

///|
fn VideoFrames::VideoFrames(fps : Double) -> VideoFrames {
  { fps, sources: Map([]), }
}

///|
async fn VideoFrames::source(self : VideoFrames, src : String) -> VideoSource {
  match self.sources.get(src) {
    Some(source) => source
    None => {
      let source = VideoSource::load(src).wait() catch {
        e => raise RenderError("Could not load the video \"\{src}\" (\{e}).")
      }
      self.sources[src] = source
      source
    }
  }
}

///|
/// `node` with every `@ui.video` replaced by an image of its current frame.
async fn VideoFrames::replace(self : VideoFrames, node : @ui.Node) -> @ui.Node {
  match node {
    Element(e) =>
      match @ui.media_settings(e) {
        Some(settings) if settings.kind is Video => {
          let source = self.source(settings.src)
          let duration = source.duration()
          // Past the end of a clip that does not loop, its last frame stays.
          let time = settings
            .source_time(self.fps, duration~)
            .unwrap_or(duration)
          let url = source.frame_at(time).wait() catch {
              e =>
                raise RenderError(
                  "Could not decode the video \"\{settings.src}\" at \{time} s (\{e}).",
                )
            }
          video_to_img(e, url)
        }
        _ => {
          let children = []
          for child in e.children {
            children.push(self.replace(child))
          }
          Element({ ..e, children, })
        }
      }
    Fragment(nodes) => {
      let children = []
      for child in nodes {
        children.push(self.replace(child))
      }
      Fragment(children)
    }
    Text(_) | Empty => node
  }
}
