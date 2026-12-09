///|
fn finish_centered_shape(
  instructions : Array[@paths.Instruction],
  center_x : Double,
  center_y : Double,
) -> ShapeInfo raise ShapeError {
  let reduced = @paths.reduce_instructions(instructions)
  let path = lift(() => {
    @paths.reset_path(@paths.serialize_instructions(reduced))
  })
  let bounding_box = lift(() => {
    @paths.get_bounding_box_from_instructions(reduced)
  })
  {
    path,
    width: bounding_box.width,
    height: bounding_box.height,
    transform_origin: "\{fmt(center_x - bounding_box.x1)} \{fmt(center_y - bounding_box.y1)}",
    instructions: lift(() => @paths.parse_path(path)),
  }
}

///|
/// Generates a regular polygon SVG path with `points` corners (at least 3).
///
/// `edge_roundness` rounds the edges using bezier curves; `corner_radius`
/// rounds the corners. They cannot be used together.
/// See https://www.remotion.dev/docs/shapes/make-polygon
pub fn make_polygon(
  points~ : Int32,
  radius~ : Double,
  edge_roundness? : Double,
  corner_radius~ : Double = 0,
) -> ShapeInfo raise ShapeError {
  if points < 3 {
    raise ShapeError("\"points\" should be minimum 3, got \{points}")
  }
  let width = 2.0 * radius
  let height = 2.0 * radius
  let center_x = width / 2.0
  let center_y = height / 2.0
  let degree_increment = @math.PI * 2.0 / points.to_double()
  let d = Array::makei(points, i => {
    let angle = degree_increment * i.to_double() - @math.PI / 2.0
    (center_x + radius * @math.cos(angle), center_y + radius * @math.sin(angle))
  })
  d.push(d[0])
  let instructions = join_points(
    d,
    edge_roundness,
    corner_radius,
    if corner_radius > 0.0 {
      Bezier
    } else {
      Arc
    },
  )
  finish_centered_shape(instructions, center_x, center_y)
}

///|
/// Generates a star SVG path with `points` spikes (at least 3).
///
/// `edge_roundness` rounds the edges using bezier curves; `corner_radius`
/// rounds the corners. They cannot be used together.
/// See https://www.remotion.dev/docs/shapes/make-star
pub fn make_star(
  points~ : Int32,
  inner_radius~ : Double,
  outer_radius~ : Double,
  edge_roundness? : Double,
  corner_radius~ : Double = 0,
) -> ShapeInfo raise ShapeError {
  if points < 3 {
    raise ShapeError("\"points\" should be minimum 3, got \{points}")
  }
  let width = outer_radius * 2.0
  let height = outer_radius * 2.0
  let center_x = width / 2.0
  let center_y = height / 2.0
  let degree_increment = @math.PI * 2.0 / (points * 2).to_double()
  let d = Array::makei(points * 2, i => {
    let radius = if i % 2 == 0 { outer_radius } else { inner_radius }
    let angle = degree_increment * i.to_double() - @math.PI / 2.0
    (center_x + radius * @math.cos(angle), center_y + radius * @math.sin(angle))
  })
  d.push(d[0])
  let instructions = join_points(
    d,
    edge_roundness,
    corner_radius,
    if corner_radius > 0.0 {
      Bezier
    } else {
      Arc
    },
  )
  instructions.push(Z)
  finish_centered_shape(instructions, center_x, center_y)
}

///|
/// Generates an SVG path for a triangle with the same length on all sides,
/// pointing in `direction` (default `Right`).
///
/// `edge_roundness` rounds the edges using bezier curves; `corner_radius`
/// rounds the corners. They cannot be used together.
/// See https://www.remotion.dev/docs/shapes/make-triangle
pub fn make_triangle(
  length~ : Double,
  direction~ : Direction = Right,
  edge_roundness? : Double,
  corner_radius~ : Double = 0,
) -> ShapeInfo raise ShapeError {
  let longer_dimension = length
  let shorter_size = (length * length * 0.75).sqrt() // Calculated on paper
  let points : Array[(Double, Double)] = match direction {
    Up =>
      [
        (longer_dimension / 2.0, 0),
        (0, shorter_size),
        (longer_dimension, shorter_size),
        (longer_dimension / 2.0, 0),
      ]
    Right =>
      [
        (0, 0),
        (0, longer_dimension),
        (shorter_size, longer_dimension / 2.0),
        (0, 0),
      ]
    Down =>
      [
        (0, 0),
        (longer_dimension, 0),
        (longer_dimension / 2.0, shorter_size),
        (0, 0),
      ]
    Left =>
      [
        (shorter_size, 0),
        (shorter_size, longer_dimension),
        (0, longer_dimension / 2.0),
        (shorter_size, 0),
      ]
  }
  let transform_origin_x = match direction {
    Left => shorter_size / 3.0 * 2.0
    Right => shorter_size / 3.0
    Up | Down => longer_dimension / 2.0
  }
  let transform_origin_y = match direction {
    Up => shorter_size / 3.0 * 2.0
    Down => shorter_size / 3.0
    Left | Right => longer_dimension / 2.0
  }
  let instructions = join_points(points, edge_roundness, corner_radius, Bezier)
  instructions.push(Z)
  let vertical = direction is (Up | Down)
  {
    path: @paths.serialize_instructions(instructions),
    instructions,
    width: if vertical {
      length
    } else {
      shorter_size
    },
    height: if vertical {
      shorter_size
    } else {
      length
    },
    transform_origin: "\{fmt(transform_origin_x)} \{fmt(transform_origin_y)}",
  }
}
