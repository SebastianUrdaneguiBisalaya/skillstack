#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = []
# ///
"""Write <out>/report.md with statistics from templates/report.md.

Usage: report.py [--out markdown-output]
"""
import argparse
import json
import re
import sys
from pathlib import Path
from string import Template

sys.dont_write_bytecode = True  # keep the skill folder clean

from validate import check, documents, sections  # noqa: E402

NOT_DETECTED = re.compile(r"\[NOT DETECTED:\s*([^\]]*)\]")


def percent(part: int, total: int) -> str:
    return f"{100 * part / total:.1f}%" if total else "0.0%"


def table(header: list[str], rows: list[list], empty: str) -> str:
    if not rows:
        return empty
    lines = [header, ["---"] * len(header), *rows]
    return "\n".join("| " + " | ".join(str(c).replace("|", "\\|") for c in row) + " |" for row in lines)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, default=Path("markdown-output"))
    out = ap.parse_args().out

    docs = documents(out)
    errors_file = out / ".work" / "errors.json"
    rejected = json.loads(errors_file.read_text(encoding="utf-8")) if errors_file.is_file() else []
    if not docs and not rejected:
        print(f"ERROR {out}/.work: nothing to report. Run inventory.py first.", file=sys.stderr)
        return 1

    per_file, gaps, problems = [], [], []
    totals = {"digital": 0, "scanned": 0, "mixed": 0}
    converted = files_affected = pages_affected = fragments = 0
    for doc in docs:
        for page in doc["pages"]:
            totals[page["type"]] += 1
        target = out / f"{doc['name']}.md"
        errors = check(out, doc)
        problems += errors
        affected, count = set(), 0
        if target.is_file():
            converted += 1
            for page, _, content in sections(target.read_text(encoding="utf-8")):
                for what in NOT_DETECTED.findall(content):
                    affected.add(page)
                    count += 1
                    gaps.append([target.name, page, what.strip()])
        status = "not converted" if not target.is_file() else "check failed" if errors else "ok"
        per_file.append([target.name, len(doc["pages"]), len(affected),
                         percent(len(affected), len(doc["pages"])), count, status])
        files_affected += bool(affected)
        pages_affected += len(affected)
        fragments += count

    pages = sum(totals.values())
    files = len(docs) + len(rejected)
    template = Path(__file__).resolve().parent.parent / "templates" / "report.md"
    report = Template(template.read_text(encoding="utf-8")).substitute(
        files=files, converted=converted, failed=files - converted,
        files_affected=files_affected, files_percent=percent(files_affected, converted),
        pages=pages, **totals,
        pages_affected=pages_affected, pages_percent=percent(pages_affected, pages),
        fragments=fragments,
        per_file=table(["File", "Pages", "Pages with gaps", "%", "Fragments", "Status"], per_file, "None."),
        gaps=table(["File", "Page", "What"], gaps, "Nothing was marked as not detected."),
        problems="\n".join(f"- {p}" for p in rejected + problems) or "None.",
    )
    out.mkdir(parents=True, exist_ok=True)
    (out / "report.md").write_text(report, encoding="utf-8")
    print(f"Files: {converted} converted, {files - converted} failed")
    print(f"Pages: {pages} total, {pages_affected} with content not detected ({percent(pages_affected, pages)})")
    print(f"Not detected: {fragments} fragments")
    print(f"Report: {out / 'report.md'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
