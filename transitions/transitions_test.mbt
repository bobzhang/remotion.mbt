// Ported from packages/transitions/src/test and extended.

///|
fn render_at(
  frame : Int32,
  content : (@ui.Ctx) -> @ui.Node raise,
) -> String raise {
  let comp = @ui.Composition::new(
    id="T",
    width=1920,
    height=1080,
    fps=30,
    duration_in_frames=100000,
    content,
  )
  comp.render_still(frame)
}

///|
fn frame_span(ctx : @ui.Ctx) -> @ui.Node {
  @ui.h("span", children=[
    @ui.text(@core.js_number_to_string(ctx.current_frame())),
  ])
}

///|
fn letter(label : String) -> (@ui.Ctx) -> @ui.Node {
  _ => @ui.absolute_fill(children=[@ui.text(label)])
}

///|
fn error_message(f : () -> String raise) -> String {
  try f() catch {
    e => "\{e}"
  } noraise {
    _ => "no error"
  }
}

///|
test "playback rates cascade and determine sequence boundaries" {
  let content = ctx => {
    @transitions.transition_series(ctx, playback_rate=2, [
      @transitions.sequence(20, playback_rate=0.5, render=frame_span),
      @transitions.sequence(20, playback_rate=3, render=frame_span),
    ])
  }
  assert_true(render_at(9, content).contains("<span>9</span>"))
  assert_true(render_at(10, content).contains("<span>10</span>"))
  assert_true(render_at(20, content).contains("<span>0</span>"))
  assert_true(render_at(23, content).contains("<span>18</span>"))
  assert_false(render_at(24, content).contains("<span>"))
}

///|
test "two transitions in a row throw" {
  let msg = error_message(() => {
    render_at(10, ctx => {
      @transitions.transition_series(ctx, [
        @transitions.sequence(60, render=letter("C")),
        @transitions.transition(
          timing=@transitions.linear_timing(duration_in_frames=40),
          presentation=@transitions.fade(),
        ),
        @transitions.transition(
          timing=@transitions.linear_timing(duration_in_frames=40),
          presentation=@transitions.fade(),
        ),
      ])
    })
  })
  assert_true(
    msg.contains(
      "A <TransitionSeries.Transition /> component must not be followed by another <TransitionSeries.Transition /> component (nth children = 1 and 2)",
    ),
  )
}

///|
test "empty sequence renders an empty fill" {
  let html = render_at(70, ctx => {
    @transitions.transition_series(ctx, [
      @transitions.sequence(60, render=letter("C")),
      @transitions.sequence(60, render=_ => Empty),
      @transitions.sequence(60, render=letter("D")),
    ])
  })
  assert_false(html.contains("C"))
  assert_false(html.contains("D"))
}

///|
fn overlay_series(
  overlay_duration : Double,
  overlay_offset : Double,
  durations : Array[Double],
) -> (@ui.Ctx) -> @ui.Node raise {
  ctx => {
    let items = [@transitions.sequence(durations[0], render=letter("A"))]
    for i in 1..<durations.length() {
      if i == durations.length() - 1 {
        items.push(
          @transitions.overlay(
            overlay_duration,
            offset=overlay_offset,
            render=letter("OVL"),
          ),
        )
      }
      items.push(@transitions.sequence(durations[i], render=letter("B")))
    }
    @transitions.transition_series(ctx, items)
  }
}

///|
test "overlay is centered on the cut point" {
  let s = overlay_series(20, 0, [60, 60])
  assert_false(render_at(49, s).contains("OVL"))
  assert_true(render_at(50, s).contains("OVL"))
  assert_true(render_at(69, s).contains("OVL"))
  assert_false(render_at(70, s).contains("OVL"))
}

///|
test "overlay offset shifts it" {
  let right = overlay_series(20, 5, [60, 60])
  assert_false(render_at(54, right).contains("OVL"))
  assert_true(render_at(55, right).contains("OVL"))
  let left = overlay_series(20, -5, [60, 60])
  assert_false(render_at(44, left).contains("OVL"))
  assert_true(render_at(45, left).contains("OVL"))
}

///|
test "overlay errors" {
  let ovl = @transitions.overlay(20, render=letter("O"))
  let fade_t = @transitions.transition(
    timing=@transitions.linear_timing(duration_in_frames=10),
    presentation=@transitions.fade(),
  )
  let a = @transitions.sequence(60, render=letter("A"))
  let b = @transitions.sequence(60, render=letter("B"))
  let run = (items : Array[@transitions.TransitionSeriesItem]) => {
    error_message(() => {
      render_at(0, ctx => @transitions.transition_series(ctx, items))
    })
  }
  assert_true(
    run([a, ovl, ovl, b]).contains(
      "A <TransitionSeries.Overlay /> component must not be followed by another <TransitionSeries.Overlay />",
    ),
  )
  assert_true(
    run([a, ovl, fade_t, b]).contains(
      "<TransitionSeries.Overlay /> component must not be followed by a <TransitionSeries.Transition />",
    ),
  )
  assert_true(
    run([a, fade_t, ovl, b]).contains(
      "<TransitionSeries.Transition /> component must not be followed by a <TransitionSeries.Overlay />",
    ),
  )
  assert_true(
    error_message(() => render_at(0, overlay_series(20, 0, [5, 60]))).contains(
      "extends before frame 0",
    ),
  )
  assert_true(
    error_message(() => render_at(0, overlay_series(20, -8, [60, 5, 60]))).contains(
      "extends beyond the previous sequence",
    ),
  )
  assert_true(
    error_message(() => render_at(0, overlay_series(30, 0, [60, 10]))).contains(
      "extends beyond the next sequence",
    ),
  )
  assert_true(
    error_message(() => {
      render_at(0, overlay_series(20, @double.not_a_number, [60, 60]))
    }).contains("must not be NaN"),
  )
}

///|
/// Two 60-frame scenes joined by a 40-frame linear fade: 80 frames in all.
fn faded(ctx : @ui.Ctx) -> @ui.Node raise {
  @transitions.transition_series(ctx, [
    @transitions.sequence(60, render=ctx => {
      let p = @transitions.transition_progress(ctx)
      @ui.text("A[\{p.entering},\{p.exiting},\{ctx.current_frame()}]")
    }),
    @transitions.transition(
      timing=@transitions.linear_timing(duration_in_frames=40),
      presentation=@transitions.fade(),
    ),
    @transitions.sequence(60, render=ctx => {
      let p = @transitions.transition_progress(ctx)
      @ui.text("B[\{p.entering},\{p.exiting},\{ctx.current_frame()}]")
    }),
  ])
}

///|
test "transitions overlap scenes and report progress" {
  let h10 = render_at(10, faded)
  assert_true(h10.contains("A[1,0,10]"))
  assert_false(h10.contains("B["))
  let h30 = render_at(30, faded)
  assert_true(h30.contains("A[1,0.25,30]"))
  assert_true(h30.contains("B[0.25,0,10]"))
  assert_true(h30.contains("opacity: 0.25"))
  let h59 = render_at(59, faded)
  assert_true(h59.contains("A[1,0.975,59]"))
  let h60 = render_at(60, faded)
  assert_false(h60.contains("A["))
  assert_true(h60.contains("B[1,0,40]"))
  assert_false(render_at(80, faded).contains("B["))
}

///|
test "transition_progress outside a series" {
  let ctx = @ui.Ctx::root(
    { id: "x", width: 10, height: 10, fps: 30, duration_in_frames: 10, },
    0,
  )
  assert_eq(@transitions.transition_progress(ctx), {
    entering: 1,
    exiting: 0,
    is_in_transition_series: false,
  })
}

///|
test "sequence shorter than its transition throws" {
  let msg = error_message(() => {
    render_at(0, ctx => {
      @transitions.transition_series(ctx, [
        @transitions.sequence(60, render=letter("A")),
        @transitions.transition(
          timing=@transitions.linear_timing(duration_in_frames=40),
        ),
        @transitions.sequence(30, render=letter("B")),
      ])
    })
  })
  assert_true(
    msg.contains(
      "must not be shorter than the duration of the next <TransitionSeries.Transition />. The transition is 40 frames long, but the sequence is only 30 frames long (index = 0, duration = 60)",
    ) ||
    msg.contains(
      "must not be shorter than the duration of the previous <TransitionSeries.Transition />. The transition is 40 frames long, but the sequence is only 30 frames long (index = 2, duration = 30)",
    ),
  )
}

///|
test "timings" {
  let lin = @transitions.linear_timing(
    duration_in_frames=20,
    easing=@core.Easing::in_(@core.Easing::quad()),
  )
  assert_eq(lin.duration_in_frames(fps=30), 20)
  assert_eq(lin.progress(frame=10, fps=30), 0.25)
  assert_eq(lin.progress(frame=-5, fps=30), 0)
  assert_eq(lin.progress(frame=50, fps=30), 1)
  let spr = @transitions.spring_timing()
  assert_eq(spr.duration_in_frames(fps=30), @core.measure_spring(fps=30))
  assert_eq(
    spr.progress(frame=7, fps=30),
    @core.spring(frame=7, fps=30, from=0, to=1),
  )
  let fixed = @transitions.spring_timing(duration_in_frames=45, reverse=true)
  assert_eq(fixed.duration_in_frames(fps=30), 45)
  // Like Remotion, `reverse` both swaps from/to and plays the spring backwards.
  assert_eq(
    fixed.progress(frame=0, fps=30),
    @core.spring(
      frame=0,
      fps=30,
      from=1,
      to=0,
      duration_in_frames=45,
      reverse=true,
    ),
  )
}

///|
fn present(
  presentation : @transitions.TransitionPresentation,
  direction : @transitions.PresentationDirection,
  progress : Double,
  duration_in_frames~ : Double = 30,
) -> String raise {
  @ui.render_to_string(
    presentation.apply(
      { progress, direction, duration_in_frames, width: 1920, height: 1080, },
      @ui.text("Scene"),
    ),
  )
}

///|
test "cube preserves its rotation and translation" {
  let cases : Array[
    (
      @transitions.SlideDirection,
      @transitions.PresentationDirection,
      String,
      String,
    ),
  ] = [
    (FromLeft, Entering, "translateX(-50%) rotateY(-45deg)", "right"),
    (FromLeft, Exiting, "translateX(50%) rotateY(45deg)", "left"),
    (FromRight, Entering, "translateX(50%) rotateY(45deg)", "left"),
    (FromRight, Exiting, "translateX(-50%) rotateY(-45deg)", "right"),
    (FromTop, Entering, "translateY(-50%) rotateX(45deg)", "bottom"),
    (FromTop, Exiting, "translateY(50%) rotateX(-45deg)", "top"),
    (FromBottom, Entering, "translateY(50%) rotateX(-45deg)", "top"),
    (FromBottom, Exiting, "translateY(-50%) rotateX(45deg)", "bottom"),
  ]
  for c in cases {
    let (direction, side, transform, origin) = c
    let html = present(
      @transitions.cube(direction~, perspective=750),
      side,
      0.5,
    )
    assert_true(html.contains("transform: \{transform}"), msg=html)
    assert_true(html.contains("transform-origin: \{origin}"), msg=html)
    assert_true(html.contains("perspective: 750px"))
    assert_true(html.contains("backface-visibility: hidden"))
    assert_true(html.contains("Scene"))
  }
}

///|
test "cube enters fully with the default perspective" {
  for
    direction in [
      @transitions.SlideDirection::FromLeft,
      FromRight,
      FromTop,
      FromBottom,
    ] {
    let html = present(@transitions.cube(direction~), Entering, 1)
    assert_true(html.contains("perspective: 1000px"))
    let expected = if direction is (FromLeft | FromRight) {
      "transform: translateX(0%) rotateY(0deg)"
    } else {
      "transform: translateY(0%) rotateX(0deg)"
    }
    assert_true(html.contains(expected), msg=html)
  }
}

///|
test "push_cut hides the incoming scene before the cut" {
  let p = @transitions.push_cut(cut_progress=0.5)
  assert_true(
    present(p, Entering, 0.25, duration_in_frames=10).contains("opacity: 0"),
  )
}

///|
test "push_cut applies the incoming scale and flash at the cut" {
  let p = @transitions.push_cut(cut_progress=0.5)
  let html = present(p, Entering, 0.5, duration_in_frames=10)
  assert_true(html.contains("transform: scale(1.04)"), msg=html)
  assert_true(html.contains("background-color: #f5f2ed"))
  assert_true(html.contains("opacity: 0.2"))
}

///|
test "push_cut rejects invalid props" {
  fn err(f : () -> @transitions.TransitionPresentation raise) -> String {
    try f() catch {
      e => "\{e}"
    } noraise {
      _ => "no error"
    }
  }

  assert_true(
    err(() => @transitions.push_cut(cut_progress=0)).contains("cutProgress"),
  )
  assert_true(
    err(() => @transitions.push_cut(cut_progress=@double.not_a_number)).contains(
      "finite",
    ),
  )
  assert_true(
    err(() => @transitions.push_cut(outgoing_scale=0)).contains("outgoingScale"),
  )
  assert_true(
    err(() => @transitions.push_cut(incoming_start_scale=@double.infinity)).contains(
      "finite",
    ),
  )
  assert_true(
    err(() => @transitions.push_cut(flash_opacity=1.1)).contains("flashOpacity"),
  )
  assert_true(
    err(() => @transitions.push_cut(flash_frames=-1)).contains("flashFrames"),
  )
}

///|
test "slide follows Remotion's epsilon correction" {
  let s = @transitions.slide()
  assert_true(present(s, Exiting, 0.5).contains("translateX(49.99%)"))
  assert_true(present(s, Entering, 0.5).contains("translateX(-50%)"))
  assert_true(present(s, Exiting, 1).contains("translateX(100%)"))
  let r = @transitions.slide(direction=FromBottom)
  assert_true(present(r, Entering, 0.25).contains("translateY(75.01%)"))
  assert_true(present(r, Exiting, 0.25).contains("translateY(-25%)"))
}

///|
test "wipe clip paths" {
  let w = @transitions.wipe(direction=FromTopLeft)
  assert_true(
    present(w, Entering, 0.25).contains(
      "clip-path: polygon(0% 0%, 50% 0%, 0% 50%)",
    ),
  )
  assert_true(
    present(w, Exiting, 0.25).contains(
      "clip-path: polygon(100% 100%, -50% 100%, 100% -50%)",
    ),
  )
}

///|
test "fade, flip, iris and clock_wipe" {
  assert_true(
    present(@transitions.fade(), Entering, 0.3).contains("opacity: 0.3"),
  )
  assert_true(present(@transitions.fade(), Exiting, 0.3).contains("opacity: 1"))
  assert_true(
    present(
      @transitions.fade(should_fade_out_exiting_scene=true),
      Exiting,
      0.25,
    ).contains("opacity: 0.75"),
  )
  let f = @transitions.flip(direction=FromTop)
  assert_true(present(f, Entering, 0.5).contains("transform: rotateX(90deg)"))
  assert_true(present(f, Exiting, 0.5).contains("transform: rotateX(-90deg)"))
  // Iris at full progress: a circle of radius sqrt(1920²+1080²)/2 centered on
  // the frame, so its path starts at x = 960 - r.
  let iris = present(@transitions.iris(width=1920, height=1080), Entering, 1)
  assert_true(iris.contains("clip-path: path(&quot;M"), msg=iris)
  assert_false(
    present(@transitions.iris(width=1920, height=1080), Exiting, 0.5).contains(
      "clip-path",
    ),
  )
  assert_true(
    present(@transitions.clock_wipe(width=1920, height=1080), Entering, 0.5).contains(
      "clip-path: path(",
    ),
  )
}

///|
/// The README example.
test "readme: cube between two scenes" {
  let intro = (_ : @ui.Ctx) => @ui.text("intro")
  let outro = (_ : @ui.Ctx) => @ui.text("outro")
  let video = (ctx : @ui.Ctx) => {
    @transitions.transition_series(ctx, [
      @transitions.sequence(60, render=intro),
      @transitions.transition(
        timing=@transitions.linear_timing(duration_in_frames=20),
        presentation=@transitions.cube(direction=FromRight),
      ),
      @transitions.sequence(90, render=outro),
    ])
  }
  let both = render_at(50, video)
  assert_true(both.contains("intro") && both.contains("outro"))
  assert_false(render_at(129, video).contains("intro"))
  assert_true(render_at(129, video).contains("outro"))
  assert_false(render_at(130, video).contains("outro"))
}

///|
test "3D presentations hide a scene exactly while it faces away" {
  let hidden = (
    presentation : @transitions.TransitionPresentation,
    side : @transitions.PresentationDirection,
    progress : Double,
  ) => present(presentation, side, progress).contains("; visibility: hidden")
  // flip: each scene shows only while turned less than 90°.
  let directions : Array[@transitions.SlideDirection] = [
    FromLeft,
    FromRight,
    FromTop,
    FromBottom,
  ]
  for direction in directions {
    let flip = @transitions.flip(direction~)
    assert_true(hidden(flip, Entering, 0.4))
    assert_false(hidden(flip, Entering, 0.6))
    assert_false(hidden(flip, Exiting, 0.4))
    assert_true(hidden(flip, Exiting, 0.6))
  }
  // cube: the faces turn about an edge that moves across the screen, so
  // the entering face turns towards a 1000px-away viewer at about 26.7% of a
  // horizontal transition (1920px wide) and 20.0% of a vertical one (1080px).
  let cases : Array[(@transitions.SlideDirection, Double, Double)] = [
    (FromLeft, 0.26, 0.28),
    (FromRight, 0.26, 0.28),
    (FromTop, 0.19, 0.21),
    (FromBottom, 0.19, 0.21),
  ]
  for c in cases {
    let (direction, before, after) = c
    let cube = @transitions.cube(direction~)
    assert_true(hidden(cube, Entering, 0.0))
    assert_true(hidden(cube, Entering, before))
    assert_false(hidden(cube, Entering, after))
    assert_false(hidden(cube, Entering, 1.0))
    // The exiting face mirrors it.
    assert_false(hidden(cube, Exiting, 0.0))
    assert_false(hidden(cube, Exiting, 1.0 - after))
    assert_true(hidden(cube, Exiting, 1.0 - before))
  }
}
