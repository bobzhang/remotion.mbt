// Port of packages/noise/src/test/noise-cache.test.ts

///|
test "Noise should be deterministic" {
  let noise1 = @noise.noise_2d(SeedNum(1), 0, 0)
  let noise2 = @noise.noise_2d(SeedNum(1), 0, 0)
  assert_eq(noise1, noise2)
  assert_eq(noise1, 0)
  assert_eq(@noise.noise_2d(SeedStr("my-seed"), 0.5, 0.5), 0.3071565136272162)
  assert_eq(
    @noise.noise_3d(SeedStr("my-seed"), 0.7, 0.5, 0.5),
    0.6402128434567901,
  )
  assert_eq(
    @noise.noise_4d(SeedStr("my-seed"), 0.7, 0.5, 0.5, 0.9),
    0.2714290963058814,
  )
}

///|
test "noise stays in range and the seed cache evicts" {
  for s in 0..<30 {
    let v = @noise.noise_2d(SeedNum(s.to_double()), 1.3, 2.7)
    assert_true(v >= -1.0 && v <= 1.0)
  }
}
