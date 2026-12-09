// Scene 4 — synthwave. A rising striped sun, noise mountains and a 3D grid
// floor whose transform is built with `@remotion/animation-utils`.

///|
const HORIZON : Double = 660.0

///|
fn mountains(
  f : Double,
  layer : Double,
  height : Double,
  fill : String,
  edge : String,
) -> @ui.Node {
  let pts = []
  let shift = f * (0.6 + layer * 0.6)
  let mut x = -40.0
  while x <= W + 40.0 {
    let n = @noise.noise_2d(
      SeedNum(layer + 3.0),
      (x + shift) * 0.0025,
      layer * 5.0,
    )
    let ridge = 1.0 - (n * 1.4).abs().min(1.0)
    // A valley in the middle keeps the sun visible.
    let side = ((x - W / 2.0) / (W / 2.0)).abs()
    let y = HORIZON - height * (0.25 + 0.75 * ridge) * (0.1 + 0.9 * side * side)
    pts.push((x, y))
    x += 32.0
  }
  let d = polyline_path(pts) +
    " L \{num(W + 40.0)} \{num(HORIZON)} L -40 \{num(HORIZON)} Z"
  @ui.h("path", attrs=[
    ("d", d),
    ("fill", fill),
    ("stroke", edge),
    ("stroke-width", "2.5"),
    ("stroke-linejoin", "round"),
  ])
}

///|
fn synth_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let rise = ctx.spring(
    config=@core.SpringConfig::new(damping=200),
    duration_in_frames=60,
  )
  let sun_r = 280.0
  let sun_cy = 900.0 - 400.0 * rise
  // Stripes slide upward through the lower half of the sun.
  let stripes = []
  for k in 0..<9 {
    let y = sun_cy - 70.0 + k.to_double() * 34.0 - frac(f / 40.0) * 34.0
    let h = 2.0 + (y - sun_cy + 70.0).max(0.0) * 0.07
    stripes.push(
      @ui.h("rect", attrs=[
        ("x", "0"),
        ("y", r1(y)),
        ("width", "1920"),
        ("height", r1(h)),
        ("fill", "black"),
      ]),
    )
  }
  let sun = [
    @ui.h("defs", children=[
      @ui.h(
        "linearGradient",
        attrs=[
          ("id", "sunFill"),
          ("x1", "0"),
          ("y1", "0"),
          ("x2", "0"),
          ("y2", "1"),
        ],
        children=[
          @ui.h("stop", attrs=[("offset", "0"), ("stop-color", "#ffe66d")]),
          @ui.h("stop", attrs=[("offset", "0.55"), ("stop-color", "#ff7b54")]),
          @ui.h("stop", attrs=[("offset", "1"), ("stop-color", "#ff2e88")]),
        ],
      ),
      @ui.h("radialGradient", attrs=[("id", "sunGlow")], children=[
        @ui.h("stop", attrs=[
          ("offset", "0.6"),
          ("stop-color", "rgba(255,80,150,0.7)"),
        ]),
        @ui.h("stop", attrs=[
          ("offset", "1"),
          ("stop-color", "rgba(255,80,150,0)"),
        ]),
      ]),
      @ui.h(
        "mask",
        attrs=[("id", "sunMask")],
        children=[
          @ui.h("rect", attrs=[
            ("x", "0"),
            ("y", "0"),
            ("width", "1920"),
            ("height", "1080"),
            ("fill", "white"),
          ]),
          ..stripes,
        ],
      ),
    ]),
    @ui.h("circle", attrs=[
      ("cx", num(W / 2.0)),
      ("cy", r1(sun_cy)),
      ("r", num(sun_r * 1.5)),
      ("fill", "url(#sunGlow)"),
    ]),
    @ui.h("circle", attrs=[
      ("cx", num(W / 2.0)),
      ("cy", r1(sun_cy)),
      ("r", num(sun_r)),
      ("fill", "url(#sunFill)"),
      ("mask", "url(#sunMask)"),
    ]),
  ]
  // The floor: a CSS grid tilted in 3D, scrolling toward the viewer.
  let floor_transform = @au.make_transform([
    @au.perspective(Num(520)),
    @au.rotate_x(Num(74)),
  ])
  let floor = @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "0"),
      ("right", "0"),
      ("top", "\{num(HORIZON)}px"),
      ("bottom", "0"),
      ("overflow", "hidden"),
      ("background", "linear-gradient(#2a0845, #120326)"),
    ],
    children=[
      @ui.h("div", style=[
        ("position", "absolute"),
        ("left", "-150%"),
        ("width", "400%"),
        ("top", "0"),
        // Short enough to stay in front of the camera (500 * sin 74° < 520):
        // browsers drop 3D layers that reach behind it when drawing the
        // frame as an image for video export.
        ("height", "500px"),
        ("transform-origin", "50% 0%"),
        ("transform", floor_transform),
        (
          "background-image", "linear-gradient(rgba(255,70,200,0.95) 3px, transparent 3px), linear-gradient(90deg, rgba(255,70,200,0.95) 3px, transparent 3px)",
        ),
        ("background-size", "96px 96px"),
        ("background-position", "0 \{r1(frac(f / 12.0) * 96.0)}px"),
      ]),
      @ui.h("div", style=[
        ("position", "absolute"),
        ("inset", "0"),
        ("background", "linear-gradient(#2a0845 0%, rgba(42,8,69,0) 45%)"),
      ]),
    ],
  )
  let title_y = ctx.interpolate(
    [0, 30],
    [-40, 0],
    easing=@core.Easing::out(@core.Easing::exp()),
    extrapolate=Clamp,
  )
  @ui.absolute_fill(children=[
    @ui.absolute_fill(style=[
      (
        "background", "linear-gradient(#090118 0%, #2b0b4d 45%, #8a1f73 62%, #ff4f8b 68%)",
      ),
    ]),
    svg(
      [
        ..starfield(ctx, 110, 7.0, max_y=HORIZON - 200.0),
        ..sun,
        mountains(f, 0.0, 330, "#250a40", "oklch(0.7 0.2 320)"),
        mountains(f, 1.0, 200, "#16052b", "oklch(0.75 0.2 200)"),
      ],
    ),
    floor,
    centered_box(
      150.0 + title_y,
      kinetic_text(
        ctx,
        "MOONBIT × REMOTION",
        delay=18,
        size=128,
        stagger=1.8,
        color="#fff0fb",
        glow="rgba(255,60,190,0.95)",
      ),
    ),
    caption(ctx, "@remotion/animation-utils · \{floor_transform}"),
  ])
}
