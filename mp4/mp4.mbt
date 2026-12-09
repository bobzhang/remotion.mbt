// A small MP4 (ISO base media file format) muxer for one H.264 video track.
//
// The browser's `VideoEncoder` produces the compressed frames; this package
// wraps them in a playable, "fast start" file (the index comes before the
// data, so players can start before the download ends).

///|
/// One compressed video frame, in decode order.
pub(all) struct Sample {
  data : Bytes
  /// Whether the frame can be decoded on its own (an IDR frame).
  is_key : Bool
}

///|
/// Why muxing failed.
pub suberror Mp4Error {
  Mp4Error(String)
}

///|
pub impl Show for Mp4Error with fn output(self, logger) {
  let Mp4Error(message) = self
  logger.write_string(message)
}

///|
/// A box: a four-character type, its own fields and its child boxes.
priv struct Box {
  kind : String
  fields : Bytes
  children : Array[Box]
}

///|
fn Box::size(self : Box) -> Int64 {
  let mut size = 8L + self.fields.length().to_int64()
  for child in self.children {
    size += child.size()
  }
  size
}

///|
fn Box::write(self : Box, out : Buffer) -> Unit {
  out.write_uint_be(self.size().to_uint())
  out.write_string_utf8(self.kind)
  out.write_bytesview(self.fields)
  for child in self.children {
    child.write(out)
  }
}

///|
fn box_(kind : String, children : Array[Box]) -> Box {
  { kind, fields: b"", children, }
}

///|
fn leaf(kind : String, fields : (Buffer) -> Unit) -> Box {
  let out = Buffer()
  fields(out)
  { kind, fields: out.to_bytes(), children: [], }
}

///|
/// A "full box": a box whose fields start with a version and flags.
fn full(
  kind : String,
  version~ : Int32 = 0,
  flags~ : Int32 = 0,
  fields : (Buffer) -> Unit,
) -> Box {
  leaf(kind, out => {
    out.write_int_be((version << 24) | flags)
    fields(out)
  })
}

///|
fn zeros(out : Buffer, n : Int32) -> Unit {
  for _ in 0..<n {
    out.write_byte(0)
  }
}

///|
/// The identity transform, in 16.16 and 2.30 fixed point.
fn identity_matrix(out : Buffer) -> Unit {
  for v in [0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000] {
    out.write_int_be(v)
  }
}

///|
/// Run-length encodes the sample durations (the `stts` table).
fn time_to_sample(durations : Array[Int32]) -> Array[(Int32, Int32)] {
  let runs : Array[(Int32, Int32)] = []
  for d in durations {
    match runs.last() {
      Some((count, delta)) if delta == d =>
        runs[runs.length() - 1] = (count + 1, d)
      _ => runs.push((1, d))
    }
  }
  runs
}

///|
fn sample_table(
  avc_config : Bytes,
  width : Int32,
  height : Int32,
  samples : Array[Sample],
  durations : Array[Int32],
  data_offset : Int32,
) -> Box {
  let avc1 = {
    kind: "avc1",
    fields: {
      let out = Buffer()
      zeros(out, 6)
      out.write_uint16_be(1) // data reference index
      zeros(out, 16)
      out.write_uint16_be(width.to_uint16())
      out.write_uint16_be(height.to_uint16())
      out.write_int_be(0x480000) // 72 dpi
      out.write_int_be(0x480000)
      out.write_int_be(0)
      out.write_uint16_be(1) // frames per sample
      zeros(out, 32) // compressor name
      out.write_uint16_be(0x18) // depth
      out.write_int16_be(-1)
      out.to_bytes()
    },
    children: [leaf("avcC", out => out.write_bytesview(avc_config))],
  }
  let runs = time_to_sample(durations)
  let keys = []
  for i, s in samples {
    if s.is_key {
      keys.push(i + 1)
    }
  }
  let tables = [
    {
      kind: "stsd",
      fields: b"\x00\x00\x00\x00\x00\x00\x00\x01",
      children: [avc1],
    },
    full("stts", out => {
      out.write_int_be(runs.length())
      for run in runs {
        out.write_int_be(run.0)
        out.write_int_be(run.1)
      }
    }),
  ]
  // Without `stss` every sample counts as a sync sample.
  if keys.length() < samples.length() {
    tables.push(
      full("stss", out => {
        out.write_int_be(keys.length())
        for k in keys {
          out.write_int_be(k)
        }
      }),
    )
  }
  tables.push(
    full("stsc", out => {
      out.write_int_be(1)
      out.write_int_be(1) // first chunk
      out.write_int_be(samples.length()) // samples per chunk
      out.write_int_be(1) // sample description index
    }),
  )
  tables.push(
    full("stsz", out => {
      out.write_int_be(0)
      out.write_int_be(samples.length())
      for s in samples {
        out.write_int_be(s.data.length())
      }
    }),
  )
  // All samples go in one chunk, right after the `mdat` header (which
  // follows this index, so the offset is small).
  tables.push(
    full("stco", out => {
      out.write_int_be(1)
      out.write_int_be(data_offset)
    }),
  )
  box_("stbl", tables)
}

///|
fn movie(
  avc_config : Bytes,
  width : Int32,
  height : Int32,
  timescale : Int32,
  samples : Array[Sample],
  durations : Array[Int32],
  data_offset : Int32,
) -> Box {
  let mut duration = 0L
  for d in durations {
    duration += d.to_int64()
  }
  // The movie and track headers use milliseconds.
  let duration_ms = (duration * 1000L + timescale.to_int64() / 2L) /
    timescale.to_int64()
  box_("moov", [
    full("mvhd", out => {
      zeros(out, 8) // creation and modification time
      out.write_int_be(1000)
      out.write_int_be(duration_ms.to_int())
      out.write_int_be(0x10000) // rate 1.0
      out.write_uint16_be(0x100) // volume 1.0
      zeros(out, 10)
      identity_matrix(out)
      zeros(out, 24)
      out.write_int_be(2) // next track id
    }),
    box_("trak", [
      full("tkhd", flags=3, out => {
        zeros(out, 8)
        out.write_int_be(1) // track id
        zeros(out, 4)
        out.write_int_be(duration_ms.to_int())
        zeros(out, 8)
        zeros(out, 4) // layer, alternate group
        zeros(out, 4) // volume, reserved
        identity_matrix(out)
        out.write_int_be(width << 16)
        out.write_int_be(height << 16)
      }),
      box_("mdia", [
        full("mdhd", out => {
          zeros(out, 8)
          out.write_int_be(timescale)
          out.write_int_be(duration.to_int())
          out.write_uint16_be(0x55C4) // language "und"
          zeros(out, 2)
        }),
        full("hdlr", out => {
          zeros(out, 4)
          out.write_string_utf8("vide")
          zeros(out, 12)
          out.write_string_utf8("VideoHandler")
          out.write_byte(0)
        }),
        box_("minf", [
          full("vmhd", flags=1, out => zeros(out, 8)),
          box_("dinf", [
            full("dref", out => {
              out.write_int_be(1)
              full("url ", flags=1, _ => ()).write(out)
            }),
          ]),
          sample_table(
            avc_config, width, height, samples, durations, data_offset,
          ),
        ]),
      ]),
    ]),
  ])
}

///|
/// The time scale (ticks per second) for `fps`: one where every frame lasts
/// a whole number of ticks, e.g. 30000 for 30 fps (1000 ticks a frame) and
/// for NTSC's 30000/1001 fps (1001 ticks a frame).
fn timescale_for(fps : Double) -> Int32 {
  for ticks_per_frame in [1000, 1001] {
    let scale = fps * ticks_per_frame.to_double()
    if (scale - scale.round()).abs() < 1.0e-6 && scale < 2147483647.0 {
      return scale.round().to_int()
    }
  }
  90000
}

///|
/// Muxes H.264 frames into an MP4 file.
///
/// `avc_config` is the `AVCDecoderConfigurationRecord` (the `description`
/// of the encoder's decoder config, with `avc: { format: "avc" }`), and each
/// sample holds length-prefixed NAL units. Samples are in decode order and
/// must not be reordered (no B-frames), which is what browser encoders
/// produce.
pub fn mux_h264(
  avc_config~ : Bytes,
  width~ : Int32,
  height~ : Int32,
  fps~ : Double,
  samples : Array[Sample],
) -> Bytes raise Mp4Error {
  guard width > 0 && height > 0 && width < 65536 && height < 65536 else {
    raise Mp4Error("Invalid dimensions \{width}x\{height}")
  }
  guard fps > 0.0 && fps.is_finite() else {
    raise Mp4Error("Invalid fps \{fps}")
  }
  guard samples.length() > 0 else { raise Mp4Error("No samples to mux") }
  guard samples[0].is_key else {
    raise Mp4Error("The first sample must be a key frame")
  }
  let timescale = timescale_for(fps)
  // Rounding the start of each frame keeps the total exact for any fps.
  let durations = Array::makei(samples.length(), i => {
    let start = (i.to_double() * timescale.to_double() / fps).round()
    let end = ((i + 1).to_double() * timescale.to_double() / fps).round()
    (end - start).to_int()
  })
  let ftyp = leaf("ftyp", out => {
    out.write_string_utf8("isom")
    out.write_int_be(0x200)
    for brand in ["isom", "iso2", "avc1", "mp41"] {
      out.write_string_utf8(brand)
    }
  })
  let mut data_size = 0L
  for s in samples {
    data_size += s.data.length().to_int64()
  }
  let large = data_size + 8L > 0xFFFFFFFFL
  let mdat_header = if large { 16 } else { 8 }
  let index = (offset : Int32) => {
    movie(avc_config, width, height, timescale, samples, durations, offset)
  }
  // The index has the same size whatever offset it holds.
  let offset = (ftyp.size() + index(0).size()).to_int() + mdat_header
  let moov = index(offset)
  let out = Buffer(capacity=offset + data_size.to_int())
  ftyp.write(out)
  moov.write(out)
  if large {
    out.write_int_be(1)
    out.write_string_utf8("mdat")
    out.write_int64_be(data_size + 16L)
  } else {
    out.write_uint_be((data_size + 8L).to_uint())
    out.write_string_utf8("mdat")
  }
  for s in samples {
    out.write_bytesview(s.data)
  }
  out.to_bytes()
}
