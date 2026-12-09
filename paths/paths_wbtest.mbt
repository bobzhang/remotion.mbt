///|
test "cut-instruction: Cut L instruction" {
  let result = cut_instruction(L(x=100, y=100), { x: 0, y: 0, }, 0.5)
  assert_eq(result, L(x=50, y=50))
}

///|
test "round_to_15_significant_digits matches Number(x.toPrecision(15))" {
  // Expected values computed with Node.js
  assert_eq(
    round_to_15_significant_digits(0.30000000000000004).to_string(),
    "0.3",
  )
  assert_eq(
    round_to_15_significant_digits(-79.20000000000005).to_string(),
    "-79.2",
  )
  assert_eq(
    round_to_15_significant_digits(79.20000000000005).to_string(),
    "79.2",
  )
  assert_eq(round_to_15_significant_digits(1.0000000000000002).to_string(), "1")
  assert_eq(
    round_to_15_significant_digits(123456.78901234567).to_string(),
    "123456.789012346",
  )
  assert_eq(round_to_15_significant_digits(0.000001).to_string(), "0.000001")
  assert_eq(round_to_15_significant_digits(0.9999999999999999).to_string(), "1")
  assert_eq(round_to_15_significant_digits(1.0e21).to_string(), "1e+21")
  assert_eq(round_to_15_significant_digits(5.0e-324).to_string(), "5e-324")
  assert_eq(
    round_to_15_significant_digits(1.7976931348623157e308).to_string(),
    "Infinity",
  )
  assert_eq(
    round_to_15_significant_digits(2.5000000000000004).to_string(),
    "2.5",
  )
  assert_eq(
    round_to_15_significant_digits(1234567890123456800.0).to_string(),
    "1234567890123460000",
  )
}
