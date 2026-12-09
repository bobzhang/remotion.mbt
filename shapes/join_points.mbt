///|
fn shorten_vector(x : Double, y : Double, radius : Double) -> (Double, Double) {
  let current_length = (x * x + y * y).sqrt()
  let scaling_factor = (current_length - radius) / current_length
  (x * scaling_factor, y * scaling_factor)
}

///|
fn scale_vector_to_length(
  x : Double,
  y : Double,
  length : Double,
) -> (Double, Double) {
  let current_length = (x * x + y * y).sqrt()
  let scaling_factor = length / current_length
  (x * scaling_factor, y * scaling_factor)
}

///|
priv enum RoundCornerStrategy {
  Arc
  Bezier
}

///|
fn join_points(
  points : Array[(Double, Double)],
  edge_roundness : Double?,
  corner_radius : Double,
  round_corner_strategy : RoundCornerStrategy,
) -> Array[@paths.Instruction] raise ShapeError {
  let result : Array[@paths.Instruction] = []
  for i, point in points {
    let (x, y) = point
    let prev_point_index = if i == 0 { points.length() - 2 } else { i - 1 }
    let prev_point = points[prev_point_index]
    let next_point_index = if i == points.length() - 1 { 1 } else { i + 1 }
    let next_point = points[next_point_index]
    let middle_of_line = ((x + next_point.0) / 2.0, (y + next_point.1) / 2.0)
    let prev_point_middle_of_line = (
      (x + prev_point.0) / 2.0,
      (y + prev_point.1) / 2.0,
    )
    let prev_vector = (x - prev_point.0, y - prev_point.1)
    let next_vector = (next_point.0 - x, next_point.1 - y)
    if i == 0 {
      if edge_roundness is Some(_) {
        result.push(M(x=middle_of_line.0, y=middle_of_line.1))
        continue
      }
      if corner_radius != 0.0 {
        let compute_radius = shorten_vector(
          next_vector.0,
          next_vector.1,
          corner_radius,
        )
        result.push(M(x=compute_radius.0 + x, y=compute_radius.1 + y))
        continue
      }
      result.push(M(x~, y~))
      continue
    }
    // `cornerRadius &&` is truthy for any non-zero, non-NaN number
    if corner_radius != 0.0 &&
      !corner_radius.is_nan() &&
      edge_roundness is Some(_) {
      raise ShapeError(
        "\"cornerRadius\" and \"edgeRoundness\" cannot be specified at the same time.",
      )
    }
    match edge_roundness {
      None => {
        if corner_radius == 0.0 {
          result.push(L(x~, y~))
          continue
        }
        let prev_vector_minus_radius = shorten_vector(
          prev_vector.0,
          prev_vector.1,
          corner_radius,
        )
        let prev_vector_length = scale_vector_to_length(
          prev_vector.0,
          prev_vector.1,
          corner_radius,
        )
        let next_vector_minus_radius = scale_vector_to_length(
          next_vector.0,
          next_vector.1,
          corner_radius,
        )
        let first_draw = (
          prev_point.0 + prev_vector_minus_radius.0,
          prev_point.1 + prev_vector_minus_radius.1,
        )
        result.push(L(x=first_draw.0, y=first_draw.1))
        match round_corner_strategy {
          Arc =>
            result.push(
              RelA(
                rx=corner_radius,
                ry=corner_radius,
                x_axis_rotation=0,
                dx=prev_vector_length.0 + next_vector_minus_radius.0,
                dy=prev_vector_length.1 + next_vector_minus_radius.1,
                large_arc_flag=false,
                sweep_flag=true,
              ),
            )
          Bezier =>
            result.push(
              C(
                x=first_draw.0 +
                  prev_vector_length.0 +
                  next_vector_minus_radius.0,
                y=first_draw.1 +
                  prev_vector_length.1 +
                  next_vector_minus_radius.1,
                cp1x=x,
                cp1y=y,
                cp2x=x,
                cp2y=y,
              ),
            )
        }
      }
      Some(edge_roundness) => {
        let control_point1 = (
          prev_point_middle_of_line.0 + prev_vector.0 * edge_roundness * 0.5,
          prev_point_middle_of_line.1 + prev_vector.1 * edge_roundness * 0.5,
        )
        let control_point2 = (
          middle_of_line.0 - next_vector.0 * edge_roundness * 0.5,
          middle_of_line.1 - next_vector.1 * edge_roundness * 0.5,
        )
        result.push(
          C(
            cp1x=control_point1.0,
            cp1y=control_point1.1,
            cp2x=control_point2.0,
            cp2y=control_point2.1,
            x=middle_of_line.0,
            y=middle_of_line.1,
          ),
        )
      }
    }
  }
  result
}
