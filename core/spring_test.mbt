// Port of packages/core/src/test/spring.test.ts and
// packages/core/src/test/measure-spring.test.ts
//
// Skipped TS test: measureSpring({threshold: null}) (null is not a Double).

///|
/// Port of `isApproximatelyTheSame`.
fn is_approximately_the_same(num1 : Double, num2 : Double) -> Bool {
  (num1 - num2).abs() < 0.00001
}

///|
test "Basic spring to equal 0" {
  assert_eq(@core.spring(fps=30, frame=0), 0)
}

///|
test "Basic spring to equal 1" {
  assert_eq(@core.spring(fps=30, frame=0, from=1, to=0), 1)
}

///|
test "Should be approxmiately the same" {
  assert_true(
    is_approximately_the_same(
      @core.spring(fps=30, frame=1),
      0.04941510804510185,
    ),
  )
}

///|
test "Should be close to 1" {
  assert_close(@core.spring(fps=30, frame=100), 1)
}

///|
test "Should be able to set duration for spring" {
  assert_close(@core.spring(fps=30, frame=5, duration_in_frames=5), 1)
}

///|
test "Should be able to set duration for spring when in reverse" {
  assert_close(
    @core.spring(fps=30, frame=5, duration_in_frames=5, reverse=true),
    0,
  )
  assert_close(
    @core.spring(fps=30, frame=0, duration_in_frames=5, reverse=true),
    1,
  )
}

///|
test "Should be able to set duration for spring when in reverse (duplicate)" {
  assert_close(
    @core.spring(fps=30, frame=0, duration_in_frames=5, reverse=true),
    1,
  )
}

///|
test "Should be approxmiately the same when in reverse" {
  assert_close(
    @core.spring(
      fps=30,
      // duration - 1
      frame=@core.measure_spring(fps=30) - 1,
      reverse=true,
    ),
    0.04941510804510185,
  )
}

///|
test "Should be close to 0 when in reverse" {
  assert_close(@core.spring(fps=30, frame=100, reverse=true), 0)
}

///|
test "Should be able to delay a spring > Should clamp all frames before the delay to zero" {
  assert_eq(@core.spring(fps=30, frame=0, delay=25), 0)
  assert_eq(@core.spring(fps=30, frame=15, delay=25), 0)
  assert_eq(@core.spring(fps=30, frame=25, delay=25), 0)
}

///|
test "Should be able to delay a spring > Should start calculations from the delay + 1" {
  assert_true(@core.spring(fps=30, frame=26, delay=25) > 0)
}

///|
test "Should be able to delay a spring > Should be close to 1" {
  assert_close(@core.spring(fps=30, frame=25 + 30, delay=25), 1)
}

///|
test "Should apply delay in the right order" {
  assert_eq(
    @core.spring(fps=30, frame=61, delay=60, duration_in_frames=10),
    @core.spring(fps=30, frame=1, delay=0, duration_in_frames=10),
  )
}

///|
test "weird case" {
  let config = @core.SpringConfig::new(damping=200)
  let val = @core.spring(
    fps=30,
    frame=12 * 30,
    config~,
    delay=12 * 30,
    duration_in_frames=60,
    reverse=true,
  )
  assert_close(val, 1)
  let val2 = @core.spring(
    fps=30,
    frame=12 * 30 + 60,
    config~,
    delay=12 * 30,
    duration_in_frames=60,
    reverse=true,
  )
  assert_close(val2, 0)
}

///|
test "spring should not end too early" {
  let config = @core.SpringConfig::new(damping=200)
  assert_true(@core.spring(fps=30, frame=9, config~, duration_in_frames=10) < 1)
  assert_close(
    @core.spring(fps=30, frame=10, config~, duration_in_frames=10),
    1,
  )
}

///|
test "from / to" {
  assert_close(
    @core.spring(
      fps=30,
      frame=10,
      from=0,
      to=200,
      config=@core.SpringConfig::new(damping=200),
    ),
    169.082,
  )
}

///|
fn check_undefined_config_falls_back(
  config : @core.SpringConfig,
  fps : Double,
) -> Unit raise {
  let value = @core.spring(fps~, frame=10, config~)
  assert_false(value.is_nan())
  assert_eq(
    value,
    @core.spring(
      fps~,
      frame=10,
      config=@core.SpringConfig::new(damping=10, mass=1, stiffness=100),
    ),
  )
  assert_eq(value, @core.spring(fps~, frame=10))
}

// Each case uses its own fps so it does not share cache entries with other
// tests. In MoonBit an "undefined" config property is a `None` field.

///|
test "Undefined config properties should fall back to the defaults > config {damping: undefined}" {
  check_undefined_config_falls_back(
    { ..@core.SpringConfig::default(), damping: None, },
    23,
  )
}

///|
test "Undefined config properties should fall back to the defaults > config {stiffness: undefined}" {
  check_undefined_config_falls_back(
    { ..@core.SpringConfig::default(), stiffness: None, },
    25,
  )
}

///|
test "Undefined config properties should fall back to the defaults > config {mass: undefined}" {
  check_undefined_config_falls_back(
    { ..@core.SpringConfig::default(), mass: None, },
    27,
  )
}

///|
test "Undefined config properties should fall back to the defaults > config {damping: undefined, stiffness: undefined, mass: undefined}" {
  check_undefined_config_falls_back(
    { damping: None, stiffness: None, mass: None, overshoot_clamping: None, },
    29,
  )
}

// measure-spring.test.ts

///|
test "Measure spring should work > test measureSpring()" {
  assert_eq(@core.measure_spring(fps=30), 28)
}

///|
test "Measure spring should work > spring should be close to 1" {
  let duration = @core.measure_spring(fps=30)
  assert_close(@core.spring(fps=30, frame=duration), 1)
}

///|
test "Measure spring should work > spring should not be 1" {
  let duration = @core.measure_spring(fps=30)
  assert_not_eq(@core.spring(fps=30, frame=duration - 1), 1)
}

///|
test "Higher threshold should lead to faster spring" {
  assert_true(
    @core.measure_spring(fps=30, threshold=0.05) <
    @core.measure_spring(fps=30, threshold=0.01),
  )
}

///|
test "Lower threshold should lead to slower spring" {
  assert_true(
    @core.measure_spring(fps=30, threshold=0.001) >
    @core.measure_spring(fps=30, threshold=0.01),
  )
}

///|
test "Threshold edge cases > threshold 0" {
  assert_eq(@core.measure_spring(fps=30, threshold=0), @double.infinity)
}

///|
test "Threshold edge cases > threshold 1" {
  assert_eq(@core.measure_spring(fps=30, threshold=1), 0)
}

///|
test "Threshold edge cases > error cases" {
  expect_to_throw(
    fn() raise {
      ignore(@core.measure_spring(fps=30, threshold=@double.not_a_number))
    },
    "Threshold is NaN",
  )
  expect_to_throw(
    fn() raise {
      ignore(@core.measure_spring(fps=30, threshold=@double.infinity))
    },
    "Threshold is not finite",
  )
}

///|
test "Should throw on invalid FPS" {
  // The TS regex is /"fps" must be positive, but got 0./ where `.` matches
  // the space before "to the measureSpring() function".
  expect_to_throw(
    fn() raise { ignore(@core.measure_spring(fps=0)) },
    "\"fps\" must be positive, but got 0 ",
  )
}
