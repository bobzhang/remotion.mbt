// SPDX-License-Identifier: MIT
// Ported from @remotion/fonts (see LICENSE.md in this directory), plus the
// font registry that Remotion keeps in its core package.

///|
/// The format of a font file.
#derive(Debug, Eq)
pub(all) enum FontFormat {
  Woff2
  Woff
  Opentype
  Truetype
}

///|
/// The name used in CSS `format(...)`, e.g. `"woff2"`.
pub fn FontFormat::css_name(self : FontFormat) -> String {
  match self {
    Woff2 => "woff2"
    Woff => "woff"
    Opentype => "opentype"
    Truetype => "truetype"
  }
}

///|
/// The MIME type of the format, e.g. `"font/woff2"`.
pub fn FontFormat::mime(self : FontFormat) -> String {
  match self {
    Woff2 => "font/woff2"
    Woff => "font/woff"
    Opentype => "font/otf"
    Truetype => "font/ttf"
  }
}

///|
fn format_of_extension(ext : StringView) -> FontFormat? {
  match ext.to_lower() {
    "woff2" => Some(Woff2)
    "woff" => Some(Woff)
    "otf" => Some(Opentype)
    "ttf" => Some(Truetype)
    _ => None
  }
}

///|
/// The text after the last `.` of `s`, if any.
fn extension(s : StringView) -> StringView? {
  match s.rev_find(".") {
    Some(i) => Some(s[i + 1:])
    None => None
  }
}

///|
/// `getFontFormat()`: guesses the format from the file extension of `url`.
///
/// ```mbt check
/// test {
///   assert_eq(@fonts.get_font_format("/fonts/Inter.woff2?v=2"), Woff2)
/// }
/// ```
pub fn get_font_format(url : String) -> FontFormat raise {
  // The last path segment, without query or fragment.
  let path = match url.find_by(c => c == '?' || c == '#') {
    Some(i) => url[:i]
    None => url[:]
  }
  let segment = match path.rev_find("/") {
    Some(i) => path[i + 1:]
    None => path
  }
  let from_path = match extension(segment) {
    Some(ext) => format_of_extension(ext)
    None => None
  }
  match from_path {
    Some(format) => format
    None =>
      match extension(url).bind(format_of_extension) {
        Some(format) => format
        None => {
          let shown = if url.length() > 200 { "\{url[:200]}..." } else { url }
          fail(
            "Could not automatically derive font format from the URL \"\{shown}\". Pass the \"format\" parameter explicitly (\"woff2\", \"woff\", \"opentype\" or \"truetype\").",
          )
        }
      }
  }
}

///|
/// A loaded font face: its file and its `@font-face` descriptors (CSS
/// values such as `"700"` or `"italic"`; `None` leaves the default).
#derive(Debug)
pub(all) struct FontFace {
  family : String
  data : Bytes
  format : FontFormat
  weight : String?
  style : String?
  stretch : String?
  unicode_range : String?
  display : String?
  feature_settings : String?
  ascent_override : String?
  descent_override : String?
  line_gap_override : String?
}

///|
/// Quotes `s` as a CSS string.
fn css_string(s : String) -> String {
  let sb = StringBuilder()
  sb.write_char('"')
  for c in s {
    match c {
      '"' | '\\' => {
        sb.write_char('\\')
        sb.write_char(c)
      }
      '\n' => sb.write_string("\\a ")
      c => sb.write_char(c)
    }
  }
  sb.write_char('"')
  sb.to_string()
}

///|
/// The `@font-face` rule for this face, with the font inlined as a `data:`
/// URL so that it works where URLs cannot be loaded, like an SVG image.
pub fn FontFace::to_css(self : FontFace) -> String {
  let sb = StringBuilder()
  sb.write_string("@font-face{font-family:\{css_string(self.family)};")
  sb.write_string(
    "src:url(data:\{self.format.mime()};base64,\{@base64.encode(self.data)}) format(\"\{self.format.css_name()}\")",
  )
  let descriptors = [
    ("font-weight", self.weight),
    ("font-style", self.style),
    ("font-stretch", self.stretch),
    ("unicode-range", self.unicode_range),
    ("font-display", self.display),
    ("font-feature-settings", self.feature_settings),
    ("ascent-override", self.ascent_override),
    ("descent-override", self.descent_override),
    ("line-gap-override", self.line_gap_override),
  ]
  for d in descriptors {
    if d.1 is Some(value) {
      sb.write_string(";\{d.0}:\{value}")
    }
  }
  sb.write_char('}')
  sb.to_string()
}

///|
let registry : Array[FontFace] = []

///|
/// Records a loaded font so that renderers can embed it. `load_font` calls
/// this; call it yourself to use font bytes you already have.
pub fn register_font_face(face : FontFace) -> Unit {
  registry.push(face)
}

///|
/// The fonts registered so far, in order.
pub fn registered_font_faces() -> Array[FontFace] {
  registry.copy()
}

///|
/// `@font-face` rules for every registered font, for `@ui.render_to_svg`.
pub fn registered_font_css() -> String {
  registry.map(face => face.to_css()).join("\n")
}
