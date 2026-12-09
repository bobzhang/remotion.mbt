///|
/// Errors raised by Remotion APIs. The variant mirrors the JavaScript error
/// class thrown by the original implementation and carries its message.
#derive(Debug, Eq)
pub(all) suberror RemotionError {
  TypeError(String)
  RangeError(String)
  Error(String)
}

///|
pub impl Show for RemotionError with fn output(self, logger) {
  match self {
    TypeError(m) => logger.write_string("TypeError: \{m}")
    RangeError(m) => logger.write_string("RangeError: \{m}")
    Error(m) => logger.write_string("Error: \{m}")
  }
}

///|
/// The message carried by the error.
pub fn RemotionError::message(self : RemotionError) -> String {
  match self {
    TypeError(m) | RangeError(m) | Error(m) => m
  }
}
