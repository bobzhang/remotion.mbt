// Copied and adapted from https://github.com/pbeshai/d3-interpolate-path
// Copyright 2016, Peter Beshai (BSD-3-Clause, see the TypeScript source).

///|
fn get_end_position(instructions : ArrayView[Instruction]) -> Point {
  let mut x = 0.0
  let mut y = 0.0
  let mut move_x = 0.0
  let mut move_y = 0.0
  for instruction in instructions {
    match instruction {
      M(x=ix, y=iy) => {
        move_x = ix
        move_y = iy
      }
      RelM(dx~, dy~) => {
        move_x += dx
        move_y += dy
      }
      _ => ()
    }
    match instruction {
      A(x=ix, y=iy, ..)
      | C(x=ix, y=iy, ..)
      | L(x=ix, y=iy)
      | M(x=ix, y=iy)
      | Q(x=ix, y=iy, ..)
      | S(x=ix, y=iy, ..)
      | T(x=ix, y=iy) => {
        x = ix
        y = iy
      }
      RelA(dx~, dy~, ..)
      | RelC(dx~, dy~, ..)
      | RelL(dx~, dy~)
      | RelM(dx~, dy~)
      | RelQ(dx~, dy~, ..)
      | RelS(dx~, dy~, ..)
      | RelT(dx~, dy~) => {
        x += dx
        y += dy
      }
      H(x=ix) => x = ix
      V(y=iy) => y = iy
      Z => {
        x = move_x
        y = move_y
      }
      RelH(dx~) => x += dx
      RelV(dy~) => y += dy
    }
  }
  { x, y, }
}

///|
/// x/y coordinates of an `M`, `L` or `C` instruction.
fn end_point_of(i : Instruction) -> (Double, Double)? {
  match i {
    M(x~, y~) | L(x~, y~) | C(x~, y~, ..) => Some((x, y))
    _ => None
  }
}

///|
/// de Casteljau's algorithm for drawing and splitting bezier curves.
/// Inspired by https://pomax.github.io/bezierinfo/
fn decasteljau(
  points : Array[(Double, Double)],
  t : Double,
) -> (Array[(Double, Double)], Array[(Double, Double)]) {
  let left = []
  let right = []
  fn recurse(pts : Array[(Double, Double)]) -> Unit {
    if pts.length() == 1 {
      left.push(pts[0])
      right.push(pts[0])
    } else {
      let new_points = []
      let len = pts.length() - 1
      for i in 0..<len {
        if i == 0 {
          left.push(pts[0])
        }
        if i == len - 1 {
          right.push(pts[i + 1])
        }
        new_points.push(
          (
            (1.0 - t) * pts[i].0 + t * pts[i + 1].0,
            (1.0 - t) * pts[i].1 + t * pts[i + 1].1,
          ),
        )
      }
      recurse(new_points)
    }
  }

  if points.length() > 0 {
    recurse(points)
  }
  right.rev_in_place()
  (left, right)
}

///|
fn split_curve_as_points(
  points : Array[(Double, Double)],
  segment_count : Int32,
) -> Array[Array[(Double, Double)]] {
  let segments = []
  let mut remaining_curve = points
  let t_increment = 1.0 / segment_count.to_double()
  for i in 0..<(segment_count - 1) {
    let t_relative = t_increment / (1.0 - t_increment * i.to_double())
    let (left, right) = decasteljau(remaining_curve, t_relative)
    segments.push(left)
    remaining_curve = right
  }
  // last segment is just to the end from the last point
  segments.push(remaining_curve)
  segments
}

///|
fn points_to_instruction(points : Array[(Double, Double)]) -> Instruction {
  let (x, y) = points[points.length() - 1]
  if points.length() == 4 {
    return C(
      cp1x=points[1].0,
      cp1y=points[1].1,
      cp2x=points[2].0,
      cp2y=points[2].1,
      x~,
      y~,
    )
  }
  if points.length() == 3 {
    return convert_q_to_c_instruction(points[1].0, points[1].1, x, y, {
      x: points[0].0,
      y: points[0].1,
    })
  }
  L(x~, y~)
}

///|
fn split_curve_instructions(
  start_x : Double,
  start_y : Double,
  instruction_end : Instruction,
  segment_count : Int32,
) -> Array[Instruction] {
  let points = [(start_x, start_y)]
  match instruction_end {
    Q(cpx~, cpy~, ..) => points.push((cpx, cpy))
    C(cp1x~, cp1y~, cp2x~, cp2y~, ..) => {
      points.push((cp1x, cp1y))
      points.push((cp2x, cp2y))
    }
    _ => ()
  }
  match end_point_of(instruction_end) {
    Some(p) => points.push(p)
    None =>
      match instruction_end {
        Q(x~, y~, ..) => points.push((x, y))
        _ => ()
      }
  }
  split_curve_as_points(points, segment_count).map(points_to_instruction)
}

///|
fn split_segment_instructions(
  command_start : Instruction,
  command_end : Instruction,
  segment_count : Int32,
) -> Array[Instruction] {
  let segments = []
  match command_end {
    // line, quadratic bezier, or cubic bezier
    L(..) | C(..) =>
      match end_point_of(command_start) {
        Some((x, y)) =>
          segments.append(
            split_curve_instructions(x, y, command_end, segment_count),
          )
        None => ()
      }
    // general case - just copy the same point
    _ => {
      let copy_command = match command_start {
        M(x~, y~) => L(x~, y~)
        other => other
      }
      for _ in 0..<(segment_count - 1) {
        segments.push(copy_command)
      }
      segments.push(command_end)
    }
  }
  segments
}

///|
/// Extends `commands_to_extend` to the length of `reference_commands` by
/// splitting segments until the number of commands match.
fn extend_instruction(
  commands_to_extend : ArrayView[Instruction],
  reference_commands : ArrayView[Instruction],
) -> Array[Instruction] {
  let num_segments_to_extend = commands_to_extend.length() - 1
  let num_reference_segments = reference_commands.length() - 1
  let segment_ratio = num_segments_to_extend.to_double() /
    num_reference_segments.to_double()
  let count_points_per_segment : Array[Int32] = []
  for i in 0..<num_reference_segments {
    let insert_index = (segment_ratio * i.to_double()).floor().to_int()
    while count_points_per_segment.length() <= insert_index {
      count_points_per_segment.push(0)
    }
    count_points_per_segment[insert_index] += 1
  }
  let extended : Array[Instruction] = [commands_to_extend[0]]
  for i, segment_count in count_points_per_segment {
    if segment_count == 0 {
      // holes of a sparse array are skipped by Array#reduce
      continue
    }
    if i == commands_to_extend.length() - 1 {
      // if last command, just add `segment_count` number of times
      let last = match commands_to_extend[commands_to_extend.length() - 1] {
        // convert M to L
        M(x~, y~) => L(x~, y~)
        other => other
      }
      for _ in 0..<segment_count {
        extended.push(last)
      }
      continue
    }
    // otherwise, split the segment segment_count times.
    extended.append(
      split_segment_instructions(
        commands_to_extend[i],
        commands_to_extend[i + 1],
        segment_count,
      ),
    )
  }
  extended
}

///|
fn convert_to_same_instruction_type(
  a : Instruction,
  b : Instruction,
  current_point : Point,
) -> Instruction raise PathError {
  if a is M(..) || b is M(..) {
    return a
  }
  if a.type_name() == b.type_name() {
    return a
  }
  match b {
    C(..) =>
      match a {
        L(x~, y~) =>
          C(cp1x=current_point.x, cp1y=current_point.y, cp2x=x, cp2y=y, x~, y~)
        M(..) | C(..) | Z => raise PathError("unexpected")
        _ => raise PathError("all types should be handled")
      }
    L(..) =>
      match a {
        M(..) | L(..) | Z => raise PathError("unexpected")
        C(x~, y~, ..) => L(x~, y~)
        _ => raise PathError("unexpected")
      }
    Z => Z
    _ => raise PathError("unhandled")
  }
}

///|
fn interpolate_instruction_of_same_kind(
  t : Double,
  first : Instruction,
  second : Instruction,
) -> Instruction raise PathError {
  match (first, second) {
    (L(x=x1, y=y1), L(x=x2, y=y2)) =>
      L(x=(1.0 - t) * x1 + t * x2, y=(1.0 - t) * y1 + t * y2)
    (
      C(cp1x=a1, cp1y=b1, cp2x=c1, cp2y=d1, x=x1, y=y1),
      C(cp1x=a2, cp1y=b2, cp2x=c2, cp2y=d2, x=x2, y=y2),
    ) =>
      C(
        cp1x=(1.0 - t) * a1 + t * a2,
        cp2x=(1.0 - t) * c1 + t * c2,
        cp1y=(1.0 - t) * b1 + t * b2,
        cp2y=(1.0 - t) * d1 + t * d2,
        x=(1.0 - t) * x1 + t * x2,
        y=(1.0 - t) * y1 + t * y2,
      )
    (M(x=x1, y=y1), M(x=x2, y=y2)) =>
      M(x=(1.0 - t) * x1 + t * x2, y=(1.0 - t) * y1 + t * y2)
    (Z, Z) => Z
    _ => raise PathError("mismatch")
  }
}

///|
/// Interpolates from A to B by extending A and B during interpolation to have
/// the same number of points. Ignores the `Z` command in paths unless both A
/// and B end with it.
fn interpolate_instructions(
  a_commands_input : Array[Instruction],
  b_commands_input : Array[Instruction],
  t : Double,
) -> Array[Instruction] raise PathError {
  // make a copy so we don't mess with the input arrays
  let mut a_commands = a_commands_input.copy()
  let mut b_commands = b_commands_input.copy()
  // both input sets are empty, so we don't interpolate
  if a_commands.length() == 0 && b_commands.length() == 0 {
    return []
  }
  // do we add Z during interpolation? yes if both have it.
  let add_z = (a_commands.length() == 0 || a_commands.last() is Some(Z)) &&
    (b_commands.length() == 0 || b_commands.last() is Some(Z))
  // we temporarily remove Z
  if a_commands.last() is Some(Z) {
    ignore(a_commands.pop())
  }
  if b_commands.last() is Some(Z) {
    ignore(b_commands.pop())
  }
  // if A is empty, treat it as if it used to contain just the first point of B.
  if a_commands.length() == 0 {
    a_commands.push(b_commands[0])
  } else if b_commands.length() == 0 {
    b_commands.push(a_commands[0])
  }
  // extend to match equal size
  if b_commands.length() > a_commands.length() {
    a_commands = extend_instruction(a_commands, b_commands)
  } else if b_commands.length() < a_commands.length() {
    b_commands = extend_instruction(b_commands, a_commands)
  }
  // convert commands in A to the same type as those in B
  let a_same_type = []
  for i, a_command in a_commands {
    let point = get_end_position(a_commands[0:i])
    a_same_type.push(
      convert_to_same_instruction_type(a_command, b_commands[i], point),
    )
  }
  if add_z {
    a_same_type.push(Z) // required for when returning at t == 0
    b_commands.push(Z)
  }
  // at 1 return the final value without the extensions used during interpolation
  if t == 1.0 {
    return b_commands_input
  }
  if t == 0.0 {
    return a_same_type
  }
  let interpolated_commands = []
  for i in 0..<a_same_type.length() {
    interpolated_commands.push(
      interpolate_instruction_of_same_kind(t, a_same_type[i], b_commands[i]),
    )
  }
  interpolated_commands
}

///|
/// Interpolates between two SVG paths based on `value` (0 = `first_path`,
/// 1 = `second_path`).
///
/// Raises `PathError` if a path is invalid.
/// See https://www.remotion.dev/docs/paths/interpolate-path
pub fn interpolate_path(
  value : Double,
  first_path : String,
  second_path : String,
) -> String raise PathError {
  // at 1 return the final value without the extensions used during interpolation
  if value == 1.0 {
    return second_path
  }
  if value == 0.0 {
    return first_path
  }
  let a_commands = reduce_instructions(parse_path(first_path))
  if a_commands.length() == 0 {
    raise PathError("SVG Path \"\{first_path}\" is not valid")
  }
  let b_commands = reduce_instructions(parse_path(second_path))
  if b_commands.length() == 0 {
    raise PathError("SVG Path \"\{second_path}\" is not valid")
  }
  serialize_instructions(
    interpolate_instructions(a_commands, b_commands, value),
  )
}
