///|
test "a video becomes an image that fits like it" {
  let video : @ui.Element = {
    tag: "video",
    attrs: [
      ("src", "clip.mp4"),
      ("preload", "auto"),
      ("data-remotion-media", "video-clip.mp4"),
      ("muted", ""),
      ("playsinline", ""),
      ("class", "clip"),
      ("alt", "A clip"),
    ],
    style: [("width", "100px")],
    children: [],
  }
  assert_eq(
    video_to_img(video, "data:image/jpeg;base64,AA"),
    @ui.h(
      "img",
      attrs=[
        ("src", "data:image/jpeg;base64,AA"),
        ("class", "clip"),
        ("alt", "A clip"),
      ],
      style=[("object-fit", "contain"), ("width", "100px")],
    ),
  )
  // An explicit fit wins.
  let cover = { ..video, style: [("object-fit", "cover")], }
  assert_eq(
    video_to_img(cover, "x"),
    @ui.h("img", attrs=[("src", "x"), ("class", "clip"), ("alt", "A clip")], style=[
      ("object-fit", "cover"),
    ]),
  )
}
