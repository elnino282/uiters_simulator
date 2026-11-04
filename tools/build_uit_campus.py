"""Validate the researched UIT layout (data/campus/uit_layout.json) and build its reference outputs.

Outputs: docs/campus/UIT_LANDMARKS.json and docs/campus/UIT_BLUEPRINT.png. The schematic Godot
campus that this file used to compile (main_legacy.tscn and its .tres layouts) was removed in the
repository cleanup; the runtime campus is built from game/data/campus_3d/. The `scene` fields in the
JSON are kept as historical research data and are no longer resolved.
No network access or art generation. --check detects stale generated outputs.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "data/campus/uit_layout.json"


def validate(data: dict) -> None:
    assert data["schema_version"] == 1, "Unsupported campus schema"
    assert data["coordinate_system"]["tile_size_px"] == 16, "Preserve 16px grid"
    assert data["coordinate_system"]["metres_per_tile"] is None, "No surveyed scale established"
    width, height = data["terrain"]["size_cells"]
    assert data["coordinate_system"]["map_size_cells"] == [width, height], "Conflicting world extents"
    assert width >= 80 and height >= 56, "Campus must support exploration"
    sources = {entry["id"] for entry in data["sources"]}
    ids = set()
    solid_rects = []
    for entry in data["landmarks"]:
        assert entry["id"] not in ids, "Duplicate landmark ID"
        ids.add(entry["id"])
        for key in ("confidence", "identity_confidence", "geometry_confidence"):
            assert entry[key] in ("VERIFIED", "ESTIMATED", "UNKNOWN"), key
        assert set(entry["source_refs"]) <= sources, "Unknown source reference"
        assert entry["evidence_note"] and entry["orientation"], "Evidence required"
        x, y, w, h = entry["footprint_cells"]
        assert all(isinstance(n, int) for n in (x, y, w, h)), "Footprints use integer cells"
        assert 0 <= x < x + w <= width and 0 <= y < y + h <= height, entry["id"]
        if entry["type"] in ("building", "service"):
            for ox, oy, ow, oh in solid_rects:
                assert not (x < ox + ow and x + w > ox and y < oy + oh and y + h > oy), "Overlapping structures"
            solid_rects.append((x, y, w, h))
        if entry['type'] == 'building':
            assert w >= 5 and h >= 4, "Existing building shell requires at least 5x4 cells"
        if entry.get('render', False):
            assert entry.get('style') in ('rear_gate', 'parking', 'sports_lawn', 'sports_court', 'service', 'tree', 'sign'), "Unsupported prop style"
            if entry['style'] == 'rear_gate':
                assert w > 4, "Rear gate needs solid sides around four-cell passage"
    for kind in ("roads", "paths", "plazas"):
        for x, y, w, h in data["terrain"][kind]:
            assert 0 <= x < x + w <= width and 0 <= y < y + h <= height, kind
    assert {f"uit_building_{letter}" for letter in "abcde"} <= ids
    assert {"uit_front_gate", "uit_rear_gate", "uit_sports_lawn", "uit_sports_court", "uit_service", "uit_parking_main", "uit_parking_e"} <= ids


def draw_blueprint(data: dict) -> bytes:
    from io import BytesIO
    from PIL import Image, ImageDraw, ImageFont

    scale, margin, top = 12, 60, 116
    width, height = data['terrain']['size_cells']
    image = Image.new('RGB', (width * scale + margin * 2, height * scale + top + 145), '#172b32')
    draw = ImageDraw.Draw(image)
    try:
        font = ImageFont.truetype('C:/Windows/Fonts/consola.ttf', 15)
        title_font = ImageFont.truetype('C:/Windows/Fonts/consolab.ttf', 25)
    except OSError:
        font = ImageFont.load_default(size=15)
        title_font = ImageFont.load_default(size=25)
    draw.text((margin, 20), 'UIT CAMPUS / PHASE 01 BLUEPRINT', font=title_font, fill='#f1e6cb')
    draw.text((margin, 57), 'Official diagram topology + tour + independent map review / 2026-11-04', font=font, fill='#abc3bc')
    draw.text((margin, 80), f'16px tiles | {width*16} x {height*16} game px | NO measured metre scale | geometry provisional', font=font, fill='#efbd70')

    def box(rect, color, outline=None):
        x, y, w, h = rect
        draw.rectangle((margin + x*scale, top+y*scale, margin+(x+w)*scale-1, top+(y+h)*scale-1), fill=color, outline=outline)

    box([0, 0, width, height], '#71936b', '#eee5cf')
    for key, color in [('roads', '#647176'), ('paths', '#c7c7b3'), ('plazas', '#cfbc92')]:
        for rectangle in data['terrain'][key]:
            box(rectangle, color)
    for x in range(0, width, 4):
        draw.line((margin+x*scale, top, margin+x*scale, top+height*scale), fill='#829b77', width=1)
    colors = {'building': '#558999', 'service': '#987051', 'parking': '#696a6a', 'court': '#914b4b', 'sports': '#365b3d', 'gate': '#e5ac69'}
    for entry in data['landmarks']:
        kind = entry['type']
        rect = entry['footprint_cells']
        if kind in colors:
            box(rect, colors[kind], '#222034')
        if kind in colors or kind == 'courtyard':
            x, y, w, h = rect
            label = entry['blueprint_label']
            cx, cy = margin + (x + w/2)*scale, top + (y+h/2)*scale
            draw.text((cx, cy), label, font=font, fill='#fff6dc', anchor='mm', stroke_width=2, stroke_fill='#172b32')
        if kind == 'tree':
            x,y,w,h = rect
            draw.ellipse((margin+x*scale, top+y*scale, margin+(x+w)*scale, top+(y+h)*scale), fill='#365b3d')
    sx, sy = data['anchors_px']['arrival_position']
    draw.ellipse((margin+sx/16*scale-5, top+sy/16*scale-5, margin+sx/16*scale+5, top+sy/16*scale+5), fill='#ffda8b')
    bottom = top + height*scale + 18
    draw.text((margin, bottom), 'N ~ lower-left (estimated rotation); entrance A at screen bottom, gate B at top.', font=font, fill='#eee5cf')
    draw.text((margin, bottom+25), 'Labels identify real features. Rectangles, widths, fence and doors are game geometry.', font=font, fill='#efbd70')
    draw.text((margin, bottom+50), 'Service/canteen identity correspondence UNKNOWN. Sports and parking extents ESTIMATED.', font=font, fill='#efbd70')
    draw.text((margin, bottom+75), 'Edit data/campus/uit_layout.json, then run python tools/build_uit_campus.py', font=font, fill='#abc3bc')
    stream = BytesIO()
    image.save(stream, format='PNG')
    return stream.getvalue()


def outputs(data: dict) -> dict[Path, bytes]:
    inventory = {'review_date': data['review_date'], 'confidence_policy': data['confidence_policy'],
                 'coordinate_system': data['coordinate_system'], 'sources': data['sources'],
                 'landmarks': data['landmarks']}
    return {
        ROOT/'docs/campus/UIT_LANDMARKS.json': (json.dumps(inventory, ensure_ascii=False, indent=2)+'\n').encode('utf-8'),
        ROOT/'docs/campus/UIT_BLUEPRINT.png': draw_blueprint(data),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = json.loads(SOURCE.read_text(encoding='utf-8'))
    validate(data)
    stale = []
    for path, content in outputs(data).items():
        if args.check:
            # Font rasterization differs by OS. Check blueprint presence/size,
            # and compare the landmark inventory byte for byte.
            if path.suffix == '.png':
                from PIL import Image
                expected = (data['terrain']['size_cells'][0]*12+120, data['terrain']['size_cells'][1]*12+261)
                if not path.exists() or Image.open(path).size != expected:
                    stale.append(path.relative_to(ROOT).as_posix())
                continue
            if not path.exists() or path.read_bytes() != content:
                stale.append(path.relative_to(ROOT).as_posix())
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
    if stale:
        raise SystemExit('Stale campus outputs; run python tools/build_uit_campus.py: ' + ', '.join(stale))
    print(f'Campus {"checked" if args.check else "compiled"}: {len(data["landmarks"])} landmarks; {len(outputs(data))} generated outputs')


if __name__ == '__main__':
    main()
