// Scene 2 — shape morphing. Shapes from `@remotion/shapes` are blended with
// `interpolate_path`, driven by springs, and leave a chromatic echo trail.

///|
const MX : Double = 960.0

///|
const MY : Double = 470.0

///|
const MORPH_START : Double = 12.0

///|
const MORPH_SEG : Double = 21.0

///|
let morph_names : Array[String] = [
  "make_circle", "make_star", "make_heart", "make_polygon", "make_star", "make_spark",
  "make_circle",
]

///|
let morph_shapes : Array[String] = []

///|
let morph_cache : Map[Int32, String] = Map([])

///|
fn morph_targets() -> Array[String] raise {
  if morph_shapes.is_empty() {
    let shapes = [
      @shapes.make_circle(radius=240),
      @shapes.make_star(
        points=5,
        inner_radius=120,
        outer_radius=285,
        corner_radius=14,
      ),
      @shapes.make_heart(height=480),
      @shapes.make_polygon(points=6, radius=270, corner_radius=40),
      @shapes.make_star(points=12, inner_radius=180, outer_radius=290),
      @shapes.make_spark(width=560, height=560),
      @shapes.make_circle(radius=240),
    ]
    for s in shapes {
      morph_shapes.push(centered(s, MX, MY))
    }
  }
  morph_shapes
}

///|
/// Spring progress of morph segment `k` at frame `g`.
fn morph_progress(g : Double, k : Int32) -> Double raise {
  let dt = g - MORPH_START - k.to_double() * MORPH_SEG
  if dt <= 0.0 {
    0.0
  } else {
    @core.spring(
      frame=dt,
      fps=30,
      config=@core.SpringConfig::new(damping=12, mass=0.6),
    )
  }
}

///|
fn segments() -> Int32 {
  morph_names.length() - 1
}

///|
fn morph_at(g : Double) -> String raise {
  let key = @core.js_round(g * 4.0).to_int()
  match morph_cache.get(key) {
    Some(v) => return v
    None => ()
  }
  let targets = morph_targets()
  let mut k = ((g - MORPH_START) / MORPH_SEG).floor().to_int()
  if k < 0 {
    k = 0
  }
  let result = if k >= segments() {
    targets[segments()]
  } else {
    let p = clamp01(morph_progress(g, k))
    if p <= 0.0 {
      targets[k]
    } else if p >= 1.0 {
      targets[k + 1]
    } else {
      @paths.interpolate_path(p, targets[k], targets[k + 1])
    }
  }
  morph_cache[key] = result
  result
}

///|
fn morph_rotation(g : Double) -> Double raise {
  let mut r = g * 0.4
  for k in 0..<segments() {
    r += 72.0 * morph_progress(g, k)
  }
  r
}

///|
fn morph_scene(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let hue = 280.0 + f * 1.2
  let echoes = []
  for i in 0..<9 {
    let k = 9 - i
    let g = f - k.to_double() * 1.6
    let opacity = 0.55 * (1.0 - k.to_double() / 10.0)
    echoes.push(
      @ui.h(
        "g",
        attrs=[
          (
            "transform",
            "rotate(\{r1(morph_rotation(g))} \{num(MX)} \{num(MY)})",
          ),
        ],
        children=[
          stroke_path(morph_at(g), neon(hue + k.to_double() * 22.0), 3, extra=[
            ("opacity", num(@core.js_round(opacity * 100.0) / 100.0)),
          ]),
        ],
      ),
    )
  }
  // Pulse on every morph: a bit of extra scale while the spring is moving.
  let mut pulse = 0.0
  for k in 0..<segments() {
    let p = morph_progress(f, k)
    pulse += 0.14 * sin(PI * clamp01(p))
  }
  let main = @ui.h(
    "g",
    attrs=[
      (
        "transform",
        "rotate(\{r1(morph_rotation(f))} \{num(MX)} \{num(MY)}) translate(\{num(MX)} \{num(MY)}) scale(\{num(1.0 + pulse)}) translate(\{num(-MX)} \{num(-MY)})",
      ),
    ],
    children=[
      @ui.h("path", attrs=[
        ("d", morph_at(f)),
        ("fill", "url(#morphFill)"),
        ("stroke", "white"),
        ("stroke-width", "4"),
        ("stroke-linejoin", "round"),
        ("style", "filter: drop-shadow(0 0 30px \{neon(hue, l=0.7, c=0.25)})"),
      ]),
    ],
  )
  // A progress ring around the stage, drawn with `make_pie`.
  let ring = @shapes.make_pie(
    radius=390,
    progress=clamp01(f / 150.0),
    close_path=false,
  )
  let ring_d = @paths.translate_path(ring.path, MX - 390.0, MY - 390.0)
  // Labels: which shape function is on stage.
  let current = {
    let mut c = 0
    for k in 0..<segments() {
      if morph_progress(f, k) > 0.5 {
        c = k + 1
      }
    }
    c
  }
  let pills = []
  for i, name in morph_names {
    let active = i == current
    pills.push(
      @ui.h(
        "div",
        style=[
          ("padding", "10px 18px"),
          ("border-radius", "999px"),
          ("font", "500 24px/1 ui-monospace, 'SF Mono', Menlo, monospace"),
          ("color", if active { "#0b0614" } else { "rgba(255,255,255,0.55)" }),
          (
            "background",
            if active {
              neon(hue, l=0.85, c=0.16)
            } else {
              "rgba(255,255,255,0.06)"
            },
          ),
          ("transform", if active { "scale(1.12)" } else { "scale(1)" }),
          ("transition", "none"),
        ],
        children=[@ui.text(name)],
      ),
    )
  }
  @ui.absolute_fill(children=[
    @ui.absolute_fill(style=[
      (
        "background",
        "radial-gradient(circle at 50% 44%, oklch(0.3 0.13 \{r1(hue)}) 0%, oklch(0.12 0.05 \{r1(hue + 40.0)}) 45%, #040309 80%)",
      ),
    ]),
    svg(
      [
        @ui.h("defs", children=[
          @ui.h(
            "linearGradient",
            attrs=[
              ("id", "morphFill"),
              ("x1", "0"),
              ("y1", "0"),
              ("x2", "1"),
              ("y2", "1"),
            ],
            children=[
              @ui.h("stop", attrs=[
                ("offset", "0"),
                ("stop-color", neon(hue, l=0.8, c=0.2)),
              ]),
              @ui.h("stop", attrs=[
                ("offset", "1"),
                ("stop-color", neon(hue + 90.0, l=0.6, c=0.25)),
              ]),
            ],
          ),
        ]),
        stroke_path(ring_d, "rgba(255,255,255,0.25)", 2, extra=[
          ("stroke-dasharray", "2 10"),
        ]),
        ..echoes,
        main,
      ],
    ),
    @ui.h(
      "div",
      style=[
        ("position", "absolute"),
        ("left", "0"),
        ("right", "0"),
        ("bottom", "120px"),
        ("display", "flex"),
        ("gap", "16px"),
        ("justify-content", "center"),
      ],
      children=pills,
    ),
    caption(ctx, "@remotion/shapes + interpolate_path, driven by spring()"),
  ])
}
