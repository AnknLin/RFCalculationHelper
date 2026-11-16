#!/usr/bin/env python3
"""Extract tables from 3GPP DOCX sources without third-party dependencies."""

from __future__ import annotations

import argparse
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path


WORD_NS = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
NS = {"w": WORD_NS}


def paragraph_text(element: ET.Element) -> str:
    return "".join(node.text or "" for node in element.findall(".//w:t", NS))


def table_rows(table: ET.Element) -> list[list[str]]:
    rows: list[list[str]] = []
    for row in table.findall("./w:tr", NS):
        cells: list[str] = []
        for cell in row.findall("./w:tc", NS):
            paragraphs = [paragraph_text(p).strip() for p in cell.findall(".//w:p", NS)]
            cells.append(" ".join(value for value in paragraphs if value))
        rows.append(cells)
    return rows


def preceding_text(body: ET.Element, target: ET.Element, limit: int = 3) -> str:
    values: list[str] = []
    for child in body:
        if child is target:
            break
        if child.tag == f"{{{WORD_NS}}}p":
            value = paragraph_text(child).strip()
            if value:
                values.append(value)
    return " / ".join(values[-limit:])


def load_tables(path: Path) -> list[tuple[str, list[list[str]]]]:
    with zipfile.ZipFile(path) as archive:
        document = ET.fromstring(archive.read("word/document.xml"))
    body = document.find("./w:body", NS)
    if body is None:
        return []
    return [
        (preceding_text(body, table), table_rows(table))
        for table in body.findall(".//w:tbl", NS)
    ]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("docx", type=Path)
    parser.add_argument(
        "--match",
        help="Only print tables whose preceding text matches this regular expression.",
    )
    parser.add_argument("--limit", type=int, default=20)
    parser.add_argument("--format", choices=("text", "tsv"), default="text")
    arguments = parser.parse_args()

    matcher = re.compile(arguments.match, re.IGNORECASE) if arguments.match else None
    tables = load_tables(arguments.docx)
    shown = 0

    for index, (caption, rows) in enumerate(tables, start=1):
        if matcher and not matcher.search(caption):
            continue
        print(f"TABLE {index}: {caption}", file=sys.stderr)
        for row_number, row in enumerate(rows[: arguments.limit], start=1):
            if arguments.format == "tsv":
                print("\t".join(row))
            else:
                print(f"{row_number:03d}: {row}")
        print(file=sys.stderr)
        shown += 1

    if shown == 0:
        print("No matching tables.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
