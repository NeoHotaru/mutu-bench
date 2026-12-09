// A `<<_:utf8>>` discard matches exactly one UTF-8 encoded code point of 1 to 4 bytes, for values only
// known at run time, in `case` and in `let assert`.
import report

fn one_code_point(bits: BitArray) -> Int {
  case bits {
    <<_:utf8>> -> 1
    _ -> 0
  }
}

fn one_code_point_after_tag(bits: BitArray) -> Int {
  case bits {
    <<0, _:utf8>> -> 10
    <<1, _:utf8>> -> 11
    _ -> 0
  }
}

fn assert_one(bits: BitArray) -> Int {
  let assert <<_:utf8>> = bits
  1
}

pub fn main() {
  report.results("one_code_point", [
    one_code_point(<<"z":utf8>>),
    one_code_point(<<"é":utf8>>),
    one_code_point(<<"€":utf8>>),
    one_code_point(<<"😀":utf8>>),
    one_code_point(<<"ab":utf8>>),
    one_code_point(<<"abcdefgh":utf8>>),
    one_code_point(<<"éé":utf8>>),
    one_code_point(<<>>),
  ])
  report.results("one_code_point_after_tag", [
    one_code_point_after_tag(<<0, "q":utf8>>),
    one_code_point_after_tag(<<1, "€":utf8>>),
    one_code_point_after_tag(<<0, "1234567":utf8>>),
    one_code_point_after_tag(<<1, "qq":utf8>>),
  ])
  report.results("assert_one", [
    assert_one(<<"ж":utf8>>),
    assert_one(<<"🎉":utf8>>),
  ])
}
