// Port of packages/animation-utils/src/transformation-helpers/make-transform
//
// The TypeScript helpers are overloaded on `number | "<number><unit>"`. Here
// every such argument is a `CssValue`: `Num(n)` gets the unit from the
// labelled `unit` (or `unit_x` / `unit_y` / `unit_z`) argument, which defaults
// to the TypeScript default (`deg` for angles, `px` for lengths), while
// `Str(s)` must already end with a valid unit and is used verbatim (unit
// arguments are then ignored). Plain-number parameters (`scale`, `matrix`, the
// rotation axis of `rotate3d`) are `Double`.

///|
/// `checkNumber`: numbers must be finite. `JSON.stringify` of a non-finite
/// number is `null`, hence the message.
fn check_number(
  num : Double,
  param : String,
  api : String,
) -> Unit raise @core.RemotionError {
  if num.is_nan() || num.is_inf() {
    raise @core.RemotionError::TypeError(
      "Argument passed to \"\{api}\" for param \"\{param}\" is null (must be finite)",
    )
  }
}

///|
/// `isUnitWithString` for a string argument: validates that `input` ends with
/// one of `units` and looks like `<number><unit>`.
fn check_unit_string(
  input : String,
  units : Array[String],
) -> Unit raise @core.RemotionError {
  if !units.iter().any(fn(u) { input.has_suffix(u) }) {
    raise @core.RemotionError::Error(
      "input \{input} does not end with a valid unit. Valid units are: \{units.join(", ")}",
    )
  }
  // `/([0-9.]+)([a-z%]+)/`
  let mut found = false
  for i in 0..<(input.length() - 1) {
    let c = input.code_unit_at(i)
    let d = input.code_unit_at(i + 1)
    if ((c >= '0' && c <= '9') || c == '.') &&
      ((d >= 'a' && d <= 'z') || d == '%') {
      found = true
      break
    }
  }
  if !found {
    raise @core.RemotionError::Error(
      "input \{input} is not a valid transform. Must be a number or a string ending in one of the following units: \{length_units.join(", ")}",
    )
  }
}

///|
/// Formats one argument: a validated unit string verbatim, or a finite
/// number followed by `unit`.
fn format_value(
  value : CssValue,
  unit : String,
  units : Array[String],
  param : String,
  api : String,
) -> String raise @core.RemotionError {
  match value {
    Str(s) => {
      check_unit_string(s, units)
      s
    }
    Num(n) => {
      check_number(n, param, api)
      num(n) + unit
    }
  }
}

///|
/// JavaScript `String(n)`.
fn num(n : Double) -> String {
  @core.js_number_to_string(n)
}

///|
/// `makeTransform()`: joins transform functions (the results of the helpers in
/// this package) into a CSS `transform` value.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @animation_utils.make_transform([
///       @animation_utils.scale(2.0),
///       @animation_utils.translate_x(Num(100.0)),
///     ]),
///     "scale(2, 2) translateX(100px)",
///   )
/// }
/// ```
pub fn make_transform(transforms : ArrayView[String]) -> String {
  transforms.join(" ")
}

///|
/// `matrix(a, b, c, d, tx, ty)`. All arguments must be finite.
pub fn matrix(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  tx : Double,
  ty : Double,
) -> String raise @core.RemotionError {
  let args = [a, b, c, d, tx, ty]
  let names = ["a", "b", "c", "d", "tx", "ty"]
  for i, v in args {
    check_number(v, names[i], "matrix")
  }
  "matrix(\{args.map(num).join(", ")})"
}

///|
/// `matrix3d(a1, b1, c1, d1, ..., a4, b4, c4, d4)`. All arguments must be
/// finite.
pub fn matrix3d(
  a1 : Double,
  b1 : Double,
  c1 : Double,
  d1 : Double,
  a2 : Double,
  b2 : Double,
  c2 : Double,
  d2 : Double,
  a3 : Double,
  b3 : Double,
  c3 : Double,
  d3 : Double,
  a4 : Double,
  b4 : Double,
  c4 : Double,
  d4 : Double,
) -> String raise @core.RemotionError {
  let args = [a1, b1, c1, d1, a2, b2, c2, d2, a3, b3, c3, d3, a4, b4, c4, d4]
  let names = [
    "a1", "b1", "c1", "d1", "a2", "b2", "c2", "d2", "a3", "b3", "c3", "d3", "a4",
    "b4", "c4", "d4",
  ]
  for i, v in args {
    check_number(v, names[i], "matrix3d")
  }
  "matrix3d(\{args.map(num).join(", ")})"
}

///|
/// Shared implementation of the single-value helpers.
fn single(
  api : String,
  value : CssValue,
  unit : String,
  units : Array[String],
  param : String,
) -> String raise @core.RemotionError {
  let v = format_value(value, unit, units, param, api)
  "\{api}(\{v})"
}

///|
/// `perspective(length)`: `Num(n)` uses `unit` (default `px`); `Str` must end
/// with a length unit, e.g. `"100px"`.
pub fn perspective(
  length : CssValue,
  unit~ : LengthUnit = Px,
) -> String raise @core.RemotionError {
  single("perspective", length, unit.to_css(), length_units, "length")
}

///|
/// `rotate(angle)`: `Num(n)` uses `unit` (default `deg`); `Str` must end with
/// an angle unit, e.g. `"12rad"`.
pub fn rotate(
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  single("rotate", angle, unit.to_css(), angle_units, "angle")
}

///|
/// `rotate3d(x, y, z, angle)`: rotation around the axis `(x, y, z)`. `angle`
/// is handled like in `rotate`.
pub fn rotate3d(
  x : Double,
  y : Double,
  z : Double,
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  let a = {
    check_number(x, "x", "rotate3d")
    check_number(y, "y", "rotate3d")
    check_number(z, "z", "rotate3d")
    format_value(angle, unit.to_css(), angle_units, "angle", "rotate3d")
  }
  "rotate3d(\{num(x)}, \{num(y)}, \{num(z)}, \{a})"
}

///|
/// `rotateX(angle)`, see `rotate`.
pub fn rotate_x(
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  single("rotateX", angle, unit.to_css(), angle_units, "angle")
}

///|
/// `rotateY(angle)`, see `rotate`.
pub fn rotate_y(
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  single("rotateY", angle, unit.to_css(), angle_units, "angle")
}

///|
/// `rotateZ(angle)`, see `rotate`.
pub fn rotate_z(
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  single("rotateZ", angle, unit.to_css(), angle_units, "angle")
}

///|
/// `scale(x, y)`; `y` defaults to `x`. Always prints both factors.
pub fn scale(x : Double, y~ : Double = x) -> String raise @core.RemotionError {
  {
    check_number(x, "x", "scale")
    check_number(y, "y", "scale")
  }
  "scale(\{num(x)}, \{num(y)})"
}

///|
/// `scale3d(x, y, z)`.
pub fn scale3d(
  x : Double,
  y : Double,
  z : Double,
) -> String raise @core.RemotionError {
  {
    check_number(x, "x", "scale3d")
    check_number(y, "y", "scale3d")
    check_number(z, "z", "scale3d")
  }
  "scale3d(\{num(x)}, \{num(y)}, \{num(z)})"
}

///|
/// Shared implementation of `scaleX` / `scaleY` / `scaleZ`.
fn scale_axis(
  api : String,
  param : String,
  v : Double,
) -> String raise @core.RemotionError {
  check_number(v, param, api)
  "\{api}(\{num(v)})"
}

///|
/// `scaleX(x)`.
pub fn scale_x(x : Double) -> String raise @core.RemotionError {
  scale_axis("scaleX", "x", x)
}

///|
/// `scaleY(y)`.
pub fn scale_y(y : Double) -> String raise @core.RemotionError {
  scale_axis("scaleY", "y", y)
}

///|
/// `scaleZ(z)`.
pub fn scale_z(z : Double) -> String raise @core.RemotionError {
  scale_axis("scaleZ", "z", z)
}

///|
let skew_signatures : String = [
  "skew() supports only the following signatures:", "skew(angle: AngleUnitString): string;",
  "skew(angle: AngleUnitString, angle2: AngleUnitString): string;", "skew(angle: number, unit: AngleUnit): string;",
  "skew(angleX: number, angleY: number): string;", "skew(angleX: number, unitX: AngleUnit, angleY: number, unitY: AngleUnit): string;",
].join("\n")

///|
/// `skew(angle_x, angle_y)`. Covers all TypeScript overloads:
///
/// - `skew(Num(10.0))` is `"skew(10deg, 10deg)"`: the y angle defaults to x,
/// - `skew(Num(10.0), unit_x=Rad)` is `"skew(10rad, 10rad)"`,
/// - `skew(Num(10.0), angle_y=Num(20.0))` is `"skew(10deg, 20deg)"`,
/// - `skew(Num(10.0), angle_y=Num(20.0), unit_x=Deg, unit_y=Rad)` is
///   `"skew(10deg, 20rad)"`; `unit_y` defaults to `unit_x`,
/// - `skew(Str("10rad"))` and `skew(Str("10rad"), angle_y=Str("5deg"))`.
///
/// Mixing `Num` and `Str` raises a `TypeError` listing the signatures.
pub fn skew(
  angle_x : CssValue,
  angle_y? : CssValue,
  unit_x~ : AngleUnit = Deg,
  unit_y~ : AngleUnit = unit_x,
) -> String raise @core.RemotionError {
  let ux = unit_x.to_css()
  let uy = unit_y.to_css()
  let result = match (angle_x, angle_y) {
    (Str(a), None) => {
      check_unit_string(a, angle_units)
      Some("skew(\{a}, \{a})")
    }
    (Num(a), None) => {
      check_number(a, "angle", "skew")
      Some("skew(\{num(a)}\{ux}, \{num(a)}\{ux})")
    }
    (Str(a), Some(Str(b))) => {
      check_unit_string(a, angle_units)
      check_unit_string(b, angle_units)
      Some("skew(\{a}, \{b})")
    }
    (Num(a), Some(Num(b))) => {
      check_number(a, "angle", "skew")
      check_number(b, "angle", "skew")
      Some("skew(\{num(a)}\{ux}, \{num(b)}\{uy})")
    }
    (Str(a), Some(Num(_))) => {
      check_unit_string(a, angle_units)
      None
    }
    (Num(_), Some(Str(_))) => None
  }
  match result {
    Some(s) => s
    None => raise @core.RemotionError::TypeError(skew_signatures)
  }
}

///|
/// `skewX(angle)`, see `rotate`.
pub fn skew_x(
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  single("skewX", angle, unit.to_css(), angle_units, "angle")
}

///|
/// `skewY(angle)`, see `rotate`.
pub fn skew_y(
  angle : CssValue,
  unit~ : AngleUnit = Deg,
) -> String raise @core.RemotionError {
  single("skewY", angle, unit.to_css(), angle_units, "angle")
}

///|
let translate_signatures : String = [
  "translate() supports only the following signatures:", "translate(x: LengthPercentageUnitString)",
  "translate(x: number)", "translate(x: number, y: number)", "translate(translation: number, unit: LengthPercentageUnit)",
  "translate(x: number, unitX: LengthPercentageUnit, y: number, unitY: LengthPercentageUnit): string;",
].join("\n")

///|
/// `translate(x, y)`. Covers all TypeScript overloads:
///
/// - `translate(Num(10.0))` is `"translate(10px)"` (only one value is printed),
/// - `translate(Num(10.0), unit_x=Percent)` is `"translate(10%)"`,
/// - `translate(Num(10.0), y=Num(10.0))` is `"translate(10px, 10px)"`,
/// - `translate(Num(0.0), y=Num(10.0), unit_x=Percent, unit_y=Percent)` is
///   `"translate(0%, 10%)"`; `unit_y` defaults to `unit_x`,
/// - `translate(Str("12rem"))` and `translate(Str("10px"), y=Str("30%"))`.
///
/// Mixing `Num` and `Str` raises a `TypeError` listing the signatures.
pub fn translate(
  x : CssValue,
  y? : CssValue,
  unit_x~ : LengthPercentageUnit = Px,
  unit_y~ : LengthPercentageUnit = unit_x,
) -> String raise @core.RemotionError {
  let ux = unit_x.to_css()
  let uy = unit_y.to_css()
  let units = length_percentage_units
  let result = match (x, y) {
    (Str(a), None) => {
      check_unit_string(a, units)
      Some("translate(\{a})")
    }
    (Num(a), None) => {
      check_number(a, "x", "translate")
      Some("translate(\{num(a)}\{ux})")
    }
    (Num(a), Some(Num(b))) => {
      check_number(a, "x", "translate")
      check_number(b, "y", "translate")
      Some("translate(\{num(a)}\{ux}, \{num(b)}\{uy})")
    }
    (Str(a), Some(Str(b))) => {
      check_unit_string(a, units)
      check_unit_string(b, units)
      Some("translate(\{a}, \{b})")
    }
    (Str(a), Some(Num(_))) => {
      check_unit_string(a, units)
      None
    }
    (Num(_), Some(Str(_))) => None
  }
  match result {
    Some(s) => s
    None => raise @core.RemotionError::TypeError(translate_signatures)
  }
}

///|
/// `translate3d(x, y, z)`. Each value may independently be a `Num` (with the
/// matching unit argument, all defaulting to `px`) or a unit string:
/// `translate3d(Num(10.0), Num(0.0), Num(0.0))` is
/// `"translate3d(10px, 0px, 0px)"`. `unit_z` must be a length unit (no `%`).
pub fn translate3d(
  x : CssValue,
  y : CssValue,
  z : CssValue,
  unit_x~ : LengthPercentageUnit = Px,
  unit_y~ : LengthPercentageUnit = Px,
  unit_z~ : LengthUnit = Px,
) -> String raise @core.RemotionError {
  let units = length_percentage_units
  let parts = [
    format_value(x, unit_x.to_css(), units, "x", "translate3d"),
    format_value(y, unit_y.to_css(), units, "y", "translate3d"),
    format_value(z, unit_z.to_css(), units, "z", "translate3d"),
  ]
  "translate3d(\{parts.join(", ")})"
}

///|
/// `translateX(x)`: `Num(n)` uses `unit` (default `px`); `Str` must end with
/// a length or percentage unit.
pub fn translate_x(
  x : CssValue,
  unit~ : LengthPercentageUnit = Px,
) -> String raise @core.RemotionError {
  single("translateX", x, unit.to_css(), length_percentage_units, "x")
}

///|
/// `translateY(y)`, see `translate_x`.
pub fn translate_y(
  y : CssValue,
  unit~ : LengthPercentageUnit = Px,
) -> String raise @core.RemotionError {
  single("translateY", y, unit.to_css(), length_percentage_units, "y")
}

///|
/// `translateZ(z)`: `Num(n)` uses `unit` (default `px`); `Str` must end with
/// a length unit (no `%`).
pub fn translate_z(
  z : CssValue,
  unit~ : LengthUnit = Px,
) -> String raise @core.RemotionError {
  single("translateZ", z, unit.to_css(), length_units, "z")
}
