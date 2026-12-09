// Port of packages/core/src/test/bezier.test.ts

///|
fn bezier_all_equals(
  be1 : (Double) -> Double,
  be2 : (Double) -> Double,
  samples : Int32,
) -> Unit raise {
  for i in 0..<=samples {
    let x = i.to_double() / samples.to_double()
    assert_close(be1(x), be2(x), digits=3)
  }
}

///|
test "bezier - should create an object" {
  let f = @core.bezier(0, 0, 1, 1)
  ignore(f(0.5))
}

///|
test "bezier - fail with wrong params" {
  let values_to_test : Array[(Double, Double, Double, Double)] = [
    (0.5, 0.5, -5, 0.5),
    (0.5, 0.5, 5, 0.5),
    (-2, 0.5, 0.5, 0.5),
    (2, 0.5, 0.5, 0.5),
  ]
  for entry in values_to_test {
    let (a, b, c, d) = entry
    assert_true((Some(@core.bezier(a, b, c, d)) catch { _ => None }) is None)
  }
}

///|
test "bezier - linear curves" {
  bezier_all_equals(@core.bezier(0, 0, 1, 1), @core.bezier(1, 1, 0, 0), 100)
  bezier_all_equals(@core.bezier(0, 0, 1, 1), fn(x) { x }, 100)
}

///|
test "bezier - right value at extremes" {
  for _ in 0..<10 {
    let a = @core.random_unseeded()
    let b = 2.0 * @core.random_unseeded() - 0.5
    let c = @core.random_unseeded()
    let d = 2.0 * @core.random_unseeded() - 0.5
    let easing = @core.bezier(a, b, c, d)
    assert_eq(easing(0), 0)
    assert_eq(easing(1), 1)
  }
}

///|
test "bezier - clamps evaluation input to [0, 1]" {
  let linear = @core.bezier(0, 0, 1, 1)
  assert_eq(linear(-2), 0)
  assert_eq(linear(3), 1)
  let curved = @core.bezier(0.42, 0, 1, 1)
  let finite = fn(x : Double) { !x.is_nan() && !x.is_inf() }
  assert_true(finite(curved(2)))
  assert_true(finite(curved(-1)))
}
