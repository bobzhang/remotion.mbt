// Ports of packages/core/src/validate-frame.ts and validation/*.ts

///|
/// `validateFrame`: checks that `frame` can be rendered in a composition of
/// `duration_in_frames` frames.
pub fn validate_frame(
  frame~ : Double,
  duration_in_frames~ : Double,
  allow_floats~ : Bool,
) -> Unit raise RemotionError {
  let f = js_number_to_string(frame)
  if frame.is_nan() || frame.is_inf() {
    raise RangeError("Frame \{f} is not finite")
  }
  if frame % 1.0 != 0.0 && !allow_floats {
    raise RangeError("Argument for frame must be an integer, but got \{f}")
  }
  if frame < 0.0 && frame < -duration_in_frames {
    raise RangeError(
      "Cannot use frame \{f}: Duration of composition is \{js_number_to_string(duration_in_frames)}, therefore the lowest frame that can be rendered is \{js_number_to_string(-duration_in_frames)}",
    )
  }
  if frame > duration_in_frames - 1.0 {
    raise RangeError(
      "Cannot use frame \{f}: Duration of composition is \{js_number_to_string(duration_in_frames)}, therefore the highest frame that can be rendered is \{js_number_to_string(duration_in_frames - 1.0)}",
    )
  }
}

///|
/// `validateFps`.
pub fn validate_fps(
  fps : Double,
  location : String,
  is_gif : Bool,
) -> Unit raise RemotionError {
  let s = js_number_to_string(fps)
  if fps.is_nan() || fps.is_inf() {
    raise Error("\"fps\" must be a finite, but you passed \{s} \{location}")
  }
  if fps <= 0.0 {
    raise TypeError("\"fps\" must be positive, but got \{s} \{location}")
  }
  if is_gif && fps > 50.0 {
    raise TypeError(
      "The FPS for a GIF cannot be higher than 50. Use the --every-nth-frame option to lower the FPS: https://remotion.dev/docs/render-as-gif",
    )
  }
}

///|
/// `validateSpringDuration`.
pub fn validate_spring_duration(dur : Double?) -> Unit raise RemotionError {
  guard dur is Some(d) else { return }
  if d.is_nan() {
    raise TypeError("A \"duration\" of a spring is NaN, which it must not be")
  }
  if d.is_inf() {
    raise TypeError(
      "A \"duration\" of a spring must be finite, but is \{js_number_to_string(d)}",
    )
  }
  if d <= 0.0 {
    raise TypeError(
      "A \"duration\" of a spring must be positive, but is \{js_number_to_string(d)}",
    )
  }
}

///|
/// `validateDimension` for composition width/height.
pub fn validate_dimension(
  amount : Double,
  name : String,
  location : String,
) -> Unit raise RemotionError {
  let s = js_number_to_string(amount)
  if amount.is_nan() {
    raise TypeError(
      "The \"\{name}\" prop \{location} must not be NaN, but is NaN.",
    )
  }
  if amount.is_inf() {
    raise TypeError(
      "The \"\{name}\" prop \{location} must be finite, but is \{s}.",
    )
  }
  if amount % 1.0 != 0.0 {
    raise TypeError(
      "The \"\{name}\" prop \{location} must be an integer, but is \{s}.",
    )
  }
  if amount <= 0.0 {
    raise TypeError(
      "The \"\{name}\" prop \{location} must be positive, but got \{s}.",
    )
  }
}

///|
/// `validateDurationInFrames`.
pub fn validate_duration_in_frames(
  duration_in_frames : Double,
  component : String,
  allow_floats : Bool,
) -> Unit raise RemotionError {
  let s = js_number_to_string(duration_in_frames)
  if duration_in_frames <= 0.0 {
    raise TypeError(
      "durationInFrames must be positive, but got \{s} \{component}",
    )
  }
  if !allow_floats && duration_in_frames % 1.0 != 0.0 {
    raise TypeError(
      "The \"durationInFrames\" prop \{component} must be an integer, but got \{s}.",
    )
  }
  if duration_in_frames.is_nan() || duration_in_frames.is_inf() {
    raise TypeError(
      "The \"durationInFrames\" prop \{component} must be finite, but got \{s}.",
    )
  }
}
