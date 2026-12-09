# Remotion.mbt

A MoonBit port of [Remotion](https://github.com/remotion-dev/remotion), the
framework for making videos programmatically. The JavaScript backend is the
primary target: compositions render to HTML strings anywhere, and play in the
browser through a DOM renderer and a `Player`.

Ported from Remotion `4.0.549`. Remotion's React layer is replaced by a small
React-free component model (`ui`), so the same frame math drives plain
MoonBit functions instead of hooks.

## Packages

| Package | Ports | Highlights |
| --- | --- | --- |
| `bobzhang/remotion/core` | `remotion` (core) | `interpolate` (numbers, CSS transforms, font weights, booleans, tuples), `Easing`, `bezier`, `spring`, `measure_spring`, `interpolate_colors`, `random`, validators, and the frame math of `<Sequence>`, `<Series>`, `<Loop>` and `<Freeze>` |
| `bobzhang/remotion/ui` | React components and `@remotion/player` | `Composition`, `Ctx` (`current_frame()`, `video_config()`), `sequence`, `series`, `loop_`, `freeze`, `absolute_fill`, `img`; `render_to_string`; `DomRenderer` (generic over `HostNode`); on JS, the DOM host and `Player` |
| `bobzhang/remotion/paths` | `@remotion/paths` | `parse_path`, `get_length`, `get_point_at_length`, `get_tangent_at_length`, `evolve_path`, `interpolate_path`, `reverse_path`, `cut_path`, `warp_path`, `get_bounding_box`, … |
| `bobzhang/remotion/shapes` | `@remotion/shapes` (`make*`) | `make_circle`, `make_rect`, `make_star`, `make_polygon`, `make_pie`, `make_heart`, `make_arrow`, … |
| `bobzhang/remotion/noise` | `@remotion/noise` + `simplex-noise` | `noise_2d`, `noise_3d`, `noise_4d` |
| `bobzhang/remotion/animation_utils` | `@remotion/animation-utils` | `make_transform` and transform helpers, `interpolate_styles` |
| `bobzhang/remotion/transitions` | `@remotion/transitions` | `transition_series` (scenes, transitions, overlays), `linear_timing`, `spring_timing`, `transition_progress`; presentations `fade`, `slide`, `wipe`, `flip`, `cube`, `iris`, `clock_wipe`, `push_cut`, `none` |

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

## Demos

Live: **https://bobzhang.github.io/remotion.mbt/** (built from `main` by
`.github/workflows/pages.yml`; run `scripts/build-site.sh` to build it
locally into `_site/`).

- `examples/hello`: a small three-scene video (spring title, noise-driven dots
  in a `loop_`, staggered bar springs).
- `examples/showcase`: a 29-second, six-scene video that uses every package:
  - an emblem that draws itself (`evolve_path`, `get_point_at_length`);
  - shapes from `@remotion/shapes` morphing with `interpolate_path`;
  - a 420-particle simplex-noise flow field;
  - a synthwave scene with a 3D grid floor built with `make_transform`;
  - a dashboard with `make_pie` rings, springing bars and a self-drawing
    spring curve;
  - a warp-speed outro;

  and the scenes are joined with `iris`, `clock_wipe`, `cube`, `wipe` and
  `flip` transitions.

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

The only JavaScript glue is in `ui`: one-line bindings for the DOM and the
browser's clock, and `Math.random` for `random_unseeded`. The renderer
itself is plain MoonBit, generic over a `HostNode` trait that the DOM
implements, so you can render into other trees too.

Not ported: the React reconciler itself, Studio, the renderer/Lambda
pipeline (Chrome + FFmpeg), media tags (`<Video>`, `<Audio>`), fonts, and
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
(see `transitions/LICENSE.cube.md`).
