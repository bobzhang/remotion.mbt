// Reads muxed files back with a minimal box parser.

///|
fn u32(b : Bytes, i : Int32) -> Int32 {
  (b[i].to_int() << 24) |
  (b[i + 1].to_int() << 16) |
  (b[i + 2].to_int() << 8) |
  b[i + 3].to_int()
}

///|
fn kind(b : Bytes, i : Int32) -> String {
  let chars = StringBuilder()
  for j in i..<(i + 4) {
    chars.write_char(b[j].to_int().unsafe_to_char())
  }
  chars.to_string()
}

///|
let containers : Array[String] = [
  "moov", "trak", "mdia", "minf", "dinf", "stbl",
]

///|
/// Lists boxes as `path@offset+size`, descending into containers.
fn walk(
  b : Bytes,
  start : Int32,
  end : Int32,
  path : String,
  out : Map[String, (Int32, Int32)],
) -> Unit {
  let mut i = start
  while i < end {
    let size = u32(b, i)
    let k = kind(b, i + 4)
    let p = if path == "" { k } else { "\{path}/\{k}" }
    out[p] = (i, size)
    if containers.contains(k) {
      walk(b, i + 8, i + size, p, out)
    } else if k == "stsd" {
      walk(b, i + 16, i + size, p, out)
    }
    i += size
  }
}

///|
fn boxes(b : Bytes) -> Map[String, (Int32, Int32)] {
  let out = Map([])
  walk(b, 0, b.length(), "", out)
  out
}

///|
/// The table entries of a full box whose fields are a count then entries
/// of `width` 32-bit numbers.
fn table(b : Bytes, at : (Int32, Int32), width : Int32) -> Array[Array[Int32]] {
  let (i, _) = at
  let count = u32(b, i + 12)
  Array::makei(count, e => {
    Array::makei(width, k => u32(b, i + 16 + (e * width + k) * 4))
  })
}

///|
let config : Bytes = b"\x01\x64\x00\x28\xff\xe1\x00\x00\x01\x00\x00"

///|
fn frames(keys : Array[Bool]) -> Array[@mp4.Sample] {
  keys.mapi((i, is_key) => @mp4.Sample::{
    data: Bytes::make(10 + i, (i + 1).to_byte()),
    is_key,
  })
}

///|
test "box layout" {
  let file = @mp4.mux_h264(
    avc_config=config,
    width=1920,
    height=1080,
    fps=30.0,
    frames([true, false, false, true, false]),
  )
  let found = boxes(file)
  let paths = found.keys().collect()
  inspect(
    paths.join("\n"),
    content=(
      #|ftyp
      #|moov
      #|moov/mvhd
      #|moov/trak
      #|moov/trak/tkhd
      #|moov/trak/mdia
      #|moov/trak/mdia/mdhd
      #|moov/trak/mdia/hdlr
      #|moov/trak/mdia/minf
      #|moov/trak/mdia/minf/vmhd
      #|moov/trak/mdia/minf/dinf
      #|moov/trak/mdia/minf/dinf/dref
      #|moov/trak/mdia/minf/stbl
      #|moov/trak/mdia/minf/stbl/stsd
      #|moov/trak/mdia/minf/stbl/stsd/avc1
      #|moov/trak/mdia/minf/stbl/stts
      #|moov/trak/mdia/minf/stbl/stss
      #|moov/trak/mdia/minf/stbl/stsc
      #|moov/trak/mdia/minf/stbl/stsz
      #|moov/trak/mdia/minf/stbl/stco
      #|mdat
    ),
  )
  // The boxes tile the file exactly.
  let (mdat, mdat_size) = found["mdat"]
  assert_eq(mdat + mdat_size, file.length())
  // Key frames are samples 1 and 4; every frame lasts 1000 ticks.
  assert_eq(table(file, found["moov/trak/mdia/minf/stbl/stss"], 1), [[1], [4]])
  assert_eq(table(file, found["moov/trak/mdia/minf/stbl/stts"], 2), [[5, 1000]])
  let (mdhd, _) = found["moov/trak/mdia/mdhd"]
  assert_eq(u32(file, mdhd + 20), 30000) // timescale
  assert_eq(u32(file, mdhd + 24), 5000) // duration
  let (mvhd, _) = found["moov/mvhd"]
  assert_eq(u32(file, mvhd + 24), 167) // 5 frames at 30 fps, in ms
  // The chunk offset points at the first sample, right after the header.
  let offset = table(file, found["moov/trak/mdia/minf/stbl/stco"], 1)[0][0]
  assert_eq(offset, mdat + 8)
  assert_eq(file[offset:offset + 10].to_owned(), Bytes::make(10, b'\x01'))
  // Sample sizes in order, so sample 3 starts after samples 1 and 2.
  let (stsz, _) = found["moov/trak/mdia/minf/stbl/stsz"]
  let sizes = Array::makei(u32(file, stsz + 16), k => {
    u32(file, stsz + 20 + k * 4)
  })
  assert_eq(sizes, [10, 11, 12, 13, 14])
  assert_eq(file[offset + 21], b'\x03')
  // The decoder configuration is stored verbatim.
  let (avc1, avc1_size) = found["moov/trak/mdia/minf/stbl/stsd/avc1"]
  let avcc = avc1 + 8 + 78
  assert_eq(kind(file, avcc + 4), "avcC")
  assert_eq(file[avcc + 8:avc1 + avc1_size].to_owned(), config)
  assert_eq(u32(file, avc1 + 32), (1920 << 16) | 1080)
}

///|
test "all key frames leave out the sync table" {
  let file = @mp4.mux_h264(
    avc_config=config,
    width=64,
    height=64,
    fps=24.0,
    frames([true, true]),
  )
  assert_false(boxes(file).contains("moov/trak/mdia/minf/stbl/stss"))
}

///|
test "fractional frame rates keep exact durations" {
  let file = @mp4.mux_h264(
    avc_config=config,
    width=64,
    height=64,
    fps=30000.0 / 1001.0,
    frames(Array::make(4, true)),
  )
  let found = boxes(file)
  assert_eq(table(file, found["moov/trak/mdia/minf/stbl/stts"], 2), [[4, 1001]])
  let (mdhd, _) = found["moov/trak/mdia/mdhd"]
  assert_eq(u32(file, mdhd + 20), 30000)
  // A rate with no exact time scale alternates frame durations.
  let file = @mp4.mux_h264(
    avc_config=config,
    width=64,
    height=64,
    fps=7.0 / 3.0,
    frames(Array::make(3, true)),
  )
  let found = boxes(file)
  assert_eq(table(file, found["moov/trak/mdia/minf/stbl/stts"], 2), [
    [1, 38571],
    [1, 38572],
    [1, 38571],
  ])
}

///|
test "invalid input" {
  let try_mux = (keys : Array[Bool], fps : Double) => {
    try
      @mp4.mux_h264(avc_config=config, width=64, height=64, fps~, frames(keys))
      |> ignore
    catch {
      e => "\{e}"
    } noraise {
      _ => "ok"
    }
  }
  inspect(try_mux([], 30.0), content="No samples to mux")
  inspect(
    try_mux([false], 30.0),
    content="The first sample must be a key frame",
  )
  inspect(try_mux([true], 0.0), content="Invalid fps 0")
}
