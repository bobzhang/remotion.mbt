///|
/// Generates a circle SVG path.
/// See https://www.remotion.dev/docs/shapes/make-circle
pub fn make_circle(radius~ : Double) -> ShapeInfo {
  let instructions : Array[@paths.Instruction] = [
    M(x=radius, y=0),
    RelA(
      rx=radius,
      ry=radius,
      x_axis_rotation=0,
      large_arc_flag=true,
      sweep_flag=true,
      dx=0,
      dy=radius * 2.0,
    ),
    RelA(
      rx=radius,
      ry=radius,
      x_axis_rotation=0,
      large_arc_flag=true,
      sweep_flag=true,
      dx=0,
      dy=-radius * 2.0,
    ),
    Z,
  ]
  {
    height: radius * 2.0,
    width: radius * 2.0,
    path: @paths.serialize_instructions(instructions),
    instructions,
    transform_origin: "\{fmt(radius)} \{fmt(radius)}",
  }
}

///|
/// Generates an ellipse SVG path with the radii `rx` and `ry`.
/// See https://www.remotion.dev/docs/shapes/make-ellipse
pub fn make_ellipse(rx~ : Double, ry~ : Double) -> ShapeInfo {
  let instructions : Array[@paths.Instruction] = [
    M(x=rx, y=0),
    RelA(
      rx~,
      ry~,
      x_axis_rotation=0,
      large_arc_flag=true,
      sweep_flag=false,
      dx=1,
      dy=0,
    ),
    Z,
  ]
  {
    width: rx * 2.0,
    height: ry * 2.0,
    path: @paths.serialize_instructions(instructions),
    instructions,
    transform_origin: "\{fmt(rx)} \{fmt(ry)}",
  }
}

///|
/// Generates a rectangle SVG path.
///
/// `edge_roundness` rounds the edges using bezier curves; `corner_radius`
/// rounds the corners using arcs (clamped to half of the shorter side, like
/// CSS `border-radius`). They cannot be used together.
/// See https://www.remotion.dev/docs/shapes/make-rect
pub fn make_rect(
  width~ : Double,
  height~ : Double,
  edge_roundness? : Double,
  corner_radius~ : Double = 0,
) -> ShapeInfo raise ShapeError {
  let radius = js_min(js_min(corner_radius, width / 2.0), height / 2.0)
  let instructions = join_points(
    [(radius, 0), (width, 0), (width, height), (0, height), (0, 0)],
    edge_roundness,
    radius,
    Arc,
  )
  instructions.push(Z)
  {
    width,
    height,
    instructions,
    path: @paths.serialize_instructions(instructions),
    transform_origin: "\{fmt(width / 2.0)} \{fmt(height / 2.0)}",
  }
}

///|
/// Generates a heart SVG path.
///
/// `aspect_ratio` defaults to 1.1; `bottom_roundness_adjustment` and
/// `depth_adjustment` default to 0.
/// See https://www.remotion.dev/docs/shapes/make-heart
pub fn make_heart(
  height~ : Double,
  aspect_ratio~ : Double = 1.1,
  bottom_roundness_adjustment~ : Double = 0,
  depth_adjustment~ : Double = 0,
) -> ShapeInfo {
  let width = height * aspect_ratio
  let bottom_control_point_x = 23.0 / 110.0 * width +
    bottom_roundness_adjustment * width
  let bottom_control_point_y = 69.0 / 100.0 * height
  let bottom_left_control_point_y = 60.0 / 100.0 * height
  let top_left_control_point = 13.0 / 100.0 * height
  let top_bezier_width = 29.0 / 110.0 * width
  let top_right_control_point_x = 15.0 / 110.0 * width
  let inner_control_point_x = 5.0 / 110.0 * width
  let inner_control_point_y = 7.0 / 100.0 * height
  let depth = 17.0 / 100.0 * height + depth_adjustment * height
  let instructions : Array[@paths.Instruction] = [
    M(x=width / 2.0, y=height),
    C(
      cp1x=width / 2.0 - bottom_control_point_x,
      cp1y=bottom_control_point_y,
      cp2x=0,
      cp2y=bottom_left_control_point_y,
      x=0,
      y=height / 4.0,
    ),
    C(
      cp1x=0,
      cp1y=top_left_control_point,
      cp2x=width / 4.0 - top_bezier_width / 2.0,
      cp2y=0,
      x=width / 4.0,
      y=0,
    ),
    C(
      cp1x=width / 4.0 + top_bezier_width / 2.0,
      cp1y=0,
      cp2x=width / 2.0 - inner_control_point_x,
      cp2y=inner_control_point_y,
      x=width / 2.0,
      y=depth,
    ),
    C(
      cp1x=width / 2.0 + inner_control_point_x,
      cp1y=inner_control_point_y,
      cp2x=width / 2.0 + top_right_control_point_x,
      cp2y=0,
      x=width / 4.0 * 3.0,
      y=0,
    ),
    C(
      cp1x=width / 4.0 * 3.0 + top_bezier_width / 2.0,
      cp1y=0,
      cp2x=width,
      cp2y=top_left_control_point,
      x=width,
      y=height / 4.0,
    ),
    C(
      x=width / 2.0,
      y=height,
      cp1x=width,
      cp1y=bottom_left_control_point_y,
      cp2x=width / 2.0 + bottom_control_point_x,
      cp2y=bottom_control_point_y,
    ),
    Z,
  ]
  {
    path: @paths.serialize_instructions(instructions),
    width,
    height,
    transform_origin: "\{fmt(width / 2.0)} \{fmt(height / 2.0)}",
    instructions,
  }
}

///|
fn pie_coord(
  counter_clockwise : Bool,
  actual_progress : Double,
  rotation : Double,
  radius : Double,
  is_x : Bool,
) -> Double {
  let factor = if counter_clockwise { -1.0 } else { 1.0 }
  let angle = factor * actual_progress * @math.PI * 2.0 +
    @math.PI * 1.5 +
    rotation
  let trig = if is_x { @math.cos(angle) } else { @math.sin(angle) }
  let val = trig * radius + radius
  js_round(val * 100000.0) / 100000.0
}

///|
/// Generates a piece of pie SVG path.
///
/// `progress` is the filled fraction of the circle (clamped to 0..1).
/// `close_path` (default true) draws lines to the center; `counter_clockwise`
/// (default false) fills counterclockwise; `rotation` (radians, default 0)
/// rotates the path clockwise.
/// See https://www.remotion.dev/docs/shapes/make-pie
pub fn make_pie(
  radius~ : Double,
  progress~ : Double,
  close_path~ : Bool = true,
  counter_clockwise~ : Bool = false,
  rotation~ : Double = 0,
) -> ShapeInfo {
  let actual_progress = js_min(js_max(progress, 0), 1)
  let coord = (p, is_x) => {
    pie_coord(counter_clockwise, p, rotation, radius, is_x)
  }
  let end_angle_x = coord(actual_progress, true)
  let end_angle_y = coord(actual_progress, false)
  let instructions : Array[@paths.Instruction] = [
    M(x=coord(0, true), y=coord(0, false)),
    A(
      rx=radius,
      ry=radius,
      x_axis_rotation=0,
      large_arc_flag=false,
      sweep_flag=!counter_clockwise,
      x=if actual_progress <= 0.5 { end_angle_x } else { coord(0.5, true) },
      y=if actual_progress <= 0.5 { end_angle_y } else { coord(0.5, false) },
    ),
  ]
  if actual_progress > 0.5 {
    instructions.push(
      A(
        rx=radius,
        ry=radius,
        x_axis_rotation=0,
        large_arc_flag=false,
        sweep_flag=!counter_clockwise,
        x=end_angle_x,
        y=end_angle_y,
      ),
    )
  }
  if actual_progress > 0.0 && actual_progress < 1.0 && close_path {
    instructions.push(L(x=radius, y=radius))
  }
  if close_path {
    instructions.push(Z)
  }
  {
    height: radius * 2.0,
    width: radius * 2.0,
    path: @paths.serialize_instructions(instructions),
    instructions,
    transform_origin: "\{fmt(radius)} \{fmt(radius)}",
  }
}
