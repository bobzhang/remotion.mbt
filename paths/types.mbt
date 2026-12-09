// Ported from @remotion/paths (MIT). Parts copied from
// https://github.com/rveciana/svg-path-properties

///|
/// Error raised by the functions of this package. The payload is the same
/// message the TypeScript implementation throws.
#derive(Eq, Debug)
pub(all) suberror PathError {
  PathError(String)
}

///|
pub impl Show for PathError with fn output(self, logger) {
  let PathError(msg) = self
  logger.write_string(msg)
}

///|
/// A single SVG path instruction.
///
/// Uppercase variants hold absolute coordinates. The `Rel*` variants are the
/// lowercase (relative) SVG commands (`m`, `l`, `h`, `v`, `c`, `s`, `q`, `t`,
/// `a`) and hold deltas. A `ReducedInstruction` in the TypeScript version is an
/// `Instruction` consisting only of `M`, `L`, `C` and `Z`; an
/// `AbsoluteInstruction` is one without `Rel*` variants.
#derive(Eq, Debug)
pub(all) enum Instruction {
  M(x~ : Double, y~ : Double)
  L(x~ : Double, y~ : Double)
  H(x~ : Double)
  V(y~ : Double)
  C(
    cp1x~ : Double,
    cp1y~ : Double,
    cp2x~ : Double,
    cp2y~ : Double,
    x~ : Double,
    y~ : Double,
  )
  S(cpx~ : Double, cpy~ : Double, x~ : Double, y~ : Double)
  Q(cpx~ : Double, cpy~ : Double, x~ : Double, y~ : Double)
  T(x~ : Double, y~ : Double)
  A(
    rx~ : Double,
    ry~ : Double,
    x_axis_rotation~ : Double,
    large_arc_flag~ : Bool,
    sweep_flag~ : Bool,
    x~ : Double,
    y~ : Double,
  )
  Z
  RelM(dx~ : Double, dy~ : Double)
  RelL(dx~ : Double, dy~ : Double)
  RelH(dx~ : Double)
  RelV(dy~ : Double)
  RelC(
    cp1dx~ : Double,
    cp1dy~ : Double,
    cp2dx~ : Double,
    cp2dy~ : Double,
    dx~ : Double,
    dy~ : Double,
  )
  RelS(cpdx~ : Double, cpdy~ : Double, dx~ : Double, dy~ : Double)
  RelQ(cpdx~ : Double, cpdy~ : Double, dx~ : Double, dy~ : Double)
  RelT(dx~ : Double, dy~ : Double)
  RelA(
    rx~ : Double,
    ry~ : Double,
    x_axis_rotation~ : Double,
    large_arc_flag~ : Bool,
    sweep_flag~ : Bool,
    dx~ : Double,
    dy~ : Double,
  )
}

///|
/// Returns the SVG command letter of an instruction (`"M"`, `"l"`, ...).
pub fn Instruction::type_name(self : Instruction) -> String {
  match self {
    M(..) => "M"
    L(..) => "L"
    H(..) => "H"
    V(..) => "V"
    C(..) => "C"
    S(..) => "S"
    Q(..) => "Q"
    T(..) => "T"
    A(..) => "A"
    Z => "Z"
    RelM(..) => "m"
    RelL(..) => "l"
    RelH(..) => "h"
    RelV(..) => "v"
    RelC(..) => "c"
    RelS(..) => "s"
    RelQ(..) => "q"
    RelT(..) => "t"
    RelA(..) => "a"
  }
}

///|
/// A 2D point.
#derive(Eq, Debug)
pub(all) struct Point {
  x : Double
  y : Double
}

///|
/// Bounding box of a path, as returned by `get_bounding_box`.
#derive(Eq, Debug)
pub(all) struct BoundingBox {
  x1 : Double
  y1 : Double
  x2 : Double
  y2 : Double
  view_box : String
  width : Double
  height : Double
}

///|
/// Result of `get_instruction_index_at_length`.
#derive(Eq, Debug)
pub(all) struct InstructionAtLength {
  index : Int32
  length_into_instruction : Double
}

///|
/// Result of `evolve_path`: values for the `stroke-dasharray` and
/// `stroke-dashoffset` SVG attributes.
#derive(Eq, Debug)
pub(all) struct EvolvedPath {
  stroke_dasharray : String
  stroke_dashoffset : Double
}

///|
/// A debug overlay square returned by `debug_path`.
#derive(Eq, Debug)
pub(all) struct DebugInstruction {
  d : String
  color : String
}

///|
/// Extrapolation behaviour for `interpolate_paths`.
#derive(Eq, Debug)
pub(all) enum ExtrapolateType {
  Extend
  Clamp
  Wrap
}
