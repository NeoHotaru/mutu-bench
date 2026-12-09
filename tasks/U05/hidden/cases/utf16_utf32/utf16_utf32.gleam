// The same discard with the `utf16` and `utf32` segment types (big and little endian).
import report

fn utf16(bits: BitArray) -> Int {
  case bits {
    <<_:utf16>> -> 1
    _ -> 0
  }
}

fn utf16_little(bits: BitArray) -> Int {
  case bits {
    <<_:utf16-little>> -> 1
    _ -> 0
  }
}

fn utf32(bits: BitArray) -> Int {
  case bits {
    <<_:utf32>> -> 1
    _ -> 0
  }
}

fn utf32_little(bits: BitArray) -> Int {
  case bits {
    <<_:utf32-little>> -> 1
    _ -> 0
  }
}

pub fn main() {
  report.results("utf16", [
    utf16(<<"a":utf16>>),
    utf16(<<"€":utf16>>),
    utf16(<<"😀":utf16>>),
    utf16(<<"ab":utf16>>),
    utf16(<<"abcd":utf16>>),
  ])
  report.results("utf16_little", [
    utf16_little(<<"a":utf16-little>>),
    utf16_little(<<"😀":utf16-little>>),
    utf16_little(<<"abcd":utf16-little>>),
  ])
  report.results("utf32", [
    utf32(<<"a":utf32>>),
    utf32(<<"😀":utf32>>),
    utf32(<<"ab":utf32>>),
  ])
  report.results("utf32_little", [
    utf32_little(<<"€":utf32-little>>),
    utf32_little(<<"ab":utf32-little>>),
  ])
}
