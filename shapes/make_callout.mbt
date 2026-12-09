///|
priv struct CalloutPoint {
  point : (Double, Double)
  round : Bool
}

///|
fn ensure_positive(name : String, value : Double) -> Unit raise ShapeError {
  if value <= 0.0 {
    raise ShapeError("\"\{name}\" must be a positive number, got \{fmt(value)}")
  }
}

///|
/// Returns `(center, start, end)` of the pointer base along a side.
fn pointer_interval(
  available_length : Double,
  pointer_base_width : Double,
  pointer_position : Double,
) -> (Double, Double, Double) {
  let center = available_length * pointer_position
  let half = pointer_base_width / 2.0
  (center, js_max(0, center - half), js_min(available_length, center + half))
}

///|
fn are_same_point(a : (Double, Double), b : (Double, Double)) -> Bool {
  a.0 == b.0 && a.1 == b.1
}

///|
fn normalize_closed_points(points : Array[CalloutPoint]) -> Array[CalloutPoint] {
  let deduplicated : Array[CalloutPoint] = []
  for entry in points {
    match deduplicated.last() {
      Some(previous) if are_same_point(previous.point, entry.point) =>
        deduplicated[deduplicated.length() - 1] = {
          point: previous.point,
          round: previous.round && entry.round,
        }
      _ => deduplicated.push(entry)
    }
  }
  if deduplicated.length() == 0 {
    return deduplicated
  }
  let first = deduplicated[0]
  let last = deduplicated[deduplicated.length() - 1]
  if are_same_point(first.point, last.point) {
    let merged_first = { point: first.point, round: first.round && last.round, }
    let result = [merged_first]
    // `rest.slice(0, -1)` of the entries after the first one
    if deduplicated.length() > 2 {
      for entry in deduplicated[1:deduplicated.length() - 1] {
        result.push(entry)
      }
    }
    result.push(merged_first)
    return result
  }
  deduplicated.push(first)
  deduplicated
}

///|
fn point_distance(a : (Double, Double), b : (Double, Double)) -> Double {
  let dx = b.0 - a.0
  let dy = b.1 - a.1
  (dx * dx + dy * dy).sqrt()
}

///|
fn callout_instructions(
  points : Array[CalloutPoint],
  edge_roundness : Double?,
  corner_radius : Double,
) -> Array[@paths.Instruction] raise ShapeError {
  let raw_points = points.map(p => p.point)
  if edge_roundness is Some(_) || corner_radius == 0.0 {
    let result = join_points(raw_points, edge_roundness, corner_radius, Arc)
    result.push(Z)
    return result
  }
  let unique_points = if are_same_point(
      points[0].point,
      points[points.length() - 1].point,
    ) {
    points[0:points.length() - 1].to_owned()
  } else {
    points
  }
  let n = unique_points.length()
  let radii = unique_points.mapi((i, current) => {
    if !current.round {
      return 0.0
    }
    let prev_point = unique_points[(i - 1 + n) % n]
    let next_point = unique_points[(i + 1) % n]
    let incoming_len = point_distance(prev_point.point, current.point)
    let outgoing_len = point_distance(current.point, next_point.point)
    let max_incoming = if prev_point.round {
      incoming_len / 2.0
    } else {
      incoming_len
    }
    let max_outgoing = if next_point.round {
      outgoing_len / 2.0
    } else {
      outgoing_len
    }
    js_max(0, js_min(js_min(corner_radius, max_incoming), max_outgoing))
  })
  let first_point = unique_points[0]
  let first_radius = radii[0]
  let start_dir = if first_point.round && first_radius > 0.0 {
    Some(unit_dir(unique_points[0].point, unique_points[1].point))
  } else {
    None
  }
  let start_point = match start_dir {
    Some(dir) =>
      (
        first_point.point.0 + dir.0 * first_radius,
        first_point.point.1 + dir.1 * first_radius,
      )
    None => first_point.point
  }
  let instructions : Array[@paths.Instruction] = [
    M(x=start_point.0, y=start_point.1),
  ]
  for i in 1..<unique_points.length() {
    let current = unique_points[i]
    let r = radii[i]
    if !current.round || r == 0.0 {
      instructions.push(L(x=current.point.0, y=current.point.1))
      continue
    }
    let previous = unique_points[i - 1].point
    let next = unique_points[(i + 1) % n].point
    let incoming = unit_dir(previous, current.point)
    let outgoing = unit_dir(current.point, next)
    instructions.push(
      L(x=current.point.0 - incoming.0 * r, y=current.point.1 - incoming.1 * r),
    )
    instructions.push(
      RelA(
        rx=r,
        ry=r,
        x_axis_rotation=0,
        dx=incoming.0 * r + outgoing.0 * r,
        dy=incoming.1 * r + outgoing.1 * r,
        large_arc_flag=false,
        sweep_flag=true,
      ),
    )
  }
  if start_dir is Some(dir) {
    let previous = unique_points[n - 1].point
    let incoming = unit_dir(previous, first_point.point)
    instructions.push(
      L(
        x=first_point.point.0 - incoming.0 * first_radius,
        y=first_point.point.1 - incoming.1 * first_radius,
      ),
    )
    instructions.push(
      RelA(
        rx=first_radius,
        ry=first_radius,
        x_axis_rotation=0,
        dx=incoming.0 * first_radius + dir.0 * first_radius,
        dy=incoming.1 * first_radius + dir.1 * first_radius,
        large_arc_flag=false,
        sweep_flag=true,
      ),
    )
  }
  instructions.push(Z)
  instructions
}

///|
/// Generates an SVG path for a callout (speech bubble) shape.
///
/// Defaults: `width` 500, `height` 200, `pointer_length` 40,
/// `pointer_base_width` 60, `pointer_position` 0.5 (0..1 along its side),
/// `pointer_direction` `Down`, no `edge_roundness`, `corner_radius` 0.
/// Raises `ShapeError` for invalid dimensions or pointer position.
/// See https://www.remotion.dev/docs/shapes/make-callout
pub fn make_callout(
  width~ : Double = 500,
  height~ : Double = 200,
  pointer_length~ : Double = 40,
  pointer_base_width~ : Double = 60,
  pointer_position~ : Double = 0.5,
  pointer_direction~ : Direction = Down,
  edge_roundness? : Double,
  corner_radius~ : Double = 0,
) -> ShapeInfo raise ShapeError {
  ensure_positive("width", width)
  ensure_positive("height", height)
  ensure_positive("pointerLength", pointer_length)
  ensure_positive("pointerBaseWidth", pointer_base_width)
  if pointer_position < 0.0 || pointer_position > 1.0 {
    raise ShapeError(
      "\"pointerPosition\" must be a number between 0 and 1, got \{fmt(pointer_position)}",
    )
  }
  let (h_center, h_start, h_end) = pointer_interval(
    width, pointer_base_width, pointer_position,
  )
  let (v_center, v_start, v_end) = pointer_interval(
    height, pointer_base_width, pointer_position,
  )
  fn p(x : Double, y : Double, round : Bool) -> CalloutPoint {
    { point: (x, y), round, }
  }

  let raw_points = match pointer_direction {
    Up =>
      [
        p(0, pointer_length, true),
        p(h_start, pointer_length, false),
        p(h_center, 0, false),
        p(h_end, pointer_length, false),
        p(width, pointer_length, true),
        p(width, height + pointer_length, true),
        p(0, height + pointer_length, true),
        p(0, pointer_length, true),
      ]
    Down =>
      [
        p(0, 0, true),
        p(width, 0, true),
        p(width, height, true),
        p(h_end, height, false),
        p(h_center, height + pointer_length, false),
        p(h_start, height, false),
        p(0, height, true),
        p(0, 0, true),
      ]
    Left =>
      [
        p(pointer_length, 0, true),
        p(width + pointer_length, 0, true),
        p(width + pointer_length, height, true),
        p(pointer_length, height, true),
        p(pointer_length, v_end, false),
        p(0, v_center, false),
        p(pointer_length, v_start, false),
        p(pointer_length, 0, true),
      ]
    Right =>
      [
        p(0, 0, true),
        p(width, 0, true),
        p(width, v_start, false),
        p(width + pointer_length, v_center, false),
        p(width, v_end, false),
        p(width, height, true),
        p(0, height, true),
        p(0, 0, true),
      ]
  }
  let points = normalize_closed_points(raw_points)
  let instructions = callout_instructions(points, edge_roundness, corner_radius)
  let shape_width = if pointer_direction is (Left | Right) {
    width + pointer_length
  } else {
    width
  }
  let shape_height = if pointer_direction is (Up | Down) {
    height + pointer_length
  } else {
    height
  }
  let body_x = if pointer_direction is Left { pointer_length } else { 0 }
  let body_y = if pointer_direction is Up { pointer_length } else { 0 }
  {
    width: shape_width,
    height: shape_height,
    instructions,
    path: @paths.serialize_instructions(instructions),
    transform_origin: "\{fmt(body_x + width / 2.0)} \{fmt(body_y + height / 2.0)}",
  }
}
