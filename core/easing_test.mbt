// Port of packages/core/src/test/easing.test.ts

///|
let easing_numbers_to_test : Array[Double] = [-0.5, 0, 0.4, 0.5, 0.7, 1, 1.5]

///|
/// Matches clamping in `Easing.circle` / `Easing.bounce` for tests that
/// compare to reference impls.
fn easing_clamp_unit(t : Double) -> Double {
  @cmp.minimum(1.0, @cmp.maximum(0.0, t))
}

///|
fn reference_out(f : (Double) -> Double) -> (Double) -> Double {
  fn(n) { 1.0 - f(1.0 - n) }
}

///|
fn reference_in_out(f : (Double) -> Double) -> (Double) -> Double {
  fn(n) {
    if n >= 0.5 {
      1.0 - f((1.0 - n) * 2.0) / 2.0
    } else {
      f(n * 2.0) / 2.0
    }
  }
}

///|
#callsite(autofill(loc))
fn assert_easing_matches(
  easing : @core.Easing,
  reference : (Double) -> Double,
  loc~ : SourceLoc,
) -> Unit raise {
  for n in easing_numbers_to_test {
    assert_eq(easing.apply(n), reference(n), msg="at \{n}", loc~)
  }
}

///|
fn ref_step0(n : Double) -> Double {
  if n > 0.0 {
    1.0
  } else {
    0.0
  }
}

///|
test "Easing step0 > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::step0()), ref_step0)
}

///|
test "Easing step0 > Easing Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::step0()),
    reference_out(ref_step0),
  )
}

///|
test "Easing step0 > Easing In Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::step0()),
    reference_in_out(ref_step0),
  )
}

///|
fn ref_step1(n : Double) -> Double {
  if n >= 1.0 {
    1.0
  } else {
    0.0
  }
}

///|
test "Easing step1 > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::step1()), ref_step1)
}

///|
test "Easing step1 > Easing Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::step1()),
    reference_out(ref_step1),
  )
}

///|
test "Easing step1 > Easing In Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::step1()),
    reference_in_out(ref_step1),
  )
}

///|
test "Easing linear > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::linear()), fn(n) { n })
}

///|
test "Easing linear > Easing In Out" {
  assert_easing_matches(@core.Easing::out(@core.Easing::linear()), fn(n) { n })
}

///|
test "Easing linear > Easing Out" {
  assert_easing_matches(@core.Easing::in_out(@core.Easing::linear()), fn(n) {
    n
  })
}

///|
fn ref_quad(n : Double) -> Double {
  n * n
}

///|
test "Easing Quadratic > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::quad()), ref_quad)
}

///|
test "Easing Quadratic > Easing In Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::quad()),
    reference_out(ref_quad),
  )
}

///|
test "Easing Quadratic > Easing Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::quad()),
    reference_in_out(ref_quad),
  )
}

///|
fn ref_cubic(n : Double) -> Double {
  n * n * n
}

///|
test "Easing Cubic > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::cubic()), ref_cubic)
}

///|
test "Easing Cubic > Easing In Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::cubic()),
    reference_out(ref_cubic),
  )
}

///|
test "Easing Cubic > Easing Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::cubic()),
    reference_in_out(ref_cubic),
  )
}

///|
fn ref_circle(n : Double) -> Double {
  let u = easing_clamp_unit(n)
  1.0 - (1.0 - u * u).sqrt()
}

///|
test "Easing Circle > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::circle()), ref_circle)
}

///|
test "Easing Circle > Easing In Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::circle()),
    reference_out(ref_circle),
  )
}

///|
test "Easing Circle > Easing Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::circle()),
    reference_in_out(ref_circle),
  )
}

///|
fn ref_exp(n : Double) -> Double {
  @math.pow(2.0, 10.0 * (n - 1.0))
}

///|
test "Easing Exp > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::exp()), ref_exp)
}

///|
test "Easing Exp > Easing In Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::exp()),
    reference_out(ref_exp),
  )
}

///|
test "Easing Exp > Easing Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::exp()),
    reference_in_out(ref_exp),
  )
}

///|
fn ref_bounce(n : Double) -> Double {
  let u = easing_clamp_unit(n)
  if u < 1.0 / 2.75 {
    return 7.5625 * u * u
  }
  if u < 2.0 / 2.75 {
    let t2_ = u - 1.5 / 2.75
    return 7.5625 * t2_ * t2_ + 0.75
  }
  if u < 2.5 / 2.75 {
    let t2_ = u - 2.25 / 2.75
    return 7.5625 * t2_ * t2_ + 0.9375
  }
  let t2 = u - 2.625 / 2.75
  7.5625 * t2 * t2 + 0.984375
}

///|
test "Easing Bounce > Easing In" {
  assert_easing_matches(@core.Easing::in_(@core.Easing::bounce()), ref_bounce)
}

///|
test "Easing Bounce > Easing In Out" {
  assert_easing_matches(
    @core.Easing::out(@core.Easing::bounce()),
    reference_out(ref_bounce),
  )
}

///|
test "Easing Bounce > Easing Out" {
  assert_easing_matches(
    @core.Easing::in_out(@core.Easing::bounce()),
    reference_in_out(ref_bounce),
  )
}

///|
test "Easing spring > matches a duration-stretched spring" {
  let config = @core.SpringConfig::new(damping=12, mass=0.8, stiffness=150)
  let easing = @core.Easing::spring(damping=12, mass=0.8, stiffness=150)
  for t in [0.1, 0.25, 0.5, 0.75, 0.9] {
    assert_eq(
      easing.apply(t),
      @core.spring(fps=30, frame=t * 30, duration_in_frames=30, config~),
    )
  }
}

///|
test "Easing spring > supports a custom rest threshold" {
  let config = @core.SpringConfig::new(damping=200, mass=1, stiffness=100)
  let duration_rest_threshold = 0.1
  let easing = @core.Easing::spring(
    damping=200,
    mass=1,
    stiffness=100,
    duration_rest_threshold~,
  )
  for t in [0.1, 0.25, 0.5, 0.75, 0.9] {
    assert_eq(
      easing.apply(t),
      @core.spring(
        fps=30,
        frame=t * 30,
        duration_in_frames=30,
        duration_rest_threshold~,
        config~,
      ),
    )
  }
}

///|
test "Easing spring > can leave a spring tail after the easing duration" {
  let config = @core.SpringConfig::new(damping=200, mass=1, stiffness=100)
  let duration_rest_threshold = 0.1
  let easing = @core.Easing::spring(
    damping=200,
    mass=1,
    stiffness=100,
    allow_tail=true,
    duration_rest_threshold~,
  )
  let natural_duration = @core.measure_spring(
    fps=30,
    config~,
    threshold=duration_rest_threshold,
  )
  assert_eq(
    easing.apply(0.5),
    @core.spring(fps=30, frame=natural_duration * 0.5, config~),
  )
  assert_true(easing.apply(1) < 1)
  assert_true(easing.apply(1.5) > easing.apply(1))
  assert_true(easing.apply(2) <= 1)
}

///|
test "Easing spring > clamps the endpoints" {
  let easing = @core.Easing::spring()
  assert_eq(easing.apply(-1), 0)
  assert_eq(easing.apply(0), 0)
  assert_eq(easing.apply(1), 1)
  assert_eq(easing.apply(2), 1)
}

///|
test "Easing spring > supports overshoot clamping" {
  assert_true(@core.Easing::spring().apply(0.5) > 1)
  assert_eq(@core.Easing::spring(overshoot_clamping=true).apply(0.5), 1)
}
