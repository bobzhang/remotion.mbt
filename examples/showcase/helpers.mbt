///|
const W : Double = 1920.0

///|
const H : Double = 1080.0

///|
fn num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
fn clamp01(x : Double) -> Double {
  if x < 0.0 {
    0.0
  } else if x > 1.0 {
    1.0
  } else {
    x
  }
}

///|
fn neon(hue : Double, l~ : Double = 0.78, c~ : Double = 0.19) -> String {
  "oklch(\{num(l)} \{num(c)} \{num(hue)})"
}

///|
/// Places a shape so that its bounding box is centered on (cx, cy).
fn centered(
  shape : @shapes.ShapeInfo,
  cx : Double,
  cy : Double,
) -> String raise {
  @paths.translate_path(
    shape.path,
    cx - shape.width / 2.0,
    cy - shape.height / 2.0,
  )
}

///|
fn svg(
  children : Array[@ui.Node],
  style~ : Array[(String, String)] = [],
) -> @ui.Node {
  @ui.h(
    "svg",
    attrs=[("viewBox", "0 0 1920 1080"), ("width", "100%"), ("height", "100%")],
    style=[("position", "absolute"), ("inset", "0"), ..style],
    children~,
  )
}

///|
/// Letters that spring into place one after another.
fn kinetic_text(
  ctx : @ui.Ctx,
  text : String,
  delay~ : Double,
  size~ : Int32,
  color~ : String = "white",
  stagger~ : Double = 2.5,
  glow~ : String = "rgba(255,255,255,0.35)",
) -> @ui.Node raise {
  let letters = []
  let mut i = 0
  for c in text {
    let s = ctx.spring(
      delay=delay + i.to_double() * stagger,
      config=@core.SpringConfig::new(damping=11, mass=0.7),
    )
    let wobble = (@core.random_num(i.to_double() + 0.37) - 0.5) * 120.0
    let ch = if c == ' ' { "\u{a0}" } else { c.to_string() }
    letters.push(
      @ui.h(
        "span",
        style=[
          ("display", "inline-block"),
          (
            "transform",
            "translateY(\{num(90.0 * (1.0 - s))}px) rotate(\{num(wobble * (1.0 - s))}deg) scale(\{num(0.4 + 0.6 * s)})",
          ),
          ("opacity", num(clamp01(s))),
        ],
        children=[@ui.text(ch)],
      ),
    )
    i += 1
  }
  @ui.h(
    "div",
    style=[
      (
        "font",
        "800 \{size}px/1.05 'Inter', 'SF Pro Display', system-ui, sans-serif",
      ),
      ("color", color),
      ("letter-spacing", "-0.02em"),
      ("text-shadow", "0 0 40px \{glow}"),
      ("white-space", "nowrap"),
    ],
    children=letters,
  )
}

///|
fn caption(
  ctx : @ui.Ctx,
  label : String,
  from~ : Double = 20.0,
) -> @ui.Node raise {
  let o = ctx.interpolate([from, from + 20.0], [0, 1], extrapolate=Clamp)
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "72px"),
      ("bottom", "56px"),
      ("font", "500 30px/1.2 ui-monospace, 'SF Mono', Menlo, monospace"),
      ("color", "rgba(255,255,255,0.75)"),
      ("letter-spacing", "0.04em"),
      ("opacity", num(o)),
      ("transform", "translateX(\{num(30.0 * (1.0 - o))}px)"),
    ],
    children=[@ui.text(label)],
  )
}

///|
/// Wraps a scene; the first fades in from black and the last fades out, so
/// the video loops seamlessly.
fn scene(
  ctx : @ui.Ctx,
  duration : Double,
  render : (@ui.Ctx) -> @ui.Node raise,
  fade_in~ : Bool = false,
  fade_out~ : Bool = false,
) -> @ui.Node raise {
  let fade_in = if fade_in {
    ctx.interpolate([0, 15], [0, 1], extrapolate=Clamp)
  } else {
    1.0
  }
  let fade_out = if fade_out {
    ctx.interpolate([duration - 20.0, duration], [1, 0], extrapolate=Clamp)
  } else {
    1.0
  }
  let zoom = 1.0 + 0.04 * (1.0 - fade_in) - 0.03 * (1.0 - fade_out)
  @ui.absolute_fill(
    style=[
      ("opacity", num(@core.js_round(fade_in * fade_out * 1000.0) / 1000.0)),
      ("transform", "scale(\{num(zoom)})"),
      ("overflow", "hidden"),
      ("background", "black"),
    ],
    children=[render(ctx)],
  )
}

///|
const PI : Double = 3.141592653589793

///|
/// Rounds to one decimal: keeps SVG path strings short.
fn r1(x : Double) -> String {
  num(@core.js_round(x * 10.0) / 10.0)
}

///|
fn cos(x : Double) -> Double {
  @math.cos(x)
}

///|
fn sin(x : Double) -> Double {
  @math.sin(x)
}

///|
fn frac(x : Double) -> Double {
  x - x.floor()
}

///|
fn polyline_path(pts : Array[(Double, Double)]) -> String {
  let sb = StringBuilder()
  for i, p in pts {
    sb.write_string(if i == 0 { "M" } else { " L" })
    sb.write_string(r1(p.0))
    sb.write_string(" ")
    sb.write_string(r1(p.1))
  }
  sb.to_string()
}

///|
/// Twinkling background stars, deterministic per seed.
fn starfield(
  ctx : @ui.Ctx,
  n : Int32,
  seed : Double,
  max_y~ : Double = H,
) -> Array[@ui.Node] {
  let f = ctx.current_frame()
  let out = []
  for i in 0..<n {
    let fi = i.to_double()
    let x = @core.random_num(seed + fi * 3.1) * W
    let y = @core.random_num(seed + fi * 7.7 + 0.5) * max_y
    let size = 0.6 + @core.random_num(seed + fi * 1.3 + 0.2) * 1.8
    let tw = @noise.noise_2d(SeedNum(seed), fi * 0.37, f * 0.06)
    out.push(
      @ui.h("circle", attrs=[
        ("cx", r1(x)),
        ("cy", r1(y)),
        ("r", r1(size)),
        ("fill", "white"),
        ("opacity", num(@core.js_round((0.45 + 0.4 * tw) * 100.0) / 100.0)),
      ]),
    )
  }
  out
}

///|
fn stroke_path(
  d : String,
  stroke : String,
  width : Double,
  extra~ : Array[(String, String)] = [],
) -> @ui.Node {
  @ui.h(
    "path",
    attrs=[
      ("d", d),
      ("fill", "none"),
      ("stroke", stroke),
      ("stroke-width", num(width)),
      ("stroke-linecap", "round"),
      ("stroke-linejoin", "round"),
      ..extra,
    ],
  )
}

///|
fn centered_box(top : Double, child : @ui.Node) -> @ui.Node {
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "0"),
      ("right", "0"),
      ("top", "\{num(top)}px"),
      ("display", "flex"),
      ("justify-content", "center"),
    ],
    children=[child],
  )
}
