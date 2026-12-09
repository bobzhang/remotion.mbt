// Port of packages/core/src/easing.ts

///|
/// An easing function usable with `interpolate`.
///
/// `should_extend_right` mirrors the TS `remotionShouldExtendRight` flag set by
/// `Easing.spring({allowTail: true})`.
pub struct Easing {
  priv kind : EasingKind
  f : (Double) -> Double
  should_extend_right : Bool
}

///|
priv enum EasingKind {
  Step1
  Other
}

///|
/// Wraps an arbitrary function as an easing.
pub fn Easing::new(
  f : (Double) -> Double,
  should_extend_right~ : Bool = false,
) -> Easing {
  { kind: Other, f, should_extend_right, }
}

///|
/// Applies the easing to `t`.
pub fn Easing::apply(self : Easing, t : Double) -> Double {
  (self.f)(t)
}

///|
/// True if this easing is `Easing::step1()`; used by discrete interpolation.
pub fn Easing::is_step1(self : Easing) -> Bool {
  self.kind is Step1
}

///|
fn clamp_unit(t : Double) -> Double {
  @cmp.minimum(1.0, @cmp.maximum(0.0, t))
}

///|
fn js_pow(a : Double, b : Double) -> Double {
  @math.pow(a, b)
}

///|
let step1_easing : Easing = {
  kind: Step1,
  f: fn(n) { if n >= 1.0 { 1.0 } else { 0.0 } },
  should_extend_right: false,
}

///|
/// `Easing.step0`: 1 for any positive input.
pub fn Easing::step0() -> Easing {
  Easing::new(fn(n) { if n > 0.0 { 1.0 } else { 0.0 } })
}

///|
/// `Easing.step1`: 1 once the input reaches 1. Also enables hold-interpolation
/// of strings and booleans.
pub fn Easing::step1() -> Easing {
  step1_easing
}

///|
/// `Easing.linear`.
pub fn Easing::linear() -> Easing {
  Easing::new(fn(t) { t })
}

///|
let ease_bezier : Ref[((Double) -> Double)?] = { val: None, }

///|
/// `Easing.ease`: `bezier(0.42, 0, 1, 1)`.
pub fn Easing::ease() -> Easing {
  Easing::new(fn(t) {
    let f = match ease_bezier.val {
      Some(f) => f
      None => {
        let f = bezier(0.42, 0.0, 1.0, 1.0) catch { _ => panic() }
        ease_bezier.val = Some(f)
        f
      }
    }
    f(t)
  })
}

///|
/// `Easing.quad`.
pub fn Easing::quad() -> Easing {
  Easing::new(fn(t) { t * t })
}

///|
/// `Easing.cubic`.
pub fn Easing::cubic() -> Easing {
  Easing::new(fn(t) { t * t * t })
}

///|
/// `Easing.poly(n)`: `t ** n`.
pub fn Easing::poly(n : Double) -> Easing {
  Easing::new(fn(t) { js_pow(t, n) })
}

///|
/// `Easing.sin`.
pub fn Easing::sin() -> Easing {
  Easing::new(fn(t) { 1.0 - @math.cos(t * @math.PI / 2.0) })
}

///|
/// `Easing.circle`.
pub fn Easing::circle() -> Easing {
  Easing::new(fn(t) {
    let u = clamp_unit(t)
    1.0 - (1.0 - u * u).sqrt()
  })
}

///|
/// `Easing.exp`.
pub fn Easing::exp() -> Easing {
  Easing::new(fn(t) { js_pow(2.0, 10.0 * (t - 1.0)) })
}

///|
/// `Easing.elastic(bounciness)`.
pub fn Easing::elastic(bounciness~ : Double = 1.0) -> Easing {
  let p = bounciness * @math.PI
  Easing::new(fn(t) {
    1.0 - js_pow(@math.cos(t * @math.PI / 2.0), 3.0) * @math.cos(t * p)
  })
}

///|
/// `Easing.back(s)`.
pub fn Easing::back(s~ : Double = 1.70158) -> Easing {
  Easing::new(fn(t) { t * t * ((s + 1.0) * t - s) })
}

///|
/// `Easing.bounce`.
pub fn Easing::bounce() -> Easing {
  Easing::new(fn(t) {
    let u = clamp_unit(t)
    if u < 1.0 / 2.75 {
      7.5625 * u * u
    } else if u < 2.0 / 2.75 {
      let t2 = u - 1.5 / 2.75
      7.5625 * t2 * t2 + 0.75
    } else if u < 2.5 / 2.75 {
      let t2 = u - 2.25 / 2.75
      7.5625 * t2 * t2 + 0.9375
    } else {
      let t2 = u - 2.625 / 2.75
      7.5625 * t2 * t2 + 0.984375
    }
  })
}

///|
/// `Easing.bezier(x1, y1, x2, y2)`.
pub fn Easing::bezier(
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
) -> Easing raise RemotionError {
  Easing::new(bezier(x1, y1, x2, y2))
}

///|
/// `Easing.in(easing)`: returns the easing unchanged.
pub fn Easing::in_(easing : Easing) -> Easing {
  easing
}

///|
/// `Easing.out(easing)`.
pub fn Easing::out(easing : Easing) -> Easing {
  Easing::new(fn(t) { 1.0 - easing.apply(1.0 - t) })
}

///|
/// `Easing.inOut(easing)`.
pub fn Easing::in_out(easing : Easing) -> Easing {
  Easing::new(fn(t) {
    if t < 0.5 {
      easing.apply(t * 2.0) / 2.0
    } else {
      1.0 - easing.apply((1.0 - t) * 2.0) / 2.0
    }
  })
}

///|
const SPRING_EASING_DURATION_IN_FRAMES : Double = 30.0

///|
/// `Easing.spring(config)`: a spring curve squeezed into `[0, 1]`.
///
/// With `allow_tail`, the spring keeps settling after `t = 1` and the easing
/// asks `interpolate` to extend right instead of clamping.
pub fn Easing::spring(
  damping? : Double,
  mass? : Double,
  stiffness? : Double,
  overshoot_clamping? : Bool,
  allow_tail~ : Bool = false,
  duration_rest_threshold? : Double,
) -> Easing {
  let config = SpringConfig::{ damping, mass, stiffness, overshoot_clamping, }
  let fps = SPRING_EASING_DURATION_IN_FRAMES
  let f = fn(t : Double) -> Double {
    if t <= 0.0 {
      return 0.0
    }
    if !allow_tail && t >= 1.0 {
      return 1.0
    }
    if allow_tail {
      let natural = measure_spring(
        fps~,
        config~,
        threshold?=duration_rest_threshold,
      ) catch {
        e => abort("\{e}")
      }
      return spring(frame=t * natural, fps~, config~) catch {
        e => abort("\{e}")
      }
    }
    spring(
      fps~,
      frame=t * SPRING_EASING_DURATION_IN_FRAMES,
      config~,
      duration_in_frames=SPRING_EASING_DURATION_IN_FRAMES,
      duration_rest_threshold?,
    ) catch {
      e => abort("\{e}")
    }
  }
  Easing::new(f, should_extend_right=allow_tail)
}
