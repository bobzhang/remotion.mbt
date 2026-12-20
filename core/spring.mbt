// Port of packages/core/src/spring/*.ts

///|
/// Physical parameters of a spring. Unset fields fall back to the defaults:
/// damping 10, mass 1, stiffness 100, no overshoot clamping.
pub(all) struct SpringConfig {
  damping : Double?
  mass : Double?
  stiffness : Double?
  overshoot_clamping : Bool?
}

///|
/// A spring config with every field left at its default.
pub fn SpringConfig::default() -> SpringConfig {
  { damping: None, mass: None, stiffness: None, overshoot_clamping: None, }
}

///|
/// Builds a spring config; omitted fields use the defaults.
pub fn SpringConfig::SpringConfig(
  damping? : Double,
  mass? : Double,
  stiffness? : Double,
  overshoot_clamping? : Bool,
) -> SpringConfig {
  { damping, mass, stiffness, overshoot_clamping, }
}

///|
priv struct ResolvedSpringConfig {
  damping : Double
  mass : Double
  stiffness : Double
  overshoot_clamping : Bool
}

///|
/// State of a spring simulation at a point in time.
#derive(Debug)
pub(all) struct SpringAnimationNode {
  last_timestamp : Double
  to_value : Double
  current : Double
  velocity : Double
  prev_position : Double
}

///|
fn advance(
  animation : SpringAnimationNode,
  now : Double,
  config : ResolvedSpringConfig,
) -> SpringAnimationNode raise RemotionError {
  let { to_value, last_timestamp, current, velocity, .. } = animation
  let delta_time = @cmp.minimum(now - last_timestamp, 64.0)
  if config.damping <= 0.0 {
    raise Error(
      "Spring damping must be greater than 0, otherwise the spring() animation will never end, causing an infinite loop.",
    )
  }
  let c = config.damping
  let m = config.mass
  let k = config.stiffness
  let v0 = -velocity
  let x0 = to_value - current
  let zeta = c / (2.0 * (k * m).sqrt())
  let omega0 = (k / m).sqrt()
  let omega1 = omega0 * (1.0 - @math.pow(zeta, 2.0)).sqrt()
  let t = delta_time / 1000.0
  let sin1 = @math.sin(omega1 * t)
  let cos1 = @math.cos(omega1 * t)
  let under_envelope = @math.exp(-zeta * omega0 * t)
  let under_frag1 = under_envelope *
    (sin1 * ((v0 + zeta * omega0 * x0) / omega1) + x0 * cos1)
  let under_position = to_value - under_frag1
  let under_velocity = zeta * omega0 * under_frag1 -
    under_envelope * (cos1 * (v0 + zeta * omega0 * x0) - omega1 * x0 * sin1)
  let crit_envelope = @math.exp(-omega0 * t)
  let crit_position = to_value - crit_envelope * (x0 + (v0 + omega0 * x0) * t)
  let crit_velocity = crit_envelope *
    (v0 * (t * omega0 - 1.0) + t * x0 * omega0 * omega0)
  {
    to_value,
    prev_position: current,
    last_timestamp: now,
    current: if zeta < 1.0 {
      under_position
    } else {
      crit_position
    },
    velocity: if zeta < 1.0 {
      under_velocity
    } else {
      crit_velocity
    },
  }
}

///|
let calculation_cache : Map[String, SpringAnimationNode] = Map([])

///|
fn resolve_spring_config(config : SpringConfig) -> ResolvedSpringConfig {
  {
    damping: config.damping.unwrap_or(10.0),
    mass: config.mass.unwrap_or(1.0),
    stiffness: config.stiffness.unwrap_or(100.0),
    overshoot_clamping: config.overshoot_clamping.unwrap_or(false),
  }
}

///|
/// `springCalculation`: simulates a 0 → 1 spring up to `frame`.
pub fn spring_calculation(
  frame~ : Double,
  fps~ : Double,
  config~ : SpringConfig = SpringConfig::default(),
) -> SpringAnimationNode raise RemotionError {
  let resolved = resolve_spring_config(config)
  let config_key = "\{js_number_to_string(fps)}-\{js_number_to_string(resolved.damping)}-\{js_number_to_string(resolved.mass)}-\{resolved.overshoot_clamping}-\{js_number_to_string(resolved.stiffness)}"
  let cache_key = "\{js_number_to_string(frame)}-\{config_key}"
  if calculation_cache.get(cache_key) is Some(cached) {
    return cached
  }
  let frame_clamped = @cmp.maximum(0.0, frame)
  let previous_frame = frame_clamped.ceil() - 1.0
  let previous_animation = if previous_frame >= 0.0 {
    calculation_cache.get(
      "\{js_number_to_string(previous_frame)}-\{config_key}",
    )
  } else {
    None
  }
  let mut animation = previous_animation.unwrap_or({
    last_timestamp: 0.0,
    current: 0.0,
    to_value: 1.0,
    velocity: 0.0,
    prev_position: 0.0,
  })
  let uneven_rest = frame_clamped % 1.0
  let start_frame = if previous_animation is Some(_) {
    previous_frame + 1.0
  } else {
    0.0
  }
  let last = frame_clamped.floor()
  let mut f = start_frame
  while f <= last {
    animation = advance(animation, f / fps * 1000.0, resolved)
    f += 1.0
  }
  if uneven_rest > 0.0 {
    animation = advance(animation, frame_clamped / fps * 1000.0, resolved)
  }
  calculation_cache.set(cache_key, animation)
  animation
}

///|
let measure_cache : Map[String, Double] = Map([])

///|
fn opt_num_key(x : Double?) -> String {
  match x {
    Some(v) => js_number_to_string(v)
    None => ""
  }
}

///|
/// `measureSpring`: how many frames a spring needs to settle within
/// `threshold` of its target (default 0.005).
pub fn measure_spring(
  fps~ : Double,
  config~ : SpringConfig = SpringConfig::default(),
  threshold~ : Double = 0.005,
) -> Double raise RemotionError {
  if threshold == 0.0 {
    return @double.infinity
  }
  if threshold == 1.0 {
    return 0.0
  }
  if threshold.is_nan() {
    raise TypeError("Threshold is NaN")
  }
  if threshold.is_inf() {
    raise TypeError("Threshold is not finite")
  }
  if threshold < 0.0 {
    raise TypeError("Threshold is below 0")
  }
  let oc = match config.overshoot_clamping {
    Some(b) => b.to_string()
    None => ""
  }
  let cache_key = "\{js_number_to_string(fps)}-\{opt_num_key(config.damping)}-\{opt_num_key(config.mass)}-\{oc}-\{opt_num_key(config.stiffness)}-\{js_number_to_string(threshold)}"
  if measure_cache.get(cache_key) is Some(v) {
    return v
  }
  validate_fps(fps, "to the measureSpring() function", false)
  let mut frame = 0.0
  let calc = fn() raise RemotionError {
    spring_calculation(fps~, frame~, config~)
  }
  let mut animation = calc()
  let mut difference = (animation.current - animation.to_value).abs()
  while difference >= threshold {
    frame += 1.0
    animation = calc()
    difference = (animation.current - animation.to_value).abs()
  }
  let mut finished_frame = frame
  let mut i = 0
  while i < 20 {
    frame += 1.0
    animation = calc()
    difference = (animation.current - animation.to_value).abs()
    if difference >= threshold {
      i = 0
      finished_frame = frame + 1.0
    }
    i += 1
  }
  measure_cache.set(cache_key, finished_frame)
  finished_frame
}

///|
/// `spring()`: position of a physics-based animation from `from` (default 0)
/// to `to` (default 1) at `frame`.
///
/// `duration_in_frames` stretches the spring to a fixed length, `delay` shifts
/// it, and `reverse` plays it backwards.
pub fn spring(
  frame~ : Double,
  fps~ : Double,
  config~ : SpringConfig = SpringConfig::default(),
  from~ : Double = 0.0,
  to~ : Double = 1.0,
  duration_in_frames? : Double,
  duration_rest_threshold? : Double,
  delay~ : Double = 0.0,
  reverse~ : Bool = false,
) -> Double raise RemotionError {
  validate_spring_duration(duration_in_frames)
  validate_frame(frame~, duration_in_frames=@double.infinity, allow_floats=true)
  validate_fps(fps, "to spring()", false)
  let needs_natural = reverse || duration_in_frames is Some(_)
  let natural_duration = if needs_natural {
    measure_spring(fps~, config~, threshold?=duration_rest_threshold)
  } else {
    @double.not_a_number
  }
  let reverse_processed = if reverse {
    duration_in_frames.unwrap_or(natural_duration) - frame
  } else {
    frame
  }
  let delay_processed = reverse_processed +
    (if reverse { delay } else { -delay })
  let duration_processed = match duration_in_frames {
    None => delay_processed
    Some(d) => delay_processed / (d / natural_duration)
  }
  if duration_in_frames is Some(d) && delay_processed > d {
    return to
  }
  let spr = spring_calculation(fps~, frame=duration_processed, config~)
  let inner = if config.overshoot_clamping.unwrap_or(false) {
    @cmp.minimum(spr.current, 1.0)
  } else {
    spr.current
  }
  if from == 0.0 && to == 1.0 {
    inner
  } else {
    interpolate(inner, [0.0, 1.0], [from, to])
  }
}
