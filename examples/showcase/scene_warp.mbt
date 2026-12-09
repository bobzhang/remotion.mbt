// Scene 6 — hyperspace and outro. Stars streak outward as the speed ramps
// up, a white flash, then the install command types itself out.

///|
const WARP_STARS : Int32 = 300

///|
/// Distance travelled by frame `f`: the integral of a speed curve that
/// accelerates until the flash and then settles to a slow drift.
fn warp_distance(f : Double) -> Double {
  let mut d = 0.0
  let mut t = 0.0
  while t < f {
    let speed = if t < 72.0 {
      0.003 + 0.06 * @math.pow(t / 72.0, 4.0)
    } else {
      0.003 + 0.06 * @math.exp(-(t - 72.0) / 6.0)
    }
    d += speed
    t += 1.0
  }
  d
}

///|
fn project(z : Double) -> Double {
  60.0 / (1.04 - z)
}

///|
fn warp_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let d = warp_distance(f)
  let streak = (d - warp_distance(f - 2.5)).max(0.002)
  let cx = W / 2.0
  let cy = H / 2.0
  let lines = []
  for i in 0..<WARP_STARS {
    let fi = i.to_double()
    let angle = @core.random_num(fi + 0.5) * PI * 2.0
    let z = frac(@core.random_num(fi * 3.3 + 0.1) + d)
    let z0 = z - streak
    if z0 < 0.0 {
      continue
    }
    let ra = project(z0)
    let rb = project(z)
    let hue = 200.0 + @core.random_num(fi * 9.1) * 120.0
    lines.push(
      stroke_path(
        "M\{r1(cx + cos(angle) * ra)} \{r1(cy + sin(angle) * ra)} L\{r1(cx + cos(angle) * rb)} \{r1(cy + sin(angle) * rb)}",
        neon(hue, l=0.9, c=0.12),
        0.8 + 2.6 * z,
        extra=[
          ("opacity", num(@core.js_round(clamp01(z * 1.5) * 100.0) / 100.0)),
        ],
      ),
    )
  }
  let flash = ctx.interpolate([62, 74, 92], [0, 1, 0], extrapolate=Clamp)
  let logo = ctx.spring(
    delay=76,
    config=@core.SpringConfig::new(damping=10, mass=0.8),
  )
  let command = "moon add bobzhang/remotion"
  let typed = ctx
    .interpolate(
      [108, 140],
      [0, command.length().to_double()],
      extrapolate=Clamp,
    )
    .floor()
    .to_int()
  let cursor = if (f / 8.0).floor().to_int() % 2 == 0 {
    "▋"
  } else {
    "\u{a0}"
  }
  let after = ctx.interpolate([74, 90], [0, 1], extrapolate=Clamp)
  @ui.absolute_fill(children=[
    @ui.absolute_fill(style=[
      ("background", "radial-gradient(circle, #0b0d24 0%, #000 70%)"),
    ]),
    svg(lines),
    @ui.absolute_fill(style=[("opacity", num(after))], children=[
      svg([
        @ui.h(
          "g",
          attrs=[
            (
              "transform",
              "translate(\{num(EX)} 330) scale(\{num(0.62 * logo)}) translate(\{num(-EX)} \{num(-EY)})",
            ),
            ("style", "filter: drop-shadow(0 0 18px oklch(0.75 0.2 250))"),
          ],
          children=[
            @ui.h("path", attrs=[
              ("d", emblem_strokes()[2].0),
              ("fill", neon(80, l=0.9, c=0.16)),
            ]),
            stroke_path(emblem_strokes()[0].0, neon(220), 5),
            @ui.h("path", attrs=[
              ("d", emblem_strokes()[3].0),
              ("fill", "white"),
            ]),
          ],
        ),
      ]),
      centered_box(
        560,
        kinetic_text(
          ctx,
          "bobzhang/remotion",
          delay=82,
          size=120,
          stagger=1.6,
          glow="oklch(0.7 0.2 260 / 0.9)",
        ),
      ),
      centered_box(
        730,
        @ui.h(
          "div",
          style=[
            ("font", "500 46px/1 ui-monospace, 'SF Mono', Menlo, monospace"),
            ("color", "#d8f7ff"),
            ("background", "rgba(255,255,255,0.06)"),
            ("border", "1px solid rgba(255,255,255,0.18)"),
            ("border-radius", "18px"),
            ("padding", "26px 40px"),
            ("min-width", "860px"),
            (
              "opacity",
              num(ctx.interpolate([100, 110], [0, 1], extrapolate=Clamp)),
            ),
          ],
          children=[
            @ui.h("span", style=[("color", "oklch(0.8 0.2 150)")], children=[
              @ui.text("$ "),
            ]),
            @ui.text(command[:typed].to_owned()),
            @ui.h("span", style=[("color", "oklch(0.8 0.15 220)")], children=[
              @ui.text(cursor),
            ]),
          ],
        ),
      ),
      centered_box(
        880,
        @ui.h(
          "div",
          style=[
            ("font", "400 34px/1 system-ui, sans-serif"),
            ("color", "rgba(255,255,255,0.6)"),
            ("letter-spacing", "0.08em"),
            (
              "opacity",
              num(ctx.interpolate([140, 155], [0, 1], extrapolate=Clamp)),
            ),
          ],
          children=[@ui.text("github.com/bobzhang/remotion.mbt")],
        ),
      ),
    ]),
    @ui.absolute_fill(style=[("background", "white"), ("opacity", num(flash))]),
  ])
}
