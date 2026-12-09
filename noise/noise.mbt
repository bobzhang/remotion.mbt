// Port of packages/noise/src/index.ts

///|
/// A noise seed: a string or a number, like Remotion's `seed` argument.
#derive(Eq, Hash, Debug)
pub(all) enum NoiseSeed {
  SeedStr(String)
  SeedNum(Double)
}

///|
fn seed_random(seed : NoiseSeed) -> Double {
  match seed {
    SeedStr(s) => @core.random(s)
    SeedNum(n) => @core.random_num(n)
  }
}

///|
/// FIFO caches of at most ~11 noise functions per dimension, as in Remotion.
priv struct SeedCache[F] {
  map : Map[NoiseSeed, F]
}

///|
fn[F] SeedCache::get_or_create(
  self : SeedCache[F],
  seed : NoiseSeed,
  create : () -> F,
) -> F {
  match self.map.get(seed) {
    Some(f) => f
    None => {
      if self.map.length() > 10 {
        // Map iterates in insertion order: drop the oldest entry.
        match self.map.iter().head() {
          Some((oldest, _)) => self.map.remove(oldest)
          None => ()
        }
      }
      let f = create()
      self.map.set(seed, f)
      f
    }
  }
}

///|
let cache_2d : SeedCache[(Double, Double) -> Double] = { map: Map([]), }

///|
let cache_3d : SeedCache[(Double, Double, Double) -> Double] = { map: Map([]), }

///|
let cache_4d : SeedCache[(Double, Double, Double, Double) -> Double] = {
  map: Map([]),
}

///|
/// `noise2D(seed, x, y)`: deterministic 2D simplex noise in [-1, 1].
///
/// ```mbt check
/// test {
///   assert_eq(@noise.noise_2d(SeedStr("my-seed"), 0.5, 0.5), 0.3071565136272162)
/// }
/// ```
pub fn noise_2d(seed : NoiseSeed, x : Double, y : Double) -> Double {
  let f = cache_2d.get_or_create(seed, fn() {
    create_noise_2d(fn() { seed_random(seed) })
  })
  f(x, y)
}

///|
/// `noise3D(seed, x, y, z)`: deterministic 3D simplex noise in [-1, 1].
pub fn noise_3d(seed : NoiseSeed, x : Double, y : Double, z : Double) -> Double {
  // Remotion seeds 3D/4D noise with `random(seed)` itself (a number).
  let s = SeedNum(seed_random(seed))
  let f = cache_3d.get_or_create(s, fn() {
    create_noise_3d(fn() { seed_random(s) })
  })
  f(x, y, z)
}

///|
/// `noise4D(seed, x, y, z, w)`: deterministic 4D simplex noise in [-1, 1].
pub fn noise_4d(
  seed : NoiseSeed,
  x : Double,
  y : Double,
  z : Double,
  w : Double,
) -> Double {
  let s = SeedNum(seed_random(seed))
  let f = cache_4d.get_or_create(s, fn() {
    create_noise_4d(fn() { seed_random(s) })
  })
  f(x, y, z, w)
}
