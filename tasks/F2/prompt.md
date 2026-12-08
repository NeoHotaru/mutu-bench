The following feature was requested for ripgrep (`rg`), whose repository is checked out in `/work`. Implement it.

---

# Add `--in`/`--in0` options to read input paths from files or stdin

Add `--in` and `--in0` command-line options, which read files or directories to be searched from their
arguments, as if they were specified on the command line. The value `-` means the list of files should be read
from stdin.

e.g. having a file `files.txt` with the following content:

```
foo.txt
bar.txt
```

Then running `rg pattern --in files.txt` is *equivalent* to running `rg pattern foo.txt bar.txt`.

`--in` reads from a text file (supporting LF and CRLF line terminators), while `--in0` reads from a
null-delimited file. Both flags can be used multiple times, and take their value as the next argument or after
`=` (`--in files.txt`, `--in=files.txt`).

These features are designed for reusing input files and ripgrep calls chaining, such as:

```bash
$ rg foo -l | rg bar --in=- -l | rg baz --in=-
$ rg foo -l0 | rg bar --in0=- -l0 | rg baz --in0=-
```

These commands will find all the files that contain `foo`, `bar` and `baz`, and will highlight all of the `baz`
matches, with headings and line numbers. The second one is equivalent to:

```bash
rg -0l foo | xargs -0 rg bar -0l | xargs -0 rg baz
```

Behaviour:

- Everything read from an input file is interpreted as if it were a command-line argument: relative paths are
  relative to the current working directory (as with `xargs`), not to the input file. The last path does not need
  a terminator.
- The paths are searched as if they were passed as positional arguments in the same order as they are in the
  file, and in the order of the `--in`/`--in0` flags relative to the other positional path arguments on the
  command line. For example, `rg pat a --in list b` with `list` containing `x` and `y` searches `a`, `x`, `y`,
  `b`, in that order.
- This implies the exit code will always be 2 if there's any non-existent path in an input file. An input file
  that does not exist or cannot be read is an error too.
- If a file passed to `--in` contains a NUL byte, it's almost certainly an error, and is reported as such.
- When `--in`/`--in0` are used and no path is given on the command line, ripgrep searches only the paths read
  from the input files; if they contain no path at all, that is an error (ripgrep does not fall back to
  searching the current directory or stdin).
- Stdin can be consumed only once per invocation: by `-f/--file -`, by `--in -` or `--in0 -`, or by searching it
  (a `-` path, given on the command line or listed in an input file). Any combination that would consume stdin a
  second time is an error, and so is giving the `-` path more than once.

Errors are reported like ripgrep's other errors, with exit code 2.

Your work is checked with hidden tests of ripgrep's command-line behaviour, and the existing tests must keep
passing.
