///|
fn bool_number(b : Bool) -> String {
  if b {
    "1"
  } else {
    "0"
  }
}

///|
fn serialize_instruction(instruction : Instruction) -> String {
  let f = js_string
  match instruction {
    A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, x~, y~) =>
      "A \{f(rx)} \{f(ry)} \{f(x_axis_rotation)} \{bool_number(large_arc_flag)} \{bool_number(sweep_flag)} \{f(x)} \{f(y)}"
    RelA(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, dx~, dy~) =>
      "a \{f(rx)} \{f(ry)} \{f(x_axis_rotation)} \{bool_number(large_arc_flag)} \{bool_number(sweep_flag)} \{f(dx)} \{f(dy)}"
    C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) =>
      "C \{f(cp1x)} \{f(cp1y)} \{f(cp2x)} \{f(cp2y)} \{f(x)} \{f(y)}"
    RelC(cp1dx~, cp1dy~, cp2dx~, cp2dy~, dx~, dy~) =>
      "c \{f(cp1dx)} \{f(cp1dy)} \{f(cp2dx)} \{f(cp2dy)} \{f(dx)} \{f(dy)}"
    S(cpx~, cpy~, x~, y~) => "S \{f(cpx)} \{f(cpy)} \{f(x)} \{f(y)}"
    RelS(cpdx~, cpdy~, dx~, dy~) => "s \{f(cpdx)} \{f(cpdy)} \{f(dx)} \{f(dy)}"
    Q(cpx~, cpy~, x~, y~) => "Q \{f(cpx)} \{f(cpy)} \{f(x)} \{f(y)}"
    RelQ(cpdx~, cpdy~, dx~, dy~) => "q \{f(cpdx)} \{f(cpdy)} \{f(dx)} \{f(dy)}"
    Z => "Z"
    H(x~) => "H \{f(x)}"
    RelH(dx~) => "h \{f(dx)}"
    V(y~) => "V \{f(y)}"
    RelV(dy~) => "v \{f(dy)}"
    L(x~, y~) => "L \{f(x)} \{f(y)}"
    RelL(dx~, dy~) => "l \{f(dx)} \{f(dy)}"
    M(x~, y~) => "M \{f(x)} \{f(y)}"
    RelM(dx~, dy~) => "m \{f(dx)} \{f(dy)}"
    T(x~, y~) => "T \{f(x)} \{f(y)}"
    RelT(dx~, dy~) => "t \{f(dx)} \{f(dy)}"
  }
}

///|
/// Serializes an array of `Instruction`s into an SVG path string. Numbers
/// are formatted like JavaScript's `String(number)`.
/// See https://www.remotion.dev/docs/paths/serialize-instructions
pub fn serialize_instructions(path : ArrayView[Instruction]) -> String {
  path.iter().map(serialize_instruction).collect().join(" ")
}
