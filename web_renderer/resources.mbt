// Making frames self-contained: an SVG image cannot load anything, so the
// images a frame uses are fetched once and inlined as `data:` URLs, and the
// fonts registered with `@fonts.load_font` are embedded as `@font-face`.

///|
/// The MIME type to use for a fetched file: the server's, without
/// parameters, or else one guessed from the file extension. Images need the
/// right type to display (an SVG served as `text/plain` would not).
fn mime_for(url : String, content_type : String) -> String {
  let declared = match content_type.find(";") {
    Some(i) => content_type[:i].trim().to_owned()
    None => content_type.trim().to_owned()
  }
  if declared != "" && declared != "application/octet-stream" {
    return declared
  }
  let path = match url.find_by(c => c == '?' || c == '#') {
    Some(i) => url[:i]
    None => url[:]
  }
  let ext = match path.rev_find(".") {
    Some(i) => path[i + 1:].to_lower()
    None => ""
  }
  match ext {
    "svg" => "image/svg+xml"
    "png" => "image/png"
    "jpg" | "jpeg" => "image/jpeg"
    "gif" => "image/gif"
    "webp" => "image/webp"
    "avif" => "image/avif"
    _ => "application/octet-stream"
  }
}

///|
fn data_url(data : Bytes, mime : String) -> String {
  "data:\{mime};base64,\{@base64.encode(data)}"
}

///|
/// Inlines the external resources of frames, fetching each URL once.
priv struct Inliner {
  cache : Map[String, String]
}

///|
fn Inliner::Inliner() -> Inliner {
  { cache: Map([]), }
}

///|
/// Fetches `url`, explaining a failure as not being able to load it
/// `purpose`.
async fn fetch_or_raise(url : String, purpose : String) -> Response {
  fetch_resource(url).wait() catch {
    e => {
      let error = "\{e}"
      // How Chrome, Firefox and Safari report a blocked or failed request.
      let network = ["Failed to fetch", "NetworkError", "Load failed"].iter()
      let hint = if network.any(m => error.contains(m)) {
        " Files from other sites can only be embedded if they allow it with CORS."
      } else {
        ""
      }
      raise RenderError(
        "Could not load \"\{url}\" \{purpose} (\{error}).\{hint}",
      )
    }
  }
}

///|
async fn Inliner::inline(self : Inliner, node : @ui.Node) -> @ui.Node {
  for url in node.resource_urls() {
    if self.cache.contains(url) {
      continue
    }
    let response = fetch_or_raise(url, "to embed it in the video")
    self.cache[url] = data_url(
      response.data(),
      mime_for(url, response.content_type()),
    )
  }
  node.map_resource_urls(url => self.cache.get(url).unwrap_or(url))
}

///|
/// Renders frame `frame` as a self-contained SVG image.
async fn frame_svg(
  node : @ui.Node,
  cfg : @core.VideoConfig,
  inliner : Inliner,
  css : String,
) -> String {
  @ui.render_to_svg(
    inliner.inline(node),
    width=cfg.width,
    height=cfg.height,
    css~,
  )
}
