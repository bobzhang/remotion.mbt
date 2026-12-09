///|
let global_rand : @random.Rand = @random.Rand::new()

///|
/// JavaScript `Number.parseFloat` (approximation for non-JS backends).
pub fn js_parse_float(s : String) -> Double {
  let t = js_trim(s)
  if t.has_prefix("Infinity") || t.has_prefix("+Infinity") {
    return @double.infinity
  }
  if t.has_prefix("-Infinity") {
    return @double.neg_infinity
  }
  match scan_float_prefix(t) {
    Some(len) => {
      let mut text = t.unsafe_substring(start=0, end=len)
      if text.has_suffix(".") {
        text = text.unsafe_substring(start=0, end=text.length() - 1)
      }
      @string.parse_double(text) catch {
        _ => @double.not_a_number
      }
    }
    None => @double.not_a_number
  }
}

///|
fn scan_float_prefix(s : String) -> Int32? {
  let n = s.length()
  let mut i = 0
  if i < n && (s.code_unit_at(i) == '-' || s.code_unit_at(i) == '+') {
    i += 1
  }
  let ds = i
  while i < n && is_digit_unit(s.code_unit_at(i)) {
    i += 1
  }
  let mut digits = i - ds
  if i < n && s.code_unit_at(i) == '.' {
    let save = i
    i += 1
    let fs = i
    while i < n && is_digit_unit(s.code_unit_at(i)) {
      i += 1
    }
    digits += i - fs
    if digits == 0 {
      i = save
    }
  }
  if digits == 0 {
    return None
  }
  if i < n && (s.code_unit_at(i) == 'e' || s.code_unit_at(i) == 'E') {
    let save = i
    i += 1
    if i < n && (s.code_unit_at(i) == '-' || s.code_unit_at(i) == '+') {
      i += 1
    }
    let es = i
    while i < n && is_digit_unit(s.code_unit_at(i)) {
      i += 1
    }
    if i == es {
      i = save
    }
  }
  Some(i)
}

///|
/// JavaScript `Number(string)` (approximation for non-JS backends).
pub fn js_number_of_string(s : String) -> Double {
  let t = js_trim(s)
  if t == "" {
    return 0.0
  }
  match scan_float_prefix(t) {
    Some(len) if len == t.length() => js_parse_float(t)
    _ =>
      match t {
        "Infinity" | "+Infinity" => @double.infinity
        "-Infinity" => @double.neg_infinity
        _ => @double.not_a_number
      }
  }
}

///|
/// JavaScript `Number(x.toFixed(digits))` (approximation for non-JS backends).
pub fn js_to_fixed_number(x : Double, digits : Int32) -> Double {
  let p = @math.pow(10.0, digits.to_double())
  let r = (x * p).abs().round()
  let r = if x < 0.0 { -r } else { r }
  r / p
}

///|
/// JavaScript `Math.random()`.
pub fn js_math_random() -> Double {
  global_rand.double()
}
