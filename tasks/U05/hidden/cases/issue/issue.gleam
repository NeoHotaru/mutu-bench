// gleam#6181, the issue's reproduction (the `echo` replaced by printing the value).
import report

pub fn main() {
  let value = case <<"a":utf8>> {
    <<_:utf8>> -> 1
    _ -> -1
  }
  report.results("issue", [value])
}
