// A small reconciler that renders `Node` trees into a host tree. It is
// generic over the host: on JS that is the browser DOM (see dom_js.mbt), and
// tests use an in-memory tree.

///|
/// The operations the renderer needs from a host tree, such as the browser
/// DOM.
pub(open) trait HostNode {
  /// Creates an element in an XML namespace (XHTML or SVG).
  fn create_element(ns~ : String, tag~ : String) -> Self
  fn create_text(String) -> Self
  /// Creates an invisible node that holds the slot of an `Empty`.
  fn create_placeholder() -> Self
  fn set_attribute(Self, String, String) -> Unit
  fn remove_attribute(Self, String) -> Unit
  /// Replaces the text of a text node.
  fn set_text(Self, String) -> Unit
  fn append_child(Self, Self) -> Unit
  fn replace_child(Self, new~ : Self, old~ : Self) -> Unit
  fn remove_child(Self, Self) -> Unit
  fn child_at(Self, Int32) -> Self
  fn child_count(Self) -> Int32
}

///|
pub const XHTML_NS : String = "http://www.w3.org/1999/xhtml"

///|
pub const SVG_NS : String = "http://www.w3.org/2000/svg"

///|
/// Flattens fragments. `Empty` keeps its slot (as a placeholder) so that a
/// sequence mounting or unmounting never shifts its siblings onto other
/// host nodes, mirroring React's positional reconciliation.
fn flatten_into(node : Node, out : Array[Node]) -> Unit {
  match node {
    Fragment(children) =>
      for child in children {
        flatten_into(child, out)
      }
    node => out.push(node)
  }
}

///|
fn flat_children(children : Array[Node]) -> Array[Node] {
  let out = []
  for child in children {
    flatten_into(child, out)
  }
  out
}

///|
/// Whether the children of `tag` are SVG, given whether `tag` itself is.
fn svg_children(svg : Bool, tag : String) -> Bool {
  svg && tag != "foreignObject"
}

///|
fn[N : HostNode] create_host(node : Node, svg : Bool) -> N {
  match node {
    Text(s) => N::create_text(s)
    Element(e) => {
      let svg = svg || e.tag == "svg"
      let el = N::create_element(
        ns=if svg { SVG_NS } else { XHTML_NS },
        tag=e.tag,
      )
      for attr in e.attrs {
        el.set_attribute(attr.0, attr.1)
      }
      if !e.style.is_empty() {
        el.set_attribute("style", style_to_string(e.style))
      }
      for child in flat_children(e.children) {
        el.append_child(create_host(child, svg_children(svg, e.tag)))
      }
      el
    }
    Empty | Fragment(_) => N::create_placeholder()
  }
}

///|
fn[N : HostNode] patch_element(
  el : N,
  old : Element,
  new : Element,
  svg : Bool,
) -> Unit {
  for attr in new.attrs {
    match old.attrs.search_by(o => o.0 == attr.0) {
      Some(i) if old.attrs[i].1 == attr.1 => ()
      _ => el.set_attribute(attr.0, attr.1)
    }
  }
  for attr in old.attrs {
    if new.attrs.search_by(n => n.0 == attr.0) is None {
      el.remove_attribute(attr.0)
    }
  }
  let old_style = style_to_string(old.style)
  let new_style = style_to_string(new.style)
  if new_style != old_style {
    if new_style == "" {
      el.remove_attribute("style")
    } else {
      el.set_attribute("style", new_style)
    }
  }
  patch_children(
    el,
    flat_children(old.children),
    flat_children(new.children),
    svg_children(svg, new.tag),
  )
}

///|
fn[N : HostNode] patch_children(
  parent : N,
  old : Array[Node],
  new : Array[Node],
  svg : Bool,
) -> Unit {
  for i, node in new {
    if i >= old.length() {
      parent.append_child(create_host(node, svg))
      continue
    }
    let host = parent.child_at(i)
    match (old[i], node) {
      (Empty, Empty) => ()
      (Text(a), Text(b)) => if a != b { host.set_text(b) }
      (Element(a), Element(b)) if a.tag == b.tag =>
        patch_element(host, a, b, svg || b.tag == "svg")
      _ => parent.replace_child(new=create_host(node, svg), old=host)
    }
  }
  while parent.child_count() > new.length() {
    parent.remove_child(parent.child_at(new.length()))
  }
}

///|
fn[N : HostNode] remove_all_children(parent : N) -> Unit {
  while parent.child_count() > 0 {
    parent.remove_child(parent.child_at(0))
  }
}

///|
/// Renders node trees into a host container, patching the previous render
/// in place so that each frame only touches what changed.
pub struct DomRenderer[N] {
  container : N
  priv mut previous : Array[Node]
}

///|
/// Creates a renderer that owns the children of `container` (it removes
/// whatever is there).
pub fn[N : HostNode] DomRenderer::DomRenderer(container : N) -> DomRenderer[N] {
  remove_all_children(container)
  { container, previous: [], }
}

///|
/// Renders `node`, reusing host nodes from the previous render.
pub fn[N : HostNode] DomRenderer::render(
  self : DomRenderer[N],
  node : Node,
) -> Unit {
  let next = []
  flatten_into(node, next)
  patch_children(self.container, self.previous, next, false)
  self.previous = next
}
