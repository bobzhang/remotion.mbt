// Port of packages/animation-utils/src/test/interpolate-styles.test.ts

///|
/// Asserts that `f` raises a `RemotionError` with exactly `message`.
fn expect_style_error(
  f : () -> @animation_utils.Style raise @core.RemotionError,
  message : String,
) -> Unit raise {
  try f() catch {
    e => assert_eq(e.message(), message)
  } noraise {
    _ => fail("expected an error")
  }
}

///|
test "If property is omitted, leave it in from previous keyframe" {
  assert_eq(
    @animation_utils.interpolate_styles(0.0, [0.0, 1.0], [
      [("opacity", Num(1.0))],
      [],
    ]),
    [("opacity", Num(1.0))],
  )
}

///|
test "Handle units" {
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("padding", Str("20px 40px"))],
      [("padding", Str("40px 80px"))],
    ]),
    [("padding", Str("30px 60px"))],
  )
}

///|
test "Posterizes input before interpolating styles" {
  assert_eq(
    @animation_utils.interpolate_styles(
      17.0,
      [0.0, 60.0],
      [[("opacity", Num(0.0))], [("opacity", Num(1.0))]],
      posterize=3.0,
    ),
    [("opacity", Num(0.25))],
  )
}

///|
test "Handle units (colors)" {
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("backgroundColor", Str("blue")), ("opacity", Num(0.0))],
      [("backgroundColor", Str("pink")), ("opacity", Num(1.0))],
    ]),
    [("backgroundColor", Str("rgba(128, 96, 229, 1)")), ("opacity", Num(0.5))],
  )
}

///|
test "Throw error on incompatible shorthands" {
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
        [("padding", Str("20px 40px"))],
        [("padding", Str("80px"))],
      ])
    },
    "The start and end values must have the same structure. Start value: 20px 40px, end value: 80px",
  )
}

///|
test "Should throw an error on non-animatable properties" {
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
        [("textAlign", Str("center"))],
        [("textAlign", Str("left"))],
      ])
    },
    "Non-animatable values cannot be interpolated. Start value: center, end value: left",
  )
}

///|
test "Should be able to interpolate transform strings - edge" {
  assert_eq(
    @animation_utils.interpolate_styles(0.0, [0.0, 1.0], [
      [("transform", Str("scale(0.5)"))],
      [("transform", Str("scale(1)"))],
    ]),
    [("transform", Str("scale(0.5)"))],
  )
}

///|
test "Should be able to interpolate transform strings - edge (extend)" {
  assert_eq(
    @animation_utils.interpolate_styles(2.5, [0.0, 1.0, 2.0], [
      [("transform", Str("scale(0.5)"))],
      [("transform", Str("scale(1) translateX(100px) rotate(20deg)"))],
      [("transform", Str("scale(2) translateX(300px) rotate(60deg)"))],
    ]),
    [("transform", Str("scale(2.5) translateX(400px) rotate(80deg)"))],
  )
}

///|
test "Should be able to use extrapolateRight: \"clamp\"" {
  assert_eq(
    @animation_utils.interpolate_styles(
      2.5,
      [0.0, 1.0, 2.0],
      [
        [("transform", Str("scale(0.5)"))],
        [("transform", Str("scale(1) translateX(100px) rotate(20deg)"))],
        [("transform", Str("scale(2) translateX(300px) rotate(60deg)"))],
      ],
      extrapolate_right=Clamp,
    ),
    [("transform", Str("scale(2) translateX(300px) rotate(60deg)"))],
  )
}

///|
test "Should be able to use Easing" {
  assert_eq(
    @animation_utils.interpolate_styles(
      0.5,
      [0.0, 1.0],
      [[("transform", Str("scale(0.5)"))], [("transform", Str("scale(1)"))]],
      extrapolate_right=Clamp,
      easing=@core.Easing::circle(),
    ),
    [("transform", Str("scale(0.5669872981077807)"))],
  )
}

///|
test "Should not be able to interpolate transform with different structure" {
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0, 2.0], [
        [("transform", Str("scale(0.5)"))],
        [("transform", Str("scale(1) translateX(100px) rotate(20deg)"))],
        [("transform", Str("scale(2) translateX(300px) rotate(60deg)"))],
      ])
    },
    "The start and end values must have the same structure. Start value: scale(0.5), end value: scale(1) translateX(100px) rotate(20deg)",
  )
}

///|
test "Should throw on units mismatch" {
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
        [("padding", Str("20px"))],
        [("padding", Str("80%"))],
      ])
    },
    "The units of the start and end values must match. Start value: 20px, end value: 80%",
  )
}

///|
test "Should handle `border`" {
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("border", Str("1px solid black"))],
      [("border", Str("10px solid red"))],
    ]),
    [("border", Str("5.5px solid rgba(128, 0, 0, 1)"))],
  )
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
        [("border", Str("1px solid black"))],
        [("border", Str("10px dotted red"))],
      ])
    },
    "Non-animatable values cannot be interpolated. Start value: 1px solid black, end value: 10px dotted red",
  )
}

///|
test "Should interpolate between 0 and values with units" {
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("padding", Num(0.0))],
      [("padding", Str("10px"))],
    ]),
    [("padding", Str("5px"))],
  )
}

///|
test "Should interpolate between negative values with units" {
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("left", Str("-10px"))],
      [("left", Str("-20px"))],
    ]),
    [("left", Str("-15px"))],
  )
}

///|
test "Should not ignore 0 values" {
  assert_eq(
    @animation_utils.interpolate_styles(0.999, [0.0, 1.0], [
      [("left", Num(1000.0))],
      [("left", Num(0.0))],
    ]),
    [("left", Num(1.0))],
  )
}

///|
test "Should handle negative values in transforms well" {
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("transform", Str(@animation_utils.translate(Num(100.0), y=Num(100.0))))],
      [
        (
          "transform",
          Str(@animation_utils.translate(Num(100.0), y=Num(-100.0))),
        ),
      ],
    ]),
    [("transform", Str("translate(100px, 0px)"))],
  )
}

///|
// Refer https://github.com/remotion-dev/remotion/issues/3922
test "Should assign proper start value from interpolate's inputRange array if first element is greater than input value" {
  assert_eq(
    @animation_utils.interpolate_styles(1.5, [2.0, 3.0], [
      [("opacity", Num(0.0))],
      [("opacity", Num(1.0))],
    ]),
    [("opacity", Num(-0.5))],
  )
}

///|
test "Should apply easing to colors" {
  assert_eq(
    @animation_utils.interpolate_styles(
      0.5,
      [0.0, 1.0],
      [
        [("color", Str("rgb(0, 0, 0)")), ("opacity", Num(0.0))],
        [("color", Str("rgb(200, 200, 200)")), ("opacity", Num(200.0))],
      ],
      easing=@core.Easing::in_(@core.Easing::quad()),
    ),
    [("color", Str("rgba(50, 50, 50, 1)")), ("opacity", Num(50.0))],
  )
}

///|
test "Should repeat all keyframes with extrapolate: \"wrap\"" {
  let styles : Array[@animation_utils.Style] = [
    [("opacity", Num(0.0)), ("transform", Str("translateX(0px)"))],
    [("opacity", Num(100.0)), ("transform", Str("translateX(100px)"))],
    [("opacity", Num(200.0)), ("transform", Str("translateX(200px)"))],
  ]
  assert_eq(
    @animation_utils.interpolate_styles(
      35.0,
      [0.0, 10.0, 30.0],
      styles,
      extrapolate_right=Wrap,
    ),
    [("opacity", Num(50.0)), ("transform", Str("translateX(50px)"))],
  )
  assert_eq(
    @animation_utils.interpolate_styles(
      -5.0,
      [0.0, 10.0, 30.0],
      styles,
      extrapolate_left=Wrap,
    ),
    [("opacity", Num(175.0)), ("transform", Str("translateX(175px)"))],
  )
}

// Additional coverage beyond the TypeScript test suite.

///|
test "validation errors" {
  let styles : Array[@animation_utils.Style] = [
    [("opacity", Num(0.0))],
    [("opacity", Num(1.0))],
  ]
  expect_style_error(
    () => @animation_utils.interpolate_styles(0.5, [0.0], styles),
    "inputRange (1) and outputStylesRange (2) must have the same length",
  )
  expect_style_error(
    () => @animation_utils.interpolate_styles(0.5, [1.0, 0.0], styles),
    "inputRange must be strictly monotonically non-decreasing but got [1,0]",
  )
  expect_style_error(
    () => @animation_utils.interpolate_styles(0.5, [0.0, 1.0 / 0.0], styles),
    "inputRange must contain only finite numbers, but got [0,Infinity]",
  )
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0], [[("opacity", Num(0.0))]])
    },
    "inputRange must have at least 2 elements",
  )
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(
        0.5,
        [0.0, 1.0],
        styles,
        posterize=0.0,
      )
    },
    "posterize must be a positive finite number, but got 0",
  )
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], styles, easings=[])
    },
    "When easing is an array, it must have one entry per segment between keyframes (length inputRange.length - 1 = 1), but got length 0",
  )
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
        [("padding", Num(10.0))],
        [("padding", Str("20px"))],
      ])
    },
    "The start and end values must be of the same type. Start value: 10, end value: 20px",
  )
  expect_style_error(
    () => {
      @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
        [("transform", Str("scale(1)"))],
        [("transform", Str("rotate(1deg)"))],
      ])
    },
    "The start and end values must be of the same type. Start value: scale(1), end value: rotate(1deg)",
  )
}

///|
test "functions, colors and per-segment easings" {
  assert_eq(
    @animation_utils.interpolate_styles(
      1.5,
      [0.0, 1.0, 2.0],
      [
        [("color", Str("#000")), ("filter", Str("blur(0px) brightness(1)"))],
        [("color", Str("#ff0000")), ("filter", Str("blur(10px) brightness(1)"))],
        [
          ("color", Str("hsl(0, 100%, 50%)")),
          ("filter", Str("blur(20px) brightness(2)")),
        ],
      ],
      easings=[@core.Easing::linear(), @core.Easing::linear()],
    ),
    [
      ("color", Str("rgba(255, 0, 0, 1)")),
      ("filter", Str("blur(15px) brightness(1.5)")),
    ],
  )
  // Multi-argument functions keep their argument list.
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("transform", Str("translate(0px, 10%) scale(1)"))],
      [("transform", Str("translate(100px, 30%) scale(3)"))],
    ]),
    [("transform", Str("translate(50px, 20%) scale(2)"))],
  )
  // Keys of the end style that are absent from the start style are dropped.
  assert_eq(
    @animation_utils.interpolate_styles(0.5, [0.0, 1.0], [
      [("opacity", Num(0.0))],
      [("opacity", Num(1.0)), ("scale", Num(2.0))],
    ]),
    [("opacity", Num(0.5))],
  )
}
