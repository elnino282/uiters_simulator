"""Tòa B v03: the v02 render with light-blue walls (CONFLICTS C-22). Geometry and atlas layout are unchanged.

    cd game/art_source/uit_building_b_v01/codeart && python building_b_v03.py

The 2026 panorama "Sân khấu B" (SOURCES S28) shows light-blue stepped blocks with darker blue trims around the
glazed stair strips and a green base band; the v02 sprite (PD-024, 2026-11-08) has white walls after the older
Việt Panorama tour. Only the colour ramps change, and only inside this process, so every other building that uses
the shared kit keeps its colours:

  wall       n4 n4 n3  ->  cool3 cool3 cool2   light blue wall faces
  wall_line  n3 n3 n2  ->  cool2 cool2 cool1   slab lines, trims and the canopy
  glass      cool2 cool2 cool1 -> cool1 cool1 ink2    darker glazing, so it still reads against a blue wall
  glass_hi   cool3 cool3 cool2 -> cool2 cool2 cool1
  frame      cool1 cool1 ink2  -> ink2 ink2 ink

plinth, plinth_top (the green base band), rail, roof, wall_dark and recess are untouched. The run reuses
building_b_v02.main() with its output folder redirected, so the regions, pivots and offsets are produced by the
same code as v02 and must come out identical; the script asserts that and then publishes the _v03 files.
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from modules import ramps  # noqa: E402

RAMPS_V03 = {
    "wall": {"L": "cool3", "M": "cool3", "S": "cool2"},
    "wall_line": {"L": "cool2", "M": "cool2", "S": "cool1"},
    "glass": {"L": "cool1", "M": "cool1", "S": "ink2"},
    "glass_hi": {"L": "cool2", "M": "cool2", "S": "cool1"},
    "frame": {"L": "ink2", "M": "ink2", "S": "ink"},
}
for _name, _ramp in RAMPS_V03.items():
    ramps.RAMPS[_name] = dict(_ramp)

import building_b_v02 as V2  # noqa: E402  (imported after the ramps are set)

OUT = HERE.parent / "export_draft"
REV = HERE.parent / "review"
PUBLISH = HERE.parents[2] / "assets/campus/buildings/uit_building_b_v03.png"
TMP = HERE / ".tmp_v03"


def main() -> None:
    TMP.mkdir(exist_ok=True)
    # Redirect every output of the v02 pipeline into TMP, including the touch-up folder: v02 rewrites its
    # `base_generated` layer there, and that file belongs to the approved v02 render.
    shutil.copyfile(V2.TOUCH / "building_b_touchup_v02.png", TMP / "building_b_touchup_v02.png")
    V2.OUT, V2.REV, V2.TOUCH = TMP, TMP, TMP
    V2.main()
    fresh = json.loads((TMP / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    approved = json.loads((OUT / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    for key in ("size", "sprite_top_left_game_px", "regions"):
        assert fresh[key] == approved[key], f"v03 changed the atlas {key}: the scene nodes would have to move"
    fresh["asset"] = "uit_building_b_v03"
    fresh["texture"] = "uit_building_b_v03.png"
    fresh["note"] = "v03 = v02 geometry with the 2026 light-blue wall ramps (CONFLICTS C-22); regions identical to v02."
    (OUT / "uit_building_b_v03.atlas.json").write_text(json.dumps(fresh, indent=2, ensure_ascii=False), encoding="utf-8")
    shutil.copyfile(TMP / "uit_building_b_v02.png", OUT / "uit_building_b_v03.png")
    shutil.copyfile(TMP / "uit_building_b_v02.png", PUBLISH)
    shutil.copyfile(TMP / "building_b_v02_full_1x.png", REV / "building_b_v03_full_1x.png")
    shutil.rmtree(TMP)
    print(f"published {PUBLISH.name} {fresh['size']}, regions identical to v02")


if __name__ == "__main__":
    main()
