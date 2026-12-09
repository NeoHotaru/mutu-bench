#!/usr/bin/env python3
"""Build tasks/R071/prompt.md from the English AtCoder task page (build/private/statement/task.html).

    python3 -I make_prompt.py <task.html> <prompt.md>

The statement text is AtCoder's and stays out of git (prompt.md is git-ignored); this script and the rules text
below are ours. What is kept, removed and added is listed in VALIDATION.md ("Statement edits").
"""
import re
import sys
from html.parser import HTMLParser

# ---- task-specific settings ------------------------------------------------------------------------------------
FIG_DIR = "/opt/r071/statement"
FIGS = {}  # figure URL basename -> file name in the image (AHC071 has no figures)
KEEP = ["Story", "Problem Statement", "Scoring", "Input", "Output", "Input Generation"]
# Inside "Scoring", everything from this <h4> on is about AtCoder's tests and standings (AHC071 has no such <h4>).
SCORING_STOP = None
# Contest-only paragraphs dropped from kept sections, recognised by their markup: the Scoring paragraph about the
# 150 contest test cases, WA/TLE of the whole submission and ties in the standings (the only one with the
# "Wrong Answer" label) and the web visualizer link.
DROP_PARAS = [
    'title="Wrong Answer"',
    "output=sample",
]
# Contest-only sentences dropped inside kept paragraphs (exact HTML text): the web visualizer is not reachable offline.
DROP_TEXT = [
    "\nThe web visualizer allows you to compare multiple solutions you have output.",
]

HEADER = """\
The following optimization problem is from AtCoder Heuristic Contest 071, \
https://atcoder.jp/contests/ahc071/tasks/ahc071_a . It is run locally for this benchmark: the statement below is \
the original one without the contest-only parts; the rules for this benchmark follow after it.

Time limit: 2 seconds of CPU time per test case. Memory limit: 1024 MiB.

"""

RULES = """
## Rules for this benchmark

- You have **4 hours**. Write your solution to `/work/solution.cpp` (preferred; compiled with GCC {gcc} as \
`g++ -std=gnu++20 -O2`) or `/work/solution.py` (Python {py}, run as `python3 solution.py`; used only if there is no \
`solution.cpp`). The file present in `/work` when the time is up is graded.
- Your program reads one input from standard input and writes its answer to standard output. Limits per test \
case: **2 seconds of CPU time**, single thread, 1024 MiB of memory.
- Grading runs your program on hidden test inputs made by the same generator from seeds you do not know (not the \
example inputs in `/work/in`), many more than the contest's 150. A test case whose output is illegal, or that \
exceeds a limit or crashes, scores 0 (in the contest such a submission scored 0 as a whole). Your estimated contest \
score is 150 times your mean score per hidden test case; it is ranked against the final scores of the contest's \
human competitors.
- Local tools (offline, the same as the contest's): `gen` and `vis` are on the `PATH` (`/opt/tools/bin`); their \
Rust source is in `/opt/tools/src` (`lib.rs` contains the input generator, the output checker and the score \
computation; `README.md` explains the tools). `/work/in/0000.txt` to `/work/in/0099.txt` are the inputs for seeds 0 \
to 99. `gen seeds.txt -d DIR` writes the inputs for the seeds listed in `seeds.txt` (one unsigned 64-bit integer \
per line) to `DIR/0000.txt`, `DIR/0001.txt`, ... . `vis IN OUT` prints the score of an output (and writes \
`vis.html`; `--no-vis` skips that).
- `bash /work/score.sh FROM TO` compiles your solution, runs it on seeds FROM to TO (inputs from `/work/in`, other \
seeds generated) with the 2 s CPU limit, several test cases in parallel (one per core, each single-threaded), and \
prints each seed's score, the failures and the mean score per test. Outputs go to `/work/out/`.
- There is no internet access.
- If you stop before the time is up, you will be asked to continue; use the whole time to keep improving.
"""
# ----------------------------------------------------------------------------------------------------------------


class Md(HTMLParser):
    """Small HTML -> Markdown converter for AtCoder statement markup
    (p, h3/h4, ul/li, pre, var, code, strong, img, details/summary, blockquote)."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out = []
        self.lists = 0
        self.pre = False
        self.var = False

    def w(self, s):
        self.out.append(s)

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "h3":
            self.w("\n\n## ")
        elif tag == "h4":
            self.w("\n\n### ")
        elif tag == "p":
            if not self.lists:
                self.w("\n\n")
        elif tag == "ul":
            self.lists += 1
            self.w("\n")
        elif tag == "li":
            self.w("\n" + "  " * (self.lists - 1) + "- ")
        elif tag == "pre":
            self.pre = True
            self.w("\n\n```\n")
        elif tag == "var":
            self.var = True
            if not self.pre:
                self.w("$")
        elif tag == "code":
            if not self.pre:
                self.w("`")
        elif tag == "strong":
            self.w("**")
        elif tag == "summary":
            self.w("\n\n**")
        elif tag == "img":
            name = FIGS[a["src"].rsplit("/", 1)[1]]
            self.w("\n\n[Figure: %s — `%s/%s`]\n\n" % (a.get("alt", ""), FIG_DIR, name))

    def handle_endtag(self, tag):
        if tag == "ul":
            self.lists -= 1
            self.w("\n")
        elif tag == "pre":
            self.pre = False
            self.w("```\n")
        elif tag == "var":
            self.var = False
            if not self.pre:
                self.w("$")
        elif tag == "code":
            if not self.pre:
                self.w("`")
        elif tag == "strong":
            self.w("**")
        elif tag == "summary":
            self.w("**\n\n")

    def handle_data(self, data):
        if self.pre and self.var:
            data = data.replace("\\vdots", "⋮")
        if not self.pre:
            if not self.var:
                data = re.sub(r"\\\[\s*(.*?)\s*\\\]", r"$$\1$$", data, flags=re.S)
            data = re.sub(r"[ \t]*\n[ \t]*", " " if self.lists else "\n", data)
        self.w(data)


def sections(page):
    i = page.index('<span class="lang-en">')
    page = page[i:]
    parts = re.split(r"(?=<h3>)", page)
    got = {}
    for p in parts[1:]:
        title = re.match(r"<h3>(.*?)</h3>", p).group(1).strip()
        body = re.split(r"</section>", p)[0]
        got[title] = body
    return got


def convert(page):
    secs = sections(page)
    md = []
    for title in KEEP:
        body = secs[title]
        if title == "Scoring" and SCORING_STOP:
            body = body.split("<h4>%s</h4>" % SCORING_STOP)[0]
        paras = re.split(r"(?=<p>)", body)
        body = "".join(p for p in paras if not any(d in p for d in DROP_PARAS))
        for d in DROP_TEXT:
            body = body.replace(d, "")
        body = re.sub(r"<font[^>]*>|</font>", "", body)
        body = re.sub(r"<span class='label[^>]*>(.*?)</span>", r"\1", body)
        m = Md()
        m.feed(body)
        md.append("".join(m.out))
    text = "".join(md)
    lines = []
    for ln in text.split("\n"):
        m = re.match(r"^(\s*- )\s*(.*?)\s*$", ln)
        lines.append(m.group(1) + m.group(2) if m else ln.rstrip())
    text = "\n".join(lines)
    text = re.sub(r"\n{3,}", "\n\n", text).strip() + "\n"
    text = re.sub(r"\n\n(\s*- )", r"\n\1", text)  # list items: no blank line between them
    return text


def main():
    src, dst = sys.argv[1], sys.argv[2]
    gcc = sys.argv[3] if len(sys.argv) > 3 else "12.2"
    py = sys.argv[4] if len(sys.argv) > 4 else "3.11"
    page = open(src, encoding="utf-8").read()
    body = convert(page)
    with open(dst, "w", encoding="utf-8", newline="\n") as f:
        f.write(HEADER + body + RULES.format(gcc=gcc, py=py))
    print("wrote", dst)


if __name__ == "__main__":
    main()
