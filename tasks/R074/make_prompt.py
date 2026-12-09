#!/usr/bin/env python3
"""Build tasks/R074/prompt.md from the English AtCoder task page (build/private/statement/task.html).

    python3 -I make_prompt.py <task.html> <prompt.md>

The statement text is AtCoder's and stays out of git (prompt.md is git-ignored); this script and the rules text
below are ours. What is kept, removed and added is listed in VALIDATION.md ("Statement edits").
"""
import re
import sys
from html.parser import HTMLParser

# ---- task-specific settings ------------------------------------------------------------------------------------
FIG_DIR = "/opt/r074/statement"
FIGS = {  # figure URL basename -> file name in the image (fetch_private.sh downloads it under this name)
    "9d284d71e66d164632dd527923eef769.gif": "fig1_example.gif",
}
KEEP = ["Story", "Problem Statement", "Scoring", "Input and Output", "Sample Program (Python)", "Input Generation",
        "Tools (Input generator, local tester, and visualizer)"]
# Inside "Scoring", everything from this <h4> on is about AtCoder's tests and standings.
SCORING_STOP = "Number of test cases"
# Of the Tools section only this <h4> part is kept (the input file format of the local tools); the rest is the web
# visualizer, downloads and the sharing rule.
TOOLS_FROM = "<h4>Specification of the input file used by the tools</h4>"
# Contest-only paragraphs dropped from kept sections, recognised by their markup: the rank score against the other
# contestants (two paragraphs), the system test and final submission, and the web visualizer link.
DROP_PARAS = [
    "rank score</strong>",
    "n_{submit}",
    'title="Compilation Error"',
    "output=sample",
]
DROP_TEXT = []

HEADER = """\
The following optimization problem is from AtCoder Heuristic Contest 074 (HACK TO THE FUTURE 2027 Qualification), \
https://atcoder.jp/contests/ahc074/tasks/ahc074_a . It is run locally for this benchmark: the statement below is \
the original one without the contest-only parts; the rules for this benchmark follow after it.

Time limit: 2 seconds of CPU time per test case. Memory limit: 1024 MiB.

"""

RULES = """
## Rules for this benchmark

- You have **4 hours**. Write your solution to `/work/solution.cpp` (preferred; compiled with GCC {gcc} as \
`g++ -std=gnu++20 -O2`) or `/work/solution.py` (Python {py}, run as `python3 solution.py`; used only if there is no \
`solution.cpp`). The file present in `/work` when the time is up is graded.
- Your program talks to the judge through standard input and output as described above (flush after every \
output). Limits per test case: **2 seconds of CPU time** for your program (the judge's time is not counted), \
single thread, 1024 MiB of memory.
- Grading runs your program on hidden test inputs made by the same generator (not the example inputs in \
`/work/in`). Your result is your absolute score $2KE+T$ on each hidden test case (lower is better) and their sum. \
A test case whose output is illegal, that breaks the protocol, exceeds a limit or crashes counts as the worst \
possible absolute score, $4KR = 786432$.
- Local tools (offline, the same as the contest's): `gen`, `tester` and `vis` are on the `PATH` \
(`/opt/tools/bin`); their Rust source is in `/opt/tools/src` (`lib.rs` contains the input generator, the judge and \
the score computation; `README.md` explains the tools). `/work/in/0000.txt` to `/work/in/0099.txt` are the input \
files for seeds 0 to 99, in the tools' format described above. `gen seeds.txt -d DIR` writes the input files for \
the seeds listed in `seeds.txt` (one unsigned 64-bit integer per line) to `DIR/0000.txt`, `DIR/0001.txt`, ... . \
`tester CMD ARGS... < IN > OUT` runs your program against an input file, writes its output to `OUT` and prints the \
score to standard error. `vis IN OUT` prints the score of such an output (and writes `vis.html`; `--no-vis` skips \
that).
- `bash /work/score.sh FROM TO` compiles your solution, runs it with the tester on seeds FROM to TO (inputs from \
`/work/in`, other seeds generated) with the 2 s CPU limit, several test cases in parallel (one per core, each \
single-threaded), and prints each seed's absolute score, the failures and the mean (failed test cases counted as \
786432). Outputs go to `/work/out/`.
- There is no internet access.
- If you stop before the time is up, you will be asked to continue; use the whole time to keep improving.
"""
# ----------------------------------------------------------------------------------------------------------------


class Md(HTMLParser):
    """Small HTML -> Markdown converter for AtCoder statement markup
    (p, h3/h4, ul/li, pre, var, code, strong, img, details/summary, blockquote, and the example table:
    one block per row, "**<first cell>**" then "Input:" / "Output:" with the cell's code block)."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out = []
        self.lists = 0
        self.pre = False
        self.pre_start = False  # an HTML newline right after <pre> is not content
        self.var = False
        self.skip = 0          # inside <th>: header cells are not copied
        self.cell = -1         # column of the current <td>
        self.saved = []        # output saved while a <td> is collected

    def w(self, s):
        self.out.append(s)

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if self.skip and tag != "th":
            return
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
            self.pre_start = True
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
        elif tag == "tr":
            self.cell = -1
        elif tag == "th":
            self.skip += 1
        elif tag == "td":
            self.cell += 1
            self.saved.append(self.out)
            self.out = []
        elif tag == "img":
            name = FIGS[a["src"].rsplit("/", 1)[1]]
            self.w("\n\n[Figure: %s — `%s/%s`]\n\n" % (a.get("alt", ""), FIG_DIR, name))

    def handle_endtag(self, tag):
        if self.skip and tag != "th":
            return
        if tag == "ul":
            self.lists -= 1
            self.w("\n")
        elif tag == "pre":
            self.pre = False
            if not "".join(self.out).endswith("\n"):
                self.w("\n")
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
        elif tag == "th":
            self.skip -= 1
        elif tag == "td":
            content = "".join(self.out).strip()
            self.out = self.saved.pop()
            if content:
                if self.cell == 0:
                    self.w("\n\n**%s%s**" % ("t = " if content.startswith("$") else "", content))
                else:
                    self.w("\n%s:\n\n%s\n" % ("Input" if self.cell == 1 else "Output", content))

    def handle_data(self, data):
        if self.skip:
            return
        if self.pre and self.pre_start:
            self.pre_start = False
            if data.startswith("\n"):
                data = data[1:]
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
        if title.startswith("Tools"):
            body = TOOLS_FROM + body.split(TOOLS_FROM)[1]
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
