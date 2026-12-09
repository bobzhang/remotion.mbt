// Keeps the README examples honest.

///|
fn readme_title(ctx : @ui.Ctx) -> @ui.Node raise {
  let opacity = ctx.interpolate([0, 20], [0, 1], extrapolate=Clamp)
  @ui.absolute_fill(
    style=[("background", "white"), ("opacity", opacity.to_string())],
    children=[@ui.h("h1", children=[@ui.text("Hello")])],
  )
}

///|
fn readme_root(ctx : @ui.Ctx) -> @ui.Node raise {
  @ui.series(ctx, [
    @ui.SeriesItem::new(60, render=readme_title),
    @ui.SeriesItem::new(60, offset=-10, render=ctx => {
      @ui.sequence(ctx, from=5, render=readme_title)
    }),
  ])
}

///|
test "README: animating values" {
  let frame = 15.0
  let opacity = @core.interpolate(
    frame,
    [0, 30],
    [0, 1],
    extrapolate_right=Clamp,
  )
  let scale = @core.spring(
    frame~,
    fps=30,
    config=@core.SpringConfig::new(damping=12),
  )
  let bg = @core.interpolate_colors(frame, [0, 30], ["red", "#00f"])
  let offset = @core.interpolate_string(frame, [0, 30], [
    "0px 0px", "100px 50px",
  ])
  assert_eq(opacity, 0.5)
  assert_true(scale > 0.9 && scale < 1.2)
  assert_eq(bg, "rgba(128, 0, 128, 1)")
  assert_eq(offset, "50px 25px")
}

///|
test "README: compositions" {
  let comp = @ui.Composition::new(
    id="Hello",
    width=1920,
    height=1080,
    fps=30,
    duration_in_frames=120,
    readme_root,
  )
  let html = comp.render_still(42)
  assert_true(html.contains("<h1>Hello</h1>"))
  // At frame 56 the first item and the nested sequence (50 + 5) both show.
  let both = comp.render_still(56)
  assert_eq(both.split("<h1>").count() - 1, 2)
}
