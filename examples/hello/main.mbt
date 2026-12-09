///|
fn num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
/// Scene 1: a title that springs in over a color-shifting background.
fn title_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let frame = ctx.current_frame()
  let bg = @core.interpolate_colors(frame, [0, 60], ["#0b1021", "#3b1d6e"])
  let pop = ctx.spring(config=@core.SpringConfig::new(damping=12))
  let scale = @core.interpolate(pop, [0, 1], [0.4, 1])
  let opacity = ctx.interpolate([0, 20], [0, 1], extrapolate=Clamp)
  let subtitle_y = ctx.interpolate(
    [15, 45],
    [40, 0],
    extrapolate=Clamp,
    easing=@core.Easing::out(@core.Easing::cubic()),
  )
  @ui.absolute_fill(
    style=[
      ("background", bg),
      ("align-items", "center"),
      ("justify-content", "center"),
      ("font-family", "system-ui, sans-serif"),
      ("color", "white"),
    ],
    children=[
      @ui.h(
        "h1",
        style=[
          ("font-size", "140px"),
          ("margin", "0"),
          ("transform", "scale(\{num(scale)})"),
          ("opacity", num(opacity)),
        ],
        children=[@ui.text("Remotion.mbt")],
      ),
      @ui.h(
        "p",
        style=[
          ("font-size", "48px"),
          ("margin", "24px 0 0"),
          ("opacity", num(opacity)),
          ("transform", "translateY(\{num(subtitle_y)}px)"),
        ],
        children=[@ui.text("Videos in MoonBit, on the JS backend")],
      ),
    ],
  )
}

///|
/// Scene 2: noise-driven dots, looping every 90 frames.
fn dots_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let cfg = ctx.video_config()
  @ui.absolute_fill(style=[("background", "#101418")], children=[
    @ui.loop_(ctx, duration_in_frames=90, render=ctx => {
      let t = ctx.current_frame() / 90.0
      let dots = []
      for i in 0..<12 {
        for j in 0..<7 {
          let x = (i.to_double() + 0.5) / 12.0 * cfg.width.to_double()
          let y = (j.to_double() + 0.5) / 7.0 * cfg.height.to_double()
          let n = @noise.noise_3d(
            SeedStr("dots"),
            i.to_double() / 5.0,
            j.to_double() / 5.0,
            t,
          )
          let r = 12.0 + 30.0 * (n + 1.0) / 2.0
          let hue = 180.0 + 120.0 * n
          dots.push(
            @ui.h("circle", attrs=[
              ("cx", num(x + 40.0 * n)),
              (
                "cy",
                num(
                  y +
                  40.0 *
                  @noise.noise_3d(
                    SeedStr("dy"),
                    i.to_double() / 5.0,
                    j.to_double() / 5.0,
                    t,
                  ),
                ),
              ),
              ("r", num(r)),
              ("fill", "hsl(\{num(hue)}, 80%, 60%)"),
            ]),
          )
        }
      }
      @ui.h(
        "svg",
        attrs=[
          ("viewBox", "0 0 \{cfg.width} \{cfg.height}"),
          ("width", "100%"),
          ("height", "100%"),
        ],
        children=dots,
      )
    }),
  ])
}

///|
/// Scene 3: bars that grow with staggered springs, then a frozen recap.
fn bars_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let values = [0.35, 0.8, 0.55, 0.95, 0.6, 0.7]
  let colors = [
    "#ff6b6b", "#ffd93d", "#6bcB77", "#4d96ff", "#c77dff", "#ff9f1c",
  ]
  let bars = []
  for i, v in values {
    let grow = ctx.spring(
      delay=i.to_double() * 6.0,
      config=@core.SpringConfig::new(damping=14),
    )
    bars.push(
      @ui.h("div", style=[
        ("width", "120px"),
        ("height", "\{num(v * grow * 700.0)}px"),
        ("background", colors[i]),
        ("border-radius", "16px 16px 0 0"),
      ]),
    )
  }
  @ui.absolute_fill(
    style=[
      ("background", "#0f172a"),
      ("flex-direction", "row"),
      ("align-items", "flex-end"),
      ("justify-content", "center"),
      ("gap", "40px"),
      ("padding-bottom", "160px"),
    ],
    children=bars,
  )
}

///|
fn root(ctx : @ui.Ctx) -> @ui.Node raise {
  @ui.series(ctx, [
    @ui.SeriesItem::new(90, name="Title", render=title_scene),
    @ui.SeriesItem::new(180, name="Dots", render=dots_scene),
    @ui.SeriesItem::new(90, name="Bars", render=bars_scene),
  ])
}

///|
fn main {
  let comp = @ui.Composition::new(
    id="HelloMoonBit",
    width=1920,
    height=1080,
    fps=30,
    duration_in_frames=360,
    root,
  ) catch {
    e => abort("invalid composition: \{e}")
  }
  let player = @ui.Player::mount(
    @ui.query_selector("#root"),
    comp,
    autoplay=true,
  )
  ignore(player)
}
