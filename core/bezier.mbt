// Port of packages/core/src/bezier.ts (from React Native's Animated/bezier.js)

///|
const NEWTON_ITERATIONS : Int32 = 4

///|
const NEWTON_MIN_SLOPE : Double = 0.001

///|
const SUBDIVISION_PRECISION : Double = 0.0000001

///|
const SUBDIVISION_MAX_ITERATIONS : Int32 = 10

///|
const K_SPLINE_TABLE_SIZE : Int32 = 11

///|
const K_SAMPLE_STEP_SIZE : Double = 0.1

///|
fn bz_a(a1 : Double, a2 : Double) -> Double {
  1.0 - 3.0 * a2 + 3.0 * a1
}

///|
fn bz_b(a1 : Double, a2 : Double) -> Double {
  3.0 * a2 - 6.0 * a1
}

///|
fn bz_c(a1 : Double) -> Double {
  3.0 * a1
}

///|
fn calc_bezier(t : Double, a1 : Double, a2 : Double) -> Double {
  ((bz_a(a1, a2) * t + bz_b(a1, a2)) * t + bz_c(a1)) * t
}

///|
fn get_slope(t : Double, a1 : Double, a2 : Double) -> Double {
  3.0 * bz_a(a1, a2) * t * t + 2.0 * bz_b(a1, a2) * t + bz_c(a1)
}

///|
fn binary_subdivide(
  ax : Double,
  a_a : Double,
  a_b : Double,
  mx1 : Double,
  mx2 : Double,
) -> Double {
  let mut aa = a_a
  let mut ab = a_b
  let mut i = 0
  let mut current_t = 0.0
  while true {
    current_t = aa + (ab - aa) / 2.0
    let current_x = calc_bezier(current_t, mx1, mx2) - ax
    if current_x > 0.0 {
      ab = current_t
    } else {
      aa = current_t
    }
    i += 1
    if !(current_x.abs() > SUBDIVISION_PRECISION &&
      i < SUBDIVISION_MAX_ITERATIONS) {
      break
    }
  }
  current_t
}

///|
fn newton_raphson_iterate(
  ax : Double,
  guess : Double,
  mx1 : Double,
  mx2 : Double,
) -> Double {
  let mut t = guess
  for _ in 0..<NEWTON_ITERATIONS {
    let slope = get_slope(t, mx1, mx2)
    if slope == 0.0 {
      return t
    }
    let current_x = calc_bezier(t, mx1, mx2) - ax
    t -= current_x / slope
  }
  t
}

///|
/// Creates a cubic bezier timing function, like CSS `cubic-bezier()`.
/// Raises if the x control points are outside of `[0, 1]`.
pub fn bezier(
  mx1 : Double,
  my1 : Double,
  mx2 : Double,
  my2 : Double,
) -> ((Double) -> Double) raise RemotionError {
  if !(mx1 >= 0.0 && mx1 <= 1.0 && mx2 >= 0.0 && mx2 <= 1.0) {
    raise Error("bezier x values must be in [0, 1] range")
  }
  // The TS version stores samples in a Float32Array.
  let samples = FixedArray::make(K_SPLINE_TABLE_SIZE, 0.0)
  if mx1 != my1 || mx2 != my2 {
    for i in 0..<K_SPLINE_TABLE_SIZE {
      samples[i] = Float::from_double(
        calc_bezier(i.to_double() * K_SAMPLE_STEP_SIZE, mx1, mx2),
      ).to_double()
    }
  }
  fn get_t_for_x(ax : Double) -> Double {
    let mut interval_start = 0.0
    let mut current = 1
    let last = K_SPLINE_TABLE_SIZE - 1
    while current != last && samples[current] <= ax {
      interval_start += K_SAMPLE_STEP_SIZE
      current += 1
    }
    current -= 1
    let dist = (ax - samples[current]) /
      (samples[current + 1] - samples[current])
    let guess = interval_start + dist * K_SAMPLE_STEP_SIZE
    let initial_slope = get_slope(guess, mx1, mx2)
    if initial_slope >= NEWTON_MIN_SLOPE {
      newton_raphson_iterate(ax, guess, mx1, mx2)
    } else if initial_slope == 0.0 {
      guess
    } else {
      binary_subdivide(
        ax,
        interval_start,
        interval_start + K_SAMPLE_STEP_SIZE,
        mx1,
        mx2,
      )
    }
  }

  fn(x : Double) -> Double {
    let clamped = @cmp.minimum(1.0, @cmp.maximum(0.0, x))
    if mx1 == my1 && mx2 == my2 {
      return clamped
    }
    if clamped == 0.0 {
      return 0.0
    }
    if clamped == 1.0 {
      return 1.0
    }
    calc_bezier(get_t_for_x(clamped), my1, my2)
  }
}
