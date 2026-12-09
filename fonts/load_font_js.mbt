// SPDX-License-Identifier: MIT
// Ported from @remotion/fonts' loadFont (see LICENSE.md in this directory).

///|
extern "js" fn fetch_bytes(url : String) -> @js_async.Promise[Bytes] =
  #|async (url) => {
  #|  const res = await fetch(url);
  #|  if (!res.ok) throw new Error(`HTTP ${res.status} loading ${url}`);
  #|  return new Uint8Array(await res.arrayBuffer());
  #|}

///|
/// Creates a `FontFace`, loads it and adds it to `document.fonts`.
/// `descriptors` alternates names and values; empty values are left out.
extern "js" fn add_font_face(
  family : String,
  data : Bytes,
  descriptors : FixedArray[String],
) -> @js_async.Promise[Unit] =
  #|async (family, data, descriptors) => {
  #|  const options = {};
  #|  for (let i = 0; i < descriptors.length; i += 2) {
  #|    if (descriptors[i + 1] !== '') options[descriptors[i]] = descriptors[i + 1];
  #|  }
  #|  const font = new FontFace(family, data, options);
  #|  await font.load();
  #|  document.fonts.add(font);
  #|}

///|
/// `loadFont()`: downloads the font at `url`, makes it available to the
/// page, and registers it so that `@web_renderer` embeds it in exported
/// frames. Await it before rendering.
///
/// `format` is guessed from the URL's file extension when not given. The
/// other parameters are `@font-face` descriptors, as CSS values.
pub async fn load_font(
  family~ : String,
  url~ : String,
  format? : FontFormat,
  weight? : String,
  style? : String,
  stretch? : String,
  unicode_range? : String,
  display? : String,
  feature_settings? : String,
  ascent_override? : String,
  descent_override? : String,
  line_gap_override? : String,
) -> Unit {
  let format = match format {
    Some(format) => format
    None => get_font_format(url)
  }
  let data = fetch_bytes(url).wait()
  let descriptors = [
    ("weight", weight),
    ("style", style),
    ("stretch", stretch),
    ("unicodeRange", unicode_range),
    ("display", display),
    ("featureSettings", feature_settings),
    ("ascentOverride", ascent_override),
    ("descentOverride", descent_override),
    ("lineGapOverride", line_gap_override),
  ]
  let flat = FixedArray::make(descriptors.length() * 2, "")
  for i, d in descriptors {
    flat[2 * i] = d.0
    flat[2 * i + 1] = d.1.unwrap_or("")
  }
  add_font_face(family, data, flat).wait()
  register_font_face({
    family,
    data,
    format,
    weight,
    style,
    stretch,
    unicode_range,
    display,
    feature_settings,
    ascent_override,
    descent_override,
    line_gap_override,
  })
}
