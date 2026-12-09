///|
extern "js" fn ffi_math_random() -> Double =
  #|() => Math.random()

///|
/// JavaScript `Math.random()`. This is the one number helper that needs the
/// host: MoonBit has no source of entropy of its own on JS.
pub fn js_math_random() -> Double {
  ffi_math_random()
}
