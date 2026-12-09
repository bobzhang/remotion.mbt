// Scene 3 — a flow field. Hundreds of particles advect through a simplex
// noise field. Every trail is recomputed from scratch for each frame, so any
// frame can be rendered (or seeked to) in isolation.

///|
let flow_noise : (Double, Double, Double) -> Double = {
  let counter = Ref(0)
  @noise.create_noise_3d(() => {
    counter.val += 1
    @core.random_num(4242.0 + counter.val.to_double())
  })
}

///|
const PARTICLES : Int32 = 420

///|
const LIFE : Double = 72.0

///|
const TRAIL : Int32 = 16

///|
fn flow_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let fade = ctx.interpolate([0, 25], [0, 1], extrapolate=Clamp)
  let lines = []
  for i in 0..<PARTICLES {
    let fi = i.to_double()
    let offset = (@core.random_num(fi + 0.11) * LIFE).floor()
    let t = f + offset
    let cycle = (t / LIFE).floor()
    let age = (t - cycle * LIFE).floor().to_int()
    let mut x = @core.random_num(fi * 7.919 + cycle * 13.1 + 0.3) * (W + 200.0) -
      100.0
    let mut y = @core.random_num(fi * 10.47 + cycle * 17.3 + 0.7) * (H + 200.0) -
      100.0
    let pts = []
    for s in 0..<=age {
      let time = (f - age.to_double() + s.to_double()) * 0.004
      let angle = flow_noise(x * 0.0014, y * 0.0014, time) * PI * 2.2
      x += cos(angle) * 6.5
      y += sin(angle) * 6.5
      if s > age - TRAIL {
        pts.push((x, y))
      }
    }
    if pts.length() < 2 {
      continue
    }
    let a = age.to_double()
    let life_fade = clamp01(a / 12.0) * clamp01((LIFE - a) / 12.0)
    let hue = 170.0 + 150.0 * clamp01(x / W) + 30.0 * sin(f * 0.03)
    lines.push(
      stroke_path(polyline_path(pts), neon(hue, l=0.8, c=0.2), 2.6, extra=[
        ("opacity", num(@core.js_round(life_fade * fade * 100.0) / 100.0)),
      ]),
    )
  }
  @ui.absolute_fill(children=[
    @ui.absolute_fill(style=[
      (
        "background", "radial-gradient(ellipse at 50% 50%, #0d1024 0%, #030308 75%)",
      ),
    ]),
    svg(lines, style=[("filter", "drop-shadow(0 0 6px rgba(120,200,255,0.5))")]),
    @ui.absolute_fill(
      style=[
        ("display", "flex"),
        ("align-items", "center"),
        ("justify-content", "center"),
        ("mix-blend-mode", "difference"),
      ],
      children=[
        kinetic_text(
          ctx,
          "flow",
          delay=20,
          size=340,
          stagger=4,
          glow="transparent",
        ),
      ],
    ),
    caption(
      ctx,
      "@remotion/noise · \{PARTICLES} particles · each frame is a pure function",
    ),
  ])
}
