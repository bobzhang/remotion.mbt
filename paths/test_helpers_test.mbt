///|
/// Returns the message of the `PathError` raised by `f`, or `"no error"`.
fn error_message(f : () -> Unit raise) -> String {
  try f() catch {
    @paths.PathError(msg) => msg
    e => "other error: \{e}"
  } noraise {
    _ => "no error"
  }
}

///|
/// Jest's `toBeCloseTo(expected, num_digits)`.
#callsite(autofill(loc))
fn assert_close(
  actual : Double,
  expected : Double,
  num_digits~ : Int32 = 2,
  loc~ : SourceLoc,
) -> Unit raise {
  let tolerance = @math.pow(10.0, -num_digits.to_double()) / 2.0
  if !((actual - expected).abs() < tolerance) {
    fail(
      "expected \{actual} to be close to \{expected} (\{num_digits} digits)",
      loc~,
    )
  }
}

///|
fn point_str(p : @paths.Point?) -> String {
  match p {
    None => "None"
    Some(p) => "\{p.x},\{p.y}"
  }
}

///|
fn evolve_str(e : @paths.EvolvedPath) -> String {
  "\{e.stroke_dasharray}/\{e.stroke_dashoffset}"
}

///|
fn index_str(i : @paths.InstructionAtLength) -> String {
  "\{i.index}/\{i.length_into_instruction}"
}
