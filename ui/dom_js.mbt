// The browser DOM as a `HostNode`: one-line bindings, with all logic in
// host.mbt.

///|
/// A browser DOM node.
#external
pub type DomNode

///|
extern "js" fn js_create_element(ns : String, tag : String) -> DomNode =
  #|(ns, tag) => document.createElementNS(ns, tag)

///|
extern "js" fn js_create_text(s : String) -> DomNode =
  #|(s) => document.createTextNode(s)

///|
extern "js" fn js_create_comment() -> DomNode =
  #|() => document.createComment('')

///|
extern "js" fn js_set_attribute(el : DomNode, k : String, v : String) -> Unit =
  #|(el, k, v) => el.setAttribute(k, v)

///|
extern "js" fn js_remove_attribute(el : DomNode, k : String) -> Unit =
  #|(el, k) => el.removeAttribute(k)

///|
extern "js" fn js_set_node_value(n : DomNode, s : String) -> Unit =
  #|(n, s) => { n.nodeValue = s }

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
extern "js" fn js_query_selector(sel : String) -> DomNode =
  #|(s) => { const el = document.querySelector(s); if (!el) throw new Error('No element matches ' + s); return el; }

///|
pub impl HostNode for DomNode with fn create_element(ns~, tag~) {
  js_create_element(ns, tag)
}

///|
pub impl HostNode for DomNode with fn create_text(s) {
  js_create_text(s)
}

///|
pub impl HostNode for DomNode with fn create_placeholder() {
  js_create_comment()
}

///|
pub impl HostNode for DomNode with fn set_attribute(self, k, v) {
  js_set_attribute(self, k, v)
}

///|
pub impl HostNode for DomNode with fn remove_attribute(self, k) {
  js_remove_attribute(self, k)
}

///|
pub impl HostNode for DomNode with fn set_text(self, s) {
  js_set_node_value(self, s)
}

///|
pub impl HostNode for DomNode with fn append_child(self, child) {
  js_append_child(self, child)
}

///|
pub impl HostNode for DomNode with fn replace_child(self, new~, old~) {
  js_replace_child(self, new, old)
}

///|
pub impl HostNode for DomNode with fn remove_child(self, child) {
  js_remove_child(self, child)
}

///|
pub impl HostNode for DomNode with fn child_at(self, i) {
  js_child_at(self, i)
}

///|
pub impl HostNode for DomNode with fn child_count(self) {
  js_child_count(self)
}

///|
extern "js" fn js_on(el : DomNode, event : String, cb : () -> Unit) -> Unit =
  #|(el, ev, cb) => el.addEventListener(ev, () => cb())

///|
/// Calls `handler` on every `event` (e.g. `"click"`) on this node.
pub fn DomNode::on(
  self : DomNode,
  event : String,
  handler : () -> Unit,
) -> Unit {
  js_on(self, event, handler)
}

///|
/// `document.querySelector(selector)`; throws in JS if nothing matches.
pub fn query_selector(selector : String) -> DomNode {
  js_query_selector(selector)
}
