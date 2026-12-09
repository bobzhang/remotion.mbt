///|
test "resource_urls finds images and CSS urls, skipping local references" {
  let n = @ui.fragment([
    @ui.img("a.png"),
    @ui.img("data:image/png;base64,AAAA"),
    @ui.h("div", style=[
      ("background-image", "url( 'b.svg' ), url(\"c d.png\"), url(#local)"),
      ("mask", "url(a.png) no-repeat"),
    ]),
    @ui.h("svg", children=[
      @ui.h("image", attrs=[("href", "e.jpg")]),
      @ui.h("image", attrs=[("xlink:href", "https://example.com/f.webp")]),
      @ui.h("rect", attrs=[("fill", "url(#gradient)")]),
      @ui.h("use", attrs=[("href", "#shape")]),
    ]),
    @ui.h("iframe", attrs=[("src", "page.html")]),
  ])
  assert_eq(n.resource_urls(), [
    "a.png", "b.svg", "c d.png", "e.jpg", "https://example.com/f.webp",
  ])
}

///|
test "map_resource_urls rewrites only external urls" {
  let n = @ui.h(
    "div",
    style=[("background", "url( 'b.svg' ) center, url(#x)")],
    children=[@ui.img("a.png"), @ui.h("image", attrs=[("href", "#keep")])],
  )
  let mapped = n.map_resource_urls(url => "data:\{url}")
  inspect(
    @ui.render_to_string(mapped),
    content=(
      #|<div style="background: url(&quot;data:b.svg&quot;) center, url(#x)"><img src="data:a.png"/><image href="#keep"></image></div>
    ),
  )
  // Without external urls, nothing changes.
  let plain = @ui.h("p", style=[("fill", "url( #g )")])
  assert_eq(plain.map_resource_urls(_ => "x"), plain)
}

///|
test "unterminated url tokens are left alone" {
  let n = @ui.h("div", style=[("background", "url('a.png")])
  assert_eq(n.resource_urls(), [])
  assert_eq(n.map_resource_urls(_ => "x"), n)
}
