// Byte sequences that are not one well-formed UTF-8 code point do not match `<<_:utf8>>`.
import report

fn one_code_point(bits: BitArray) -> Int {
  case bits {
    <<_:utf8>> -> 1
    _ -> 0
  }
}

pub fn main() {
  report.results("invalid", [
    // 8 bytes that are not UTF-8 at all
    one_code_point(<<255, 255, 255, 255, 255, 255, 255, 255>>),
    // overlong encoding of "/"
    one_code_point(<<0xC0, 0xAF>>),
    // a lone continuation byte pair
    one_code_point(<<0x80, 0x80>>),
    // encoded surrogate U+D800
    one_code_point(<<0xED, 0xA0, 0x80>>),
    // above U+10FFFF
    one_code_point(<<0xF4, 0x90, 0x80, 0x80>>),
    // a three byte sequence cut short
    one_code_point(<<0xE2, 0x82>>),
    // a valid one for comparison
    one_code_point(<<0xE2, 0x82, 0xAC>>),
  ])
}
