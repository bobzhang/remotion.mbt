///|
let tau : Double = @math.PI * 2.0

///|
fn convert_q_to_c_instruction(
  cpx : Double,
  cpy : Double,
  x : Double,
  y : Double,
  start : Point,
) -> Instruction {
  let cp1x = start.x + 2.0 / 3.0 * (cpx - start.x)
  let cp1y = start.y + 2.0 / 3.0 * (cpy - start.y)
  let cp2x = x + 2.0 / 3.0 * (cpx - x)
  let cp2y = y + 2.0 / 3.0 * (cpy - y)
  C(cp1x~, cp1y~, cp2x~, cp2y~, x~, y~)
}

///|
priv struct IterateState {
  segment : Instruction
  prev_segment : Instruction?
  x : Double
  y : Double
  cp_x : Double?
  cp_y : Double?
}

///|
fn iterate_over_segments(
  segments : ArrayView[Instruction],
  iterate : (IterateState) -> Array[Instruction],
) -> Array[Instruction] {
  let mut x = 0.0
  let mut y = 0.0
  let mut initial_x = 0.0
  let mut initial_y = 0.0
  let mut cp_x : Double? = None
  let mut cp_y : Double? = None
  let result = []
  for i, s in segments {
    let prev_segment = if i > 0 { Some(segments[i - 1]) } else { None }
    let new_seg = iterate({ segment: s, prev_segment, x, y, cp_x, cp_y, })
    match s {
      M(x=sx, y=sy) => {
        initial_x = sx
        initial_y = sy
        x = sx
        y = sy
        cp_x = None
        cp_y = None
      }
      Q(cpx~, cpy~, x=sx, y=sy) | S(cpx~, cpy~, x=sx, y=sy) => {
        x = sx
        y = sy
        cp_x = Some(cpx)
        cp_y = Some(cpy)
      }
      A(x=sx, y=sy, ..) | L(x=sx, y=sy) => {
        x = sx
        y = sy
        cp_x = None
        cp_y = None
      }
      C(cp2x~, cp2y~, x=sx, y=sy, ..) => {
        x = sx
        y = sy
        cp_x = Some(cp2x)
        cp_y = Some(cp2y)
      }
      T(x=sx, y=sy) => {
        // Order of if statement is important here
        // After a command other than Q or T, the control point is the current point
        let prev_is_quadratic = match prev_segment {
          Some(Q(..)) | Some(T(..)) => true
          _ => false
        }
        match (cp_x, cp_y) {
          (Some(cx), Some(cy)) if prev_is_quadratic => {
            cp_x = Some(x - (cx - x))
            cp_y = Some(y - (cy - y))
          }
          _ => {
            cp_x = Some(x)
            cp_y = Some(y)
          }
        }
        x = sx
        y = sy
      }
      V(y=sy) => {
        y = sy
        cp_x = None
        cp_y = None
      }
      H(x=sx) => {
        x = sx
        cp_x = None
        cp_y = None
      }
      Z => {
        x = initial_x
        y = initial_y
        cp_x = None
        cp_y = None
      }
      _ => abort("Unexpected instruction \{s.type_name()}")
    }
    result.append(new_seg)
  }
  result
}

///|
fn approximate_unit_arc(theta1 : Double, delta_theta : Double) -> Array[Double] {
  let alpha = 4.0 / 3.0 * @math.tan(delta_theta / 4.0)
  let x1 = @math.cos(theta1)
  let y1 = @math.sin(theta1)
  let x2 = @math.cos(theta1 + delta_theta)
  let y2 = @math.sin(theta1 + delta_theta)
  [
    x1,
    y1,
    x1 - y1 * alpha,
    y1 + x1 * alpha,
    x2 + y2 * alpha,
    y2 - x2 * alpha,
    x2,
    y2,
  ]
}

///|
fn unit_vector_angle(
  ux : Double,
  uy : Double,
  vx : Double,
  vy : Double,
) -> Double {
  let sign = if ux * vy - uy * vx < 0.0 { -1.0 } else { 1.0 }
  let mut dot = ux * vx + uy * vy
  // rounding errors, e.g. -1.0000000000000002 can screw up this
  if dot > 1.0 {
    dot = 1.0
  }
  if dot < -1.0 {
    dot = -1.0
  }
  sign * @math.acos(dot)
}

///|
fn get_arc_center(
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  large_arc_flag : Bool,
  sweep_flag : Bool,
  rx : Double,
  ry : Double,
  sin_phi : Double,
  cos_phi : Double,
) -> (Double, Double, Double, Double) {
  // Step 1.
  let x1p = cos_phi * (x1 - x2) / 2.0 + sin_phi * (y1 - y2) / 2.0
  let y1p = -sin_phi * (x1 - x2) / 2.0 + cos_phi * (y1 - y2) / 2.0
  let rx_sq = rx * rx
  let ry_sq = ry * ry
  let x1p_sq = x1p * x1p
  let y1p_sq = y1p * y1p
  // Step 2.
  let mut radicant = rx_sq * ry_sq - rx_sq * y1p_sq - ry_sq * x1p_sq
  if radicant < 0.0 {
    // due to rounding errors it might be e.g. -1.3877787807814457e-17
    radicant = 0.0
  }
  radicant /= rx_sq * y1p_sq + ry_sq * x1p_sq
  radicant = radicant.sqrt() *
    (if large_arc_flag == sweep_flag { -1.0 } else { 1.0 })
  let cxp = radicant * rx / ry * y1p
  let cyp = radicant * -ry / rx * x1p
  // Step 3.
  let cx = cos_phi * cxp - sin_phi * cyp + (x1 + x2) / 2.0
  let cy = sin_phi * cxp + cos_phi * cyp + (y1 + y2) / 2.0
  // Step 4.
  let v1x = (x1p - cxp) / rx
  let v1y = (y1p - cyp) / ry
  let v2x = (-x1p - cxp) / rx
  let v2y = (-y1p - cyp) / ry
  let theta1 = unit_vector_angle(1.0, 0.0, v1x, v1y)
  let mut delta_theta = unit_vector_angle(v1x, v1y, v2x, v2y)
  if !sweep_flag && delta_theta > 0.0 {
    delta_theta -= tau
  }
  if sweep_flag && delta_theta < 0.0 {
    delta_theta += tau
  }
  (cx, cy, theta1, delta_theta)
}

///|
fn arc_to_circle(
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  large_arc_flag : Bool,
  sweep_flag : Bool,
  rx : Double,
  ry : Double,
  phi : Double,
) -> Array[Array[Double]] {
  let sin_phi = @math.sin(phi * tau / 360.0)
  let cos_phi = @math.cos(phi * tau / 360.0)
  // Make sure radii are valid
  let x1p = cos_phi * (x1 - x2) / 2.0 + sin_phi * (y1 - y2) / 2.0
  let y1p = -sin_phi * (x1 - x2) / 2.0 + cos_phi * (y1 - y2) / 2.0
  if x1p == 0.0 && y1p == 0.0 {
    // we're asked to draw line to itself
    return []
  }
  if rx == 0.0 || ry == 0.0 {
    // one of the radii is zero
    return []
  }
  // Compensate out-of-range radii
  let mut rx = rx.abs()
  let mut ry = ry.abs()
  let lambda = x1p * x1p / (rx * rx) + y1p * y1p / (ry * ry)
  if lambda > 1.0 {
    rx *= lambda.sqrt()
    ry *= lambda.sqrt()
  }
  // Get center parameters (cx, cy, theta1, delta_theta)
  let (cx, cy, theta1_start, delta_theta_total) = get_arc_center(
    x1, y1, x2, y2, large_arc_flag, sweep_flag, rx, ry, sin_phi, cos_phi,
  )
  let result = []
  let mut theta1 = theta1_start
  let mut delta_theta = delta_theta_total
  // Split an arc to multiple segments, so each segment
  // will be less than τ/4 (= 90°)
  let segments_d = js_max((delta_theta.abs() / (tau / 4.0)).ceil(), 1.0)
  let segments = segments_d.to_int()
  delta_theta /= segments_d
  for _ in 0..<segments {
    result.push(approximate_unit_arc(theta1, delta_theta))
    theta1 += delta_theta
  }
  // We have a bezier approximation of a unit circle,
  // now need to transform back to the original ellipse
  for curve in result {
    let mut i = 0
    while i < curve.length() {
      let x = curve[i] * rx
      let y = curve[i + 1] * ry
      // rotate
      let xp = cos_phi * x - sin_phi * y
      let yp = sin_phi * x + cos_phi * y
      // translate
      curve[i] = xp + cx
      curve[i + 1] = yp + cy
      i += 2
    }
  }
  result
}

///|
/// Requires the path to be normalized (absolute). Converts `A`, `T`, `S`, `H`,
/// `V` and `Q` instructions into `L` and `C` instructions.
fn remove_atshvq_instructions(
  segments : ArrayView[Instruction],
) -> Array[Instruction] {
  iterate_over_segments(segments, state => {
    let { segment, prev_segment, x, y, cp_x, cp_y, } = state
    match segment {
      H(x=sx) => [L(x=sx, y~)]
      V(y=sy) => [L(x~, y=sy)]
      A(rx~, ry~, x_axis_rotation~, large_arc_flag~, sweep_flag~, x=nx, y=ny) => {
        let new_segments = arc_to_circle(
          x, y, nx, ny, large_arc_flag, sweep_flag, rx, ry, x_axis_rotation,
        )
        // Degenerated arcs can be ignored by renderer, but should not be dropped
        // to avoid collisions with `S A S` and so on. Replace with empty line.
        if new_segments.length() == 0 {
          return [L(x=nx, y=ny)]
        }
        new_segments.map(s => {
          C(cp1x=s[2], cp1y=s[3], cp2x=s[4], cp2y=s[5], x=s[6], y=s[7])
        })
      }
      T(x=sx, y=sy) => {
        let (prev_control_x, prev_control_y) = match prev_segment {
          Some(Q(..)) | Some(T(..)) =>
            (
              cp_x.unwrap_or(@double.not_a_number),
              cp_y.unwrap_or(@double.not_a_number),
            )
          _ => (x, y)
        }
        // New first control point is reflection of previous second control point
        let vector_x = prev_control_x - x
        let vector_y = prev_control_y - y
        let new_control_x = x - vector_x
        let new_control_y = y - vector_y
        [
          convert_q_to_c_instruction(new_control_x, new_control_y, sx, sy, {
            x,
            y,
          }),
        ]
      }
      S(cpx~, cpy~, x=sx, y=sy) => {
        let (prev_control_x, prev_control_y) = match prev_segment {
          Some(C(cp2x~, cp2y~, ..)) => (cp2x, cp2y)
          Some(S(cpx~, cpy~, ..)) => (cpx, cpy)
          _ => (x, y)
        }
        let vector_x = prev_control_x - x
        let vector_y = prev_control_y - y
        let new_control_x = x - vector_x
        let new_control_y = y - vector_y
        [
          C(
            cp1x=new_control_x,
            cp1y=new_control_y,
            cp2x=cpx,
            cp2y=cpy,
            x=sx,
            y=sy,
          ),
        ]
      }
      Q(cpx~, cpy~, x=sx, y=sy) =>
        [convert_q_to_c_instruction(cpx, cpy, sx, sy, { x, y, })]
      _ => [segment]
    }
  })
}
