// Images and web fonts: everything here is embedded when exporting.

///|
const W : Double = 1280.0

///|
fn num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
fn at(
  left : Double,
  top : Double,
  style~ : Array[(String, String)] = [],
  children : Array[@ui.Node],
) -> @ui.Node {
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "\{num(left)}px"),
      ("top", "\{num(top)}px"),
      ..style,
    ],
    children~,
  )
}

///|
fn caption(text : String) -> @ui.Node {
  @ui.h(
    "div",
    style=[
      ("font", "18px 'Space Mono', monospace"),
      ("color", "#8fd8ff"),
      ("margin-top", "14px"),
      ("text-align", "center"),
    ],
    children=[@ui.text(text)],
  )
}

///|
fn media(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let pop = (delay : Double) => {
    ctx.spring(config=@core.SpringConfig::new(damping=13), delay~)
  }
  let title = pop(0)
  let fade = ctx.interpolate([0, 15], [0, 1], extrapolate=Clamp)
  // An <img> of an SVG file, spinning in.
  let badge = pop(12)
  let badge_node = at(170, 250, style=[("width", "260px")], [
    @ui.img("assets/badge.svg", style=[
      ("width", "260px"),
      ("height", "260px"),
      ("display", "block"),
      (
        "transform",
        "scale(\{num(badge)}) rotate(\{num((1.0 - badge) * -120.0 + 6.0 * @math.sin(f / 12.0))}deg)",
      ),
    ]),
    caption("<img> · SVG"),
  ])
  // An <img> of a PNG file, slowly zooming.
  let photo = pop(20)
  let photo_node = at(
    600,
    258,
    style=[
      ("opacity", num(photo)),
      ("transform", "translateY(\{num((1.0 - photo) * 60.0)}px)"),
    ],
    [
      @ui.h(
        "div",
        style=[
          ("width", "440px"),
          ("height", "256px"),
          ("border-radius", "24px"),
          ("overflow", "hidden"),
          ("box-shadow", "0 20px 60px rgba(0,0,0,0.5)"),
        ],
        children=[
          @ui.img("assets/landscape.png", style=[
            ("width", "100%"),
            ("height", "100%"),
            ("display", "block"),
            ("transform", "scale(\{num(1.0 + f / 600.0)})"),
          ]),
        ],
      ),
      caption("<img> · PNG"),
    ],
  )
  // SVG <image> elements, bouncing in turn.
  let images = []
  for i in 0..<5 {
    let p = pop(30.0 + i.to_double() * 5.0)
    let y = 10.0 + 30.0 * (1.0 - p) - 8.0 * @math.sin(f / 8.0 + i.to_double())
    images.push(
      @ui.h("image", attrs=[
        ("href", "assets/badge.svg"),
        ("x", num(i.to_double() * 90.0)),
        ("y", num(y)),
        ("width", "70"),
        ("height", "70"),
        ("opacity", num(p.max(0.0).min(1.0))),
      ]),
    )
  }
  let strip = at(425, 578, [
    @ui.h(
      "svg",
      attrs=[("width", "430"), ("height", "100"), ("viewBox", "0 0 430 100")],
      children=images,
    ),
    caption("SVG <image> · CSS background-image tiles"),
  ])
  @ui.absolute_fill(
    style=[
      ("background-color", "#121a33"),
      ("background-image", "url(assets/tile.svg)"),
      ("background-size", "80px 80px"),
      ("background-position", "\{num(f * 0.8)}px \{num(f * 0.5)}px"),
    ],
    children=[
      @ui.h(
        "h1",
        style=[
          ("position", "absolute"),
          ("top", "40px"),
          ("width", "\{num(W)}px"),
          ("margin", "0"),
          ("text-align", "center"),
          ("font", "96px Pacifico, cursive"),
          ("color", "white"),
          ("text-shadow", "0 6px 30px rgba(143,216,255,0.6)"),
          ("transform", "translateY(\{num((1.0 - title) * -80.0)}px)"),
          ("opacity", num(fade)),
        ],
        children=[@ui.text("Images & Fonts")],
      ),
      @ui.h(
        "p",
        style=[
          ("position", "absolute"),
          ("top", "200px"),
          ("width", "\{num(W)}px"),
          ("margin", "0"),
          ("text-align", "center"),
          ("font", "22px 'Space Mono', monospace"),
          ("color", "#c9d3ff"),
          ("opacity", num(fade)),
        ],
        children=[
          @ui.text("@fonts.load_font · embedded in every exported frame"),
        ],
      ),
      badge_node,
      photo_node,
      strip,
    ],
  )
}

///|
/// Web fonts from the Fontsource CDN. If one cannot be loaded, the page
/// falls back to a system font.
async fn load_fonts() -> Unit {
  let base = "https://cdn.jsdelivr.net/fontsource/fonts"
  for
    font in [
      ("Pacifico", "\{base}/pacifico@latest/latin-400-normal.woff2"),
      ("Space Mono", "\{base}/space-mono@latest/latin-400-normal.woff2"),
    ] {
    @fonts.load_font(family=font.0, url=font.1) catch {
      e => println("Could not load the font \{font.0}: \{e}")
    }
  }
}

///|
async fn main {
  load_fonts()
  let composition = @ui.Composition::new(
    id="Media",
    width=1280,
    height=720,
    fps=30,
    duration_in_frames=150,
    media,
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
    filename="media.mp4",
    on_start=() => player.pause(),
  )
}
