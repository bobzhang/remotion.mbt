// Tests the reconciler against an in-memory host tree, on every backend.

///|
/// A node of the in-memory host.
struct Fake {
  tag : String // "#text", "#placeholder" or an element tag
  ns : String
  mut text : String
  attrs : Map[String, String]
  children : Array[Fake]
}

///|
fn Fake::make(tag : String, ns~ : String = "", text~ : String = "") -> Fake {
  { tag, ns, text, attrs: Map([]), children: [], }
}

///|
fn index_of(children : Array[Fake], child : Fake) -> Int32 {
  match children.search_by(c => physical_equal(c, child)) {
    Some(i) => i
    None => abort("not a child")
  }
}

///|
impl @ui.HostNode for Fake with fn create_element(ns~, tag~) {
  Fake::make(tag, ns~)
}

///|
impl @ui.HostNode for Fake with fn create_text(s) {
  Fake::make("#text", text=s)
}

///|
impl @ui.HostNode for Fake with fn create_placeholder() {
  Fake::make("#placeholder")
}

///|
impl @ui.HostNode for Fake with fn set_attribute(self, k, v) {
  self.attrs[k] = v
}

///|
impl @ui.HostNode for Fake with fn remove_attribute(self, k) {
  self.attrs.remove(k)
}

///|
impl @ui.HostNode for Fake with fn set_text(self, s) {
  self.text = s
}

///|
impl @ui.HostNode for Fake with fn append_child(self, child) {
  self.children.push(child)
}

///|
impl @ui.HostNode for Fake with fn replace_child(self, new~, old~) {
  self.children[index_of(self.children, old)] = new
}

///|
impl @ui.HostNode for Fake with fn remove_child(self, child) {
  self.children.remove(index_of(self.children, child)) |> ignore
}

///|
impl @ui.HostNode for Fake with fn child_at(self, i) {
  self.children[i]
}

///|
impl @ui.HostNode for Fake with fn child_count(self) {
  self.children.length()
}

///|
/// Serializes a host tree, e.g. `div[class=a]{"hi",<>}`.
fn Fake::dump(self : Fake) -> String {
  match self.tag {
    "#text" => self.text.escape()
    "#placeholder" => "<>"
    tag => {
      let attrs = self.attrs.iter().map(kv => "\{kv.0}=\{kv.1}").collect()
      let attrs = if attrs.is_empty() { "" } else { "[\{attrs.join(";")}]" }
      let children = self.children.map(c => c.dump()).join(",")
      "\{tag}\{attrs}{\{children}}"
    }
  }
}

///|
test "renders elements, text, styles and placeholders" {
  let root = Fake::make("root")
  let renderer = @ui.DomRenderer::new(root)
  renderer.render(
    @ui.fragment([
      @ui.h("div", attrs=[("class", "a")], style=[("fontSize", "12px")], children=[
        @ui.text("hi"),
      ]),
      Empty,
    ]),
  )
  inspect(
    root.dump(),
    content=(
      #|root{div[class=a;style=font-size: 12px]{"hi"},<>}
    ),
  )
}

///|
test "patching reuses nodes and only changes what differs" {
  let root = Fake::make("root")
  let renderer = @ui.DomRenderer::new(root)
  let view = (label : String, color : String) => {
    @ui.h("p", style=[("color", color)], children=[@ui.text(label)])
  }
  renderer.render(view("one", "red"))
  let p = root.children[0]
  let t = p.children[0]
  renderer.render(view("two", "blue"))
  assert_true(physical_equal(root.children[0], p))
  assert_true(physical_equal(p.children[0], t))
  inspect(
    root.dump(),
    content=(
      #|root{p[style=color: blue]{"two"}}
    ),
  )
  renderer.render(@ui.h("p", children=[@ui.text("two")]))
  inspect(
    root.dump(),
    content=(
      #|root{p{"two"}}
    ),
  )
}

///|
test "an appearing sequence does not shift its siblings onto other nodes" {
  let root = Fake::make("root")
  let renderer = @ui.DomRenderer::new(root)
  let a = @ui.h("a")
  let b = @ui.h("b")
  renderer.render(@ui.fragment([a, Empty, b]))
  let b_node = root.children[2]
  renderer.render(@ui.fragment([a, @ui.h("i"), b]))
  assert_true(physical_equal(root.children[2], b_node))
  inspect(root.dump(), content="root{a{},i{},b{}}")
  renderer.render(@ui.fragment([a, Empty, b]))
  assert_true(physical_equal(root.children[2], b_node))
  inspect(root.dump(), content="root{a{},<>,b{}}")
}

///|
test "svg namespace reaches descendants but not foreignObject content" {
  let root = Fake::make("root")
  let renderer = @ui.DomRenderer::new(root)
  renderer.render(
    @ui.h("svg", children=[
      @ui.h("circle"),
      @ui.h("foreignObject", children=[@ui.h("div")]),
    ]),
  )
  let svg = root.children[0]
  assert_eq(svg.ns, @ui.SVG_NS)
  assert_eq(svg.children[0].ns, @ui.SVG_NS)
  assert_eq(svg.children[1].ns, @ui.SVG_NS)
  assert_eq(svg.children[1].children[0].ns, @ui.XHTML_NS)
}

///|
test "replaces nodes whose kind changes and drops extra children" {
  let root = Fake::make("root")
  root.children.push(Fake::make("old"))
  let renderer = @ui.DomRenderer::new(root)
  assert_eq(root.children.length(), 0)
  renderer.render(@ui.fragment([@ui.h("a"), @ui.h("b"), @ui.text("c")]))
  renderer.render(@ui.fragment([@ui.text("x"), @ui.h("b")]))
  inspect(root.dump(), content="root{\"x\",b{}}")
}

///|
test "render_to_svg declares namespaces for XML" {
  let node = @ui.h("div", style=[("color", "red")], children=[
    @ui.h("svg", attrs=[("viewBox", "0 0 10 10")], children=[
      @ui.h("circle", attrs=[("r", "5")]),
      @ui.h("foreignObject", children=[@ui.h("p", children=[@ui.text("a<b")])]),
    ]),
    @ui.h("br"),
    @ui.h("span"),
  ])
  inspect(
    @ui.render_to_svg(node, width=10, height=20),
    content=(
      #|<svg xmlns="http://www.w3.org/2000/svg" width="10" height="20" viewBox="0 0 10 20"><foreignObject x="0" y="0" width="10" height="20"><div xmlns="http://www.w3.org/1999/xhtml" style="color: red"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><circle r="5"/><foreignObject><p xmlns="http://www.w3.org/1999/xhtml">a&lt;b</p></foreignObject></svg><br/><span/></div></foreignObject></svg>
    ),
  )
  // HTML output is unchanged: no namespaces, explicit end tags.
  inspect(
    @ui.render_to_string(@ui.h("div", children=[@ui.h("svg"), @ui.h("br")])),
    content="<div><svg></svg><br/></div>",
  )
}

///|
test "render_to_svg embeds a style sheet" {
  inspect(
    @ui.render_to_svg(@ui.text("x"), width=1, height=1, css="a>b{}"),
    content=(
      #|<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1" viewBox="0 0 1 1"><defs><style>a&gt;b{}</style></defs><foreignObject x="0" y="0" width="1" height="1">x</foreignObject></svg>
    ),
  )
}
