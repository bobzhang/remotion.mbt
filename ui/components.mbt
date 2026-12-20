///|
/// A component: renders a node for a context.
pub type Component = (Ctx) -> Node raise

///|
/// Layout of a sequence: wrapped in an `<AbsoluteFill>` (default) or none.
#derive(Eq, Debug)
pub(all) enum Layout {
  AbsoluteFillLayout
  NoLayout
}

///|
let absolute_fill_style : Array[(String, String)] = [
  ("position", "absolute"),
  ("top", "0"),
  ("left", "0"),
  ("right", "0"),
  ("bottom", "0"),
  ("width", "100%"),
  ("height", "100%"),
  ("display", "flex"),
  ("flex-direction", "column"),
]

///|
/// `<AbsoluteFill>`: a full-size, absolutely positioned flex column.
pub fn absolute_fill(
  style~ : Array[(String, String)] = [],
  attrs~ : Array[(String, String)] = [],
  children~ : Array[Node] = [],
) -> Node {
  h("div", attrs~, style=merge_style(absolute_fill_style, style), children~)
}

///|
fn wrap_layout(
  layout : Layout,
  name : String?,
  style : Array[(String, String)],
  child : Node,
) -> Node {
  match layout {
    NoLayout => child
    AbsoluteFillLayout => {
      let attrs = match name {
        Some(n) => [("data-remotion-sequence", n)]
        None => []
      }
      absolute_fill(style~, attrs~, children=[child])
    }
  }
}

///|
/// `<Sequence>`: shows `render` from frame `from` for `duration_in_frames`
/// frames, shifting its clock so `current_frame()` starts at 0.
pub fn sequence(
  ctx : Ctx,
  from~ : Double = 0.0,
  duration_in_frames~ : Double = @double.infinity,
  playback_rate~ : Double = 1.0,
  trim_before~ : Double = 0.0,
  loop_~ : Bool = false,
  freeze? : Double,
  width? : Int32,
  height? : Int32,
  layout~ : Layout = AbsoluteFillLayout,
  name? : String,
  style~ : Array[(String, String)] = [],
  render~ : (Ctx) -> Node raise?,
) -> Node raise {
  let timing = @core.sequence_timing(
    ctx.pos,
    from~,
    duration_in_frames~,
    playback_rate~,
    trim_before~,
    loop_~,
    freeze?,
    width?,
    height?,
  )
  if !timing.visible {
    return Empty
  }
  let child_ctx = {
    ..ctx,
    pos: timing.child,
    loop_iteration: if loop_ {
      Some(timing.loop_iteration)
    } else {
      ctx.loop_iteration
    },
  }
  wrap_layout(layout, name, style, render(child_ctx))
}

///|
/// One `<Series.Sequence>`.
pub struct SeriesItem {
  duration_in_frames : Double
  offset : Double
  playback_rate : Double
  layout : Layout
  name : String?
  style : Array[(String, String)]
  render : Component
}

///|
/// Creates a `<Series.Sequence>`.
pub fn SeriesItem::SeriesItem(
  duration_in_frames : Double,
  offset~ : Double = 0.0,
  playback_rate~ : Double = 1.0,
  layout~ : Layout = AbsoluteFillLayout,
  name? : String,
  style~ : Array[(String, String)] = [],
  render~ : (Ctx) -> Node raise?,
) -> SeriesItem {
  {
    duration_in_frames,
    offset,
    playback_rate,
    layout,
    name,
    style,
    render: fn(ctx) raise { render(ctx) },
  }
}

///|
/// `<Series>`: plays its items one after another.
pub fn series(ctx : Ctx, items : Array[SeriesItem]) -> Node raise {
  let starts = @core.series_starts(
    items.map(fn(i) {
      @core.SeriesEntry::{
        duration_in_frames: i.duration_in_frames,
        offset: i.offset,
        playback_rate: i.playback_rate,
      }
    })[:],
  )
  let out = []
  for k, item in items {
    out.push(
      sequence(
        ctx,
        from=starts[k],
        duration_in_frames=item.duration_in_frames,
        playback_rate=item.playback_rate,
        layout=item.layout,
        name=item.name.unwrap_or("<Series.Sequence>"),
        style=item.style,
        render=item.render,
      ),
    )
  }
  Fragment(out)
}

///|
/// `<Loop>`: repeats `render` every `duration_in_frames` frames, `times`
/// times (default: forever).
pub fn loop_(
  ctx : Ctx,
  duration_in_frames~ : Double,
  times~ : Double = @double.infinity,
  playback_rate~ : Double = 1.0,
  layout~ : Layout = AbsoluteFillLayout,
  name? : String,
  style~ : Array[(String, String)] = [],
  render~ : (Ctx) -> Node raise?,
) -> Node raise {
  guard @core.loop_layout(ctx.pos, duration_in_frames~, times~, playback_rate~)
    is Some((from, iteration)) else {
    return Empty
  }
  sequence(
    { ..ctx, loop_iteration: Some(iteration), },
    from~,
    duration_in_frames~,
    playback_rate~,
    layout~,
    name=name.unwrap_or("<Loop>"),
    style~,
    render~,
  )
}

///|
/// `<Freeze>`: renders `render` as if the current frame were `frame`.
pub fn freeze(
  ctx : Ctx,
  frame : Double,
  active~ : Bool = true,
  render~ : (Ctx) -> Node raise?,
) -> Node raise {
  @core.validate_freeze_frame(frame)
  if !active {
    return render(ctx)
  }
  render({ ..ctx, pos: @core.freeze_position(ctx.pos, frame), })
}

///|
/// `<Img>`: an image element.
pub fn img(
  src : String,
  style~ : Array[(String, String)] = [],
  attrs~ : Array[(String, String)] = [],
) -> Node {
  h("img", attrs=[("src", src), ..attrs], style~)
}

///|
/// `<IFrame>`: an iframe element.
pub fn iframe(
  src : String,
  style~ : Array[(String, String)] = [],
  attrs~ : Array[(String, String)] = [],
) -> Node {
  h("iframe", attrs=[("src", src), ..attrs], style~)
}
