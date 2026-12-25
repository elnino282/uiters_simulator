#!/usr/bin/env bash
# Every Python check of CI, in order; stops at the first that fails. Needs tools/requirements-dev.txt installed.
set -euo pipefail
cd "$(dirname "$0")/.."
set -x
python tools/validate_repo.py
python tools/build_uit_campus.py --check
python tools/art/build_asset_index.py --check
python tools/midi_to_beatmap.py --check
python tools/audio/make_piano_samples.py --check
python tools/audio/make_bb_sfx.py --check
python tools/audio/make_ui_sfx.py --check
python tools/audio/make_bd_sfx.py --check
python tools/audio/make_pl_sfx.py --check
python tools/audio/make_pp_sfx.py --check
python tools/audio/make_cl_sfx.py --check
python tools/audio/make_cl_music.py --check
python tools/audio/make_gf_sfx.py --check
python tools/audio/make_fb_sfx.py --check
python tools/check_questions.py --check
python game/art_source/toa_c_interior_v01/make_toa_c_kit.py --check
python game/art_source/toa_b_interior_v01/make_toa_b_kit.py --check
python game/art_source/toa_a_interior_v01/make_toa_a_kit.py --check
python game/art_source/char_paperdoll_v04/make_paperdoll_v04.py --check
python game/art_source/brand_logos_v01/make_brand_tiles.py --check
python game/art_source/pingpong_room_v01/make_pingpong_room.py --check
python game/art_source/uit_campus_road_v03/build_campus_road_scene.py --check
python -m unittest discover -s tests -v
