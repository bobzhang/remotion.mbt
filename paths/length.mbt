///|
fn get_instruction_index_at_length_from_constructed(
  constructed : Constructed,
  fraction_length : Double,
) -> InstructionAtLength raise PathError {
  if fraction_length < 0.0 {
    raise PathError("Length less than 0 was passed")
  }
  let fraction_length = if fraction_length > constructed.total_length {
    constructed.total_length
  } else {
    fraction_length
  }
  let partial = constructed.partial_lengths
  let mut index = partial.length() - 1
  while index > 0 && partial[index] >= fraction_length {
    index -= 1
  }
  let base = if index >= 0 { partial[index] } else { @double.not_a_number }
  { length_into_instruction: fraction_length - base, index, }
}

///|
/// Gets the index of the instruction and the length into that instruction at
/// a specified length along an SVG path.
///
/// Raises `PathError` if `length` exceeds the total length of the path.
/// See https://www.remotion.dev/docs/paths/get-instruction-index-at-length
pub fn get_instruction_index_at_length(
  path : StringView,
  length : Double,
) -> InstructionAtLength raise PathError {
  let constructed = construct(path)
  if length > constructed.total_length {
    raise PathError(
      "A length of \{js_string(length)} was passed to getInstructionIndexAtLength() but the total length of the path is only \{js_string(constructed.total_length)}",
    )
  }
  get_instruction_index_at_length_from_constructed(constructed, length)
}

///|
/// Gets the length of an SVG path.
/// See https://www.remotion.dev/docs/paths/get-length
pub fn get_length(path : StringView) -> Double raise PathError {
  construct(path).total_length
}

///|
/// Gets the coordinates of a point which is on an SVG path. Returns `None` if
/// `length` is greater than the length of the path.
/// See https://www.remotion.dev/docs/paths/get-point-at-length
pub fn get_point_at_length(
  path : StringView,
  length : Double,
) -> Point? raise PathError {
  let constructed = construct(path)
  if length > constructed.total_length {
    return None
  }
  let fraction_part = get_instruction_index_at_length_from_constructed(
    constructed, length,
  )
  match constructed.functions.get(fraction_part.index + 1) {
    Some(Some(f)) =>
      return Some((f.point_at_length)(fraction_part.length_into_instruction))
    _ => ()
  }
  match constructed.initial_point {
    Some(p) => Some(p)
    None => raise PathError("Wrong function at this part.")
  }
}

///|
/// Gets the tangent (a unit vector) of a point which is on an SVG path.
/// Returns `None` if `length` is greater than the length of the path.
/// See https://www.remotion.dev/docs/paths/get-tangent-at-length
pub fn get_tangent_at_length(
  path : StringView,
  length : Double,
) -> Point? raise PathError {
  let constructed = construct(path)
  if length > constructed.total_length {
    return None
  }
  let fraction_part = get_instruction_index_at_length_from_constructed(
    constructed, length,
  )
  match constructed.functions.get(fraction_part.index + 1) {
    Some(Some(f)) =>
      return Some((f.tangent_at_length)(fraction_part.length_into_instruction))
    _ => ()
  }
  match constructed.initial_point {
    Some(_) => Some({ x: 0.0, y: 0.0, })
    None => raise PathError("Wrong function at this part.")
  }
}

///|
/// Splits an SVG path into its subpaths, splitting by `M` and `m`
/// instructions.
/// See https://www.remotion.dev/docs/paths/get-subpaths
pub fn get_subpaths(path : StringView) -> Array[String] raise PathError {
  let parsed = parse_path(path)
  construct_from_instructions(parsed).segments.map(seg => {
    serialize_instructions(seg)
  })
}
