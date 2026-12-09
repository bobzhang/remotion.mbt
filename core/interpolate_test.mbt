// Port of packages/core/src/test/interpolate.test.ts
//
// Skipped TS tests (not expressible with MoonBit's types):
// - "Easing array entries must be functions" (non-function easing entry)
// - "Output option validates the output mapping name" (invalid enum string)
// - "Handle bad types" (undefined / wrong JS types as arguments)

///|
/// Jest's `toBeCloseTo(expected, digits)`.
#callsite(autofill(loc))
fn assert_close(
  actual : Double,
  expected : Double,
  digits~ : Int32 = 2,
  loc~ : SourceLoc,
) -> Unit raise {
  if actual == expected {
    return
  }
  let tolerance = @math.pow(10.0, -digits.to_double()) / 2.0
  if !((expected - actual).abs() < tolerance) {
    fail(
      "expected \{actual} to be close to \{expected} (\{digits} digits)",
      loc~,
    )
  }
}

///|
fn remotion_error_message(e : Error) -> String {
  match e {
    @core.RemotionError::TypeError(m) => m
    @core.RemotionError::RangeError(m) => m
    @core.RemotionError::Error(m) => m
    _ => e.to_string()
  }
}

///|
/// Port of `expectToThrow`: the regexes used by the TS tests are literal
/// fragments, so a substring check is equivalent.
#callsite(autofill(loc))
fn expect_to_throw(
  f : () -> Unit raise,
  fragment : String,
  loc~ : SourceLoc,
) -> Unit raise {
  let message = try f() catch {
    e => remotion_error_message(e)
  } noraise {
    _ => fail("expected an error matching \"\{fragment}\"", loc~)
  }
  if !message.contains(fragment) {
    fail("expected error \"\{message}\" to contain \"\{fragment}\"", loc~)
  }
}

///|
fn parse_js_number(s : StringView) -> Double {
  @core.js_number_of_string(s.to_owned())
}

///|
test "Basic interpolations > Input and output range strictly monotonically increasing" {
  assert_eq(@core.interpolate(1, [0, 1], [0, 2]), 2)
}

///|
test "Basic interpolations > Input range strictly monotonically increasing, Output range non-increasing" {
  assert_eq(@core.interpolate(1, [0, 1], [2, 2]), 2)
}

///|
test "Basic interpolations > Interpolate with 4 values, output non-increasing" {
  assert_eq(
    @core.interpolate(@math.PI, [0, 1, 4, 9], [0, 2, 1000, -1000]),
    714.4364894275378,
  )
}

///|
test "Basic interpolations > Interpolate Infinity: output range increasing" {
  assert_eq(
    @core.interpolate(@double.infinity, [0, 1], [0, 2]),
    @double.infinity,
  )
}

///|
test "Basic interpolations > Interpolate Infinity: output range decreasing" {
  assert_eq(
    @core.interpolate(@double.infinity, [0, 1], [1, 0]),
    @double.neg_infinity,
  )
}

///|
test "Must be the same length" {
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(1, [0, 2], [0, 1, 2])) },
    "inputRange (2) and outputRange (3) must have the same length",
  )
}

///|
test "Must pass at least 1 element for input range" {
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(1, [], [])) },
    "inputRange must have at least 1 element",
  )
}

///|
test "Can interpolate a single keyframe" {
  assert_eq(@core.interpolate(-10, [20], [9]), 9)
  assert_eq(@core.interpolate(20, [20], [9]), 9)
  assert_eq(@core.interpolate(30, [20], [9]), 9)
  assert_eq(@core.interpolate(30, [20], [9], extrapolate_right=Identity), 9)
}

///|
test "Can interpolate non-numeric strings in hold mode" {
  let output = [
    "url(\"default.svg\") 12 12, auto", "url(\"cursor.svg\") 12 12, ew-resize", "url(\"pointer.svg\") 12 12, pointer",
  ]
  let easings = [@core.Easing::step1(), @core.Easing::step1()]
  assert_eq(
    @core.interpolate_string(0, [0, 100, 200], output, easings~),
    "url(\"default.svg\") 12 12, auto",
  )
  assert_eq(
    @core.interpolate_string(99.999, [0, 100, 200], output, easings~),
    "url(\"default.svg\") 12 12, auto",
  )
  assert_eq(
    @core.interpolate_string(100, [0, 100, 200], output, easings~),
    "url(\"cursor.svg\") 12 12, ew-resize",
  )
  assert_eq(
    @core.interpolate_string(200, [0, 100, 200], output, easings~),
    "url(\"pointer.svg\") 12 12, pointer",
  )
}

///|
test "Non-numeric strings require hold mode" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate_string(50, [0, 100], ["default", "ne-resize"]))
    },
    "Non-numeric strings can only be interpolated using Easing.step1",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_string(
          50,
          [0, 100],
          ["default", "ne-resize"],
          easing=@core.Easing::linear(),
        ),
      )
    },
    "Non-numeric strings can only be interpolated using Easing.step1",
  )
}

///|
test "A single non-numeric string keyframe does not require easing" {
  assert_eq(@core.interpolate_string(100, [20], ["default"]), "default")
}

///|
test "Can interpolate font weights with an explicit output type" {
  let options = @core.InterpolateOptions::new(output_type=FontWeight)
  assert_eq(
    @core.interpolate_value(0.5, [0, 1], [Str("normal"), Str("bold")], options~),
    Num(550),
  )
  assert_eq(
    @core.interpolate_value(0.5, [0, 1], [Str("100"), Num(900)], options~),
    Num(500),
  )
  assert_eq(
    @core.interpolate_value(0.5, [0, 1], [Str("NORMAL"), Str("BOLD")], options~),
    Num(550),
  )
}

///|
test "Font weight keywords require an explicit output type" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate_string(0.5, [0, 1], ["normal", "bold"]))
    },
    "Non-numeric strings can only be interpolated using Easing.step1",
  )
}

///|
test "Font weights must be absolute values in the CSS range" {
  let options = @core.InterpolateOptions::new(output_type=FontWeight)
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_value(
          0.5,
          [0, 1],
          [Str("lighter"), Str("bold")],
          options~,
        ),
      )
    },
    "Expected \"normal\", \"bold\", or a number between 1 and 1000",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_value(0.5, [0, 1], [Num(0), Num(1001)], options~),
      )
    },
    "Expected \"normal\", \"bold\", or a number between 1 and 1000",
  )
  for invalid_weight in ["1e3", "0x10", " 100 "] {
    expect_to_throw(
      fn() raise {
        ignore(
          @core.interpolate_value(
            0.5,
            [0, 1],
            [Str(invalid_weight), Str("bold")],
            options~,
          ),
        )
      },
      "Expected \"normal\", \"bold\", or a number between 1 and 1000",
    )
  }
}

///|
test "Explicit string output types validate the output range" {
  assert_eq(
    @core.interpolate_string(0.5, [0, 1], ["0deg", "90deg"], output_type=Rotate),
    "45deg",
  )
  assert_eq(
    @core.interpolate_string(
      0.5,
      [0, 1],
      ["left top", "right bottom"],
      output_type=TransformOrigin,
    ),
    "50% 50%",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_string(
          0.5,
          [0, 1],
          ["0deg", "90deg"],
          output_type=Translate,
        ),
      )
    },
    "as translate because it is a rotate value",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_value(
          0.5,
          [0, 1],
          [Num(0), Num(90)],
          options=@core.InterpolateOptions::new(output_type=Rotate),
        ),
      )
    },
    "rotate outputRange must contain strings with the appropriate CSS units",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_string(
          0.5,
          [0, 1],
          ["left top", "right bottom"],
          output_type=Rotate,
        ),
      )
    },
    "as rotate because it is a transform-origin value",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_string(
          0.5,
          [0, 1],
          ["left top", "right bottom"],
          output_type=Translate,
        ),
      )
    },
    "as translate because it is a transform-origin value",
  )
}

///|
test "Easing array with one keyframe accepts no entries" {
  assert_eq(@core.interpolate(0.5, [0], [1], easings=[]), 1)
}

///|
test "Input range must be strictly monotonically non-decreasing" {
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(1, [0, 1, 0.5], [0, 2, 0.2])) },
    "inputRange must be strictly monotonically increasing",
  )
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(0.75, [0, 1, 1], [0, 2, 0])) },
    "inputRange must be strictly monotonically increasing",
  )
}

///|
test "Output range can be non-monotonic" {
  assert_eq(@core.interpolate(0.75, [0, 0.5, 1], [0, 2, 0]), 1)
}

///|
test "Output range monotonically decreasing" {
  assert_eq(@core.interpolate(0.75, [0, 0.5, 1], [0, 2, 2]), 2)
}

///|
test "Cannot have Infinity in input range" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate(1, [@double.neg_infinity, 0], [0, 2]))
    },
    "inputRange must contain only finite numbers, but got [-Infinity,0]",
  )
}

///|
test "Cannot have Infinity in output Range" {
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(1, [0, 1], [@double.infinity, 2])) },
    "outputRange must contain only finite numbers, but got [Infinity,2]",
  )
}

///|
test "Should throw if passing 2x infinity input range" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate(1, [@double.infinity, @double.infinity], [0, 2]))
    },
    "inputRange must contain only finite numbers, but got [Infinity,Infinity]",
  )
}

///|
test "Should throw if passing 2x infinity output range" {
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate(1, [0, 1], [@double.neg_infinity, @double.infinity]),
      )
    },
    "outputRange must contain only finite numbers, but got [-Infinity,Infinity]",
  )
}

///|
test "Should throw on Infinity as third argument" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate(1, [0, 1, @double.infinity], [0, 2, 3]))
    },
    "inputRange must contain only finite numbers, but got [0,1,Infinity]",
  )
}

///|
test "Should throw on Infinity as third argument (duplicate)" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate(1, [0, 1, @double.infinity], [0, 2, 3]))
    },
    "inputRange must contain only finite numbers, but got [0,1,Infinity]",
  )
}

///|
test "Easing test" {
  assert_eq(
    @core.interpolate(0.5, [0, 1], [0, 1], easing=@core.Easing::sin()),
    1.0 - @math.cos(0.5 * @math.PI / 2.0),
  )
}

///|
test "Easing array: one easing per segment between keyframes" {
  let linear = @core.Easing::new(fn(t) { t })
  let quad = @core.Easing::new(fn(t) { t * t })
  // Midpoint of second segment [10, 20]: normalized t = 0.5, quad -> 0.25
  assert_eq(
    @core.interpolate(15, [0, 10, 20], [0, 10, 20], easings=[linear, quad]),
    12.5,
  )
}

///|
test "Easing array: first segment easing only affects first segment" {
  let linear = @core.Easing::new(fn(t) { t })
  let quad = @core.Easing::new(fn(t) { t * t })
  assert_eq(
    @core.interpolate(5, [0, 10, 20], [0, 10, 20], easings=[quad, linear]),
    2.5,
  )
}

///|
test "Easing array: same as single easing when all segments use the same function" {
  let single = @core.interpolate(
    15,
    [0, 10, 20],
    [0, 100, 200],
    easing=@core.Easing::linear(),
  )
  let arrayed = @core.interpolate(15, [0, 10, 20], [0, 100, 200], easings=[
    @core.Easing::linear(),
    @core.Easing::linear(),
  ])
  assert_eq(arrayed, single)
}

///|
test "Easing array must have length inputRange.length - 1" {
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate(1, [0, 10, 20], [0, 1, 2], easings=[
          @core.Easing::linear(),
        ]),
      )
    },
    "When easing is an array, it must have one entry per segment between keyframes (length inputRange.length - 1 = 2), but got length 1",
  )
}

///|
test "Easing array with two keyframes uses a single easing entry" {
  assert_eq(
    @core.interpolate(0.5, [0, 1], [0, 1], easings=[@core.Easing::sin()]),
    1.0 - @math.cos(0.5 * @math.PI / 2.0),
  )
}

///|
test "Easing array with two keyframes rejects more than one entry" {
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate(0.5, [0, 1], [0, 1], easings=[
          @core.Easing::linear(),
          @core.Easing::linear(),
        ]),
      )
    },
    "When easing is an array, it must have one entry per segment between keyframes (length inputRange.length - 1 = 1), but got length 2",
  )
}

///|
test "Output defaults to linear interpolation" {
  assert_eq(@core.interpolate(30, [0, 60], [1, 2]), 1.5)
  assert_eq(@core.interpolate(30, [0, 60], [1, 2], output=Linear), 1.5)
}

///|
test "Perceptual scale output interpolates signed visual area linearly" {
  assert_close(
    @core.interpolate(30, [0, 60], [0, 1], output=PerceptualScale),
    (0.5 : Double).sqrt(),
  )
  assert_close(
    @core.interpolate(30, [0, 60], [0, -1], output=PerceptualScale),
    -(0.5 : Double).sqrt(),
  )
  assert_close(
    @core.interpolate(30, [0, 60], [1, 2], output=PerceptualScale),
    (2.5 : Double).sqrt(),
  )
  assert_close(
    @core.interpolate(30, [0, 60], [2, 1], output=PerceptualScale),
    (2.5 : Double).sqrt(),
  )
  assert_eq(@core.interpolate(30, [0, 60], [1, -1], output=PerceptualScale), 0)
}

///|
test "Perceptual scale output supports multi-keyframe ranges" {
  assert_close(
    @core.interpolate(45, [0, 30, 60], [0, 1, 2], output=PerceptualScale),
    (2.5 : Double).sqrt(),
  )
}

///|
test "Perceptual scale output applies easing before mapping to the output range" {
  assert_close(
    @core.interpolate(
      30,
      [0, 60],
      [0, 1],
      easing=@core.Easing::quad(),
      output=PerceptualScale,
    ),
    0.5,
  )
}

///|
test "Perceptual scale output supports extrapolation" {
  assert_close(
    @core.interpolate(90, [0, 60], [0, 1], output=PerceptualScale),
    (1.5 : Double).sqrt(),
  )
  assert_eq(
    @core.interpolate(
      90,
      [0, 60],
      [0, 1],
      extrapolate_right=Clamp,
      output=PerceptualScale,
    ),
    1,
  )
  assert_eq(
    @core.interpolate(
      -30,
      [0, 60],
      [0, 1],
      extrapolate_left=Identity,
      output=PerceptualScale,
    ),
    -30,
  )
}

///|
test "Perceptual scale output supports tuples and scale strings" {
  let tuple = @core.interpolate_tuple(
    30,
    [0, 60],
    [[0, 0], [1, -1]],
    output=PerceptualScale,
  )
  assert_close(tuple[0], (0.5 : Double).sqrt())
  assert_close(tuple[1], -(0.5 : Double).sqrt())
  let parts = @core.interpolate_string(
      15,
      [0, 30],
      ["0 -1", "1 -4"],
      output=PerceptualScale,
    )
    .split(" ")
    .map(parse_js_number)
    .to_array()
  assert_close(parts[0], (0.5 : Double).sqrt())
  assert_close(parts[1], -(8.5 : Double).sqrt())
}

///|
test "Perceptual scale output supports zero and negative single-value ranges" {
  assert_eq(@core.interpolate(30, [0], [0], output=PerceptualScale), 0)
  assert_eq(@core.interpolate(30, [0], [-1], output=PerceptualScale), -1)
  assert_close(
    @core.interpolate(30, [0, 60], [-1, -2], output=PerceptualScale),
    -(2.5 : Double).sqrt(),
  )
  assert_eq(@core.interpolate(30, [0, 60], [-1, 1], output=PerceptualScale), 0)
}

///|
test "Posterize quantizes the input before interpolating" {
  assert_eq(@core.interpolate(17, [0, 60], [0, 1], posterize=3), 0.25)
  assert_eq(
    @core.interpolate(19, [0, 30, 60], [0, 100, 200], posterize=10),
    33.33333333333333,
  )
}

///|
test "Posterize option must be a positive finite number" {
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(10, [0, 20], [0, 1], posterize=0)) },
    "posterize must be a positive finite number, but got 0",
  )
  expect_to_throw(
    fn() raise { ignore(@core.interpolate(10, [0, 20], [0, 1], posterize=-1)) },
    "posterize must be a positive finite number, but got -1",
  )
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate(10, [0, 20], [0, 1], posterize=@double.infinity))
    },
    "posterize must be a positive finite number, but got Infinity",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate(10, [0, 20], [0, 1], posterize=@double.not_a_number),
      )
    },
    "posterize must be a positive finite number, but got NaN",
  )
}

///|
test "Interpolates numeric tuples component-wise" {
  let start = @core.interpolate_tuple(30, [0, 60], [[0, 0.5], [1, 0.5]])
  assert_eq(start, [0.5, 0.5])
  assert_eq(@core.interpolate_tuple(15, [0, 30], [[1, 2, 3], [2, 4, 6]]), [
    1.5, 3, 4.5,
  ])
  assert_eq(
    @core.interpolate_tuple(75, [0, 50, 100], [[0, 0], [1, 1], [0, 0.5]]),
    [0.5, 0.75],
  )
}

///|
test "Interpolates numeric tuples with one keyframe" {
  assert_eq(@core.interpolate_tuple(999, [0], [[0.2, 0.8]]), [0.2, 0.8])
}

///|
test "Numeric tuple interpolation supports easing, extrapolation and posterization" {
  assert_eq(
    @core.interpolate_tuple(
      15,
      [0, 30],
      [[0, 0], [100, 50]],
      easing=@core.Easing::quad(),
    ),
    [25, 12.5],
  )
  assert_eq(
    @core.interpolate_tuple(
      45,
      [0, 30],
      [[0, 0], [100, 50]],
      extrapolate_right=Clamp,
    ),
    [100, 50],
  )
  assert_eq(
    @core.interpolate_tuple(19, [0, 30], [[0, 0], [90, 30]], posterize=10),
    [30, 10],
  )
}

///|
test "Numeric tuple interpolation throws on type and length mismatches" {
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate_value(0, [0, 1], [Tuple([0, 0.5]), Num(1)]))
    },
    "numeric tuples",
  )
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate_value(0, [0, 1], [Tuple([0, 0.5]), Str("1px")]))
    },
    "supported scale, translate, and rotate strings",
  )
  expect_to_throw(
    fn() raise {
      ignore(@core.interpolate_tuple(0, [0, 1], [[0, 0.5], [1, 0.5, 0]]))
    },
    "outputRange tuples must all have the same length",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_tuple(0, [0, 1], [
          [@double.not_a_number, 0.5],
          [1, 0.5],
        ]),
      )
    },
    "outputRange tuples must contain only finite numbers",
  )
  expect_to_throw(
    fn() raise {
      ignore(
        @core.interpolate_tuple(0, [0, 1], [[@double.infinity, 0.5], [1, 0.5]]),
      )
    },
    "outputRange tuples must contain only finite numbers",
  )
  expect_to_throw(
    fn() raise { ignore(@core.interpolate_tuple(0, [0, 1], [[], [1, 0.5]])) },
    "outputRange tuples must contain at least 1 number",
  )
}

///|
test "Interpolates scale strings" {
  assert_eq(@core.interpolate_string(15, [0, 30], ["1", "2"]), "1.5")
  assert_eq(@core.interpolate_string(15, [0, 30], ["1 2", "2 4"]), "1.5 3")
  assert_eq(@core.interpolate_string(15, [0, 30], ["1", "2 4 3"]), "1.5 2.5 2")
  assert_eq(
    @core.interpolate_value(15, [0, 30], [Num(1), Str("2 4 3")]),
    Str("1.5 2.5 2"),
  )
}

///|
test "Interpolates translate strings" {
  assert_eq(@core.interpolate_string(15, [0, 30], ["0px", "100px"]), "50px")
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["0px 59px", "100px 0px"]),
    "50px 29.5px",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["0px", "100px 50%"]),
    "50px 25%",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["0px 59px 10rem", "100px 0px 20rem"]),
    "50px 29.5px 15rem",
  )
}

///|
test "Interpolates transform-origin keyword strings" {
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["center", "right bottom"]),
    "75% 75%",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["left top", "right bottom"]),
    "50% 50%",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["top left", "bottom right"]),
    "50% 50%",
  )
  assert_eq(@core.interpolate_string(15, [0, 30], ["top", "bottom"]), "50% 50%")
  assert_eq(@core.interpolate_string(15, [0, 30], ["left", "right"]), "50% 50%")
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["left 25%", "right 75%"]),
    "50% 50%",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["top 25%", "75% bottom"]),
    "50% 50%",
  )
}

///|
test "Interpolates transform-origin z components" {
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["left top 10px", "right bottom 30px"]),
    "50% 50% 20px",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["left top", "right bottom 10px"]),
    "50% 50% 5px",
  )
}

///|
test "Interpolates rotate strings" {
  assert_eq(@core.interpolate_string(15, [0, 30], ["0deg", "100deg"]), "50deg")
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["-10.5deg", "20.5deg"]),
    "5deg",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["0deg", "100deg 50deg"]),
    "50deg 25deg",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["0turn", "0.5turn"]),
    "0.25turn",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["x 0deg", "y 100deg"]),
    "0.5 0.5 0 50deg",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], ["0deg", "1 0 0 100deg"]),
    "1 0 0 50deg",
  )
  assert_eq(
    @core.interpolate_string(15, [0, 30], [
      "0deg", "0.901683 0.345591 -0.259873 25.880675deg",
    ]),
    "0.901683 0.345591 -0.259873 12.940338deg",
  )
}

///|
test "String interpolation supports easing, extrapolation and posterization" {
  assert_eq(
    @core.interpolate_string(
      15,
      [0, 30],
      ["0px", "100px"],
      easing=@core.Easing::quad(),
    ),
    "25px",
  )
  assert_eq(
    @core.interpolate_string(
      45,
      [0, 30],
      ["0deg", "100deg"],
      extrapolate_right=Clamp,
    ),
    "100deg",
  )
  assert_eq(
    @core.interpolate_string(
      19,
      [0, 30],
      ["0px 0px", "90px 30px"],
      posterize=10,
    ),
    "30px 10px",
  )
}

///|
test "String interpolation throws on type and unit mismatches" {
  let cases : Array[(String, String, String)] = [
    ("1", "100px", "Cannot interpolate scale values with translate values"),
    ("0deg", "100px", "Cannot interpolate rotate values with translate values"),
    ("0px", "100%", "different units on axis 1"),
    ("0deg", "0.5turn", "different units on axis 1"),
    ("x 0deg", "0 1 0 0.5turn", "different units on axis 4"),
    ("0px", "1px 2px 3px 4px", "1 to 3 components"),
    ("left", "100px 100px", "different units on axis 1"),
    ("left right", "right bottom", "valid transform-origin keyword pair"),
    ("top bottom", "right bottom", "valid transform-origin keyword pair"),
    ("10% left", "right bottom", "horizontal transform-origin keywords"),
    ("left top 50%", "right bottom 10px", "supported transform-origin z length"),
    (
      "left top center", "right bottom 10px", "supported transform-origin z length",
    ),
  ]
  for case in cases {
    let (a, b, fragment) = case
    expect_to_throw(
      fn() raise { ignore(@core.interpolate_string(15, [0, 30], [a, b])) },
      fragment,
    )
  }
}

///|
test "Easing.circle with default extrapolate extend clamps normalized input" {
  assert_eq(
    @core.interpolate(150, [0, 100], [0, 100], easing=@core.Easing::circle()),
    100,
  )
  assert_eq(
    @core.interpolate(-50, [0, 100], [0, 100], easing=@core.Easing::circle()),
    0,
  )
}

///|
test "Extrapolation left test" {
  let test_values : Array[@core.Extrapolate?] = [Some(Extend), None]
  for entry in test_values {
    assert_eq(
      @core.interpolate(-3, [0, 1, 2], [0, 0.5, 1], extrapolate_right?=entry),
      -1.5,
    )
  }
}

///|
test "Extrapolation right test" {
  let test_values : Array[@core.Extrapolate?] = [Some(Extend), None]
  for entry in test_values {
    assert_eq(
      @core.interpolate(3, [0, 1, 2], [0, 0.5, 1], extrapolate_right?=entry),
      1.5,
    )
  }
}

///|
test "Extrapolation identity" {
  assert_eq(
    @core.interpolate(1000, [0, 1, 2], [0, 2, 4], extrapolate_right=Identity),
    1000,
  )
  assert_eq(
    @core.interpolate(-1000, [0, 1, 2], [0, 2, 4], extrapolate_left=Identity),
    -1000,
  )
}

///|
test "Clamp right test" {
  assert_eq(
    @core.interpolate(
      2000,
      [0, 1, 1000],
      [0, 1, -1000],
      extrapolate_right=Clamp,
    ),
    -1000,
  )
}

///|
test "Allow tail spring extends right extrapolation" {
  let tail_value = @core.interpolate(
    60,
    [0, 30],
    [1000, 0],
    extrapolate_right=Clamp,
    easing=@core.Easing::spring(
      allow_tail=true,
      damping=200,
      duration_rest_threshold=0.1,
      mass=1,
      stiffness=100,
    ),
  )
  assert_true(tail_value > 0)
  assert_true(tail_value < 10)
  assert_eq(
    @core.interpolate(
      60,
      [0, 30],
      [1000, 0],
      extrapolate_right=Clamp,
      easing=@core.Easing::spring(
        damping=200,
        duration_rest_threshold=0.1,
        mass=1,
        stiffness=100,
      ),
    ),
    0,
  )
}

///|
fn parse_translate(value : String) -> (Double, Double) {
  let parts = value.split(" ").to_array()
  let strip = fn(s : StringView) {
    parse_js_number(s.to_owned().replace_all(old="px", new=""))
  }
  (strip(parts[0]), strip(parts[1]))
}

///|
test "Allow tail spring keeps previous string segment settling while the next segment starts" {
  let spring_easing = fn(allow_tail : Bool) {
    @core.Easing::spring(
      allow_tail~,
      damping=200,
      duration_rest_threshold=0.03,
      mass=1,
      stiffness=100,
      overshoot_clamping?=if allow_tail { Some(false) } else { None },
    )
  }
  let without_tail = @core.interpolate_string(
    45,
    [0, 30, 60],
    ["0px 1000px", "0px 0px", "1000px 0px"],
    extrapolate_left=Clamp,
    extrapolate_right=Extend,
    easings=[spring_easing(false), spring_easing(false)],
  )
  let with_tail = @core.interpolate_string(
    45,
    [0, 30, 60],
    ["0px 1000px", "0px 0px", "1000px 0px"],
    extrapolate_left=Clamp,
    extrapolate_right=Extend,
    easings=[spring_easing(true), spring_easing(true)],
  )
  let (x_without_tail, y_without_tail) = parse_translate(without_tail)
  let (x_with_tail, y_with_tail) = parse_translate(with_tail)
  assert_true(x_without_tail > 0)
  assert_true(x_with_tail > 0)
  assert_eq(y_without_tail, 0)
  assert_true(y_with_tail > 0)
  assert_true(y_with_tail < 10)
}

///|
fn tail_spring_easing() -> @core.Easing {
  @core.Easing::spring(
    allow_tail=true,
    damping=200,
    duration_rest_threshold=0.02,
    mass=1,
    stiffness=100,
  )
}

///|
test "Allow tail spring stays continuous when followed by a hold segment" {
  let interp = fn(input : Double) raise {
    @core.interpolate(
      input,
      [21, 170, 591],
      [1.26, 6.02, 6.02],
      easings=[tail_spring_easing(), tail_spring_easing()],
      extrapolate_left=Clamp,
      extrapolate_right=Clamp,
      output=PerceptualScale,
    )
  }
  let immediately_before_hold = interp(169.999)
  let at_hold = interp(170)
  assert_close(immediately_before_hold, at_hold, digits=5)
}

///|
test "Allow tail axis rotation keeps its axis while settling into a hold segment" {
  let axis_rotation = "0.945221 -0.227695 0.233905 45.778028deg"
  let interp = fn(input : Double) raise {
    @core.interpolate_string(
      input,
      [21, 170, 591, 620],
      ["0deg", axis_rotation, axis_rotation, "0deg"],
      easings=[tail_spring_easing(), tail_spring_easing(), tail_spring_easing()],
      extrapolate_left=Clamp,
      extrapolate_right=Clamp,
    )
  }
  let at_hold = interp(170)
  let after_hold = interp(171)
  assert_true(after_hold.has_prefix("0.945221 -0.227695 0.233905 "))
  let angle = fn(s : String) {
    parse_js_number(
      s.split(" ").to_array()[3].to_owned().replace_all(old="deg", new=""),
    )
  }
  assert_true(angle(after_hold) > angle(at_hold))
}

///|
test "Clamp left test" {
  assert_eq(
    @core.interpolate(
      -2000,
      [0, 1, 1000],
      [@math.PI, 1, -1000],
      extrapolate_left=Clamp,
    ),
    @math.PI,
  )
}

///|
test "Zig-zag test" {
  let test_values : Array[(Double, Double)] = [
    (3.5, -500),
    (4, -1000),
    (6, 3000),
    (-0.1, -1100),
  ]
  for entry in test_values {
    assert_eq(
      @core.interpolate(entry.0, [1, 2, 3, 4, 5], [0, 1000, 0, -1000, 1000]),
      entry.1,
    )
  }
}

///|
test "wrap option" {
  assert_eq(@core.interpolate(1.5, [0, 1], [0, 2], extrapolate_right=Wrap), 1)
  assert_eq(@core.interpolate(-0.5, [0, 1], [0, 2], extrapolate_left=Wrap), 1)
}
