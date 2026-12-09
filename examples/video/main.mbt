// Video clips: one clip (the Sound demo, exported by this library) shown
// three ways, under CSS transforms, clipping and overlays, with its sound.

///|
fn num(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
fn label(text : String, color~ : String = "#ffd166") -> @ui.Node {
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "14px"),
      ("bottom", "12px"),
      ("padding", "4px 10px"),
      ("border-radius", "8px"),
      ("background", "rgba(0,0,0,0.65)"),
      ("font", "600 17px ui-monospace, Menlo, monospace"),
      ("color", color),
    ],
    children=[@ui.text(text)],
  )
}

///|
/// A framed box at (`left`, `top`), springing in after `delay` frames.
fn tile(
  ctx : @ui.Ctx,
  left~ : Double,
  top~ : Double,
  width~ : Double,
  height~ : Double,
  delay~ : Double,
  transform~ : String = "",
  radius~ : String = "18px",
  children : Array[@ui.Node],
) -> @ui.Node raise {
  let p = ctx.spring(config=@core.SpringConfig::new(damping=14), delay~)
  @ui.h(
    "div",
    style=[
      ("position", "absolute"),
      ("left", "\{num(left)}px"),
      ("top", "\{num(top)}px"),
      ("width", "\{num(width)}px"),
      ("height", "\{num(height)}px"),
      ("border-radius", radius),
      ("overflow", "hidden"),
      ("background", "#000"),
      ("box-shadow", "0 24px 60px rgba(0,0,0,0.55)"),
      ("opacity", num(p.min(1.0))),
      ("transform", "translateY(\{num((1.0 - p) * 60.0)}px) \{transform}"),
    ],
    children~,
  )
}

///|
fn clips(ctx : @ui.Ctx) -> @ui.Node raise {
  let f = ctx.current_frame()
  let fill = [("width", "100%"), ("height", "100%"), ("display", "block")]
  let tilt = 6.0 * @math.sin(f / 40.0)
  let ended = ctx.interpolate([240, 255], [0, 1], extrapolate=Clamp)
  @ui.absolute_fill(
    style=[
      (
        "background", "radial-gradient(ellipse at 30% 20%, #1d2a4a, #08080f 70%)",
      ),
    ],
    children=[
      @ui.h(
        "h1",
        style=[
          ("position", "absolute"),
          ("left", "80px"),
          ("top", "36px"),
          ("margin", "0"),
          ("font", "800 64px system-ui, sans-serif"),
          ("color", "white"),
          ("letter-spacing", "-2px"),
        ],
        children=[@ui.text("Video clips")],
      ),
      // The clip with its sound, tilting in 3D. It is 8 s long, so for
      // the last 2 s its final frame stays.
      tile(
        ctx,
        left=80.0,
        top=150.0,
        width=704.0,
        height=396.0,
        delay=0.0,
        transform="perspective(1400px) rotateY(\{num(tilt)}deg)",
        [
          @ui.video(ctx, "assets/clip.mp4", volume=0.9, style=fill),
          label("video()"),
          @ui.h(
            "div",
            style=[
              ("position", "absolute"),
              ("right", "14px"),
              ("top", "12px"),
              ("padding", "4px 10px"),
              ("border-radius", "8px"),
              ("background", "#ff5e8a"),
              ("font", "600 17px system-ui, sans-serif"),
              ("color", "white"),
              ("opacity", num(ended)),
            ],
            children=[@ui.text("ended: last frame stays")],
          ),
        ],
      ),
      // Twice as fast, looping, muted.
      tile(ctx, left=840.0, top=150.0, width=360.0, height=203.0, delay=10.0, [
        @ui.video(
          ctx,
          "assets/clip.mp4",
          playback_rate=2.0,
          loop_=true,
          muted=true,
          style=fill,
        ),
        label("playback_rate=2 · loop_"),
      ]),
      // From 4 s in, cropped into a circle.
      tile(
        ctx,
        left=930.0,
        top=385.0,
        width=180.0,
        height=180.0,
        delay=20.0,
        radius="50%",
        [
          @ui.video(
            ctx,
            "assets/clip.mp4",
            trim_before=120.0,
            muted=true,
            style=[..fill, ("object-fit", "cover")],
          ),
        ],
      ),
      @ui.h(
        "div",
        style=[
          ("position", "absolute"),
          ("left", "840px"),
          ("top", "585px"),
          ("width", "360px"),
          ("text-align", "center"),
          ("font", "600 17px ui-monospace, Menlo, monospace"),
          ("color", "#8fd8ff"),
        ],
        children=[@ui.text("trim_before=120 · object-fit: cover")],
      ),
      @ui.h(
        "p",
        style=[
          ("position", "absolute"),
          ("left", "80px"),
          ("top", "575px"),
          ("width", "704px"),
          ("margin", "0"),
          ("font", "18px system-ui, sans-serif"),
          ("color", "#c9d3ff"),
        ],
        children=[
          @ui.text(
            "The clip is the Sound demo, exported by this library. Exporting draws each clip's frame into the video and mixes in its sound.",
          ),
        ],
      ),
    ],
  )
}

///|
fn main {
  let composition = @ui.Composition::new(
    id="Video",
    width=1280,
    height=720,
    fps=30,
    duration_in_frames=300,
    clips,
  ) catch {
    e => abort("invalid composition: \{e}")
  }
  // No autoplay: browsers only play sound after a click.
  let player = @ui.Player::mount(@ui.query_selector("#root"), composition)
  @web_renderer.mount_export_button(
    @ui.query_selector("#export"),
    composition,
    filename="video.mp4",
    on_start=() => player.pause(),
  )
}
