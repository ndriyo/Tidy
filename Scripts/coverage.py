#!/usr/bin/env python3
"""Print a Markdown line-coverage table for TidyCore from `swift test --enable-code-coverage`.

Usage: python3 Scripts/coverage.py "$(swift test --show-codecov-path)"
"""
import json
import sys

data = json.load(open(sys.argv[1]))["data"][0]["files"]
rows, covered, total = [], 0, 0
for f in data:
    name = f["filename"]
    if "/Sources/TidyCore/" not in name:
        continue
    lines = f["summary"]["lines"]
    covered += lines["covered"]
    total += lines["count"]
    rows.append((name.split("/Sources/TidyCore/")[1], lines["covered"], lines["count"]))

pct = 100 * covered / total if total else 0
print(f"## TidyCore line coverage: {pct:.1f}% ({covered}/{total})\n")
print("| File | Covered | Lines | % |\n|---|---:|---:|---:|")
for name, c, n in sorted(rows, key=lambda r: (r[1] / r[2]) if r[2] else 1):
    print(f"| `{name}` | {c} | {n} | {100 * c / n if n else 100:.0f}% |")
