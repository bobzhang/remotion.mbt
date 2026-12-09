///|
/// Easing option for `interpolate_paths`: either one easing function for
/// all keyframe segments, or one per segment (`input_range.length() - 1`).
pub(all) enum InterpolateEasing {
  Single((Double) -> Double)
  PerSegment(Array[(Double) -> Double])
}

///|
fn js_join_numbers(arr : ArrayView[Double]) -> String {
  arr.iter().map(js_string).collect().join(",")
}

///|
fn resolve_easing(
  easing : InterpolateEasing?,
  segment_index : Int32,
) -> (Double) -> Double {
  match easing {
    None => x => x
    Some(Single(f)) => f
    Some(PerSegment(fs)) => fs[segment_index]
  }
}

///|
fn wrap_input(
  result : Double,
  input_min : Double,
  input_max : Double,
) -> Double {
  let range = input_max - input_min
  ((result - input_min) % range + range) % range + input_min
}

///|
/// Port of `interpolateFunction` of Remotion core for a single segment
/// (linear output only).
fn interpolate_segment(
  input : Double,
  input_min : Double,
  input_max : Double,
  output_min : Double,
  output_max : Double,
  easing : (Double) -> Double,
  extrapolate_left : ExtrapolateType,
  extrapolate_right : ExtrapolateType,
) -> Double {
  let mut result = input
  if result < input_min {
    match extrapolate_left {
      Clamp => result = input_min
      Wrap => result = wrap_input(result, input_min, input_max)
      Extend => ()
    }
  }
  if result > input_max {
    match extrapolate_right {
      Clamp => result = input_max
      Wrap => result = wrap_input(result, input_min, input_max)
      Extend => ()
    }
  }
  if output_min == output_max {
    return output_min
  }
  result = (result - input_min) / (input_max - input_min)
  result = easing(result)
  result * (output_max - output_min) + output_min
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
/// Port of `interpolateNumber` of Remotion core (without the
/// `remotionShouldExtendRight` easing flag).
fn interpolate_number(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[Double],
  easing : InterpolateEasing?,
  extrapolate_left : ExtrapolateType,
  extrapolate_right : ExtrapolateType,
  posterize : Double?,
) -> Double {
  if input_range.length() == 1 {
    return output_range[0]
  }
  let posterized = match posterize {
    None => input
    Some(p) => (input / p).floor() * p
  }
  let input_min = input_range[0]
  let input_max = input_range[input_range.length() - 1]
  let resolved_input = if (posterized < input_min && extrapolate_left == Wrap) ||
    (posterized > input_max && extrapolate_right == Wrap) {
    // Wrap before choosing a segment so the entire keyframe range repeats.
    wrap_input(posterized, input_min, input_max)
  } else {
    posterized
  }
  let range = find_range(resolved_input, input_range)
  interpolate_segment(
    resolved_input,
    input_range[range],
    input_range[range + 1],
    output_range[range],
    output_range[range + 1],
    resolve_easing(easing, range),
    extrapolate_left,
    extrapolate_right,
  )
}

///|
/// Emulates `Number(number.toPrecision(15))`.
fn round_to_15_significant_digits(x : Double) -> Double {
  if x == 0.0 || x.is_nan() || x.is_inf() {
    return x
  }
  // Decompose the shortest round-trip representation into digits/exponent.
  let s = js_string(x.abs())
  let s_chars = s.to_array()
  let (mantissa, exp_part) = match s.find("e") {
    Some(i) =>
      (
        String::from_array(s_chars[0:i]),
        js_number(String::from_array(s_chars[i + 1:])).to_int(),
      )
    None => (s, 0)
  }
  let int_part_len = match mantissa.find(".") {
    Some(i) => i
    None => mantissa.length()
  }
  let all_digits = mantissa.replace_all(old=".", new="")
  // strip leading zeros
  let chars = all_digits.to_array()
  let mut lead = 0
  while lead < chars.length() - 1 && chars[lead] == '0' {
    lead += 1
  }
  let digits = chars[lead:].to_owned()
  // value = 0.d1d2d3... * 10^(decimal_exponent)
  let decimal_exponent = int_part_len - lead + exp_part
  if digits.length() <= 15 {
    return x
  }
  let mut kept = 0L
  for c in digits[0:15] {
    kept = kept * 10L + (c.to_int() - '0'.to_int()).to_int64()
  }
  // Compare the exact value of |x| with the midpoint (kept + 0.5) * 10^(E-15)
  // so that ties of the shortest representation are resolved like
  // `toPrecision`, which works on the exact binary value.
  let bits = x.abs().reinterpret_as_uint64()
  let exp_bits = ((bits >> 52) & 0x7FFUL).to_int()
  let frac = bits & ((1UL << 52) - 1UL)
  let (m, e) = if exp_bits == 0 {
    (frac, -1074)
  } else {
    (frac | (1UL << 52), exp_bits - 1075)
  }
  let mut lhs = @bigint.BigInt::from_uint64(m)
  let mut rhs = @bigint.BigInt::from_int64(kept * 10L + 5L)
  if e >= 0 {
    lhs = lhs << e
  } else {
    rhs = rhs << -e
  }
  let p = decimal_exponent - 16
  let ten = @bigint.BigInt::from_int(10)
  if p >= 0 {
    rhs = rhs * ten.pow(@bigint.BigInt::from_int(p))
  } else {
    lhs = lhs * ten.pow(@bigint.BigInt::from_int(-p))
  }
  if lhs.compare(rhs) >= 0 {
    kept += 1L
  }
  let v = js_number("\{kept}e\{decimal_exponent - 15}")
  if x < 0.0 {
    -v
  } else {
    v
  }
}

///|
/// Removes floating-point artifacts without rounding small coordinates to
/// zero. Emulates
/// `path.replace(/-?\d*\.?\d+(?:e[+-]?\d+)?/gi, ...)`.
fn normalize_interpolated_path(path : String) -> String {
  let chars = path.to_array()
  let n = chars.length()
  let buf = StringBuilder()
  let mut i = 0
  while i < n {
    match match_number_at(chars, i) {
      Some(end) => {
        let value = String::from_array(chars[i:end])
        let number = js_number(value)
        if number.is_nan() || number.is_inf() || number.floor() != number {
          buf.write_string(js_string(round_to_15_significant_digits(number)))
        } else {
          buf.write_string(value)
        }
        i = end
      }
      None => {
        buf.write_char(chars[i])
        i += 1
      }
    }
  }
  buf.to_string()
}

///|
fn coordinates_of(command : Instruction) -> Array[Double] {
  match command {
    Z => []
    C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) => [x, y, cp1x, cp1y, cp2x, cp2y]
    M(x~, y~) | L(x~, y~) => [x, y]
    _ => []
  }
}

///|
/// Interpolates between multiple SVG paths, with keyframes, easing,
/// extrapolation and posterization (like Remotion's `interpolate()`).
///
/// `extrapolate_left` / `extrapolate_right` default to `Extend`.
/// Raises `PathError` for invalid ranges, invalid paths or paths with
/// incompatible subpath structures.
/// See https://www.remotion.dev/docs/paths/interpolate-paths
pub fn interpolate_paths(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[String],
  easing? : InterpolateEasing,
  extrapolate_left~ : ExtrapolateType = Extend,
  extrapolate_right~ : ExtrapolateType = Extend,
  posterize? : Double,
) -> String raise PathError {
  // Validation performed by Remotion's interpolate()
  if input_range.length() != output_range.length() {
    raise PathError(
      "inputRange (\{input_range.length()}) and outputRange (\{output_range.length()}) must have the same length",
    )
  }
  if input_range.length() < 1 {
    raise PathError("inputRange must have at least 1 element")
  }
  for element in input_range {
    if element.is_nan() || element.is_inf() {
      raise PathError(
        "inputRange must contain only finite numbers, but got [\{js_join_numbers(input_range)}]",
      )
    }
  }
  for i in 1..<input_range.length() {
    if !(input_range[i] > input_range[i - 1]) {
      raise PathError(
        "inputRange must be strictly monotonically increasing but got [\{js_join_numbers(input_range)}]",
      )
    }
  }
  match easing {
    Some(PerSegment(fs)) => {
      let expected_length = input_range.length() - 1
      if fs.length() != expected_length {
        raise PathError(
          "When easing is an array, it must have one entry per segment between keyframes (length inputRange.length - 1 = \{expected_length}), but got length \{fs.length()}",
        )
      }
    }
    _ => ()
  }
  match posterize {
    Some(p) =>
      if p.is_nan() || p.is_inf() || p <= 0.0 {
        raise PathError(
          "posterize must be a positive finite number, but got \{js_string(p)}",
        )
      }
    None => ()
  }
  // Interpolating a basis vector for each path preserves segment selection,
  // easing overshoot, and the contributions of earlier segments.
  let count = output_range.length()
  let weights = Array::makei(count, axis => {
    interpolate_number(
      input,
      input_range,
      Array::makei(count, index => if index == axis { 1.0 } else { 0.0 }),
      easing,
      extrapolate_left,
      extrapolate_right,
      posterize,
    )
  })
  for index, weight in weights {
    if weight == 1.0 {
      let mut all_zero = true
      for other_index, other in weights {
        if other_index != index && other != 0.0 {
          all_zero = false
        }
      }
      if all_zero {
        return output_range[index]
      }
    }
  }
  let contributing_paths : Array[(String, Double)] = []
  for index, path in output_range {
    if weights[index] != 0.0 {
      contributing_paths.push((path, weights[index]))
    }
  }
  let paths = []
  for entry in contributing_paths {
    let commands = reduce_instructions(parse_path(entry.0))
    if commands.length() == 0 {
      raise PathError("SVG Path \"\{entry.0}\" is not valid")
    }
    paths.push(commands)
  }
  let closed = paths.iter().all(commands => commands.last() is Some(Z))
  let open_paths = paths.map(commands => {
    if commands.last() is Some(Z) {
      commands[0:commands.length() - 1].to_owned()
    } else {
      commands
    }
  })
  let mut reference = open_paths[0]
  for commands in open_paths {
    if commands.length() > reference.length() {
      reference = commands
    }
  }
  let extended_paths = open_paths.map(commands => {
    if commands.length() < reference.length() {
      extend_instruction(commands, reference)
    } else {
      commands
    }
  })
  let different_structures = "Cannot interpolate SVG paths with different subpath structures"
  let result : Array[Instruction] = []
  for instruction_index in 0..<reference.length() {
    let commands = []
    for path in extended_paths {
      match path.get(instruction_index) {
        Some(c) => commands.push(c)
        None => raise PathError(different_structures)
      }
    }
    if commands.iter().any(command => command is Z) {
      if commands.iter().all(command => command is Z) {
        result.push(Z)
        continue
      }
      raise PathError(different_structures)
    }
    // A common cubic command preserves every curve while allowing paths with
    // different instruction types to share the same coordinate interpolation.
    let target = match commands.search_by(command => command is C(..)) {
      Some(i) => commands[i]
      None => commands[0]
    }
    let normalized = []
    for path_index, command in commands {
      if (command is M(..)) != (target is M(..)) {
        raise PathError(different_structures)
      }
      normalized.push(
        convert_to_same_instruction_type(
          command,
          target,
          get_end_position(extended_paths[path_index][0:instruction_index]),
        ),
      )
    }
    let coordinates = normalized.map(coordinates_of)
    let values = coordinates[0].mapi((coordinate_index, base) => {
      let mut interpolated = base
      for path_index, path in coordinates {
        interpolated += (path[coordinate_index] - base) *
          contributing_paths[path_index].1
      }
      if !(interpolated.is_nan() || interpolated.is_inf()) {
        return interpolated
      }
      // Opposite large coordinates can overflow when subtracting the base.
      let mut sum = 0.0
      for path_index, path in coordinates {
        sum += path[coordinate_index] * contributing_paths[path_index].1
      }
      sum
    })
    match target {
      C(..) =>
        result.push(
          C(
            x=values[0],
            y=values[1],
            cp1x=values[2],
            cp1y=values[3],
            cp2x=values[4],
            cp2y=values[5],
          ),
        )
      M(..) => result.push(M(x=values[0], y=values[1]))
      _ => result.push(L(x=values[0], y=values[1]))
    }
  }
  if closed {
    result.push(Z)
  }
  normalize_interpolated_path(serialize_instructions(result))
}
