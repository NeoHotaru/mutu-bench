// Prints one line per checked input: "<case> <index> <result>".

@external(erlang, "u05_ffi", "print")
@external(javascript, "./u05_ffi.mjs", "print")
fn print(string: String) -> Nil

@external(erlang, "u05_ffi", "int_to_string")
@external(javascript, "./u05_ffi.mjs", "int_to_string")
fn int_to_string(int: Int) -> String

pub fn results(name: String, values: List(Int)) -> Nil {
  results_loop(name, values, 0)
}

fn results_loop(name: String, values: List(Int), index: Int) -> Nil {
  case values {
    [] -> Nil
    [value, ..rest] -> {
      print(name <> " " <> int_to_string(index) <> " " <> int_to_string(value))
      results_loop(name, rest, index + 1)
    }
  }
}
