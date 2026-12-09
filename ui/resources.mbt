// Finding and rewriting the external resources a node tree refers to, so
// that a frame can be made self-contained (see `@web_renderer`).

///|
/// Whether `url` names something outside the frame: not a reference to an
/// element of the same document (`#id`) and not inline data.
fn is_external(url : String) -> Bool {
  url != "" && !url.has_prefix("#") && !url.has_prefix("data:")
}

///|
/// Rewrites the external URLs in the `url(...)` tokens of CSS text. A
/// rewritten URL is written quoted; everything else is kept as written.
fn map_css_urls(css : String, f : (String) -> String) -> String {
  let sb = StringBuilder()
  let mut rest = css[:]
  while rest.find("url(") is Some(start) {
    let open = start + 4
    let inner = rest[open:]
    // The token's contents, up to the closing parenthesis.
    let (url, len) = match inner.trim_start(chars=" \t") {
      ['"' | '\'' as quote, .. tail] as quoted =>
        match tail.find(quote.to_string()) {
          Some(end) => {
            let after_quote = inner.length() - quoted.length() + end + 2
            let trailing = inner[after_quote:].trim_start(chars=" \t")
            (tail[:end].to_owned(), inner.length() - trailing.length())
          }
          None => break
        }
      _ =>
        match inner.find(")") {
          Some(end) => (inner[:end].trim().to_owned(), end)
          None => break
        }
    }
    sb.write_view(rest[:open])
    if is_external(url) {
      sb.write_string("\"\{f(url)}\"")
    } else {
      sb.write_view(inner[:len])
    }
    rest = inner[len:]
  }
  sb.write_view(rest)
  sb.to_string()
}

///|
/// The attributes of `tag` that load a resource.
fn url_attribute(tag : String, name : String) -> Bool {
  match (tag, name) {
    ("img", "src") => true
    ("image" | "feImage", "href" | "xlink:href") => true
    _ => false
  }
}

///|
fn visit_urls(node : Node, f : (String) -> String) -> Node {
  match node {
    Text(_) | Empty => node
    Fragment(children) => Fragment(children.map(c => visit_urls(c, f)))
    Element(e) =>
      Element({
        tag: e.tag,
        attrs: e.attrs.map(a => {
          if url_attribute(e.tag, a.0) && is_external(a.1) {
            (a.0, f(a.1))
          } else {
            a
          }
        }),
        style: e.style.map(d => (d.0, map_css_urls(d.1, f))),
        children: e.children.map(c => visit_urls(c, f)),
      })
  }
}

///|
/// The external resources the tree loads: image sources (`<img src>`,
/// SVG `<image href>`) and `url(...)` values in styles, each once, in
/// document order. References to elements (`url(#gradient)`) and `data:`
/// URLs are left out.
///
/// ```mbt check
/// test {
///   let n = @ui.h("div", style=[("background", "url(bg.png) repeat")], children=[
///     @ui.img("logo.svg"),
///     @ui.h("svg", children=[@ui.h("rect", attrs=[("fill", "url(#g)")])]),
///   ])
///   assert_eq(n.resource_urls(), ["bg.png", "logo.svg"])
/// }
/// ```
pub fn Node::resource_urls(self : Node) -> Array[String] {
  let urls = []
  visit_urls(self, url => {
    if !urls.contains(url) {
      urls.push(url)
    }
    url
  })
  |> ignore
  urls
}

///|
/// Rewrites every URL that `resource_urls` reports with `f`, for example to
/// replace it with inline `data:` URL.
pub fn Node::map_resource_urls(self : Node, f : (String) -> String) -> Node {
  visit_urls(self, f)
}
