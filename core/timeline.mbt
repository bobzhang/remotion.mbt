// Frame arithmetic of <Sequence>, <Loop>, <Series> and <Freeze>
// (packages/core/src/Sequence.tsx, loop/index.tsx, series/index.tsx,
// freeze.tsx), without React.

///|
/// Video metadata of a composition (`useVideoConfig()`).
#derive(Debug, Eq)
pub(all) struct VideoConfig {
  id : String
  width : Int32
  height : Int32
  fps : Double
  duration_in_frames : Int32
}

///|
/// Clock of the nearest enclosing sequence (`SequenceContext`).
#derive(Debug, Eq)
pub(all) struct SequenceContext {
  /// Local frames elapsed per composition frame, including all ancestors.
  playback_rate : Double
  cumulated_from : Double
  relative_from : Double
  /// Negative elapsed local frames at the first visible frame.
  cumulated_negative_from : Double
  /// Nearest finite authored sequence length, or the composition length.
  duration_in_frames : Double
  width : Int32?
  height : Int32?
}

///|
/// Where a component sits on the timeline: the timeline position and the
/// clock of the enclosing sequence.
#derive(Debug, Eq)
pub(all) struct TimelinePosition {
  /// Absolute timeline frame (`useTimelinePosition()`).
  absolute_frame : Double
  sequence : SequenceContext?
  composition_duration : Double
}

///|
/// `useCurrentFrame()`: the frame relative to the enclosing sequence.
pub fn TimelinePosition::current_frame(self : TimelinePosition) -> Double {
  match self.sequence {
    None => self.absolute_frame
    Some(s) =>
      (self.absolute_frame - (s.cumulated_from + s.relative_from)) *
      s.playback_rate
  }
}

///|
/// Outcome of laying out a `<Sequence>` at a timeline position.
#derive(Debug)
pub(all) struct SequenceTiming {
  /// Whether the children are mounted at this frame.
  visible : Bool
  /// `useCurrentFrame()` inside the sequence.
  current_frame : Double
  /// Position to use for the children.
  child : TimelinePosition
  /// Loop iteration (0 when not looping).
  loop_iteration : Int32
}

///|
fn epsilon() -> Double {
  2.220446049250313e-16
}

///|
/// `resolveSequenceDuration`.
pub fn resolve_sequence_duration(
  duration_in_frames : Double,
  playback_rate : Double,
  loop_ : Bool,
) -> Double {
  if loop_ {
    @double.infinity
  } else {
    duration_in_frames / playback_rate
  }
}

///|
/// `getSequenceBoundaryTolerance`.
pub fn sequence_boundary_tolerance(
  absolute_frame~ : Double,
  cumulated_from~ : Double,
  from~ : Double,
  parent_playback_rate~ : Double,
  duration_in_frames~ : Double,
) -> Double {
  @cmp.minimum(
    duration_in_frames / 2.0,
    epsilon() *
    @cmp.maximum(
      (absolute_frame * parent_playback_rate).abs(),
      @cmp.maximum((cumulated_from * parent_playback_rate).abs(), from.abs()),
    ) *
    4.0,
  )
}

///|
/// Computes visibility, the current frame and the child clock of a
/// `<Sequence>` (`from`, `durationInFrames`, `playbackRate`, `trimBefore`,
/// `loop`, `freeze` props).
pub fn sequence_timing(
  pos : TimelinePosition,
  from~ : Double = 0.0,
  duration_in_frames~ : Double = @double.infinity,
  playback_rate~ : Double = 1.0,
  trim_before~ : Double = 0.0,
  loop_~ : Bool = false,
  freeze? : Double,
  width? : Int32,
  height? : Int32,
) -> SequenceTiming raise RemotionError {
  if playback_rate.is_nan() || playback_rate.is_inf() || playback_rate <= 0.0 {
    raise TypeError(
      "The \"playbackRate\" prop of <Sequence /> must be a positive finite number, but got \{js_number_to_string(playback_rate)}.",
    )
  }
  if from.is_nan() || from.is_inf() {
    raise TypeError(
      "The \"from\" prop of a sequence must be finite, but got \{js_number_to_string(from)}.",
    )
  }
  if duration_in_frames.is_nan() || duration_in_frames <= 0.0 {
    raise TypeError(
      "durationInFrames must be positive, but got \{js_number_to_string(duration_in_frames)}",
    )
  }
  if freeze is Some(f) {
    if f.is_nan() {
      raise TypeError(
        "The \"freeze\" prop of <Sequence /> must be a real number, but it is NaN.",
      )
    }
    if f.is_inf() {
      raise TypeError(
        "The \"freeze\" prop of <Sequence /> must be finite, but it is \{js_number_to_string(f)}.",
      )
    }
  }
  let parent = pos.sequence
  let parent_rate = match parent {
    Some(p) => p.playback_rate
    None => 1.0
  }
  let cumulated_from = match parent {
    Some(p) => p.cumulated_from + p.relative_from
    None => 0.0
  }
  let absolute_frame = pos.absolute_frame
  let effective_duration = resolve_sequence_duration(
    duration_in_frames, playback_rate, loop_,
  )
  let frame_in_parent = (absolute_frame - cumulated_from) * parent_rate
  let loop_period = if loop_ && !duration_in_frames.is_inf() {
    Some(duration_in_frames / playback_rate)
  } else {
    None
  }
  let actual_duration = if !effective_duration.is_inf() {
    effective_duration
  } else {
    @cmp.maximum(
      0.0,
      (pos.composition_duration - cumulated_from) * parent_rate - from,
    )
  }
  let mut loop_iteration = 0
  if loop_period is Some(period) {
    let loops_elapsed = (frame_in_parent - from) / period
    let nearest = js_round(loops_elapsed)
    let at_boundary = (loops_elapsed - nearest).abs() <=
      epsilon() * @cmp.maximum(1.0, loops_elapsed.abs()) * 4.0
    let last_iteration = (actual_duration / period).ceil() - 1.0
    loop_iteration = to_int32(
      @cmp.maximum(
        0.0,
        @cmp.minimum(
          last_iteration,
          if at_boundary {
            nearest
          } else {
            loops_elapsed.floor()
          },
        ),
      ),
    )
  }
  let end_threshold = from + effective_duration
  let tolerance = sequence_boundary_tolerance(
    absolute_frame~,
    cumulated_from~,
    from~,
    parent_playback_rate=parent_rate,
    duration_in_frames=effective_duration,
  )
  let visible = frame_in_parent - from >= -tolerance &&
    frame_in_parent - end_threshold < -tolerance
  let loop_offset = match loop_period {
    Some(p) => loop_iteration.to_double() * p
    None => 0.0
  }
  let clock_from = from + loop_offset
  let relative_from = (clock_from - trim_before / playback_rate) / parent_rate
  let cumulative_rate = parent_rate * playback_rate
  let current_sequence_start = cumulated_from + relative_from
  let current_frame = match freeze {
    Some(f) => f
    None => (absolute_frame - current_sequence_start) * cumulative_rate
  }
  let parent_first_frame = match parent {
    Some(p) =>
      p.cumulated_from +
      p.relative_from -
      p.cumulated_negative_from / parent_rate
    None => 0.0
  }
  let first_frame = @cmp.maximum(
    0.0,
    @cmp.maximum(parent_first_frame, cumulated_from + clock_from / parent_rate),
  )
  let content_duration = if duration_in_frames.is_inf() {
    match parent {
      Some(p) => p.duration_in_frames
      None => pos.composition_duration
    }
  } else {
    duration_in_frames
  }
  let ctx : SequenceContext = {
    playback_rate: cumulative_rate,
    cumulated_from,
    relative_from,
    cumulated_negative_from: (current_sequence_start - first_frame) *
    cumulative_rate,
    duration_in_frames: content_duration,
    width: match width {
      Some(_) => width
      None => parent.bind(fn(p) { p.width })
    },
    height: match height {
      Some(_) => height
      None => parent.bind(fn(p) { p.height })
    },
  }
  let child = match freeze {
    // A frozen sequence behaves like <Freeze frame={freeze}> around children.
    Some(f) => freeze_position({ ..pos, sequence: Some(ctx), }, f)
    None => { ..pos, sequence: Some(ctx), }
  }
  { visible, current_frame, child, loop_iteration, }
}

///|
/// `<Freeze frame={frame}>`: the position children see, so that
/// `current_frame()` inside returns `frame`.
pub fn freeze_position(
  pos : TimelinePosition,
  frame : Double,
) -> TimelinePosition {
  match pos.sequence {
    None => { ..pos, absolute_frame: frame, }
    Some(s) =>
      {
        ..pos,
        absolute_frame: frame / s.playback_rate + s.relative_from,
        sequence: Some({ ..s, cumulated_from: 0.0, }),
      }
  }
}

///|
/// Validates the `frame` prop of `<Freeze>`.
pub fn validate_freeze_frame(frame : Double) -> Unit raise RemotionError {
  if frame.is_nan() {
    raise Error(
      "The 'frame' prop of <Freeze /> must be a real number, but it is NaN.",
    )
  }
  if frame.is_inf() {
    raise Error(
      "The 'frame' prop of <Freeze /> must be a finite number, but it is \{js_number_to_string(frame)}.",
    )
  }
}

///|
/// Layout of a `<Loop>`: the `from` of the inner sequence and the iteration,
/// or `None` when `times` is 0.
pub fn loop_layout(
  pos : TimelinePosition,
  duration_in_frames~ : Double,
  times~ : Double = @double.infinity,
  playback_rate~ : Double = 1.0,
) -> (Double, Int32)? raise RemotionError {
  validate_duration_in_frames(
    duration_in_frames, "of the <Loop /> component", true,
  )
  if !times.is_inf() && times % 1.0 != 0.0 {
    raise TypeError(
      "The \"times\" prop of a loop must be an integer, but got \{js_number_to_string(times)}.",
    )
  }
  if times < 0.0 {
    raise TypeError(
      "The \"times\" prop of a loop must be at least 0, but got \{js_number_to_string(times)}",
    )
  }
  let current_frame = pos.current_frame()
  let parent_rate = match pos.sequence {
    Some(s) => s.playback_rate
    None => 1.0
  }
  let iteration_duration = duration_in_frames / playback_rate
  let loop_start = match pos.sequence {
    Some(s) => s.cumulated_from + s.relative_from
    None => 0.0
  }
  let comp_duration = @cmp.maximum(
    0.0,
    (pos.composition_duration - loop_start) * parent_rate,
  )
  let max_times = (comp_duration / iteration_duration).ceil()
  let actual_times = @cmp.minimum(max_times, times)
  if actual_times == 0.0 {
    return None
  }
  let max_frame = iteration_duration * (actual_times - 1.0)
  let loops_elapsed = current_frame / iteration_duration
  let nearest = js_round(loops_elapsed)
  let at_boundary = (loops_elapsed - nearest).abs() <=
    epsilon() * @cmp.maximum(1.0, loops_elapsed.abs()) * 4.0
  let iteration = @cmp.maximum(
    0.0,
    @cmp.minimum(
      actual_times - 1.0,
      if at_boundary {
        nearest
      } else {
        loops_elapsed.floor()
      },
    ),
  )
  let start = if at_boundary {
    current_frame
  } else {
    iteration * iteration_duration
  }
  Some((@cmp.maximum(0.0, @cmp.minimum(start, max_frame)), to_int32(iteration)))
}

///|
/// One entry of a `<Series>`.
#derive(Debug)
pub(all) struct SeriesEntry {
  duration_in_frames : Double
  offset : Double
  playback_rate : Double
}

///|
/// Start frames (`from`) of each `<Series.Sequence>`.
pub fn series_starts(
  entries : ArrayView[SeriesEntry],
) -> Array[Double] raise RemotionError {
  let out = []
  let mut start = 0.0
  for i, e in entries {
    let debug = "index = \{i}, duration = \{js_number_to_string(e.duration_in_frames)}"
    if i != entries.length() - 1 || !e.duration_in_frames.is_inf() {
      validate_duration_in_frames(
        e.duration_in_frames,
        "of a <Series.Sequence /> component",
        true,
      )
    }
    if e.offset.is_nan() {
      raise TypeError(
        "The \"offset\" property of a <Series.Sequence /> must not be NaN, but got NaN (\{debug}).",
      )
    }
    if e.offset.is_inf() || e.offset % 1.0 != 0.0 {
      raise TypeError(
        "The \"offset\" property of a <Series.Sequence /> must be finite, but got \{js_number_to_string(e.offset)} (\{debug}).",
      )
    }
    out.push(start + e.offset)
    start = start + e.duration_in_frames / e.playback_rate + e.offset
  }
  out
}
