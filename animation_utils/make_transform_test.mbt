// Port of packages/animation-utils/src/test/make-transform.test.ts

///|
/// Asserts that `f` raises a `RemotionError` with exactly `message`.
fn expect_message(
  f : () -> String raise @core.RemotionError,
  message : String,
) -> Unit raise {
  try f() catch {
    e => assert_eq(e.message(), message)
  } noraise {
    _ => fail("expected an error")
  }
}

///|
let skew_signatures_message : String =
  #|skew() supports only the following signatures:
  #|skew(angle: AngleUnitString): string;
  #|skew(angle: AngleUnitString, angle2: AngleUnitString): string;
  #|skew(angle: number, unit: AngleUnit): string;
  #|skew(angleX: number, angleY: number): string;
  #|skew(angleX: number, unitX: AngleUnit, angleY: number, unitY: AngleUnit): string;

///|
let translate_signatures_message : String =
  #|translate() supports only the following signatures:
  #|translate(x: LengthPercentageUnitString)
  #|translate(x: number)
  #|translate(x: number, y: number)
  #|translate(translation: number, unit: LengthPercentageUnit)
  #|translate(x: number, unitX: LengthPercentageUnit, y: number, unitY: LengthPercentageUnit): string;

///|
test "makeTransform() should work well - base case" {
  assert_eq(
    @animation_utils.make_transform([
      @animation_utils.scale(2.0),
      @animation_utils.translate_x(Num(100.0)),
    ]),
    "scale(2, 2) translateX(100px)",
  )
}

///|
test "makeTransform() should validate the second scale param" {
  assert_eq(@animation_utils.scale(2.0, y=3.0), "scale(2, 3)")
  expect_message(
    () => @animation_utils.scale(2.0, y=0.0 / 0.0),
    "Argument passed to \"scale\" for param \"y\" is null (must be finite)",
  )
}

///|
test "makeTransform() should allow strings with units" {
  assert_eq(
    @animation_utils.make_transform([
      @animation_utils.rotate(Str("12rad")),
      @animation_utils.rotate3d(10.0, 20.0, 40.0, Str("12deg")),
    ]),
    "rotate(12rad) rotate3d(10, 20, 40, 12deg)",
  )
}

///|
test "makeTransform() should handle skew" {
  assert_eq(@animation_utils.skew(Num(10.0)), "skew(10deg, 10deg)")
  assert_eq(@animation_utils.skew(Num(10.0), unit_x=Rad), "skew(10rad, 10rad)")
  assert_eq(
    @animation_utils.skew(Num(10.0), angle_y=Num(20.0), unit_x=Deg, unit_y=Rad),
    "skew(10deg, 20rad)",
  )
  // `skew(10, 'px', 20, 'deg')` and `skew(10, 'rad', 1)` cannot be written:
  // units are `AngleUnit`s and every combination of numbers and units is a
  // valid call. Mixing a number with a unit string is the remaining invalid
  // signature.
  expect_message(
    () => @animation_utils.skew(Num(10.0), angle_y=Str("1rad")),
    skew_signatures_message,
  )
  assert_eq(@animation_utils.skew_x(Num(10.0), unit=Rad), "skewX(10rad)")
  assert_eq(@animation_utils.skew_x(Str("10rad")), "skewX(10rad)")
}

///|
test "makeTransform() should handle rotate" {
  assert_eq(@animation_utils.rotate(Num(10.0)), "rotate(10deg)")
  assert_eq(@animation_utils.rotate(Str("10deg")), "rotate(10deg)")
  assert_eq(@animation_utils.rotate(Num(12.0), unit=Rad), "rotate(12rad)")
}

///|
test "makeTransform() should handle translate" {
  assert_eq(@animation_utils.translate(Num(10.0)), "translate(10px)")
  assert_eq(@animation_utils.translate(Str("12rem")), "translate(12rem)")
  assert_eq(
    @animation_utils.translate(Num(10.0), y=Num(10.0)),
    "translate(10px, 10px)",
  )
  assert_eq(
    @animation_utils.translate(Num(10.0), unit_x=Percent),
    "translate(10%)",
  )
  assert_eq(
    @animation_utils.translate(
      Num(0.0),
      y=Num(10.0),
      unit_x=Percent,
      unit_y=Percent,
    ),
    "translate(0%, 10%)",
  )
  assert_eq(
    @animation_utils.translate(Str("10px"), y=Str("30%")),
    "translate(10px, 30%)",
  )
  // `translate(0, '%', 10)` cannot be written (a missing `unit_y` defaults to
  // `unit_x`); mixing a number with a unit string is the remaining invalid
  // signature.
  expect_message(
    () => @animation_utils.translate(Num(0.0), y=Str("10%")),
    translate_signatures_message,
  )
}

///|
test "makeTransform() should handle translate3d" {
  assert_eq(
    @animation_utils.translate3d(Str("12px"), Str("12px"), Str("10px")),
    "translate3d(12px, 12px, 10px)",
  )
  assert_eq(
    @animation_utils.translate3d(Num(10.0), Num(0.0), Num(0.0)),
    "translate3d(10px, 0px, 0px)",
  )
  assert_eq(
    @animation_utils.translate3d(
      Num(10.0),
      Num(0.0),
      Num(0.0),
      unit_x=Percent,
      unit_y=Percent,
      unit_z=Px,
    ),
    "translate3d(10%, 0%, 0px)",
  )
}

///|
test "makeTransform() should handle translations" {
  assert_eq(@animation_utils.translate_x(Num(10.0)), "translateX(10px)")
  assert_eq(
    @animation_utils.translate_x(Num(10.0), unit=Percent),
    "translateX(10%)",
  )
  assert_eq(@animation_utils.translate_y(Num(10.0)), "translateY(10px)")
  assert_eq(
    @animation_utils.translate_y(Num(10.0), unit=Percent),
    "translateY(10%)",
  )
  assert_eq(
    @animation_utils.translate_z(Num(10.0), unit=Px),
    "translateZ(10px)",
  )
  assert_eq(@animation_utils.translate_z(Str("12px")), "translateZ(12px)")
}

///|
test "makeTransform() should handle perspective" {
  assert_eq(@animation_utils.perspective(Num(100.0)), "perspective(100px)")
}

// Additional coverage beyond the TypeScript test suite.

///|
test "unit strings are validated" {
  expect_message(
    () => @animation_utils.rotate(Str("10px")),
    "input 10px does not end with a valid unit. Valid units are: rad, deg, grad, turn",
  )
  expect_message(
    () => @animation_utils.translate_x(Str("abc%")),
    "input abc% is not a valid transform. Must be a number or a string ending in one of the following units: px, em, rem, pt, cap, ch, ex, ic, lh, rlh, vmax, vmin, vb, vi, cqw, vh, vw, cqh, cqi, cqb, cqmin, cqmax, cm, mm, Q, in, pc",
  )
  expect_message(
    () => @animation_utils.translate_z(Str("10%")),
    "input 10% does not end with a valid unit. Valid units are: px, em, rem, pt, cap, ch, ex, ic, lh, rlh, vmax, vmin, vb, vi, cqw, vh, vw, cqh, cqi, cqb, cqmin, cqmax, cm, mm, Q, in, pc",
  )
}

///|
test "remaining helpers" {
  assert_eq(
    @animation_utils.matrix(1.0, 0.5, -0.5, 1.0, 10.0, 20.5),
    "matrix(1, 0.5, -0.5, 1, 10, 20.5)",
  )
  assert_eq(
    @animation_utils.matrix3d(
      1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 10.0, 20.0, 30.0,
      1.0,
    ),
    "matrix3d(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 10, 20, 30, 1)",
  )
  expect_message(
    () => @animation_utils.matrix(1.0, 0.0, 0.0, 1.0, 1.0 / 0.0, 0.0),
    "Argument passed to \"matrix\" for param \"tx\" is null (must be finite)",
  )
  assert_eq(@animation_utils.scale(1.5), "scale(1.5, 1.5)")
  assert_eq(@animation_utils.scale3d(1.0, 2.0, 3.0), "scale3d(1, 2, 3)")
  assert_eq(@animation_utils.scale_x(2.0), "scaleX(2)")
  assert_eq(@animation_utils.scale_y(2.0), "scaleY(2)")
  assert_eq(@animation_utils.scale_z(2.0), "scaleZ(2)")
  assert_eq(@animation_utils.rotate_x(Num(45.0)), "rotateX(45deg)")
  assert_eq(@animation_utils.rotate_y(Num(0.5), unit=Turn), "rotateY(0.5turn)")
  assert_eq(@animation_utils.rotate_z(Str("1grad")), "rotateZ(1grad)")
  assert_eq(@animation_utils.skew_y(Num(-5.0)), "skewY(-5deg)")
  assert_eq(
    @animation_utils.skew(Str("10rad"), angle_y=Str("5deg")),
    "skew(10rad, 5deg)",
  )
  assert_eq(@animation_utils.perspective(Num(2.0), unit=Em), "perspective(2em)")
  assert_eq(@animation_utils.perspective(Str("3rem")), "perspective(3rem)")
  expect_message(
    () => @animation_utils.translate3d(Num(1.0), Num(0.0), Num(0.0 / 0.0)),
    "Argument passed to \"translate3d\" for param \"z\" is null (must be finite)",
  )
}
