# Matching on `<<_:utf8>>` takes wrong branch on JavaScript target

This is an open issue in the Gleam repository (the Gleam compiler; Rust workspace in `/work`). The
issue thread follows as it reads today, with each commenter's role instead of their name.

---

**Issue (opened by a contributor, 2026-08-15; labels: help wanted, high priority)**

Given this code:

```gleam
pub fn main() {
  echo case <<"a":utf8>> {
    <<_:utf8>> -> 1
    _ -> -1
  }
}
```

It yields different results on Erlang vs JavaScript:

```bash
/app $ gleam run -terl
src/app.gleam:2
1

/app $ gleam run -tjs
src/app.gleam:2
-1
```

Looking at the generated JavaScript:
```js
export function main() {
  let _block;
  let $ = toBitArray([stringBits("a")]);
  if ($.bitSize === 64) {
    _block = 1;
  } else {
    _block = -1;
  }
  return echo(_block, undefined, "src/app.gleam", 2);
}
```

The bitSize of "a" is actually `8` and not 64. So for a wildcard it seems that there needs to be a better way to match `:utf8` on JavaScript.

Gleam v1.18.1

---

**Maintainer (lead, 2026-08-18):**

Thank you!

---

**Maintainer (core team, 2026-08-18):**

This one is tricky because it will depend on the value being matched and discarded. In Erlang, this is somewhat free with `<<_/utf8>>`, but in JavaScript it will require inspecting the value to see how much to pull off.

---

**Contributor (the issue's author, 2026-08-18):**

> This one is tricky because it will depend on the value being matched and discarded. In Erlang, this is somewhat free with `<<_/utf8>>`, but in JavaScript it will require inspecting the value to see how much to pull off.

So we would need to add a helper function to inspect the size of the value?

```js
export function main() {
  let _block;
  let $ = toBitArray([stringBits("a")]);
  let size = utf8Size($);

  if ($.bitSize === size) {
    _block = 1;
  } else {
    _block = -1;
  }
  return echo(_block, undefined, "src/app.gleam", 2);
}
```

Based on the unicode spec, this would implement something like this table? https://www.unicode.org/versions/Unicode17.0.0/core-spec/chapter-3/#G27506

(The comment includes a screenshot of that table, Unicode Table 3-7, "Well-Formed UTF-8 Byte Sequences":)

| Code Points | First Byte | Second Byte | Third Byte | Fourth Byte |
| --- | --- | --- | --- | --- |
| U+0000..U+007F | 00..7F | | | |
| U+0080..U+07FF | C2..DF | 80..BF | | |
| U+0800..U+0FFF | E0 | A0..BF | 80..BF | |
| U+1000..U+CFFF | E1..EC | 80..BF | 80..BF | |
| U+D000..U+D7FF | ED | 80..9F | 80..BF | |
| U+E000..U+FFFF | EE..EF | 80..BF | 80..BF | |
| U+10000..U+3FFFF | F0 | 90..BF | 80..BF | 80..BF |
| U+40000..U+FFFFF | F1..F3 | 80..BF | 80..BF | 80..BF |
| U+100000..U+10FFFF | F4 | 80..8F | 80..BF | 80..BF |

So roughly:

```js
function utf8Size(bytes) {
  const first = bytes[0]

  // U+0000..U+007F
  if (first <= 0x7F) {
    return 1;
  }

  const second = bytes[1];

  // U+0080..U+07FF
  if (first >= 0xC2 && first <= 0xDF && second >= 0x80 && second <= 0xBF) {
    return 2;
  }

  const third = bytes[2];

  // U+0800..U+0FFF
  if (first === 0xE0 && second >= 0xA0 && second <= 0xBF && third >= 0x80 && third <= 0xBF) {
    return 3;
  }

  // and so on...
}
```

---

**Maintainer (core team, 2026-08-18):**

Yes, also I suspect the same bug exists for `/utf16` and `/utf32`. The compiler already rejects `utf8_codepoint` on JS so this may be a case where the answer is it isn't intended to be supported on JS, but I'd defer to the lead maintainer.

---

**Contributor (the issue's author, 2026-08-18):**

Yeah I just confirmed that it also happens for `utf16` and `utf32`. As in the same bug happens.

---

**Maintainer (lead, 2026-08-19):**

How much code is required for these helpers?

If there's some existing way to do this in the JavaScript stdlib that would be ideal.

---

**Contributor (the issue's author, 2026-08-19):**

> How much code is required for these helpers?
> 
> If there's some existing way to do this in the JavaScript stdlib that would be ideal.

I went on searching a few threads and posts on the internet for this and checked out some Browser and Node supported APIs.

The "native" JavaScript way seems to be `TextDecoder`, but it does not support `utf32`. It could be used in combination with the `{ fatal: true }` option: `new TextDecoder("utf-8", { fatal: true })`. If `decode` fails, we know it to be not utf8.

Custom helper functions for `utf8`, `utf16` and `utf32` would be <100 LOC together if each gets their own `size` method like I've sketched out before.

This pre ChatGPT post had the same idea with the utf8 byte table: https://emnudge.dev/blog/utf-8/
It does some clever more efficient bit shifting instead of the `if` statements to check the byte length.

The `utf8BitSize` helper method could essentially look like this using the gleam JS API:

```js
export function utf8BitSize(bits) {
  const a = bits.byteAt(0);
  if (a === undefined) return 0;

  if (a <= 0x7f) {
    return 8;
  }

  const b = bits.byteAt(1);

  if (a >= 0xc2 && a <= 0xdf && b >= 0x80 && b <= 0xbf) {
    return 16;
  }

  const c = bits.byteAt(2);

  if (
    ((a === 0xe0 && b >= 0xa0 && b <= 0xbf) ||
      (a >= 0xe1 && a <= 0xec && b >= 0x80 && b <= 0xbf) ||
      (a === 0xed && b >= 0x80 && b <= 0x9f) ||
      (a >= 0xee && a <= 0xef && b >= 0x80 && b <= 0xbf)) &&
    c >= 0x80 &&
    c <= 0xbf
  ) {
    return 24;
  }

  const d = bits.byteAt(3);

  if (
    ((a === 0xf0 && b >= 0x90 && b <= 0xbf) ||
      (a >= 0xf1 && a <= 0xf3 && b >= 0x80 && b <= 0xbf) ||
      (a === 0xf4 && b >= 0x80 && b <= 0x8f)) &&
    c >= 0x80 &&
    c <= 0xbf &&
    d >= 0x80 &&
    d <= 0xbf
  ) {
    return 32;
  }

  return 0;
}
```

---

**Maintainer (lead, 2026-08-22):**

I suppose for UTF32 we have no other option, but for 8 and 16 we we'll need to compare the manual and the TextDecoder approaches.

---

**Contributor (the issue's author, 2026-08-26):**

I have been working on a fix, but familiarizing myself with the compiler of Gleam is taking quite a while.

While I was working on it, I realized that the scope is creeping up to be quite large, since we have to consider bit array patterns where the wild card is not the last segment, but in the front / middle:

```gleam
case <<"abc":utf8>> {
    <<_:utf8, "bc":utf8>> -> "yes!"
    _ -> "nope"
  }
```

Produces this `if` statement:
```js
  if (
    $.bitSize >= 64 &&
    $.bitSize === 80 &&
    $.byteAt(8) === 98 && $.byteAt(9) === 99
  ) {
  // ...
}
```

Which will require a few more helper functions to check slice size and offsets.

Would this apply to this issue and we update the title to match the scope? Or rather make a new issue?

---

**Maintainer (lead, 2026-08-26):**

Sorry, I'm not sure what you're highlighting here. Could you expand on that?

---

**Contributor (the issue's author, 2026-08-26):**

> Sorry, I'm not sure what you're highlighting here. Could you expand on that?

Yeah! So the case right now is exactly one discard bit array pattern: `<<_:utf8>>`.

It just came to me, that you can match on *multiple* patterns, like so: `<<_:utf8, "a":utf8>>` and I don't think the issue title reflects that yet. If we want to scope this issue only to the single discard case, then I would create a new issue for the other one.

---

**Contributor (the issue's author, 2026-09-02):**

I've developed an approach for JavaScript in a dedicated repo that uses the Gleam JS prelude and validates UTF segments by implementing the byte check from the RFC.
Platform native APIs are not enough for us, because they can't actually tell us how many bytes the segment contains. `TextDecoder` can only give us a binary valid / invalid value and is not going to be very performant on the unhappy paths.

Here is the repo which contains more details in the README, good test coverage, benchmarking and the actual implementation: https://github.com/daniellionel01/utf.js. It also contains implementations for supporting the `:utf8_codepoint` patterns, but that is not the scope for this issue.

I will go ahead and draft a PR in the next couple of days then!

---

**Contributor (2026-09-16):**

Is there a reason to use [DataView](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/DataView) for utf-32?
Because, for example, there is [getUint32](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/DataView/getUint32) which also accepts endianness argument. It does throw an error, but probably can check length before using the method.

Also there is this trick for checking unicode codepoint validness:
https://doc.rust-lang.org/src/core/char/convert.rs.html#280
And I believe it will be something like this in JS:
```js
if ((i ^ 0xD800 - 0x800) >>> 0) >= ((0x110000 - 0x800) >>> 0) {
  return error /* or something */
} else {
  return i
}
```
Maybe worth checking too?

---

**Contributor (the issue's author, 2026-09-17):**

> Is there a reason to use [DataView](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/DataView) for utf-32? Because, for example, there is [getUint32](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/DataView/getUint32) which also accepts endianness argument. It does throw an error, but probably can check length before using the method.
> 
> Also there is this trick for checking unicode codepoint validness: https://doc.rust-lang.org/src/core/char/convert.rs.html#280 And I believe it will be something like this in JS:
> 
> if ((i ^ 0xD800 - 0x800) >>> 0) >= ((0x110000 - 0x800) >>> 0) {
>   return error /* or something */
> } else {
>   return i
> }
> Maybe worth checking too?

I'm not sure we need `DataView` since we're using `BitArray` from the Gleam prelude for a unified API. The trick for the unicode validity is definitely worth checking out, thank you!

---

## Your task

Fix this bug in the Gleam compiler in `/work`. The fix is checked by hidden regression tests and by the
project's existing tests (`cargo test --workspace` and the language test project in `test/language` on
every target and runtime), which must keep passing. The workspace is pre-built (the compiler is at
`target/debug/gleam`; `cargo test --workspace --no-run` was run), Erlang/OTP 29, Node.js, Deno and Bun
are installed, and everything works offline. The linked web pages and repositories are not available.
