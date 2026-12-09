"""Checks one U04 hidden test: the JSON printed by
`typst eval --in <doc> "query(<u04-result>).first().value"`.

usage: check.py <name> <result.json> <expected figure numbers, comma separated>
Exit 0 = pass. Oracle (see VALIDATION.md): a figure's location is where the figure is laid out, i.e. where
its own body is placed (the issue's `<actual>` element inside the figure body), on the same page, and the
page counter there (what an outline prints) is the body's page counter; the figure numbers stay the
source-order numbers typst already gives.
"""
import json
import sys

name, path, expected = sys.argv[1], sys.argv[2], sys.argv[3]
expected_nums = [int(n) for n in expected.split(",")]
try:
    with open(path, encoding="utf-8") as f:
        records = json.load(f)
except Exception as e:  # noqa: BLE001
    print(f"{name}: FAIL (no result: {e})")
    sys.exit(1)

problems = []
if len(records) != len(expected_nums):
    problems.append(f"expected {len(expected_nums)} records, got {len(records)}")
for i, (r, num) in enumerate(zip(records, expected_nums)):
    fig, body = r["fig"], r["body"]
    where = f"figure {i + 1}: location {fig}, body {body}"
    if fig["page"] != body["page"]:
        problems.append(f"{where}: location is on page {fig['page']}, the figure is laid out on page {body['page']}")
    elif not (body["y"] - 24 <= fig["y"] <= body["y"] + 2):
        problems.append(f"{where}: location y {fig['y']:.1f}pt, the figure is laid out at y {body['y']:.1f}pt")
    if r["page-counter"] != r["body-page-counter"]:
        problems.append(f"{where}: page counter at the location {r['page-counter']}, at the figure {r['body-page-counter']}")
    if r["num"] != [num]:
        problems.append(f"{where}: figure number {r['num']}, expected [{num}]")

if problems:
    print(f"{name}: FAIL")
    for p in problems:
        print(f"  {p}")
    sys.exit(1)
print(f"{name}: PASS")
