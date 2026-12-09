///|
// Precision for consider cubic polynom as quadratic one
let cbezier_minmax_epsilon : Double = 0.00000001

///|
// https://github.com/kpym/SVGPathy/blob/acd1a50c626b36d81969f6e98e8602e128ba4302/lib/box.js#L89
fn minmax_q(a0 : Double, a1 : Double, a2 : Double) -> (Double, Double) {
  let min = js_min(a0, a2)
  let max = js_max(a0, a2)
  if (a1 - a0) * (a2 - a1) >= 0.0 {
    // if no extremum in ]0,1[
    return (min, max)
  }
  // check if the extremum E is min or max
  let e = (a0 * a2 - a1 * a1) / (a0 - 2.0 * a1 + a2)
  (js_min(min, e), js_max(max, e))
}

///|
// https://github.com/kpym/SVGPathy/blob/acd1a50c626b36d81969f6e98e8602e128ba4302/lib/box.js#L127
fn minmax_c(
  a0 : Double,
  a1 : Double,
  a2 : Double,
  a3 : Double,
) -> (Double, Double) {
  let k = a0 - 3.0 * a1 + 3.0 * a2 - a3
  // if the polynomial is (almost) quadratic and not cubic
  if k.abs() < cbezier_minmax_epsilon {
    if a0 == a3 && a0 == a1 {
      // no curve, point targeting same location
      return (a0, a3)
    }
    return minmax_q(a0, -0.5 * a0 + 1.5 * a1, a0 - 3.0 * a1 + 3.0 * a2)
  }
  // the reduced discriminant of the derivative
  let t = -a0 * a2 + a0 * a3 - a1 * a2 - a1 * a3 + a1 * a1 + a2 * a2
  // if the polynomial is monotone in [0,1]
  if t <= 0.0 {
    return (js_min(a0, a3), js_max(a0, a3))
  }
  let s = t.sqrt()
  // potential extrema
  let mut min = js_min(a0, a3)
  let mut max = js_max(a0, a3)
  let l = a0 - 2.0 * a1 + a2
  // check local extrema
  for r in [(l + s) / k, (l - s) / k] {
    if r > 0.0 && r < 1.0 {
      // if the extrema is for R in [0,1]
      let q = a0 * (1.0 - r) * (1.0 - r) * (1.0 - r) +
        a1 * 3.0 * (1.0 - r) * (1.0 - r) * r +
        a2 * 3.0 * (1.0 - r) * r * r +
        a3 * r * r * r
      if q < min {
        min = q
      }
      if q > max {
        max = q
      }
    }
  }
  (min, max)
}

///|
/// Computes the bounding box of reduced instructions (only `M`, `L`, `C` and
/// `Z`; see `reduce_instructions`). Exposed as
/// `PathInternals.getBoundingBoxFromInstructions` in TypeScript.
///
/// Raises `PathError` if any other instruction type is encountered.
pub fn get_bounding_box_from_instructions(
  instructions : ArrayView[Instruction],
) -> BoundingBox raise PathError {
  let mut min_x = @double.infinity
  let mut min_y = @double.infinity
  let mut max_x = @double.neg_infinity
  let mut max_y = @double.neg_infinity
  let mut x = 0.0
  let mut y = 0.0
  let mut last_move_x = 0.0
  let mut last_move_y = 0.0
  for seg in instructions {
    match seg {
      M(x=sx, y=sy) | L(x=sx, y=sy) => {
        if seg is M(..) {
          last_move_x = sx
          last_move_y = sy
        }
        if min_x > sx {
          min_x = sx
        }
        if min_y > sy {
          min_y = sy
        }
        if max_x < sx {
          max_x = sx
        }
        if max_y < sy {
          max_y = sy
        }
        x = sx
        y = sy
      }
      C(cp1x~, cp1y~, cp2x~, cp2y~, x=sx, y=sy) => {
        let (cx_min, cx_max) = minmax_c(x, cp1x, cp2x, sx)
        if min_x > cx_min {
          min_x = cx_min
        }
        if max_x < cx_max {
          max_x = cx_max
        }
        let (cy_min, cy_max) = minmax_c(y, cp1y, cp2y, sy)
        if min_y > cy_min {
          min_y = cy_min
        }
        if max_y < cy_max {
          max_y = cy_max
        }
        x = sx
        y = sy
      }
      Z => {
        x = last_move_x
        y = last_move_y
      }
      _ => raise PathError("Unknown instruction \{seg.type_name()}")
    }
  }
  {
    x1: min_x,
    y1: min_y,
    x2: max_x,
    y2: max_y,
    view_box: "\{js_string(min_x)} \{js_string(min_y)} \{js_string(max_x - min_x)} \{js_string(max_y - min_y)}",
    width: max_x - min_x,
    height: max_y - min_y,
  }
}

///|
/// Returns the bounding box of the given path, suitable for calculating the
/// `viewBox` value that you need to pass to an SVG.
/// See https://www.remotion.dev/docs/paths/get-bounding-box
pub fn get_bounding_box(d : StringView) -> BoundingBox raise PathError {
  let parsed = parse_path(d)
  get_bounding_box_from_instructions(reduce_instructions(parsed))
}
