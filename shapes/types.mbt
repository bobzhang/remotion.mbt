// Ported from @remotion/shapes (MIT): the pure `make*` functions.

///|
/// Error raised by the shape functions. The payload is the same message the
/// TypeScript implementation throws.
#derive(Eq, Debug)
pub(all) suberror ShapeError {
  ShapeError(String)
}

///|
pub impl Show for ShapeError with fn output(self, logger) {
  let ShapeError(msg) = self
  logger.write_string(msg)
}

///|
/// Information about a generated shape (TypeScript `ShapeInfo`).
#derive(Eq, Debug)
pub(all) struct ShapeInfo {
  /// The SVG path string.
  path : String
  width : Double
  height : Double
  /// The center of the shape, as `"x y"`, suitable for CSS `transform-origin`.
  transform_origin : String
  instructions : Array[@paths.Instruction]
}

///|
/// Direction of an arrow, triangle or callout pointer.
#derive(Eq, Debug)
pub(all) enum Direction {
  Up
  Down
  Left
  Right
}

///|
fn fmt(x : Double) -> String {
  x.to_string()
}

///|
/// JavaScript `Math.round`: rounds half-way cases towards positive infinity.
fn js_round(x : Double) -> Double {
  if x.is_nan() || x.is_inf() {
    return x
  }
  let r = x.floor()
  if x - r >= 0.5 {
    r + 1.0
  } else {
    r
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
/// Re-raises a `PathError` from the paths package as a `ShapeError`.
fn[T] lift(f : () -> T raise @paths.PathError) -> T raise ShapeError {
  f() catch {
    @paths.PathError(msg) => raise ShapeError(msg)
  }
}
