// Choosing encoder settings. Pure, so it is tested on every backend.

///|
/// H.264 levels: (level_idc, max macroblocks per frame, max macroblocks per
/// second), from table A-1 of the H.264 specification.
let avc_levels : Array[(Int32, Int32, Int32)] = [
  (30, 1620, 40500),
  (31, 3600, 108000),
  (32, 5120, 216000),
  (40, 8192, 245760),
  (42, 8704, 522240),
  (50, 22080, 589824),
  (51, 36864, 983040),
  (52, 36864, 2073600),
  (60, 139264, 4177920),
  (61, 139264, 8355840),
  (62, 139264, 16711680),
]

///|
/// The WebCodecs codec string for H.264 High profile at the lowest level
/// that fits `width`×`height` at `fps`, e.g. `"avc1.640028"` for 1080p30.
pub fn avc_codec_string(
  width~ : Int32,
  height~ : Int32,
  fps~ : Double,
) -> String raise RenderError {
  let frame_mbs = (width + 15) / 16 * ((height + 15) / 16)
  let mbs_per_second = frame_mbs.to_double() * fps
  for level in avc_levels {
    let (idc, max_fs, max_mbps) = level
    if frame_mbs <= max_fs && mbs_per_second <= max_mbps.to_double() {
      let hex = "0123456789abcdef"
      return "avc1.6400\{hex[idc / 16:idc / 16 + 1]}\{hex[idc % 16:idc % 16 + 1]}"
    }
  }
  raise RenderError("\{width}x\{height} at \{fps} fps is too large for H.264")
}

///|
/// A bitrate for good quality: about 0.15 bits per pixel per frame
/// (9.3 Mbit/s for 1080p30).
pub fn default_video_bitrate(
  width~ : Int32,
  height~ : Int32,
  fps~ : Double,
) -> Int32 {
  (width.to_double() * height.to_double() * fps * 0.15).round().to_int()
}
