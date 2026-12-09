// Copied from: https://github.com/rveciana/svg-path-properties

///|
/// Length / point / tangent functions of a single path segment
/// (the `Properties` interface of the TypeScript version).
priv struct Properties {
  total_length : Double
  point_at_length : (Double) -> Point
  tangent_at_length : (Double) -> Point
}

///|
fn make_linear_position(
  x0 : Double,
  x1 : Double,
  y0 : Double,
  y1 : Double,
) -> Properties {
  let length = ((x0 - x1) * (x0 - x1) + (y0 - y1) * (y0 - y1)).sqrt()
  {
    total_length: length,
    point_at_length: pos => {
      let mut fraction = pos / length
      fraction = if fraction.is_nan() { 1.0 } else { fraction }
      let new_delta_x = (x1 - x0) * fraction
      let new_delta_y = (y1 - y0) * fraction
      { x: x0 + new_delta_x, y: y0 + new_delta_y, }
    },
    tangent_at_length: _ => {
      let module_ = ((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)).sqrt()
      { x: (x1 - x0) / module_, y: (y1 - y0) / module_, }
    },
  }
}

///|
fn cubic_point(
  xs : FixedArray[Double],
  ys : FixedArray[Double],
  t : Double,
) -> Point {
  let x = (1.0 - t) * (1.0 - t) * (1.0 - t) * xs[0] +
    3.0 * (1.0 - t) * (1.0 - t) * t * xs[1] +
    3.0 * (1.0 - t) * t * t * xs[2] +
    t * t * t * xs[3]
  let y = (1.0 - t) * (1.0 - t) * (1.0 - t) * ys[0] +
    3.0 * (1.0 - t) * (1.0 - t) * t * ys[1] +
    3.0 * (1.0 - t) * t * t * ys[2] +
    t * t * t * ys[3]
  { x, y, }
}

///|
fn get_cubic_arc_length(
  sx : FixedArray[Double],
  sy : FixedArray[Double],
  t : Double,
) -> Double {
  let v0x = 3.0 * (sx[1] - sx[0])
  let v1x = 3.0 * (sx[2] - sx[1])
  let v2x = 3.0 * (sx[3] - sx[2])
  let v0y = 3.0 * (sy[1] - sy[0])
  let v1y = 3.0 * (sy[2] - sy[1])
  let v2y = 3.0 * (sy[3] - sy[2])
  let n = 20
  let z = t / 2.0
  let mut sum = 0.0
  for i in 0..<n {
    let corrected_t = z * t_values_20[i] + z
    let mt = 1.0 - corrected_t
    let xbase = mt * mt * v0x +
      2.0 * mt * corrected_t * v1x +
      corrected_t * corrected_t * v2x
    let ybase = mt * mt * v0y +
      2.0 * mt * corrected_t * v1y +
      corrected_t * corrected_t * v2y
    sum += c_values_20[i] * (xbase * xbase + ybase * ybase).sqrt()
  }
  z * sum
}

///|
fn quadratic_point(
  xs : FixedArray[Double],
  ys : FixedArray[Double],
  t : Double,
) -> Point {
  let x = (1.0 - t) * (1.0 - t) * xs[0] +
    2.0 * (1.0 - t) * t * xs[1] +
    t * t * xs[2]
  let y = (1.0 - t) * (1.0 - t) * ys[0] +
    2.0 * (1.0 - t) * t * ys[1] +
    t * t * ys[2]
  { x, y, }
}

///|
fn cubic_derivative(
  xs : FixedArray[Double],
  ys : FixedArray[Double],
  t : Double,
) -> Point {
  let v0x = 3.0 * (xs[1] - xs[0])
  let v1x = 3.0 * (xs[2] - xs[1])
  let v2x = 3.0 * (xs[3] - xs[2])
  let v0y = 3.0 * (ys[1] - ys[0])
  let v1y = 3.0 * (ys[2] - ys[1])
  let v2y = 3.0 * (ys[3] - ys[2])
  let mt = 1.0 - t
  {
    x: mt * mt * v0x + 2.0 * mt * t * v1x + t * t * v2x,
    y: mt * mt * v0y + 2.0 * mt * t * v1y + t * t * v2y,
  }
}

///|
fn get_quadratic_arc_length(
  xs : FixedArray[Double],
  ys : FixedArray[Double],
  t : Double,
) -> Double {
  let ax = xs[0] - 2.0 * xs[1] + xs[2]
  let ay = ys[0] - 2.0 * ys[1] + ys[2]
  let bx = 2.0 * xs[1] - 2.0 * xs[0]
  let by = 2.0 * ys[1] - 2.0 * ys[0]
  let a = 4.0 * (ax * ax + ay * ay)
  let b_ = 4.0 * (ax * bx + ay * by)
  let c_ = bx * bx + by * by
  if a == 0.0 {
    return t *
      ((xs[2] - xs[0]) * (xs[2] - xs[0]) + (ys[2] - ys[0]) * (ys[2] - ys[0])).sqrt()
  }
  let b = b_ / (2.0 * a)
  let c = c_ / a
  let u = t + b
  let k = c - b * b
  let uuk = if u * u + k > 0.0 { (u * u + k).sqrt() } else { 0.0 }
  let bbk = if b * b + k > 0.0 { (b * b + k).sqrt() } else { 0.0 }
  let term = if b + (b * b + k).sqrt() == 0.0 {
    0.0
  } else {
    k * @math.ln(((u + uuk) / (b + bbk)).abs())
  }
  a.sqrt() / 2.0 * (u * uuk - b * bbk + term)
}

///|
fn quadratic_derivative(
  xs : FixedArray[Double],
  ys : FixedArray[Double],
  t : Double,
) -> Point {
  {
    x: (1.0 - t) * 2.0 * (xs[1] - xs[0]) + t * 2.0 * (xs[2] - xs[1]),
    y: (1.0 - t) * 2.0 * (ys[1] - ys[0]) + t * 2.0 * (ys[2] - ys[1]),
  }
}

///|
fn t2length(
  length : Double,
  total_length : Double,
  func : (Double) -> Double,
) -> Double {
  let mut error = 1.0
  let mut t = length / total_length
  let mut step = (length - func(t)) / total_length
  let mut num_iterations = 0
  while error > 0.001 {
    let increased_t_length = func(t + step)
    let increased_t_error = (length - increased_t_length).abs() / total_length
    if increased_t_error < error {
      error = increased_t_error
      t += step
    } else {
      let decreased_t_length = func(t - step)
      let decreased_t_error = (length - decreased_t_length).abs() / total_length
      if decreased_t_error < error {
        error = decreased_t_error
        t -= step
      } else {
        step /= 2.0
      }
    }
    num_iterations += 1
    if num_iterations > 500 {
      break
    }
  }
  t
}

///|
fn normalize_tangent(derivative : Point) -> Point {
  let mdl = (derivative.x * derivative.x + derivative.y * derivative.y).sqrt()
  if mdl > 0.0 {
    { x: derivative.x / mdl, y: derivative.y / mdl, }
  } else {
    { x: 0.0, y: 0.0, }
  }
}

///|
/// A Bézier curve, with the `getC` / `getD` accessors used for smooth curves.
priv struct Curve {
  props : Properties
  c : Point
  d : Point
}

///|
fn make_quadratic(
  start_x : Double,
  start_y : Double,
  cpx : Double,
  cpy : Double,
  x : Double,
  y : Double,
) -> Curve {
  let xs : FixedArray[Double] = [start_x, cpx, x, 0.0]
  let ys : FixedArray[Double] = [start_y, cpy, y, 0.0]
  let length = get_quadratic_arc_length(xs, ys, 1.0)
  let props = {
    total_length: length,
    point_at_length: len => {
      let t = t2length(len, length, i => get_quadratic_arc_length(xs, ys, i))
      quadratic_point(xs, ys, t)
    },
    tangent_at_length: len => {
      let t = t2length(len, length, i => get_quadratic_arc_length(xs, ys, i))
      normalize_tangent(quadratic_derivative(xs, ys, t))
    },
  }
  { props, c: { x, y, }, d: { x: 0.0, y: 0.0, }, }
}

///|
fn make_cubic(
  start_x : Double,
  start_y : Double,
  cp1x : Double,
  cp1y : Double,
  cp2x : Double,
  cp2y : Double,
  x : Double,
  y : Double,
) -> Curve {
  let sx : FixedArray[Double] = [start_x, cp1x, cp2x, x]
  let sy : FixedArray[Double] = [start_y, cp1y, cp2y, y]
  let length = get_cubic_arc_length(sx, sy, 1.0)
  let props = {
    total_length: length,
    point_at_length: len => {
      let t = t2length(len, length, i => get_cubic_arc_length(sx, sy, i))
      cubic_point(sx, sy, t)
    },
    tangent_at_length: len => {
      let t = t2length(len, length, i => get_cubic_arc_length(sx, sy, i))
      normalize_tangent(cubic_derivative(sx, sy, t))
    },
  }
  { props, c: { x: cp2x, y: cp2y, }, d: { x, y, }, }
}
