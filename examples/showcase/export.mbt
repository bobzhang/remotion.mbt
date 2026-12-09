// The "Export MP4" button: renders the composition to a video in the page.

///|
priv enum ExportState {
  Rendering(@web_renderer.RenderProgress)
  Done(url~ : String, bytes~ : Int32, seconds~ : Double)
  Failed(String)
}

///|
fn export_view(state : ExportState) -> @ui.Node {
  match state {
    Rendering(p) =>
      @ui.fragment([
        @ui.h("progress", attrs=[
          ("max", "1"),
          ("value", p.progress.to_string()),
        ]),
        @ui.text(
          " Rendering frame \{p.rendered_frames} of \{p.total_frames}, encoded \{p.encoded_frames}",
        ),
      ])
    Done(url~, bytes~, seconds~) => {
      let mb = r1(bytes.to_double() / 1.0e6)
      @ui.fragment([
        @ui.text("Rendered in \{r1(seconds)} s, \{mb} MB. "),
        @ui.h("a", attrs=[("href", url), ("download", "showcase.mp4")], children=[
          @ui.text("Download showcase.mp4"),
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
      ])
    }
    Failed(message) =>
      @ui.h("span", style=[("color", "#ff6b6b")], children=[
        @ui.text("Export failed: \{message}"),
      ])
  }
}

///|
/// Wires `#export-mp4` to render `composition` and show the result in
/// `#export-status`.
fn setup_export(composition : @ui.Composition, player : @ui.Player) -> Unit {
  let button = @ui.query_selector("#export-mp4")
  let status = @ui.DomRenderer::new(@ui.query_selector("#export-status"))
  let show = (state : ExportState) => status.render(export_view(state))
  let busy = Ref(false)
  button.on("click", () => {
    if busy.val {
      return
    }
    busy.val = true
    @ui.HostNode::set_attribute(button, "disabled", "")
    // Rendering does not need the player, and it competes for the CPU.
    player.pause()
    let started = @async.now()
    @js_async.Promise::from_async(() => {
      let state = try {
        let video = @web_renderer.render_media_on_web(composition, on_progress=p => {
          show(Rendering(p))
        })
        Done(
          url=@web_renderer.object_url(video, mime="video/mp4"),
          bytes=video.length(),
          seconds=(@async.now() - started).to_double() / 1000.0,
        )
      } catch {
        e => Failed("\{e}")
      }
      show(state)
      busy.val = false
      @ui.HostNode::remove_attribute(button, "disabled")
    })
    |> ignore
  })
}
