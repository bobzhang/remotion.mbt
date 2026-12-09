// `<Audio>` and the audio "render assets" of Remotion's renderer: every
// frame reports which audio plays, from where and how loud, and
// `calculate_asset_positions` joins those reports into segments to mix.

///|
/// One audio playing during one frame (Remotion's `TRenderAsset`).
#derive(Debug, Eq)
pub(all) struct AudioAsset {
  /// Stable for the same `audio` call across frames, so that consecutive
  /// frames join into one segment.
  id : String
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
const AUDIO_ID : String = "data-remotion-audio"

///|
fn attr_num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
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
  if muted || frame < 0.0 {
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
    None => (1.0, "audio-\{src}")
    Some(s) =>
      (
        s.playback_rate,
        "audio-\{src}-\{attr_num(s.relative_from)}-\{attr_num(s.cumulated_from)}-\{attr_num(s.duration_in_frames)}",
      )
  }
  let attrs = [
    ("src", src),
    ("preload", "auto"),
    (AUDIO_ID, id),
    ("data-media-frame", attr_num(position)),
    ("data-volume", attr_num(volume)),
    ("data-playback-rate", attr_num(playback_rate * sequence_rate)),
    ("data-trim-before", attr_num(trim_before)),
  ]
  if trim_after is Some(after) {
    attrs.push(("data-trim-after", attr_num(after)))
  }
  if loop_ {
    attrs.push(("data-loop", ""))
  }
  h("audio", attrs~)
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
/// Reads the settings of an `<audio>` made by `audio`.
pub fn audio_settings(e : Element) -> AudioSettings? {
  guard e.tag == "audio" && attr(e, AUDIO_ID) is Some(id) else { return None }
  Some({
    id,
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
  })
}

///|
/// What an `<audio>` made by `audio` asks for during one frame.
#derive(Debug, Eq)
pub(all) struct AudioSettings {
  id : String
  src : String
  media_frame : Double
  volume : Double
  playback_rate : Double
  trim_before : Double
  trim_after : Double?
  loop_ : Bool
}

///|
fn collect_audio(node : Node, out : Array[AudioSettings]) -> Unit {
  match node {
    Element(e) => {
      if audio_settings(e) is Some(settings) {
        out.push(settings)
      }
      for child in e.children {
        collect_audio(child, out)
      }
    }
    Fragment(children) =>
      for child in children {
        collect_audio(child, out)
      }
    Text(_) | Empty => ()
  }
}

///|
/// The audio playing in this frame's tree, as render assets for `frame`.
pub fn Node::audio_assets(self : Node, frame : Int32) -> Array[AudioAsset] {
  let found = []
  collect_audio(self, found)
  found.map(s => {
    id: s.id,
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
