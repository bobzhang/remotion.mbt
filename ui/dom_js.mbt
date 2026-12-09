///|
/// A JavaScript DOM node.
#external
pub type DomNode

///|
extern "js" fn js_document_create_element(tag : String) -> DomNode =
  #|(t) => document.createElement(t)

///|
extern "js" fn js_create_element_ns(ns : String, tag : String) -> DomNode =
  #|(ns, t) => document.createElementNS(ns, t)

///|
extern "js" fn js_create_comment() -> DomNode =
  #|() => document.createComment('')

///|
extern "js" fn js_create_text(s : String) -> DomNode =
  #|(s) => document.createTextNode(s)

///|
extern "js" fn js_set_attribute(el : DomNode, k : String, v : String) -> Unit =
  #|(el, k, v) => el.setAttribute(k, v)

///|
extern "js" fn js_remove_attribute(el : DomNode, k : String) -> Unit =
  #|(el, k) => el.removeAttribute(k)

///|
extern "js" fn js_style_set(el : DomNode, k : String, v : String) -> Unit =
  #|(el, k, v) => el.style.setProperty(k, v)

///|
extern "js" fn js_style_remove(el : DomNode, k : String) -> Unit =
  #|(el, k) => el.style.removeProperty(k)

///|
extern "js" fn js_append_child(p : DomNode, c : DomNode) -> Unit =
  #|(p, c) => p.appendChild(c)

///|
extern "js" fn js_replace_child(p : DomNode, n : DomNode, o : DomNode) -> Unit =
  #|(p, n, o) => p.replaceChild(n, o)

///|
extern "js" fn js_remove_child(p : DomNode, c : DomNode) -> Unit =
  #|(p, c) => p.removeChild(c)

///|
extern "js" fn js_child_at(p : DomNode, i : Int32) -> DomNode =
  #|(p, i) => p.childNodes[i]

///|
extern "js" fn js_child_count(p : DomNode) -> Int32 =
  #|(p) => p.childNodes.length

///|
extern "js" fn js_set_node_value(n : DomNode, s : String) -> Unit =
  #|(n, s) => { n.nodeValue = s }

///|
extern "js" fn js_clear(n : DomNode) -> Unit =
  #|(n) => { n.textContent = '' }

///|
extern "js" fn js_query_selector(sel : String) -> DomNode =
  #|(s) => { const el = document.querySelector(s); if (!el) throw new Error('No element matches ' + s); return el; }

///|
/// `document.querySelector(selector)`; throws in JS if nothing matches.
pub fn query_selector(selector : String) -> DomNode {
  js_query_selector(selector)
}

///|
let svg_ns : String = "http://www.w3.org/2000/svg"

///|
/// Flattens fragments. `Empty` keeps its slot (as a DOM comment) so that a
/// sequence mounting or unmounting never shifts its siblings onto other DOM
/// nodes, mirroring React's positional reconciliation.
fn flatten_into(node : Node, out : Array[Node]) -> Unit {
  match node {
    Fragment(cs) =>
      for c in cs {
        flatten_into(c, out)
      }
    n => out.push(n)
  }
}

///|
fn flat_children(children : Array[Node]) -> Array[Node] {
  let out = []
  for c in children {
    flatten_into(c, out)
  }
  out
}

///|
fn create_dom(node : Node, svg : Bool) -> DomNode {
  match node {
    Text(s) => js_create_text(s)
    Element(e) => {
      let svg = svg || e.tag == "svg"
      let el = if svg {
        js_create_element_ns(svg_ns, e.tag)
      } else {
        js_document_create_element(e.tag)
      }
      for a in e.attrs {
        js_set_attribute(el, a.0, a.1)
      }
      for d in e.style {
        js_style_set(el, css_property(d.0), d.1)
      }
      for c in flat_children(e.children) {
        js_append_child(el, create_dom(c, svg && e.tag != "foreignObject"))
      }
      el
    }
    Empty | Fragment(_) => js_create_comment()
  }
}

///|
fn patch_element(
  el : DomNode,
  old : Element,
  new : Element,
  svg : Bool,
) -> Unit {
  for a in new.attrs {
    match old.attrs.search_by(fn(o) { o.0 == a.0 }) {
      Some(i) if old.attrs[i].1 == a.1 => ()
      _ => js_set_attribute(el, a.0, a.1)
    }
  }
  for a in old.attrs {
    if new.attrs.search_by(fn(n) { n.0 == a.0 }) is None {
      js_remove_attribute(el, a.0)
    }
  }
  let old_style = old.style.map(fn(d) { (css_property(d.0), d.1) })
  let new_style = new.style.map(fn(d) { (css_property(d.0), d.1) })
  for d in old_style {
    if new_style.search_by(fn(n) { n.0 == d.0 }) is None {
      js_style_remove(el, d.0)
    }
  }
  for d in new_style {
    match old_style.search_by(fn(o) { o.0 == d.0 }) {
      Some(i) if old_style[i].1 == d.1 => ()
      _ => js_style_set(el, d.0, d.1)
    }
  }
  patch_children(
    el,
    flat_children(old.children),
    flat_children(new.children),
    svg && new.tag != "foreignObject",
  )
}

///|
fn patch_children(
  parent : DomNode,
  old : Array[Node],
  new : Array[Node],
  svg : Bool,
) -> Unit {
  for i, n in new {
    if i >= old.length() {
      js_append_child(parent, create_dom(n, svg))
      continue
    }
    let o = old[i]
    let dom = js_child_at(parent, i)
    match (o, n) {
      (Empty, Empty) => ()
      (Text(a), Text(b)) => if a != b { js_set_node_value(dom, b) }
      (Element(a), Element(b)) if a.tag == b.tag =>
        patch_element(dom, a, b, svg || b.tag == "svg")
      _ => js_replace_child(parent, create_dom(n, svg), dom)
    }
  }
  let mut extra = js_child_count(parent) - new.length()
  while extra > 0 {
    js_remove_child(parent, js_child_at(parent, new.length()))
    extra -= 1
  }
}

///|
/// Renders node trees into a DOM container, patching the previous render in
/// place so that each frame only touches what changed.
pub struct DomRenderer {
  container : DomNode
  mut previous : Array[Node]
}

///|
/// Creates a renderer that owns the children of `container`.
pub fn DomRenderer::new(container : DomNode) -> DomRenderer {
  js_clear(container)
  { container, previous: [], }
}

///|
/// Renders `node`, reusing DOM nodes from the previous render.
pub fn DomRenderer::render(self : DomRenderer, node : Node) -> Unit {
  let next = []
  flatten_into(node, next)
  patch_children(self.container, self.previous, next, false)
  self.previous = next
}
