The following bug was reported against the repository in `/work` (jackson-core, the streaming JSON parser and
generator of Jackson 3). Fix it.
Your work is checked with hidden regression tests, together with the repository's existing tests.

---

# Non-blocking parser rejects keyword literal immediately followed by `[` or `{`

The non-blocking (async) byte parser mis-handles a keyword literal (`true` / `false` / `null`) that is immediately followed by `[` or `{` with no whitespace in between.

Tested on the current development branch with JDK 21, using the blocking parsers (`UTF8StreamJsonParser`, `ReaderBasedJsonParser`) as the reference behavior.

Root level — the parsers disagree on whether the input is valid:

Input: `true[1]`

- Blocking: `VALUE_TRUE`, `START_ARRAY`, `VALUE_NUMBER_INT(1)`, `END_ARRAY`, EOF
- `NonBlockingByteArrayJsonParser`: throws `StreamReadException: Unrecognized token 'true': was expecting (JSON String, Number, Array, Object or token 'null', 'true' or 'false' or Number)`

The same happens for `null[]`, `false{}`, `true{}`, `true[`, `null{`, `false[`.

Inside arrays/objects — both reject the input, but the async parser reports the wrong cause and never delivers the literal token:

Input: `[true[1]]`

- Blocking: `START_ARRAY`, `VALUE_TRUE`, then `StreamReadException: Unexpected character ('[' (code 91)): was expecting comma to separate Array entries`
- Async: `START_ARRAY`, then `StreamReadException: Unrecognized token 'true': ...`

The same happens for `[null[]]` and `{"a":true[1]}`.

Notes:

- Does not occur after string or number literals: `"a"[` and `true"a"` behave identically in all parsers.
- The async parser accepts other consecutive root values (`true true`, `"a"null`, `1 2`, `[1][2]`), so this does not look like deliberate single-root enforcement.
- Independent of chunk size: reproduces when fed one byte at a time and when fed in a single call.
- Found by differential testing of the parser implementations against each other over generated and edge-case inputs.

---

Maintainer note: the non-standard numeric tokens accepted with `JsonReadFeature.ALLOW_NON_NUMERIC_NUMBERS`
(`NaN`, `Infinity`, `-Infinity`, ...) have the same problem in the non-blocking parsers (for example `[NaN[1]]`
should give `START_ARRAY`, `VALUE_NUMBER_FLOAT`, then the "was expecting comma to separate Array entries"
error, as with the blocking parsers). Both the `byte[]` and the `ByteBuffer` non-blocking parsers must behave
like the blocking ones, for any feed chunk size.
