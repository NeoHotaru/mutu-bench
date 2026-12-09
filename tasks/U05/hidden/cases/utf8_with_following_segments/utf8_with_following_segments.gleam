// A `_:utf8` discard followed by more segments: the following segments start right after the one
// code point, whatever its encoded length.
import report

fn then_bc(bits: BitArray) -> Int {
  case bits {
    <<_:utf8, "bc":utf8>> -> 1
    _ -> 0
  }
}

fn rest_is_x(bits: BitArray) -> Int {
  case bits {
    <<_:utf8, rest:bytes>> ->
      case rest == <<"x":utf8>> {
        True -> 1
        False -> 2
      }
    _ -> 0
  }
}

fn two_discards_then_byte(bits: BitArray) -> Int {
  case bits {
    <<_:utf8, _:utf8, last>> -> last
    _ -> -1
  }
}

fn assert_rest(bits: BitArray) -> Int {
  let assert <<_:utf8, rest:bits>> = bits
  case rest == <<"!":utf8>> {
    True -> 1
    False -> 2
  }
}

pub fn main() {
  report.results("then_bc", [
    then_bc(<<"abc":utf8>>),
    then_bc(<<"ébc":utf8>>),
    then_bc(<<"😀bc":utf8>>),
    then_bc(<<"abbc":utf8>>),
  ])
  report.results("rest_is_x", [
    rest_is_x(<<"ax":utf8>>),
    rest_is_x(<<"€x":utf8>>),
    rest_is_x(<<"abcdefghx":utf8>>),
  ])
  report.results("two_discards_then_byte", [
    two_discards_then_byte(<<"ab":utf8, 7>>),
    two_discards_then_byte(<<"é😀":utf8, 9>>),
    two_discards_then_byte(<<"abcdefgh":utf8, 5>>),
  ])
  report.results("assert_rest", [
    assert_rest(<<"a!":utf8>>),
    assert_rest(<<"ö!":utf8>>),
  ])
}
