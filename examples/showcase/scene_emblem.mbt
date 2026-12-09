// Scene 1 — a self-drawing emblem. Every stroke is revealed with
// `evolve_path`, and a glowing comet rides the drawing head using
// `get_point_at_length`.

///|
const EX : Double = 960.0

///|
const EY : Double = 430.0

///|
let path_cache : Map[String, String] = Map([])

///|
let length_cache : Map[String, Double] = Map([])

///|
fn memo_path(key : String, f : () -> String raise) -> String raise {
  match path_cache.get(key) {
    Some(v) => v
    None => {
      let v = f()
      path_cache[key] = v
      v
    }
  }
}

///|
fn path_length(d : String) -> Double raise {
  match length_cache.get(d) {
    Some(v) => v
    None => {
      let v = @paths.get_length(d)
      length_cache[d] = v
      v
    }
  }
}

///|
/// A crescent made of two circular arcs: the outer circle (r1, centered at
/// cx, cy) minus a second circle (r2) offset by (dx, dy).
fn crescent_path(
  cx : Double,
  cy : Double,
  ra : Double,
  dx : Double,
  dy : Double,
  rb : Double,
) -> String {
  let d = (dx * dx + dy * dy).sqrt()
  let a = (ra * ra - rb * rb + d * d) / (2.0 * d)
  let h = (ra * ra - a * a).sqrt()
  let px = cx + a * dx / d
  let py = cy + a * dy / d
  let x1 = px - h * dy / d
  let y1 = py + h * dx / d
  let x2 = px + h * dy / d
  let y2 = py - h * dx / d
  "M \{r1(x1)} \{r1(y1)} A \{r1(ra)} \{r1(ra)} 0 1 1 \{r1(x2)} \{r1(y2)} A \{r1(rb)} \{r1(rb)} 0 1 0 \{r1(x1)} \{r1(y1)} Z"
}

///|
fn emblem_strokes() -> Array[(String, Double, String)] raise {
  [
    (
      memo_path("ring", () => centered(@shapes.make_circle(radius=255), EX, EY)),
      0.0,
      neon(220),
    ),
    (
      memo_path("ring2", () => centered(@shapes.make_circle(radius=228), EX, EY)),
      8.0,
      neon(260, l=0.7),
    ),
    (
      memo_path("moon", () => {
        crescent_path(EX - 10.0, EY + 10.0, 165, 62, -52, 146)
      }),
      16.0,
      neon(85, l=0.9, c=0.17),
    ),
    (
      memo_path("star", () => {
        centered(
          @shapes.make_star(
            points=4,
            inner_radius=13,
            outer_radius=52,
            edge_roundness=0.2,
          ),
          EX + 118.0,
          EY - 112.0,
        )
      }),
      34.0,
      neon(85, l=0.95, c=0.12),
    ),
    (
      memo_path("star2", () => {
        centered(
          @shapes.make_star(points=4, inner_radius=6, outer_radius=24),
          EX + 60.0,
          EY - 40.0,
        )
      }),
      40.0,
      neon(85, l=0.95, c=0.12),
    ),
  ]
}

///|
fn orbit_path() -> String raise {
  memo_path("orbit", () => centered(@shapes.make_ellipse(rx=420, ry=92), EX, EY))
}

///|
fn aurora(ctx : @ui.Ctx, base : String, hues : Array[Double]) -> @ui.Node {
  let f = ctx.absolute_frame()
  let layers = []
  for i, hue in hues {
    let fi = i.to_double()
    let x = 50.0 +
      45.0 * @noise.noise_2d(SeedStr("aurora-x"), f * 0.004, fi * 3.0)
    let y = 50.0 +
      40.0 * @noise.noise_2d(SeedStr("aurora-y"), f * 0.004, fi * 3.0 + 9.0)
    layers.push(
      "radial-gradient(900px 620px at \{r1(x)}% \{r1(y)}%, oklch(0.42 0.2 \{num(hue)} / 0.55), transparent 70%)",
    )
  }
  layers.push(base)
  @ui.absolute_fill(style=[("background", layers.join(", "))])
}

///|
fn emblem_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let draw = []
  let comets = []
  let ease = @core.Easing::in_out(@core.Easing::cubic())
  for item in emblem_strokes() {
    let (d, delay, color) = item
    let p = ctx.interpolate(
      [delay, delay + 38.0],
      [0, 1],
      easing=ease,
      extrapolate=Clamp,
    )
    let evo = @paths.evolve_path(p, d)
    draw.push(
      stroke_path(d, color, 4, extra=[
        ("stroke-dasharray", evo.stroke_dasharray),
        ("stroke-dashoffset", num(evo.stroke_dashoffset)),
      ]),
    )
    if p > 0.0 && p < 1.0 {
      match @paths.get_point_at_length(d, p * path_length(d)) {
        Some(pt) =>
          comets.push(
            @ui.h("circle", attrs=[
              ("cx", r1(pt.x)),
              ("cy", r1(pt.y)),
              ("r", "9"),
              ("fill", "white"),
              (
                "style",
                "filter: drop-shadow(0 0 14px \{color}) drop-shadow(0 0 4px white)",
              ),
            ]),
          )
        None => ()
      }
    }
  }
  // Fill the crescent once its outline is complete.
  let fill = ctx.interpolate([50, 75], [0, 1], extrapolate=Clamp)
  let moon = emblem_strokes()[2].0
  // The orbit draws itself, then a planet keeps circling along it.
  let orbit = orbit_path()
  let op = ctx.interpolate([44, 80], [0, 1], easing=ease, extrapolate=Clamp)
  let oevo = @paths.evolve_path(op, orbit)
  let planet = if op >= 1.0 {
    let len = path_length(orbit)
    match @paths.get_point_at_length(orbit, frac((f - 80.0) / 75.0) * len) {
      Some(pt) =>
        [
          @ui.h("circle", attrs=[
            ("cx", r1(pt.x)),
            ("cy", r1(pt.y)),
            ("r", "13"),
            ("fill", neon(330, l=0.8, c=0.22)),
            ("style", "filter: drop-shadow(0 0 16px oklch(0.75 0.25 330))"),
          ]),
        ]
      None => []
    }
  } else {
    []
  }
  let intro = ctx.spring(config=@core.SpringConfig::new(damping=18, mass=1.2))
  let emblem = @ui.h(
    "g",
    attrs=[
      (
        "transform",
        "rotate(\{r1(-30.0 * (1.0 - intro))} \{num(EX)} \{num(EY)}) translate(\{num(EX)} \{num(EY)}) scale(\{num(0.8 + 0.2 * intro)}) translate(\{num(-EX)} \{num(-EY)})",
      ),
      ("style", "filter: drop-shadow(0 0 10px oklch(0.7 0.2 250 / 0.9))"),
    ],
    children=[
      @ui.h("defs", children=[
        @ui.h(
          "linearGradient",
          attrs=[
            ("id", "moonFill"),
            ("x1", "0"),
            ("y1", "1"),
            ("x2", "1"),
            ("y2", "0"),
          ],
          children=[
            @ui.h("stop", attrs=[
              ("offset", "0"),
              ("stop-color", neon(60, l=0.92, c=0.17)),
            ]),
            @ui.h("stop", attrs=[
              ("offset", "1"),
              ("stop-color", neon(20, l=0.75, c=0.2)),
            ]),
          ],
        ),
      ]),
      @ui.h("path", attrs=[
        ("d", moon),
        ("fill", "url(#moonFill)"),
        ("opacity", num(fill)),
      ]),
      @ui.h(
        "g",
        attrs=[("transform", "rotate(-16 \{num(EX)} \{num(EY)})")],
        children=[
          stroke_path(orbit, neon(330, l=0.7, c=0.2), 3, extra=[
            ("stroke-dasharray", oevo.stroke_dasharray),
            ("stroke-dashoffset", num(oevo.stroke_dashoffset)),
            ("opacity", "0.85"),
          ]),
          ..planet,
        ],
      ),
      ..draw,
      ..comets,
    ],
  )
  @ui.absolute_fill(children=[
    aurora(ctx, "#03040c", [250, 300, 190]),
    svg([..starfield(ctx, 160, 1.0), emblem]),
    centered_box(
      760,
      kinetic_text(
        ctx,
        "remotion.mbt",
        delay=58,
        size=150,
        glow="oklch(0.7 0.2 260 / 0.8)",
      ),
    ),
    centered_box(
      935,
      @ui.h(
        "div",
        style=[
          ("font", "400 40px/1 system-ui, sans-serif"),
          ("color", "rgba(220,225,255,0.8)"),
          ("letter-spacing", "0.3em"),
          ("text-transform", "uppercase"),
          (
            "opacity",
            num(ctx.interpolate([85, 105], [0, 1], extrapolate=Clamp)),
          ),
        ],
        children=[@ui.text("Remotion, ported to MoonBit")],
      ),
    ),
  ])
}
