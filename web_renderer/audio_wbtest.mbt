///|
/// A source whose sample i is i (left) and -i (right).
fn ramp(length : Int32) -> Pcm {
  {
    left: FixedArray::makei(length, i => i.to_double()),
    right: FixedArray::makei(length, i => -i.to_double()),
  }
}

///|
fn segment(
  start_in_video~ : Int32,
  duration~ : Int32,
  trim_left~ : Double = 0.0,
  volume~ : @ui.AssetVolume = Constant(1.0),
  playback_rate~ : Double = 1.0,
  trim_before~ : Double = 0.0,
  trim_after? : Double,
  loop_~ : Bool = false,
) -> @ui.MediaAsset {
  {
    id: "a",
    kind: Audio,
    src: "a.mp3",
    start_in_video,
    duration,
    trim_left,
    volume,
    playback_rate,
    trim_before,
    trim_after,
    loop_,
  }
}

///|
/// The left channel at the first sample of each frame (fps 1000, so 48
/// samples a frame).
fn frame_starts(
  asset : @ui.MediaAsset,
  source : Pcm,
  frames : Int32,
) -> Array[Double] {
  let mixed = mix([asset], { "a.mp3": source }, fps=1000.0, total_frames=frames)
  Array::makei(frames, f => mixed.left[f * 48])
}

///|
test "segments play from their trim, at their volume" {
  let source = ramp(48 * 10)
  assert_eq(
    frame_starts(
      segment(start_in_video=1, duration=2, trim_left=3.0),
      source,
      4,
    ),
    [0.0, 144.0, 192.0, 0.0],
  )
  // Volume per frame, and the right channel is mixed too.
  let mixed = mix(
    [segment(start_in_video=0, duration=2, volume=PerFrame([1.0, 0.5]))],
    { "a.mp3": source },
    fps=1000.0,
    total_frames=2,
  )
  assert_eq(mixed.left[48], 24.0)
  assert_eq(mixed.right[1], -1.0)
  assert_eq(mixed.left.length(), 96)
}

///|
test "speed resamples, with interpolation" {
  let source = ramp(48 * 10)
  let mixed = mix(
    [segment(start_in_video=0, duration=2, playback_rate=1.5)],
    { "a.mp3": source },
    fps=1000.0,
    total_frames=2,
  )
  assert_eq(mixed.left[1], 1.5)
  assert_eq(mixed.left[48], 72.0)
}

///|
test "trim_after ends the audio, or loops it" {
  let source = ramp(48 * 10)
  assert_eq(
    frame_starts(
      segment(start_in_video=0, duration=4, trim_after=2.0),
      source,
      4,
    ),
    [0.0, 48.0, 0.0, 0.0],
  )
  assert_eq(
    frame_starts(
      segment(
        start_in_video=0,
        duration=5,
        trim_left=1.0,
        trim_before=1.0,
        trim_after=3.0,
        loop_=true,
      ),
      source,
      5,
    ),
    [48.0, 96.0, 48.0, 96.0, 48.0],
  )
  // The end of the file ends a loop too.
  assert_eq(
    frame_starts(segment(start_in_video=0, duration=5, loop_=true), ramp(96), 5),
    [0.0, 48.0, 0.0, 48.0, 0.0],
  )
}

///|
test "overlapping segments add up and unknown sources are silent" {
  let mixed = mix(
    [
      segment(start_in_video=0, duration=1),
      segment(start_in_video=0, duration=1, trim_left=1.0),
      { ..segment(start_in_video=0, duration=1), src: "missing.mp3", },
    ],
    { "a.mp3": ramp(96) },
    fps=1000.0,
    total_frames=1,
  )
  assert_eq(mixed.left[0], 48.0)
}

///|
test "sample counts round per frame boundary" {
  assert_eq(samples_for(1, 30.0), 1600)
  assert_eq(samples_for(1, 30000.0 / 1001.0), 1602)
  assert_eq(samples_for(30, 30000.0 / 1001.0), 48048)
}
