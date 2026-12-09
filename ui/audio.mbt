// `<Audio>`, `<Video>` and the audio "render assets" of Remotion's renderer:
// every frame reports which audio plays, from where and how loud, and
// `calculate_asset_positions` joins those reports into segments to mix.

///|
/// Whether a render asset comes from `audio` or from the sound of `video`.
#derive(Debug, Eq)
pub(all) enum MediaKind {
  Audio
  Video
}

///|
/// One audio playing during one frame (Remotion's `TRenderAsset`).
#derive(Debug, Eq)
pub(all) struct AudioAsset {
  /// Stable for the same `audio` call across frames, so that consecutive
  /// frames join into one segment.
  id : String
  kind : MediaKind
  src : String
  /// Composition frame.
  frame : Int32
  /// Where in the source this frame starts, in composition frames.
  media_frame : Double
  volume : Double
  /// Source frames per composition frame.
  playback_rate : Double
  /// The part of the source to play, in frames: from `trim_before` to
  /// `trim_after` (or the end of the file).
  trim_before : Double
  trim_after : Double?
  /// Whether the source repeats when it reaches `trim_after` or its end.
  loop_ : Bool
}

///|
const MEDIA_ID : String = "data-remotion-media"

///|
fn attr_num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
/// The `<audio>` or `<video>` element shared by `audio` and `video`, or
/// `Empty` when it is not playing.
fn media_element(
  ctx : Ctx,
  tag : String,
  src : String,
  volume : Double,
  volume_at : ((Double) -> Double raise)?,
  playback_rate : Double,
  trim_before : Double,
  trim_after : Double?,
  loop_ : Bool,
  muted : Bool,
  style : Array[(String, String)],
  attrs : Array[(String, String)],
) -> Node raise {
  guard src != "" else { raise @core.TypeError("No src passed") }
  guard playback_rate > 0.0 && playback_rate.is_finite() else {
    raise @core.TypeError(
      "playbackRate must be a positive finite number, but got \{playback_rate}",
    )
  }
  guard trim_before >= 0.0 && trim_before.is_finite() else {
    raise @core.TypeError(
      "trimBefore must be a non-negative number, but got \{trim_before}",
    )
  }
  if trim_after is Some(after) {
    guard after.is_finite() && after > trim_before else {
      raise @core.TypeError(
        "trimAfter must be greater than trimBefore, but got trimAfter=\{after} and trimBefore=\{trim_before}",
      )
    }
  }
  let frame = ctx.current_frame()
  let position = trim_before + frame * playback_rate
  // Remotion ends the media's sequence at trimAfter; looping media starts
  // over instead.
  if !loop_ && trim_after is Some(after) && position >= after {
    return Empty
  }
  if frame < 0.0 {
    return Empty
  }
  let volume = match volume_at {
    None => volume
    Some(f) => {
      let v = f(frame)
      guard !v.is_nan() else {
        raise @core.TypeError(
          "You passed in a function to the volume prop but it returned NaN for frame \{frame}.",
        )
      }
      guard v.is_finite() else {
        raise @core.TypeError(
          "You passed in a function to the volume prop but it returned a non-finite number for frame \{frame}.",
        )
      }
      v
    }
  }
  let volume = if volume > 0.0 { volume } else { 0.0 }
  let (sequence_rate, id) = match ctx.pos.sequence {
    None => (1.0, "\{tag}-\{src}")
    Some(s) =>
      (
        s.playback_rate,
        "\{tag}-\{src}-\{attr_num(s.relative_from)}-\{attr_num(s.cumulated_from)}-\{attr_num(s.duration_in_frames)}",
      )
  }
  let all = [
    ("src", src),
    ("preload", "auto"),
    (MEDIA_ID, id),
    ("data-media-frame", attr_num(position)),
    ("data-volume", attr_num(volume)),
    ("data-playback-rate", attr_num(playback_rate * sequence_rate)),
    ("data-trim-before", attr_num(trim_before)),
  ]
  if trim_after is Some(after) {
    all.push(("data-trim-after", attr_num(after)))
  }
  if loop_ {
    all.push(("data-loop", ""))
  }
  if muted {
    all.push(("muted", ""))
  }
  h(tag, attrs=[..all, ..attrs], style~)
}

///|
/// `<Audio>`: plays `src` from the current sequence's start.
///
/// - `volume`: from 0 (silent) up; or `volume_at`, a function of the frame
///   since the audio started, for fades.
/// - `trim_before` / `trim_after`: the part of the file to play, in frames
///   of the composition's frame rate.
/// - `playback_rate`: speed; combines with the sequences' rates.
/// - `loop_`: start over when the (trimmed) file ends.
/// - `muted`: render nothing.
///
/// The `Player` plays it in sync, and `@web_renderer` mixes it into the
/// exported video.
pub fn audio(
  ctx : Ctx,
  src : String,
  volume~ : Double = 1.0,
  volume_at? : (Double) -> Double raise,
  playback_rate~ : Double = 1.0,
  trim_before~ : Double = 0.0,
  trim_after? : Double,
  loop_~ : Bool = false,
  muted~ : Bool = false,
) -> Node raise {
  let node = media_element(
    ctx,
    "audio",
    src,
    volume,
    volume_at,
    playback_rate,
    trim_before,
    trim_after,
    loop_,
    false,
    [],
    [],
  )
  if muted {
    Empty
  } else {
    node
  }
}

///|
/// `<Video>`: shows and plays the video `src` from the current sequence's
/// start. It takes the options of `audio` (`muted` silences it but keeps
/// the picture), plus `style` and `attrs` for the `<video>` element, which
/// fits the picture into its box like `object-fit: contain` unless styled
/// otherwise. Once a clip that does not loop has ended, its last frame
/// stays.
///
/// The `Player` plays it in sync. `@web_renderer` draws the matching frame
/// of the file into each exported frame and mixes its sound in.
pub fn video(
  ctx : Ctx,
  src : String,
  volume~ : Double = 1.0,
  volume_at? : (Double) -> Double raise,
  playback_rate~ : Double = 1.0,
  trim_before~ : Double = 0.0,
  trim_after? : Double,
  loop_~ : Bool = false,
  muted~ : Bool = false,
  style~ : Array[(String, String)] = [],
  attrs~ : Array[(String, String)] = [],
) -> Node raise {
  media_element(
    ctx,
    "video",
    src,
    volume,
    volume_at,
    playback_rate,
    trim_before,
    trim_after,
    loop_,
    muted,
    style,
    [("playsinline", ""), ..attrs],
  )
}

///|
fn attr(e : Element, name : String) -> String? {
  match e.attrs.search_by(a => a.0 == name) {
    Some(i) => Some(e.attrs[i].1)
    None => None
  }
}

///|
fn attr_double(e : Element, name : String, default : Double) -> Double {
  match attr(e, name) {
    Some(s) => @core.js_number_of_string(s)
    None => default
  }
}

///|
/// Reads the settings of an `<audio>` or `<video>` made by `audio` or
/// `video`.
pub fn media_settings(e : Element) -> MediaSettings? {
  let kind = match e.tag {
    "audio" => Audio
    "video" => Video
    _ => return None
  }
  guard attr(e, MEDIA_ID) is Some(id) else { return None }
  Some({
    id,
    kind,
    src: attr(e, "src").unwrap_or(""),
    media_frame: attr_double(e, "data-media-frame", 0.0),
    volume: attr_double(e, "data-volume", 1.0),
    playback_rate: attr_double(e, "data-playback-rate", 1.0),
    trim_before: attr_double(e, "data-trim-before", 0.0),
    trim_after: match attr(e, "data-trim-after") {
      Some(s) => Some(@core.js_number_of_string(s))
      None => None
    },
    loop_: attr(e, "data-loop") is Some(_),
    muted: attr(e, "muted") is Some(_),
  })
}

///|
/// What an element made by `audio` or `video` asks for during one frame.
#derive(Debug, Eq)
pub(all) struct MediaSettings {
  id : String
  kind : MediaKind
  src : String
  media_frame : Double
  volume : Double
  playback_rate : Double
  trim_before : Double
  trim_after : Double?
  loop_ : Bool
  muted : Bool
}

///|
/// Where in the source the frame of `settings` is, in seconds, given the
/// source's length if known: wrapped around for looping media, otherwise
/// `None` once the source has ended.
pub fn MediaSettings::source_time(
  self : MediaSettings,
  fps : Double,
  duration? : Double,
) -> Double? {
  let mut end = self.trim_after.unwrap_or(@double.infinity) / fps
  if duration is Some(d) && d < end {
    end = d
  }
  let start = self.trim_before / fps
  let time = self.media_frame / fps
  if time < end {
    Some(time)
  } else if self.loop_ && end.is_finite() && end > start {
    let wrapped = time - start
    let period = end - start
    Some(start + wrapped - period * (wrapped / period).floor())
  } else {
    None
  }
}

///|
fn collect_media(node : Node, out : Array[MediaSettings]) -> Unit {
  match node {
    Element(e) => {
      if media_settings(e) is Some(settings) {
        out.push(settings)
      }
      for child in e.children {
        collect_media(child, out)
      }
    }
    Fragment(children) =>
      for child in children {
        collect_media(child, out)
      }
    Text(_) | Empty => ()
  }
}

///|
/// The audio playing in this frame's tree, as render assets for `frame`:
/// every `audio`, and every `video` that is not muted.
pub fn Node::audio_assets(self : Node, frame : Int32) -> Array[AudioAsset] {
  let found = []
  collect_media(self, found)
  found
  .filter(s => !s.muted)
  .map(s => {
    id: s.id,
    kind: s.kind,
    src: s.src,
    frame,
    media_frame: s.media_frame,
    volume: s.volume,
    playback_rate: s.playback_rate,
    trim_before: s.trim_before,
    trim_after: s.trim_after,
    loop_: s.loop_,
  })
}

///|
/// The volume of a segment: the same for every frame, or one per frame.
#derive(Debug, Eq)
pub(all) enum AssetVolume {
  Constant(Double)
  PerFrame(Array[Double])
}

///|
/// A stretch of one audio to mix: from `start_in_video` for `duration`
/// frames, starting `trim_left` frames into the source.
#derive(Debug, Eq)
pub(all) struct MediaAsset {
  id : String
  kind : MediaKind
  src : String
  start_in_video : Int32
  duration : Int32
  trim_left : Double
  volume : AssetVolume
  playback_rate : Double
  trim_before : Double
  trim_after : Double?
  loop_ : Bool
}

///|
priv struct OpenAsset {
  first : AudioAsset
  start_in_video : Int32
  volume : Array[Double]
  mut duration : Int32
}

///|
/// `flattenVolumeArray()`: one number if all frames have the same volume.
fn flatten_volume(volume : Array[Double]) -> AssetVolume {
  if volume.iter().all(v => v == volume[0]) {
    Constant(volume[0])
  } else {
    PerFrame(volume)
  }
}

///|
/// `calculateAssetPositions()`: joins the per-frame assets of a render
/// (`frames[i]` for the i-th rendered frame) into segments. An asset that
/// disappears and reappears, or a jump in `source_frames` (the composition
/// frame of each rendered frame), starts a new segment. Segments come in
/// order of first appearance.
pub fn calculate_asset_positions(
  frames : Array[Array[AudioAsset]],
  source_frames? : Array[Int32],
) -> Array[MediaAsset] {
  let source_frames = source_frames.unwrap_or(
    Array::makei(frames.length(), i => i),
  )
  let assets : Array[OpenAsset] = []
  let open : Map[String, OpenAsset] = Map([])
  let close = (asset : OpenAsset, frame : Int32) => {
    asset.duration = frame - asset.start_in_video
  }
  for frame, current in frames {
    if frame > 0 && source_frames[frame] != source_frames[frame - 1] + 1 {
      for _, asset in open {
        close(asset, frame)
      }
      open.clear()
    }
    // Deduplicate by id within the frame.
    let seen : Map[String, Unit] = Map([])
    let current = current.filter(a => {
      if seen.contains(a.id) {
        false
      } else {
        seen[a.id] = ()
        true
      }
    })
    for id in open.keys().collect() {
      if !seen.contains(id) {
        close(open[id], frame)
        open.remove(id)
      }
    }
    for asset in current {
      let entry = match open.get(asset.id) {
        Some(entry) => entry
        None => {
          let entry = {
            first: asset,
            start_in_video: frame,
            volume: [],
            duration: 0,
          }
          assets.push(entry)
          open[asset.id] = entry
          entry
        }
      }
      entry.volume.push(asset.volume)
    }
  }
  // Assets that lasted until the end of the video.
  for _, asset in open {
    close(asset, frames.length())
  }
  assets.map(a => {
    id: a.first.id,
    kind: a.first.kind,
    src: a.first.src,
    start_in_video: a.start_in_video,
    duration: a.duration,
    trim_left: a.first.media_frame,
    volume: flatten_volume(a.volume),
    playback_rate: a.first.playback_rate,
    trim_before: a.first.trim_before,
    trim_after: a.first.trim_after,
    loop_: a.first.loop_,
  })
}
