///|
test "avc_codec_string picks the lowest fitting level" {
  inspect(
    @web_renderer.avc_codec_string(width=1920, height=1080, fps=30.0),
    content="avc1.640028",
  )
  inspect(
    @web_renderer.avc_codec_string(width=1280, height=720, fps=30.0),
    content="avc1.64001f",
  )
  inspect(
    @web_renderer.avc_codec_string(width=1920, height=1080, fps=60.0),
    content="avc1.64002a",
  )
  inspect(
    @web_renderer.avc_codec_string(width=3840, height=2160, fps=30.0),
    content="avc1.640033",
  )
  inspect(
    @web_renderer.avc_codec_string(width=640, height=360, fps=30.0),
    content="avc1.64001e",
  )
  let too_big = @web_renderer.avc_codec_string(
    width=16384,
    height=16384,
    fps=60.0,
  ) catch {
    e => "\{e}"
  }
  inspect(too_big, content="16384x16384 at 60 fps is too large for H.264")
}

///|
test "default_video_bitrate" {
  inspect(
    @web_renderer.default_video_bitrate(width=1920, height=1080, fps=30.0),
    content="9331200",
  )
}
