///|
/// Animates an SVG path from being invisible (`progress = 0`) to its full
/// length (`progress = 1`), returning `stroke-dasharray` and
/// `stroke-dashoffset` values.
/// See https://www.remotion.dev/docs/paths/evolve-path
pub fn evolve_path(
  progress : Double,
  path : StringView,
) -> EvolvedPath raise PathError {
  let length = get_length(path)
  if progress == 0.0 {
    // Because Remotion has not the same rounding as the browser, the length may be a bit too short.
    // This causes a browser artifact https://github.com/remotion-dev/remotion/issues/3960
    // But any line inbetween length and length * 2 will be invisible.
    // So we just select the middle I guess!
    let extended_length = length * 1.5
    return {
      stroke_dasharray: "\{js_string(extended_length)} \{js_string(extended_length)}",
      stroke_dashoffset: extended_length,
    }
  }
  {
    stroke_dasharray: "\{js_string(length)} \{js_string(length)}",
    stroke_dashoffset: length - progress * length,
  }
}

///|
/// Emulates `s.split(/\s*,\s*|\s+/)`.
fn split_view_box(s : String) -> Array[String] {
  let chars = s.to_array()
  let n = chars.length()
  let parts = []
  let current = StringBuilder()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if is_js_whitespace(c) || c == ',' {
      let mut j = i
      while j < n && is_js_whitespace(chars[j]) {
        j += 1
      }
      if j < n && chars[j] == ',' {
        j += 1
        while j < n && is_js_whitespace(chars[j]) {
          j += 1
        }
      }
      if j == i {
        // a comma not preceded by whitespace is handled by the loop above;
        // this branch is unreachable but kept for safety
        j = i + 1
      }
      parts.push(current.to_string())
      current.reset()
      i = j
    } else {
      current.write_char(c)
      i += 1
    }
  }
  parts.push(current.to_string())
  parts
}

///|
/// Widens an SVG `viewBox` in all directions by a certain scale factor.
///
/// Raises `PathError` if the viewBox is not 4 finite numbers or has a
/// non-positive width or height.
/// See https://www.remotion.dev/docs/paths/extend-viewbox
pub fn extend_view_box(
  current_view_box : StringView,
  scale : Double,
) -> String raise PathError {
  let relative_scale = scale - 1.0
  let splitted = split_view_box(js_trim(current_view_box)).map(a => {
    if a == "" {
      @double.not_a_number
    } else {
      js_number(a)
    }
  })
  if splitted.length() != 4 {
    raise PathError(
      "currentViewBox must be 4 valid numbers, but got \"\{current_view_box}\"",
    )
  }
  for part in splitted {
    if part.is_nan() || part.is_inf() {
      raise PathError(
        "currentViewBox must be 4 valid numbers, but got \"\{current_view_box}\"",
      )
    }
  }
  let x = splitted[0]
  let y = splitted[1]
  let width = splitted[2]
  let height = splitted[3]
  if width <= 0.0 || height <= 0.0 {
    raise PathError(
      "currentViewBox must have a positive width and height, but got \"\{current_view_box}\"",
    )
  }
  [
    x - relative_scale * width / 2.0,
    y - relative_scale * height / 2.0,
    width + relative_scale * width,
    height + relative_scale * height,
  ]
  .map(js_string)
  .join(" ")
}

///|
/// Returns small squares marking the end point of every instruction, useful
/// for visually debugging a path. The last point is red, `M` points are blue
/// and all others green. Exposed as `PathInternals.debugPath` in TypeScript.
pub fn debug_path(d : StringView) -> Array[DebugInstruction] raise PathError {
  let instructions = normalize_instructions(parse_path(d))
  let result = []
  for i, inst in instructions {
    let (x, y) = match inst {
      A(x~, y~, ..)
      | C(x~, y~, ..)
      | L(x~, y~)
      | M(x~, y~)
      | Q(x~, y~, ..)
      | S(x~, y~, ..)
      | T(x~, y~) => (x, y)
      _ => continue
    }
    let triangle : Array[Instruction] = [
      M(x=x - 5.0, y=y - 5.0),
      L(x=x + 5.0, y=y - 5.0),
      L(x=x + 5.0, y=y + 5.0),
      L(x=x - 5.0, y=y + 5.0),
      Z,
    ]
    let color = if i == instructions.length() - 1 {
      "red"
    } else if inst is M(..) {
      "blue"
    } else {
      "green"
    }
    result.push({ d: serialize_instructions(triangle), color, })
  }
  result
}
