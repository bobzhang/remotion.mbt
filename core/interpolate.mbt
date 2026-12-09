// Port of packages/core/src/interpolate.ts

///|
/// What happens when the input is outside of the input range.
#derive(Eq, Debug)
pub(all) enum Extrapolate {
  Extend
  Identity
  Clamp
  Wrap
}

///|
/// How output values are mixed: linearly, or perceptually for scales.
#derive(Eq, Debug)
pub(all) enum InterpolateOutput {
  Linear
  PerceptualScale
}

///|
/// Hint for how string outputs should be interpreted.
#derive(Eq, Debug)
pub(all) enum OutputType {
  FontWeight
  Scale
  Translate
  Rotate
  TransformOrigin
}

///|
fn OutputType::name(self : OutputType) -> String {
  match self {
    FontWeight => "font-weight"
    Scale => "scale"
    Translate => "translate"
    Rotate => "rotate"
    TransformOrigin => "transform-origin"
  }
}

///|
/// One easing for all segments, or one easing per segment.
pub(all) enum EasingOption {
  Single(Easing)
  PerSegment(Array[Easing])
}

///|
/// Options accepted by `interpolate` and friends. All fields are optional.
pub(all) struct InterpolateOptions {
  easing : EasingOption?
  extrapolate_left : Extrapolate?
  extrapolate_right : Extrapolate?
  output : InterpolateOutput?
  output_type : OutputType?
  posterize : Double?
}

///|
/// Builds interpolation options. `easing` and `easings` are mutually
/// exclusive; `easings` gives one easing per segment.
pub fn InterpolateOptions::new(
  easing? : Easing,
  easings? : Array[Easing],
  extrapolate_left? : Extrapolate,
  extrapolate_right? : Extrapolate,
  extrapolate? : Extrapolate,
  output? : InterpolateOutput,
  output_type? : OutputType,
  posterize? : Double,
) -> InterpolateOptions {
  let easing = match (easing, easings) {
    (Some(e), _) => Some(Single(e))
    (None, Some(es)) => Some(PerSegment(es))
    (None, None) => None
  }
  let extrapolate_left = match extrapolate_left {
    Some(_) => extrapolate_left
    None => extrapolate
  }
  let extrapolate_right = match extrapolate_right {
    Some(_) => extrapolate_right
    None => extrapolate
  }
  {
    easing,
    extrapolate_left,
    extrapolate_right,
    output,
    output_type,
    posterize,
  }
}

///|
/// A value that `interpolate_value` can interpolate between.
#derive(Eq, Debug)
pub(all) enum InterpolateValue {
  Num(Double)
  Str(String)
  Bool(Bool)
  Tuple(Array[Double])
}

///|
pub impl Show for InterpolateValue with fn output(self, logger) {
  match self {
    Num(n) => logger.write_string(js_number_to_string(n))
    Str(s) => logger.write_string(s)
    Bool(b) => logger.write_string(b.to_string())
    Tuple(t) => logger.write_string("[" + js_join_numbers(t[:]) + "]")
  }
}

///|
priv suberror UnsupportedStringValue {
  Unsupported(String)
}

///|
fn to_remotion_error(e : Error) -> RemotionError {
  match e {
    Unsupported(m) => TypeError(m)
    RemotionError::TypeError(m) => TypeError(m)
    RemotionError::RangeError(m) => RangeError(m)
    RemotionError::Error(m) => Error(m)
    _ => Error("\{e}")
  }
}

///|
#derive(Eq)
priv enum Kind {
  KScale
  KTranslate
  KRotate
}

///|
fn Kind::name(self : Kind) -> String {
  match self {
    KScale => "scale"
    KTranslate => "translate"
    KRotate => "rotate"
  }
}

///|
priv struct Parsed {
  kind : Kind
  values : FixedArray[Double]
  units : FixedArray[String?]
  dimensions : Int32
  axis_rotation : Bool
}

///|
let angle_units : Array[String] = ["deg", "rad", "grad", "turn"]

///|
let length_units : Array[String] = [
  "%", "cap", "ch", "cm", "cqb", "cqh", "cqi", "cqmax", "cqmin", "cqw", "dvh", "dvw",
  "em", "ex", "ic", "in", "lh", "lvh", "lvw", "mm", "pc", "pt", "px", "q", "rem",
  "rlh", "svh", "svw", "vb", "vh", "vi", "vmax", "vmin", "vw",
]

///|
let transform_origin_keywords : Array[String] = [
  "left", "center", "right", "top", "bottom",
]

///|
/// Matches `^([+-]?(?:\d+\.?\d*|\.\d+))([a-zA-Z%]+)?$`.
fn match_css_number(s : String) -> (String, String?)? {
  let n = s.length()
  let mut i = 0
  if i < n && (s.code_unit_at(i) == '+' || s.code_unit_at(i) == '-') {
    i += 1
  }
  let num_start = i
  let ds = i
  while i < n && is_digit_unit(s.code_unit_at(i)) {
    i += 1
  }
  if i > ds {
    if i < n && s.code_unit_at(i) == '.' {
      i += 1
      while i < n && is_digit_unit(s.code_unit_at(i)) {
        i += 1
      }
    }
  } else {
    if !(i < n && s.code_unit_at(i) == '.') {
      return None
    }
    i += 1
    let fs = i
    while i < n && is_digit_unit(s.code_unit_at(i)) {
      i += 1
    }
    if i == fs {
      return None
    }
  }
  ignore(num_start)
  let num = s.unsafe_substring(start=0, end=i)
  if i == n {
    return Some((num, None))
  }
  let us = i
  while i < n {
    let c = s.code_unit_at(i)
    if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '%' {
      i += 1
    } else {
      return None
    }
  }
  Some((num, Some(s.unsafe_substring(start=us, end=n))))
}

///|
fn parse_component(
  component : String,
  value : String,
) -> (Kind, Double, String?) raise {
  guard match_css_number(component) is Some((num, unit)) else {
    raise Unsupported(
      "Cannot interpolate \"\{value}\" because \"\{component}\" is not a supported scale, translate, or rotate value",
    )
  }
  let number_value = js_number_of_string(num)
  if number_value.is_nan() || number_value.is_inf() {
    raise RemotionError::TypeError(
      "Cannot interpolate \"\{value}\" because \"\{component}\" is not finite",
    )
  }
  match unit {
    None => (KScale, number_value, None)
    Some(u) =>
      if angle_units.contains(u) {
        (KRotate, number_value, Some(u))
      } else if length_units.contains(u) {
        (KTranslate, number_value, Some(u))
      } else {
        raise RemotionError::TypeError(
          "Cannot interpolate \"\{value}\" because \"\{u}\" is not a supported translate or rotate unit",
        )
      }
  }
}

///|
priv struct AxisValue {
  value : Double
  unit : String?
}

///|
let to_center : AxisValue = { value: 50.0, unit: Some("%"), }

///|
fn parse_to_length_percentage(
  component : String,
  value : String,
  allow_percentage : Bool,
) -> AxisValue raise {
  let what = if allow_percentage { "length-percentage" } else { "z length" }
  let err = RemotionError::TypeError(
    "Cannot interpolate \"\{value}\" because \"\{component}\" is not a supported transform-origin \{what}",
  )
  guard match_css_number(component) is Some((num, unit)) else { raise err }
  let number_value = js_number_of_string(num)
  if number_value.is_nan() || number_value.is_inf() {
    raise RemotionError::TypeError(
      "Cannot interpolate \"\{value}\" because \"\{component}\" is not finite",
    )
  }
  match unit {
    Some(u) if length_units.contains(u) && (allow_percentage || u != "%") =>
      { value: number_value, unit: Some(u), }
    _ => raise err
  }
}

///|
/// Keyword options: (is_x_axis, value).
fn keyword_options(keyword : String) -> Array[(Bool, AxisValue)] {
  match keyword {
    "left" => [(true, { value: 0.0, unit: Some("%"), })]
    "right" => [(true, { value: 100.0, unit: Some("%"), })]
    "top" => [(false, { value: 0.0, unit: Some("%"), })]
    "bottom" => [(false, { value: 100.0, unit: Some("%"), })]
    _ => [(true, to_center), (false, to_center)]
  }
}

///|
priv enum ToToken {
  Keyword(String)
  Length(AxisValue)
}

///|
fn parse_to_token(component : String, value : String) -> ToToken raise {
  let lower = component.to_lower()
  if transform_origin_keywords.contains(lower) {
    Keyword(lower)
  } else {
    Length(parse_to_length_percentage(component, value, true))
  }
}

///|
fn parse_to_xy(
  parts : ArrayView[String],
  value : String,
) -> (AxisValue, AxisValue) raise {
  if parts.length() == 1 {
    match parse_to_token(parts[0], value) {
      Length(p) => return (p, to_center)
      Keyword(k) =>
        if k == "top" || k == "bottom" {
          return (to_center, keyword_options(k)[0].1)
        } else {
          return (keyword_options(k)[0].1, to_center)
        }
    }
  }
  let first = parse_to_token(parts[0], value)
  let second = parse_to_token(parts[1], value)
  match (first, second) {
    (Length(a), Length(b)) => (a, b)
    (Keyword(a), Keyword(b)) => {
      for fo in keyword_options(a) {
        for so in keyword_options(b) {
          if fo.0 == so.0 {
            continue
          }
          return if fo.0 { (fo.1, so.1) } else { (so.1, fo.1) }
        }
      }
      raise RemotionError::TypeError(
        "Cannot interpolate \"\{value}\" because \"\{a} \{b}\" is not a valid transform-origin keyword pair",
      )
    }
    (Keyword(k), Length(len)) | (Length(len), Keyword(k)) => {
      let keyword_is_first = first is Keyword(_)
      if k == "left" || k == "right" {
        if !keyword_is_first {
          raise RemotionError::TypeError(
            "Cannot interpolate \"\{value}\" because horizontal transform-origin keywords must come before a length-percentage value",
          )
        }
        return (keyword_options(k)[0].1, len)
      }
      if k == "top" || k == "bottom" {
        return (len, keyword_options(k)[0].1)
      }
      if keyword_is_first {
        (to_center, len)
      } else {
        (len, to_center)
      }
    }
  }
}

///|
fn parse_to_value(output : String, parts : Array[String]) -> Parsed raise {
  let (x, y) = parse_to_xy(parts[0:@cmp.minimum(2, parts.length())], output)
  let z = if parts.length() > 2 {
    parse_to_length_percentage(parts[2], output, false)
  } else {
    { value: 0.0, unit: None, }
  }
  {
    kind: KTranslate,
    values: [x.value, y.value, z.value, 0.0],
    units: [x.unit, y.unit, z.unit, None],
    dimensions: if parts.length() > 2 {
      3
    } else {
      2
    },
    axis_rotation: false,
  }
}

///|
fn parse_axis_rotation(output : String) -> Parsed? raise {
  let parts = js_split_whitespace(output)
  let keyword_axis = if parts.length() == 2 {
    Some(parts[0].to_lower())
  } else {
    None
  }
  if keyword_axis is Some("x" | "y" | "z" as axis) {
    let (kind, angle, unit) = parse_component(parts[1], output)
    if kind != KRotate {
      return None
    }
    let values : FixedArray[Double] = match axis {
      "x" => [1.0, 0.0, 0.0, angle]
      "y" => [0.0, 1.0, 0.0, angle]
      _ => [0.0, 0.0, 1.0, angle]
    }
    return Some({
      kind: KRotate,
      values,
      units: [None, None, None, unit],
      dimensions: 4,
      axis_rotation: true,
    })
  }
  if parts.length() != 4 {
    return None
  }
  let axis = parts[0:3].map(js_number_of_string)
  if !axis.iter().all(fn(v) { !v.is_nan() && !v.is_inf() }) {
    return None
  }
  let (kind, angle, unit) = parse_component(parts[3], output)
  if kind != KRotate {
    return None
  }
  Some({
    kind: KRotate,
    values: [axis[0], axis[1], axis[2], angle],
    units: [None, None, None, unit],
    dimensions: 4,
    axis_rotation: true,
  })
}

///|
fn is_css_number_or_keyword(part : String) -> Bool {
  match_css_number(part) is Some(_) ||
  transform_origin_keywords.contains(part.to_lower())
}

///|
fn parse_string_value(
  output : InterpolateValue,
  output_type : OutputType?,
) -> Parsed raise {
  let output = match output {
    Num(n) => {
      if n.is_nan() || n.is_inf() {
        raise RemotionError::Error(
          "outputRange must contain only finite numbers, but got [\{js_number_to_string(n)}]",
        )
      }
      return {
        kind: KScale,
        values: [n, n, 1.0, 0.0],
        units: [None, None, None, None],
        dimensions: 1,
        axis_rotation: false,
      }
    }
    Str(s) => s
    _ => raise RemotionError::TypeError("Unexpected output value")
  }
  if output_type is Some(TransformOrigin) {
    let parts = js_split_whitespace(output)
    if parts.length() < 1 || parts.length() > 3 || parts[0] == "" {
      raise RemotionError::TypeError(
        "String outputRange values must contain 1 to 3 components, but got \"\{output}\"",
      )
    }
    return parse_to_value(output, parts)
  }
  if parse_axis_rotation(output) is Some(axis_rotation) {
    if output_type is Some(t) && t != Rotate {
      raise RemotionError::TypeError(
        "Cannot interpolate \"\{output}\" as \{t.name()} because it is a rotate value",
      )
    }
    return axis_rotation
  }
  let parts = js_split_whitespace(output)
  if parts.length() < 1 || parts.length() > 3 || parts[0] == "" {
    let msg = "String outputRange values must contain 1 to 3 components, but got \"\{output}\""
    if output_type is None &&
      parts.iter().any(fn(p) { !is_css_number_or_keyword(p) }) {
      raise Unsupported(msg)
    }
    raise RemotionError::TypeError(msg)
  }
  if parts
    .iter()
    .any(fn(p) { transform_origin_keywords.contains(p.to_lower()) }) {
    if output_type is Some(t) {
      raise RemotionError::TypeError(
        "Cannot interpolate \"\{output}\" as \{t.name()} because it is a transform-origin value",
      )
    }
    return parse_to_value(output, parts)
  }
  let parsed = parts.map(fn(p) raise { parse_component(p, output) })
  let kind = parsed[0].0
  for p in parsed {
    if p.0 != kind {
      raise RemotionError::TypeError(
        "Cannot interpolate \"\{output}\" because it mixes \{kind.name()} and \{p.0.name()} values",
      )
    }
  }
  if output_type is Some(t) && t.name() != kind.name() {
    raise RemotionError::TypeError(
      "Cannot interpolate \"\{output}\" as \{t.name()} because it is a \{kind.name()} value",
    )
  }
  let get = fn(i : Int32) -> (Kind, Double, String?)? {
    if i < parsed.length() {
      Some(parsed[i])
    } else {
      None
    }
  }
  if kind == KScale {
    let x = parsed[0].1
    let y = match get(1) {
      Some(p) => p.1
      None => x
    }
    let z = match get(2) {
      Some(p) => p.1
      None => 1.0
    }
    return {
      kind,
      values: [x, y, z, 0.0],
      units: [None, None, None, None],
      dimensions: parsed.length(),
      axis_rotation: false,
    }
  }
  let v = fn(i : Int32) {
    match get(i) {
      Some(p) => p.1
      None => 0.0
    }
  }
  let u = fn(i : Int32) {
    match get(i) {
      Some(p) => p.2
      None => None
    }
  }
  {
    kind,
    values: [v(0), v(1), v(2), 0.0],
    units: [u(0), u(1), u(2), None],
    dimensions: parsed.length(),
    axis_rotation: false,
  }
}

///|
fn stringify_number(value : Double) -> String {
  js_number_to_string(normalize_number(value))
}

///|
fn unit_str(u : String?) -> String {
  match u {
    Some(s) => s
    None => "null"
  }
}

///|
fn serialize_parsed(p : Parsed) -> String {
  if p.axis_rotation {
    return "\{stringify_number(p.values[0])} \{stringify_number(p.values[1])} \{stringify_number(p.values[2])} \{stringify_number(p.values[3])}\{unit_str(p.units[3])}"
  }
  let sb = StringBuilder()
  for i in 0..<p.dimensions {
    if i > 0 {
      sb.write_string(" ")
    }
    sb.write_string(stringify_number(p.values[i]))
    if p.kind != KScale {
      sb.write_string(unit_str(p.units[i]))
    }
  }
  sb.to_string()
}

///|
fn to_signed_area(scale : Double) -> Double {
  if scale == 0.0 {
    0.0
  } else {
    js_sign(scale) * scale * scale
  }
}

///|
fn from_signed_area(area : Double) -> Double {
  if area == 0.0 {
    0.0
  } else {
    js_sign(area) * area.abs().sqrt()
  }
}

///|
fn wrap_into(x : Double, min : Double, max : Double) -> Double {
  let range = max - min
  ((x - min) % range + range) % range + min
}

///|
fn interpolate_function(
  input : Double,
  input_min : Double,
  input_max : Double,
  output_min : Double,
  output_max : Double,
  easing : Easing,
  extrapolate_left : Extrapolate,
  extrapolate_right : Extrapolate,
  output : InterpolateOutput,
) -> Double {
  let mut result = input
  if result < input_min {
    match extrapolate_left {
      Identity => return result
      Clamp => result = input_min
      Wrap => result = wrap_into(result, input_min, input_max)
      Extend => ()
    }
  }
  if result > input_max {
    match extrapolate_right {
      Identity => return result
      Clamp => result = input_max
      Wrap => result = wrap_into(result, input_min, input_max)
      Extend => ()
    }
  }
  if output_min == output_max {
    return output_min
  }
  result = (result - input_min) / (input_max - input_min)
  result = easing.apply(result)
  match output {
    PerceptualScale => {
      let a = to_signed_area(output_min)
      let b = to_signed_area(output_max)
      from_signed_area(result * (b - a) + a)
    }
    Linear => result * (output_max - output_min) + output_min
  }
}

///|
fn find_range(input : Double, input_range : ArrayView[Double]) -> Int32 {
  let mut i = 1
  while i < input_range.length() - 1 {
    if input_range[i] >= input {
      break
    }
    i += 1
  }
  i - 1
}

///|
let default_easing : Easing = Easing::linear()

///|
fn resolve_easing(easing : EasingOption?, segment : Int32) -> Easing {
  match easing {
    None => default_easing
    Some(Single(e)) => e
    Some(PerSegment(es)) => es[segment]
  }
}

///|
fn interpolate_segment(
  input : Double,
  in0 : Double,
  in1 : Double,
  out0 : Double,
  out1 : Double,
  easing : Easing,
  extrapolate_left : Extrapolate,
  extrapolate_right : Extrapolate,
  output : InterpolateOutput,
) -> Double {
  let right = if input > in1 &&
    extrapolate_right == Clamp &&
    easing.should_extend_right {
    Extend
  } else {
    extrapolate_right
  }
  interpolate_function(
    input, in0, in1, out0, out1, easing, extrapolate_left, right, output,
  )
}

///|
fn input_for_interpolation(
  input : Double,
  input_range : ArrayView[Double],
  options : InterpolateOptions,
) -> Double {
  let posterized = match options.posterize {
    None => input
    Some(p) => (input / p).floor() * p
  }
  let input_min = input_range[0]
  let input_max = input_range[input_range.length() - 1]
  if input_range.length() == 1 ||
    !((posterized < input_min && options.extrapolate_left == Some(Wrap)) ||
    (posterized > input_max && options.extrapolate_right == Some(Wrap))) {
    return posterized
  }
  wrap_into(posterized, input_min, input_max)
}

///|
fn interpolate_number(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[Double],
  options : InterpolateOptions,
) -> Double {
  let output = options.output.unwrap_or(Linear)
  if input_range.length() == 1 {
    return output_range[0]
  }
  let extrapolate_left = options.extrapolate_left.unwrap_or(Extend)
  let extrapolate_right = options.extrapolate_right.unwrap_or(Extend)
  let resolved = input_for_interpolation(input, input_range, options)
  let range = find_range(resolved, input_range)
  let easing = resolve_easing(options.easing, range)
  let mut result = interpolate_segment(
    resolved,
    input_range[range],
    input_range[range + 1],
    output_range[range],
    output_range[range + 1],
    easing,
    extrapolate_left,
    extrapolate_right,
    output,
  )
  for segment in 0..<range {
    let previous_easing = resolve_easing(options.easing, segment)
    if !previous_easing.should_extend_right {
      continue
    }
    let previous_end = input_range[segment + 1]
    if resolved <= previous_end {
      continue
    }
    let continued = interpolate_segment(
      resolved,
      input_range[segment],
      previous_end,
      output_range[segment],
      output_range[segment + 1],
      previous_easing,
      extrapolate_left,
      Extend,
      output,
    )
    result += continued - output_range[segment + 1]
  }
  result
}

///|
fn interpolate_string_impl(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[InterpolateValue],
  options : InterpolateOptions,
  output_type : OutputType?,
) -> String raise {
  let initially = output_range.map(fn(o) raise {
    parse_string_value(o, output_type)
  })
  let has_axis_rotation = initially.iter().any(fn(p) { p.axis_rotation })
  let resolved = input_for_interpolation(input, input_range, options)
  let segment_index = if input_range.length() == 1 {
    0
  } else {
    find_range(resolved, input_range)
  }
  let parsed_range = if has_axis_rotation {
    initially.mapi(fn(index, parsed) raise {
      if parsed.kind != KRotate || parsed.axis_rotation {
        return parsed
      }
      if parsed.dimensions != 1 {
        raise RemotionError::TypeError(
          "Cannot interpolate a multi-angle rotate value with an axis rotation",
        )
      }
      let adjacent : Parsed? = if parsed.values[0] == 0.0 {
        if index == 0 {
          initially.iter().find_first(fn(c) { c.axis_rotation })
        } else if index == initially.length() - 1 {
          initially.rev_iter().find_first(fn(c) { c.axis_rotation })
        } else if index == segment_index {
          Some(initially[index + 1])
        } else if index == segment_index + 1 {
          Some(initially[index - 1])
        } else {
          None
        }
      } else {
        None
      }
      let axis : FixedArray[Double] = match adjacent {
        Some(a) if a.axis_rotation => [a.values[0], a.values[1], a.values[2]]
        _ => [0.0, 0.0, 1.0]
      }
      {
        kind: KRotate,
        values: [axis[0], axis[1], axis[2], parsed.values[0]],
        units: [None, None, None, parsed.units[0]],
        dimensions: 4,
        axis_rotation: true,
      }
    })
  } else {
    initially
  }
  if parsed_range.length() == 0 {
    raise RemotionError::Error("outputRange must have at least 1 element")
  }
  let kind = parsed_range[0].kind
  for p in parsed_range {
    if p.kind != kind {
      raise RemotionError::TypeError(
        "Cannot interpolate \{kind.name()} values with \{p.kind.name()} values",
      )
    }
  }
  let mut dimensions = 0
  for p in parsed_range {
    dimensions = @cmp.maximum(dimensions, p.dimensions)
  }
  let units : FixedArray[String?] = [None, None, None, None]
  if kind != KScale {
    for axis in 0..<dimensions {
      if has_axis_rotation && axis < 3 {
        continue
      }
      for p in parsed_range {
        guard p.units[axis] is Some(unit) else { continue }
        match units[axis] {
          None => units[axis] = Some(unit)
          Some(existing) =>
            if existing != unit {
              raise RemotionError::TypeError(
                "Cannot interpolate \{kind.name()} values with different units on axis \{axis + 1}: \{existing} and \{unit}",
              )
            }
        }
      }
      if units[axis] is None {
        raise RemotionError::TypeError(
          "Cannot interpolate \{kind.name()} values because axis \{axis + 1} has no unit",
        )
      }
    }
  }
  let values : FixedArray[Double] = [0.0, 0.0, 0.0, 0.0]
  for axis in 0..<dimensions {
    values[axis] = interpolate_number(
      input,
      input_range,
      parsed_range.map(fn(p) { p.values[axis] })[:],
      options,
    )
  }
  serialize_parsed({
    kind,
    values,
    units,
    dimensions,
    axis_rotation: has_axis_rotation,
  })
}

///|
fn interpolate_font_weight_impl(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[InterpolateValue],
  options : InterpolateOptions,
) -> Double raise {
  let normalized = output_range.map(fn(o) raise {
    let (value, shown) = match o {
      Num(n) => (n, js_number_to_string(n))
      Str(s) => {
        let lower = s.to_lower()
        if lower == "normal" {
          return 400.0
        }
        if lower == "bold" {
          return 700.0
        }
        let v = match match_css_number(s) {
          Some((num, None)) => js_number_of_string(num)
          _ => @double.not_a_number
        }
        (v, s)
      }
      _ => (@double.not_a_number, "\{o}")
    }
    if value.is_nan() || value.is_inf() || value < 1.0 || value > 1000.0 {
      raise RemotionError::TypeError(
        "Cannot interpolate font weight \"\{shown}\". Expected \"normal\", \"bold\", or a number between 1 and 1000",
      )
    }
    value
  })
  interpolate_number(input, input_range, normalized[:], options)
}

///|
fn interpolate_discrete(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[InterpolateValue],
  options : InterpolateOptions,
) -> InterpolateValue raise {
  if input_range.length() == 1 {
    return output_range[0]
  }
  let is_bool = output_range[0] is Bool(_)
  for segment in 0..<(input_range.length() - 1) {
    if !resolve_easing(options.easing, segment).is_step1() {
      raise RemotionError::TypeError(
        if is_bool {
          "Booleans can only be interpolated using Easing.step1"
        } else {
          "Non-numeric strings can only be interpolated using Easing.step1"
        },
      )
    }
  }
  let resolved = input_for_interpolation(input, input_range, options)
  let input_min = input_range[0]
  let input_max = input_range[input_range.length() - 1]
  if resolved < input_min {
    if options.extrapolate_left == Some(Identity) {
      raise RemotionError::TypeError(
        if is_bool {
          "extrapolateLeft: \"identity\" is not supported for booleans"
        } else {
          "extrapolateLeft: \"identity\" is not supported for non-numeric strings"
        },
      )
    }
    return output_range[0]
  }
  if resolved > input_max {
    if options.extrapolate_right == Some(Identity) {
      raise RemotionError::TypeError(
        if is_bool {
          "extrapolateRight: \"identity\" is not supported for booleans"
        } else {
          "extrapolateRight: \"identity\" is not supported for non-numeric strings"
        },
      )
    }
    return output_range[output_range.length() - 1]
  }
  let range = find_range(resolved, input_range)
  if resolved >= input_range[range + 1] {
    output_range[range + 1]
  } else {
    output_range[range]
  }
}

///|
fn interpolate_tuple_impl(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[Array[Double]],
  options : InterpolateOptions,
) -> Array[Double] raise {
  if output_range.length() == 0 {
    raise RemotionError::Error("outputRange must have at least 1 element")
  }
  let dimensions = output_range[0].length()
  if dimensions == 0 {
    raise RemotionError::TypeError(
      "outputRange tuples must contain at least 1 number",
    )
  }
  for o in output_range {
    if o.length() != dimensions {
      raise RemotionError::TypeError(
        "outputRange tuples must all have the same length, but got \{dimensions} and \{o.length()}",
      )
    }
    for v in o {
      if v.is_nan() || v.is_inf() {
        raise RemotionError::TypeError(
          "outputRange tuples must contain only finite numbers, but got [\{js_join_numbers(o[:])}]",
        )
      }
    }
  }
  Array::makei(dimensions, fn(axis) {
    interpolate_number(
      input,
      input_range,
      output_range.map(fn(o) { o[axis] })[:],
      options,
    )
  })
}

///|
fn check_valid_input_range(arr : ArrayView[Double]) -> Unit raise {
  for i in 1..<arr.length() {
    if !(arr[i] > arr[i - 1]) {
      raise RemotionError::Error(
        "inputRange must be strictly monotonically increasing but got [\{js_join_numbers(arr)}]",
      )
    }
  }
}

///|
fn check_infinite_range(name : String, arr : ArrayView[Double]) -> Unit raise {
  if arr.length() < 1 {
    raise RemotionError::Error(name + " must have at least 1 element")
  }
  for e in arr {
    if e.is_nan() || e.is_inf() {
      raise RemotionError::Error(
        "\{name} must contain only finite numbers, but got [\{js_join_numbers(arr)}]",
      )
    }
  }
}

///|
fn validate_common(
  input_range : ArrayView[Double],
  output_length : Int32,
  options : InterpolateOptions,
) -> Unit raise {
  if input_range.length() != output_length {
    raise RemotionError::Error(
      "inputRange (\{input_range.length()}) and outputRange (\{output_length}) must have the same length",
    )
  }
  check_infinite_range("inputRange", input_range)
  check_valid_input_range(input_range)
  if options.easing is Some(PerSegment(es)) {
    let expected = input_range.length() - 1
    if es.length() != expected {
      raise RemotionError::Error(
        "When easing is an array, it must have one entry per segment between keyframes (length inputRange.length - 1 = \{expected}), but got length \{es.length()}",
      )
    }
  }
  if options.posterize is Some(p) && (p.is_nan() || p.is_inf() || p <= 0.0) {
    raise RemotionError::Error(
      "posterize must be a positive finite number, but got \{js_number_to_string(p)}",
    )
  }
}

///|
fn interpolate_value_impl(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[InterpolateValue],
  options : InterpolateOptions,
) -> InterpolateValue raise {
  validate_common(input_range, output_range.length(), options)
  let output_type = options.output_type
  if output_range.iter().any(fn(o) { o is Bool(_) }) {
    if !output_range.iter().all(fn(o) { o is Bool(_) }) {
      raise RemotionError::TypeError(
        "Boolean outputRange must contain only booleans",
      )
    }
    if output_type is Some(_) {
      raise RemotionError::TypeError(
        "Boolean outputRange cannot use outputType",
      )
    }
    return interpolate_discrete(input, input_range, output_range, options)
  }
  if output_type is Some(FontWeight) {
    if !output_range.iter().all(fn(o) { o is (Num(_) | Str(_)) }) {
      raise RemotionError::TypeError(
        "Font weight outputRange must contain only numbers or strings",
      )
    }
    return Num(
      interpolate_font_weight_impl(input, input_range, output_range, options),
    )
  }
  let has_string = output_range.iter().any(fn(o) { o is Str(_) })
  if output_type is Some(t) && t != Scale && !has_string {
    raise RemotionError::TypeError(
      "\{t.name()} outputRange must contain strings with the appropriate CSS units",
    )
  }
  if has_string {
    if !output_range.iter().all(fn(o) { o is (Num(_) | Str(_)) }) {
      raise RemotionError::TypeError(
        "outputRange must contain only numbers, or supported scale, translate, and rotate strings",
      )
    }
    return Str(
      interpolate_string_impl(
        input, input_range, output_range, options, output_type,
      ),
    ) catch {
      error => {
        if !output_range.iter().all(fn(o) { o is Str(_) }) {
          raise error
        }
        let has_non_numeric = output_range
          .iter()
          .any(fn(o) {
            try parse_string_value(o, output_type) catch {
              Unsupported(_) => true
              _ => false
            } noraise {
              _ => false
            }
          })
        if !has_non_numeric {
          raise error
        }
        interpolate_discrete(input, input_range, output_range, options)
      }
    }
  }
  if output_range.iter().all(fn(o) { o is Tuple(_) }) {
    let tuples = output_range.map(fn(o) {
      match o {
        Tuple(t) => t
        _ => []
      }
    })
    return Tuple(interpolate_tuple_impl(input, input_range, tuples[:], options))
  }
  if !output_range.iter().all(fn(o) { o is Num(_) }) {
    raise RemotionError::TypeError(
      "outputRange must contain only numbers, numeric tuples, or supported scale, translate, and rotate strings",
    )
  }
  let nums = output_range.map(fn(o) {
    match o {
      Num(n) => n
      _ => 0.0
    }
  })
  check_infinite_range("outputRange", nums[:])
  Num(interpolate_number(input, input_range, nums[:], options))
}

///|
/// The general form of `interpolate()`: maps `input` from `input_range` onto
/// `output_range`, which may hold numbers, CSS transform strings
/// (`"10px 20px"`, `"45deg"`, `"x 90deg"`, transform-origin values), font
/// weights, booleans or non-numeric strings (held with `Easing::step1`), or
/// numeric tuples.
pub fn interpolate_value(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[InterpolateValue],
  options~ : InterpolateOptions = InterpolateOptions::new(),
) -> InterpolateValue raise RemotionError {
  interpolate_value_impl(input, input_range, output_range, options) catch {
    e => raise to_remotion_error(e)
  }
}

///|
/// `interpolate()` for numbers: maps `input` from `input_range` onto
/// `output_range`.
///
/// ```mbt check
/// test {
///   assert_eq(@core.interpolate(5.0, [0.0, 10.0], [0.0, 100.0]), 50.0)
///   assert_eq(
///     @core.interpolate(20.0, [0.0, 10.0], [0.0, 1.0], extrapolate_right=Clamp),
///     1.0,
///   )
/// }
/// ```
pub fn interpolate(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[Double],
  easing? : Easing,
  easings? : Array[Easing],
  extrapolate_left? : Extrapolate,
  extrapolate_right? : Extrapolate,
  extrapolate? : Extrapolate,
  output? : InterpolateOutput,
  posterize? : Double,
) -> Double raise RemotionError {
  let options = InterpolateOptions::new(
    easing?,
    easings?,
    extrapolate_left?,
    extrapolate_right?,
    extrapolate?,
    output?,
    posterize?,
  )
  // Same checks as the generic dispatch for an all-number output range,
  // without boxing the values.
  (fn() raise {
    validate_common(input_range, output_range.length(), options)
    check_infinite_range("outputRange", output_range)
    interpolate_number(input, input_range, output_range, options)
  })() catch {
    e => raise to_remotion_error(e)
  }
}

///|
/// `interpolate(..., {outputType: 'font-weight'})`: interpolates font weights
/// given as numbers (`"400"`) or keywords (`"normal"`, `"bold"`).
pub fn interpolate_font_weight(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[String],
  easing? : Easing,
  easings? : Array[Easing],
  extrapolate_left? : Extrapolate,
  extrapolate_right? : Extrapolate,
  extrapolate? : Extrapolate,
  posterize? : Double,
) -> Double raise RemotionError {
  let options = InterpolateOptions::new(
    easing?,
    easings?,
    extrapolate_left?,
    extrapolate_right?,
    extrapolate?,
    output_type=FontWeight,
    posterize?,
  )
  match
    interpolate_value(
      input,
      input_range,
      output_range.map(fn(x) { Str(x) })[:],
      options~,
    ) {
    Num(n) => n
    v => abort("unexpected interpolate result \{v}")
  }
}

///|
/// `interpolate()` with string outputs: CSS `scale` / `translate` / `rotate`
/// / `transform-origin` values are interpolated per axis, other strings are
/// held (requires `Easing::step1`).
pub fn interpolate_string(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[String],
  easing? : Easing,
  easings? : Array[Easing],
  extrapolate_left? : Extrapolate,
  extrapolate_right? : Extrapolate,
  output? : InterpolateOutput,
  output_type? : OutputType,
  posterize? : Double,
) -> String raise RemotionError {
  let options = InterpolateOptions::new(
    easing?,
    easings?,
    extrapolate_left?,
    extrapolate_right?,
    output?,
    output_type?,
    posterize?,
  )
  match
    interpolate_value(
      input,
      input_range,
      output_range.map(fn(x) { Str(x) })[:],
      options~,
    ) {
    Str(s) => s
    Num(n) => js_number_to_string(n)
    v => abort("unexpected interpolate result \{v}")
  }
}

///|
/// `interpolate()` with tuple outputs, interpolating each axis separately.
pub fn interpolate_tuple(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[Array[Double]],
  easing? : Easing,
  easings? : Array[Easing],
  extrapolate_left? : Extrapolate,
  extrapolate_right? : Extrapolate,
  output? : InterpolateOutput,
  posterize? : Double,
) -> Array[Double] raise RemotionError {
  let options = InterpolateOptions::new(
    easing?,
    easings?,
    extrapolate_left?,
    extrapolate_right?,
    output?,
    posterize?,
  )
  match
    interpolate_value(
      input,
      input_range,
      output_range.map(fn(x) { Tuple(x) })[:],
      options~,
    ) {
    Tuple(t) => t
    v => abort("unexpected interpolate result \{v}")
  }
}

///|
/// `prepareNumericInterpolation`: validates once and returns a fast
/// interpolator for repeated numeric lookups.
pub fn prepare_numeric_interpolation(
  input_range : Array[Double],
  output_range : Array[Double],
  options~ : InterpolateOptions = InterpolateOptions::new(),
) -> ((Double) -> Double) raise RemotionError {
  let first = if input_range.length() > 0 { input_range[0] } else { 0.0 }
  let options = { ..options, output_type: None, }
  ignore(
    interpolate_value(
      first,
      input_range[:],
      output_range.map(fn(x) { Num(x) })[:],
      options~,
    ),
  )
  fn(input) {
    interpolate_number(input, input_range[:], output_range[:], options)
  }
}
