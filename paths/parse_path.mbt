// Copied from: https://github.com/rveciana/svg-path-properties

///|
fn is_command_letter(c : Char) -> Bool {
  match c {
    'a' | 's' | 't' | 'v' | 'z' | 'q' | 'm' | 'h' | 'l' | 'c' => true
    'A' | 'S' | 'T' | 'V' | 'Z' | 'Q' | 'M' | 'H' | 'L' | 'C' => true
    _ => false
  }
}

///|
fn args_length(command : Char) -> Int32 {
  match command {
    'a' | 'A' => 7
    'c' | 'C' => 6
    'h' | 'H' | 'v' | 'V' => 1
    'l' | 'L' | 'm' | 'M' | 't' | 'T' => 2
    'q' | 'Q' | 's' | 'S' => 4
    _ => 0
  }
}

///|
/// Emulates `args.match(/-?[0-9]*\.?[0-9]+(?:e[-+]?\d+)?/gi)`.
fn match_numbers(chars : ArrayView[Char]) -> Array[String] {
  let result = []
  let n = chars.length()
  let mut i = 0
  while i < n {
    match match_number_at(chars, i) {
      Some(end) => {
        result.push(String::from_array(chars[i:end]))
        i = end
      }
      None => i += 1
    }
  }
  result
}

///|
/// Tries to match `-?[0-9]*\.?[0-9]+(?:e[-+]?\d+)?` starting at `start`.
/// Returns the end index of the match.
fn match_number_at(chars : ArrayView[Char], start : Int32) -> Int32? {
  let n = chars.length()
  let mut j = start
  if j < n && chars[j] == '-' {
    j += 1
  }
  let int_start = j
  while j < n && is_digit(chars[j]) {
    j += 1
  }
  let int_end = j
  let mut end = -1
  if j < n && chars[j] == '.' {
    let mut k = j + 1
    while k < n && is_digit(chars[k]) {
      k += 1
    }
    if k > j + 1 {
      end = k
    }
  }
  if end == -1 {
    if int_end > int_start {
      end = int_end
    } else {
      return None
    }
  }
  // optional exponent
  if end < n && (chars[end] == 'e' || chars[end] == 'E') {
    let mut k = end + 1
    if k < n && (chars[k] == '-' || chars[k] == '+') {
      k += 1
    }
    let digits_start = k
    while k < n && is_digit(chars[k]) {
      k += 1
    }
    if k > digits_start {
      end = k
    }
  }
  Some(end)
}

///|
fn skip_separators(chars : ArrayView[Char], start : Int32) -> Int32 {
  let mut i = start
  while i < chars.length() && (is_js_whitespace(chars[i]) || chars[i] == ',') {
    i += 1
  }
  i
}

///|
/// Emulates the sticky regex
/// `/[\s,]*([-+]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:e[-+]?\d+)?)/iy`.
/// Returns `(match_start, match_end)` of the captured group.
fn match_arc_number(
  chars : ArrayView[Char],
  last_index : Int32,
) -> (Int32, Int32)? {
  let n = chars.length()
  let start = skip_separators(chars, last_index)
  let mut j = start
  if j < n && (chars[j] == '-' || chars[j] == '+') {
    j += 1
  }
  if j < n && is_digit(chars[j]) {
    while j < n && is_digit(chars[j]) {
      j += 1
    }
    if j < n && chars[j] == '.' {
      j += 1
      while j < n && is_digit(chars[j]) {
        j += 1
      }
    }
  } else if j + 1 < n && chars[j] == '.' && is_digit(chars[j + 1]) {
    j += 1
    while j < n && is_digit(chars[j]) {
      j += 1
    }
  } else {
    return None
  }
  if j < n && (chars[j] == 'e' || chars[j] == 'E') {
    let mut k = j + 1
    if k < n && (chars[k] == '-' || chars[k] == '+') {
      k += 1
    }
    let digits_start = k
    while k < n && is_digit(chars[k]) {
      k += 1
    }
    if k > digits_start {
      j = k
    }
  }
  Some((start, j))
}

///|
/// Emulates the sticky regex `/[\s,]*([01])/y`.
fn match_arc_flag(
  chars : ArrayView[Char],
  last_index : Int32,
) -> (Int32, Int32)? {
  let start = skip_separators(chars, last_index)
  if start < chars.length() && (chars[start] == '0' || chars[start] == '1') {
    Some((start, start + 1))
  } else {
    None
  }
}

///|
fn parse_values(
  args : ArrayView[Char],
  instruction_type : Char,
) -> Array[Double] raise PathError {
  let numbers : Array[String] = if instruction_type == 'A' ||
    instruction_type == 'a' {
    // Arc flags are a single "0" or "1" and don't need a separator,
    // e.g. "A1 1 0 011 1" (https://www.w3.org/TR/SVG2/paths.html#PathDataBNF)
    let numbers = []
    let mut last_index = 0
    while true {
      let m = if numbers.length() % 7 == 3 || numbers.length() % 7 == 4 {
        match_arc_flag(args, last_index)
      } else {
        match_arc_number(args, last_index)
      }
      match m {
        Some((s, e)) => {
          numbers.push(String::from_array(args[s:e]))
          last_index = e
        }
        None => break
      }
    }
    let rest = args[last_index:]
    for c in rest {
      if !(is_js_whitespace(c) || c == ',') {
        let rest_str = String::from_array(rest)
        raise PathError(
          "Malformed path data: \{instruction_type} has an invalid value at \"\{js_trim(rest_str)}\"",
        )
      }
    }
    numbers
  } else {
    match_numbers(args)
  }
  if numbers.length() == 0 {
    if instruction_type == 'Z' || instruction_type == 'z' {
      return []
    }
    raise PathError(
      "Malformed path data: \{instruction_type} was expected to have numbers afterwards",
    )
  }
  let expected_arguments = args_length(instruction_type)
  if expected_arguments == 0 || numbers.length() % expected_arguments != 0 {
    raise PathError(
      "Malformed path data: \{instruction_type} was expected to have a multiple of \{expected_arguments} numbers, but got \"\{instruction_type} \{numbers.join(" ")} instead\"",
    )
  }
  numbers.map(s => js_number(s))
}

///|
fn chunk_exact(
  array : ArrayView[Double],
  instruction : Char,
) -> Array[ArrayView[Double]] raise PathError {
  let expected_size = args_length(instruction)
  if array.length() % expected_size != 0 {
    let joined = array.iter().map(js_string).collect().join(" ")
    raise PathError(
      "Expected number of arguments of SVG instruction \"\{instruction} \{joined}\" to be a multiple of \{expected_size}",
    )
  }
  let chunks = []
  let mut i = 0
  while i < array.length() {
    chunks.push(array[i:i + expected_size])
    i += expected_size
  }
  chunks
}

///|
fn make_instruction(command : Char, n : ArrayView[Double]) -> Instruction {
  match command {
    'M' => M(x=n[0], y=n[1])
    'm' => RelM(dx=n[0], dy=n[1])
    'L' => L(x=n[0], y=n[1])
    'l' => RelL(dx=n[0], dy=n[1])
    'H' => H(x=n[0])
    'h' => RelH(dx=n[0])
    'V' => V(y=n[0])
    'v' => RelV(dy=n[0])
    'C' => C(cp1x=n[0], cp1y=n[1], cp2x=n[2], cp2y=n[3], x=n[4], y=n[5])
    'c' =>
      RelC(cp1dx=n[0], cp1dy=n[1], cp2dx=n[2], cp2dy=n[3], dx=n[4], dy=n[5])
    'S' => S(cpx=n[0], cpy=n[1], x=n[2], y=n[3])
    's' => RelS(cpdx=n[0], cpdy=n[1], dx=n[2], dy=n[3])
    'Q' => Q(cpx=n[0], cpy=n[1], x=n[2], y=n[3])
    'q' => RelQ(cpdx=n[0], cpdy=n[1], dx=n[2], dy=n[3])
    'T' => T(x=n[0], y=n[1])
    't' => RelT(dx=n[0], dy=n[1])
    'A' =>
      A(
        rx=n[0],
        ry=n[1],
        x_axis_rotation=n[2],
        large_arc_flag=n[3] == 1.0,
        sweep_flag=n[4] == 1.0,
        x=n[5],
        y=n[6],
      )
    'a' =>
      RelA(
        rx=n[0],
        ry=n[1],
        x_axis_rotation=n[2],
        large_arc_flag=n[3] == 1.0,
        sweep_flag=n[4] == 1.0,
        dx=n[5],
        dy=n[6],
      )
    _ => Z
  }
}

///|
/// Parses an SVG path string into an array of `Instruction`s.
///
/// Raises `PathError` for empty or malformed path data.
/// See https://www.remotion.dev/docs/paths/parse-path
pub fn parse_path(path : StringView) -> Array[Instruction] raise PathError {
  if path.length() == 0 {
    raise PathError("No path provided")
  }
  let chars = path.to_array()
  let n = chars.length()
  // Emulates path.match(/([astvzqmhlc])([^astvzqmhlc]*)/gi)
  let segments : Array[(Char, ArrayView[Char])] = []
  let mut i = 0
  while i < n {
    if is_command_letter(chars[i]) {
      let mut j = i + 1
      while j < n && !is_command_letter(chars[j]) {
        j += 1
      }
      segments.push((chars[i], chars[i + 1:j]))
      i = j
    } else {
      i += 1
    }
  }
  if segments.length() == 0 {
    raise PathError("No path elements found in string \{path}")
  }
  let result = []
  for segment in segments {
    let (command, rest) = segment
    let args = parse_values(rest, command)
    // overloaded moveTo
    if command == 'M' && args.length() > 2 {
      result.push(M(x=args[0], y=args[1]))
      for chunk in chunk_exact(args[2:], 'L') {
        result.push(make_instruction('L', chunk))
      }
      continue
    }
    if command == 'm' && args.length() > 2 {
      result.push(RelM(dx=args[0], dy=args[1]))
      for chunk in chunk_exact(args[2:], 'l') {
        result.push(make_instruction('l', chunk))
      }
      continue
    }
    if command == 'Z' || command == 'z' {
      result.push(Z)
      continue
    }
    for chunk in chunk_exact(args, command) {
      result.push(make_instruction(command, chunk))
    }
  }
  result
}
