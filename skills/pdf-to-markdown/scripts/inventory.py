#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["pymupdf>=1.24,<2"]
# ///
"""List every PDF and classify each page as digital, scanned or mixed.

Usage: inventory.py <pdf-or-folder>... [--out markdown-output]
Writes <out>/.work/<name>/manifest.json and <out>/.work/errors.json. Safe to re-run.
"""
import argparse
import json
import re
import sys
import unicodedata
from pathlib import Path

import pymupdf

FULL_PAGE = 0.8  # image coverage from which a page is treated as a scan


def kebab(stem: str) -> str:
    plain = unicodedata.normalize("NFKD", stem).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "-", plain.lower()).strip("-") or "document"


def find_pdfs(inputs: list[str]) -> tuple[list[Path], list[str]]:
    pdfs, errors = [], []
    for raw in inputs:
        path = Path(raw)
        if path.is_dir():
            found = sorted(p for p in path.rglob("*") if p.is_file() and p.suffix.lower() == ".pdf")
            if not found:
                errors.append(f"{raw}: no PDF files in this folder. Check the path.")
            for other in sorted(p for p in path.rglob("*") if p.suffix.lower() in (".doc", ".docx")):
                errors.append(f"{other}: not a PDF. Convert it to PDF and run again.")
            pdfs += found
        elif not path.is_file():
            errors.append(f"{raw}: not found. Check the path.")
        elif path.suffix.lower() != ".pdf":
            errors.append(f"{raw}: not a PDF. Convert it to PDF and run again.")
        else:
            pdfs.append(path)
    return list(dict.fromkeys(p.resolve() for p in pdfs)), errors


def output_name(pdf: Path, work: Path, taken: set[str]) -> str:
    """Same PDF keeps its name between runs; different PDFs never share one."""
    base, name, n = kebab(pdf.stem), kebab(pdf.stem), 1
    while True:
        manifest = work / name / "manifest.json"
        same = not manifest.exists() or json.loads(manifest.read_text())["source"] == str(pdf)
        if name not in taken and same:
            return name
        n += 1
        name = f"{base}-{n}"


def is_visible_drawing(d: dict) -> bool:
    white_fill = d.get("color") is None and d.get("fill") in ((1, 1, 1), (1.0, 1.0, 1.0))
    return not white_fill


def classify(page: pymupdf.Page) -> str:
    text = page.get_text().strip()
    area = page.rect * page.derotation_matrix
    images = [pymupdf.Rect(i["bbox"]) & area for i in page.get_image_info()]
    if any(r.get_area() >= FULL_PAGE * area.get_area() for r in images):
        return "scanned"

    spans = page.get_texttrace()
    total = sum(len(s["chars"]) for s in spans)
    hidden = sum(len(s["chars"]) for s in spans if s["type"] == 3)
    broken = sum(1 for c in text if c == "�" or "" <= c <= "")
    if not text or (total and hidden > total / 2) or broken > len(text) * 0.05:
        return "scanned"

    drawings = [d for d in page.get_drawings() if is_visible_drawing(d)]
    shapes = any(d["rect"].width > 2 and d["rect"].height > 2 for d in drawings)
    return "mixed" if images or shapes or len(drawings) >= 4 else "digital"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("inputs", nargs="+")
    ap.add_argument("--out", default="markdown-output")
    args = ap.parse_args()

    work = Path(args.out) / ".work"
    pdfs, errors = find_pdfs(args.inputs)
    taken: set[str] = set()

    for pdf in pdfs:
        try:
            with pymupdf.open(pdf) as doc:
                if doc.needs_pass:
                    errors.append(f"{pdf}: password protected. Remove the password and run again.")
                    continue
                pages = [{"page": i + 1, "type": classify(p)} for i, p in enumerate(doc)]
        except Exception as exc:  # a broken file must not stop the others
            errors.append(f"{pdf}: cannot be read ({exc}). Export it again.")
            continue
        if not pages:
            errors.append(f"{pdf}: has no pages. Export it again.")
            continue
        name = output_name(pdf, work, taken)
        taken.add(name)
        (work / name).mkdir(parents=True, exist_ok=True)
        manifest = {"name": name, "source": str(pdf), "pages": pages}
        (work / name / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
        counts = {t: sum(1 for p in pages if p["type"] == t) for t in ("digital", "scanned", "mixed")}
        print(f"{name}: {len(pages)} pages ({', '.join(f'{v} {k}' for k, v in counts.items())})")

    work.mkdir(parents=True, exist_ok=True)
    (work / "errors.json").write_text(json.dumps(errors, indent=2) + "\n")
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
    print(f"{len(taken)} PDF(s) listed in {work}/, {len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
