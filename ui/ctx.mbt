///|
/// Rendering context handed to every component: the moral equivalent of the
/// React contexts behind `useCurrentFrame()` and `useVideoConfig()`.
pub struct Ctx {
  pos : @core.TimelinePosition
  config : @core.VideoConfig
  loop_iteration : Int32?
  /// Progress of the transition this scene is entering with, if any.
  entering : Double?
  /// Progress of the transition this scene is exiting with, if any.
  exiting : Double?
}

///|
/// Context for frame `frame` of a composition.
pub fn Ctx::root(config : @core.VideoConfig, frame : Double) -> Ctx {
  {
    pos: {
      absolute_frame: frame,
      sequence: None,
      composition_duration: config.duration_in_frames.to_double(),
    },
    config,
    loop_iteration: None,
    entering: None,
    exiting: None,
  }
}

///|
/// `useCurrentFrame()`: the frame relative to the enclosing sequence.
pub fn Ctx::current_frame(self : Ctx) -> Double {
  self.pos.current_frame()
}

///|
/// The absolute frame of the composition timeline.
pub fn Ctx::absolute_frame(self : Ctx) -> Double {
  self.pos.absolute_frame
}

///|
/// `useVideoConfig()`. Inside a sequence with an explicit width/height those
/// override the composition size.
pub fn Ctx::video_config(self : Ctx) -> @core.VideoConfig {
  match self.pos.sequence {
    Some({ width: Some(w), height: Some(h), .. }) =>
      { ..self.config, width: w, height: h, }
    Some({ width: Some(w), .. }) => { ..self.config, width: w, }
    Some({ height: Some(h), .. }) => { ..self.config, height: h, }
    _ => self.config
  }
}

///|
/// `Loop.useLoop()`: the current iteration inside a `loop_`, if any.
pub fn Ctx::loop_iteration(self : Ctx) -> Int32? {
  self.loop_iteration
}

///|
/// Shorthand for `@core.interpolate` with the current frame as input. Like
/// Remotion's `interpolate`, it extrapolates (`Extend`) unless told otherwise.
pub fn Ctx::interpolate(
  self : Ctx,
  input_range : ArrayView[Double],
  output_range : ArrayView[Double],
  easing? : @core.Easing,
  easings? : Array[@core.Easing],
  extrapolate_left? : @core.Extrapolate,
  extrapolate_right? : @core.Extrapolate,
  extrapolate? : @core.Extrapolate,
  output? : @core.InterpolateOutput,
  posterize? : Double,
) -> Double raise @core.RemotionError {
  @core.interpolate(
    self.current_frame(),
    input_range,
    output_range,
    easing?,
    easings?,
    extrapolate_left?,
    extrapolate_right?,
    extrapolate?,
    output?,
    posterize?,
  )
}

///|
/// Shorthand for `@core.spring` at the current frame and fps.
pub fn Ctx::spring(
  self : Ctx,
  config~ : @core.SpringConfig = @core.SpringConfig::default(),
  from~ : Double = 0.0,
  to~ : Double = 1.0,
  duration_in_frames? : Double,
  duration_rest_threshold? : Double,
  delay~ : Double = 0.0,
  reverse~ : Bool = false,
) -> Double raise @core.RemotionError {
  @core.spring(
    frame=self.current_frame(),
    fps=self.config.fps,
    config~,
    from~,
    to~,
    duration_in_frames?,
    duration_rest_threshold?,
    delay~,
    reverse~,
  )
}

///|
/// A context whose scene is entering through a transition at `progress`
/// (used by `@transitions`; read it back with `Ctx::entering`).
pub fn Ctx::with_entering(self : Ctx, progress : Double) -> Ctx {
  { ..self, entering: Some(progress), }
}

///|
/// A context whose scene is exiting through a transition at `progress`.
pub fn Ctx::with_exiting(self : Ctx, progress : Double) -> Ctx {
  { ..self, exiting: Some(progress), }
}
