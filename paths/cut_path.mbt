///|
priv struct AnalysisItem {
  instruction : Instruction
  length : Double
  start_point : Point
}

///|
priv struct AnalysisSegment {
  start_point : Point
  items : Array[AnalysisItem]
}

///|
/// Requires reduced instructions (only `M`, `L`, `C`, `Z`).
fn conduct_analysis(
  instructions : ArrayView[Instruction],
) -> Array[AnalysisSegment] {
  let mut current_point : Point = { x: 0.0, y: 0.0, }
  let mut move_start : Point = { x: 0.0, y: 0.0, }
  let segments : Array[AnalysisSegment] = []
  for instruction in instructions {
    match instruction {
      // moveTo
      M(x~, y~) => {
        current_point = { x, y, }
        move_start = { x, y, }
        segments.push({
          start_point: { x, y, },
          items: [{ instruction, length: 0.0, start_point: current_point, }],
        })
      }
      L(x~, y~) => {
        if segments.length() > 0 {
          let length = ((current_point.x - x) * (current_point.x - x) +
          (current_point.y - y) * (current_point.y - y)).sqrt()
          segments[segments.length() - 1].items.push({
            instruction,
            length,
            start_point: current_point,
          })
        }
        current_point = { x, y, }
      }
      Z => {
        if segments.length() > 0 {
          let last = segments[segments.length() - 1]
          let length = ((last.start_point.x - current_point.x) *
          (last.start_point.x - current_point.x) +
          (last.start_point.y - current_point.y) *
          (last.start_point.y - current_point.y)).sqrt()
          last.items.push({ instruction, length, start_point: current_point, })
        }
        current_point = move_start
      }
      C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) => {
        let curve = make_cubic(
          current_point.x,
          current_point.y,
          cp1x,
          cp1y,
          cp2x,
          cp2y,
          x,
          y,
        )
        let length = curve.props.total_length
        if segments.length() > 0 {
          segments[segments.length() - 1].items.push({
            instruction,
            length,
            start_point: current_point,
          })
        }
        current_point = { x, y, }
      }
      _ => ()
    }
  }
  segments
}

///|
fn interpolate_point(pa : Point, pb : Point, factor : Double) -> Point {
  { x: pa.x + (pb.x - pa.x) * factor, y: pa.y + (pb.y - pa.y) * factor, }
}

///|
fn cut_c_instruction(
  progress : Double,
  last_point : Point,
  cp1x : Double,
  cp1y : Double,
  cp2x : Double,
  cp2y : Double,
  x : Double,
  y : Double,
) -> Instruction {
  // Points of original curve
  let p0 = last_point
  let p1 = { x: cp1x, y: cp1y, }
  let p2 = { x: cp2x, y: cp2y, }
  let p3 = { x, y, }
  let sx : FixedArray[Double] = [p0.x, p1.x, p2.x, p3.x]
  let sy : FixedArray[Double] = [p0.y, p1.y, p2.y, p3.y]
  let total_length = get_cubic_arc_length(sx, sy, 1.0)
  let u = t2length(progress * total_length, total_length, t => {
    get_cubic_arc_length(sx, sy, t)
  })
  // De Casteljau's algorithm for Bezier splitting
  let p01 = interpolate_point(p0, p1, u)
  let p12 = interpolate_point(p1, p2, u)
  let p23 = interpolate_point(p2, p3, u)
  let p012 = interpolate_point(p01, p12, u)
  let p123 = interpolate_point(p12, p23, u)
  let p0123 = interpolate_point(p012, p123, u)
  C(cp1x=p01.x, cp1y=p01.y, cp2x=p012.x, cp2y=p012.y, x=p0123.x, y=p0123.y)
}

///|
fn cut_instruction(
  instruction : Instruction,
  last_point : Point,
  progress : Double,
) -> Instruction raise PathError {
  match instruction {
    M(..) => instruction
    L(x~, y~) =>
      L(
        x=last_point.x + (x - last_point.x) * progress,
        y=last_point.y + (y - last_point.y) * progress,
      )
    C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) =>
      cut_c_instruction(progress, last_point, cp1x, cp1y, cp2x, cp2y, x, y)
    // TODO: Could we cut it as well?
    Z => instruction
    _ => raise PathError("\{instruction.type_name()} is not supported.")
  }
}

///|
/// Cuts a path at the given length along it, returning the part from the
/// start up to that length. Exposed as `PathInternals.cutPath` in TypeScript.
pub fn cut_path(d : StringView, length : Double) -> String raise PathError {
  let parsed = parse_path(d)
  let reduced = reduce_instructions(parsed)
  let constructed = conduct_analysis(reduced)
  let new_instructions : Array[Instruction] = []
  let mut summed_up_length = 0.0
  for segment in constructed {
    for info in segment.items {
      if summed_up_length + info.length > length {
        let remaining_length = length - summed_up_length
        let progress = remaining_length / info.length
        // `Z` draws a line back to the start of the subpath, so cut it as one
        let instruction = match info.instruction {
          Z => L(x=segment.start_point.x, y=segment.start_point.y)
          other => other
        }
        new_instructions.push(
          cut_instruction(instruction, info.start_point, progress),
        )
        return serialize_instructions(new_instructions)
      }
      summed_up_length += info.length
      new_instructions.push(info.instruction)
      if summed_up_length == length {
        return serialize_instructions(new_instructions)
      }
    }
  }
  serialize_instructions(new_instructions)
}
