# Campus layout review — Phase 1 (evidence-based layout proposal)

Status 2026-11-10, branch `docs/campus-layout-phase1`. **Review document — nothing has been applied
to scenes, sprites, generated resources or gameplay data.** Companion files:
[PREFLIGHT.md](PREFLIGHT.md), [SOURCES.md](SOURCES.md), [CONFLICTS.md](CONFLICTS.md),
[campus_layout.json](campus_layout.json), [APPEARANCE_EVIDENCE.md](APPEARANCE_EVIDENCE.md).

**Checkpoint closed 2026-11-10:** the owner answered Q1–Q9 (§8). **Phase 2 is not authorized yet**
(owner: "Not yet"); no capture tool, audit, relocation or art work has started.

## 1. One-paragraph summary

The runtime campus is the Sketchfab model "University of Information Technology - UIT" (Heli Ton,
CC BY 4.0) drawn at 256 px per model unit, origin at the Gate A anchor, rotated −136.34° for
presentation. Phase 1 established, for the first time, how big a model unit is: **about 24–25 m**
(two independent fits, 24.1 from Google Maps readings and 25.3 from OpenStreetMap; band 22–26.5),
so the authoring constant **11 px/m is inside the band** and stays. The more important finding is
that the model is **not uniformly scaled**: Tòa A, Tòa D and the gates sit within 6–13 m of their
mapped positions, while Tòa E is ~25 m off and ~12 m too short and Tòa B is ~20 % undersized
relative to OpenStreetMap. Building identities and storey counts (A 3, B 9, C 3, D 1, E 12, Nhà phục vụ sinh viên 2,
Canteen 1) are now source-backed; the Tòa C "3 or 4" question is closed at 3. The owner settled the
open items on 2026-11-10 (§8): origin, scale, north, naming, relocation policy and the campus date
(August 2026; CNTT.B5 not drawn). The owner's 2026 panoramas add one new finding: Tòa A and Tòa B
now have light-blue walls, while the game draws them cream/white (C-21, C-22).

## 2. Compact layout summary

Positions are in the proposed canonical frame (metres, +x right, +y down, origin = Gate A
reference point, same orientation as the game frame). "Godot" is the current scene position
(unchanged). Residuals are model-vs-real distances from the fits (Google pixel fit / OSM fit).

| Feature | Model id | Centre (m) | Godot px (current) | Long × short (m) | Storeys | Identity | Position | Residual (m) | Notes |
|---|---|---|---|---|---|---|---|---|---|
| Gate A — Cổng A, Hàn Thuyên | `gate_a` | (0, 0) | (0, 0) | opening ≈17.8 | — | verified | provisional ±15 | 13 / 8 | Origin; exact fence line unresolved (C-12) |
| Gate B — Cổng B, Xa lộ Hà Nội | `gate_b` | (−3, −264) | (−32, −2741) | — | — | verified | provisional ±30 | 30 / 13 | No art; marker only (C-06, C-17) |
| Tòa A | `building_07` | (−68, −79) | (−709, −819) | 98 × 54 | 3 | verified | **good** | 21 / 6 | OSM 61×94 m agrees with the model |
| Tòa B | `building_06` | (−91, −164) | (−938, −1704) | 73 × 34 | 9 | verified | fair | 9 / 15 | OSM 91×45 m → model ~20 % small (C-14) |
| Tòa C | `building_02` | (3, −172) | (33, −1784) | 108 × 29 | 3 | verified | **good** | 6 / — | Not in OSM; measured 95 m long (C-09) |
| C–E link | — | — | terrace (−621, −1948) | — | — | verified (360) | model | — | PD-027; extents unverified |
| Tòa D | `building_01` | (13, −248) | (135, −2573) | 25 × 13 | 1 | verified | **good** | 6 / 6 | OSM 18×17 m box |
| Tòa E | `building_04` | (1, −119) | (5, −1235) | 37 × 17 (h 44) | 12 | verified | **poor** | 40 / 25 | OSM 49×17 m; real h 46 m (C-05, C-14) |
| Nhà phục vụ sinh viên (Nhà ăn) | `building_05` | (−143, −222) | (−1482, −2299) | 46 × 40 | 2 | verified (owner) | fair | 19 / — | Beside Tòa B; in-game label stays "Nhà ăn" (C-03 resolved) |
| Canteen (formerly "Café Vối") | `building_03` | (−53, −227) | (−544, −2353) | 26 × 13 | 1 | verified (owner) | unverified | — | Beside Tòa C; display name "Canteen", ids keep `cafe_voi`; OSM shows a 2-level 25×32 m building here |
| Nhà xe (parking shed) | — | — | model strip, no game node | ~92 × 99 area | — | verified | OSM | — | not implemented |
| Sân bóng đá | — | — | Phase 02 court polygons | 65 × 51 | — | verified | OSM | — | partial |
| CNTT.B5 | — | null | — | null | null | verified (plan, tender) | unknown | — | `planned_only`; start unverified (C-11) |

Naming was settled by the owner on 2026-11-10 (§8, Q4): the drum-fronted building beside Tòa B is
"Nhà phục vụ sinh viên", also called Nhà ăn; the small hall beside Tòa C is the "Canteen".

## 3. Coordinate system

- **Canonical frame**: ground-plane metres, +x right, +y down, oriented exactly like the runtime
  game frame, origin at the Gate A reference point. Choosing the game orientation keeps the
  implemented mapping a pure scale: `metres = godot_px / px_per_m`.
- **Transform chain**: model (x, z) → rotate −136.34° about the gate_a anchor (−7.53, −0.41) →
  game-frame units → × 24.7 m/unit (provisional) → metres → × 10.36 px/m (= 256 / 24.7) → Godot px.
  The implemented part is model → px at 256 px/unit (`gate_demo_conversion.tres`); metres are
  derived. Source coordinates (model units, OSM lat/lon, Google readings) are kept in the JSON.
- **Origin definition (proposed)**: the midpoint of the Gate A opening between the fence ends on
  the Hàn Thuyên boundary — today the model anchor. Real-world estimate 10.870494, 106.802105 (Google
  pin) / 10.87044, 106.80205 (OSM gate nodes), ±15 m. The fence line itself was not resolved → Q1.
- **North (provisional)**: both fits place true north 4–6° west of the model's −Z axis; in the game
  frame north points to screen angle ≈138° (lower-left). This agrees with the legacy blueprint's
  qualitative "lower-left" estimate taken from the 2026 exam plan's compass. The −136.34° rotation
  remains a presentation choice; the in-game map label "hướng Bắc chưa xác minh" should stay until a
  field check.
- **Projection**: the Gate_Proj 3/4 sprite projection is a sprite-space rule and is untouched by any
  of this.

## 4. Calibration status (decides the 11 px/m question)

| Check | Model | Real | m/unit |
|---|---|---|---|
| Gate A ↔ Gate B (Google pins, measure tool) | 10.706 u | 255.66 m | 23.9 |
| Gate A ↔ Gate B (OSM gate nodes) | 10.706 u | 259.8 m | 24.3 |
| Gate A ↔ Tòa C centre (Google) | 6.971 u | 168.7 m | 24.2 |
| Gate A ↔ Tòa A (OSM) | 4.230 u | 94.1 m | 22.2 |
| Gate A ↔ Tòa D (OSM) | 10.065 u | 255.1 m | 25.3 |
| Tòa A ↔ Tòa D (OSM) | 7.605 u | 196.9 m | 25.9 |
| Tòa B ↔ Tòa D (OSM) | 5.392 u | 135.3 m | 25.1 |
| Gate A ↔ Tòa E (OSM) | 4.826 u | 97.5 m | **20.2** |
| Tòa A ↔ Tòa B (OSM) | 3.573 u | 108.1 m | **30.3** |
| Tòa E ↔ Tòa D (OSM) | 5.250 u | 158.7 m | **30.2** |
| Tòa E height (2013 article: 46 m) | 1.772 u | 46 m | 26.0 |
| Tòa C long side (Google ends) | 4.355 u | 95 m | 21.8 |
| Similarity fit, Google readings (8 landmarks) | — | RMS 21 m | **24.1**, rot −4.4° |
| Similarity fit, OpenStreetMap (6 landmarks) | — | RMS 14 m | **25.3**, rot −6.1° |

- **Result**: 24.7 m/unit (midpoint), band 22–26.5 → **10.4 px/m (band 9.7–11.6)**.
- **Verdict on 11 px/m**: it was an assumption (23 m/unit) that happens to fall inside the band,
  about 6 % above the midpoint. **Keep it as the authoring constant.** No pixel scale, sprite or
  conversion resource changes are proposed.
- **Why "provisional"**: Google imagery is oblique (roofs displaced), pins are not gate openings,
  OSM is volunteer-mapped, Tòa C / Nhà ăn / Café Vối have no OSM footprints, and the model itself
  is distorted (C-13): the three bold pairwise values differ by ±20 % from the rest, far beyond
  reading error.
- **Method notes**: interactive viewing only; point coordinates, OSM tags/centres and one
  measure-tool distance; nothing traced or downloaded. Attribution for any OSM-derived geometry:
  "© OpenStreetMap contributors, ODbL 1.0".

## 5. Evidence status per building (identity → position → footprint → storeys)

| Building | Identity | Position | Footprint | Storeys | Appearance sources |
|---|---|---|---|---|---|
| Tòa A | verified (S02, S07, S10, S15) | provisional, good | provisional (OSM 61×94 agrees) | 3 provisional (rooms A1xx–A3xx) | 360 porch/lobbies only; **no frontal facade** |
| Tòa B | verified | provisional, fair | model ~20 % small vs OSM | 9 verified | 360 "Sảnh nhà B"; convex side unseen |
| Tòa C | verified | provisional, good | model only (not in OSM) | 3 verified | 360 "Sân bóng", "Sân gạch"; photo toac/1 |
| Tòa D | verified (S08) | provisional, good | provisional (OSM box) | 1 provisional | photo toad/1; 3D-site photo |
| Tòa E | verified | provisional, **poor** | model short vs OSM | 12 verified (46 m) | 360 several; roof letters photo |
| Nhà phục vụ sinh viên (Nhà ăn) | verified (owner 2026-11-10) | provisional, fair | model only | 2 provisional | 360 "Nhà dịch vụ"; 3D-site pano 25 |
| Canteen (ex "Café Vối") | verified (owner 2026-11-10) | unverified | model only; OSM has a bigger 2-level building here | 1 provisional | photo voicafe/1 |
| Gate A | verified | provisional ±15 m | opening ≈17.8 m unverified | — | 360, 3D-site pano 01, user photos |
| Gate B | verified | provisional ±30 m | none | — | 360 "Công sau UIT" |

## 6. Most important unresolved conflicts

1. **C-13 / C-14 — model distortion**: no single scale fits; B and E are undersized, E is ~25 m off.
   Any P3a move must be decided per building with its collision, triggers and roads.
2. **C-21 / C-22 — 2026 wall colours**: the owner's panoramas show Tòa A and Tòa B with light-blue
   walls; the game's sprites are cream/white. Art change, not authorised; to be ranked in Phase 2.
   (C-03 naming is resolved: `building_05` = Nhà phục vụ sinh viên / Nhà ăn, `building_03` = Canteen.)
3. **C-05 — Tòa E**: the game's most prominent building has the weakest position evidence.
4. **C-12 — Gate A origin**: the anchor is sensible but the fence line and opening width are unmeasured.
5. **C-11 / C-18 — campus date**: the model (2026-08), the tour (≤2024), the Ban QLCS photos
   (pre-2015) and CNTT.B5 (2026–27) describe different moments.
6. **C-06 — Gate B**: 30 m disagreement; harmless today, blocking for any Gate B art.

Closed in Phase 1: C-04 (Tòa C = 3 storeys), C-02 (Café Vối `floors: 2` is an artefact), C-20
(model provenance confirmed to the 3D site and the CC BY 4.0 record).

## 7. What Phase 1 did not do

- No scene, sprite, tileset, conversion resource, gameplay data or test was modified. `git status`
  shows only the five docs, `docs/README.md`, `.gitignore` and `ref/README.md`.
- No Google Maps imagery was traced or downloaded; no panoramas, tiles or models were fetched.
- `NewMap.glb` and the user's 360 application were not available (recorded as unavailable).
- Roads and paths are carried as the model's polygons with provisional widths; no centrelines were
  surveyed. Landscaping and decorative assets were inventoried (PREFLIGHT §3) but not audited.
- The 2026 3D-site panoramas (53 scenes) could not be rotated in the browser pane; only "Cổng A"
  was viewed.

## 8. Approval questions and owner decisions (answered 2026-11-10)

| # | Question | Owner decision |
|---|---|---|
| Q1 | Accept "midpoint of the Gate A opening between the fence ends on the Hàn Thuyên boundary" as the canonical origin definition, keeping the current anchor coordinates? | **Yes** |
| Q2 | Accept 24.7 m/unit (band 22–26.5) as the provisional calibration and keep 11 px/m as the authoring constant? | **Yes** |
| Q3 | Accept the provisional north (screen angle ≈138°, model −Z ≈ 4–6° W of north) and keep the −136.34° presentation rotation and the "chưa xác minh" map label? | **Yes** |
| Q4 | Which building is officially "Nhà phục vụ sinh viên", and is "Café Vối" the right name for `building_03`? | **"Nhà phục vụ sinh viên" is the building beside Tòa B (`building_05`), also called Nhà ăn.** In-game label stays "Nhà ăn". **`building_03`, beside Tòa C, is renamed "Canteen"** for display; stable ids keep `cafe_voi` (delivered by the separate rename PR) |
| Q5 | Tòa E: keep as is, or plan a P3a shift toward the OSM footprint? | **Keep as is for now** |
| Q6 | Which campus date should the game depict? | **August 2026**; CNTT.B5 stays `planned_only` |
| Q7 | Accept the P3a policy "per-building, evidence-gated moves; never one global transform; roads re-fitted between moved buildings"? | **Yes** |
| Q8 | Does metric fidelity of Tòa B / Tòa E size matter for the vertical slice? | **Not for the slice** |
| Q9 | Which captures will you supply? | Two screenshots of the 3D site's own panoramas, stored in `ref/raw/owner_2026-11-10/` (SOURCES S27, S28): **03 "Đường vào tòa nhà A"** = the main entrance of Tòa A (the forecourt entrance the game already draws) and **21 "Sân khấu B"** = the concave side of Tòa B. For other viewpoints the owner directs us to the panoramas on cs.uitmap.site (see [APPEARANCE_EVIDENCE.md](APPEARANCE_EVIDENCE.md)) |

Consequences recorded elsewhere: conflict statuses in [CONFLICTS.md](CONFLICTS.md) (C-01, C-03, C-05,
C-08, C-11, C-12, C-13, C-14, C-18 updated; C-21 and C-22 added for the 2026 wall colours of Tòa A and
Tòa B), `owner_decisions` in [campus_layout.json](campus_layout.json).

**Next gate:** Phase 2 (map audit with a Godot capture tool) starts only when the owner authorizes it.
