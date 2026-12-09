// Port of packages/core/src/interpolate-colors.ts
// (originally from react-native-reanimated's Colors.ts)

///|
/// A tiny cursor used to emulate the (unanchored) regular expressions of the
/// TS implementation without a regex engine.
priv struct Cursor {
  s : String
  mut i : Int32
}

///|
fn Cursor::peek(self : Cursor) -> Int32 {
  if self.i < self.s.length() {
    self.s.code_unit_at(self.i).to_int()
  } else {
    -1
  }
}

///|
fn Cursor::skip_ws(self : Cursor) -> Int32 {
  let start = self.i
  while self.i < self.s.length() && is_js_space(self.peek()) {
    self.i += 1
  }
  self.i - start
}

///|
fn Cursor::eat(self : Cursor, lit : String) -> Bool {
  let n = lit.length()
  if self.i + n <= self.s.length() &&
    self.s.unsafe_substring(start=self.i, end=self.i + n) == lit {
    self.i += n
    true
  } else {
    false
  }
}

///|
/// `[-+]?\d*\.?\d+`
fn Cursor::number(self : Cursor) -> String? {
  match scan_number(self.s, self.i) {
    Some(len) => {
      let r = self.s.unsafe_substring(start=self.i, end=self.i + len)
      self.i += len
      Some(r)
    }
    None => None
  }
}

///|
/// `[-+]?\d*\.?\d+%`
fn Cursor::percentage(self : Cursor) -> String? {
  let save = self.i
  match self.number() {
    Some(n) if self.eat("%") => Some(n + "%")
    _ => {
      self.i = save
      None
    }
  }
}

///|
/// `(?:none|[-+]?\d*\.?\d+(?:%|deg|rad|grad|turn)?)`
fn Cursor::modern_value(self : Cursor) -> String? {
  if self.eat("none") {
    return Some("none")
  }
  guard self.number() is Some(n) else { return None }
  for unit in ["%", "deg", "rad", "grad", "turn"] {
    if self.eat(unit) {
      return Some(n + unit)
    }
  }
  Some(n)
}

///|
/// Emulates `new RegExp(name + '\\(\\s*(A)\\s*,\\s*(B)...\\s*\\)').exec(s)`.
fn match_call(
  s : String,
  name : String,
  args : Array[(Cursor) -> String?],
) -> Array[String]? {
  let n = name.length()
  for start in 0..<s.length() {
    if start + n > s.length() ||
      s.unsafe_substring(start~, end=start + n) != name {
      continue
    }
    let c = { s, i: start + n, }
    if !c.eat("(") {
      continue
    }
    let caps = []
    let mut ok = true
    for k, arg in args {
      if k > 0 {
        ignore(c.skip_ws())
        if !c.eat(",") {
          ok = false
          break
        }
      }
      ignore(c.skip_ws())
      match arg(c) {
        Some(v) => caps.push(v)
        None => {
          ok = false
          break
        }
      }
    }
    if !ok {
      continue
    }
    ignore(c.skip_ws())
    if c.eat(")") {
      return Some(caps)
    }
  }
  None
}

///|
/// Emulates the `modernColorCall(name)` regex:
/// `name\(\s*(V)\s+(V)\s+(V)(?:\s*\/\s*(V))?\s*\)`.
fn match_modern(s : String, name : String) -> (Array[String], String?)? {
  let n = name.length()
  for start in 0..<s.length() {
    if start + n > s.length() ||
      s.unsafe_substring(start~, end=start + n) != name {
      continue
    }
    let c = { s, i: start + n, }
    if !c.eat("(") {
      continue
    }
    ignore(c.skip_ws())
    guard c.modern_value() is Some(a) else { continue }
    if c.skip_ws() == 0 {
      continue
    }
    guard c.modern_value() is Some(b) else { continue }
    if c.skip_ws() == 0 {
      continue
    }
    guard c.modern_value() is Some(d) else { continue }
    let after_third = c.i
    let mut alpha = None
    ignore(c.skip_ws())
    if c.eat("/") {
      ignore(c.skip_ws())
      match c.modern_value() {
        Some(v) => alpha = Some(v)
        None => c.i = after_third
      }
    } else {
      c.i = after_third
    }
    ignore(c.skip_ws())
    if c.eat(")") {
      return Some(([a, b, d], alpha))
    }
  }
  None
}

///|
fn hex_value(c : Int32) -> Int32? {
  if c >= '0' && c <= '9' {
    Some(c - '0')
  } else if c >= 'a' && c <= 'f' {
    Some(c - 'a' + 10)
  } else if c >= 'A' && c <= 'F' {
    Some(c - 'A' + 10)
  } else {
    None
  }
}

///|
/// Parses `^#([0-9a-fA-F]{len})$` into its digits.
fn match_hex(s : String, len : Int32) -> Array[Int32]? {
  if s.length() != len + 1 || s.code_unit_at(0) != '#' {
    return None
  }
  let out = []
  for i in 1..<s.length() {
    match hex_value(s.code_unit_at(i).to_int()) {
      Some(v) => out.push(v)
      None => return None
    }
  }
  Some(out)
}

///|
fn hex_digits_to_uint(ds : Array[Int32]) -> UInt32 {
  let mut v = 0U
  for d in ds {
    v = (v << 4) | d.reinterpret_as_uint()
  }
  v
}

///|
fn hue2rgb(p : Double, q : Double, t : Double) -> Double {
  let mut t = t
  if t < 0.0 {
    t += 1.0
  }
  if t > 1.0 {
    t -= 1.0
  }
  if t < 1.0 / 6.0 {
    return p + (q - p) * 6.0 * t
  }
  if t < 1.0 / 2.0 {
    return q
  }
  if t < 2.0 / 3.0 {
    return p + (q - p) * (2.0 / 3.0 - t) * 6.0
  }
  p
}

///|
fn round_i(x : Double) -> Int32 {
  to_int32(js_round(x))
}

///|
fn hsl_to_rgb(h : Double, s : Double, l : Double) -> Int32 {
  let q = if l < 0.5 { l * (1.0 + s) } else { l + s - l * s }
  let p = 2.0 * l - q
  let r = hue2rgb(p, q, h + 1.0 / 3.0)
  let g = hue2rgb(p, q, h)
  let b = hue2rgb(p, q, h - 1.0 / 3.0)
  (round_i(r * 255.0) << 24) |
  (round_i(g * 255.0) << 16) |
  (round_i(b * 255.0) << 8)
}

///|
fn parse255(s : String) -> Int32 {
  let x = js_round(js_parse_float(s))
  if x < 0.0 {
    0
  } else if x > 255.0 {
    255
  } else {
    to_int32(x)
  }
}

///|
fn parse360(s : String) -> Double {
  let x = js_parse_float(s)
  (x % 360.0 + 360.0) % 360.0 / 360.0
}

///|
fn parse1(s : String) -> Int32 {
  let x = js_parse_float(s)
  if x < 0.0 {
    0
  } else if x > 1.0 {
    255
  } else {
    round_i(x * 255.0)
  }
}

///|
fn parse_percentage(s : String) -> Double {
  let x = js_parse_float(s)
  if x < 0.0 {
    0.0
  } else if x > 100.0 {
    1.0
  } else {
    x / 100.0
  }
}

///|
fn parse_modern_component(s : String, percent_scale : Double) -> Double {
  if s == "none" {
    return 0.0
  }
  if s.has_suffix("%") {
    return js_parse_float(s) / 100.0 * percent_scale
  }
  js_parse_float(s)
}

///|
fn parse_hue_angle(s : String) -> Double {
  if s == "none" {
    return 0.0
  }
  let mut degrees = js_parse_float(s)
  if s.has_suffix("grad") {
    degrees *= 0.9
  } else if s.has_suffix("rad") {
    degrees = degrees * 180.0 / @math.PI
  } else if s.has_suffix("turn") {
    degrees *= 360.0
  }
  let normalized = degrees % 360.0
  if normalized < 0.0 {
    (normalized + 360.0) % 360.0
  } else {
    normalized
  }
}

///|
fn clamp01(v : Double) -> Double {
  // Math.max(0, Math.min(1, v)) propagates NaN.
  if v.is_nan() {
    v
  } else {
    @cmp.maximum(0.0, @cmp.minimum(1.0, v))
  }
}

///|
fn parse_modern_alpha(s : String?) -> Double {
  match s {
    None | Some("none") => 1.0
    Some(s) =>
      if s.has_suffix("%") {
        clamp01(js_parse_float(s) / 100.0)
      } else {
        clamp01(js_parse_float(s))
      }
  }
}

///|
fn linear_to_srgb(c : Double) -> Double {
  if c <= 0.0031308 {
    12.92 * c
  } else {
    1.055 * @math.pow(c, 1.0 / 2.4) - 0.055
  }
}

///|
fn rgb_float_to_int(
  r : Double,
  g : Double,
  b : Double,
  alpha : Double,
) -> UInt32 {
  let ri = round_i(clamp01(r) * 255.0)
  let gi = round_i(clamp01(g) * 255.0)
  let bi = round_i(clamp01(b) * 255.0)
  let ai = round_i(clamp01(alpha) * 255.0)
  ((ri << 24) | (gi << 16) | (bi << 8) | ai).reinterpret_as_uint()
}

///|
fn oklab_to_srgb(
  l : Double,
  a : Double,
  b : Double,
) -> (Double, Double, Double) {
  let l_ = l + 0.3963377774 * a + 0.2158037573 * b
  let m_ = l - 0.1055613458 * a - 0.0638541728 * b
  let s_ = l - 0.0894841775 * a - 1.291485548 * b
  let l3 = l_ * l_ * l_
  let m3 = m_ * m_ * m_
  let s3 = s_ * s_ * s_
  let r = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3
  let g = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3
  let bl = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.707614701 * s3
  (linear_to_srgb(r), linear_to_srgb(g), linear_to_srgb(bl))
}

///|
fn lab_to_srgb(l : Double, a : Double, b : Double) -> (Double, Double, Double) {
  let epsilon = 216.0 / 24389.0
  let kappa = 24389.0 / 27.0
  let xn = 0.95047
  let yn = 1.0
  let zn = 1.08883
  let fy = (l + 16.0) / 116.0
  let fx = a / 500.0 + fy
  let fz = fy - b / 200.0
  let fx3 = fx * fx * fx
  let fz3 = fz * fz * fz
  let xr = if fx3 > epsilon { fx3 } else { (116.0 * fx - 16.0) / kappa }
  let yr = if l > kappa * epsilon {
    @math.pow((l + 16.0) / 116.0, 3.0)
  } else {
    l / kappa
  }
  let zr = if fz3 > epsilon { fz3 } else { (116.0 * fz - 16.0) / kappa }
  let x = xr * xn
  let y = yr * yn
  let z = zr * zn
  let r = 3.2404542 * x - 1.5371385 * y - 0.4985314 * z
  let g = -0.969266 * x + 1.8760108 * y + 0.041556 * z
  let bl = 0.0556434 * x - 0.2040259 * y + 1.0572252 * z
  (linear_to_srgb(r), linear_to_srgb(g), linear_to_srgb(bl))
}

///|
fn hwb_to_srgb(h : Double, w : Double, bk : Double) -> (Double, Double, Double) {
  if w + bk >= 1.0 {
    let gray = w / (w + bk)
    return (gray, gray, gray)
  }
  let r = hue2rgb(0.0, 1.0, h + 1.0 / 3.0)
  let g = hue2rgb(0.0, 1.0, h)
  let bl = hue2rgb(0.0, 1.0, h - 1.0 / 3.0)
  let factor = 1.0 - w - bk
  (r * factor + w, g * factor + w, bl * factor + w)
}

///|
/// Parses a CSS color into `0xRRGGBBAA`. Supports hex (3/4/6/8 digits), named
/// colors, `rgb()`/`rgba()`, `hsl()`/`hsla()`, `oklch()`, `oklab()`, `lab()`,
/// `lch()` and `hwb()`.
pub fn normalize_color(color : String) -> UInt32 raise RemotionError {
  if match_hex(color, 6) is Some(ds) {
    return (hex_digits_to_uint(ds) << 8) | 0xffU
  }
  if color_names.get(color) is Some(v) {
    return v
  }
  let n = fn(c : Cursor) { c.number() }
  let pct = fn(c : Cursor) { c.percentage() }
  if match_call(color, "rgb", [n, n, n]) is Some(m) {
    return ((parse255(m[0]) << 24) |
    (parse255(m[1]) << 16) |
    (parse255(m[2]) << 8) |
    0xff).reinterpret_as_uint()
  }
  if match_call(color, "rgba", [n, n, n, n]) is Some(m) {
    return ((parse255(m[0]) << 24) |
    (parse255(m[1]) << 16) |
    (parse255(m[2]) << 8) |
    parse1(m[3])).reinterpret_as_uint()
  }
  if match_hex(color, 3) is Some(ds) {
    return hex_digits_to_uint([ds[0], ds[0], ds[1], ds[1], ds[2], ds[2], 15, 15])
  }
  if match_hex(color, 8) is Some(ds) {
    return hex_digits_to_uint(ds)
  }
  if match_hex(color, 4) is Some(ds) {
    return hex_digits_to_uint([
      ds[0],
      ds[0],
      ds[1],
      ds[1],
      ds[2],
      ds[2],
      ds[3],
      ds[3],
    ])
  }
  if match_call(color, "hsl", [n, pct, pct]) is Some(m) {
    return (hsl_to_rgb(
      parse360(m[0]),
      parse_percentage(m[1]),
      parse_percentage(m[2]),
    ) |
    0xff).reinterpret_as_uint()
  }
  if match_call(color, "hsla", [n, pct, pct, n]) is Some(m) {
    return (hsl_to_rgb(
      parse360(m[0]),
      parse_percentage(m[1]),
      parse_percentage(m[2]),
    ) |
    parse1(m[3])).reinterpret_as_uint()
  }
  if match_modern(color, "oklch") is Some((m, a)) {
    let l = parse_modern_component(m[0], 1.0)
    let c = parse_modern_component(m[1], 0.4)
    let h = parse_hue_angle(m[2]) * @math.PI / 180.0
    let (r, g, b) = oklab_to_srgb(l, c * @math.cos(h), c * @math.sin(h))
    return rgb_float_to_int(r, g, b, parse_modern_alpha(a))
  }
  if match_modern(color, "oklab") is Some((m, a)) {
    let (r, g, b) = oklab_to_srgb(
      parse_modern_component(m[0], 1.0),
      parse_modern_component(m[1], 0.4),
      parse_modern_component(m[2], 0.4),
    )
    return rgb_float_to_int(r, g, b, parse_modern_alpha(a))
  }
  if match_modern(color, "lab") is Some((m, a)) {
    let (r, g, b) = lab_to_srgb(
      parse_modern_component(m[0], 100.0),
      parse_modern_component(m[1], 125.0),
      parse_modern_component(m[2], 125.0),
    )
    return rgb_float_to_int(r, g, b, parse_modern_alpha(a))
  }
  if match_modern(color, "lch") is Some((m, a)) {
    let l = parse_modern_component(m[0], 100.0)
    let c = parse_modern_component(m[1], 150.0)
    let h = parse_hue_angle(m[2]) * @math.PI / 180.0
    let (r, g, b) = lab_to_srgb(l, c * @math.cos(h), c * @math.sin(h))
    return rgb_float_to_int(r, g, b, parse_modern_alpha(a))
  }
  if match_modern(color, "hwb") is Some((m, a)) {
    let (r, g, b) = hwb_to_srgb(
      parse_hue_angle(m[0]) / 360.0,
      parse_modern_component(m[1], 1.0),
      parse_modern_component(m[2], 1.0),
    )
    return rgb_float_to_int(r, g, b, parse_modern_alpha(a))
  }
  raise Error("invalid color string \{color} provided")
}

///|
/// `processColor`: parses a CSS color into `0xAARRGGBB`.
pub fn process_color(color : String) -> UInt32 raise RemotionError {
  let c = normalize_color(color)
  (c << 24) | (c >> 8)
}

///|
fn color_opacity(c : UInt32) -> Double {
  ((c >> 24) & 255U).to_double() / 255.0
}

///|
fn color_red(c : UInt32) -> Double {
  ((c >> 16) & 255U).to_double()
}

///|
fn color_green(c : UInt32) -> Double {
  ((c >> 8) & 255U).to_double()
}

///|
fn color_blue(c : UInt32) -> Double {
  (c & 255U).to_double()
}

///|
/// `interpolateColors()`: maps `input` from `input_range` onto CSS colors and
/// returns an `rgba(r, g, b, a)` string. The input is always clamped.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @core.interpolate_colors(0.5, [0.0, 1.0], ["red", "blue"]),
///     "rgba(128, 0, 128, 1)",
///   )
/// }
/// ```
pub fn interpolate_colors(
  input : Double,
  input_range : ArrayView[Double],
  output_range : ArrayView[String],
  easing? : Easing,
  easings? : Array[Easing],
  posterize? : Double,
) -> String raise RemotionError {
  if input_range.length() != output_range.length() {
    raise TypeError(
      "inputRange (\{input_range.length()} values provided) and outputRange (\{output_range.length()} values provided) must have the same length",
    )
  }
  let colors = output_range.map(fn(c) raise RemotionError { process_color(c) })
  let channel = fn(f : (UInt32) -> Double) raise RemotionError {
    interpolate(
      input,
      input_range,
      colors.map(f)[:],
      easing?,
      easings?,
      extrapolate_left=Clamp,
      extrapolate_right=Clamp,
      posterize?,
    )
  }
  let r = js_round(channel(color_red))
  let g = js_round(channel(color_green))
  let b = js_round(channel(color_blue))
  let a = js_to_fixed_number(channel(color_opacity), 3)
  "rgba(\{js_number_to_string(r)}, \{js_number_to_string(g)}, \{js_number_to_string(b)}, \{js_number_to_string(a)})"
}
