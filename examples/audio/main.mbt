// Sound: a looping beat with fades, sound effects on cue and a chime, all
// in step with the picture, and mixed into the exported MP4.

///|
const W : Double = 1280.0

///|
/// Frames per beat: 120 BPM at 30 fps.
const BEAT : Double = 15.0

///|
fn num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
/// How hard the last kick still hits: 1 on the beat, fading after.
fn kick(frame : Double) -> Double {
  let since = frame - BEAT * (frame / BEAT).floor()
  @math.exp(-since / 3.5)
}

///|
fn card(
  ctx : @ui.Ctx,
  label : String,
  detail : String,
  index : Int32,
) -> @ui.Node raise {
  let p = ctx.spring(config=@core.SpringConfig::new(damping=12))
  let x = 130.0 + index.to_double() * 265.0
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "\{num(x)}px"),
      ("top", "430px"),
      ("width", "235px"),
      ("padding", "18px 0"),
      ("border-radius", "18px"),
      ("background", "rgba(255,255,255,0.08)"),
      ("border", "1px solid rgba(255,255,255,0.18)"),
      ("text-align", "center"),
      ("transform", "translateY(\{num((1.0 - p) * 50.0)}px) scale(\{num(p)})"),
      ("opacity", num(p.min(1.0))),
    ],
    children=[
      @ui.h(
        "div",
        style=[
          ("font", "600 26px ui-monospace, Menlo, monospace"),
          ("color", "#ffd166"),
        ],
        children=[@ui.text(label)],
      ),
      @ui.h(
        "div",
        style=[
          ("font", "16px system-ui, sans-serif"),
          ("color", "#c9d3ff"),
          ("margin-top", "8px"),
        ],
        children=[@ui.text(detail)],
      ),
    ],
  )
}

///|
fn sound(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let k = kick(f)
  let intro = ctx.interpolate([0, 20], [0, 1], extrapolate=Clamp)
  // The equalizer: bars that jump on the kick and ripple outwards.
  let bars = []
  for i in 0..<32 {
    let d = (i.to_double() - 15.5).abs()
    let wave = 0.5 + 0.5 * @math.sin(f / 4.0 + i.to_double() * 0.7)
    let h = 12.0 + 150.0 * kick(f - d * 0.4) * (1.0 - d / 20.0) + 26.0 * wave
    bars.push(
      @ui.h("div", style=[
        ("width", "22px"),
        ("height", "\{num(h * intro)}px"),
        ("border-radius", "6px"),
        ("background", "linear-gradient(#ff5e8a, #7b6cff)"),
      ]),
    )
  }
  let cards = [
    ("audio()", "plays a file", 30.0),
    ("loop_", "the beat repeats", 45.0),
    ("volume_at", "fades in and out", 60.0),
    ("Sequence", "cues effects", 75.0),
  ]
  let children = [
    // The beat plays all along, looping its two seconds, and fades out.
    @ui.audio(ctx, "assets/beat.wav", loop_=true, volume_at=frame => {
      @core.interpolate(
        frame,
        [0, 10, 190, 240],
        [0, 0.6, 0.6, 0],
        extrapolate=Clamp,
      )
    }),
    @ui.h("div", style=[
      ("position", "absolute"),
      ("left", "\{num(W / 2.0 - 160.0)}px"),
      ("top", "70px"),
      ("width", "320px"),
      ("height", "320px"),
      ("border-radius", "50%"),
      (
        "background", "radial-gradient(circle, rgba(255,94,138,0.9), rgba(123,108,255,0.25) 60%, transparent 70%)",
      ),
      ("transform", "scale(\{num((0.75 + 0.35 * k) * intro)})"),
    ]),
    @ui.h(
      "h1",
      style=[
        ("position", "absolute"),
        ("top", "165px"),
        ("width", "\{num(W)}px"),
        ("margin", "0"),
        ("text-align", "center"),
        ("font", "800 110px system-ui, sans-serif"),
        ("letter-spacing", "-3px"),
        ("color", "white"),
        ("opacity", num(intro)),
      ],
      children=[@ui.text("Sound")],
    ),
    @ui.h(
      "div",
      style=[
        ("position", "absolute"),
        ("left", "0"),
        ("top", "560px"),
        ("width", "\{num(W)}px"),
        ("height", "160px"),
        ("display", "flex"),
        ("gap", "10px"),
        ("justify-content", "center"),
        ("align-items", "flex-end"),
      ],
      children=bars,
    ),
  ]
  for i, c in cards {
    let (label, detail, from) = c
    children.push(
      @ui.sequence(ctx, from~, render=ctx => {
        @ui.fragment([
          @ui.audio(ctx, "assets/pop.wav", volume=0.7),
          card(ctx, label, detail, i),
        ])
      }),
    )
  }
  // The finale: a chime, and the caption it rings in.
  children.push(
    @ui.sequence(ctx, from=180.0, render=ctx => {
      let p = ctx.spring(config=@core.SpringConfig::new(damping=10))
      @ui.fragment([
        @ui.audio(ctx, "assets/chime.wav", volume=0.5),
        @ui.h(
          "div",
          style=[
            ("position", "absolute"),
            ("top", "360px"),
            ("width", "\{num(W)}px"),
            ("text-align", "center"),
            ("font", "600 30px system-ui, sans-serif"),
            ("color", "#ffd166"),
            ("transform", "scale(\{num(p)})"),
          ],
          children=[@ui.text("mixed into the exported MP4")],
        ),
      ])
    }),
  )
  @ui.absolute_fill(
    style=[
      (
        "background", "radial-gradient(ellipse at 50% 30%, #23193d, #0b0b14 70%)",
      ),
    ],
    children~,
  )
}

///|
fn main {
  let composition = @ui.Composition::new(
    id="Sound",
    width=1280,
    height=720,
    fps=30,
    duration_in_frames=240,
    sound,
  ) catch {
    e => abort("invalid composition: \{e}")
  }
  // No autoplay: browsers only play sound after a click.
  let player = @ui.Player::mount(@ui.query_selector("#root"), composition)
  @web_renderer.mount_export_button(
    @ui.query_selector("#export"),
    composition,
    filename="sound.mp4",
    on_start=() => player.pause(),
  )
}
