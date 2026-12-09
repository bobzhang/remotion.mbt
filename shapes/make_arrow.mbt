///|
fn unit_dir(from : (Double, Double), to : (Double, Double)) -> (Double, Double) {
  let dx = to.0 - from.0
  let dy = to.1 - from.1
  let len = (dx * dx + dy * dy).sqrt()
  if len == 0.0 {
    (0, 0)
  } else {
    (dx / len, dy / len)
  }
}

///|
fn build_arrow_path(
  points : Array[(Double, Double)],
  rounded_indices : Array[Int32],
  corner_radius : Double,
) -> Array[@paths.Instruction] {
  let n = points.length()
  if corner_radius == 0.0 {
    let result : Array[@paths.Instruction] = [M(x=points[0].0, y=points[0].1)]
    for p in points[1:] {
      result.push(L(x=p.0, y=p.1))
    }
    result.push(Z)
    return result
  }
  // Corner 0 is always rounded — start at its depart point
  let d0 = unit_dir(points[0], points[1])
  let start_x = points[0].0 + d0.0 * corner_radius
  let start_y = points[0].1 + d0.1 * corner_radius
  let instrs : Array[@paths.Instruction] = [M(x=start_x, y=start_y)]
  for i in 1..<n {
    let curr = points[i]
    if rounded_indices.contains(i) {
      let prev = points[i - 1]
      let next = points[(i + 1) % n]
      let d_in = unit_dir(prev, curr)
      let d_out = unit_dir(curr, next)
      instrs.push(
        L(x=curr.0 - d_in.0 * corner_radius, y=curr.1 - d_in.1 * corner_radius),
      )
      instrs.push(
        C(
          cp1x=curr.0,
          cp1y=curr.1,
          cp2x=curr.0,
          cp2y=curr.1,
          x=curr.0 + d_out.0 * corner_radius,
          y=curr.1 + d_out.1 * corner_radius,
        ),
      )
    } else {
      instrs.push(L(x=curr.0, y=curr.1))
    }
  }
  // Close back to corner 0 (rounded)
  let d_in0 = unit_dir(points[n - 1], points[0])
  instrs.push(
    L(
      x=points[0].0 - d_in0.0 * corner_radius,
      y=points[0].1 - d_in0.1 * corner_radius,
    ),
  )
  instrs.push(
    C(
      cp1x=points[0].0,
      cp1y=points[0].1,
      cp2x=points[0].0,
      cp2y=points[0].1,
      x=start_x,
      y=start_y,
    ),
  )
  instrs.push(Z)
  instrs
}

///|
/// Generates an SVG path for an arrow shape.
///
/// Defaults: `length` 300, `head_width` 185, `head_length` 120,
/// `shaft_width` 80, `direction` `Right`, `corner_radius` 0.
/// Raises `ShapeError` for non-positive dimensions, `head_width <
/// shaft_width` or `head_length > length`.
/// See https://www.remotion.dev/docs/shapes/make-arrow
pub fn make_arrow(
  length~ : Double = 300,
  head_width~ : Double = 185,
  head_length~ : Double = 120,
  shaft_width~ : Double = 80,
  direction~ : Direction = Right,
  corner_radius~ : Double = 0,
) -> ShapeInfo raise ShapeError {
  if length <= 0.0 ||
    head_width <= 0.0 ||
    head_length <= 0.0 ||
    shaft_width <= 0.0 {
    raise ShapeError(
      "All dimension parameters (\"length\", \"headWidth\", \"headLength\", \"shaftWidth\") must be positive numbers",
    )
  }
  if head_width < shaft_width {
    raise ShapeError(
      "\"headWidth\" must be greater than or equal to \"shaftWidth\", got headWidth=\{fmt(head_width)} and shaftWidth=\{fmt(shaft_width)}",
    )
  }
  if head_length > length {
    raise ShapeError(
      "\"headLength\" must be less than or equal to \"length\", got headLength=\{fmt(head_length)} and length=\{fmt(length)}",
    )
  }
  let shaft_top = (head_width - shaft_width) / 2.0
  let shaft_bottom = shaft_top + shaft_width
  let shaft_end = length - head_length
  // Points for a right-pointing arrow (clockwise from top-left of shaft)
  let right_points : Array[(Double, Double)] = [
    (0, shaft_top),
    (shaft_end, shaft_top),
    (shaft_end, 0),
    (length, head_width / 2.0),
    (shaft_end, head_width),
    (shaft_end, shaft_bottom),
    (0, shaft_bottom),
  ]
  let (points, width, height) = match direction {
    Right => (right_points, length, head_width)
    // Mirror x: x -> length - x
    Left => (right_points.map(p => (length - p.0, p.1)), length, head_width)
    // Rotate 90° clockwise: swap axes so the tip points down
    Down =>
      (
        [
          (shaft_top, 0),
          (shaft_bottom, 0),
          (shaft_bottom, shaft_end),
          (head_width, shaft_end),
          (head_width / 2.0, length),
          (0, shaft_end),
          (shaft_top, shaft_end),
        ],
        head_width,
        length,
      )
    // up: mirror of down (y -> length - y)
    Up =>
      (
        [
          (shaft_top, length),
          (shaft_bottom, length),
          (shaft_bottom, head_length),
          (head_width, head_length),
          (head_width / 2.0, 0),
          (0, head_length),
          (shaft_top, head_length),
        ],
        head_width,
        length,
      )
  }
  // Round the back corners and all 3 arrowhead tips, but not the inner
  // shaft-to-head junctions so the shaft edges stay straight.
  let rounded_indices = match direction {
    Right | Left => [0, 2, 3, 4, 6]
    Up | Down => [0, 1, 3, 4, 5]
  }
  let instructions = build_arrow_path(points, rounded_indices, corner_radius)
  {
    path: @paths.serialize_instructions(instructions),
    instructions,
    width,
    height,
    transform_origin: "\{fmt(width / 2.0)} \{fmt(height / 2.0)}",
  }
}
