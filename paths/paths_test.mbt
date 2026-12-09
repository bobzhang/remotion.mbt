// Ported from packages/paths/src/test/*.test.ts

///|
test "parse-path: Should be able to parse path" {
  assert_eq(@paths.parse_path("M 100 100"), [M(x=100, y=100)])
  assert_eq(@paths.parse_path("M 100 100L 200 200"), [
    M(x=100, y=100),
    L(x=200, y=200),
  ])
}

///|
test "parse-path: Should catch invalid paths" {
  let msg = error_message(() => ignore(@paths.parse_path("M 100 100L 200 200L")))
  assert_true(
    msg.contains(
      "Malformed path data: L was expected to have numbers afterwards",
    ),
  )
}

///|
test "parse-path: Should parse arc flags without separators" {
  assert_eq(@paths.parse_path("M 0 0 A 1 1 0 0140 40"), [
    M(x=0, y=0),
    A(
      rx=1,
      ry=1,
      x_axis_rotation=0,
      large_arc_flag=false,
      sweep_flag=true,
      x=40,
      y=40,
    ),
  ])
  assert_eq(
    @paths.parse_path("M10 10a20 20 0 0140 40 20 20 0 1140-40"),
    @paths.parse_path("M10 10a20 20 0 0 1 40 40 20 20 0 1 1 40 -40"),
  )
  let msg = error_message(() => {
    ignore(@paths.parse_path("M 0 0 A 1 1 0 2 1 40 40"))
  })
  assert_true(
    msg.contains("Malformed path data: A has an invalid value at \"2 1 40 40\""),
  )
}

///|
test "serialize-instructions: Should serialize instructions" {
  assert_eq(@paths.serialize_instructions([M(x=100, y=100), Z]), "M 100 100 Z")
}

///|
test "normalize-path: Should be able to normalize a path" {
  let reversed_path = @paths.normalize_path("\n  M 50 50 l 100 0\n  ")
  assert_eq(reversed_path, "M 50 50 L 150 50")
}

///|
test "reduce-instructions: Should simplify simple instructions" {
  let simplified = @paths.reduce_instructions([RelM(dx=10, dy=10), RelH(dx=100)])
  assert_eq(simplified, [M(x=10, y=10), L(x=110, y=10)])
}

///|
test "reduce-instructions: Should reduce A instructions" {
  let simplified = @paths.reduce_instructions([
    A(
      large_arc_flag=true,
      sweep_flag=true,
      rx=100,
      ry=100,
      x_axis_rotation=100,
      x=100,
      y=100,
    ),
  ])
  assert_eq(simplified[0].type_name(), "C")
  guard simplified[1] is C(cp1y~, cp2x~, ..) else { fail("expected C") }
  assert_eq(cp1y.round() * 100.0, -10000.0)
  assert_eq(cp2x.round() * 100.0, 20000.0)
}

///|
test "reduce-instructions: Should reduce T after a T that follows a non-quadratic command" {
  assert_eq(
    @paths.reduce_instructions(@paths.parse_path("M 0 0 H 10 T 20 10 T 30 0")),
    @paths.reduce_instructions(
      @paths.parse_path("M 0 0 H 10 Q 10 0 20 10 Q 30 20 30 0"),
    ),
  )
  assert_eq(
    @paths.reduce_instructions(
      @paths.parse_path("M 0 0 C 0 10 10 10 10 0 T 20 10 T 30 0"),
    ),
    @paths.reduce_instructions(
      @paths.parse_path("M 0 0 C 0 10 10 10 10 0 Q 10 0 20 10 Q 30 20 30 0"),
    ),
  )
}

///|
test "get-length: Should be able to get length of a path" {
  assert_eq(@paths.get_length("M 0 0 L 100 0"), 100.0)
}

///|
test "get-length: Should get length of T after a T that follows a non-quadratic command" {
  let expected = @paths.get_length("M 0 0 H 10 Q 10 0 20 10 Q 30 20 30 0")
  assert_close(@paths.get_length("M 0 0 H 10 T 20 10 T 30 0"), expected)
  assert_close(
    @paths.get_length("M 100 100 H 110 T 120 110 T 130 100"),
    expected,
  )
}

///|
test "get-length: Should get length of an arc whose radii are too small" {
  // The radii get scaled up, so this is a half circle with a diameter of sqrt(3² + 19²)
  let half_circle = @math.PI * (3.0 * 3.0 + 19.0 * 19.0).sqrt() / 2.0
  assert_close(
    @paths.get_length("M 0 0 A 5 5 0 0 1 3 19"),
    half_circle,
    num_digits=2,
  )
  assert_close(
    @paths.get_length("M 0 0 A 10 10 0 0 1 5 27"),
    @math.PI * (5.0 * 5.0 + 27.0 * 27.0).sqrt() / 2.0,
    num_digits=2,
  )
}

///|
test "get-length: Should throw error if path is invalid" {
  let msg = error_message(() => ignore(@paths.get_length("remotion")))
  assert_true(msg.contains("Malformed path data"))
}

///|
test "get-point-at-length: Should be able to get parts of a path" {
  assert_eq(
    @paths.get_point_at_length("M 0 0 L 100 0", 50),
    Some({ x: 50, y: 0, }),
  )
}

///|
test "get-point-at-length: Should return null if the length is longer than the path" {
  assert_eq(
    @paths.get_point_at_length("M 0 0 L 100 0", 100),
    Some({ x: 100, y: 0, }),
  )
  assert_eq(@paths.get_point_at_length("M 0 0 L 100 0", 101), None)
}

///|
test "get-point-at-length: Should treat an arc with a zero radius as a straight line" {
  let path = "M 10 10 A 0 20 0 0 1 50 40"
  assert_close(@paths.get_length(path), 50)
  let middle = @paths.get_point_at_length(path, 25).unwrap()
  assert_close(middle.x, 30)
  assert_close(middle.y, 25)
  assert_close(@paths.get_length("M 10 10 a 20 0 0 0 1 40 30"), 50)
}

///|
test "get-point-at-length: Another more complex point" {
  let path =
    #|M2 129
    #|		
    #|		C48.6667 84.6666 186 2
    #|		 324 1.99997C476.135 1.99994 616
    #|		 89.9999 663 129
  let length = @paths.get_length(path)
  assert_eq(
    @paths.get_point_at_length(path, 0.5 * length),
    Some({ x: 331.8581614474634, y: 2.0777534617004165, }),
  )
  assert_eq(
    @paths.get_point_at_length(path, length),
    Some({ x: 663.0000000000001, y: 129.00000000000006, }),
  )
}

///|
test "get-point-at-length: Anotehr getPointAtLength()" {
  let path = "M25 205C3.66665 160.667 -22.4 73.2 44 78C110.4 82.8 120.333 220.667 117 289C108 316 81.8 362.6 49 333C8 296 55 248 75 233C91 221 197.667 158 249 128C281 115 337.6 81.2 308 50C271 11 248 -5 201 4C154 13 124 77 160 106C188.8 129.2 308.667 196.333 365 227C410.667 241.667 501.2 253.6 498 184C494.8 114.4 432 84.3333 401 78C369.333 79.3333 291.4 106.6 233 205C174.6 303.4 248.667 340.667 293 347C341.667 352 441.6 353 452 317C462.4 281 546.333 271.333 587 271"
  let length = @paths.get_length(path)
  assert_eq(
    @paths.get_point_at_length(path, 0.5 * length),
    Some({ x: 199.67232200916263, y: 132.4918282805198, }),
  )
  assert_eq(
    @paths.get_point_at_length(path, length),
    Some({ x: 587.0000000000001, y: 271, }),
  )
}

///|
test "get-tangent-at-length: Should be able to get parts of a path" {
  assert_eq(
    @paths.get_tangent_at_length("M 0 0 L 100 0", 50),
    Some({ x: 1, y: 0, }),
  )
}

///|
test "get-tangent-at-length: Should point in the direction of travel on an arc in v5" {
  // Half circle from (0, 0) over (50, -50) to (100, 0)
  let path = "M 0 0 A 50 50 0 0 1 100 0"
  let length = @paths.get_length(path)
  // v4 keeps the legacy reversed direction for arcs
  let sign = -1.0
  let start = @paths.get_tangent_at_length(path, 0).unwrap()
  assert_close(start.x, 0, num_digits=2)
  assert_close(start.y, -sign, num_digits=2)
  let middle = @paths.get_tangent_at_length(path, length / 2.0).unwrap()
  assert_close(middle.x, sign, num_digits=2)
  assert_close(middle.y, 0, num_digits=2)
  let end = @paths.get_tangent_at_length(path, length).unwrap()
  assert_close(end.x, 0, num_digits=2)
  assert_close(end.y, sign, num_digits=2)
}

///|
test "get-tangent-at-length: Should return null if the length is longer than the path" {
  assert_eq(
    @paths.get_tangent_at_length("M 0 0 L 100 0", 100),
    Some({ x: 1, y: 0, }),
  )
  assert_eq(@paths.get_tangent_at_length("M 0 0 L 100 0", 101), None)
}

///|
test "get-subpaths: Should be able to get parts of a path" {
  let parts = @paths.get_subpaths(
    (
      #|
      #|  M 0 0 L 100 0
      #|  m 0 100 L 100 100 L 100 200
      #|  
    ),
  )
  assert_eq(parts, ["M 0 0 L 100 0", "M 100 100 L 100 100 L 100 200"])
  assert_eq(parts.map(p => @paths.get_length(p)), [100.0, 100.0])
}

///|
test "get-instruction-index-at-length: getInstructionIndexAtLength() should work" {
  assert_eq(
    error_message(() => {
      ignore(@paths.get_instruction_index_at_length("M 0 0", 100))
    }),
    "A length of 100 was passed to getInstructionIndexAtLength() but the total length of the path is only 0",
  )
  assert_eq(@paths.get_instruction_index_at_length("M 0 0", 0), {
    length_into_instruction: 0,
    index: 0,
  })
  assert_eq(
    @paths.get_instruction_index_at_length("M 0 0 L 100 0 L 200 0", 104),
    { length_into_instruction: 4, index: 1, },
  )
  let path = "M 0 0 L 100 0 L 200 0"
  let { index, .. } = @paths.get_instruction_index_at_length(path, 104)
  assert_eq(@paths.parse_path(path)[index], L(x=100, y=0))
}

///|
test "get-bounding-box: getBoundingBox()" {
  assert_eq(
    @paths.get_bounding_box("M 35,50 a 25,25,0,1,1,50,0 a 25,25,0,1,1,-50,0"),
    {
      x1: 35,
      x2: 85,
      y1: 24.999999999999993,
      y2: 75,
      height: 50.00000000000001,
      view_box: "35 24.999999999999993 50 50.00000000000001",
      width: 50,
    },
  )
}

///|
test "get-bounding-box: reset path should have 0 bounding box" {
  let new_path = @paths.reset_path(
    "M 35,50 a 25,25,0,1,1,50,0 a 25,25,0,1,1,-50,0",
  )
  let { x1, x2, y1, y2, .. } = @paths.get_bounding_box(new_path)
  assert_eq(x1, 0)
  assert_eq(x2, 50)
  assert_eq(y1, 7.105427357601002e-15)
  assert_true(y2 >= 49.9999999999 && y2 <= 50.0000000001)
}

///|
test "get-bounding-box: includes the end of a curve that starts with a flat tangent" {
  let quadratic = @paths.get_bounding_box("M 0 0 Q 0 10 10 10")
  assert_eq(quadratic.x1, 0)
  assert_close(quadratic.x2, 10)
  assert_eq(quadratic.y1, 0)
  assert_close(quadratic.y2, 10)
  let cubic = @paths.get_bounding_box("M 0 0 C 0 0 5 5 15 15")
  assert_close(cubic.x2, 15)
  assert_close(cubic.y2, 15)
  // `T` after a line has its control point on the current point
  let smooth_quadratic = @paths.get_bounding_box("M 0 0 L 10 0 T 20 10")
  assert_close(smooth_quadratic.x2, 20)
  assert_close(smooth_quadratic.y2, 10)
}

///|
test "get-bounding-box: includes a smooth quadratic curve after an arc" {
  let box = @paths.get_bounding_box("M 0 0 A 10 10 0 0 0 10 0 T 100 100")
  assert_close(box.x2, 100)
  assert_close(box.y2, 100)
}

///|
test "center-path: centers a path around 0, 0" {
  assert_eq(@paths.center_path("M 10 10 L 20 20"), "M -5 -5 L 5 5")
}

///|
test "center-path: accounts for bounding boxes that do not start at 0, 0" {
  let centered = @paths.center_path("M 100 50 L 150 75")
  let box = @paths.get_bounding_box(centered)
  assert_eq((box.x1 + box.x2) / 2.0, 0)
  assert_eq((box.y1 + box.y2) / 2.0, 0)
}

///|
test "center-path: centers a path around a target point" {
  assert_eq(
    @paths.center_path("M 10 10 L 20 20", target={ x: 100, y: 50, }),
    "M 95 45 L 105 55",
  )
}

///|
test "center-path: with arcs" {
  assert_eq(
    @paths.center_path("M 35,50 a 25,25,0,1,1,50,0 a 25,25,0,1,1,-50,0"),
    "M -25 0 a 25 25 0 1 1 50 0 a 25 25 0 1 1 -50 0",
  )
}

///|
test "cut-path: Should be able to cut a simple path" {
  assert_eq(@paths.cut_path("M 0 0 L 100 0", 50), "M 0 0 L 50 0")
}

///|
test "cut-path: Should return full path if length is greater than path length" {
  assert_eq(@paths.cut_path("M 0 0 L 100 0", 200), "M 0 0 L 100 0")
}

///|
test "cut-path: Should handle zero length" {
  assert_eq(@paths.cut_path("M 0 0 L 100 0", 0), "M 0 0")
}

///|
test "cut-path: Should handle complex path with curves" {
  let result = @paths.cut_path("M 0 0 C 50 0 50 50 100 50", 50)
  assert_true(result.has_prefix("M 0 0 C"))
  assert_true(result.length() > 0)
}

///|
test "cut-path: Should cut a cubic curve at the requested arc length" {
  let result = @paths.cut_path("M 0 0 C 0 100 100 100 100 0", 50)
  assert_close(@paths.get_length(result), 50, num_digits=0)
}

///|
test "cut-path: Should end a cut cubic curve at the point at the requested length" {
  let path = "M 0 0 C 0 100 100 100 100 0"
  let result = @paths.parse_path(@paths.cut_path(path, 50))
  let expected = @paths.get_point_at_length(path, 50)
  guard result[result.length() - 1] is C(x~, y~, ..) && expected is Some(e) else {
    fail("Expected a cubic endpoint and a point on the path")
  }
  assert_close(x, e.x, num_digits=1)
  assert_close(y, e.y, num_digits=1)
}

///|
test "cut-path: Should cut a cubic curve with coincident control points by arc length" {
  let result = @paths.parse_path(@paths.cut_path("M 0 0 C 0 0 0 0 100 0", 50))
  guard result[result.length() - 1] is C(x~, ..) else {
    fail("Expected a cubic endpoint")
  }
  assert_close(x, 50, num_digits=1)
}

///|
test "cut-path: Should cut a closing Z command" {
  let path = "M 0 0 L 100 0 L 100 100 Z"
  let result = @paths.cut_path(path, 250)
  assert_close(@paths.get_length(result), 250, num_digits=5)
  let instructions = @paths.parse_path(result)
  let expected = @paths.get_point_at_length(path, 250)
  guard instructions[instructions.length() - 1] is L(x~, y~) &&
    expected is Some(e) else {
    fail("Expected a line endpoint and a point on the path")
  }
  assert_close(x, e.x, num_digits=5)
  assert_close(y, e.y, num_digits=5)
}

///|
test "evolve-path: Should be able to interpolate path" {
  assert_eq(@paths.evolve_path(0.5, "M 0 0 L 100 0"), {
    stroke_dasharray: "100 100",
    stroke_dashoffset: 50,
  })
}

///|
test "extend-viewbox: Should be able to extend a viewBox" {
  assert_eq(@paths.extend_view_box("0 0 1000 1000", 2), "-500 -500 2000 2000")
}

///|
test "extend-viewbox: Should reject an invalid viewBox" {
  assert_true(
    error_message(() => ignore(@paths.extend_view_box("0 0 1000 ", 2))).contains(
      "currentViewBox must be 4 valid numbers, but got \"0 0 1000 \"",
    ),
  )
}

///|
test "extend-viewbox: Should reject a negative width" {
  assert_true(
    error_message(() => ignore(@paths.extend_view_box("0 0 -100 100", 2))).contains(
      "currentViewBox must have a positive width and height, but got \"0 0 -100 100\"",
    ),
  )
}

///|
test "extend-viewbox: Should reject a negative height" {
  assert_true(
    error_message(() => ignore(@paths.extend_view_box("0 0 100 -100", 2))).contains(
      "currentViewBox must have a positive width and height, but got \"0 0 100 -100\"",
    ),
  )
}

///|
test "extend-viewbox: Should reject a zero width" {
  assert_true(
    error_message(() => ignore(@paths.extend_view_box("0 0 0 100", 2))).contains(
      "currentViewBox must have a positive width and height, but got \"0 0 0 100\"",
    ),
  )
}

///|
test "extend-viewbox: Should accept a negative origin" {
  assert_eq(@paths.extend_view_box("-10 20 100 100", 2), "-60 -30 200 200")
}

///|
test "interpolate-path: Should be able to interpolate path" {
  assert_eq(
    @paths.interpolate_path(0.5, "M 0 0 L 100 0", "M 100 0 L 0 0"),
    "M 50 0 L 50 0",
  )
  assert_eq(
    @paths.interpolate_path(0, "M 0 0 L 100 0", "M 100 0 L 0 0"),
    "M 0 0 L 100 0",
  )
  assert_eq(
    @paths.interpolate_path(1, "M 0 0 L 100 0", "M 100 0 L 0 0"),
    "M 100 0 L 0 0",
  )
}

///|
test "reset-path: resetPath()" {
  assert_eq(@paths.reset_path("M 10 10 L 20 20"), "M 0 0 L 10 10")
}

///|
test "reset-path: resetPath() with arcs" {
  assert_eq(
    @paths.reset_path("M 35,50 a 25,25,0,1,1,50,0 a 25,25,0,1,1,-50,0"),
    "M 0 25.000000000000007 a 25 25 0 1 1 50 0 a 25 25 0 1 1 -50 0",
  )
}

///|
test "reverse-path: Should be able to reverse a path" {
  assert_eq(@paths.reverse_path("\n  M 0 0 L 100 0\n  "), "M 100 0 L 0 0")
}

///|
test "reverse-path: Should not crash out" {
  assert_eq(
    @paths.reverse_path(
      "M949 508V406.455C949 379.142 971.142 357 998.455 357V357C1025.77 357 1047.91 379.142 1047.91 406.455V508",
    ),
    "M 1047.91 508 L 1047.91 406.455 C 1047.91 379.142 1025.77 357 998.455 357 L 998.455 357 C 971.142 357 949 379.142 949 406.455 L 949 508",
  )
}

///|
test "reverse-path: Should be able to reverse a path with 2 M statements" {
  assert_eq(
    @paths.reverse_path("\n  M 0 0 L 100 0\n  M 0 0 L 200 100\n\t"),
    "M 100 0 L 0 0 M 200 100 L 0 0",
  )
}

///|
test "reverse-path: Should be able to reverse a path with Z" {
  assert_eq(
    @paths.reverse_path("\n  M 0 0 L 100 0\n  M 0 0 L 200 100 Z\n\t"),
    "M 100 0 L 0 0 M 200 100 L 0 0Z",
  )
}

///|
test "reverse-path: Should reverse commands after Z from the start of the closed subpath" {
  let path = "M 0 0 L 10 0 L 10 10 Z L 0 20"
  let reversed_path = @paths.reverse_path(path)
  assert_eq(reversed_path, "M 10 10 L 10 0 L 0 0Z M 0 20 L 0 0")
  assert_close(
    @paths.get_length(reversed_path),
    @paths.get_length(path),
    num_digits=5,
  )
}

///|
test "scale-path: scalePath() should work" {
  assert_eq(@paths.scale_path("M -10 -10 L 10 10", 2, 3), "M -10 -10 L 30 50")
}

///|
test "translate-path: Should be able to translate simple path, update x" {
  assert_eq(@paths.translate_path("M10 10 L15 15", 10, 0), "M 20 10 L 25 15")
}

///|
test "translate-path: Should be able to translate simple path, update x and y" {
  assert_eq(@paths.translate_path("M10 10 L15 15", 10, 10), "M 20 20 L 25 25")
}

///|
test "translate-path: Should be able to translate circle path, update x" {
  assert_eq(
    @paths.translate_path(
      "M 35,50 a 25,25,0,1,1,50,0 a 25,25,0,1,1,-50,0", 10, 0,
    ),
    "M 45 50 a 25 25 0 1 1 50 0 a 25 25 0 1 1 -50 0",
  )
}

///|
test "translate-path: Should be able to translate circle path, update x and y" {
  assert_eq(
    @paths.translate_path(
      "M 35,50 a 25,25,0,1,1,50,0 a 25,25,0,1,1,-50,0", 10, 20,
    ),
    "M 45 70 a 25 25 0 1 1 50 0 a 25 25 0 1 1 -50 0",
  )
}

///|
test "translate-path: Should be able to translate example path, update x" {
  assert_eq(
    @paths.translate_path("M 50 50 L 150 50", 10, 0),
    "M 60 50 L 160 50",
  )
}

///|
test "translate-path: Translation should throw error" {
  assert_eq(
    error_message(() => ignore(@paths.translate_path("remotion", 10, 0))),
    "Malformed path data: m was expected to have numbers afterwards",
  )
}

///|
test "warp-path: Should be able to warp path" {
  let result = @paths.warp_path("M 0 0 L 0 100", p => {
    x: p.x + @math.sin(p.y / 4.0) * 5.0,
    y: p.y,
  })
  assert_true(result.has_prefix("M 0 0 L 0.970365514464549"))
}
