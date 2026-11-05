# Campus Reference & Verification

## Gameplay placements on the pixel campus — 2026-11-05

The first quest adds **game-only, provisional** placements to `scenes/main/main.tscn`. None of
them is a claim about the real campus:

| ID | Position (main-scene px) | Basis |
|---|---|---|
| `loc_gate_a_arrival` | (-4, -150) | Just inside Gate A spawn; convenience point |
| `loc_toa_a_front` | (-716, -436), r 40 | Next to the front-most corner of the Tòa A draft footprint (`building_sprites.json` pivot). No real entrance, door or access route is implied. |
| `npc_guide_an` | (40, -168) | Near spawn, for the quest giver |
| `npc_student_binh` | (-660, -428) | Near `loc_toa_a_front` |
| `npc_student_chi` | (-300, -248) | Ambient, on the paved area between the gate and Tòa A |

All NPCs, names and dialogue are fictional. `placement_verified` stays false for these
locations, and quest text only names the documented building identity ("Tòa A").

## Fence sprite reference review — 2026-11-04

The user supplied a fence photograph for two modular art candidates, preserved
at `game/references/uit_fence_review_v1/user_fence_photo.png`. It shows yellow
concrete pillars with shallow pyramid caps, pointed metal pickets, two rails
and a low irregular dark-stone base. Location, date, physical dimensions and
reference rights have not been independently verified. Fresh pastel-yellow
paint and pristine white metal are requested artistic renovations, not verified
current campus conditions. Candidates in `assets/campus/fence/` await approval;
no placement, campus mapping claim or Godot integration is authorized by them.

## Phase 01 research — 2026-11-04

The official diagram is now cross-referenced against rendered tour viewpoints,
an independent north-up map and historical official planning context. Geographic
north is estimated toward screen lower-left; no calibrated bearing/metre scale
or current boundary vertices were obtained. OpenStreetMap returned a server-load
error. See [research](campus/UIT_RESEARCH.md) and the generated
[landmark inventory](campus/UIT_LANDMARKS.json) for field-level confidence.

New parking, sports, service, tree and rear-gate representations are provisional.
The tour service/canteen correspondence is UNKNOWN. Generic court markings,
shelters, tree positions, rear-gate texture and rectangular enclosure do not
claim faithful geometry, equipment, species or current access. No third-party
imagery is a runtime texture. Canonical editable game data is
`data/campus/uit_layout.json`. Exact geometry flags remain unverified.

## Layout correction — 2026-11-04

The labeled diagrams in the [official 2026 exam article](https://www.uit.edu.vn/bai-viet/danhgianangluc2026-thi-sinh-luu-y-khi-tham-du-ky-thi-danh-gia-nang-luc-2026-tai-uit) now establish relative A–E placement and the main/secondary gate relationships. The rendered article exposed content omitted by text fetching. The bottom-main-gate diagram is the game orientation: A left/E right near arrival, B above A, C right of B/above E, D beside the upper secondary gate. This supersedes the historical statement below that no labeled plan was verified.

See [UIT_LAYOUT.md](archive/campus/UIT_LAYOUT.md) for citations, landmark evidence, data coordinates, tests and uncertainties. Reference-only diagram copies and hashes are under `game/references/uit_layout/`; redistribution rights are unknown. No reference image is a runtime asset. Exact footprints, entrance sides, scale, geographic bearings, boundary and current access remain unverified. `placement_verified` stays false for exact geometry; placement resources record the narrower relative evidence. Existing gate props and all art remain unchanged.

## UIT entrance concept references — 2026-11-04

The user supplied a wide entrance photograph and a stone-sign close-up for
concept generation. Copies are in `game/references/uit_gate/`; their capture
dates, photographer and redistribution rights are unknown. They visibly support
low white retractable accordion gates, a blue-white booth behind/left of a broad
brown-gold stone sign on the right, dense trees and a tall glass building behind.
No overhead entrance arch is visible. This does not establish current conditions,
surveyed dimensions or a campus map. Main sign lettering is visible; fine contact
details and historical address require human confirmation.

Two built-in image_gen concepts are registered in `uit_gate_concepts.json`.
The user selected A and subsequently requested individual props and Godot
integration. Requested delivery copies are under
`assets/campus/uit_gate/concepts/`; source copies are under `game/art_source/`.
The original concepts retain camera/proportion/grid limitations. Reduced prop
variants now run in a local prototype at gameplay position (640,800); this is
not a surveyed entrance or a claim of current contact/address details. No tree
or glass-building replacement was generated. Photo redistribution rights and
final production visual review remain open; manifests stay at review while
recording runtime files and integration links. The 16px runtime baseline remains
unchanged; concepts use a 32px reference. See [archive/UIT_ENTRANCE_PLAYTEST.md](archive/UIT_ENTRANCE_PLAYTEST.md).

## Historical Day 3 evidence review — 2026-11-03

**The Day 3 map is a provisional gameplay layout, not a surveyed UIT plan.** Building names A–E are verified; their placement, footprints, entrances, paths, planting and perimeter are provisional. Screen up is not geographic north. Pixels do not imply real-world distances.

Sources inspected:

1. [Ban Quản lý Cơ sở: Sơ đồ tổng thể các tòa nhà](https://banqlcs.uit.edu.vn/so-do-tong-cac-toa-nha-truong-dai-hoc-cong-nghe-thong-tin), published 2024-08-21. The page and six linked photos were accessible. Despite the title, the supplied material is oblique aerial/ground photography, without a labeled, scaled site plan. It supports a campus with buildings, paved circulation and green space; it does **not** reliably identify A–E or establish their geometry. Photograph capture dates/currentness are unknown.
2. [UIT training portal: Lịch phòng](https://daa.uit.edu.vn/lichphong). Its building tabs explicitly list **TÒA NHÀ A, B, C, E**. Used only to confirm building identities, not room functions, schedules or positions.
3. [UIT: Đăng ký lớp cảm tình Đoàn năm 2025](https://www.uit.edu.vn/bai-viet/dang-ky-lop-cam-tinh-doan-nam-2025), published 2025-03-05. The contact address explicitly names **Tòa nhà D**. Used only to confirm D exists; no office or event system is implemented.

The linked 2023 English terminology PDF returned 404, and some UIT news pages exposed only article headings. Those sources are not used as verification evidence. No current, labeled campus site plan was verified.

## Historical Day 3 confirmation checklist (before layout correction)

| Fact | Evidence/status | Day 3 treatment |
| --- | --- | --- |
| Building identities A, B, C, E | Official training portal | Include verified names |
| Building identity D | Official UIT article | Include verified name |
| Relative placement / orientation of A–E | Not established by labeled evidence | Explicitly provisional arrangement |
| Footprints, scale, building height / appearance | Not verified per named building | Original generic placeholders; no floor-count claims |
| Public entrances and accessible approaches | Not verified | Game-only recessed entry aprons; no interiors |
| Gates, paths and roads | Photos show circulation, not a verified network | Connected game-only loop and spurs |
| Vegetation and outdoor gathering space | Broadly visible in photos | Decorative placeholder lawn / plaza, no named real POIs |
| Campus perimeter / outside access | Not surveyed | Rectangular gameplay fence; no claim of real boundary |
| Other major buildings / changed construction | Needs current campus review | Do not claim A–E is an exhaustive real-campus inventory |

## Stable location register

| Location ID | Name | Identity evidence | Placement / entrance confidence | Status |
| --- | --- | --- | --- | --- |
| `uit_building_a` | Building A | Source 2 | Relative ordering checked; exact geometry unverified | Identity verified; schematic blockout |
| `uit_building_b` | Building B | Source 2 | Relative ordering checked; exact geometry unverified | Identity verified; schematic blockout |
| `uit_building_c` | Building C | Source 2 | Relative ordering checked; exact geometry unverified | Identity verified; schematic blockout |
| `uit_building_d` | Building D | Source 3 | Relative ordering checked; exact geometry unverified | Identity verified; schematic blockout |
| `uit_building_e` | Building E | Source 2 | Relative ordering checked; exact geometry unverified | Identity verified; schematic blockout |
| `blockout_arrival` | Arrival | Game design only | Unverified | Provisional spawn / approach |
| `blockout_plaza` | Plaza | Game design only | Unverified | Provisional outdoor meeting anchor |
| `blockout_green` | Green | Game design only | Unverified | Provisional outdoor meeting anchor |

`uit_` identifies a verified building name, not verified geometry. `blockout_` denotes a game-only location. IDs must survive art replacement or later relocation. Future schedules can target entry/outdoor markers; Day 3 adds no schedules, NPCs or quest behavior.

## Rights and next field review

The planned `uit_gate` art manifest has no gate-specific reference, verified
appearance, lettering, footprint or placement. Its 128×96 target canvas is a
proposed game-art budget only. Obtain authorized current references and record
their source, rights and reviewer before treating any gate depiction as accurate.

The official page credits Ngô Hưng / Kỷ yếu Sài Gòn for photography. Reuse permission is unknown. Photos were inspected as references only and are not shipped as game assets; all blockout art is original placeholder geometry. No precise photo tracing was performed.

Before calling the layout campus-accurate, confirm the March 2026 diagram against current field evidence, verify public approaches and footprints, check additional major buildings and construction changes, and replace the game-only boundary. Record source, date, confidence and reviewer for every spatial correction. Avoid restricted or unsafe access details.

## 3D-derived 2D prototype (Phase 02) — 2026-11-05

`game/scenes/campus/Campus2DPrototype.tscn` is generated from the Phase 01 export of the UIT 3D campus
website model (`game/data/campus_3d/`, provenance in `PROVENANCE.md`). It is a validation prototype, not the
production campus, and makes no new campus claims:

- Geometry comes from a third-party 3D model (Heli Ton, CC BY 4.0). It matches that model, not a survey.
- Real-world scale (metres per unit) and geographic north: **UNVERIFIED**. 256 px/unit is a game choice.
- Building identities (Tòa A–E, Café, Nhà ăn) come from the 3D site's confirmed hitboxes; gate names come
  from its labels (Cổng A – Hàn Thuyên, Cổng B – Xa lộ Hà Nội). Entrances are unknown.
- 335 Phase 01 records are flagged for review (unidentified structures, surfaces and furniture).

See `docs/campus/COORDINATE_SYSTEM.md`, `docs/campus/LAYOUT_WORKFLOW.md` and `docs/archive/campus/PHASE_02_VALIDATION.md`.
