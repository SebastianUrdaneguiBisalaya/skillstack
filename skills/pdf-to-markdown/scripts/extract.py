#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["pymupdf>=1.24,<2"]
# ///
"""Extract digital text and render the pages that must be read as images.

Usage: extract.py <work-folder>...
       extract.py <work-folder> --page N [--region x0,y0,x1,y1] [--dpi 400]
<work-folder> is <out>/.work/<name>, created by inventory.py. Safe to re-run.

digital: pages/page-0001.txt   scanned: page-0001.png   mixed: both
--page renders one page, or a region of it in percent of the page, to zoom in.
"""
import argparse
import json
import shutil
import sys
from pathlib import Path

import pymupdf

LONG_SIDE = 2000  # pixels of a full page image


def load(work: Path) -> tuple[dict, pymupdf.Document]:
    manifest = work / "manifest.json"
    if not manifest.is_file():
        raise ValueError("no manifest.json. Run inventory.py first and pass <out>/.work/<name>.")
    data = json.loads(manifest.read_text())
    if not Path(data["source"]).is_file():
        raise ValueError(f"source PDF not found: {data['source']}. Run inventory.py again.")
    doc = pymupdf.open(data["source"])
    if len(doc) != len(data["pages"]):
        raise ValueError("the PDF changed since the inventory. Run inventory.py again.")
    return data, doc


def render(page: pymupdf.Page, target: Path, dpi: int | None = None, region: list[float] | None = None) -> None:
    r = page.rect
    clip = r
    if region:
        x0, y0, x1, y1 = region
        clip = pymupdf.Rect(r.width * x0, r.height * y0, r.width * x1, r.height * y1) / 100
    zoom = dpi / 72 if dpi else LONG_SIDE / max(clip.width, clip.height)
    page.get_pixmap(matrix=pymupdf.Matrix(zoom, zoom), clip=clip).save(target)


def extract(work: Path) -> None:
    data, doc = load(work)
    pages = work / "pages"
    shutil.rmtree(pages, ignore_errors=True)
    pages.mkdir()
    texts = images = 0
    with doc:
        for entry in data["pages"]:
            page = doc[entry["page"] - 1]
            stem = pages / f"page-{entry['page']:04d}"
            if entry["type"] in ("digital", "mixed"):
                stem.with_suffix(".txt").write_text(page.get_text(), encoding="utf-8")
                texts += 1
            if entry["type"] in ("scanned", "mixed"):
                render(page, stem.with_suffix(".png"))
                images += 1
    print(f"{data['name']}: {texts} text file(s), {images} image(s) in {pages}/")


def parse_region(value: str) -> list[float]:
    try:
        x0, y0, x1, y1 = (float(v) for v in value.split(","))
    except ValueError:
        raise argparse.ArgumentTypeError("use x0,y0,x1,y1 in percent, for example 0,50,100,75")
    if not (0 <= x0 < x1 <= 100 and 0 <= y0 < y1 <= 100):
        raise argparse.ArgumentTypeError("percentages must be 0-100 with x0<x1 and y0<y1")
    return [x0, y0, x1, y1]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("work", nargs="+", type=Path)
    ap.add_argument("--page", type=int)
    ap.add_argument("--region", type=parse_region)
    ap.add_argument("--dpi", type=int)
    args = ap.parse_args()
    if args.page is None and (args.region or args.dpi):
        ap.error("--region and --dpi need --page")
    if args.page is not None and len(args.work) != 1:
        ap.error("--page takes a single work folder")

    failed = 0
    for work in args.work:
        try:
            if args.page is None:
                extract(work)
                continue
            data, doc = load(work)
            with doc:
                if not 1 <= args.page <= len(doc):
                    raise ValueError(f"page {args.page} out of range 1-{len(doc)}")
                suffix = "-zoom" if args.region else ""
                if args.region:
                    suffix += "-" + "-".join(f"{v:g}" for v in args.region)
                target = work / "pages" / f"page-{args.page:04d}{suffix}.png"
                target.parent.mkdir(exist_ok=True)
                render(doc[args.page - 1], target, args.dpi or (400 if args.region else None), args.region)
                print(target)
        except Exception as exc:  # one failing document must not stop the others
            print(f"ERROR {work}: {exc}", file=sys.stderr)
            failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
