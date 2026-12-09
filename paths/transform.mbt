// translate_segments copied partially from
// https://github.com/michaelrhodes/translate-svg-path/blob/master/index.js

///|
fn translate_segments(
  segments : ArrayView[Instruction],
  x : Double,
  y : Double,
) -> Array[Instruction] {
  segments.mapi((index, segment) => {
    match segment {
      // An initial relative moveto is relative to the origin.
      RelM(dx~, dy~) if index == 0 => RelM(dx=dx + x, dy=dy + y)
      // Shift coords only for commands with absolute values
      RelA(..)
      | RelC(..)
      | RelV(..)
      | RelS(..)
      | RelH(..)
      | RelL(..)
      | RelM(..)
      | RelQ(..)
      | RelT(..)
      | Z => segment
      V(y=sy) => V(y=sy + y)
      H(x=sx) => H(x=sx + x)
      // ARC is: ['A', rx, ry, x-axis-rotation, large-arc-flag, sweep-flag, x, y]
      // touch x, y only
      A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, x=sx, y=sy) =>
        A(
          rx~,
          ry~,
          x_axis_rotation~,
          large_arc_flag~,
          sweep_flag~,
          x=sx + x,
          y=sy + y,
        )
      C(cp1x~, cp1y~, cp2x~, cp2y~, x=sx, y=sy) =>
        C(
          cp1x=cp1x + x,
          cp1y=cp1y + y,
          cp2x=cp2x + x,
          cp2y=cp2y + y,
          x=sx + x,
          y=sy + y,
        )
      Q(cpx~, cpy~, x=sx, y=sy) =>
        Q(cpx=cpx + x, cpy=cpy + y, x=sx + x, y=sy + y)
      S(cpx~, cpy~, x=sx, y=sy) =>
        S(cpx=cpx + x, cpy=cpy + y, x=sx + x, y=sy + y)
      T(x=sx, y=sy) => T(x=sx + x, y=sy + y)
      L(x=sx, y=sy) => L(x=sx + x, y=sy + y)
      M(x=sx, y=sy) => M(x=sx + x, y=sy + y)
    }
  })
}

///|
/// Translates the path by the given x and y coordinates.
/// See https://www.remotion.dev/docs/paths/translate-path
pub fn translate_path(
  path : StringView,
  x : Double,
  y : Double,
) -> String raise PathError {
  serialize_instructions(translate_segments(parse_path(path), x, y))
}

///|
/// Grows or shrinks the size of a path. The top-left corner of its bounding
/// box stays in place.
/// See https://www.remotion.dev/docs/paths/scale-path
pub fn scale_path(
  d : StringView,
  scale_x : Double,
  scale_y : Double,
) -> String raise PathError {
  let reduced = reduce_instructions(parse_path(d))
  let bounded = get_bounding_box_from_instructions(reduced)
  let zeroed = translate_segments(reduced, -bounded.x1, -bounded.y1)
  let sx = scale_x
  let sy = scale_y
  let mapped = zeroed.map(instruction => {
    match instruction {
      L(x~, y~) => L(x=sx * x, y=sy * y)
      C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) =>
        C(
          x=sx * x,
          y=sy * y,
          cp1x=sx * cp1x,
          cp1y=sy * cp1y,
          cp2x=sx * cp2x,
          cp2y=sy * cp2y,
        )
      M(x~, y~) => M(x=sx * x, y=sy * y)
      Q(cpx~, cpy~, x~, y~) => Q(x=sx * x, y=sy * y, cpx=sx * cpx, cpy=sy * cpy)
      Z => Z
      A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, x~, y~) =>
        A(
          large_arc_flag~,
          rx=sx * rx,
          ry=sy * ry,
          sweep_flag~,
          x_axis_rotation~,
          x=sx * x,
          y=sy * y,
        )
      H(x~) => H(x=sx * x)
      S(cpx~, cpy~, x~, y~) => S(cpx=sx * cpx, cpy=sy * cpy, x=sx * x, y=sy * y)
      T(x~, y~) => T(x=sx * x, y=sy * y)
      V(y~) => V(y=sy * y)
      RelA(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, dx~, dy~) =>
        RelA(
          dx=sx * dx,
          dy=sy * dy,
          large_arc_flag~,
          rx=sx * rx,
          ry=sy * ry,
          sweep_flag~,
          x_axis_rotation~,
        )
      RelC(cp1dx~, cp1dy~, cp2dx~, cp2dy~, dx~, dy~) =>
        RelC(
          cp1dx=sx * cp1dx,
          cp1dy=sy * cp1dy,
          cp2dx=sx * cp2dx,
          cp2dy=sy * cp2dy,
          dx=sx * dx,
          dy=sy * dy,
        )
      RelH(dx~) => RelH(dx=sx * dx)
      RelL(dx~, dy~) => RelL(dx=sx * dx, dy=sy * dy)
      RelM(dx~, dy~) => RelM(dx=sx * dx, dy=sy * dy)
      RelQ(cpdx~, cpdy~, dx~, dy~) =>
        RelQ(cpdx=sx * cpdx, cpdy=sy * cpdy, dx=sx * dx, dy=sy * dy)
      RelS(cpdx~, cpdy~, dx~, dy~) =>
        RelS(cpdx=sx * cpdx, cpdy=sy * cpdy, dx=sx * dx, dy=sy * dy)
      RelT(dx~, dy~) => RelT(dx=sx * dx, dy=sy * dy)
      RelV(dy~) => RelV(dy=sy * dy)
    }
  })
  serialize_instructions(translate_segments(mapped, bounded.x1, bounded.y1))
}

///|
/// Translates an SVG path so that the top-left corner of its bounding box is
/// at 0, 0.
/// See https://www.remotion.dev/docs/paths/reset-path
pub fn reset_path(d : StringView) -> String raise PathError {
  let box = get_bounding_box(d)
  translate_path(d, -box.x1, -box.y1)
}

///|
/// Translates an SVG path so that the center of its bounding box is at the
/// specified point (defaults to 0, 0).
/// See https://www.remotion.dev/docs/paths/center-path
pub fn center_path(
  d : StringView,
  target~ : Point = { x: 0.0, y: 0.0, },
) -> String raise PathError {
  let box = get_bounding_box(d)
  let dx = target.x - (box.x1 + box.x2) / 2.0
  let dy = target.y - (box.y1 + box.y2) / 2.0
  translate_path(d, dx, dy)
}
