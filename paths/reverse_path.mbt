// https://github.com/Pomax/svg-path-reverse
// This code is in the public domain, except in jurisdictions that do
// not recognise the public domain, where this code is MIT licensed.

///|
fn reverse_normalized_path(
  instructions : ArrayView[Instruction],
) -> String raise PathError {
  // Commands after `Z` start from the beginning of the closed subpath,
  // so reverse them as their own subpath
  let close_index = instructions.search_by(term => term is Z)
  match (close_index, instructions[0]) {
    (Some(ci), M(x~, y~)) if ci < instructions.length() - 1 => {
      let second : Array[Instruction] = [M(x~, y~)]
      second.append(instructions[ci + 1:].to_owned())
      return [
        reverse_normalized_path(instructions[0:ci + 1]),
        reverse_normalized_path(second),
      ].join(" ")
    }
    _ => ()
  }
  let reversed : Array[Instruction] = []
  let mut next_x = 0.0
  let mut next_y = 0.0
  for term in instructions {
    match term {
      A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, ..) =>
        reversed.push(
          A(
            large_arc_flag~,
            rx~,
            ry~,
            x_axis_rotation~,
            sweep_flag=!sweep_flag,
            x=next_x,
            y=next_y,
          ),
        )
      C(cp1x~, cp1y~, cp2x~, cp2y~, ..) =>
        reversed.push(
          C(cp1x=cp2x, cp1y=cp2y, cp2x=cp1x, cp2y=cp1y, x=next_x, y=next_y),
        )
      Q(cpx~, cpy~, ..) => reversed.push(Q(cpx~, cpy~, x=next_x, y=next_y))
      L(..) => reversed.push(L(x=next_x, y=next_y))
      M(..) | Z => ()
      _ => raise PathError("unnormalized instruction \{term.type_name()}")
    }
    match term {
      A(x~, y~, ..) | C(x~, y~, ..) | Q(x~, y~, ..) | L(x~, y~) | M(x~, y~) => {
        next_x = x
        next_y = y
      }
      _ => ()
    }
  }
  reversed.push(M(x=next_x, y=next_y))
  reversed.rev_in_place()
  let mut revstring = serialize_instructions(reversed)
  if instructions[instructions.length() - 1] is Z {
    revstring = revstring + "Z"
  }
  revstring.replace_all(old="M M", new="Z M")
}

///|
fn collapse_spaces(s : String) -> String {
  let buf = StringBuilder()
  let mut prev_space = false
  for c in s {
    if c == ' ' {
      if !prev_space {
        buf.write_char(' ')
      }
      prev_space = true
    } else {
      buf.write_char(c)
      prev_space = false
    }
  }
  buf.to_string()
}

///|
/// Reverses a path so the end and start are switched.
/// See https://www.remotion.dev/docs/paths/reverse-path
pub fn reverse_path(path : StringView) -> String raise PathError {
  let parsed = parse_path(path)
  let normalized = normalize_instructions(parsed)
  let reduced = reduce_instructions(normalized)
  let segments = construct_from_instructions(reduced).segments
  let parts = []
  for spath in segments {
    parts.push(reverse_normalized_path(spath))
  }
  js_trim(collapse_spaces(parts.join(" ")))
}
