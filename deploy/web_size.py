#!/usr/bin/env python3
"""The size of a Web release's first load (PX-47): what a browser downloads before the game starts.

    python deploy/web_size.py <web_dir>

deploy/build.sh runs it once the engine, the pack and the loader are compressed. It writes into index.html what the
loading screen needs to tell the truth (window.uitersDownload of game/web/shell.html): the size of the .wasm and the
.pck as the server sends them (br, gzip) and how the unpacked bytes, the only ones a page can count, spread over the
sent ones. Then it prints the first load and fails when it is over the budget.
"""
from __future__ import annotations

import json
from pathlib import Path
import sys
import zlib

# Bytes of the .wasm, .pck and .js together, as sent. Set from the build measured on 2026-12-25 (docs/DEPLOYMENT.md §6)
# plus about 0.5 MB, so the game may grow by scenes and scripts but not by another set of music unseen. The product target
# is 12 MB: the engine alone is 6.9 MB, and more has to move to later packs (PATTERN_DECISIONS.md, PD-121). When a release goes
# over: make something smaller first, and raise a number here only on purpose, in the pull request that needs it.
BUDGET = {"br": 15_350_000, "gzip": 20_100_000}
SUFFIX = {"br": ".br", "gzip": ".gz"}
MARKER = "/* UITERS_SENT_SIZES */ {}"
# Points of a file's curve, evenly spaced over its unpacked bytes.
POINTS = 20


def first_load(web: Path) -> dict[str, dict[str, int]]:
    """File name -> encoding -> bytes sent, for the files the page loads before the game starts."""
    engine = next(iter(sorted(web.glob("index*.wasm"))), None)
    if engine is None or not engine.with_suffix(".pck").exists():
        raise ValueError(f"no index*.wasm and index*.pck in {web}")
    # Another .pck is a part the game fetches while it runs (PD-121), not part of the first load.
    names = [engine, engine.with_suffix(".pck")]
    files = [*names, names[0].with_suffix(".js")]
    for path in files:
        if not path.with_name(path.name + ".gz").exists():
            raise ValueError(f"{path.name} is not compressed")
    return {path.name: {encoding: path.with_name(path.name + suffix).stat().st_size for encoding, suffix in SUFFIX.items()
                        if path.with_name(path.name + suffix).exists()} for path in files}


def curve(compressed: Path) -> list[float]:
    """The share of a .gz file that has arrived when 1/POINTS, 2/POINTS… of its content is unpacked. The pack starts with
    music, which does not shrink, and ends with scenes, which do: half of its content is far more than half of the
    download. Brotli packs the same places tightly, so its files follow the same curve closely."""
    data = compressed.read_bytes()
    unpacker = zlib.decompressobj(wbits=31)
    steps = [(0, 0)]
    for start in range(0, len(data), 4096):
        chunk = data[start: start + 4096]
        steps.append((steps[-1][0] + len(unpacker.decompress(chunk)), start + len(chunk)))
    content, size = steps[-1]
    shares, at = [], 0
    for point in range(1, POINTS + 1):
        while steps[at][0] < content * point / POINTS:
            at += 1
        shares.append(round(steps[at][1] / size, 3))
    return [*shares[:-1], 1.0]


def embed(web: Path, sent: dict[str, dict[str, int]]) -> None:
    index = web / "index.html"
    html = index.read_text(encoding="utf-8")
    if html.count(MARKER) != 1:
        raise ValueError("Expected one place for the sent sizes in index.html")
    files = {name: {**sizes, "curve": curve(web / f"{name}.gz")} for name, sizes in sent.items() if not name.endswith(".js")}
    index.write_text(html.replace(MARKER, json.dumps(files, separators=(",", ":"))), encoding="utf-8")


def over_budget(sent: dict[str, dict[str, int]], budget: dict[str, int]) -> list[str]:
    """Prints the first load per encoding and returns the encodings that are too large. CI's builds have no brotli."""
    over = []
    for encoding, limit in budget.items():
        if any(encoding not in sizes for sizes in sent.values()):
            continue
        total = sum(sizes[encoding] for sizes in sent.values())
        parts = ", ".join(f"{name.rsplit('.', 1)[1]} {sizes[encoding] / 1e6:.2f}" for name, sizes in sent.items())
        print(f"first load ({encoding}): {total / 1e6:.2f} MB of {limit / 1e6:.2f} MB ({parts})")
        if total > limit:
            over.append(encoding)
    return over


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print("usage: deploy/web_size.py <web_dir>", file=sys.stderr)
        return 2
    web = Path(argv[0])
    sent = first_load(web)
    embed(web, sent)
    over = over_budget(sent, BUDGET)
    if over:
        print(f"The first load is over its budget ({', '.join(over)}): see BUDGET in deploy/web_size.py", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
