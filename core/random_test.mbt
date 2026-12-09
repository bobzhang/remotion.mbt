// Port of packages/core/src/test/random.test.ts

///|
test "Should support negative random numbers > test with -1" {
  assert_eq(@core.random_num(-1), @core.random_num(-1))
}

///|
test "Should support negative random numbers > test with -2" {
  assert_eq(@core.random_num(-2), @core.random_num(-2))
}

///|
test "Should support negative random numbers > different seeds should be different randoms" {
  assert_not_eq(@core.random_num(-2), @core.random_num(-1))
}

///|
test "Random should be deterministic" {
  assert_eq(@core.random_num(1), @core.random_num(1))
  assert_eq(@core.random_num(2), @core.random_num(2))
  assert_not_eq(@core.random_num(2), @core.random_num(1))
  assert_not_eq(@core.random_unseeded(), @core.random_unseeded())
}

///|
const RANDOM_ITEM_COUNT : Int32 = 100000

///|
let random_mapped : Ref[Array[Double]?] = { val: None, }

///|
fn random_uniform_sample() -> Array[Double] {
  match random_mapped.val {
    Some(m) => m
    None => {
      let m = Array::makei(RANDOM_ITEM_COUNT, fn(i) {
        @core.random_num(i.to_double())
      })
      random_mapped.val = Some(m)
      m
    }
  }
}

///|
test "Random should be uniform > test if average is around 0.5" {
  let mapped = random_uniform_sample()
  let average = mapped.fold(init=0.0, fn(a, b) { a + b }) /
    mapped.length().to_double()
  assert_true(average < 0.51)
  assert_true(average > 0.49)
}

///|
fn random_ten_percent_sections() -> Array[Int32] {
  let mapped = random_uniform_sample()
  let sections = []
  let step_interval = 0.1
  let mut current_step = 0.0
  while current_step < 0.999999 {
    let lo = current_step
    let count = mapped.filter(fn(m) { m >= lo && m <= lo + step_interval })
    sections.push(count.length())
    current_step += step_interval
  }
  sections
}

///|
fn check_random_section(index : Int32) -> Unit raise {
  let sections = random_ten_percent_sections()
  assert_eq(sections.length(), 10)
  let accuracy = 0.005
  let step_interval = 0.1
  let n = sections[index].to_double()
  let item_count = RANDOM_ITEM_COUNT.to_double()
  assert_true(n < item_count * (step_interval + accuracy))
  assert_true(n > item_count * (step_interval - accuracy))
}

///|
test "Random should be uniform > section 0 should contain around 10000 entries" {
  check_random_section(0)
}

///|
test "Random should be uniform > section 1 should contain around 10000 entries" {
  check_random_section(1)
}

///|
test "Random should be uniform > section 2 should contain around 10000 entries" {
  check_random_section(2)
}

///|
test "Random should be uniform > section 3 should contain around 10000 entries" {
  check_random_section(3)
}

///|
test "Random should be uniform > section 4 should contain around 10000 entries" {
  check_random_section(4)
}

///|
test "Random should be uniform > section 5 should contain around 10000 entries" {
  check_random_section(5)
}

///|
test "Random should be uniform > section 6 should contain around 10000 entries" {
  check_random_section(6)
}

///|
test "Random should be uniform > section 7 should contain around 10000 entries" {
  check_random_section(7)
}

///|
test "Random should be uniform > section 8 should contain around 10000 entries" {
  check_random_section(8)
}

///|
test "Random should be uniform > section 9 should contain around 10000 entries" {
  check_random_section(9)
}

///|
test "Random should be uniform > test for average distance" {
  let mapped = random_uniform_sample()
  let mut total = 0.0
  for i in 1..<mapped.length() {
    total += (mapped[i] - mapped[i - 1]).abs()
  }
  let average_distance = total / (mapped.length() - 1).to_double()
  assert_true(average_distance > 0.3)
}

///|
test "Random string should be uniform" {
  let alphabet = "abcdefghijlkmnopqrstuvwxyz0123456789"
  let array = Array::makei(alphabet.length(), fn(i) {
    @core.random(alphabet[i:i + 1].to_owned())
  })
  let average = array.fold(init=0.0, fn(a, b) { a + b }) /
    array.length().to_double()
  assert_true(average < 0.55)
  assert_true(average > 0.45)
}
