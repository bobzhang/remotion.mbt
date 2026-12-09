# My video

A video written in [MoonBit](https://www.moonbitlang.com) with
[remotion.mbt](https://github.com/bobzhang/remotion.mbt), a port of
[Remotion](https://www.remotion.dev). It plays in the browser and exports
to MP4 right in the page.

## Run it

```bash
moon build --target js
python3 -m http.server 8000
```

Open http://localhost:8000. Any static file server works instead of
Python's; opening `index.html` as a file does not, because the page loads
its script and files over HTTP.

While you edit, keep this running in another terminal and reload the page
after each change:

```bash
moon build --target js --watch
```

## How a video is made

A video is a function from a frame number to elements, like a web page
that is redrawn for every frame. `main/main.mbt` has three parts:

- **Scenes** such as `title_scene(ctx)` return elements (`@ui.h("div", ...)`)
  whose styles depend on the frame. `ctx` knows the frame:
  - `ctx.current_frame()`: the frame number, counted from the start of
    the scene;
  - `ctx.interpolate([10, 30], [0, 1], extrapolate=Clamp)`: maps frames 10
    to 30 to 0 to 1 (for fades and movement);
  - `ctx.spring(config=...)`: goes from 0 to 1 like a spring, for things
    that pop in.
- **The timeline** puts scenes one after another.
  `@transitions.transition_series` joins them with transitions (`slide`,
  `fade`, `wipe`, `flip`, `cube`, `iris`, `clock_wipe`, …).
  `@ui.sequence(ctx, from=30, render=...)` shows something from frame 30
  on, and `@ui.series` plays scenes back to back without transitions.
- **`main`** sets the size, frame rate and length (`Composition::new`),
  mounts the player, and adds the export button.

The [Remotion docs](https://www.remotion.dev/docs) explain the same ideas
in React; the MoonBit names are the same in snake_case.

## Images, sound and video

Put files in `public/` and refer to them as `public/name.ext`:

```moonbit
@ui.img("public/logo.png", style=[("width", "200px")])
@ui.audio(ctx, "public/music.mp3", volume=0.8, loop_=true)
@ui.video(ctx, "public/clip.mp4", style=[("width", "100%")])
```

Browsers only play sound after a click, so press play to hear it. For web
fonts, call `@fonts.load_font(family=..., url=...)` before mounting the
player (in an `async fn main`) so that the export includes them; add
`"bobzhang/remotion/fonts"` to `main/moon.pkg` to use it.

## Export

The **Export MP4** button renders every frame in the page with the
browser's video encoder (WebCodecs) and offers the file for download;
nothing is uploaded. It needs a Chromium-based browser (Chrome, Edge,
Arc, …). To export from your own code, call
`@web_renderer.render_media_on_web(composition)`.

## Share it

The page is static files. Build an optimized copy with
`moon build --target js --release`, change the script in `index.html` to
`_build/js/release/build/main/main.js`, and upload `index.html`, that
script and `public/` to any static host (GitHub Pages, Netlify, …).

More: the [remotion.mbt README](https://github.com/bobzhang/remotion.mbt)
lists every package and its limits, and its
[demos](https://bobzhang.github.io/remotion.mbt/) have source code in
`examples/`.
