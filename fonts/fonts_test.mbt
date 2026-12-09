///|
test "get_font_format reads the extension of the last path segment" {
  let cases : Array[(String, @fonts.FontFormat)] = [
    ("https://example.com/Inter.woff2", Woff2),
    ("/a/b/font.WOFF", Woff),
    ("font.otf?version=3#x", Opentype),
    ("https://cdn.example.com/v1.2/font.ttf", Truetype),
    // No extension on the last segment: fall back to the whole URL's.
    ("https://example.com/font?format=.woff2", Woff2),
  ]
  for c in cases {
    assert_eq(@fonts.get_font_format(c.0), c.1, msg=c.0)
  }
  let message = try @fonts.get_font_format("https://example.com/font") catch {
    e => "\{e}"
  } noraise {
    _ => "no error"
  }
  assert_true(
    message.contains(
      "Could not automatically derive font format from the URL \"https://example.com/font\"",
    ),
    msg=message,
  )
}

///|
test "FontFace::to_css inlines the font and its descriptors" {
  let face : @fonts.FontFace = {
    family: "My \"Font\"",
    data: b"\x00\x01\x02",
    format: Woff2,
    weight: Some("700"),
    style: Some("italic"),
    stretch: None,
    unicode_range: Some("U+0000-00FF"),
    display: None,
    feature_settings: None,
    ascent_override: None,
    descent_override: None,
    line_gap_override: None,
  }
  inspect(
    face.to_css(),
    content=(
      #|@font-face{font-family:"My \"Font\"";src:url(data:font/woff2;base64,AAEC) format("woff2");font-weight:700;font-style:italic;unicode-range:U+0000-00FF}
    ),
  )
}

///|
test "registered fonts become one style sheet" {
  let before = @fonts.registered_font_faces().length()
  let face = (family : String) => @fonts.FontFace::{
    family,
    data: b"\x01",
    format: Truetype,
    weight: None,
    style: None,
    stretch: None,
    unicode_range: None,
    display: None,
    feature_settings: None,
    ascent_override: None,
    descent_override: None,
    line_gap_override: None,
  }
  @fonts.register_font_face(face("A"))
  @fonts.register_font_face(face("B"))
  assert_eq(@fonts.registered_font_faces().length(), before + 2)
  let css = @fonts.registered_font_css()
  assert_true(
    css.contains("font-family:\"A\";src:url(data:font/ttf;base64,AQ==)"),
  )
  assert_true(css.contains("font-family:\"B\""))
}
