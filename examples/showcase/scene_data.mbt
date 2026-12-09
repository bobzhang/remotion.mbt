// Scene 5 — an animated dashboard about the port itself: progress rings made
// with `make_pie`, springing bars, and a spring curve that draws itself.

///|
fn panel(
  ctx : @ui.Ctx,
  index : Int32,
  left : Double,
  width : Double,
  children : Array[@ui.Node],
) -> @ui.Node raise {
  let s = ctx.spring(
    delay=8.0 + index.to_double() * 6.0,
    config=@core.SpringConfig::new(damping=14),
  )
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "\{num(left)}px"),
      ("top", "250px"),
      ("width", "\{num(width)}px"),
      ("height", "640px"),
      ("border-radius", "32px"),
      (
        "background", "linear-gradient(160deg, rgba(255,255,255,0.08), rgba(255,255,255,0.02))",
      ),
      ("border", "1px solid rgba(255,255,255,0.12)"),
      ("box-shadow", "0 30px 80px rgba(0,0,0,0.45)"),
      ("transform", "translateY(\{r1(120.0 * (1.0 - s))}px)"),
      ("opacity", num(clamp01(s))),
      ("overflow", "hidden"),
    ],
    children~,
  )
}

///|
fn label(
  text : String,
  x : Double,
  y : Double,
  size : Int32,
  color~ : String = "rgba(255,255,255,0.7)",
  weight~ : Int32 = 500,
  anchor~ : String = "middle",
) -> @ui.Node {
  @ui.h(
    "text",
    attrs=[
      ("x", r1(x)),
      ("y", r1(y)),
      ("fill", color),
      ("text-anchor", anchor),
      ("font-size", size.to_string()),
      ("font-weight", weight.to_string()),
      ("font-family", "system-ui, sans-serif"),
    ],
    children=[@ui.text(text)],
  )
}

///|
fn rings(ctx : @ui.Ctx) -> @ui.Node raise {
  let ease = @core.Easing::bezier(0.65, 0, 0.35, 1)
  let stats : Array[(String, Double, String, Double)] = [
    ("tests passing", 788, "", 1.0),
    ("packages", 10, "", 0.75),
    ("bit-identical", 100, "%", 1.0),
  ]
  let items = []
  for i, stat in stats {
    let (name, value, suffix, target) = stat
    let start = 20.0 + i.to_double() * 10.0
    let p = ctx.interpolate(
      [start, start + 50.0],
      [0, target],
      easing=ease,
      extrapolate=Clamp,
    )
    let cy = 120.0 + i.to_double() * 190.0
    let hue = 150.0 + i.to_double() * 60.0
    let pie = @shapes.make_pie(radius=70, progress=p, close_path=false)
    let arc = @paths.translate_path(pie.path, 110.0 - 70.0, cy - 70.0)
    let shown = @core.js_round(value * p / target)
    items.push(
      @ui.h("circle", attrs=[
        ("cx", "110"),
        ("cy", num(cy)),
        ("r", "70"),
        ("fill", "none"),
        ("stroke", "rgba(255,255,255,0.08)"),
        ("stroke-width", "16"),
      ]),
    )
    if p > 0.0 {
      items.push(stroke_path(arc, neon(hue), 16))
    }
    items.push(
      label(
        num(shown) + suffix,
        230,
        cy + 4.0,
        64,
        color="white",
        weight=800,
        anchor="start",
      ),
    )
    items.push(label(name, 232, cy + 44.0, 26, anchor="start"))
  }
  panel(ctx, 0, 90, 520, [
    @ui.h(
      "svg",
      attrs=[("viewBox", "0 0 520 640"), ("width", "520"), ("height", "640")],
      children=items,
    ),
  ])
}

///|
fn bars(ctx : @ui.Ctx) -> @ui.Node raise {
  let data : Array[(String, Double)] = [
    ("paths", 7718),
    ("core", 6072),
    ("shapes", 3490),
    ("anim", 1889),
    ("ui", 1857),
    ("transitions", 1667),
  ]
  let items = [
    label("lines of MoonBit", 330, 70, 30, color="white", weight=700),
  ]
  for i, row in data {
    let (name, value) = row
    let s = ctx.spring(
      delay=26.0 + i.to_double() * 5.0,
      config=@core.SpringConfig::new(damping=11),
    )
    let h = 400.0 * value / 7718.0 * s.max(0.0)
    let x = 50.0 + i.to_double() * 96.0
    let hue = 200.0 + i.to_double() * 25.0
    items.push(
      @ui.h("rect", attrs=[
        ("x", num(x)),
        ("y", r1(540.0 - h)),
        ("width", "68"),
        ("height", r1(h)),
        ("rx", "12"),
        ("fill", neon(hue, l=0.72, c=0.18)),
      ]),
    )
    items.push(
      label(
        num(@core.js_round(value * clamp01(s))),
        x + 34.0,
        528.0 - h,
        22,
        color="white",
        weight=700,
      ),
    )
    items.push(label(name, x + 34.0, 585, 22))
  }
  panel(ctx, 1, 650, 660, [
    @ui.h(
      "svg",
      attrs=[("viewBox", "0 0 660 640"), ("width", "660"), ("height", "640")],
      children=items,
    ),
  ])
}

///|
let spring_curve_cache : Array[String] = []

///|
fn spring_curve() -> String raise {
  if spring_curve_cache.is_empty() {
    let pts = []
    for i in 0..<=90 {
      let v = @core.spring(
        frame=i.to_double(),
        fps=30,
        config=@core.SpringConfig::new(damping=6),
      )
      pts.push((40.0 + i.to_double() * 4.6, 470.0 - v * 300.0))
    }
    spring_curve_cache.push(polyline_path(pts))
  }
  spring_curve_cache[0]
}

///|
fn curve(ctx : @ui.Ctx) -> @ui.Node raise {
  let d = spring_curve()
  let p = ctx.interpolate([40, 110], [0, 1], extrapolate=Clamp)
  let evo = @paths.evolve_path(p, d)
  let dot = match @paths.get_point_at_length(d, p * path_length(d)) {
    Some(pt) =>
      [
        @ui.h("circle", attrs=[
          ("cx", r1(pt.x)),
          ("cy", r1(pt.y)),
          ("r", "11"),
          ("fill", "white"),
          ("style", "filter: drop-shadow(0 0 12px oklch(0.8 0.2 330))"),
        ]),
      ]
    None => []
  }
  panel(ctx, 2, 1350, 480, [
    @ui.h(
      "svg",
      attrs=[("viewBox", "0 0 500 640"), ("width", "480"), ("height", "640")],
      children=[
        label("spring({ damping: 6 })", 250, 70, 28, color="white", weight=700),
        @ui.h("line", attrs=[
          ("x1", "40"),
          ("x2", "460"),
          ("y1", "170"),
          ("y2", "170"),
          ("stroke", "rgba(255,255,255,0.25)"),
          ("stroke-dasharray", "6 8"),
        ]),
        @ui.h("line", attrs=[
          ("x1", "40"),
          ("x2", "460"),
          ("y1", "470"),
          ("y2", "470"),
          ("stroke", "rgba(255,255,255,0.25)"),
        ]),
        stroke_path(d, neon(330, l=0.75, c=0.22), 5, extra=[
          ("stroke-dasharray", evo.stroke_dasharray),
          ("stroke-dashoffset", num(evo.stroke_dashoffset)),
        ]),
        ..dot,
        label("frame →", 420, 510, 22),
      ],
    ),
  ])
}

///|
fn data_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  @ui.absolute_fill(children=[
    @ui.absolute_fill(style=[
      (
        "background", "radial-gradient(circle at 20% 10%, #1b2550 0%, #070a17 55%), #070a17",
      ),
    ]),
    @ui.h(
      "div",
      style=[("position", "absolute"), ("left", "90px"), ("top", "90px")],
      children=[
        kinetic_text(
          ctx,
          "By the numbers",
          delay=0,
          size=96,
          stagger=1.5,
          glow="rgba(120,160,255,0.5)",
        ),
      ],
    ),
    rings(ctx),
    bars(ctx),
    curve(ctx),
  ])
}
