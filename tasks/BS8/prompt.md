The following bug was reported against the repository in `/work` (ripgrep and its library crates). Fix it.
Your work is checked with hidden regression tests, together with the repository's existing tests.

---

# `-v -m N -A k` prints every remaining line as a match when the search takes the slow path or crosses a buffer

### What version of ripgrep are you using?

ripgrep 15.2.0 (features:+pcre2, simd:+NEON). The code is the same on master, in grep-searcher 0.1.17.

### How did you install ripgrep?

Homebrew. Found through grep-searcher used as a library.

### What operating system are you using ripgrep on?

macOS 27.0.1 (Apple silicon).

### Describe your bug.

With `--invert-match`, `--max-count N` and `--after-context`, ripgrep should
print N lines and then their after-context. In some cases it prints every
remaining line of the input instead, each one as a match, including lines
that match the pattern. There are two triggers: a pattern with a haystack
anchor (`\A`, `\z`), which takes the slow line-by-line path, and, on the
fast path, a limit that falls at the end of one read buffer while
after-context is still owed.

### What are the steps to reproduce the behavior?

```
$ printf 'a\nb\nfoo\nc\nfoo\nd\n' > h.log
$ rg -n -v -m 2 -A 1 '\Afoo' h.log
```

and, for the buffer case, a pipe that delivers the input in two reads:

```
$ python3 -c "
import sys, time
sys.stdout.write('a\n'); sys.stdout.flush(); time.sleep(0.3)
sys.stdout.write('NEEDLE\nb\nc\nd\n')" | rg -n -v -m 1 -A 1 NEEDLE
```

### What is the actual behavior?

```
$ rg --debug --no-ignore -n -v -m 2 -A 1 '\Afoo' h.log
rg: DEBUG|rg::flags::config|crates/core/flags/config.rs:19: RIPGREP_CONFIG_PATH environment variable is not set, therefore not reading any config file
rg: DEBUG|rg::flags::parse|crates/core/flags/parse.rs:97: no extra arguments found from configuration file
rg: DEBUG|rg::flags::hiargs|crates/core/flags/hiargs.rs:954: read CWD from environment: /tmp/x
rg: DEBUG|rg::flags::hiargs|crates/core/flags/hiargs.rs:1092: number of paths given to search: 1
rg: DEBUG|rg::flags::hiargs|crates/core/flags/hiargs.rs:1103: is_one_file? true
rg: DEBUG|rg::flags::hiargs|crates/core/flags/hiargs.rs:1288: hyperlink format: ""
rg: DEBUG|rg::flags::hiargs|crates/core/flags/hiargs.rs:175: using 1 thread(s)
rg: DEBUG|grep_regex::literal|crates/regex/src/literal.rs:116: extracted fast line regex: "(?:foo)"
1:a
2:b
3:foo
4:c
5:foo
6:d
```

Lines 3 and 5 match `\Afoo` but are printed as matches, and the search goes
on past the after-context to the end of the file. The pipe case prints:

```
1:a
2:NEEDLE
3:b
```

`NEEDLE` comes out as a match, and line 3 is past the one line of
after-context.

### What is the expected behavior?

The output that `rg -n -v -m 2 -A 1 'foo' h.log` gives on the same file:

```
1:a
2:b
3-foo
```

and for the pipe, `1:a` then `2-NEEDLE`.

### Why it matters

A tool that uses grep-searcher on decompressed streams, where buffer boundaries are everywhere, printed
whole log files for `-v -m 1 -A 1`. It works around the problem in its own sink for this flag combination.
