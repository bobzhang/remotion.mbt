///|
/// `<Composition>`: a renderable video — its metadata and root component.
pub struct Composition {
  config : @core.VideoConfig
  component : Component
}

///|
/// Defines a composition, validating its dimensions, fps and duration.
pub fn Composition::Composition(
  id~ : String,
  width~ : Int32,
  height~ : Int32,
  fps~ : Double,
  duration_in_frames~ : Int32,
  component : (Ctx) -> Node raise?,
) -> Composition raise @core.RemotionError {
  @core.validate_dimension(
    width.to_double(),
    "width",
    "of the <Composition/> component",
  )
  @core.validate_dimension(
    height.to_double(),
    "height",
    "of the <Composition/> component",
  )
  @core.validate_fps(fps, "as a prop of the <Composition/> component", false)
  @core.validate_duration_in_frames(
    duration_in_frames.to_double(),
    "of the <Composition/> component",
    false,
  )
  {
    config: { id, width, height, fps, duration_in_frames, },
    component: fn(ctx) raise { component(ctx) },
  }
}

///|
/// Renders the node tree of one frame, wrapped in a container of the
/// composition's size.
pub fn Composition::render_frame(
  self : Composition,
  frame : Int32,
) -> Node raise {
  @core.validate_frame(
    frame=frame.to_double(),
    duration_in_frames=self.config.duration_in_frames.to_double(),
    allow_floats=false,
  )
  let ctx = Ctx::root(self.config, frame.to_double())
  h(
    "div",
    attrs=[("data-remotion-composition", self.config.id)],
    style=[
      ("position", "relative"),
      ("overflow", "hidden"),
      ("width", "\{self.config.width}px"),
      ("height", "\{self.config.height}px"),
    ],
    children=[(self.component)(ctx)],
  )
}

///|
/// Renders one frame to an HTML string (a "still").
pub fn Composition::render_still(
  self : Composition,
  frame : Int32,
) -> String raise {
  render_to_string(self.render_frame(frame))
}

///|
/// Renders one frame as a standalone SVG image (see `render_to_svg`).
pub fn Composition::render_still_svg(
  self : Composition,
  frame : Int32,
  css~ : String = "",
) -> String raise {
  render_to_svg(
    self.render_frame(frame),
    width=self.config.width,
    height=self.config.height,
    css~,
  )
}
