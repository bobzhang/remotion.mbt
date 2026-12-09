///|
fn euclidean_distance(points : Array[(Double, Double)]) -> Double {
  let start_point = points[0]
  let end_point = points[points.length() - 1]
  let dx = end_point.0 - start_point.0
  let dy = end_point.1 - start_point.1
  (dx * dx + dy * dy).sqrt()
}

///|
fn warp_split(
  p : Array[(Double, Double)],
  t : Double,
) -> (Array[(Double, Double)], Array[(Double, Double)]) {
  let seg0 = []
  let seg1 = []
  let orders = [p]
  while orders.length() < p.length() {
    let q = orders[orders.length() - 1]
    let r = []
    for i in 1..<q.length() {
      let q0 = q[i - 1]
      let q1 = q[i]
      r.push((q0.0 + (q1.0 - q0.0) * t, q0.1 + (q1.1 - q0.1) * t))
    }
    orders.push(r)
  }
  for i in 0..<orders.length() {
    seg0.push(orders[i][0])
    seg1.push(orders[orders.length() - 1 - i][i])
  }
  (seg0, seg1)
}

///|
fn interpolate_until(
  points : Array[(Double, Double)],
  threshold : Double,
) -> Array[Array[(Double, Double)]] {
  let stack = [points]
  let segments = []
  while stack.pop() is Some(current_points) {
    if euclidean_distance(current_points) > threshold {
      let (left, right) = warp_split(current_points, 0.5)
      // Add new segments backwards so they end up in correct order
      stack.push(right)
      stack.push(left)
    } else {
      segments.push(current_points)
    }
  }
  segments
}

///|
fn create_line_segment(
  points : Array[(Double, Double)],
) -> Instruction raise PathError {
  match points.length() {
    2 => L(x=points[1].0, y=points[1].1)
    3 =>
      convert_q_to_c_instruction(
        points[1].0,
        points[1].1,
        points[2].0,
        points[2].1,
        { x: points[0].0, y: points[0].1, },
      )
    4 =>
      C(
        cp1x=points[1].0,
        cp1y=points[1].1,
        cp2x=points[2].0,
        cp2y=points[2].1,
        x=points[3].0,
        y=points[3].1,
      )
    n =>
      raise PathError("Expected 2, 3 or 4 points for a line segment, got \{n}")
  }
}

///|
fn svg_path_interpolate(
  path : Array[Instruction],
  threshold : Double,
) -> Array[Instruction] raise PathError {
  let mut prex_x = 0.0
  let mut prex_y = 0.0
  let result = []
  for segment in path {
    let points = [(prex_x, prex_y)]
    match end_point_of(segment) {
      Some((x, y)) => {
        prex_x = x
        prex_y = y
      }
      None => ()
    }
    match segment {
      C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) => {
        points.push((cp1x, cp1y))
        points.push((cp2x, cp2y))
        points.push((x, y))
      }
      L(x~, y~) => points.push((x, y))
      _ => ()
    }
    match segment {
      C(..) | L(..) =>
        for raw in interpolate_until(points, threshold) {
          result.push(create_line_segment(raw))
        }
      _ => result.push(segment)
    }
  }
  result
}

///|
fn warp_transform(
  path : Array[Instruction],
  transformer : (Point) -> Point,
) -> Array[Instruction] {
  path.map(segment => {
    match segment {
      L(x~, y~) => {
        let p = transformer({ x, y, })
        L(x=p.x, y=p.y)
      }
      C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) => {
        let p = transformer({ x, y, })
        let cp1 = transformer({ x: cp1x, y: cp1y, })
        let cp2 = transformer({ x: cp2x, y: cp2y, })
        C(x=p.x, y=p.y, cp1x=cp1.x, cp1y=cp1.y, cp2x=cp2.x, cp2y=cp2.y)
      }
      M(x~, y~) => {
        let p = transformer({ x, y, })
        M(x=p.x, y=p.y)
      }
      _ => segment
    }
  })
}

///|
/// Adds a line from the second to last point to the last point and keeps `Z`
/// so it can be transformed as well.
fn fix_z_instruction(instructions : Array[Instruction]) -> Array[Instruction] {
  let mut prev_x = 0.0
  let mut prev_y = 0.0
  let result = []
  for instruction in instructions {
    match instruction {
      Z => {
        result.push(L(x=prev_x, y=prev_y))
        result.push(Z)
      }
      M(x~, y~) => {
        prev_x = x
        prev_y = y
        result.push(instruction)
      }
      _ => result.push(instruction)
    }
  }
  result
}

///|
/// Remaps the coordinates of an SVG path using `transformer` in order to
/// create a warp effect. Lines and curves are first subdivided until each
/// piece is shorter than `interpolation_threshold` (defaults to 1% of the
/// longer side of the bounding box).
/// See https://www.remotion.dev/docs/paths/warp-path
pub fn warp_path(
  path : StringView,
  transformer : (Point) -> Point,
  interpolation_threshold? : Double,
) -> String raise PathError {
  let reduced = reduce_instructions(parse_path(path))
  let with_z_fix = fix_z_instruction(reduced)
  let threshold = match interpolation_threshold {
    Some(t) => t
    None => {
      let bounding_box = get_bounding_box_from_instructions(with_z_fix)
      let longer = js_max(
        bounding_box.y2 - bounding_box.y1,
        bounding_box.x2 - bounding_box.x1,
      )
      longer * 0.01
    }
  }
  let interpolated = svg_path_interpolate(with_z_fix, threshold)
  serialize_instructions(warp_transform(interpolated, transformer))
}
