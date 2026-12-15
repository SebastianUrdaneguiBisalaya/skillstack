#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = []
# ///
"""Check that the Markdown files are complete.

Usage: validate.py [--out markdown-output]
For every PDF in <out>/.work: the Markdown file exists, has every page marker in
order with the inventory type and content under it, its Mermaid blocks are
closed, and every number in the extracted digital text appears in it.
"""
import argparse
import json
import re
import sys
from pathlib import Path

MARKER = re.compile(r"^<!-- page: (\d+) \((digital|scanned|mixed)\) -->[ \t]*$", re.MULTILINE)
NUMBER = re.compile(r"\d(?:[\d.,/:-]*\d)+")
DIAGRAMS = ("flowchart", "graph", "sequenceDiagram", "classDiagram", "stateDiagram", "erDiagram",
            "gantt", "mindmap", "timeline", "pie", "journey", "quadrantChart")


def documents(out: Path) -> list[dict]:
    found = sorted((out / ".work").glob("*/manifest.json"))
    return [json.loads(p.read_text(encoding="utf-8")) for p in found]


def sections(markdown: str) -> list[tuple[int, str, str]]:
    """(page, type, content) for every page marker, in file order."""
    marks = list(MARKER.finditer(markdown))
    ends = [m.start() for m in marks[1:]] + [len(markdown)]
    return [(int(m[1]), m[2], markdown[m.end():end].strip()) for m, end in zip(marks, ends)]


def check(out: Path, doc: dict) -> list[str]:
    target = out / f"{doc['name']}.md"
    if not target.is_file():
        return [f"{target}: missing. Convert {doc['source']}."]
    markdown = target.read_text(encoding="utf-8")
    found = sections(markdown)
    errors = []

    expected = [p["page"] for p in doc["pages"]]
    pages = [page for page, _, _ in found]
    if pages != expected:
        missing = sorted(set(expected) - set(pages))
        detail = f"missing pages {missing}" if missing else "repeated, extra or unordered markers"
        errors.append(f"{target}: {detail}. Write one '<!-- page: N (type) -->' per page, 1-{len(expected)}.")
    types = {p["page"]: p["type"] for p in doc["pages"]}
    for page, kind, content in found:
        if page in types and kind != types[page]:
            errors.append(f"{target}: page {page} is marked {kind}, the inventory says {types[page]}.")
        if not content:
            errors.append(f"{target}: page {page} is empty. Write its content or [NOT DETECTED: ...].")

    block: list[str] | None = None
    for line in markdown.splitlines():
        if block is None:
            block = [] if line.strip() == "```mermaid" else None
        elif line.strip() == "```":
            if not block or not block[0].startswith(DIAGRAMS):
                errors.append(f"{target}: a mermaid block does not start with a diagram type.")
            block = None
        elif line.strip():
            block.append(line.strip())
    if block is not None:
        errors.append(f"{target}: a mermaid block is not closed.")

    numbers = set(NUMBER.findall(markdown))
    for page in expected:
        text = out / ".work" / doc["name"] / "pages" / f"page-{page:04d}.txt"
        if types[page] == "scanned":
            continue
        if not text.is_file():
            errors.append(f"{text}: missing. Run extract.py again.")
            continue
        lost = sorted(set(NUMBER.findall(text.read_text(encoding="utf-8"))) - numbers)
        if lost:
            errors.append(f"{target}: page {page} numbers not found: {', '.join(lost[:10])}. Copy them from {text}.")
    return errors


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, default=Path("markdown-output"))
    out = ap.parse_args().out

    docs = documents(out)
    if not docs:
        print(f"ERROR {out}/.work: nothing to check. Run inventory.py first.", file=sys.stderr)
        return 1
    errors = [e for doc in docs for e in check(out, doc)]
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
    print(f"{len(docs)} document(s) checked, {len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
