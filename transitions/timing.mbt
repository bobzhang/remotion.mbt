///|
/// How long a transition lasts and how its progress evolves: Remotion's
/// `TransitionTiming`. Build one with `linear_timing`, `spring_timing` or
/// `TransitionTiming::new`.
pub struct TransitionTiming {
  priv duration : (Double) -> Double raise
  priv progress : (Double, Double) -> Double raise
}

///|
/// A custom timing. `duration_in_frames` receives the fps; `progress`
/// receives the frame (relative to the start of the transition) and the fps.
pub fn TransitionTiming::new(
  duration_in_frames~ : (Double) -> Double raise?,
  progress~ : (Double, Double) -> Double raise?,
) -> TransitionTiming {
  {
    duration: fn(fps) raise { duration_in_frames(fps) },
    progress: fn(frame, fps) raise { progress(frame, fps) },
  }
}

///|
/// `getDurationInFrames({fps})`.
pub fn TransitionTiming::duration_in_frames(
  self : TransitionTiming,
  fps~ : Double,
) -> Double raise {
  (self.duration)(fps)
}

///|
/// `getProgress({frame, fps})`.
pub fn TransitionTiming::progress(
  self : TransitionTiming,
  frame~ : Double,
  fps~ : Double,
) -> Double raise {
  (self.progress)(frame, fps)
}

///|
/// `linearTiming()`: progress goes from 0 to 1 over `duration_in_frames`,
/// optionally eased, clamped on both sides.
pub fn linear_timing(
  duration_in_frames~ : Double,
  easing? : @core.Easing,
) -> TransitionTiming {
  {
    duration: _ => duration_in_frames,
    progress: (frame, _) => {
      @core.interpolate(
        frame,
        [0, duration_in_frames],
        [0, 1],
        easing?,
        extrapolate_left=Clamp,
        extrapolate_right=Clamp,
      )
    },
  }
}

///|
/// `springTiming()`: progress follows a spring. Without `duration_in_frames`
/// the duration is measured with `measure_spring`.
pub fn spring_timing(
  config? : @core.SpringConfig,
  duration_in_frames? : Double,
  duration_rest_threshold? : Double,
  reverse~ : Bool = false,
) -> TransitionTiming {
  {
    duration: fps => {
      match duration_in_frames {
        // `if (options.durationInFrames)`: 0 counts as unset.
        Some(d) if d != 0.0 && !d.is_nan() => d
        _ =>
          @core.measure_spring(
            fps~,
            config?,
            threshold?=duration_rest_threshold,
          )
      }
    },
    progress: (frame, fps) => {
      @core.spring(
        frame~,
        fps~,
        config?,
        from=if reverse { 1 } else { 0 },
        to=if reverse { 0 } else { 1 },
        duration_in_frames?,
        duration_rest_threshold?,
        reverse~,
      )
    },
  }
}
