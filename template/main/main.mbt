// Your video. Every frame is a function of the frame number: `ctx` says
// which frame is being drawn, and the scenes return the elements to show.
// Edit, run `moon build --target js`, and reload the page.

///|
/// A number as CSS wants it (`1.5`, not `1.5000000000000002` or `NaN`).
fn num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
/// Scene 1: a title that springs in.
fn title_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  // 0 → 1 with a little overshoot, starting at the scene's first frame.
  let pop = ctx.spring(config=@core.SpringConfig::new(damping=12))
  // 0 → 1 over frames 10 to 30, then held.
  let fade = ctx.interpolate([10, 30], [0, 1], extrapolate=Clamp)
  @ui.absolute_fill(
    style=[
      ("background", "linear-gradient(135deg, #1e1b4b, #4c1d95)"),
      ("align-items", "center"),
      ("justify-content", "center"),
      ("font-family", "system-ui, sans-serif"),
      ("color", "white"),
    ],
    children=[
      @ui.h(
        "h1",
        style=[
          ("font-size", "120px"),
          ("margin", "0"),
          ("transform", "scale(\{num(pop)})"),
        ],
        children=[@ui.text("My first video")],
      ),
      @ui.h(
        "p",
        style=[("font-size", "40px"), ("opacity", num(fade))],
        children=[@ui.text("made with MoonBit")],
      ),
    ],
  )
}

///|
/// Scene 2: a list whose items arrive one after another.
fn list_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let items = [
    "Change the text in main/main.mbt", "Add images in public/", "Add sound with @ui.audio",
    "Export an MP4 below the player",
  ]
  let rows = items.mapi((i, item) => {
    let p = ctx.spring(
      delay=8.0 + i.to_double() * 8.0,
      config=@core.SpringConfig::new(damping=200),
    )
    @ui.h(
      "li",
      style=[
        ("margin", "18px 0"),
        ("opacity", num(p)),
        ("transform", "translateX(\{num((1.0 - p) * 80.0)}px)"),
      ],
      children=[@ui.text(item)],
    )
  })
  @ui.absolute_fill(
    style=[
      ("background", "#0f172a"),
      ("justify-content", "center"),
      ("padding-left", "160px"),
      ("font", "48px system-ui, sans-serif"),
      ("color", "#e2e8f0"),
    ],
    children=[@ui.h("ul", children=rows)],
  )
}

///|
/// The whole video: the scenes in a row, with a slide between them.
fn video(ctx : @ui.Ctx) -> @ui.Node raise {
  @transitions.transition_series(ctx, [
    @transitions.sequence(90, render=title_scene),
    @transitions.transition(
      timing=@transitions.linear_timing(duration_in_frames=20),
      presentation=@transitions.slide(direction=FromRight),
    ),
    @transitions.sequence(120, render=list_scene),
  ])
}

///|
fn main {
  let composition = @ui.Composition::new(
    id="MyVideo",
    width=1280,
    height=720,
    fps=30,
    // 90 + 120 frames, minus the 20 that the transition overlaps.
    duration_in_frames=190,
    video,
  ) catch {
    e => abort("invalid composition: \{e}")
  }
  let player = @ui.Player::mount(@ui.query_selector("#player"), composition)
  @web_renderer.mount_export_button(
    @ui.query_selector("#export"),
    composition,
    filename="my-video.mp4",
    on_start=() => player.pause(),
  )
}
