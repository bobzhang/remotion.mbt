# Remotion.mbt

A MoonBit port of [Remotion](https://github.com/remotion-dev/remotion), the
framework for making videos programmatically. The JavaScript backend is the
primary target: compositions render to HTML strings anywhere, play in the
browser through a DOM renderer and a `Player`, and export to MP4 in the
browser.

Ported from Remotion `4.0.549`. Remotion's React layer is replaced by a small
React-free component model (`ui`), so the same frame math drives plain
MoonBit functions instead of hooks.

## Getting started

Create a project from the starter template, build it and open it:

```bash
moon update
moon new my-video --template bobzhang/remotion.mbt --subdir template
cd my-video
moon build --target js
python3 -m http.server 8000
```

Then open http://localhost:8000: a two-scene video with a player and an
**Export MP4** button. Its README (`template/README.md` here) explains how
the video is put together and where to go from there.

## Packages

| Package | Ports | Highlights |
| --- | --- | --- |
| `bobzhang/remotion/core` | `remotion` (core) | `interpolate` (numbers, CSS transforms, font weights, booleans, tuples), `Easing`, `bezier`, `spring`, `measure_spring`, `interpolate_colors`, `random`, validators, and the frame math of `<Sequence>`, `<Series>`, `<Loop>` and `<Freeze>` |
| `bobzhang/remotion/ui` | React components and `@remotion/player` | `Composition`, `Ctx` (`current_frame()`, `video_config()`), `sequence`, `series`, `loop_`, `freeze`, `absolute_fill`, `img`, `audio`, `video`; `calculate_asset_positions`; `render_to_string`, `render_to_svg`; `DomRenderer` (generic over `HostNode`); on JS, the DOM host and `Player` |
| `bobzhang/remotion/paths` | `@remotion/paths` | `parse_path`, `get_length`, `get_point_at_length`, `get_tangent_at_length`, `evolve_path`, `interpolate_path`, `reverse_path`, `cut_path`, `warp_path`, `get_bounding_box`, … |
| `bobzhang/remotion/shapes` | `@remotion/shapes` (`make*`) | `make_circle`, `make_rect`, `make_star`, `make_polygon`, `make_pie`, `make_heart`, `make_arrow`, … |
| `bobzhang/remotion/noise` | `@remotion/noise` + `simplex-noise` | `noise_2d`, `noise_3d`, `noise_4d` |
| `bobzhang/remotion/animation_utils` | `@remotion/animation-utils` | `make_transform` and transform helpers, `interpolate_styles` |
| `bobzhang/remotion/transitions` | `@remotion/transitions` | `transition_series` (scenes, transitions, overlays), `linear_timing`, `spring_timing`, `transition_progress`; presentations `fade`, `slide`, `wipe`, `flip`, `cube`, `iris`, `clock_wipe`, `push_cut`, `none` |
| `bobzhang/remotion/web_renderer` | `@remotion/web-renderer` (reimplemented, JS only) | `render_media_on_web` (H.264 MP4 via WebCodecs), `render_still_on_web` (PNG), `mount_export_button`, `download`, `object_url` |
| `bobzhang/remotion/fonts` | `@remotion/fonts` | `load_font` (JS), `get_font_format`, and the registry of loaded fonts that exports embed |
| `bobzhang/remotion/mp4` | (new) | `mux_h264`: a small MP4 muxer (H.264 video, optional AAC audio), used by `web_renderer` |

## Animating values

```moonbit
let frame = 15.0
// Fade in over the first 30 frames, clamped afterwards.
let opacity = @core.interpolate(frame, [0, 30], [0, 1], extrapolate_right=Clamp)
// A physics-based spring at 30 fps.
let scale = @core.spring(frame~, fps=30, config=@core.SpringConfig::new(damping=12))
// Colors and CSS transform strings.
let bg = @core.interpolate_colors(frame, [0, 30], ["red", "#00f"]) // "rgba(128, 0, 128, 1)"
let offset = @core.interpolate_string(frame, [0, 30], ["0px 0px", "100px 50px"]) // "50px 25px"
```

Errors that Remotion throws are raised as `@core.RemotionError`
(`TypeError` / `RangeError` / `Error`) with the original messages.

## Compositions and sequences

A component is a function from a `Ctx` to a `Node`. `Ctx::current_frame()`
plays the role of `useCurrentFrame()`, and `sequence` / `series` / `loop_` /
`freeze` shift the clock for their children exactly like the React
components do.

```moonbit
fn title(ctx : @ui.Ctx) -> @ui.Node raise {
  let opacity = ctx.interpolate([0, 20], [0, 1], extrapolate=Clamp)
  @ui.absolute_fill(
    style=[("background", "white"), ("opacity", opacity.to_string())],
    children=[@ui.h("h1", children=[@ui.text("Hello")])],
  )
}

fn root(ctx : @ui.Ctx) -> @ui.Node raise {
  @ui.series(ctx, [
    @ui.SeriesItem::new(60, render=title),
    @ui.SeriesItem::new(60, offset=-10, render=ctx => {
      @ui.sequence(ctx, from=5, render=title)
    }),
  ])
}

let comp = @ui.Composition::new(
  id="Hello", width=1920, height=1080, fps=30, duration_in_frames=120, root,
)
// Server-side: an HTML string for any frame.
let html = comp.render_still(42)
// Browser (JS backend): an interactive player.
let player = @ui.Player::mount(@ui.query_selector("#root"), comp, autoplay=true)
```

Inline render closures that call raising functions should be written as
arrow functions (`ctx => ...`), which infer `raise`; `let`-bound closures need
an explicit `fn(ctx) raise { ... }`.

## Transitions

```moonbit nocheck
fn video(ctx : @ui.Ctx) -> @ui.Node raise {
  @transitions.transition_series(ctx, [
    @transitions.sequence(60, render=intro),
    @transitions.transition(
      timing=@transitions.linear_timing(duration_in_frames=20),
      presentation=@transitions.cube(direction=FromRight),
    ),
    @transitions.sequence(90, render=outro),
  ])
}
```

The two scenes overlap for the 20 frames of the transition, so the video
lasts 60 + 90 - 20 = 130 frames. Inside a scene,
`@transitions.transition_progress(ctx)` tells how far it is through its
entering and exiting transitions. Write your own presentation with
`TransitionPresentation::new`.

## Exporting video

`@web_renderer.render_media_on_web` renders a composition to an H.264 MP4
inside the browser tab: nothing is uploaded and no server is involved. It
is an `async` function (MoonBit's async runtime runs on JavaScript
promises), so call it from async code, or from an event handler through
`@js_async.Promise::from_async`:

```moonbit nocheck
async fn export(composition : @ui.Composition) -> Unit {
  let video = @web_renderer.render_media_on_web(composition, on_progress=p => {
    println("frame \{p.rendered_frames} of \{p.total_frames}")
  })
  @web_renderer.download(video, filename="video.mp4", mime="video/mp4")
}

fn on_click(composition : @ui.Composition) -> Unit {
  @js_async.Promise::from_async(() => export(composition)) |> ignore
}
```

Options: `frame_range`, `scale`, `video_bitrate`,
`keyframe_interval_in_seconds`, `muted` and `audio_bitrate`. `render_still_on_web` returns one frame as a
PNG, and `mount_export_button` adds a ready-made "Export MP4" button with
progress and a preview.

Each frame is serialized to an SVG image (`@ui.render_to_svg`, with the
HTML inside a `<foreignObject>`), drawn onto a canvas, encoded with
WebCodecs, and muxed by the `mp4` package. On an M-series Mac the showcase's
820 frames at 1080p take about 8 seconds. Because frames are drawn as
images:

- it needs a browser that can encode H.264 with WebCodecs (tested in
  Chromium);
- images are fetched once and embedded in every frame: `<img src>`, SVG
  `<image href>` and `url(...)` in styles. Images from other sites must
  allow it with CORS, and a missing image stops the export with an error;
- web fonts are embedded if they were loaded with `@fonts.load_font` (see
  below); fonts from the page's own style sheets are not, and fall back;
- clips made by `@ui.video` show the right frame of the file (see below),
  but plain `<video>` and `<canvas>` elements and iframes are missing;
- `backface-visibility` is ignored, and a 3D-transformed layer that reaches
  behind the camera is dropped. The `flip` and `cube` transitions hide
  turned-away scenes explicitly, so they export correctly;
- the audio is mixed as described below.

### Audio

`@ui.audio` plays a sound file from where it appears in the timeline, like
Remotion's `<Audio>`:

```moonbit nocheck
fn scene(ctx : @ui.Ctx) -> @ui.Node raise {
  @ui.fragment([
    // Loops for as long as the scene lasts, fading in over 15 frames.
    @ui.audio(ctx, "music.mp3", loop_=true, volume_at=f => (f / 15.0).min(1.0)),
    // A sound effect 2 seconds in.
    @ui.sequence(ctx, from=60.0, render=ctx => @ui.audio(ctx, "whoosh.wav")),
  ])
}
```

Its options are `volume` or `volume_at` (a function of the frame),
`playback_rate`, `trim_before` / `trim_after` (in frames), `loop_` and
`muted`; sequences shift, cut and speed it up like any other content. The
`Player` plays these elements in step with the picture (browsers only play
sound after a click, so a page with sound should not autoplay).

When exporting, each frame reports which audio plays, from where and how
loud. `calculate_asset_positions` (ported from Remotion's renderer) joins
those reports into segments, and `render_media_on_web` fetches and decodes
the files, mixes them at 48 kHz in MoonBit, encodes AAC with WebCodecs and
adds it to the MP4, skipping the encoder's delay with an edit list so the
sound stays in step. Differences from Remotion: a speed change also changes
the pitch, volumes above 1 are capped at 1 in the `Player`, and a browser
that cannot encode AAC with WebCodecs can only export with `muted=true`.

### Video clips

`@ui.video` shows a video file, like Remotion's `<Video>` and
`<OffthreadVideo>`. It takes the same options as `audio`, where `muted`
silences the clip but keeps the picture, plus `style` and `attrs` for the
`<video>` element:

```moonbit nocheck
@ui.video(ctx, "intro.mp4", trim_before=30.0, style=[("width", "100%")])
```

The `Player` keeps the clips in step with the timeline, also while paused
or seeking. A clip that does not loop keeps showing its last frame after it
ends.

When exporting, each clip is swapped for an image of the frame the file
shows at that moment: a hidden video element seeks there and the frame is
embedded as a JPEG. So CSS transforms, clipping, `object-fit` and
overlays apply to clips as to anything else, and their sound is mixed like
`audio`. Seeking makes this slower than exporting other content: the demo
with three clips renders about 20 frames a second (and much slower in a
background tab). Files from other sites need CORS.

### Fonts

`@fonts.load_font` (from `@remotion/fonts`) loads a font file, makes it
available to the page, and registers it so that exported frames embed it:

```moonbit nocheck
async fn main {
  @fonts.load_font(
    family="Pacifico",
    url="https://cdn.jsdelivr.net/fontsource/fonts/pacifico@latest/latin-400-normal.woff2",
  )
  // ... then mount the player and export as usual.
}
```

The format is guessed from the file extension (`get_font_format`), and the
other parameters are `@font-face` descriptors (`weight`, `style`,
`unicode_range`, …). On any backend, `register_font_face` and
`registered_font_css` give `@font-face` rules for `@ui.render_to_svg`.

## Demos

Live: **https://bobzhang.github.io/remotion.mbt/** (built from `main` by
`.github/workflows/pages.yml`; run `scripts/build-site.sh` to build it
locally into `_site/`).

- `examples/video`: one clip shown three ways (tilted in 3D with its
  sound, double speed and looping, trimmed and cropped into a circle).
- `examples/audio`: a looping beat with fades, sound effects on cue and a
  chime, mixed into the export.
- `examples/media`: two web fonts, SVG and PNG images, SVG `<image>`
  elements and a tiled CSS background, all of which survive exporting.
- `examples/hello`: a small three-scene video (spring title, noise-driven dots
  in a `loop_`, staggered bar springs).
- `examples/showcase`: a 27-second, six-scene video that uses every package:
  - an emblem that draws itself (`evolve_path`, `get_point_at_length`);
  - shapes from `@remotion/shapes` morphing with `interpolate_path`;
  - a 420-particle simplex-noise flow field;
  - a synthwave scene with a 3D grid floor built with `make_transform`;
  - a dashboard with `make_pie` rings, springing bars and a self-drawing
    spring curve;
  - a warp-speed outro;

  and the scenes are joined with `iris`, `clock_wipe`, `cube`, `wipe` and
  `flip` transitions. Its "Export MP4" button renders the whole video in
  the page.

```bash
moon build --target js
python3 -m http.server 8765
# open http://localhost:8765/examples/showcase/index.html
```

## Fidelity

The unit tests of the original packages were ported with their exact expected
values (interpolate, easing, bezier, spring, measureSpring, random,
interpolateColors, sequences/series/freeze, noise, paths, shapes,
animation-utils, transitions), and `paths`/`shapes` additionally compare hundreds of
outputs generated by running the TypeScript sources. JavaScript number
semantics (`Math.round`, `ToInt32`, `parseFloat`, `Number()`, `toFixed`,
`String(number)`) are implemented in MoonBit, and checked against the
JavaScript engine, so results match bit for bit on every backend; the pure
packages also pass on `wasm-gc`.

The JavaScript glue is small and kept to bindings: in `ui`, the DOM, the
browser's clock, `<audio>` syncing and `Math.random` for `random_unseeded`;
in `fonts` and `web_renderer`, `fetch`, `FontFace`, canvas and WebCodecs. The renderer
itself is plain MoonBit, generic over a `HostNode` trait that the DOM
implements, so you can render into other trees too.

Not ported: the React reconciler itself, Studio, the renderer/Lambda
pipeline (Chrome + FFmpeg; `web_renderer` covers rendering in the
browser), pitch-preserving speed
changes and `toneFrequency`,
`@remotion/google-fonts`, and
the transitions that need the experimental HTML-in-canvas API (WebGL shaders
such as `crosswarp`, `dissolve`, `ripple`, `film_burn`, `zoom_in_out`,
`swap`, `book_flip`, `blur_slide`) as well as transition motion blur.

## License

This is a derivative of Remotion. Code ported from `remotion` core,
`@remotion/noise` and `@remotion/transitions` is under the [Remotion License](LICENSE.md) (free for
individuals, small companies and non-profits; a company license is required
otherwise — see the file). `paths`, `shapes` and `animation_utils` are ports of
MIT-licensed packages, and `noise/simplex.mbt` ports the MIT `simplex-noise`;
each directory carries its license. The `cube` transition is MIT as well
(see `transitions/LICENSE.cube.md`), and so is `fonts`, a port of the MIT
`@remotion/fonts` (see `fonts/LICENSE.md`). `mp4` and `web_renderer` are new code
rather than ports, and like the rest of the repository are covered by
[LICENSE.md](LICENSE.md).
