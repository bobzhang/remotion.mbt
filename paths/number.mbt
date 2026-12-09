///|
/// Formats a number the same way JavaScript's `String(number)` does.
/// `Double::to_string` already follows the JS algorithm on all backends.
fn js_string(x : Double) -> String {
  x.to_string()
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// Whitespace as matched by JavaScript's `\s` and trimmed by `String#trim`.
fn is_js_whitespace(c : Char) -> Bool {
  match c {
    ' ' | '\t' | '\n' | '\r' | '\u{0B}' | '\u{0C}' | '\u{A0}' | '\u{1680}' =>
      true
    '\u{2028}'
    | '\u{2029}'
    | '\u{202F}'
    | '\u{205F}'
    | '\u{3000}'
    | '\u{FEFF}' => true
    _ => c >= '\u{2000}' && c <= '\u{200A}'
  }
}

///|
fn js_trim(s : StringView) -> String {
  let chars = s.to_array()
  let mut start = 0
  let mut end = chars.length()
  while start < end && is_js_whitespace(chars[start]) {
    start += 1
  }
  while end > start && is_js_whitespace(chars[end - 1]) {
    end -= 1
  }
  String::from_array(chars[start:end])
}

///|
/// Parses a decimal literal of the form
/// `[+-]?(digits[.digits*]|.digits)([eE][+-]?digits)?`. Returns `None` if
/// the whole string is not such a literal.
fn parse_decimal_literal(s : StringView) -> Double? {
  let chars = s.to_array()
  let n = chars.length()
  let mut i = 0
  let mut negative = false
  if i < n && (chars[i] == '+' || chars[i] == '-') {
    negative = chars[i] == '-'
    i += 1
  }
  let buf = StringBuilder()
  let int_start = i
  while i < n && is_digit(chars[i]) {
    buf.write_char(chars[i])
    i += 1
  }
  let int_digits = i - int_start
  let mut frac_digits = 0
  if i < n && chars[i] == '.' {
    i += 1
    let frac_start = i
    let frac = StringBuilder()
    while i < n && is_digit(chars[i]) {
      frac.write_char(chars[i])
      i += 1
    }
    frac_digits = i - frac_start
    if frac_digits > 0 {
      if int_digits == 0 {
        buf.write_char('0')
      }
      buf.write_char('.')
      buf.write_string(frac.to_string())
    }
  }
  if int_digits == 0 && frac_digits == 0 {
    return None
  }
  if i < n && (chars[i] == 'e' || chars[i] == 'E') {
    i += 1
    buf.write_char('e')
    if i < n && (chars[i] == '+' || chars[i] == '-') {
      buf.write_char(chars[i])
      i += 1
    }
    let exp_start = i
    while i < n && is_digit(chars[i]) {
      buf.write_char(chars[i])
      i += 1
    }
    if i == exp_start {
      return None
    }
  }
  if i != n {
    return None
  }
  // A syntactically valid literal only fails to parse on overflow.
  let v = @string.parse_double(buf.to_string()) catch { _ => @double.infinity }
  Some(if negative { -v } else { v })
}

///|
/// JavaScript `Number(string)` for the decimal subset relevant to SVG data
/// (also accepts `Infinity` and `0x`/`0o`/`0b` integers). Returns NaN when the
/// string is not a number. An empty / whitespace-only string is `0`.
fn js_number(s : StringView) -> Double {
  let t = js_trim(s)
  if t.length() == 0 {
    return 0.0
  }
  match t {
    "Infinity" | "+Infinity" => return @double.infinity
    "-Infinity" => return @double.neg_infinity
    _ => ()
  }
  match parse_decimal_literal(t) {
    Some(v) => return v
    None => ()
  }
  let chars = t.to_array()
  if chars.length() > 2 && chars[0] == '0' {
    let radix = match chars[1] {
      'x' | 'X' => 16
      'o' | 'O' => 8
      'b' | 'B' => 2
      _ => return @double.not_a_number
    }
    let mut v = 0.0
    for c in chars[2:] {
      let d = match c {
        '0'..<='9' => c.to_int() - '0'.to_int()
        'a'..<='f' => c.to_int() - 'a'.to_int() + 10
        'A'..<='F' => c.to_int() - 'A'.to_int() + 10
        _ => return @double.not_a_number
      }
      if d >= radix {
        return @double.not_a_number
      }
      v = v * radix.to_double() + d.to_double()
    }
    return v
  }
  @double.not_a_number
}
