///|
extern "js" fn ffi_parse_float(s : String) -> Double =
  #|(s) => Number.parseFloat(s)

///|
extern "js" fn ffi_number(s : String) -> Double =
  #|(s) => Number(s)

///|
extern "js" fn ffi_to_fixed_number(x : Double, digits : Int32) -> Double =
  #|(x, d) => Number(x.toFixed(d))

///|
extern "js" fn ffi_math_random() -> Double =
  #|() => Math.random()

///|
/// JavaScript `Number.parseFloat`.
pub fn js_parse_float(s : String) -> Double {
  ffi_parse_float(s)
}

///|
/// JavaScript `Number(string)`.
pub fn js_number_of_string(s : String) -> Double {
  ffi_number(s)
}

///|
/// JavaScript `Number(x.toFixed(digits))`.
pub fn js_to_fixed_number(x : Double, digits : Int32) -> Double {
  ffi_to_fixed_number(x, digits)
}

///|
/// JavaScript `Math.random()`.
pub fn js_math_random() -> Double {
  ffi_math_random()
}
