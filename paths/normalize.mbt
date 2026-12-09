///|
/// Converts all relative instructions into absolute ones (the result contains
/// no `Rel*` variants).
pub fn normalize_instructions(
  instructions : ArrayView[Instruction],
) -> Array[Instruction] {
  let normalized = []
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
        move_x = x + dx
        move_y = y + dy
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
        normalized.push(instruction)
        x = ix
        y = iy
      }
      RelA(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, dx~, dy~) => {
        x += dx
        y += dy
        normalized.push(
          A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, x~, y~),
        )
      }
      RelC(cp1dx~, cp1dy~, cp2dx~, cp2dy~, dx~, dy~) => {
        let current_x = x
        let current_y = y
        x += dx
        y += dy
        normalized.push(
          C(
            cp1x=cp1dx + current_x,
            cp1y=cp1dy + current_y,
            cp2x=cp2dx + current_x,
            cp2y=cp2dy + current_y,
            x~,
            y~,
          ),
        )
      }
      RelL(dx~, dy~) => {
        x += dx
        y += dy
        normalized.push(L(x~, y~))
      }
      RelM(dx~, dy~) => {
        x += dx
        y += dy
        normalized.push(M(x~, y~))
      }
      RelQ(cpdx~, cpdy~, dx~, dy~) => {
        let current_x = x
        let current_y = y
        x += dx
        y += dy
        normalized.push(Q(cpx=cpdx + current_x, cpy=cpdy + current_y, x~, y~))
      }
      RelS(cpdx~, cpdy~, dx~, dy~) => {
        let current_x = x
        let current_y = y
        x += dx
        y += dy
        normalized.push(S(cpx=cpdx + current_x, cpy=cpdy + current_y, x~, y~))
      }
      RelT(dx~, dy~) => {
        x += dx
        y += dy
        normalized.push(T(x~, y~))
      }
      H(x=ix) => {
        normalized.push(instruction)
        x = ix
      }
      V(y=iy) => {
        normalized.push(instruction)
        y = iy
      }
      Z => {
        normalized.push(instruction)
        x = move_x
        y = move_y
      }
      RelH(dx~) => {
        x += dx
        normalized.push(H(x~))
      }
      RelV(dy~) => {
        y += dy
        normalized.push(V(y~))
      }
    }
  }
  normalized
}

///|
/// Removes all relative coordinates from a path and converts them into
/// absolute coordinates.
/// See https://www.remotion.dev/docs/paths/normalize-path
pub fn normalize_path(path : StringView) -> String raise PathError {
  let instructions = parse_path(path)
  serialize_instructions(normalize_instructions(instructions))
}

///|
/// Reduces the amount of instruction types so that the path only consists of
/// `M`, `L`, `C` and `Z` instructions.
/// See https://www.remotion.dev/docs/paths/reduce-instructions
pub fn reduce_instructions(
  instructions : ArrayView[Instruction],
) -> Array[Instruction] {
  remove_atshvq_instructions(normalize_instructions(instructions))
}
