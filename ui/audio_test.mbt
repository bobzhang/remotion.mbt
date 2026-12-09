// Tests for `audio` and `calculate_asset_positions`; the latter are ports of
// packages/renderer/src/test/calculate-asset-positions.test.ts and
// dont-skip-assets.test.ts (minus the asset-compression cases, which only
// concern Remotion's process boundary).

///|
fn assets_at(
  frame : Int32,
  content : @ui.Component,
) -> Array[@ui.AudioAsset] raise {
  let config : @core.VideoConfig = {
    id: "my-comp",
    width: 1080,
    height: 1080,
    fps: 30.0,
    duration_in_frames: 1000,
  }
  content(@ui.Ctx::root(config, frame.to_double())).audio_assets(frame)
}

///|
fn make_asset(
  id : String,
  frame : Int32,
  src : String,
  volume~ : Double = 1.0,
  media_frame? : Double,
) -> @ui.AudioAsset {
  {
    id,
    kind: Audio,
    src,
    frame,
    media_frame: media_frame.unwrap_or(frame.to_double()),
    volume,
    playback_rate: 1.0,
    trim_before: 0.0,
    trim_after: None,
    loop_: false,
  }
}

///|
test "audio reports its position, volume and rate" {
  let content : @ui.Component = ctx => {
    @ui.sequence(ctx, from=10.0, playback_rate=2.0, render=ctx => {
      @ui.audio(
        ctx,
        "music.mp3",
        volume_at=f => f / 100.0,
        playback_rate=1.5,
        trim_before=30.0,
      )
    })
  }
  assert_eq(assets_at(5, content), [])
  let assets = assets_at(14, content)
  assert_eq(assets.length(), 1)
  let a = assets[0]
  assert_eq(a.src, "music.mp3")
  assert_eq(a.frame, 14)
  // 4 composition frames at rate 2 are 8 sequence frames; at rate 1.5 that
  // is 12 frames into the source after the 30 trimmed ones.
  assert_eq(a.media_frame, 42.0)
  assert_eq(a.volume, 0.08)
  assert_eq(a.playback_rate, 3.0)
  assert_eq(a.trim_before, 30.0)
  // The same audio has the same id on every frame.
  assert_eq(assets_at(20, content)[0].id, a.id)
}

///|
test "audio stops at trim_after unless it loops" {
  fn content(loop_ : Bool) -> @ui.Component {
    ctx => @ui.audio(ctx, "a.mp3", trim_before=10.0, trim_after=20.0, loop_~)
  }

  assert_eq(assets_at(9, content(false)).length(), 1)
  assert_eq(assets_at(10, content(false)), [])
  let looping = assets_at(25, content(true))
  assert_eq(looping[0].media_frame, 35.0)
  assert_eq(looping[0].loop_, true)
  assert_eq(looping[0].trim_after, Some(20.0))
}

///|
test "muted and silent audio" {
  let muted : @ui.Component = ctx => @ui.audio(ctx, "a.mp3", muted=true)
  assert_eq(assets_at(0, muted), [])
  let negative : @ui.Component = ctx => @ui.audio(ctx, "a.mp3", volume=-1.0)
  assert_eq(assets_at(0, negative)[0].volume, 0.0)
}

///|
test "audio rejects bad props" {
  let errors = []
  let render = (c : @ui.Component) => {
    ignore(assets_at(0, c)) catch {
      e => errors.push("\{e}")
    }
  }
  render(ctx => @ui.audio(ctx, ""))
  render(ctx => @ui.audio(ctx, "a.mp3", playback_rate=0.0))
  render(ctx => @ui.audio(ctx, "a.mp3", trim_before=5.0, trim_after=5.0))
  render(ctx => @ui.audio(ctx, "a.mp3", volume_at=_ => @double.not_a_number))
  debug_inspect(
    errors,
    content=(
      #|[
      #|  "TypeError: No src passed",
      #|  "TypeError: playbackRate must be a positive finite number, but got 0",
      #|  "TypeError: trimAfter must be greater than trimBefore, but got trimAfter=5 and trimBefore=5",
      #|  "TypeError: You passed in a function to the volume prop but it returned NaN for frame 0.",
      #|]
    ),
  )
}

///|
test "An asset that re-appears after a gap gets two positions" {
  let frames = Array::makei(8, frame => {
    if frame < 3 || frame >= 5 {
      [
        make_asset(
          "audio-1",
          frame,
          "http://localhost:3000/music.mp3",
          volume=frame.to_double(),
        ),
      ]
    } else {
      []
    }
  })
  let positions = @ui.calculate_asset_positions(frames)
  assert_eq(positions.map(p => (p.start_in_video, p.duration, p.trim_left)), [
    (0, 3, 0.0),
    (5, 3, 5.0),
  ])
  assert_eq(positions[0].volume, PerFrame([0.0, 1.0, 2.0]))
  assert_eq(positions[1].volume, PerFrame([5.0, 6.0, 7.0]))
  assert_eq(positions[1].src, "http://localhost:3000/music.mp3")
}

///|
test "A source-frame discontinuity splits a continuously mounted asset" {
  let source_frames = [0, 1, 10, 11]
  let frames = source_frames.map(frame => {
    [make_asset("audio-1", frame, "http://localhost:3000/music.mp3")]
  })
  let positions = @ui.calculate_asset_positions(frames, source_frames~)
  assert_eq(positions.map(p => (p.duration, p.start_in_video, p.trim_left)), [
    (2, 0, 0.0),
    (2, 2, 10.0),
  ])
}

///|
test "Assets are returned in order of first appearance" {
  let frames = [
    [
      make_asset("audio-x", 0, "http://localhost/x.mp3"),
      make_asset("audio-y", 0, "http://localhost/y.mp3"),
    ],
    [
      make_asset("audio-y", 1, "http://localhost/y.mp3"),
      make_asset("audio-z", 1, "http://localhost/z.mp3"),
    ],
  ]
  let positions = @ui.calculate_asset_positions(frames)
  assert_eq(positions.map(p => p.id), ["audio-x", "audio-y", "audio-z"])
  assert_eq(positions.map(p => p.duration), [1, 2, 1])
}

///|
test "Duplicate ids within a frame are deduplicated" {
  let frames = [
    [
      make_asset("audio-dup", 0, "http://localhost/a.mp3"),
      make_asset("audio-dup", 0, "http://localhost/a.mp3"),
    ],
  ]
  let positions = @ui.calculate_asset_positions(frames)
  assert_eq(positions.length(), 1)
  assert_eq(positions[0].volume, Constant(1.0))
  assert_eq(positions[0].duration, 1)
}

///|
test "A late asset can repeatedly close and reopen" {
  let num_frames = 4000
  let source_start = 3000
  let frames = Array::makei(num_frames, frame => {
    let assets = [make_asset("audio-background", frame, "background.mp3")]
    if frame >= source_start && (frame - source_start) % 2 == 0 {
      assets.push(
        make_asset(
          "audio-late",
          frame,
          "late.mp3",
          media_frame=(frame - source_start).to_double(),
        ),
      )
    }
    assets
  })
  let positions = @ui.calculate_asset_positions(frames)
  assert_eq(positions[0].duration, num_frames)
  let reopened = positions[1:]
  assert_eq(reopened.length(), (num_frames - source_start) / 2)
  for i, p in reopened {
    assert_eq(p.start_in_video, source_start + i * 2)
    assert_eq(p.duration, 1)
    assert_eq(p.trim_left, (i * 2).to_double())
  }
}

///|
test "Dont skip assets" {
  let frames = Array::makei(2934, k => {
    let assets = []
    if k >= 180 && k < 220 {
      assets.push(make_asset("video", k, "a.webm", media_frame=0.0))
    }
    assets.push(make_asset("audio", k, "b.mp3"))
    assets
  })
  let positions = @ui.calculate_asset_positions(frames)
  assert_eq(positions.map(p => (p.id, p.start_in_video, p.duration)), [
    ("audio", 0, 2934),
    ("video", 180, 40),
  ])
}

///|
test "video shows the clip and reports its sound unless muted" {
  let config : @core.VideoConfig = {
    id: "my-comp",
    width: 1080,
    height: 1080,
    fps: 30.0,
    duration_in_frames: 1000,
  }
  let tree = (muted : Bool) => {
    @ui.Ctx::root(config, 12.0)
    |> ctx => {
      @ui.video(ctx, "clip.mp4", muted~, playback_rate=2.0, style=[
        ("width", "50%"),
      ])
    }
  }
  guard tree(false) is Element(e) else { fail("expected an element") }
  assert_eq(e.tag, "video")
  assert_eq(e.style, [("width", "50%")])
  guard @ui.media_settings(e) is Some(settings) else { fail("no settings") }
  assert_eq(settings.kind, Video)
  assert_eq(settings.media_frame, 24.0)
  assert_eq(settings.muted, false)
  let assets = tree(false).audio_assets(12)
  assert_eq(assets.map(a => (a.kind, a.src)), [(Video, "clip.mp4")])
  // Muted: the picture stays, the sound goes.
  let muted = tree(true)
  assert_true(muted is Element({ tag: "video", .. }))
  assert_eq(muted.audio_assets(12), [])
}

///|
test "source_time wraps loops and ends with the source" {
  let settings = (media_frame : Double, loop_ : Bool, trim_after : Double?) => @ui.MediaSettings::{
    id: "v",
    kind: Video,
    src: "clip.mp4",
    media_frame,
    volume: 1.0,
    playback_rate: 1.0,
    trim_before: 30.0,
    trim_after,
    loop_,
    muted: false,
  }
  assert_eq(settings(45.0, false, None).source_time(30.0), Some(1.5))
  // A 3 s file: past its end only a loop has a time.
  assert_eq(settings(100.0, false, None).source_time(30.0, duration=3.0), None)
  guard settings(100.0, true, None).source_time(30.0, duration=3.0) is Some(t) else {
    fail("expected a time")
  }
  assert_true((t - 4.0 / 3.0).abs() < 1.0e-12)
  // trim_after ends the loop before the file does.
  assert_eq(
    settings(75.0, true, Some(60.0)).source_time(30.0, duration=3.0),
    Some(1.5),
  )
}
