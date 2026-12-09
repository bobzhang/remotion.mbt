// Copied from: https://github.com/rveciana/svg-path-properties

///|
/// Mirrors `NoReactInternals.ENABLE_V5_BREAKING_CHANGES` of Remotion v4.
let enable_v5_breaking_changes : Bool = false

///|
fn to_radians(angle : Double) -> Double {
  angle * (@math.PI / 180.0)
}

///|
fn distance(p0 : Point, p1 : Point) -> Double {
  ((p1.x - p0.x) * (p1.x - p0.x) + (p1.y - p0.y) * (p1.y - p0.y)).sqrt()
}

///|
fn angle_between(v0 : Point, v1 : Point) -> Double {
  let p = v0.x * v1.x + v0.y * v1.y
  let n = ((v0.x * v0.x + v0.y * v0.y) * (v1.x * v1.x + v1.y * v1.y)).sqrt()
  let sign = if v0.x * v1.y - v0.y * v1.x < 0.0 { -1.0 } else { 1.0 }
  // Rounding errors can push the cosine slightly outside of [-1, 1]
  sign * @math.acos(js_max(-1.0, js_min(1.0, p / n)))
}

///|
/// JavaScript `Math.max` for two numbers (NaN-propagating).
fn js_max(a : Double, b : Double) -> Double {
  if a.is_nan() || b.is_nan() {
    @double.not_a_number
  } else if a > b {
    a
  } else {
    b
  }
}

///|
/// JavaScript `Math.min` for two numbers (NaN-propagating).
fn js_min(a : Double, b : Double) -> Double {
  if a.is_nan() || b.is_nan() {
    @double.not_a_number
  } else if a < b {
    a
  } else {
    b
  }
}

///|
fn point_on_elliptical_arc(
  p0 : Point,
  rx : Double,
  ry : Double,
  x_axis_rotation : Double,
  large_arc_flag : Bool,
  sweep_flag : Bool,
  p1 : Point,
  t : Double,
) -> Point {
  // In accordance to: http://www.w3.org/TR/SVG/implnote.html#ArcOutOfRangeParameters
  let mut rx = rx.abs()
  let mut ry = ry.abs()
  let x_axis_rotation = (x_axis_rotation % 360.0 + 360.0) % 360.0
  let rad = to_radians(x_axis_rotation)
  // If the endpoints are identical, then this is equivalent to omitting the elliptical arc segment entirely.
  if p0.x == p1.x && p0.y == p1.y {
    return { x: p0.x, y: p0.y, }
  }
  // If rx = 0 or ry = 0 then this arc is treated as a straight line segment joining the endpoints.
  if rx == 0.0 || ry == 0.0 {
    return { x: p0.x + (p1.x - p0.x) * t, y: p0.y + (p1.y - p0.y) * t, }
  }
  // Step #1: Compute transformedPoint
  let dx = (p0.x - p1.x) / 2.0
  let dy = (p0.y - p1.y) / 2.0
  let tp_x = @math.cos(rad) * dx + @math.sin(rad) * dy
  let tp_y = -@math.sin(rad) * dx + @math.cos(rad) * dy
  // Ensure radii are large enough
  let radii_check = tp_x * tp_x / (rx * rx) + tp_y * tp_y / (ry * ry)
  if radii_check > 1.0 {
    rx *= radii_check.sqrt()
    ry *= radii_check.sqrt()
  }
  // Step #2: Compute transformedCenter
  let rx2 = rx * rx
  let ry2 = ry * ry
  let c_square_numerator = rx2 * ry2 - rx2 * (tp_y * tp_y) - ry2 * (tp_x * tp_x)
  let c_square_root_denom = rx2 * (tp_y * tp_y) + ry2 * (tp_x * tp_x)
  let mut c_radicand = c_square_numerator / c_square_root_denom
  // Make sure this never drops below zero because of precision
  c_radicand = if c_radicand < 0.0 { 0.0 } else { c_radicand }
  let c_coef = (if large_arc_flag == sweep_flag { -1.0 } else { 1.0 }) *
    c_radicand.sqrt()
  let tc_x = c_coef * (rx * tp_y / ry)
  let tc_y = c_coef * -(ry * tp_x / rx)
  // Step #3: Compute center
  let center_x = @math.cos(rad) * tc_x -
    @math.sin(rad) * tc_y +
    (p0.x + p1.x) / 2.0
  let center_y = @math.sin(rad) * tc_x +
    @math.cos(rad) * tc_y +
    (p0.y + p1.y) / 2.0
  // Step #4: Compute start/sweep angles
  let start_vector = { x: (tp_x - tc_x) / rx, y: (tp_y - tc_y) / ry, }
  let start_angle = angle_between({ x: 1.0, y: 0.0, }, start_vector)
  let end_vector = { x: (-tp_x - tc_x) / rx, y: (-tp_y - tc_y) / ry, }
  let mut sweep_angle = angle_between(start_vector, end_vector)
  if !sweep_flag && sweep_angle > 0.0 {
    sweep_angle -= 2.0 * @math.PI
  } else if sweep_flag && sweep_angle < 0.0 {
    sweep_angle += 2.0 * @math.PI
  }
  // We use % instead of `mod(..)` because we want it to be -360deg to 360deg(but actually in radians)
  sweep_angle = sweep_angle % (2.0 * @math.PI)
  // From http://www.w3.org/TR/SVG/implnote.html#ArcParameterizationAlternatives
  let angle = start_angle + sweep_angle * t
  let ellipse_component_x = rx * @math.cos(angle)
  let ellipse_component_y = ry * @math.sin(angle)
  {
    x: @math.cos(rad) * ellipse_component_x -
    @math.sin(rad) * ellipse_component_y +
    center_x,
    y: @math.sin(rad) * ellipse_component_x +
    @math.cos(rad) * ellipse_component_y +
    center_y,
  }
}

///|
fn approximate_arc_length_of_curve(
  resolution : Int32,
  point_on_curve : (Double) -> Point,
) -> Double {
  let mut resultant_arc_length = 0.0
  let mut prev_point = point_on_curve(0.0)
  for i in 0..<resolution {
    let t = js_min(
      js_max(i.to_double() * (1.0 / resolution.to_double()), 0.0),
      1.0,
    )
    let next_point = point_on_curve(t)
    resultant_arc_length += distance(prev_point, next_point)
    prev_point = next_point
  }
  // Last stretch to the endpoint
  let next_point = point_on_curve(1.0)
  resultant_arc_length += distance(prev_point, next_point)
  resultant_arc_length
}

///|
fn make_arc(
  x0 : Double,
  y0 : Double,
  rx : Double,
  ry : Double,
  x_axis_rotate : Double,
  large_arc_flag : Bool,
  sweep_flag : Bool,
  x1 : Double,
  y1 : Double,
) -> Properties {
  let p0 = { x: x0, y: y0, }
  let p1 = { x: x1, y: y1, }
  let length = approximate_arc_length_of_curve(300, t => {
    point_on_elliptical_arc(
      p0, rx, ry, x_axis_rotate, large_arc_flag, sweep_flag, p1, t,
    )
  })
  let point_at_length = (fraction_length : Double) => {
    let fraction_length = if fraction_length < 0.0 {
      0.0
    } else if fraction_length > length {
      length
    } else {
      fraction_length
    }
    point_on_elliptical_arc(
      p0,
      rx,
      ry,
      x_axis_rotate,
      large_arc_flag,
      sweep_flag,
      p1,
      fraction_length / length,
    )
  }
  {
    total_length: length,
    point_at_length,
    tangent_at_length: fraction_length => {
      let fraction_length = if fraction_length < 0.0 {
        0.0
      } else if fraction_length > length {
        length
      } else {
        fraction_length
      }
      let point_dist = 0.05 // needs testing
      let p1 = point_at_length(fraction_length)
      let p2 = if fraction_length < length - point_dist {
        point_at_length(fraction_length + point_dist)
      } else {
        point_at_length(fraction_length - point_dist)
      }
      let x_dist = p2.x - p1.x
      let y_dist = p2.y - p1.y
      let dist = (x_dist * x_dist + y_dist * y_dist).sqrt()
      // In v4, arc tangents point against the direction of travel.
      // v5 makes them point forward, like lines and Bézier curves.
      let forward = if fraction_length < length - point_dist {
        1.0
      } else {
        -1.0
      }
      let sign = if enable_v5_breaking_changes { forward } else { -forward }
      { x: sign * x_dist / dist, y: sign * y_dist / dist, }
    },
  }
}
