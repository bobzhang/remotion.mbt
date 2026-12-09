// Port of packages/core/src/random.ts

///|
fn imul(a : Int32, b : Int32) -> Int32 {
  a * b // MoonBit Int multiplication wraps at 32 bits, like Math.imul
}

///|
fn mulberry32(a : Double) -> Double {
  // `a + 0x6d2b79f5` is a double addition in JS, coerced to int32 afterwards.
  let t0 = a + 1831565813.0
  let t = to_int32(t0)
  let t = imul(t ^ (t.reinterpret_as_uint() >> 15).reinterpret_as_int(), t | 1)
  let inner = imul(
    t ^ (t.reinterpret_as_uint() >> 7).reinterpret_as_int(),
    t | 61,
  )
  let t = t ^ to_int32(t.to_double() + inner.to_double())
  uint32_of_int(t ^ (t.reinterpret_as_uint() >> 14).reinterpret_as_int()) /
  4294967296.0
}

///|
fn hash_code(s : String) -> Int32 {
  let mut hash = 0
  for i in 0..<s.length() {
    let chr = s.code_unit_at(i).to_int()
    hash = (hash << 5) - hash + chr
  }
  hash
}

///|
/// Deterministic pseudo-random number in `[0, 1)` for a string seed: the same
/// seed always gives the same number (`random("seed")` in Remotion).
pub fn random(seed : String) -> Double {
  mulberry32(hash_code(seed).to_double())
}

///|
/// Deterministic pseudo-random number in `[0, 1)` for a numeric seed
/// (`random(42)` in Remotion).
pub fn random_num(seed : Double) -> Double {
  mulberry32(seed * 10000000000.0)
}

///|
/// Non-deterministic random number in `[0, 1)` (`random(null)` in Remotion).
pub fn random_unseeded() -> Double {
  js_math_random()
}
