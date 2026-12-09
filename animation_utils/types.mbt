// Port of packages/animation-utils/src/type.ts

///|
/// A CSS value that is either a plain number or a string.
///
/// - As an argument of the transform helpers (`rotate`, `translate`, ...),
///   `Num(n)` is a bare number to which the (default or explicit) unit is
///   appended, while `Str(s)` is a number that already carries its unit, such
///   as `"12rad"` or `"10%"`; the unit arguments are ignored for `Str`.
/// - As a value of a `Style`, it mirrors a React CSS property value, which is
///   either a number (`opacity: 1`) or a string (`padding: "20px 40px"`).
#derive(Eq, Debug)
pub(all) enum CssValue {
  Num(Double)
  Str(String)
}

///|
/// Formats the value like JavaScript's `String(value)`.
pub impl Show for CssValue with fn output(self, logger) {
  logger.write_string(self.to_js_string())
}

///|
/// JavaScript `String(value)`.
fn CssValue::to_js_string(self : CssValue) -> String {
  match self {
    Num(n) => @core.js_number_to_string(n)
    Str(s) => s
  }
}

///|
/// A CSS style: an ordered list of `(property, value)` pairs, the MoonBit
/// counterpart of a React `CSSProperties` object. Property names are expected
/// to be unique.
pub type Style = Array[(String, CssValue)]

///|
/// CSS angle units (`AngleUnit` in the TypeScript package).
#derive(Eq, Debug)
pub(all) enum AngleUnit {
  Rad
  Deg
  Grad
  Turn
}

///|
/// The CSS spelling of the unit, e.g. `"deg"`.
pub fn AngleUnit::to_css(self : AngleUnit) -> String {
  match self {
    Rad => "rad"
    Deg => "deg"
    Grad => "grad"
    Turn => "turn"
  }
}

///|
/// CSS length units (`LengthUnit` in the TypeScript package).
#derive(Eq, Debug)
pub(all) enum LengthUnit {
  Px
  Em
  Rem
  Pt
  Cap
  Ch
  Ex
  Ic
  Lh
  Rlh
  Vmax
  Vmin
  Vb
  Vi
  Cqw
  Vh
  Vw
  Cqh
  Cqi
  Cqb
  Cqmin
  Cqmax
  Cm
  Mm
  Q
  In
  Pc
}

///|
/// The CSS spelling of the unit, e.g. `"px"`.
pub fn LengthUnit::to_css(self : LengthUnit) -> String {
  match self {
    Px => "px"
    Em => "em"
    Rem => "rem"
    Pt => "pt"
    Cap => "cap"
    Ch => "ch"
    Ex => "ex"
    Ic => "ic"
    Lh => "lh"
    Rlh => "rlh"
    Vmax => "vmax"
    Vmin => "vmin"
    Vb => "vb"
    Vi => "vi"
    Cqw => "cqw"
    Vh => "vh"
    Vw => "vw"
    Cqh => "cqh"
    Cqi => "cqi"
    Cqb => "cqb"
    Cqmin => "cqmin"
    Cqmax => "cqmax"
    Cm => "cm"
    Mm => "mm"
    Q => "Q"
    In => "in"
    Pc => "pc"
  }
}

///|
/// CSS length units plus `%` (`LengthPercentageUnit` in the TypeScript
/// package). The constructors share their names with `LengthUnit`; the
/// expected type picks the right one, e.g. `unit=Percent` or `unit=Rem`.
#derive(Eq, Debug)
pub(all) enum LengthPercentageUnit {
  Percent
  Px
  Em
  Rem
  Pt
  Cap
  Ch
  Ex
  Ic
  Lh
  Rlh
  Vmax
  Vmin
  Vb
  Vi
  Cqw
  Vh
  Vw
  Cqh
  Cqi
  Cqb
  Cqmin
  Cqmax
  Cm
  Mm
  Q
  In
  Pc
}

///|
/// The CSS spelling of the unit, e.g. `"%"` or `"px"`.
pub fn LengthPercentageUnit::to_css(self : LengthPercentageUnit) -> String {
  match self {
    Percent => "%"
    Px => "px"
    Em => "em"
    Rem => "rem"
    Pt => "pt"
    Cap => "cap"
    Ch => "ch"
    Ex => "ex"
    Ic => "ic"
    Lh => "lh"
    Rlh => "rlh"
    Vmax => "vmax"
    Vmin => "vmin"
    Vb => "vb"
    Vi => "vi"
    Cqw => "cqw"
    Vh => "vh"
    Vw => "vw"
    Cqh => "cqh"
    Cqi => "cqi"
    Cqb => "cqb"
    Cqmin => "cqmin"
    Cqmax => "cqmax"
    Cm => "cm"
    Mm => "mm"
    Q => "Q"
    In => "in"
    Pc => "pc"
  }
}

///|
/// `lengthUnits` of the TypeScript package, in its order.
let length_units : Array[String] = [
  "px", "em", "rem", "pt", "cap", "ch", "ex", "ic", "lh", "rlh", "vmax", "vmin",
  "vb", "vi", "cqw", "vh", "vw", "cqh", "cqi", "cqb", "cqmin", "cqmax", "cm", "mm",
  "Q", "in", "pc",
]

///|
/// `angleUnits` of the TypeScript package.
let angle_units : Array[String] = ["rad", "deg", "grad", "turn"]

///|
/// `lengthPercentageUnits` of the TypeScript package.
let length_percentage_units : Array[String] = ["%", ..length_units]
