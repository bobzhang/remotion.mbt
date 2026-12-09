// Port of packages/animation-utils/src/transformation-helpers/interpolate-styles
// (index.tsx, utils.ts and constants.ts). The regular expressions of the
// TypeScript implementation are emulated by hand-written scanners.

///|
/// `ClassifiedValue`: one whitespace-separated part of a CSS value.
priv struct Part {
  color : String?
  number : Double?
  unit : String?
  func : (String, Array[Part])?
}

///|
fn Part::new(
  color? : String,
  number? : Double,
  unit? : String,
  func? : (String, Array[Part]),
) -> Part {
  { color, number, unit, func, }
}

///|
fn is_ascii_digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn is_ascii_letter(c : UInt16) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

///|
/// Emulates `/^([+-]?(?:\d*\.)?\d+(?:[eE][+-]?\d+)?)([a-zA-Z%]*)$/`, returning
/// the number and unit captures.
fn match_number_unit(s : String) -> (String, String)? {
  let n = s.length()
  let mut i = 0
  if i < n && (s.code_unit_at(i) == '+' || s.code_unit_at(i) == '-') {
    i += 1
  }
  let int_start = i
  while i < n && is_ascii_digit(s.code_unit_at(i)) {
    i += 1
  }
  if i < n && s.code_unit_at(i) == '.' {
    // `(?:\d*\.)` must be followed by `\d+`.
    i += 1
    let frac_start = i
    while i < n && is_ascii_digit(s.code_unit_at(i)) {
      i += 1
    }
    if i == frac_start {
      return None
    }
  } else if i == int_start {
    return None
  }
  if i < n && (s.code_unit_at(i) == 'e' || s.code_unit_at(i) == 'E') {
    let mut j = i + 1
    if j < n && (s.code_unit_at(j) == '+' || s.code_unit_at(j) == '-') {
      j += 1
    }
    let exp_start = j
    while j < n && is_ascii_digit(s.code_unit_at(j)) {
      j += 1
    }
    if j > exp_start {
      i = j
    }
  }
  let number_end = i
  while i < n &&
        (is_ascii_letter(s.code_unit_at(i)) || s.code_unit_at(i) == '%') {
    i += 1
  }
  if i != n {
    return None
  }
  Some(
    (
      s.unsafe_substring(start=0, end=number_end),
      s.unsafe_substring(start=number_end, end=n),
    ),
  )
}

///|
/// Whether the first code unit can start a number (`0-9`, `-`, `+`, `.`).
fn starts_like_number(s : String) -> Bool {
  if s.length() == 0 {
    return false
  }
  let c = s.code_unit_at(0)
  is_ascii_digit(c) || c == '-' || c == '+' || c == '.'
}

///|
/// The number/unit classification shared by `classifyArg` and
/// `classifyNonFunctionPart`.
fn classify_number_or_unit(val : String) -> Part {
  if starts_like_number(val) && match_number_unit(val) is Some((num, unit)) {
    let number = @core.js_number_of_string(num)
    return if unit == "" {
      Part::new(number~)
    } else {
      Part::new(number~, unit~)
    }
  }
  Part::new(unit=val)
}

///|
/// `getTrimmed`: trims code units `<= 32` from both ends of `s[start:end]`.
fn get_trimmed(s : String, start : Int32, end : Int32) -> String {
  let mut start = start
  let mut end = end
  while start < end && s.code_unit_at(start).to_int() <= 32 {
    start += 1
  }
  while end > start && s.code_unit_at(end - 1).to_int() <= 32 {
    end -= 1
  }
  s.unsafe_substring(start~, end~)
}

///|
/// `classifyArgsOfFunction`: splits on top-level commas.
fn classify_args_of_function(value : String) -> Array[Part] {
  let result = []
  let mut nested = 0
  let mut start = 0
  let len = value.length()
  for i in 0..<len {
    let code = value.code_unit_at(i)
    if code == '(' {
      nested += 1
    } else if code == ')' {
      nested -= 1
    } else if code == ',' && nested == 0 {
      result.push(classify_number_or_unit(get_trimmed(value, start, i)))
      start = i + 1
    }
  }
  let last = get_trimmed(value, start, len)
  if last != "" {
    result.push(classify_number_or_unit(last))
  }
  result
}

///|
fn is_hex_digit(c : UInt16) -> Bool {
  is_ascii_digit(c) || (c >= 'A' && c <= 'F') || (c >= 'a' && c <= 'f')
}

///|
/// `classifyNonFunctionPart`: hex colors, named colors, numbers with units, or
/// other keywords.
fn classify_non_function_part(token : String) -> Part {
  let c0 = token.code_unit_at(0)
  if c0 == '#' {
    let len = token.length()
    if len == 4 || len == 5 || len == 7 || len == 9 {
      let mut valid = true
      for j in 1..<len {
        if !is_hex_digit(token.code_unit_at(j)) {
          valid = false
          break
        }
      }
      if valid {
        return Part::new(color=token)
      }
    }
  } else if c0 >= 'a' && c0 <= 'z' {
    if @core.color_names.contains(token) {
      return Part::new(color=token)
    }
  }
  classify_number_or_unit(token)
}

///|
let color_function_names : Array[String] = [
  "rgb", "rgba", "hsl", "hsla", "hwb", "oklch", "oklab", "lab", "lch",
]

///|
/// `isColorFunction`: whether `name(args)` matches the color matcher of
/// `name`. The matchers only accept numbers, units, commas, slashes and
/// whitespace, so arguments containing `(` never match; otherwise Remotion
/// core's color parser is used as the matcher.
fn is_color_function(name : String, args : String, full : String) -> Bool {
  if !color_function_names.contains(name) || args.contains("(") {
    return false
  }
  try @core.normalize_color(full) catch {
    _ => false
  } noraise {
    _ => true
  }
}

///|
fn is_function_name_start(c : UInt16) -> Bool {
  is_ascii_letter(c) || c == '-'
}

///|
fn is_function_name_char(c : UInt16) -> Bool {
  is_ascii_letter(c) || is_ascii_digit(c) || c == '-'
}

///|
/// Emulates one `exec` of `/([a-zA-Z-][a-zA-Z0-9-]*)\(([^)]+)\)/g` starting at
/// `from`: returns `(index, end, name, args)` of the leftmost match.
fn next_function(s : String, from : Int32) -> (Int32, Int32, String, String)? {
  let n = s.length()
  let mut i = from
  while i < n {
    if !is_function_name_start(s.code_unit_at(i)) {
      i += 1
      continue
    }
    let mut j = i + 1
    while j < n && is_function_name_char(s.code_unit_at(j)) {
      j += 1
    }
    if j < n && s.code_unit_at(j) == '(' {
      let mut k = j + 1
      while k < n && s.code_unit_at(k) != ')' {
        k += 1
      }
      if k < n && k > j + 1 {
        return Some(
          (
            i,
            k + 1,
            s.unsafe_substring(start=i, end=j),
            s.unsafe_substring(start=j + 1, end=k),
          ),
        )
      }
    }
    // Every start inside `s[i:j]` ends its name at `j` too, so it fails the
    // same way.
    i = j
  }
  None
}

///|
/// Splits `s[start:end]` on code units `<= 32` and classifies each token.
fn push_plain_tokens(
  result : Array[Part],
  s : String,
  start : Int32,
  end : Int32,
) -> Unit {
  let mut cursor = start
  while cursor < end {
    while cursor < end && s.code_unit_at(cursor).to_int() <= 32 {
      cursor += 1
    }
    if cursor >= end {
      break
    }
    let mut token_end = cursor
    while token_end < end && s.code_unit_at(token_end).to_int() > 32 {
      token_end += 1
    }
    result.push(
      classify_non_function_part(
        s.unsafe_substring(start=cursor, end=token_end),
      ),
    )
    cursor = token_end
  }
}

///|
/// `breakDownValueIntoUnitNumberAndFunctions`.
fn break_down(value : CssValue) -> Array[Part] {
  let s = match value {
    Num(n) => return [Part::new(number=n)]
    Str(s) => s
  }
  let result = []
  let mut last = 0
  while next_function(s, last) is Some((index, end, name, args)) {
    push_plain_tokens(result, s, last, index)
    let full = s.unsafe_substring(start=index, end~)
    if is_color_function(name, args, full) {
      result.push(Part::new(color=full))
    } else {
      result.push(Part::new(func=(name, classify_args_of_function(args))))
    }
    last = end
  }
  push_plain_tokens(result, s, last, s.length())
  result
}

///|
/// Per-segment options resolved by `interpolate_styles`.
priv struct Resolved {
  easing : @core.Easing?
  extrapolate_left : @core.Extrapolate
  extrapolate_right : @core.Extrapolate
}

///|
fn same_type_error(
  initial : CssValue,
  final_ : CssValue,
) -> @core.RemotionError {
  TypeError(
    "The start and end values must be of the same type. Start value: \{initial}, end value: \{final_}",
  )
}

///|
/// `interpolatedPropertyPart`.
fn interpolated_property_part(
  input : Double,
  input_range : Array[Double],
  initial_part : Part,
  final_part : Part?,
  initial : CssValue,
  final_ : CssValue,
  options : Resolved,
) -> String raise @core.RemotionError {
  guard final_part is Some(final_part) else {
    raise same_type_error(initial, final_)
  }
  if initial_part.color is Some(start_color) {
    guard final_part.color is Some(end_color) else {
      raise same_type_error(initial, final_)
    }
    return @core.interpolate_colors(
      input,
      input_range,
      [start_color, end_color],
      easing?=options.easing,
    )
  }
  if initial_part.func is Some((name, start_args)) {
    guard final_part.func is Some((end_name, end_args)) && end_name == name else {
      raise same_type_error(initial, final_)
    }
    let parts = []
    for index, start_arg in start_args {
      parts.push(
        interpolated_property_part(
          input,
          input_range,
          start_arg,
          end_args.get(index),
          initial,
          final_,
          options,
        ),
      )
    }
    return "\{name}(\{parts.join(", ")})"
  }
  guard initial_part.number is Some(start_number) else {
    if initial_part.unit != final_part.unit {
      raise TypeError(
        "Non-animatable values cannot be interpolated. Start value: \{initial}, end value: \{final_}",
      )
    }
    return initial_part.unit.unwrap_or("")
  }
  if initial_part.unit != final_part.unit &&
    start_number != 0.0 &&
    final_part.number != Some(0.0) {
    raise TypeError(
      "The units of the start and end values must match. Start value: \{initial}, end value: \{final_}",
    )
  }
  // `finalStylePropertyPart.number || 0`
  let end_number = match final_part.number {
    Some(n) if !n.is_nan() => n
    _ => 0.0
  }
  let interpolated = @core.interpolate(
    input,
    input_range,
    [start_number, end_number],
    easing?=options.easing,
    extrapolate_left=options.extrapolate_left,
    extrapolate_right=options.extrapolate_right,
  )
  let unit = match (initial_part.unit, final_part.unit) {
    (Some(u), _) if u != "" => u
    (_, Some(u)) => u
    _ => ""
  }
  @core.js_number_to_string(interpolated) + unit
}

///|
/// `interpolateProperty`.
fn interpolate_property(
  input : Double,
  input_range : Array[Double],
  initial : CssValue,
  final_ : CssValue,
  options : Resolved,
) -> String raise @core.RemotionError {
  match (initial, final_) {
    (Num(a), Str(_)) | (Str(_), Num(a)) if a != 0.0 =>
      raise same_type_error(initial, final_)
    _ => ()
  }
  let initial_parts = break_down(initial)
  let final_parts = break_down(final_)
  if initial_parts.length() != final_parts.length() {
    raise TypeError(
      "The start and end values must have the same structure. Start value: \{initial}, end value: \{final_}",
    )
  }
  let parts = []
  for index, part in initial_parts {
    parts.push(
      interpolated_property_part(
        input,
        input_range,
        part,
        Some(final_parts[index]),
        initial,
        final_,
        options,
      ),
    )
  }
  parts.join(" ")
}

///|
/// `interpolateStylesFunction`: interpolates every property of `initial`;
/// properties missing from `final_` are kept as-is.
fn interpolate_styles_function(
  input : Double,
  input_range : Array[Double],
  initial : Style,
  final_ : Style,
  options : Resolved,
) -> Style raise @core.RemotionError {
  let result = []
  for entry in initial {
    let (key, initial_value) = entry
    let final_value = final_.iter().find_first(fn(e) { e.0 == key })
    guard final_value is Some((_, final_value)) else {
      result.push(entry)
      continue
    }
    let value = interpolate_property(
      input, input_range, initial_value, final_value, options,
    )
    // Avoid number to be a string
    let number = @core.js_number_of_string(value)
    result.push((key, if number.is_nan() { Str(value) } else { Num(number) }))
  }
  result
}

///|
/// `checkInputRange`.
fn check_input_range(arr : ArrayView[Double]) -> Unit raise @core.RemotionError {
  if arr.length() < 2 {
    raise Error("inputRange must have at least 2 elements")
  }
  for index, value in arr {
    if value.is_inf() {
      raise Error(
        "inputRange must contain only finite numbers, but got [\{@core.js_join_numbers(arr)}]",
      )
    }
    if index > 0 && !(value > arr[index - 1]) {
      raise Error(
        "inputRange must be strictly monotonically non-decreasing but got [\{@core.js_join_numbers(arr)}]",
      )
    }
  }
}

///|
/// `interpolateStyles()`: interpolates between CSS styles.
///
/// `output_styles_range` holds one `Style` per entry of `input_range`. Numbers
/// and the numbers inside strings (`"20px 40px"`, `"scale(1) rotate(20deg)"`)
/// are interpolated with `@core.interpolate`, colors with
/// `@core.interpolate_colors`; non-animatable keywords must be equal. The
/// result has the properties of the segment's start style in their order;
/// properties missing from the end style are copied from the start style.
/// Interpolated values that parse as a JavaScript number become `Num`.
///
/// The optional arguments mirror the TypeScript `options` object: `easing`
/// (for all segments) or `easings` (one per segment), `extrapolate_left`,
/// `extrapolate_right` (default `Extend`) and `posterize`.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
///       [("padding", Str("20px 40px")), ("opacity", Num(0.0))],
///       [("padding", Str("40px 80px")), ("opacity", Num(1.0))],
///     ]),
///     [("padding", Str("30px 60px")), ("opacity", Num(0.5))],
///   )
/// }
/// ```
pub fn interpolate_styles(
  input : Double,
  input_range : ArrayView[Double],
  output_styles_range : ArrayView[Style],
  easing? : @core.Easing,
  easings? : Array[@core.Easing],
  extrapolate_left? : @core.Extrapolate,
  extrapolate_right? : @core.Extrapolate,
  posterize? : Double,
) -> Style raise @core.RemotionError {
  if input_range.length() != output_styles_range.length() {
    raise Error(
      "inputRange (\{input_range.length()}) and outputStylesRange (\{output_styles_range.length()}) must have the same length",
    )
  }
  check_input_range(input_range)
  if output_styles_range.length() < 2 {
    raise Error("outputStyles must have at least 2 elements")
  }
  if posterize is Some(p) && (p.is_nan() || p.is_inf() || p <= 0.0) {
    raise Error(
      "posterize must be a positive finite number, but got \{@core.js_number_to_string(p)}",
    )
  }
  let posterized_input = match posterize {
    None => input
    Some(p) => (input / p).floor() * p
  }
  // Wrap before choosing a segment so the entire keyframe range repeats.
  let input_min = input_range[0]
  let input_max = input_range[input_range.length() - 1]
  let range = input_max - input_min
  let resolved_input = if (
      posterized_input < input_min && extrapolate_left == Some(Wrap)
    ) ||
    (posterized_input > input_max && extrapolate_right == Some(Wrap)) {
    ((posterized_input - input_min) % range + range) % range + input_min
  } else {
    posterized_input
  }
  let mut start_index = input_range.length() - 2
  for index, step in input_range {
    if resolved_input < step {
      start_index = if index == 0 { 0 } else { index - 1 }
      break
    }
  }
  let end_index = start_index + 1
  let segment_easing = match (easing, easings) {
    (Some(e), _) => Some(e)
    (None, Some(es)) => {
      let expected = input_range.length() - 1
      if es.length() != expected {
        raise Error(
          "When easing is an array, it must have one entry per segment between keyframes (length inputRange.length - 1 = \{expected}), but got length \{es.length()}",
        )
      }
      Some(es[start_index])
    }
    (None, None) => None
  }
  interpolate_styles_function(
    resolved_input,
    [input_range[start_index], input_range[end_index]],
    output_styles_range[start_index],
    output_styles_range[end_index],
    {
      easing: segment_easing,
      extrapolate_left: extrapolate_left.unwrap_or(Extend),
      extrapolate_right: extrapolate_right.unwrap_or(Extend),
    },
  )
}
