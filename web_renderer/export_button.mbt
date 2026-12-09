// A ready-made "Export MP4" button with progress and a preview of the result.

///|
priv enum ExportState {
  Idle
  Rendering(RenderProgress)
  Done(url~ : String, bytes~ : Int32, seconds~ : Double)
  Failed(String)
}

///|
fn round1(x : Double) -> String {
  ((x * 10.0).round() / 10.0).to_string()
}

///|
fn export_view(state : ExportState, filename : String) -> @ui.Node {
  let busy = state is Rendering(_)
  let button = @ui.h(
    "button",
    attrs=[("type", "button"), ..if busy { [("disabled", "")] } else { [] }],
    children=[@ui.text("Export MP4")],
  )
  let note = @ui.h("span", style=[("margin-left", "8px"), ("opacity", "0.7")], children=[
    @ui.text(
      "renders every frame in this tab with WebCodecs; nothing is uploaded",
    ),
  ])
  let status = match state {
    Idle => []
    Rendering(p) =>
      [
        @ui.h("progress", attrs=[
          ("max", "1"),
          ("value", p.progress.to_string()),
        ]),
        @ui.text(
          " Rendering frame \{p.rendered_frames} of \{p.total_frames}, encoded \{p.encoded_frames}",
        ),
      ]
    Done(url~, bytes~, seconds~) =>
      [
        @ui.text(
          "Rendered in \{round1(seconds)} s, \{round1(bytes.to_double() / 1.0e6)} MB. ",
        ),
        @ui.h("a", attrs=[("href", url), ("download", filename)], children=[
          @ui.text("Download \{filename}"),
        ]),
        @ui.h(
          "video",
          attrs=[
            ("src", url),
            ("controls", ""),
            ("muted", ""),
            ("playsinline", ""),
          ],
          style=[("display", "block"), ("width", "100%"), ("margin-top", "8px")],
        ),
      ]
    Failed(message) =>
      [
        @ui.h("span", style=[("color", "#ff6b6b")], children=[
          @ui.text("Export failed: \{message}"),
        ]),
      ]
  }
  @ui.fragment([
    button,
    note,
    @ui.h("div", style=[("margin-top", "8px")], children=status),
  ])
}

///|
/// Adds an "Export MP4" button to `container` that renders `composition`
/// with `render_media_on_web`, shows progress, then shows the video with a
/// link to download it as `filename`. `on_start` runs before rendering,
/// e.g. to pause a `Player`.
pub fn mount_export_button(
  container : @ui.DomNode,
  composition : @ui.Composition,
  filename~ : String = "video.mp4",
  on_start~ : () -> Unit = () => (),
) -> Unit {
  let panel = @ui.DomRenderer::new(container)
  let state = Ref(Idle)
  let show = (next : ExportState) => {
    state.val = next
    panel.render(export_view(next, filename))
  }
  show(Idle)
  let button = @ui.HostNode::child_at(container, 0)
  button.on("click", () => {
    if state.val is Rendering(_) {
      return
    }
    on_start()
    let started = @async.now()
    show(
      Rendering({
        rendered_frames: 0,
        encoded_frames: 0,
        total_frames: 0,
        progress: 0,
      }),
    )
    @js_async.Promise::from_async(() => {
      let result = try {
        let video = render_media_on_web(composition, on_progress=p => {
          show(Rendering(p))
        })
        Done(
          url=object_url(video, mime="video/mp4"),
          bytes=video.length(),
          seconds=(@async.now() - started).to_double() / 1000.0,
        )
      } catch {
        e => Failed("\{e}")
      }
      show(result)
    })
    |> ignore
  })
}
