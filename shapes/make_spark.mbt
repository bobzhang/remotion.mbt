///|
let kappa : Double = 0.5522847498307936

///|
let cap_handle : Double = 4.0 / 3.0

///|
fn spark_curve(
  to : (Double, Double),
  cp1 : (Double, Double),
  cp2 : (Double, Double),
) -> @paths.Instruction {
  C(cp1x=cp1.0, cp1y=cp1.1, cp2x=cp2.0, cp2y=cp2.1, x=to.0, y=to.1)
}

///|
priv enum CapDirection {
  CapTop
  CapRight
  CapBottom
  CapLeft
}

///|
fn spark_cap(
  from : (Double, Double),
  to : (Double, Double),
  radius : Double,
  direction : CapDirection,
) -> @paths.Instruction {
  let h = radius * cap_handle
  match direction {
    CapTop => spark_curve(to, (from.0, from.1 - h), (to.0, to.1 - h))
    CapRight => spark_curve(to, (from.0 + h, from.1), (to.0 + h, to.1))
    CapBottom => spark_curve(to, (from.0, from.1 + h), (to.0, to.1 + h))
    CapLeft => spark_curve(to, (from.0 - h, from.1), (to.0 - h, to.1))
  }
}

///|
priv enum EdgeDirection {
  TopRight
  RightBottom
  BottomLeft
  LeftTop
}

///|
fn spark_edge(
  from : (Double, Double),
  to : (Double, Double),
  edge_roundness : Double,
  direction : EdgeDirection,
) -> @paths.Instruction {
  let dx = to.0 - from.0
  let dy = to.1 - from.1
  let handle_x = dx.abs() * kappa * edge_roundness
  let handle_y = dy.abs() * kappa * edge_roundness
  match direction {
    TopRight =>
      spark_curve(to, (from.0, from.1 + handle_y), (to.0 - handle_x, to.1))
    RightBottom =>
      spark_curve(to, (from.0 - handle_x, from.1), (to.0, to.1 - handle_y))
    BottomLeft =>
      spark_curve(to, (from.0, from.1 - handle_y), (to.0 + handle_x, to.1))
    LeftTop =>
      spark_curve(to, (from.0 + handle_x, from.1), (to.0, to.1 + handle_y))
  }
}

///|
/// Generates a four-pointed spark SVG path.
///
/// `edge_roundness` (default 1) controls the inward curvature between the
/// points; `corner_radius` (default 0) rounds the four points and is clamped
/// to half of the shorter side.
/// See https://www.remotion.dev/docs/shapes/make-spark
pub fn make_spark(
  width~ : Double,
  height~ : Double,
  edge_roundness~ : Double = 1,
  corner_radius~ : Double = 0,
) -> ShapeInfo {
  let center_x = width / 2.0
  let center_y = height / 2.0
  let radius = js_min(
    js_min(js_max(corner_radius, 0), width / 2.0),
    height / 2.0,
  )
  let top = (center_x, 0.0)
  let right = (width, center_y)
  let bottom = (center_x, height)
  let left = (0.0, center_y)
  let zero = radius == 0.0
  let top_right = if zero { top } else { (center_x + radius, radius) }
  let right_top = if zero { right } else { (width - radius, center_y - radius) }
  let right_bottom = if zero {
    right
  } else {
    (width - radius, center_y + radius)
  }
  let bottom_right = if zero {
    bottom
  } else {
    (center_x + radius, height - radius)
  }
  let bottom_left = if zero {
    bottom
  } else {
    (center_x - radius, height - radius)
  }
  let left_bottom = if zero { left } else { (radius, center_y + radius) }
  let left_top = if zero { left } else { (radius, center_y - radius) }
  let top_left = if zero { top } else { (center_x - radius, radius) }
  let instructions : Array[@paths.Instruction] = [
    M(x=top_right.0, y=top_right.1),
    spark_edge(top_right, right_top, edge_roundness, TopRight),
  ]
  if radius > 0.0 {
    instructions.push(spark_cap(right_top, right_bottom, radius, CapRight))
  }
  instructions.push(
    spark_edge(right_bottom, bottom_right, edge_roundness, RightBottom),
  )
  if radius > 0.0 {
    instructions.push(spark_cap(bottom_right, bottom_left, radius, CapBottom))
  }
  instructions.push(
    spark_edge(bottom_left, left_bottom, edge_roundness, BottomLeft),
  )
  if radius > 0.0 {
    instructions.push(spark_cap(left_bottom, left_top, radius, CapLeft))
  }
  instructions.push(spark_edge(left_top, top_left, edge_roundness, LeftTop))
  if radius > 0.0 {
    instructions.push(spark_cap(top_left, top_right, radius, CapTop))
  }
  instructions.push(Z)
  {
    path: @paths.serialize_instructions(instructions),
    width,
    height,
    transform_origin: "\{fmt(center_x)} \{fmt(center_y)}",
    instructions,
  }
}
