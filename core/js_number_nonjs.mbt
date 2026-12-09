///|
let unseeded_counter : Ref[Double] = Ref(0)

///|
/// `Math.random()` on backends without JavaScript: there is no host entropy
/// to draw on, so this walks a mulberry32 sequence. It is pseudo-random but
/// the same in every run.
pub fn js_math_random() -> Double {
  unseeded_counter.val += 1.0
  mulberry32(unseeded_counter.val)
}
