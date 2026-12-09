// Port of packages/core/src/test/interpolateColors.test.ts

///|
fn ic(
  input : Double,
  range : Array[Double],
  colors : Array[String],
  easing? : @core.Easing,
  easings? : Array[@core.Easing],
  posterize? : Double,
) -> String {
  @core.interpolate_colors(input, range, colors, easing?, easings?, posterize?) catch {
    e => "ERR: " + e.message()
  }
}

///|
test "Throws if color string is not right" {
  assert_eq(
    ic(1, [0, 1], ["#fabgdf", "#ffaabb"]),
    "ERR: invalid color string #fabgdf provided",
  )
}

///|
test "inputRange and outputRange must be of same length" {
  assert_eq(
    ic(1, [1, 2, 3], ["#ffffff", "#aaaaaa"]),
    "ERR: inputRange (3 values provided) and outputRange (2 values provided) must have the same length",
  )
}

///|
test "Basic interpolate Colors" {
  assert_eq(ic(1, [0, 1], ["#ffaadd", "#fabfdf"]), "rgba(250, 191, 223, 1)")
}

///|
test "Posterize quantizes the input before interpolating colors" {
  assert_eq(ic(17, [0, 60], ["black", "white"]), "rgba(72, 72, 72, 1)")
  assert_eq(
    ic(17, [0, 60], ["black", "white"], posterize=3),
    "rgba(64, 64, 64, 1)",
  )
}

///|
test "Posterize option must be a positive finite number for colors" {
  assert_eq(
    ic(17, [0, 60], ["black", "white"], posterize=0),
    "ERR: posterize must be a positive finite number, but got 0",
  )
}

///|
test "Easing remaps color interpolation" {
  assert_eq(
    ic(
      0.5,
      [0, 1],
      ["black", "white"],
      easing=@core.Easing::new(fn(x) { x * x }),
    ),
    "rgba(64, 64, 64, 1)",
  )
}

///|
test "Easing array remaps color interpolation per segment" {
  assert_eq(
    ic(15, [0, 10, 20], ["black", "red", "white"], easings=[
      @core.Easing::linear(),
      @core.Easing::new(fn(x) { x * x }),
    ]),
    "rgba(255, 64, 64, 1)",
  )
}

///|
test "Easing array must have one entry per color segment" {
  assert_true(
    ic(5, [0, 10, 20], ["black", "red", "white"], easings=[
      @core.Easing::linear(),
    ]).has_prefix(
      "ERR: When easing is an array, it must have one entry per segment between keyframes",
    ),
  )
}

///|
test "Can interpolate a single color keyframe" {
  assert_eq(ic(-10, [20], ["blue"]), "rgba(0, 0, 255, 1)")
  assert_eq(ic(20, [20], ["blue"]), "rgba(0, 0, 255, 1)")
  assert_eq(ic(30, [20], ["blue"]), "rgba(0, 0, 255, 1)")
}

///|
test "Clamp Right" {
  assert_eq(ic(2, [0, 1], ["#ffaadd", "#fabfdf"]), "rgba(250, 191, 223, 1)")
}

///|
test "Clamp Left" {
  assert_eq(ic(-1, [0, 1], ["#ffaadd", "#fabfdf"]), "rgba(255, 170, 221, 1)")
}

///|
test "Color shorthands" {
  assert_eq(ic(1, [0, 1], ["#fad", "#fabfdf"]), "rgba(250, 191, 223, 1)")
}

///|
test "Color names" {
  assert_eq(ic(1, [0, 1], ["red", "blue"]), "rgba(0, 0, 255, 1)")
}

///|
test "Mix transparency" {
  assert_eq(ic(0.5, [0, 1], ["transparent", "blue"]), "rgba(0, 0, 128, 0.5)")
}

///|
test "HSV" {
  assert_eq(
    ic(0.5, [0, 1], ["hsla(120, 100%, 25%, 0)", "blue"]),
    "rgba(0, 64, 128, 0.5)",
  )
  assert_eq(
    ic(0.5, [0, 1], ["hsl(120, 50%, 50%)", "blue"]),
    "rgba(32, 96, 160, 1)",
  )
}

///|
test "RGB/standard rgb interpolation" {
  assert_eq(
    ic(0.5, [0, 1], ["rgb(0,0,0)", "rgb(255,255,255)"]),
    "rgba(128, 128, 128, 1)",
  )
}

///|
test "RGB/rgb clamping" {
  assert_eq(
    ic(0.5, [0, 1], ["rgb(-1,0,0)", "rgb(256,255,255)"]),
    "rgba(128, 128, 128, 1)",
  )
}

///|
test "RGB/rgb rounds fractional channels" {
  assert_eq(
    ic(1, [0, 1], ["black", "rgb(127.6, 0.5, 254.5)"]),
    "rgba(128, 1, 255, 1)",
  )
  assert_eq(
    ic(1, [0, 1], ["black", "rgba(127.4, 0, 0, 1)"]),
    "rgba(127, 0, 0, 1)",
  )
}

///|
test "oklch" {
  assert_eq(ic(1, [0, 1], ["oklch(0 0 0)", "black"]), "rgba(0, 0, 0, 1)")
  assert_eq(ic(1, [0, 1], ["black", "oklch(1 0 0)"]), "rgba(255, 255, 255, 1)")
  assert_eq(
    ic(1, [0, 1], ["black", "oklch(1 0 0 / 0.5)"]),
    "rgba(255, 255, 255, 0.502)",
  )
  assert_eq(
    ic(1, [0, 1], ["black", "oklch(100% 0 0)"]),
    "rgba(255, 255, 255, 1)",
  )
  assert_eq(
    ic(0.5, [0, 1], ["oklch(0 0 0)", "oklch(1 0 0)"]),
    "rgba(128, 128, 128, 1)",
  )
}

///|
test "oklab" {
  assert_eq(ic(1, [0, 1], ["oklab(0 0 0)", "black"]), "rgba(0, 0, 0, 1)")
  assert_eq(ic(1, [0, 1], ["black", "oklab(1 0 0)"]), "rgba(255, 255, 255, 1)")
  assert_eq(
    ic(1, [0, 1], ["black", "oklab(1 0 0 / 0.5)"]),
    "rgba(255, 255, 255, 0.502)",
  )
}

///|
test "lab" {
  assert_eq(ic(1, [0, 1], ["lab(0 0 0)", "black"]), "rgba(0, 0, 0, 1)")
  assert_eq(ic(1, [0, 1], ["black", "lab(100 0 0)"]), "rgba(255, 255, 255, 1)")
  assert_eq(
    ic(1, [0, 1], ["black", "lab(100 0 0 / 0.5)"]),
    "rgba(255, 255, 255, 0.502)",
  )
}

///|
test "lch" {
  assert_eq(ic(1, [0, 1], ["lch(0 0 0)", "black"]), "rgba(0, 0, 0, 1)")
  assert_eq(ic(1, [0, 1], ["black", "lch(100 0 0)"]), "rgba(255, 255, 255, 1)")
  assert_eq(
    ic(1, [0, 1], ["black", "lch(100 0 0 / 0.5)"]),
    "rgba(255, 255, 255, 0.502)",
  )
}

///|
test "hwb" {
  assert_eq(ic(1, [0, 1], ["black", "hwb(0 0% 0%)"]), "rgba(255, 0, 0, 1)")
  assert_eq(
    ic(1, [0, 1], ["black", "hwb(0 100% 0%)"]),
    "rgba(255, 255, 255, 1)",
  )
  assert_eq(ic(1, [0, 1], ["white", "hwb(0 0% 100%)"]), "rgba(0, 0, 0, 1)")
  assert_eq(
    ic(1, [0, 1], ["black", "hwb(0 50% 50%)"]),
    "rgba(128, 128, 128, 1)",
  )
  assert_eq(
    ic(1, [0, 1], ["black", "hwb(0 0% 0% / 0.5)"]),
    "rgba(255, 0, 0, 0.502)",
  )
  assert_eq(
    ic(0.5, [0, 1], ["hwb(0 0% 0%)", "hwb(0 100% 0%)"]),
    "rgba(255, 128, 128, 1)",
  )
}

///|
test "process_color returns argb" {
  assert_eq(@core.process_color("red"), 0xffff0000U)
  assert_eq(@core.process_color("#00ff0080"), 0x8000ff00U)
}
