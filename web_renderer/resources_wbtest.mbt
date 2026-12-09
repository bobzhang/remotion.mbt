///|
test "mime_for prefers the server's type, then the extension" {
  assert_eq(mime_for("a.svg", "image/svg+xml; charset=utf-8"), "image/svg+xml")
  assert_eq(mime_for("a.svg", ""), "image/svg+xml")
  assert_eq(
    mime_for("photo.JPG?w=200", "application/octet-stream"),
    "image/jpeg",
  )
  assert_eq(mime_for("x", ""), "application/octet-stream")
  assert_eq(data_url(b"\x00\xff", "image/png"), "data:image/png;base64,AP8=")
}
