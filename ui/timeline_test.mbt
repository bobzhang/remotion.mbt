// Ports of packages/core/src/test/nested-sequences.test.tsx and friends.

///|
fn collect_texts(node : @ui.Node, out : Array[String]) -> Unit {
  match node {
    Text(s) => out.push(s)
    Element(e) =>
      for c in e.children {
        collect_texts(c, out)
      }
    Fragment(cs) =>
      for c in cs {
        collect_texts(c, out)
      }
    Empty => ()
  }
}

///|
/// Renders `content` at `frame` in a 1_000_000-frame, 30fps composition and
/// returns all text nodes.
fn texts_at(frame : Double, content : @ui.Component) -> Array[String] raise {
  let config : @core.VideoConfig = {
    id: "my-comp",
    width: 1080,
    height: 1080,
    fps: 30.0,
    duration_in_frames: 1000000,
  }
  let out = []
  collect_texts(content(@ui.Ctx::root(config, frame)), out)
  out
}

///|
fn frame_label(ctx : @ui.Ctx) -> @ui.Node {
  @ui.text("frame" + @core.js_number_to_string(ctx.current_frame()))
}

///|
test "It should calculate the correct offset in nested sequences" {
  let content = fn(ctx) raise {
    @ui.sequence(ctx, from=20, duration_in_frames=100, render=ctx => {
      @ui.sequence(ctx, from=10, duration_in_frames=50, render=ctx => {
        @ui.sequence(ctx, from=1, duration_in_frames=50, render=frame_label)
      })
    })
  }
  assert_eq(texts_at(40, content), ["frame9"])
}

///|
test "Negative offset test" {
  let content = fn(ctx) raise {
    @ui.sequence(ctx, from=-200, duration_in_frames=300, render=ctx => {
      @ui.sequence(ctx, from=10, duration_in_frames=300, render=ctx => {
        @ui.sequence(ctx, from=10, duration_in_frames=300, render=frame_label)
      })
    })
  }
  assert_eq(texts_at(40, content), ["frame220"])
}

///|
test "Nested negative offset test" {
  let content = fn(ctx) raise {
    @ui.sequence(ctx, from=-40, duration_in_frames=90, render=frame_label)
  }
  assert_eq(texts_at(0, content), ["frame40"])
  assert_eq(texts_at(39, content), ["frame79"])
  assert_eq(texts_at(50, content), [])
}

///|
test "trimBefore shifts the child timeline without shifting visibility" {
  let content = fn(ctx) raise {
    @ui.sequence(
      ctx,
      from=20,
      trim_before=8,
      duration_in_frames=20,
      render=frame_label,
    )
  }
  assert_eq(texts_at(19, content), [])
  assert_eq(texts_at(20, content), ["frame8"])
  assert_eq(texts_at(21, content), ["frame9"])
}

///|
test "trimBefore applies to nested sequence timing" {
  let content = fn(ctx) raise {
    @ui.sequence(ctx, from=20, trim_before=8, duration_in_frames=20, render=ctx => {
      @ui.sequence(ctx, from=10, duration_in_frames=10, render=frame_label)
    })
  }
  assert_eq(texts_at(20, content), [])
  assert_eq(texts_at(22, content), ["frame0"])
  assert_eq(texts_at(25, content), ["frame3"])
}

///|
test "Negative offset edge case" {
  let content = fn(ctx) raise {
    @ui.sequence(ctx, from=40, render=ctx => {
      @ui.sequence(ctx, from=-40, duration_in_frames=90, render=frame_label)
    })
  }
  assert_eq(texts_at(40, content), ["frame40"])
  assert_eq(texts_at(0, content), [])
  assert_eq(texts_at(10, content), [])
  assert_eq(texts_at(80, content), ["frame80"])
  assert_eq(texts_at(90, content), [])
}

///|
test "Floats" {
  let content = fn(ctx) raise {
    @ui.absolute_fill(style=[("background-color", "white")], children=[
      @ui.sequence(ctx, from=5.1000000000000005, duration_in_frames=128.4, render=_ => {
        @ui.h("h1", children=[@ui.text("One")])
      }),
      @ui.sequence(ctx, from=133.5, duration_in_frames=96.72, render=_ => {
        @ui.h("h1", children=[@ui.text("Two")])
      }),
    ])
  }
  assert_eq(texts_at(132, content), ["One"])
  assert_eq(texts_at(133, content), ["One"])
  assert_eq(texts_at(134, content), ["Two"])
}

///|
test "Sequence freeze pins the child frame" {
  let content = fn(ctx) raise {
    @ui.sequence(
      ctx,
      from=10,
      duration_in_frames=50,
      freeze=5,
      render=frame_label,
    )
  }
  assert_eq(texts_at(15, content), ["frame5"])
  assert_eq(texts_at(25, content), ["frame5"])
}

///|
test "Freeze component" {
  let content = fn(ctx) raise {
    @ui.sequence(ctx, from=10, render=ctx => {
      @ui.freeze(ctx, 3, render=ctx => {
        @ui.fragment([
          frame_label(ctx),
          @ui.sequence(ctx, from=1, render=frame_label),
        ])
      })
    })
  }
  assert_eq(texts_at(50, content), ["frame3", "frame2"])
  let inactive = fn(ctx) raise {
    @ui.freeze(ctx, 3, active=false, render=frame_label)
  }
  assert_eq(texts_at(50, inactive), ["frame50"])
}

///|
test "Freeze validation" {
  let r = texts_at(0, ctx => {
    @ui.freeze(ctx, @double.not_a_number, render=frame_label)
  }) catch {
    e => [e.to_string()]
  }
  assert_eq(r, [
    "Error: The 'frame' prop of <Freeze /> must be a real number, but it is NaN.",
  ])
}

///|
test "Series plays items back to back with offsets" {
  let item = fn(name : String) {
    fn(ctx : @ui.Ctx) {
      @ui.text(name + @core.js_number_to_string(ctx.current_frame()))
    }
  }
  let content = fn(ctx) raise {
    @ui.series(ctx, [
      @ui.SeriesItem::new(10, render=item("a")),
      @ui.SeriesItem::new(10, offset=5, render=item("b")),
      @ui.SeriesItem::new(20, offset=-5, render=item("c")),
    ])
  }
  assert_eq(texts_at(0, content), ["a0"])
  assert_eq(texts_at(9, content), ["a9"])
  assert_eq(texts_at(10, content), [])
  assert_eq(texts_at(15, content), ["b0"])
  assert_eq(texts_at(20, content), ["b5", "c0"])
  assert_eq(texts_at(39, content), ["c19"])
  assert_eq(texts_at(40, content), [])
}

///|
test "Series validates offsets" {
  let r = texts_at(0, ctx => {
    @ui.series(ctx, [@ui.SeriesItem::new(10, offset=1.5, render=frame_label)])
  }) catch {
    e => [e.to_string()]
  }
  assert_eq(r, [
    "TypeError: The \"offset\" property of a <Series.Sequence /> must be finite, but got 1.5 (index = 0, duration = 10).",
  ])
}

///|
test "Loop repeats its children" {
  let content = fn(ctx) raise {
    @ui.loop_(ctx, duration_in_frames=10, render=ctx => {
      @ui.text(
        "i\{ctx.loop_iteration().unwrap_or(-1)}f" +
        @core.js_number_to_string(ctx.current_frame()),
      )
    })
  }
  assert_eq(texts_at(0, content), ["i0f0"])
  assert_eq(texts_at(9, content), ["i0f9"])
  assert_eq(texts_at(10, content), ["i1f0"])
  assert_eq(texts_at(25, content), ["i2f5"])
  let twice = fn(ctx) raise {
    @ui.loop_(ctx, duration_in_frames=10, times=2, render=frame_label)
  }
  assert_eq(texts_at(19, twice), ["frame9"])
  assert_eq(texts_at(20, twice), [])
}

///|
test "Sequence with loop prop" {
  let content = fn(ctx) raise {
    @ui.sequence(
      ctx,
      from=5,
      duration_in_frames=10,
      loop_=true,
      render=frame_label,
    )
  }
  assert_eq(texts_at(4, content), [])
  assert_eq(texts_at(5, content), ["frame0"])
  assert_eq(texts_at(16, content), ["frame1"])
}

///|
test "Sequence playbackRate speeds up the child clock" {
  let content = fn(ctx) raise {
    @ui.sequence(
      ctx,
      from=10,
      duration_in_frames=20,
      playback_rate=2,
      render=frame_label,
    )
  }
  assert_eq(texts_at(10, content), ["frame0"])
  assert_eq(texts_at(15, content), ["frame10"])
  assert_eq(texts_at(19, content), ["frame18"])
  assert_eq(texts_at(20, content), [])
}

///|
test "render_to_string of a composition" {
  let comp = @ui.Composition::new(
    id="hello",
    width=320,
    height=180,
    fps=30,
    duration_in_frames=60,
    ctx => {
      let opacity = ctx.interpolate([0, 30], [0, 1])
      @ui.absolute_fill(
        style=[("opacity", @core.js_number_to_string(opacity))],
        children=[@ui.text("Hello & <MoonBit>")],
      )
    },
  )
  assert_eq(
    comp.render_still(15),
    "<div data-remotion-composition=\"hello\" style=\"position: relative; overflow: hidden; width: 320px; height: 180px\"><div style=\"position: absolute; top: 0; left: 0; right: 0; bottom: 0; width: 100%; height: 100%; display: flex; flex-direction: column; opacity: 0.5\">Hello &amp; &lt;MoonBit&gt;</div></div>",
  )
  let bad = comp.render_still(60) catch { e => e.to_string() }
  assert_eq(
    bad, "RangeError: Cannot use frame 60: Duration of composition is 60, therefore the highest frame that can be rendered is 59",
  )
}

///|
test "video_config inside sized sequence" {
  let content = fn(ctx : @ui.Ctx) raise {
    @ui.sequence(ctx, width=100, height=50, render=ctx => {
      let c = ctx.video_config()
      @ui.text("\{c.width}x\{c.height}")
    })
  }
  assert_eq(texts_at(0, content), ["100x50"])
}
