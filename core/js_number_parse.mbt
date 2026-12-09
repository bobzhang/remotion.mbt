// JavaScript's string-to-number conversions and `toFixed`, written in
// MoonBit so that every backend gets the same, exact results.

///|
/// A decimal literal split into its parts, e.g. `-1.25e3`.
priv struct Decimal {
  negative : Bool
  int_digits : StringView
  frac_digits : StringView
  exponent : StringView
}

///|
/// Scans the longest `StrDecimalLiteral` (without `Infinity`) at the start
/// of `s`: `[+-] digits [. digits] [(e|E) [+-] digits]`, where either the
/// integer or the fraction digits may be empty but not both.
fn scan_decimal(s : StringView) -> (Decimal, Int32)? {
  let n = s.length()
  let digits_from = (start : Int32) => {
    let mut i = start
    while i < n && is_digit_unit(s.code_unit_at(i)) {
      i += 1
    }
    i
  }
  let mut i = 0
  let negative = n > 0 && s.code_unit_at(0) == '-'
  if n > 0 && (s.code_unit_at(0) == '-' || s.code_unit_at(0) == '+') {
    i = 1
  }
  let int_start = i
  i = digits_from(i)
  let int_digits = s[int_start:i]
  let mut frac_digits = s[i:i]
  if i < n && s.code_unit_at(i) == '.' {
    let frac_end = digits_from(i + 1)
    if int_digits.length() > 0 || frac_end > i + 1 {
      frac_digits = s[i + 1:frac_end]
      i = frac_end
    }
  }
  if int_digits.length() == 0 && frac_digits.length() == 0 {
    return None
  }
  let mut exponent = s[i:i]
  if i < n && (s.code_unit_at(i) == 'e' || s.code_unit_at(i) == 'E') {
    let mut j = i + 1
    if j < n && (s.code_unit_at(j) == '-' || s.code_unit_at(j) == '+') {
      j += 1
    }
    let exp_end = digits_from(j)
    if exp_end > j {
      exponent = s[i + 1:exp_end]
      i = exp_end
    }
  }
  Some(({ negative, int_digits, frac_digits, exponent, }, i))
}

///|
/// The correctly rounded value of a scanned decimal.
fn Decimal::to_double(self : Decimal) -> Double {
  let int_part = if self.int_digits.length() == 0 {
    "0"
  } else {
    self.int_digits.to_owned()
  }
  let frac_part = if self.frac_digits.length() == 0 {
    "0"
  } else {
    self.frac_digits.to_owned()
  }
  let exp_part = if self.exponent.length() == 0 {
    ""
  } else {
    "e\{self.exponent}"
  }
  let magnitude = @string.parse_double("\{int_part}.\{frac_part}\{exp_part}") catch {
    // Only out-of-range exponents fail: they overflow to Infinity or
    // underflow to 0, as in JavaScript.
    _ => {
      let all_zero = (int_part + frac_part).iter().all(c => c == '0')
      if all_zero || self.exponent.has_prefix("-") {
        0.0
      } else {
        @double.infinity
      }
    }
  }
  if self.negative {
    -magnitude
  } else {
    magnitude
  }
}

///|
/// `Infinity` with an optional sign at the start of `s`.
fn infinity_prefix(s : StringView) -> Double? {
  if s.has_prefix("Infinity") || s.has_prefix("+Infinity") {
    Some(@double.infinity)
  } else if s.has_prefix("-Infinity") {
    Some(@double.neg_infinity)
  } else {
    None
  }
}

///|
/// JavaScript `Number.parseFloat(s)`: the longest decimal prefix after
/// leading whitespace, or `NaN`.
pub fn js_parse_float(s : String) -> Double {
  let t = js_trim(s)
  match infinity_prefix(t) {
    Some(inf) => inf
    None =>
      match scan_decimal(t) {
        Some((decimal, _)) => decimal.to_double()
        None => @double.not_a_number
      }
  }
}

///|
/// JavaScript `Number(s)` for strings: the whole trimmed string must be a
/// number (`""` is 0; `0x`, `0o` and `0b` prefixes are allowed).
pub fn js_number_of_string(s : String) -> Double {
  let t = js_trim(s)
  if t == "" {
    return 0.0
  }
  let radix = if t.length() > 2 && t.code_unit_at(0) == '0' {
    match t.code_unit_at(1) {
      'x' | 'X' => 16
      'o' | 'O' => 8
      'b' | 'B' => 2
      _ => 0
    }
  } else {
    0
  }
  if radix != 0 {
    let digits = t[2:]
    let valid = digits
      .iter()
      .all(c => {
        let v = match c {
          '0'..<='9' => c.to_int() - '0'.to_int()
          'a'..<='f' => c.to_int() - 'a'.to_int() + 10
          'A'..<='F' => c.to_int() - 'A'.to_int() + 10
          _ => 99
        }
        v < radix
      })
    return if valid {
      (@string.parse_bigint(digits, radix~) catch {
        _ => return @double.not_a_number
      }).to_double()
    } else {
      @double.not_a_number
    }
  }
  match t {
    "Infinity" | "+Infinity" => @double.infinity
    "-Infinity" => @double.neg_infinity
    _ =>
      match scan_decimal(t) {
        Some((decimal, len)) if len == t.length() => decimal.to_double()
        _ => @double.not_a_number
      }
  }
}

///|
/// JavaScript `Number(x.toFixed(digits))` for `digits` in 0..=100: `x`
/// rounded to `digits` decimals, with ties rounded away from zero, computed
/// on the exact binary value of `x` as the specification requires.
pub fn js_to_fixed_number(x : Double, digits : Int32) -> Double {
  if x.is_nan() || x.is_inf() || x.abs() >= 1.0e21 {
    return x
  }
  // `toFixed` takes the sign off first, so ties go away from zero; -0 has
  // no sign there and comes back as +0.
  let negative = x < 0.0
  let bits = x.abs().reinterpret_as_uint64()
  let biased_exponent = (bits >> 52).to_int()
  let fraction = bits & ((1UL << 52) - 1)
  let (mantissa, exponent) = if biased_exponent == 0 {
    (fraction, -1074)
  } else {
    (fraction | (1UL << 52), biased_exponent - 1075)
  }
  // x = mantissa * 2^exponent; find the integer n closest to x * 10^digits.
  let scaled = @bigint.BigInt::from_uint64(mantissa) *
    @bigint.BigInt::from_int(10).pow(@bigint.BigInt::from_int(digits))
  let n = if exponent >= 0 {
    scaled << exponent
  } else {
    let shift = -exponent
    let quotient = scaled >> shift
    let remainder = scaled - (quotient << shift)
    let half = @bigint.BigInt::from_int(1) << (shift - 1)
    if remainder >= half {
      quotient + @bigint.BigInt::from_int(1)
    } else {
      quotient
    }
  }
  let magnitude = @string.parse_double("\{n}e-\{digits}") catch {
    _ => @double.not_a_number
  }
  if negative {
    -magnitude
  } else {
    magnitude
  }
}
