// Cross-checks the MoonBit number conversions against the JavaScript
// engine's own `parseFloat`, `Number` and `toFixed`.

///|
extern "js" fn host_parse_float(s : String) -> Double =
  #|(s) => Number.parseFloat(s)

///|
extern "js" fn host_number(s : String) -> Double =
  #|(s) => Number(s)

///|
extern "js" fn host_to_fixed_number(x : Double, digits : Int32) -> Double =
  #|(x, d) => Number(x.toFixed(d))

///|
fn same(a : Double, b : Double) -> Bool {
  // Distinguishes -0 from 0 and treats NaN as equal to itself.
  a.reinterpret_as_uint64() == b.reinterpret_as_uint64() ||
  (a.is_nan() && b.is_nan())
}

///|
let tricky_strings : Array[String] = [
  "", " ", "0", "-0", "+0", "1", "-1", "1.", ".5", "-.5", "+.5", "1.e5", "1e", "1e+",
  "1e-", "1e5x", ".e5", ".", "-", "+", "1.5.5", "  42  ", "\t\n7\u{a0}", "Infinity",
  "-Infinity", "+Infinity", "Infinityx", "infinity", "NaN", "0x1f", "0X1F", "0x",
  "-0x10", "0b101", "0o17", "0o8", "0b2", "1_000", "00012", "1e400", "-1e400", "1e-400",
  "4.9e-324", "2.4703282292062327e-324", "2.4703282292062328e-324", "1.7976931348623157e308",
  "1.7976931348623159e308", "9007199254740993", "0.1", "0.30000000000000004", "123456789012345678901234567890",
  "3.14159265358979323846264338327950288", "12px", "-12.5deg", "50%", "1,2", "0x1fffffffffffff1",
  "1e-7", "   -3.5e2 ", "\u{2028}5\u{2029}", "5\u{feff}",
]

///|
test "parse_float and Number match the engine" {
  for s in tricky_strings {
    assert_true(
      same(@core.js_parse_float(s), host_parse_float(s)),
      msg="parseFloat(\{s.escape()}): \{@core.js_parse_float(s)} vs \{host_parse_float(s)}",
    )
    assert_true(
      same(@core.js_number_of_string(s), host_number(s)),
      msg="Number(\{s.escape()}): \{@core.js_number_of_string(s)} vs \{host_number(s)}",
    )
  }
}

///|
test "parse_float matches the engine on random decimals" {
  for i in 0..<3000 {
    let fi = i.to_double()
    let mantissa = @core.random_num(fi) * 2.0e6 - 1.0e6
    let exp = (@core.random_num(fi + 0.5) * 60.0).floor().to_int() - 30
    let s = "\{mantissa}e\{exp}"
    assert_true(same(@core.js_parse_float(s), host_parse_float(s)), msg=s)
  }
}

///|
test "to_fixed_number matches the engine" {
  let specials = [
    0.0, -0.0, 0.5, 1.5, 2.5, -2.5, 0.0005, 1.0005, 1.005, 0.0015, 0.045, -0.0004,
    0.125, 0.375, 1.0e20, 1.0e21, -1.0e21, 123.456, 5.0e-324, @double.infinity, @double.not_a_number,
    0.9995, 99.9995,
  ]
  for x in specials {
    for digits in 0..<=6 {
      assert_true(
        same(
          @core.js_to_fixed_number(x, digits),
          host_to_fixed_number(x, digits),
        ),
        msg="\{x}.toFixed(\{digits})",
      )
    }
  }
  for i in 0..<5000 {
    let fi = i.to_double()
    let x = (@core.random_num(fi) - 0.5) *
      @math.pow(10.0, (@core.random_num(fi + 0.25) * 12.0).floor() - 4.0)
    let digits = (@core.random_num(fi + 0.75) * 8.0).floor().to_int()
    assert_true(
      same(@core.js_to_fixed_number(x, digits), host_to_fixed_number(x, digits)),
      msg="\{x}.toFixed(\{digits})",
    )
  }
}
