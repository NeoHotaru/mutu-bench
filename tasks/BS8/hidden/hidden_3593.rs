// Hidden unit tests for BS8 (ripgrep #3593). These are the two unit tests that fix PR #3602 added to
// the test module of crates/searcher/src/searcher/glue.rs, moved into their own module so the grader
// does not have to replace the candidate's glue.rs. The only change: the KitchenSink output is
// compared without its trailing "byte count:N" line (how far the searcher reads after it has
// stopped reporting is an implementation detail; upstream's comment says so: "The two paths stop at
// different positions, so their byte counts differ").
use crate::{
    searcher::SearcherBuilder,
    testutil::{KitchenSink, RegexMatcher},
};

fn lines_only(sink: &KitchenSink) -> String {
    let got = String::from_utf8(sink.as_bytes().to_vec()).unwrap();
    match got.find("\nbyte count:") {
        Some(i) => got[..i].to_string(),
        None => got,
    }
}

// With `-v -m 2 -A 1`, only the first two non-matching lines are
// matches; the next line that matches the pattern is after-context,
// and the rest of the input must not be printed. This is tested on
// both the slow path (no line terminator on the matcher, so `\Afoo`
// forces line-by-line search) and the fast path (line terminator
// set).
#[test]
fn regression_3593_invert_max_count_after_context() {
    let haystack = b"a\nb\nfoo\nc\nfoo\nd\n";
    let mut searcher = SearcherBuilder::new()
        .line_number(true)
        .invert_match(true)
        .max_matches(Some(2))
        .after_context(1)
        .build();

    // Slow path.
    let matcher = RegexMatcher::new(r"\Afoo");
    let mut sink = KitchenSink::new();
    searcher.search_slice(&matcher, haystack, &mut sink).unwrap();
    assert_eq!(lines_only(&sink), "1:0:a\n2:2:b\n3-4-foo\n");

    // Fast path.
    let mut matcher = RegexMatcher::new(r"\Afoo");
    matcher.set_line_term(Some(grep_matcher::LineTerminator::byte(b'\n')));
    let mut sink = KitchenSink::new();
    searcher.search_slice(&matcher, haystack, &mut sink).unwrap();
    assert_eq!(lines_only(&sink), "1:0:a\n2:2:b\n3-4-foo\n");
}

// The second trigger in that issue needs the match limit to fall at
// the end of one read buffer with after-context still owed. This
// simulates a pipe delivering the input in two reads.
#[test]
fn regression_3593_invert_max_count_after_context_chunks() {
    use std::io;

    /// A reader that yields its input in fixed chunks, simulating a
    /// pipe that delivers data in multiple reads. It keeps the
    /// remainder of a chunk for the next `read` call when the caller's
    /// buffer is smaller than the chunk, as a correct `Read`
    /// implementation must.
    struct ChunkReader {
        chunks: Vec<&'static [u8]>,
        index: usize,
        pos: usize,
    }

    impl io::Read for ChunkReader {
        fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
            if self.index >= self.chunks.len() {
                return Ok(0);
            }
            let chunk = self.chunks[self.index];
            let remaining = &chunk[self.pos..];
            let n = std::cmp::min(buf.len(), remaining.len());
            buf[..n].copy_from_slice(&remaining[..n]);
            self.pos += n;
            if self.pos >= chunk.len() {
                self.index += 1;
                self.pos = 0;
            }
            Ok(n)
        }
    }

    let matcher = RegexMatcher::new("NEEDLE");
    let mut sink = KitchenSink::new();
    let mut searcher = SearcherBuilder::new()
        .line_number(true)
        .invert_match(true)
        .max_matches(Some(1))
        .after_context(1)
        .build();
    let reader = ChunkReader {
        chunks: vec![b"a\n", b"NEEDLE\nb\nc\nd\n"],
        index: 0,
        pos: 0,
    };
    searcher.search_reader(&matcher, reader, &mut sink).unwrap();
    assert_eq!(lines_only(&sink), "1:0:a\n2-2-NEEDLE\n");
}
