// Copied from: https://github.com/rveciana/svg-path-properties

///|
priv struct Constructed {
  segments : Array[Array[Instruction]]
  initial_point : Point?
  total_length : Double
  partial_lengths : Array[Double]
  functions : Array[Properties?]
}

///|
fn is_cubic_type(i : Instruction) -> Bool {
  match i {
    C(..) | RelC(..) | S(..) | RelS(..) => true
    _ => false
  }
}

///|
fn is_quadratic_type(i : Instruction) -> Bool {
  match i {
    Q(..) | RelQ(..) | T(..) | RelT(..) => true
    _ => false
  }
}

///|
fn construct_from_instructions(
  instructions : ArrayView[Instruction],
) -> Constructed {
  let mut total_length = 0.0
  let partial_lengths = []
  let functions : Array[Properties?] = []
  let mut initial_point : Point? = None
  let mut cur_x = 0.0
  let mut cur_y = 0.0
  let mut prev_x = 0.0
  let mut prev_y = 0.0
  let mut curve : Curve? = None
  let mut ring_x = 0.0
  let mut ring_y = 0.0
  let segments : Array[Array[Instruction]] = []
  fn push_linear(x0, x1, y0, y1) {
    let l = make_linear_position(x0, x1, y0, y1)
    functions.push(Some(l))
    l
  }

  for i, instruction in instructions {
    match instruction {
      M(..) | RelM(..) => ()
      _ =>
        if segments.length() > 0 {
          segments[segments.length() - 1].push(instruction)
        }
    }
    let prev = if i > 0 { Some(instructions[i - 1]) } else { None }
    match instruction {
      // moveTo
      M(x~, y~) => {
        cur_x = x
        cur_y = y
        ring_x = cur_x
        ring_y = cur_y
        segments.push([instruction])
        functions.push(None)
        if i == 0 {
          initial_point = Some({ x, y, })
        }
      }
      RelM(dx~, dy~) => {
        cur_x = dx + cur_x
        cur_y = dy + cur_y
        ring_x = cur_x
        ring_y = cur_y
        segments.push([M(x=cur_x, y=cur_y)])
        functions.push(None)
      }
      // lineTo
      L(x~, y~) => {
        total_length += ((cur_x - x) * (cur_x - x) + (cur_y - y) * (cur_y - y)).sqrt()
        ignore(push_linear(cur_x, x, cur_y, y))
        cur_x = x
        cur_y = y
      }
      RelL(dx~, dy~) => {
        total_length += (dx * dx + dy * dy).sqrt()
        ignore(push_linear(cur_x, dx + cur_x, cur_y, dy + cur_y))
        cur_x = dx + cur_x
        cur_y = dy + cur_y
      }
      H(x~) => {
        total_length += (cur_x - x).abs()
        ignore(push_linear(cur_x, x, cur_y, cur_y))
        cur_x = x
      }
      RelH(dx~) => {
        total_length += dx.abs()
        ignore(push_linear(cur_x, cur_x + dx, cur_y, cur_y))
        cur_x = dx + cur_x
      }
      V(y~) => {
        total_length += (cur_y - y).abs()
        ignore(push_linear(cur_x, cur_x, cur_y, y))
        cur_y = y
      }
      RelV(dy~) => {
        total_length += dy.abs()
        ignore(push_linear(cur_x, cur_x, cur_y, cur_y + dy))
        cur_y = dy + cur_y
      }
      // Close path
      Z => {
        total_length += ((ring_x - cur_x) * (ring_x - cur_x) +
        (ring_y - cur_y) * (ring_y - cur_y)).sqrt()
        ignore(push_linear(cur_x, ring_x, cur_y, ring_y))
        cur_x = ring_x
        cur_y = ring_y
      }
      // Cubic Bezier curves
      C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~) => {
        let c = make_cubic(cur_x, cur_y, cp1x, cp1y, cp2x, cp2y, x, y)
        curve = Some(c)
        total_length += c.props.total_length
        cur_x = x
        cur_y = y
        functions.push(Some(c.props))
      }
      RelC(cp1dx~, cp1dy~, cp2dx~, cp2dy~, dx~, dy~) => {
        let c = make_cubic(
          cur_x,
          cur_y,
          cur_x + cp1dx,
          cur_y + cp1dy,
          cur_x + cp2dx,
          cur_y + cp2dy,
          cur_x + dx,
          cur_y + dy,
        )
        curve = Some(c)
        if c.props.total_length > 0.0 {
          total_length += c.props.total_length
          functions.push(Some(c.props))
          cur_x = dx + cur_x
          cur_y = dy + cur_y
        } else {
          ignore(push_linear(cur_x, cur_x, cur_y, cur_y))
        }
      }
      S(cpx~, cpy~, x~, y~) => {
        let prev_was_curve = match prev {
          Some(p) => is_cubic_type(p)
          None => false
        }
        if prev_was_curve {
          match curve {
            Some(old) =>
              curve = Some(
                make_cubic(
                  cur_x,
                  cur_y,
                  2.0 * cur_x - old.c.x,
                  2.0 * cur_y - old.c.y,
                  cpx,
                  cpy,
                  x,
                  y,
                ),
              )
            None => ()
          }
        } else {
          curve = Some(make_cubic(cur_x, cur_y, cur_x, cur_y, cpx, cpy, x, y))
        }
        match curve {
          Some(c) => {
            total_length += c.props.total_length
            cur_x = x
            cur_y = y
            functions.push(Some(c.props))
          }
          None => ()
        }
      }
      RelS(cpdx~, cpdy~, dx~, dy~) => {
        let prev_was_curve = match prev {
          Some(p) => is_cubic_type(p)
          None => false
        }
        if prev_was_curve {
          match curve {
            Some(old) =>
              curve = Some(
                make_cubic(
                  cur_x,
                  cur_y,
                  cur_x + old.d.x - old.c.x,
                  cur_y + old.d.y - old.c.y,
                  cur_x + cpdx,
                  cur_y + cpdy,
                  cur_x + dx,
                  cur_y + dy,
                ),
              )
            None => ()
          }
        } else {
          curve = Some(
            make_cubic(
              cur_x,
              cur_y,
              cur_x,
              cur_y,
              cur_x + cpdx,
              cur_y + cpdy,
              cur_x + dx,
              cur_y + dy,
            ),
          )
        }
        match curve {
          Some(c) => {
            total_length += c.props.total_length
            cur_x = dx + cur_x
            cur_y = dy + cur_y
            functions.push(Some(c.props))
          }
          None => ()
        }
      }
      // Quadratic Bezier curves
      Q(cpx~, cpy~, x~, y~) => {
        if cur_x == cpx && cur_y == cpy {
          let linear_curve = push_linear(cpx, x, cpy, y)
          total_length += linear_curve.total_length
        } else {
          let c = make_quadratic(cur_x, cur_y, cpx, cpy, x, y)
          curve = Some(c)
          total_length += c.props.total_length
          functions.push(Some(c.props))
        }
        cur_x = x
        cur_y = y
        prev_x = cpx
        prev_y = cpy
      }
      RelQ(cpdx~, cpdy~, dx~, dy~) => {
        if cpdx == 0.0 && cpdy == 0.0 {
          let linear_curve = push_linear(cur_x, cur_x + dx, cur_y, cur_y + dy)
          total_length += linear_curve.total_length
        } else {
          let c = make_quadratic(
            cur_x,
            cur_y,
            cur_x + cpdx,
            cur_y + cpdy,
            cur_x + dx,
            cur_y + dy,
          )
          curve = Some(c)
          total_length += c.props.total_length
          functions.push(Some(c.props))
        }
        prev_x = cur_x + cpdx
        prev_y = cur_y + cpdy
        cur_x = dx + cur_x
        cur_y = dy + cur_y
      }
      T(x~, y~) => {
        let prev_was_q = match prev {
          Some(p) => is_quadratic_type(p)
          None => false
        }
        if prev_was_q {
          let c = make_quadratic(
            cur_x,
            cur_y,
            2.0 * cur_x - prev_x,
            2.0 * cur_y - prev_y,
            x,
            y,
          )
          curve = Some(c)
          functions.push(Some(c.props))
          total_length += c.props.total_length
        } else {
          let linear_curve = push_linear(cur_x, x, cur_y, y)
          total_length += linear_curve.total_length
        }
        // After a non-quadratic command, the control point is the current point
        if prev_was_q {
          prev_x = 2.0 * cur_x - prev_x
          prev_y = 2.0 * cur_y - prev_y
        } else {
          prev_x = cur_x
          prev_y = cur_y
        }
        cur_x = x
        cur_y = y
      }
      RelT(dx~, dy~) => {
        let prev_was_q = match prev {
          Some(p) => is_quadratic_type(p)
          None => false
        }
        if prev_was_q {
          let c = make_quadratic(
            cur_x,
            cur_y,
            2.0 * cur_x - prev_x,
            2.0 * cur_y - prev_y,
            cur_x + dx,
            cur_y + dy,
          )
          curve = Some(c)
          total_length += c.props.total_length
          functions.push(Some(c.props))
        } else {
          let linear_curve = push_linear(cur_x, cur_x + dx, cur_y, cur_y + dy)
          total_length += linear_curve.total_length
        }
        if prev_was_q {
          prev_x = 2.0 * cur_x - prev_x
          prev_y = 2.0 * cur_y - prev_y
        } else {
          prev_x = cur_x
          prev_y = cur_y
        }
        cur_x = dx + cur_x
        cur_y = dy + cur_y
      }
      A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, x~, y~) => {
        let arc_curve = make_arc(
          cur_x, cur_y, rx, ry, x_axis_rotation, large_arc_flag, sweep_flag, x, y,
        )
        total_length += arc_curve.total_length
        cur_x = x
        cur_y = y
        functions.push(Some(arc_curve))
      }
      RelA(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, dx~, dy~) => {
        let arc_curve = make_arc(
          cur_x,
          cur_y,
          rx,
          ry,
          x_axis_rotation,
          large_arc_flag,
          sweep_flag,
          cur_x + dx,
          cur_y + dy,
        )
        total_length += arc_curve.total_length
        cur_x = cur_x + dx
        cur_y = cur_y + dy
        functions.push(Some(arc_curve))
      }
    }
    partial_lengths.push(total_length)
  }
  { segments, initial_point, total_length, partial_lengths, functions, }
}

///|
fn construct(path : StringView) -> Constructed raise PathError {
  construct_from_instructions(parse_path(path))
}
