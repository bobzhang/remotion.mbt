// Ported from packages/shapes/src/test/make-*.test.ts

///|
fn error_message(f : () -> Unit raise) -> String {
  try f() catch {
    @shapes.ShapeError(msg) => msg
    e => "other error: \{e}"
  } noraise {
    _ => "no error"
  }
}

///|
#callsite(autofill(loc))
fn assert_close(
  actual : Double,
  expected : Double,
  num_digits~ : Int32 = 2,
  loc~ : SourceLoc,
) -> Unit raise {
  let tolerance = @math.pow(10.0, -num_digits.to_double()) / 2.0
  if !((actual - expected).abs() < tolerance) {
    fail(
      "expected \{actual} to be close to \{expected} (\{num_digits} digits)",
      loc~,
    )
  }
}

///|
fn split_origin(s : String) -> (Double, Double) raise {
  let parts = s.split(" ").collect()
  (@string.parse_double(parts[0]), @string.parse_double(parts[1]))
}

///|
test "make-polygon: Should be able to make a triangle path" {
  let polygon_path = @shapes.make_polygon(points=3, radius=100)
  assert_eq(polygon_path, {
    path: "M 86.60254037844385 0 L 173.20508075688772 150 L 0 150.00000000000003 L 86.60254037844385 0",
    width: 173.20508075688772,
    height: 150.00000000000003,
    transform_origin: "86.60254037844385 100",
    instructions: [
      M(x=86.60254037844385, y=0),
      L(x=173.20508075688772, y=150),
      L(x=0, y=150.00000000000003),
      L(x=86.60254037844385, y=0),
    ],
  })
}

///|
test "make-polygon: Should be able to make a pentagon path" {
  let polygon_path = @shapes.make_polygon(points=5, radius=100)
  assert_eq(polygon_path.width, 190.21130325903073)
  assert_eq(polygon_path.height, 180.90169943749476)
  assert_eq(polygon_path.transform_origin, "95.10565162951536 100")
  assert_eq(polygon_path.instructions.length(), 6)
  assert_eq(polygon_path.instructions[0], M(x=95.10565162951536, y=0))
  assert_eq(polygon_path.instructions[5], L(x=95.10565162951536, y=0))
  assert_eq(polygon_path.instructions[4], L(x=0, y=69.09830056250527))
}

///|
test "make-polygon: Should be able to make a hexagon path" {
  let polygon_path = @shapes.make_polygon(points=6, radius=100)
  assert_eq(
    polygon_path.path,
    "M 86.6025403784439 0 L 173.20508075688775 50 L 173.20508075688778 150 L 86.6025403784439 200 L 5.684341886080802e-14 150.00000000000003 L 0 50.000000000000064 L 86.6025403784439 0",
  )
  assert_eq(polygon_path.width, 173.20508075688778)
  assert_eq(polygon_path.height, 200)
  assert_eq(polygon_path.transform_origin, "86.6025403784439 100")
  let instructions = polygon_path.instructions
  assert_eq(instructions.length(), 7)
  assert_eq(instructions[0], M(x=86.6025403784439, y=0))
  assert_eq(instructions[1], L(x=173.20508075688775, y=50))
  assert_eq(instructions[2], L(x=173.20508075688778, y=150))
  assert_eq(instructions[3], L(x=86.6025403784439, y=200))
  guard instructions[4] is L(x~, y~) else { fail("expected L") }
  assert_close(x, 0, num_digits=10)
  assert_eq(y, 150.00000000000003)
  assert_eq(instructions[5], L(x=0, y=50.000000000000064))
  assert_eq(instructions[6], L(x=86.6025403784439, y=0))
}

///|
test "make-polygon: transformOrigin and instructions match the returned path" {
  let { path, instructions, transform_origin, .. } = @shapes.make_polygon(
    points=5,
    radius=100,
  )
  let (origin_x, origin_y) = split_origin(transform_origin)
  for instruction in @paths.parse_path(path) {
    match instruction {
      M(x~, y~) | L(x~, y~) =>
        assert_close(@math.hypot(x - origin_x, y - origin_y), 100)
      _ => ()
    }
  }
  assert_eq(@paths.serialize_instructions(instructions), path)
}

///|
test "make-callout: Should be able to make a callout path" {
  let callout = @shapes.make_callout(
    width=300,
    height=120,
    pointer_length=40,
    pointer_base_width=60,
    pointer_position=0.5,
    pointer_direction=Up,
  )
  assert_eq(callout, {
    height: 160,
    width: 300,
    path: "M 0 40 L 120 40 L 150 0 L 180 40 L 300 40 L 300 160 L 0 160 L 0 40 Z",
    transform_origin: "150 100",
    instructions: [
      M(x=0, y=40),
      L(x=120, y=40),
      L(x=150, y=0),
      L(x=180, y=40),
      L(x=300, y=40),
      L(x=300, y=160),
      L(x=0, y=160),
      L(x=0, y=40),
      Z,
    ],
  })
}

///|
test "make-callout: Should include the pointer in right callout dimensions" {
  let callout = @shapes.make_callout(
    width=300,
    height=120,
    pointer_length=40,
    pointer_base_width=60,
    pointer_direction=Right,
  )
  assert_eq(callout.width, 340)
  assert_eq(callout.height, 120)
  assert_eq(callout.transform_origin, "150 60")
  assert_eq(
    callout.path,
    "M 0 0 L 300 0 L 300 30 L 340 60 L 300 90 L 300 120 L 0 120 L 0 0 Z",
  )
}

///|
test "make-callout: Should handle callout path with radius" {
  let callout = @shapes.make_callout(
    pointer_length=40,
    pointer_base_width=60,
    corner_radius=20,
  )
  assert_eq(callout.height, 240)
  assert_eq(callout.width, 500)
  assert_eq(
    callout.path,
    "M 20 0 L 480 0 a 20 20 0 0 1 20 20 L 500 180 a 20 20 0 0 1 -20 20 L 280 200 L 250 240 L 220 200 L 20 200 a 20 20 0 0 1 -20 -20 L 0 20 a 20 20 0 0 1 20 -20 Z",
  )
  assert_eq(callout.transform_origin, "250 100")
}

///|
test "make-callout: Should return the transform origin in the center of the body" {
  for
    entry in [
      (@shapes.Up, "150 100"),
      (Down, "150 60"),
      (Left, "190 60"),
      (Right, "150 60"),
    ] {
    let (pointer_direction, transform_origin) = entry
    assert_eq(
      @shapes.make_callout(
        width=300,
        height=120,
        pointer_length=40,
        pointer_direction~,
      ).transform_origin,
      transform_origin,
    )
  }
}

///|
test "make-callout: Should validate callout pointerPosition" {
  assert_true(
    error_message(() => ignore(@shapes.make_callout(pointer_position=1.5))).contains(
      "pointerPosition",
    ),
  )
}

///|
test "make-callout: Should support edge pointer positions with corner radius" {
  let callout = @shapes.make_callout(pointer_position=0, corner_radius=10)
  assert_true(!callout.path.contains("NaN"))
}

///|
test "make-callout: Should not round the pointer join when left pointer is on the edge" {
  let callout = @shapes.make_callout(
    pointer_direction=Left,
    pointer_position=0,
    corner_radius=40,
  )
  assert_eq(
    callout.path,
    "M 40 0 L 500 0 a 40 40 0 0 1 40 40 L 540 160 a 40 40 0 0 1 -40 40 L 80 200 a 40 40 0 0 1 -40 -40 L 40 30 L 0 0 Z",
  )
}

///|
test "make-callout: Should limit cornerRadius to half of the shorter side, like CSS border-radius" {
  assert_eq(
    @shapes.make_callout(corner_radius=1000),
    @shapes.make_callout(corner_radius=100),
  )
}

///|
test "make-callout: Should clamp corner radius to segment length next to pointer" {
  let callout = @shapes.make_callout(pointer_position=0.1, corner_radius=40)
  assert_eq(
    callout.path,
    "M 40 0 L 460 0 a 40 40 0 0 1 40 40 L 500 160 a 40 40 0 0 1 -40 40 L 80 200 L 50 240 L 20 200 L 20 200 a 20 20 0 0 1 -20 -20 L 0 40 a 40 40 0 0 1 40 -40 Z",
  )
}

///|
test "make-star: Should be able to make a star path" {
  let star_path = @shapes.make_star(
    points=5,
    inner_radius=150,
    outer_radius=200,
  )
  assert_eq(star_path.width, 380.42260651806146)
  assert_eq(star_path.height, 361.8033988749895)
  assert_eq(star_path.transform_origin, "190.21130325903073 200")
  assert_eq(star_path.instructions.length(), 12)
  assert_eq(star_path.instructions[0], M(x=190.21130325903073, y=0))
  assert_eq(star_path.instructions[11], Z)
  assert_true(
    star_path.path.has_prefix("M 190.21130325903073 0 L 278.3790911029017 78."),
  )
}

///|
test "make-star: transformOrigin and instructions match the returned path" {
  let { path, instructions, transform_origin, .. } = @shapes.make_star(
    points=5,
    inner_radius=150,
    outer_radius=200,
  )
  let (origin_x, origin_y) = split_origin(transform_origin)
  for instruction in @paths.parse_path(path) {
    match instruction {
      M(x~, y~) | L(x~, y~) => {
        let distance = @math.hypot(x - origin_x, y - origin_y)
        let a = (distance - 150.0).abs()
        let b = (distance - 200.0).abs()
        assert_close(if a < b { a } else { b }, 0)
      }
      _ => ()
    }
  }
  assert_eq(@paths.serialize_instructions(instructions), path)
}

///|
test "make-circle: Should be able to make a circle path" {
  assert_eq(@shapes.make_circle(radius=50), {
    height: 100,
    width: 100,
    path: "M 50 0 a 50 50 0 1 1 0 100 a 50 50 0 1 1 0 -100 Z",
    transform_origin: "50 50",
    instructions: [
      M(x=50, y=0),
      RelA(
        rx=50,
        ry=50,
        x_axis_rotation=0,
        large_arc_flag=true,
        sweep_flag=true,
        dx=0,
        dy=100,
      ),
      RelA(
        rx=50,
        ry=50,
        x_axis_rotation=0,
        large_arc_flag=true,
        sweep_flag=true,
        dx=0,
        dy=-100,
      ),
      Z,
    ],
  })
}

///|
test "make-pie: Test makePie() function" {
  assert_eq(@shapes.make_pie(progress=0.5, radius=100, close_path=true), {
    height: 200,
    width: 200,
    path: "M 100 0 A 100 100 0 0 1 100 200 L 100 100 Z",
    instructions: [
      M(x=100, y=0),
      A(
        rx=100,
        ry=100,
        x_axis_rotation=0,
        large_arc_flag=false,
        sweep_flag=true,
        x=100,
        y=200,
      ),
      L(x=100, y=100),
      Z,
    ],
    transform_origin: "100 100",
  })
}

///|
test "make-rect: Should be able to make a rect path" {
  assert_eq(@shapes.make_rect(width=100, height=100), {
    height: 100,
    width: 100,
    path: "M 0 0 L 100 0 L 100 100 L 0 100 L 0 0 Z",
    transform_origin: "50 50",
    instructions: [
      M(x=0, y=0),
      L(x=100, y=0),
      L(x=100, y=100),
      L(x=0, y=100),
      L(x=0, y=0),
      Z,
    ],
  })
}

///|
test "make-rect: Should handle rectangle path with radius" {
  let rect = @shapes.make_rect(width=100, height=100, corner_radius=20)
  assert_eq(rect.height, 100)
  assert_eq(rect.width, 100)
  assert_eq(
    rect.path,
    "M 80 0 L 80 0 a 20 20 0 0 1 20 20 L 100 80 a 20 20 0 0 1 -20 20 L 20 100 a 20 20 0 0 1 -20 -20 L 0 20 a 20 20 0 0 1 20 -20 Z",
  )
  assert_eq(rect.transform_origin, "50 50")
}

///|
test "make-rect: Should limit cornerRadius to half of the shorter side, like CSS border-radius" {
  assert_eq(
    @shapes.make_rect(width=200, height=50, corner_radius=1000),
    @shapes.make_rect(width=200, height=50, corner_radius=25),
  )
  assert_eq(
    @shapes.make_rect(width=100, height=100, corner_radius=100),
    @shapes.make_rect(width=100, height=100, corner_radius=50),
  )
}

///|
test "make-triangle: Should be able to make a triangle path" {
  assert_eq(@shapes.make_triangle(length=100, direction=Right), {
    width: 86.60254037844386,
    height: 100,
    path: "M 0 0 L 0 100 L 86.60254037844386 50 L 0 0 Z",
    transform_origin: "28.867513459481287 50",
    instructions: [
      M(x=0, y=0),
      L(x=0, y=100),
      L(x=86.60254037844386, y=50),
      L(x=0, y=0),
      Z,
    ],
  })
}

///|
test "make-triangle with radius: should handle direction right" {
  let triangle = @shapes.make_triangle(
    length=100,
    direction=Right,
    corner_radius=60,
  )
  assert_eq(triangle.height, 100)
  assert_eq(
    triangle.path,
    "M 0 40 L 0 40 C 0 100 0 100 51.96152422706631 70 L 34.64101615137755 80 C 86.60254037844386 50 86.60254037844386 50 34.64101615137755 20 L 51.96152422706631 30 C 0 0 0 0 0 60 Z",
  )
  assert_eq(triangle.transform_origin, "28.867513459481287 50")
  assert_eq(triangle.width, 86.60254037844386)
}

///|
test "make-triangle with radius: should handle direction up" {
  let triangle = @shapes.make_triangle(
    length=100,
    direction=Up,
    corner_radius=60,
  )
  assert_eq(triangle.height, 86.60254037844386)
  assert_eq(
    triangle.path,
    "M 30 34.64101615137755 L 30 34.64101615137755 C 0 86.60254037844386 0 86.60254037844386 60 86.60254037844386 L 40 86.60254037844386 C 100 86.60254037844386 100 86.60254037844386 70 34.64101615137755 L 80 51.96152422706631 C 50 0 50 0 20 51.96152422706631 Z",
  )
  assert_eq(triangle.transform_origin, "50 57.735026918962575")
  assert_eq(triangle.width, 100)
}

///|
test "make-triangle with radius: should handle direction bottom" {
  let triangle = @shapes.make_triangle(
    length=100,
    direction=Down,
    corner_radius=60,
  )
  assert_eq(triangle.height, 86.60254037844386)
  assert_eq(
    triangle.path,
    "M 40 0 L 40 0 C 100 0 100 0 70 51.96152422706631 L 80 34.64101615137755 C 50 86.60254037844386 50 86.60254037844386 20 34.64101615137755 L 30 51.96152422706631 C 0 0 0 0 60 0 Z",
  )
  assert_eq(triangle.transform_origin, "50 28.867513459481287")
  assert_eq(triangle.width, 100)
}

///|
test "make-triangle with radius: should handle direction left" {
  let triangle = @shapes.make_triangle(
    length=100,
    direction=Left,
    corner_radius=60,
  )
  assert_eq(triangle.height, 100)
  assert_eq(
    triangle.path,
    "M 86.60254037844386 40 L 86.60254037844386 40 C 86.60254037844386 100 86.60254037844386 100 34.64101615137755 70 L 51.96152422706631 80 C 0 50 0 50 51.96152422706631 20 L 34.64101615137755 30 C 86.60254037844386 0 86.60254037844386 0 86.60254037844386 60 Z",
  )
  assert_eq(triangle.transform_origin, "57.735026918962575 50")
  assert_eq(triangle.width, 86.60254037844386)
}

///|
test "make-ellipse: Should be able to make a circle path" {
  assert_eq(@shapes.make_ellipse(rx=100, ry=50), {
    path: "M 100 0 a 100 50 0 1 0 1 0 Z",
    height: 100,
    width: 200,
    transform_origin: "100 50",
    instructions: [
      M(x=100, y=0),
      RelA(
        rx=100,
        ry=50,
        x_axis_rotation=0,
        large_arc_flag=true,
        sweep_flag=false,
        dx=1,
        dy=0,
      ),
      Z,
    ],
  })
}

///|
test "make-spark: Should be able to make a spark path" {
  let spark = @shapes.make_spark(width=200, height=120)
  assert_eq(spark.width, 200)
  assert_eq(spark.height, 120)
  assert_eq(spark.transform_origin, "100 60")
  assert_eq(spark.instructions.length(), 6)
  assert_eq(spark.instructions[0], M(x=100, y=0))
  guard spark.instructions[1] is C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) else {
    fail("Expected first curve to be cubic")
  }
  assert_eq(cp1x, 100)
  assert_close(cp1y, 33.13708498984761)
  assert_close(cp2x, 144.77152501692066)
  assert_eq(cp2y, 60)
  assert_eq(x, 200)
  assert_eq(y, 60)
  assert_eq(spark.instructions[5], Z)
  assert_true(spark.path.contains("C 100 33.137084989847615"))
}

///|
test "make-spark: Should support rounded points" {
  let spark = @shapes.make_spark(
    width=200,
    height=120,
    edge_roundness=0.8,
    corner_radius=12,
  )
  assert_eq(spark.instructions.length(), 10)
  assert_eq(spark.instructions[0], M(x=112, y=12))
  assert_true(spark.path.contains("C 204 48 204 72 188 72"))
  assert_true(!spark.path.contains("NaN"))
}

///|
test "make-spark: Should transition smoothly from edges into rounded points" {
  let spark = @shapes.make_spark(
    width=200,
    height=120,
    edge_roundness=0.8,
    corner_radius=12,
  )
  guard spark.instructions[1] is C(cp2y=e_cp2y, y=e_y, ..) &&
    spark.instructions[2] is C(cp1y=c_cp1y, cp2y=c_cp2y, y=c_y, ..) &&
    spark.instructions[3] is C(cp1y=b_cp1y, ..) else {
    fail("Expected cubic instructions")
  }
  assert_eq(e_cp2y, e_y)
  assert_eq(c_cp1y, e_y)
  assert_eq(c_cp2y, c_y)
  assert_eq(b_cp1y, c_y)
}

///|
test "make-spark: Should cap corner radius at half the shortest side" {
  let spark = @shapes.make_spark(width=100, height=40, corner_radius=100)
  assert_eq(spark.instructions[0], M(x=70, y=20))
  assert_true(!spark.path.contains("NaN"))
}

///|
test "make-heart: Should be able to make a heart path" {
  let heart_path = @shapes.make_heart(
    aspect_ratio=1.1,
    height=100,
    bottom_roundness_adjustment=0,
    depth_adjustment=0,
  )
  assert_close(heart_path.width, 110)
  assert_close(heart_path.height, 100)
  assert_eq(heart_path.transform_origin, "55.00000000000001 50")
  assert_eq(heart_path.instructions.length(), 8)
  assert_eq(heart_path.instructions[0], M(x=55.00000000000001, y=100))
  assert_eq(
    heart_path.instructions[5],
    C(
      cp1x=97.00000000000001,
      cp1y=0,
      cp2x=110.00000000000001,
      cp2y=13,
      x=110.00000000000001,
      y=25,
    ),
  )
  assert_true(heart_path.path.has_prefix("M 55.00000000000001 100 C"))
}

///|
test "make-arrow: Should be able to make a right-pointing arrow path" {
  assert_eq(
    @shapes.make_arrow(
      length=200,
      head_width=80,
      head_length=80,
      shaft_width=40,
    ),
    {
      width: 200,
      height: 80,
      path: "M 0 20 L 120 20 L 120 0 L 200 40 L 120 80 L 120 60 L 0 60 Z",
      transform_origin: "100 40",
      instructions: [
        M(x=0, y=20),
        L(x=120, y=20),
        L(x=120, y=0),
        L(x=200, y=40),
        L(x=120, y=80),
        L(x=120, y=60),
        L(x=0, y=60),
        Z,
      ],
    },
  )
}

///|
test "make-arrow: Should be able to make a left-pointing arrow path" {
  let arrow = @shapes.make_arrow(
    length=200,
    head_width=80,
    head_length=80,
    shaft_width=40,
    direction=Left,
  )
  assert_eq(arrow.width, 200)
  assert_eq(arrow.height, 80)
  assert_eq(arrow.transform_origin, "100 40")
  assert_eq(
    arrow.path,
    "M 200 20 L 80 20 L 80 0 L 0 40 L 80 80 L 80 60 L 200 60 Z",
  )
}

///|
test "make-arrow: Should be able to make an upward-pointing arrow path" {
  let arrow = @shapes.make_arrow(
    length=200,
    head_width=80,
    head_length=80,
    shaft_width=40,
    direction=Up,
  )
  assert_eq(arrow.width, 80)
  assert_eq(arrow.height, 200)
  assert_eq(arrow.transform_origin, "40 100")
  assert_eq(
    arrow.path,
    "M 20 200 L 60 200 L 60 80 L 80 80 L 40 0 L 0 80 L 20 80 Z",
  )
}

///|
test "make-arrow: Should be able to make a downward-pointing arrow path" {
  let arrow = @shapes.make_arrow(
    length=200,
    head_width=80,
    head_length=80,
    shaft_width=40,
    direction=Down,
  )
  assert_eq(arrow.width, 80)
  assert_eq(arrow.height, 200)
  assert_eq(arrow.transform_origin, "40 100")
  assert_eq(
    arrow.path,
    "M 20 0 L 60 0 L 60 120 L 80 120 L 40 200 L 0 120 L 20 120 Z",
  )
}

///|
test "make-arrow: Should throw if headWidth < shaftWidth" {
  assert_true(
    error_message(() => {
      ignore(
        @shapes.make_arrow(
          length=200,
          head_width=30,
          head_length=80,
          shaft_width=40,
        ),
      )
    }).contains("\"headWidth\" must be greater than or equal to \"shaftWidth\""),
  )
}

///|
test "make-arrow: Should throw if headLength > length" {
  assert_true(
    error_message(() => {
      ignore(
        @shapes.make_arrow(
          length=50,
          head_width=80,
          head_length=80,
          shaft_width=40,
        ),
      )
    }).contains("\"headLength\" must be less than or equal to \"length\""),
  )
}

///|
test "make-arrow: Should throw if any dimension is non-positive" {
  let cases : Array[() -> Unit raise] = [
    () => {
      ignore(
        @shapes.make_arrow(
          length=0,
          head_width=80,
          head_length=80,
          shaft_width=40,
        ),
      )
    },
    () => {
      ignore(
        @shapes.make_arrow(
          length=200,
          head_width=0,
          head_length=80,
          shaft_width=40,
        ),
      )
    },
    () => {
      ignore(
        @shapes.make_arrow(
          length=200,
          head_width=80,
          head_length=0,
          shaft_width=40,
        ),
      )
    },
    () => {
      ignore(
        @shapes.make_arrow(
          length=200,
          head_width=80,
          head_length=80,
          shaft_width=0,
        ),
      )
    },
  ]
  for f in cases {
    assert_true(error_message(f).contains("must be positive numbers"))
  }
}

///|
test "make-arrow: Should be able to make an arrow with cornerRadius" {
  let arrow = @shapes.make_arrow(
    length=200,
    head_width=80,
    head_length=80,
    shaft_width=40,
    corner_radius=10,
  )
  assert_eq(arrow.width, 200)
  assert_eq(arrow.height, 80)
  assert_eq(arrow.transform_origin, "100 40")
  assert_true(arrow.path.length() > 0)
  assert_true(arrow.instructions.length() > 0)
}

///|
fn shape_str(s : @shapes.ShapeInfo) -> String {
  "\{s.path}|\{s.width}|\{s.height}|\{s.transform_origin}"
}
