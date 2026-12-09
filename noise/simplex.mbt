// Port of the `simplex-noise` 4.0.1 npm package (MIT, Jonas Wagner), which
// @remotion/noise builds on.

///|
let sqrt3 : Double = 3.0.sqrt()

///|
let sqrt5 : Double = 5.0.sqrt()

///|
let f2 : Double = 0.5 * (sqrt3 - 1.0)

///|
let g2 : Double = (3.0 - sqrt3) / 6.0

///|
let f3 : Double = 1.0 / 3.0

///|
let g3 : Double = 1.0 / 6.0

///|
let f4 : Double = (sqrt5 - 1.0) / 4.0

///|
let g4 : Double = (5.0 - sqrt5) / 20.0

///|
let grad3 : FixedArray[Double] = [
  1, 1, 0, -1, 1, 0, 1, -1, 0, -1, -1, 0, 1, 0, 1, -1, 0, 1, 1, 0, -1, -1, 0, -1,
  0, 1, 1, 0, -1, 1, 0, 1, -1, 0, -1, -1,
]

///|
let grad2 : FixedArray[Double] = [
  1, 1, -1, 1, 1, -1, -1, -1, 1, 0, -1, 0, 1, 0, -1, 0, 0, 1, 0, -1, 0, 1, 0, -1,
]

///|
let grad4 : FixedArray[Double] = [
  0, 1, 1, 1, 0, 1, 1, -1, 0, 1, -1, 1, 0, 1, -1, -1, 0, -1, 1, 1, 0, -1, 1, -1,
  0, -1, -1, 1, 0, -1, -1, -1, 1, 0, 1, 1, 1, 0, 1, -1, 1, 0, -1, 1, 1, 0, -1, -1,
  -1, 0, 1, 1, -1, 0, 1, -1, -1, 0, -1, 1, -1, 0, -1, -1, 1, 1, 0, 1, 1, 1, 0, -1,
  1, -1, 0, 1, 1, -1, 0, -1, -1, 1, 0, 1, -1, 1, 0, -1, -1, -1, 0, 1, -1, -1, 0,
  -1, 1, 1, 1, 0, 1, 1, -1, 0, 1, -1, 1, 0, 1, -1, -1, 0, -1, 1, 1, 0, -1, 1, -1,
  0, -1, -1, 1, 0, -1, -1, -1, 0,
]

///|
fn fast_floor(x : Double) -> Int32 {
  @core.to_int32(x.floor())
}

///|
/// `buildPermutationTable`: a 512-entry permutation driven by `random`.
pub fn build_permutation_table(random : () -> Double) -> FixedArray[Int32] {
  let p = FixedArray::make(512, 0)
  for i in 0..<256 {
    p[i] = i
  }
  for i in 0..<255 {
    let r = i + @core.to_int32((random() * (256 - i).to_double()).trunc())
    let aux = p[i]
    p[i] = p[r]
    p[r] = aux
  }
  for i in 256..<512 {
    p[i] = p[i - 256]
  }
  p
}

///|
/// `createNoise2D`: a 2D simplex noise function returning values in [-1, 1].
pub fn create_noise_2d(random : () -> Double) -> (Double, Double) -> Double {
  let perm = build_permutation_table(random)
  let gx = FixedArray::makei(512, fn(i) { grad2[perm[i] % 12 * 2] })
  let gy = FixedArray::makei(512, fn(i) { grad2[perm[i] % 12 * 2 + 1] })
  fn(x, y) {
    let mut n0 = 0.0
    let mut n1 = 0.0
    let mut n2 = 0.0
    let s = (x + y) * f2
    let i = fast_floor(x + s)
    let j = fast_floor(y + s)
    let t = (i + j).to_double() * g2
    let x0 = x - (i.to_double() - t)
    let y0 = y - (j.to_double() - t)
    let (i1, j1) = if x0 > y0 { (1, 0) } else { (0, 1) }
    let x1 = x0 - i1.to_double() + g2
    let y1 = y0 - j1.to_double() + g2
    let x2 = x0 - 1.0 + 2.0 * g2
    let y2 = y0 - 1.0 + 2.0 * g2
    let ii = i & 255
    let jj = j & 255
    let mut t0 = 0.5 - x0 * x0 - y0 * y0
    if t0 >= 0.0 {
      let gi = ii + perm[jj]
      t0 *= t0
      n0 = t0 * t0 * (gx[gi] * x0 + gy[gi] * y0)
    }
    let mut t1 = 0.5 - x1 * x1 - y1 * y1
    if t1 >= 0.0 {
      let gi = ii + i1 + perm[jj + j1]
      t1 *= t1
      n1 = t1 * t1 * (gx[gi] * x1 + gy[gi] * y1)
    }
    let mut t2 = 0.5 - x2 * x2 - y2 * y2
    if t2 >= 0.0 {
      let gi = ii + 1 + perm[jj + 1]
      t2 *= t2
      n2 = t2 * t2 * (gx[gi] * x2 + gy[gi] * y2)
    }
    70.0 * (n0 + n1 + n2)
  }
}

///|
/// `createNoise3D`: a 3D simplex noise function returning values in [-1, 1].
pub fn create_noise_3d(
  random : () -> Double,
) -> (Double, Double, Double) -> Double {
  let perm = build_permutation_table(random)
  let gx = FixedArray::makei(512, fn(i) { grad3[perm[i] % 12 * 3] })
  let gy = FixedArray::makei(512, fn(i) { grad3[perm[i] % 12 * 3 + 1] })
  let gz = FixedArray::makei(512, fn(i) { grad3[perm[i] % 12 * 3 + 2] })
  fn(x, y, z) {
    let s = (x + y + z) * f3
    let i = fast_floor(x + s)
    let j = fast_floor(y + s)
    let k = fast_floor(z + s)
    let t = (i + j + k).to_double() * g3
    let x0 = x - (i.to_double() - t)
    let y0 = y - (j.to_double() - t)
    let z0 = z - (k.to_double() - t)
    let (i1, j1, k1, i2, j2, k2) = if x0 >= y0 {
      if y0 >= z0 {
        (1, 0, 0, 1, 1, 0)
      } else if x0 >= z0 {
        (1, 0, 0, 1, 0, 1)
      } else {
        (0, 0, 1, 1, 0, 1)
      }
    } else if y0 < z0 {
      (0, 0, 1, 0, 1, 1)
    } else if x0 < z0 {
      (0, 1, 0, 0, 1, 1)
    } else {
      (0, 1, 0, 1, 1, 0)
    }
    let x1 = x0 - i1.to_double() + g3
    let y1 = y0 - j1.to_double() + g3
    let z1 = z0 - k1.to_double() + g3
    let x2 = x0 - i2.to_double() + 2.0 * g3
    let y2 = y0 - j2.to_double() + 2.0 * g3
    let z2 = z0 - k2.to_double() + 2.0 * g3
    let x3 = x0 - 1.0 + 3.0 * g3
    let y3 = y0 - 1.0 + 3.0 * g3
    let z3 = z0 - 1.0 + 3.0 * g3
    let ii = i & 255
    let jj = j & 255
    let kk = k & 255
    let corner = fn(
      t : Double,
      gi : Int32,
      x : Double,
      y : Double,
      z : Double,
    ) {
      if t < 0.0 {
        0.0
      } else {
        let t = t * t
        t * t * (gx[gi] * x + gy[gi] * y + gz[gi] * z)
      }
    }
    let n0 = corner(
      0.6 - x0 * x0 - y0 * y0 - z0 * z0,
      ii + perm[jj + perm[kk]],
      x0,
      y0,
      z0,
    )
    let n1 = corner(
      0.6 - x1 * x1 - y1 * y1 - z1 * z1,
      ii + i1 + perm[jj + j1 + perm[kk + k1]],
      x1,
      y1,
      z1,
    )
    let n2 = corner(
      0.6 - x2 * x2 - y2 * y2 - z2 * z2,
      ii + i2 + perm[jj + j2 + perm[kk + k2]],
      x2,
      y2,
      z2,
    )
    let n3 = corner(
      0.6 - x3 * x3 - y3 * y3 - z3 * z3,
      ii + 1 + perm[jj + 1 + perm[kk + 1]],
      x3,
      y3,
      z3,
    )
    32.0 * (n0 + n1 + n2 + n3)
  }
}

///|
/// `createNoise4D`: a 4D simplex noise function returning values in [-1, 1].
pub fn create_noise_4d(
  random : () -> Double,
) -> (Double, Double, Double, Double) -> Double {
  let perm = build_permutation_table(random)
  let gx = FixedArray::makei(512, fn(i) { grad4[perm[i] % 32 * 4] })
  let gy = FixedArray::makei(512, fn(i) { grad4[perm[i] % 32 * 4 + 1] })
  let gz = FixedArray::makei(512, fn(i) { grad4[perm[i] % 32 * 4 + 2] })
  let gw = FixedArray::makei(512, fn(i) { grad4[perm[i] % 32 * 4 + 3] })
  fn(x, y, z, w) {
    let s = (x + y + z + w) * f4
    let i = fast_floor(x + s)
    let j = fast_floor(y + s)
    let k = fast_floor(z + s)
    let l = fast_floor(w + s)
    let t = (i + j + k + l).to_double() * g4
    let x0 = x - (i.to_double() - t)
    let y0 = y - (j.to_double() - t)
    let z0 = z - (k.to_double() - t)
    let w0 = w - (l.to_double() - t)
    let mut rx = 0
    let mut ry = 0
    let mut rz = 0
    let mut rw = 0
    if x0 > y0 {
      rx += 1
    } else {
      ry += 1
    }
    if x0 > z0 {
      rx += 1
    } else {
      rz += 1
    }
    if x0 > w0 {
      rx += 1
    } else {
      rw += 1
    }
    if y0 > z0 {
      ry += 1
    } else {
      rz += 1
    }
    if y0 > w0 {
      ry += 1
    } else {
      rw += 1
    }
    if z0 > w0 {
      rz += 1
    } else {
      rw += 1
    }
    let b = fn(r : Int32, min : Int32) { if r >= min { 1 } else { 0 } }
    let (i1, j1, k1, l1) = (b(rx, 3), b(ry, 3), b(rz, 3), b(rw, 3))
    let (i2, j2, k2, l2) = (b(rx, 2), b(ry, 2), b(rz, 2), b(rw, 2))
    let (i3, j3, k3, l3) = (b(rx, 1), b(ry, 1), b(rz, 1), b(rw, 1))
    let ii = i & 255
    let jj = j & 255
    let kk = k & 255
    let ll = l & 255
    let corner = fn(
      di : Int32,
      dj : Int32,
      dk : Int32,
      dl : Int32,
      off : Double,
    ) {
      // offsets relative to the first corner
      let x = x0 - di.to_double() + off
      let y = y0 - dj.to_double() + off
      let z = z0 - dk.to_double() + off
      let w = w0 - dl.to_double() + off
      let t = 0.6 - x * x - y * y - z * z - w * w
      if t < 0.0 {
        0.0
      } else {
        let gi = ii + di + perm[jj + dj + perm[kk + dk + perm[ll + dl]]]
        let t = t * t
        t * t * (gx[gi] * x + gy[gi] * y + gz[gi] * z + gw[gi] * w)
      }
    }
    let n0 = corner(0, 0, 0, 0, 0.0)
    let n1 = corner(i1, j1, k1, l1, g4)
    let n2 = corner(i2, j2, k2, l2, 2.0 * g4)
    let n3 = corner(i3, j3, k3, l3, 3.0 * g4)
    let n4 = corner(1, 1, 1, 1, 4.0 * g4)
    27.0 * (n0 + n1 + n2 + n3 + n4)
  }
}
