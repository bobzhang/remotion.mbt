///|
/// `useTransitionProgress()`: how far the current scene is through the
/// transitions that bring it in and take it out.
#derive(Debug, Eq)
pub(all) struct TransitionState {
  entering : Double
  exiting : Double
  is_in_transition_series : Bool
}

///|
/// `useTransitionProgress()`. Outside a transition series this is
/// `{ entering: 1, exiting: 0, is_in_transition_series: false }`.
pub fn transition_progress(ctx : @ui.Ctx) -> TransitionState {
  match (ctx.entering, ctx.exiting) {
    (None, None) => { entering: 1, exiting: 0, is_in_transition_series: false, }
    (entering, exiting) =>
      {
        entering: entering.unwrap_or(1),
        exiting: exiting.unwrap_or(0),
        is_in_transition_series: true,
      }
  }
}

///|
/// One child of a `transition_series`: `<TransitionSeries.Sequence>`,
/// `<TransitionSeries.Transition>` or `<TransitionSeries.Overlay>`.
pub enum TransitionSeriesItem {
  Scene(SceneItem)
  Transition(TransitionTiming, TransitionPresentation?)
  Overlay(OverlayItem)
}

///|
struct SceneItem {
  duration_in_frames : Double
  offset : Double
  playback_rate : Double
  trim_before : Double
  freeze : Double?
  layout : @ui.Layout
  name : String?
  style : Array[(String, String)]
  render : @ui.Component
}

///|
struct OverlayItem {
  duration_in_frames : Double
  offset : Double
  render : @ui.Component
}

///|
/// `<TransitionSeries.Sequence>`: a scene lasting `duration_in_frames`.
pub fn sequence(
  duration_in_frames : Double,
  offset~ : Double = 0.0,
  playback_rate~ : Double = 1.0,
  trim_before~ : Double = 0.0,
  freeze? : Double,
  layout~ : @ui.Layout = AbsoluteFillLayout,
  name? : String,
  style~ : Array[(String, String)] = [],
  render~ : (@ui.Ctx) -> @ui.Node raise?,
) -> TransitionSeriesItem {
  Scene({
    duration_in_frames,
    offset,
    playback_rate,
    trim_before,
    freeze,
    layout,
    name,
    style,
    render: fn(ctx) raise { render(ctx) },
  })
}

///|
/// `<TransitionSeries.Transition>`: overlaps the scenes on either side for
/// the duration of `timing`. The default presentation is `slide()`.
pub fn transition(
  timing~ : TransitionTiming,
  presentation? : TransitionPresentation,
) -> TransitionSeriesItem {
  Transition(timing, presentation)
}

///|
/// `<TransitionSeries.Overlay>`: content shown over the cut between two
/// scenes, centered on it (shifted by `offset`), without changing the
/// timeline.
pub fn overlay(
  duration_in_frames : Double,
  offset~ : Double = 0.0,
  render~ : (@ui.Ctx) -> @ui.Node raise?,
) -> TransitionSeriesItem {
  Overlay({ duration_in_frames, offset, render: fn(ctx) raise { render(ctx) }, })
}

///|
priv struct PendingOverlay {
  from : Double
  duration_in_frames : Double
  offset : Double
  half_duration : Double
  render : @ui.Component
}

///|
fn validate_offset(
  offset : Double,
  component : String,
  debug_info : String,
  integer_message : String,
) -> Unit raise @core.RemotionError {
  if offset.is_nan() {
    raise @core.RemotionError::TypeError(
      "The \"offset\" property of a \{component} must not be NaN, but got NaN\{debug_info}.",
    )
  }
  if offset.is_inf() {
    raise @core.RemotionError::TypeError(
      "The \"offset\" property of a \{component} must be finite, but got \{n(offset)}\{debug_info}.",
    )
  }
  if offset % 1.0 != 0.0 {
    raise @core.RemotionError::TypeError(
      "The \"offset\" property of a \{component} must be \{integer_message}, but got \{n(offset)}\{debug_info}.",
    )
  }
}

///|
/// `<TransitionSeries>`: plays scenes one after another. A `transition`
/// between two scenes makes them overlap, and its presentation animates the
/// hand-over; an `overlay` draws on top of a cut.
pub fn transition_series(
  ctx : @ui.Ctx,
  items : Array[TransitionSeriesItem],
  from~ : Double = 0.0,
  duration_in_frames~ : Double = @double.infinity,
  playback_rate~ : Double = 1.0,
  layout~ : @ui.Layout = AbsoluteFillLayout,
  name? : String,
  style~ : Array[(String, String)] = [],
) -> @ui.Node raise {
  @ui.sequence(
    ctx,
    from~,
    duration_in_frames~,
    playback_rate~,
    layout~,
    name?,
    style~,
    render=ctx => render_items(ctx, items),
  )
}

///|
fn is_transition(item : TransitionSeriesItem?) -> Bool {
  item is Some(Transition(_))
}

///|
fn is_overlay(item : TransitionSeriesItem?) -> Bool {
  item is Some(Overlay(_))
}

///|
fn render_items(
  ctx : @ui.Ctx,
  items : Array[TransitionSeriesItem],
) -> @ui.Node raise {
  let fps = ctx.video_config().fps
  let frame = ctx.current_frame()
  let out : Array[@ui.Node] = []
  let overlays : Array[PendingOverlay] = []
  let sequence_durations : Array[Double] = []
  let mut transition_offsets = 0.0
  let mut start_frame = 0.0
  let mut pending_overlay_validation = false
  for i, item in items {
    let before = if i > 0 { Some(items[i - 1]) } else { None }
    let after = items.get(i + 1)
    match item {
      Overlay(o) => {
        if is_overlay(before) {
          raise @core.RemotionError::TypeError(
            "A <TransitionSeries.Overlay /> component must not be followed by another <TransitionSeries.Overlay /> component (nth children = \{i - 1} and \{i})",
          )
        }
        if is_transition(before) {
          raise @core.RemotionError::TypeError(
            "A <TransitionSeries.Transition /> component must not be followed by a <TransitionSeries.Overlay /> component (nth children = \{i - 1} and \{i})",
          )
        }
        if is_transition(after) {
          raise @core.RemotionError::TypeError(
            "A <TransitionSeries.Overlay /> component must not be followed by a <TransitionSeries.Transition /> component (nth children = \{i} and \{i + 1})",
          )
        }
        @core.validate_duration_in_frames(
          o.duration_in_frames,
          "of a <TransitionSeries.Overlay /> component",
          false,
        )
        validate_offset(
          o.offset,
          "<TransitionSeries.Overlay />",
          "",
          "an integer",
        )
        let cut_point = start_frame + transition_offsets
        let half_duration = o.duration_in_frames / 2.0
        let overlay_from = cut_point - half_duration + o.offset
        if overlay_from < 0.0 {
          raise @core.RemotionError::TypeError(
            "A <TransitionSeries.Overlay /> extends before frame 0. The overlay starts at frame \{n(overlay_from)}. Reduce the duration or adjust the offset.",
          )
        }
        match sequence_durations.last() {
          Some(prev_duration) => {
            let start_in_prev = half_duration - o.offset
            if start_in_prev > prev_duration {
              raise @core.RemotionError::TypeError(
                "A <TransitionSeries.Overlay /> extends beyond the previous sequence. The overlay needs \{n(start_in_prev)} frames before the cut, but the previous sequence is only \{n(prev_duration)} frames long.",
              )
            }
          }
          None => ()
        }
        overlays.push({
          from: overlay_from,
          duration_in_frames: o.duration_in_frames,
          offset: o.offset,
          half_duration,
          render: o.render,
        })
        pending_overlay_validation = true
      }
      Transition(_) => {
        if is_transition(before) {
          raise @core.RemotionError::TypeError(
            "A <TransitionSeries.Transition /> component must not be followed by another <TransitionSeries.Transition /> component (nth children = \{i - 1} and \{i})",
          )
        }
        if is_overlay(before) {
          raise @core.RemotionError::TypeError(
            "A <TransitionSeries.Overlay /> component must not be followed by a <TransitionSeries.Transition /> component (nth children = \{i - 1} and \{i})",
          )
        }
      }
      Scene(s) => {
        let prev = match before {
          Some(Transition(t, p)) => Some((t, p))
          _ => None
        }
        let next = match after {
          Some(Transition(t, p)) => Some((t, p))
          _ => None
        }
        let duration = s.duration_in_frames
        let timeline_duration = duration / s.playback_rate
        let debug_info = " (index = \{i}, duration = \{n(duration)})"
        @core.validate_duration_in_frames(
          duration, "of a <TransitionSeries.Sequence /> component", true,
        )
        // Remotion's message says "finite" for non-integer offsets too.
        validate_offset(
          s.offset,
          "<TransitionSeries.Sequence />",
          debug_info,
          "finite",
        )
        let current_start = start_frame + s.offset
        let prev_duration = match prev {
          Some((t, _)) => t.duration_in_frames(fps~)
          None => 0.0
        }
        transition_offsets -= prev_duration
        let mut actual_start = current_start + transition_offsets
        start_frame += timeline_duration + s.offset
        if actual_start < 0.0 {
          start_frame -= actual_start
          actual_start = 0.0
        }
        sequence_durations.push(timeline_duration)
        if pending_overlay_validation {
          pending_overlay_validation = false
          let last = overlays[overlays.length() - 1]
          let frames_after_cut = last.half_duration + last.offset
          if frames_after_cut > timeline_duration {
            raise @core.RemotionError::TypeError(
              "A <TransitionSeries.Overlay /> extends beyond the next sequence. The overlay needs \{n(frames_after_cut)} frames after the cut, but the next sequence is only \{n(timeline_duration)} frames long.",
            )
          }
        }
        let next_info = match next {
          Some((t, p)) => {
            let d = t.duration_in_frames(fps~)
            let progress = t.progress(
              frame=frame - actual_start - timeline_duration + d,
              fps~,
            )
            Some((p.unwrap_or_else(() => slide()), progress, d))
          }
          None => None
        }
        let prev_info = match prev {
          Some((t, p)) => {
            let progress = t.progress(frame=frame - actual_start, fps~)
            Some((p.unwrap_or_else(() => slide()), progress, prev_duration))
          }
          None => None
        }
        match next_info {
          Some((_, _, d)) if timeline_duration < d =>
            raise @core.RemotionError::Error(
              "The duration of a <TransitionSeries.Sequence /> must not be shorter than the duration of the next <TransitionSeries.Transition />. The transition is \{n(d)} frames long, but the sequence is only \{n(timeline_duration)} frames long\{debug_info}",
            )
          _ => ()
        }
        if prev is Some(_) && timeline_duration < prev_duration {
          raise @core.RemotionError::Error(
            "The duration of a <TransitionSeries.Sequence /> must not be shorter than the duration of the previous <TransitionSeries.Transition />. The transition is \{n(prev_duration)} frames long, but the sequence is only \{n(timeline_duration)} frames long\{debug_info}",
          )
        }
        let config = ctx.video_config()
        out.push(
          @ui.sequence(
            ctx,
            from=actual_start,
            duration_in_frames=duration,
            playback_rate=s.playback_rate,
            trim_before=s.trim_before,
            freeze?=s.freeze,
            layout=s.layout,
            name?=s.name,
            style=s.style,
            render=fn(seq_ctx) raise {
              // The exiting presentation wraps the entering one, which wraps
              // the scene — as in Remotion.
              let mut inner_ctx = seq_ctx
              match prev_info {
                Some((_, p, _)) => inner_ctx = inner_ctx.with_entering(p)
                None => ()
              }
              match next_info {
                Some((_, p, _)) => inner_ctx = inner_ctx.with_exiting(p)
                None => ()
              }
              let mut node = (s.render)(inner_ctx)
              match prev_info {
                Some((presentation, progress, d)) =>
                  node = presentation.apply(
                    {
                      progress,
                      direction: Entering,
                      duration_in_frames: d,
                      width: config.width,
                      height: config.height,
                    },
                    node,
                  )
                None => ()
              }
              match next_info {
                Some((presentation, progress, d)) =>
                  node = presentation.apply(
                    {
                      progress,
                      direction: Exiting,
                      duration_in_frames: d,
                      width: config.width,
                      height: config.height,
                    },
                    node,
                  )
                None => ()
              }
              node
            },
          ),
        )
      }
    }
  }
  for o in overlays {
    out.push(
      @ui.sequence(
        ctx,
        from=@core.js_round(o.from),
        duration_in_frames=o.duration_in_frames,
        render=o.render,
      ),
    )
  }
  @ui.fragment(out)
}
