///|
/// Scene lengths; consecutive scenes overlap by `OVERLAP` frames so each one
/// fades in over the previous.
let scenes : Array[(Double, (@ui.Ctx) -> @ui.Node raise)] = [
  (150, emblem_scene),
  (150, morph_scene),
  (150, flow_scene),
  (150, synth_scene),
  (150, data_scene),
  (190, warp_scene),
]

///|
const OVERLAP : Double = 15.0

///|
fn showcase(ctx : @ui.Ctx) -> @ui.Node raise {
  let items = []
  for i, s in scenes {
    let (duration, render) = s
    let last = i == scenes.length() - 1
    items.push(
      @ui.SeriesItem::new(
        duration,
        offset=if i == 0 { 0 } else { -OVERLAP },
        name="scene-\{i}",
        render=ctx => scene(ctx, duration, render, fade_out=last),
      ),
    )
  }
  @ui.absolute_fill(style=[("background", "black")], children=[
    @ui.series(ctx, items),
  ])
}

///|
fn total_frames() -> Int32 {
  let mut total = 0.0
  for s in scenes {
    total += s.0
  }
  (total - OVERLAP * (scenes.length() - 1).to_double()).to_int()
}

///|
fn main {
  let composition = @ui.Composition::new(
    id="Showcase",
    width=1920,
    height=1080,
    fps=30,
    duration_in_frames=total_frames(),
    showcase,
  ) catch {
    e => abort("invalid composition: \{e}")
  }
  let _ = @ui.Player::mount(
    @ui.query_selector("#root"),
    composition,
    autoplay=true,
    loop_=true,
  )
}
