///|
/// The scenes, in order, with their lengths in frames.
let scenes : Array[(Double, (@ui.Ctx) -> @ui.Node raise)] = [
  (150, emblem_scene),
  (150, morph_scene),
  (150, flow_scene),
  (150, synth_scene),
  (150, data_scene),
  (190, warp_scene),
]

///|
const TRANSITION : Double = 24.0

///|
/// The transition into scene `i + 1`, and the name shown while it plays.
fn transition_for(i : Int32) -> (@transitions.TransitionPresentation, String) {
  match i {
    0 => (@transitions.iris(width=W, height=H), "iris()")
    1 => (@transitions.clock_wipe(width=W, height=H), "clock_wipe()")
    2 => (@transitions.cube(direction=FromRight), "cube(direction=FromRight)")
    3 =>
      (@transitions.wipe(direction=FromTopLeft), "wipe(direction=FromTopLeft)")
    _ => (@transitions.flip(direction=FromBottom), "flip(direction=FromBottom)")
  }
}

///|
fn transition_timing() -> @transitions.TransitionTiming raise {
  @transitions.linear_timing(
    duration_in_frames=TRANSITION,
    easing=@core.Easing::bezier(0.65, 0, 0.35, 1),
  )
}

///|
/// A small label naming the transition while it runs.
fn transition_label(ctx : @ui.Ctx, name : String) -> @ui.Node raise {
  let o = ctx.interpolate(
    [0, 4, TRANSITION + 6.0, TRANSITION + 12.0],
    [0, 1, 1, 0],
    extrapolate=Clamp,
  )
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("right", "56px"),
      ("top", "48px"),
      ("padding", "12px 22px"),
      ("border-radius", "999px"),
      ("background", "rgba(10,10,20,0.75)"),
      ("border", "1px solid rgba(255,255,255,0.25)"),
      ("font", "500 30px/1 ui-monospace, 'SF Mono', Menlo, monospace"),
      ("color", "#9fe8ff"),
      ("opacity", num(o)),
    ],
    children=[@ui.text("@transitions.\{name}")],
  )
}

///|
fn showcase(ctx : @ui.Ctx) -> @ui.Node raise {
  let items = []
  let labels = []
  let mut start = 0.0
  for i, s in scenes {
    let (duration, render) = s
    let first = i == 0
    let last = i == scenes.length() - 1
    if !first {
      let (presentation, name) = transition_for(i - 1)
      items.push(
        @transitions.transition(timing=transition_timing(), presentation~),
      )
      start -= TRANSITION
      labels.push(
        @ui.sequence(
          ctx,
          from=start,
          duration_in_frames=TRANSITION + 12.0,
          layout=NoLayout,
          render=ctx => transition_label(ctx, name),
        ),
      )
    }
    items.push(
      @transitions.sequence(duration, name="scene-\{i}", render=ctx => {
        scene(ctx, duration, render, fade_in=first, fade_out=last)
      }),
    )
    start += duration
  }
  @ui.absolute_fill(
    style=[("background", "black")],
    children=[@transitions.transition_series(ctx, items), ..labels],
  )
}

///|
fn total_frames() -> Int32 {
  let mut total = 0.0
  for s in scenes {
    total += s.0
  }
  (total - TRANSITION * (scenes.length() - 1).to_double()).to_int()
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
  let player = @ui.Player::mount(
    @ui.query_selector("#root"),
    composition,
    autoplay=true,
    loop_=true,
  )
  @web_renderer.mount_export_button(
    @ui.query_selector("#export"),
    composition,
    filename="showcase.mp4",
    on_start=() => player.pause(),
  )
}
