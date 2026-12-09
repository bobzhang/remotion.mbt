///|
/// JavaScript `ToInt32`: wraps a double into the signed 32-bit range.
pub fn to_int32(x : Double) -> Int32 {
  if x.is_nan() || x.is_inf() {
    return 0
  }
  let t = x.trunc()
  let two32 = 4294967296.0
  let m = t - (t / two32).floor() * two32 // in [0, 2^32)
  let m = if m >= 2147483648.0 { m - two32 } else { m }
  m.to_int()
}

///|
/// JavaScript `ToUint32` as a double in `[0, 2^32)`.
pub fn to_uint32(x : Double) -> Double {
  let i = to_int32(x)
  if i < 0 {
    i.to_double() + 4294967296.0
  } else {
    i.to_double()
  }
}

///|
/// Unsigned 32-bit view of an `Int` bit pattern, as a double (`x >>> 0`).
pub fn uint32_of_int(i : Int32) -> Double {
  if i < 0 {
    i.to_double() + 4294967296.0
  } else {
    i.to_double()
  }
}

///|
/// JavaScript `Math.round`: rounds half-way cases towards `+Infinity`.
pub fn js_round(x : Double) -> Double {
  if x.is_nan() || x.is_inf() {
    return x
  }
  let f = x.floor()
  let r = if x - f >= 0.5 { f + 1.0 } else { f }
  // Math.round(-0.2) is -0 in JS.
  if r == 0.0 && (x < 0.0 || 1.0 / x < 0.0) {
    -0.0
  } else {
    r
  }
}

///|
/// JavaScript `Math.sign`.
pub fn js_sign(x : Double) -> Double {
  if x.is_nan() {
    x
  } else if x > 0.0 {
    1.0
  } else if x < 0.0 {
    -1.0
  } else {
    x
  }
}

///|
/// JavaScript `String(number)` formatting.
pub fn js_number_to_string(x : Double) -> String {
  x.to_string()
}

///|
/// Remotion's `normalizeNumber`: rounds to 6 decimal places.
pub fn normalize_number(value : Double) -> Double {
  js_round(value * 1000000.0) / 1000000.0
}

///|
fn is_digit_unit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// Length of the longest prefix of `s` (from `start`) matching the JS regex
/// `[-+]?\d*\.?\d+` (greedy), or `None`.
fn scan_number(s : String, start : Int32) -> Int32? {
  let n = s.length()
  let mut i = start
  if i < n && (s.code_unit_at(i) == '-' || s.code_unit_at(i) == '+') {
    i += 1
  }
  let int_start = i
  while i < n && is_digit_unit(s.code_unit_at(i)) {
    i += 1
  }
  let int_digits = i - int_start
  if i + 1 < n &&
    s.code_unit_at(i) == '.' &&
    is_digit_unit(s.code_unit_at(i + 1)) {
    i += 1
    while i < n && is_digit_unit(s.code_unit_at(i)) {
      i += 1
    }
    Some(i - start)
  } else if int_digits > 0 {
    Some(i - start)
  } else {
    None
  }
}

///|
fn is_js_space(c : Int32) -> Bool {
  c == 0x20 ||
  c == 0x09 ||
  c == 0x0a ||
  c == 0x0b ||
  c == 0x0c ||
  c == 0x0d ||
  c == 0xa0 ||
  c == 0x1680 ||
  (c >= 0x2000 && c <= 0x200a) ||
  c == 0x2028 ||
  c == 0x2029 ||
  c == 0x202f ||
  c == 0x205f ||
  c == 0x3000 ||
  c == 0xfeff
}

///|
/// JavaScript `String.prototype.trim`.
pub fn js_trim(s : String) -> String {
  let n = s.length()
  let mut a = 0
  while a < n && is_js_space(s.code_unit_at(a).to_int()) {
    a += 1
  }
  let mut b = n
  while b > a && is_js_space(s.code_unit_at(b - 1).to_int()) {
    b -= 1
  }
  s.unsafe_substring(start=a, end=b)
}

///|
/// JavaScript `s.trim().split(/\s+/)`.
pub fn js_split_whitespace(s : String) -> Array[String] {
  let t = js_trim(s)
  let out = []
  let n = t.length()
  let mut start = 0
  let mut i = 0
  while i < n {
    if is_js_space(t.code_unit_at(i).to_int()) {
      out.push(t.unsafe_substring(start~, end=i))
      while i < n && is_js_space(t.code_unit_at(i).to_int()) {
        i += 1
      }
      start = i
    } else {
      i += 1
    }
  }
  out.push(t.unsafe_substring(start~, end=n))
  out
}

///|
/// Formats an array like JavaScript `arr.join(',')`.
pub fn js_join_numbers(arr : ArrayView[Double], sep~ : String = ",") -> String {
  let sb = StringBuilder()
  for i, x in arr {
    if i > 0 {
      sb.write_string(sep)
    }
    sb.write_string(js_number_to_string(x))
  }
  sb.to_string()
}
