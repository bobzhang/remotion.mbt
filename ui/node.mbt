///|
/// A lightweight element tree, the MoonBit stand-in for React elements.
#derive(Debug, Eq)
pub(all) enum Node {
  Element(Element)
  Text(String)
  Fragment(Array[Node])
  Empty
}

///|
/// An HTML or SVG element. `style` holds CSS declarations in kebab-case.
#derive(Debug, Eq)
pub(all) struct Element {
  tag : String
  attrs : Array[(String, String)]
  style : Array[(String, String)]
  children : Array[Node]
}

///|
/// Creates an element node.
///
/// ```mbt check
/// test {
///   let n = @ui.h("div", style=[("color", "red")], children=[@ui.text("hi")])
///   assert_eq(@ui.render_to_string(n), "<div style=\"color: red\">hi</div>")
/// }
/// ```
pub fn h(
  tag : String,
  attrs~ : Array[(String, String)] = [],
  style~ : Array[(String, String)] = [],
  children~ : Array[Node] = [],
) -> Node {
  Element({ tag, attrs, style, children, })
}

///|
/// A text node.
pub fn text(s : String) -> Node {
  Text(s)
}

///|
/// Groups several nodes without a wrapper element.
pub fn fragment(children : Array[Node]) -> Node {
  Fragment(children)
}

///|
/// Merges two style lists; later declarations override earlier ones with the
/// same property, keeping the original order (like `{...a, ...b}`).
pub fn merge_style(
  base : Array[(String, String)],
  over : Array[(String, String)],
) -> Array[(String, String)] {
  let out = base.copy()
  for decl in over {
    match out.search_by(fn(d) { d.0 == decl.0 }) {
      Some(i) => out[i] = decl
      None => out.push(decl)
    }
  }
  out
}

///|
/// Converts a camelCase CSS property (`backgroundColor`) to kebab-case.
pub fn css_property(name : String) -> String {
  let sb = StringBuilder()
  for c in name {
    if c >= 'A' && c <= 'Z' {
      sb.write_char('-')
      sb.write_char((c.to_int() + 32).unsafe_to_char())
    } else {
      sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
/// Serializes a style list into a `style` attribute value.
pub fn style_to_string(style : Array[(String, String)]) -> String {
  let sb = StringBuilder()
  for i, decl in style {
    if i > 0 {
      sb.write_string("; ")
    }
    sb.write_string(css_property(decl.0))
    sb.write_string(": ")
    sb.write_string(decl.1)
  }
  sb.to_string()
}

///|
fn escape_html(s : String, attr : Bool) -> String {
  let sb = StringBuilder()
  for c in s {
    match c {
      '&' => sb.write_string("&amp;")
      '<' => sb.write_string("&lt;")
      '>' => sb.write_string("&gt;")
      '"' if attr => sb.write_string("&quot;")
      _ => sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
let void_elements : Array[String] = [
  "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source",
  "track", "wbr",
]

///|
fn write_node(sb : StringBuilder, node : Node) -> Unit {
  match node {
    Empty => ()
    Text(s) => sb.write_string(escape_html(s, false))
    Fragment(children) =>
      for c in children {
        write_node(sb, c)
      }
    Element(e) => {
      sb.write_char('<')
      sb.write_string(e.tag)
      for a in e.attrs {
        sb.write_string(" \{a.0}=\"\{escape_html(a.1, true)}\"")
      }
      if e.style.length() > 0 {
        sb.write_string(
          " style=\"\{escape_html(style_to_string(e.style), true)}\"",
        )
      }
      if void_elements.contains(e.tag) && e.children.length() == 0 {
        sb.write_string("/>")
        return
      }
      sb.write_char('>')
      for c in e.children {
        write_node(sb, c)
      }
      sb.write_string("</\{e.tag}>")
    }
  }
}

///|
/// Renders a node tree to an HTML string (server-side rendering).
pub fn render_to_string(node : Node) -> String {
  let sb = StringBuilder()
  write_node(sb, node)
  sb.to_string()
}
