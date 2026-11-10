# Campus layout — conflict and decision register (Phase 1)

Status 2026-11-10 (owner decisions of that date recorded per entry). Every entry separates **Evidence**, **Interpretation**, **Proposed resolution**,
**Remaining uncertainty** and **User verification required**. Source IDs refer to
[SOURCES.md](SOURCES.md). Nothing here has been applied to scenes or sprites.

Resolution codes: `OPEN` (needs the owner), `PROPOSED` (recommendation ready, needs approval),
`RECORDED` (no action; documented difference), `ACCEPTED` / `RESOLVED` / `DECIDED` (owner decided),
`DEFERRED` (owner: not now).

## C-01 — Metres per model unit: 23 (assumed) vs 24–25 (measured)  — `ACCEPTED`
- **Evidence:** HANDOFF files and `measure_b.py` assume 23 m/unit → "≈11 px/m" (S13). `campus_metadata.json` estimates 20–30 from Tòa E's height and lamp height (S09). `COORDINATE_SYSTEM.md` reasons with ≈25. 2026-11-09 fits: Google readings (S03), 8 landmarks → 24.1 m/unit, RMS 21 m; OpenStreetMap (S15), 6 landmarks → 25.3 m/unit, RMS 14 m. Direct checks: gate-to-gate 255.66 m (pins) / 259.8 m (OSM nodes) over 10.71 units → 23.9 / 24.3; Tòa E height 46 m (S20) / 1.772 units → 26.0.
- **Interpretation:** The model is roughly to scale; the best single value is 24–25 m/unit (10.2–10.6 px/m). The prior 23 (11 px/m) is within the band. See C-13 for why no single value fits everywhere.
- **Proposed resolution:** Record 24.7 (midpoint, band 22–26.5) as the provisional calibration in `campus_layout.json`; keep **11 px/m as the authoring constant** (no pixel-scale change, no sprite regeneration). Re-check once a nadir plan or field measurement exists.
- **Remaining uncertainty:** ±2 m/unit globally; local model distortion up to ±20 % (C-13).
- **User verification required:** Accept the provisional value and the "keep 11 px/m" rule (LAYOUT_REVIEW Q2).
- **Owner decision (2026-11-10):** Accepted — 24.7 m/unit (band 22–26.5) is the provisional calibration; 11 px/m stays the authoring constant (Q2).

## C-02 — Café Vối storeys: `building_sprites.json` says 2, all descriptions say 1 tall hall  — `PROPOSED`
- **Evidence:** `tools/art/render_building_drafts.py` derives `floors = round(height/0.1477)`; Café Vối is 0.31 units tall → 2 (S09). `CAMPUS_REFERENCE.md`, the café HANDOFF and PD-030 describe a tall one-storey hall with a gable roof; the UIT photo `voicafe/1` (S11) shows one storey.
- **Interpretation:** The 2 is a height-quantisation artefact, not a floor count. The v02 sprite already draws one storey.
- **Proposed resolution:** Treat `floors` in `building_sprites.json` as "height units", not storeys; record storeys = 1 in the layout. No file change in Phase 1 (the field is generated).
- **Remaining uncertainty:** None material.
- **User verification required:** No.

## C-03 — "Nhà phục vụ sinh viên" / "Căn tin" / "Nhà ăn" / "Café Vối": which name belongs to which building  — `RESOLVED`
- **Evidence:** The 3D site (S10) labels `building_05` **"Nhà ăn — 2 TẦNG"** and `building_03` **"Café Vối — NHÀ PHỤC VỤ SINH VIÊN"**. Google Maps (S03) pins **"Căn tin UIT (Nhà phục vụ sinh viên)"** on the red-roofed drum at the model's `building_05` position and puts a plain label "Canteen ĐH CNTT" ≈25 m from the model's `building_03`. The 2026 exam plan (S02) labels **"CĂN TIN"** north-east of Nhà C near Cổng B (the `building_05` area) and does not label a services house; its text and the 2024 guidance (S17) put the exam council room in **"Nhà phục vụ Sinh viên"** without saying where. The 360 tour (S01) names the 2-storey white/light-blue building with a semicircular glass end **"Nhà dịch vụ"** (= the model's drum `building_05`); the 3D site's own panorama 25 is "Trước nhà phục vụ sinh viên". OSM (S15) has an unnamed 2-level `building=school` way (25×32 m) ≈20 m from the model's `building_03`. The 1/500 plan (S18) plans **"CNTT.A2 CĂN TIN (600 CHỖ)"** and "A3 … dịch vụ". `CAMPUS_REFERENCE.md` uses 'nhà phục vụ sinh viên' for **both**. No web source names "Café Vối" at all (S19).
- **Interpretation:** Two buildings, three names in circulation. The drum (`building_05`) is the canteen ("Căn tin"/"Nhà ăn") and is what Google and the tour call the services house; the 3D site transfers "Nhà phục vụ sinh viên" to the small café hall (`building_03`). The café's real structure may be the 2-storey 25×32 m OSM building rather than the model's 26×13 m one-storey hall.
- **Proposed resolution:** Layout display names: `bld_nha_an` = "Nhà ăn (Căn tin / Nhà phục vụ sinh viên?)", `bld_cafe_voi` = "Café Vối (name unverified)". Do not rename gameplay ids (`loc_nha_an_door`, `loc_cafe_voi`, `door_nha_an`, `counter_cafe_voi`). Fix the duplicate label in `CAMPUS_REFERENCE.md` in a later docs PR.
- **Remaining uncertainty:** Which building officially carries "Nhà phục vụ sinh viên"; whether Café Vối is a separate building or a tenant; the café's real size.
- **User verification required:** Yes — the owner knows the campus (LAYOUT_REVIEW Q4).
- **Owner decision (2026-11-10):** "Nhà phục vụ sinh viên" is the building beside Tòa B (`building_05`), also called Nhà ăn; the in-game label stays "Nhà ăn". The building beside Tòa C (`building_03`) is renamed **"Canteen"** for display. Stable ids keep `cafe_voi` / `nha_an`. The display rename (location name, dialogue speaker, in-game map label) and the `CAMPUS_REFERENCE.md` fix are delivered by the separate PR `feat/canteen-rename`. Still unverified: whether the real building at that spot is the 2-storey 25×32 m structure OSM maps (Q4).

## C-04 — Tòa C storeys: model 3 vs photo possibly 4  — `RECORDED` → resolved as 3
- **Evidence:** Model 3 (S09); 3D site "3 TẦNG" (S10); room codes C104–C318 only, no C4xx in the room schedule, the classroom sheet or the 2026 exam ranges (S07, S16, S02); the 360 "Sân bóng" view shows ground + 2 upper window rows with a taller central portico block (S01). The UIT photo `toac/1` (S11) that seemed to show four levels is the only dissenting item.
- **Interpretation:** Three storeys with a taller lobby block; the photo impression was the portico.
- **Proposed resolution:** Keep 3. Close.
- **Remaining uncertainty:** None material.
- **User verification required:** No.
- **Update (2026-11-10):** panorama 40 shows the centre block one level taller than the 3-storey wings, which explains the photo (see C-23).
- **Update (2026-11-10, v03):** the game now draws the centre block with 4 storeys; the wings keep 3.

## C-05 — Tòa E position and size: model vs OSM/satellite  — `DEFERRED`
- **Evidence:** Google roof-centre reading (S03) → residual 40 m, but the 12-storey roof is displaced in oblique imagery. OSM way 693343289 (S15, `name=E`, levels 12) centre 10.86975, 106.80260 → residual **24.6 m** under the OSM fit, still the largest. OSM footprint **49×17 m** vs model 37×17 m (at 24.7 m/unit). Tòa A and Tòa D fit within 6 m. Real height 46 m (S20) vs model 43.8 m.
- **Interpretation:** The model's E is ~12 m too short along its axis and sits ~25 m from the mapped footprint (towards the model's +X, i.e. roughly east). Since the sprite is drawn from the model, lengthening it is an art change (not authorised); moving it is a P3a decision.
- **Proposed resolution:** Do not move or resize E on this evidence alone. Decide in P3a with the owner: (a) keep as is, (b) shift the E block + collision + `loc_toa_e_door` by the fitted offset, (c) commission a v03 sprite later. A nadir plan or the 3D-site panorama "07 Sân giữa tòa nhà A - E" would settle it.
- **Remaining uncertainty:** 10–25 m position, ~12 m length.
- **User verification required:** Yes (Q5).
- **Owner decision (2026-11-10):** Keep Tòa E as is for now (Q5). Revisit only with new evidence.

## C-06 — Gate B position: model anchor vs Google pin differ by ≈30 m  — `DECIDED`
- **Evidence:** Fit residual 29.8 m. The model `gate_b` anchor is a landmark point (no footprint). The Google pin "UIT - Cổng B" sits on a lane leading to Đường Song Hành Xa lộ Hà Nội (S03). Gate-to-gate distance using the pins (255.66 m) still gives a consistent 23.9 m/unit.
- **Interpretation:** Either the pin is on the lane rather than the gate line, or the model's gate B is misplaced. Gate B has no art and no gameplay, so nothing depends on it yet.
- **Proposed resolution:** Keep the model anchor; mark `gate_b` position provisional ±30 m; resolve when Gate B art is planned.
- **Remaining uncertainty:** 30 m.
- **User verification required:** No (answered 2026-11-10).
- **Owner decision (2026-11-10):** Gate B art was authorized and built as `World/GateBArtSet`. The set is centred on the **model anchor**, so the Google pin is not followed and the position stays `provisional ±30 m`; nothing in the game depends on the exact metre. If a survey later moves the gate, only the one instance position in `main.tscn` changes.


## C-07 — Tòa A and Nhà ăn positions: residuals ≈20 m  — `RECORDED`
- **Evidence:** Fit residuals 20.6 m (A) and 19.1 m (Nhà ăn) (S03 vs S09). A's reading was the roof centre of the two octagonal wings; Nhà ăn's was the red-roofed drum centre.
- **Interpretation:** Within the combined reading error (±6–10 m) plus plausible model error; no clear direction of correction.
- **Proposed resolution:** No move proposed. Record as provisional.
- **User verification required:** No.

## C-08 — North: legacy "lower-left" vs fitted bearing  — `ACCEPTED`
- **Evidence:** Legacy blueprint estimates north toward screen lower-left (vector −0.8, 0.6) from the exam diagram orientation (S02, S13). The 2026-11-09 fit gives north at screen angle 138° in the runtime frame (also lower-left) and model −Z ≈ 4° west of north (S03).
- **Interpretation:** Two independent routes agree qualitatively. Still not a compass measurement.
- **Proposed resolution:** Record north as PROVISIONAL (138° screen angle) in `campus_layout.json`; keep the −136.34° presentation rotation unchanged; keep the in-game map label "hướng Bắc chưa xác minh" until confirmed.
- **User verification required:** No (optional field check).
- **Owner decision (2026-11-10):** Accepted as provisional; presentation rotation and the "chưa xác minh" label stay (Q3).

## C-09 — Building lengths vs model: Tòa C −10 %, Tòa E +5…15 %  — `RECORDED`
- **Evidence:** Tòa C long side measured 95 m (ends at 10.869410, 106.802740 → 106.803609) vs model 4.355 units = 105 m at 24.1 (S03/S09). Tòa E roof 38–42 m vs model 1.5 units = 36 m.
- **Interpretation:** Endpoint picking on the C wings may have missed the west block; E's roof overhang/canopy may exceed the wall footprint. Both within the stated calibration band.
- **Proposed resolution:** Keep model footprints; note dimension band in the layout. Re-measure in Phase 2 if a nadir plan appears.
- **User verification required:** No.

## C-10 — Two coordinate systems and three "layout" files  — `PROPOSED`
- **Evidence:** `data/campus/uit_layout.json` → `UIT_LANDMARKS.json`/`UIT_BLUEPRINT.png` (legacy schematic, validated in CI, used by nothing at runtime); `game/data/campus_3d/campus_layout.json` (3D export, runtime input); new `docs/campus/campus_layout.json` (Phase 1 review proposal).
- **Interpretation:** The legacy artefacts now mainly cost CI time (CRLF failures) and can mislead readers (`AGENTS.md`, `docs/README.md` present them as maintained).
- **Proposed resolution:** Phase 1 only documents the relationship (PREFLIGHT §4). A later docs PR may retire or clearly label the legacy schematic; out of scope here.
- **User verification required:** Decide later.

## C-11 — Dated change: CNTT.B5 construction  — `DECIDED`
- **Evidence:** The 1/500 plan (S18, approved 2016-06-25) lists "CNTT.B5 KHỐI PHÒNG HỌC - PHÒNG MÁY THỰC HÀNH A". Báo Đấu thầu (S21, 2026-10-27): tender closed 2026-10-05, winner Phú Gia, 345-day build, **contract not yet signed**. No UIT/ĐHQG groundbreaking announcement, position, footprint or storey count was found. The 3D site (S10, © 2026) and the model show no construction site. The brief calls the construction "newly started".
- **Interpretation:** The project is real and imminent, but "started" is **unverified** as of 2026-11-09; its location on campus is unknown (the 1/500 plan thumbnail is too small to place B5).
- **Proposed resolution:** `planned_only` entry with null geometry and a dated history (2016 plan, 2026-10 tender). Never auto-add to the playable map. Re-check for a groundbreaking notice before Phase 3.
- **Remaining uncertainty:** Start date, position, size.
- **User verification required:** Whether the game depicts the campus "as of" the model (2026-08) or tracks 2026–2027 construction (Q6); whether the owner has first-hand knowledge of where B5 is being built.
- **Owner decision (2026-11-10):** The game depicts the campus as of **August 2026**; CNTT.B5 stays `planned_only` and is not drawn (Q6).

## C-12 — Gate A origin definition  — `ACCEPTED`
- **Evidence:** Runtime origin = model `gate_a` anchor (−7.53, −0.41) = midpoint between the Phase 01 fence ends; in-game opening 184.56 px (≈17 m at 10.6 px/m). Google pin on the entrance apron (S03), ±15 m from the fence line. User gate photos (S12) show low retractable leaves, a booth left and a stone sign right; no arch.
- **Interpretation:** The anchor is a reasonable "centre of the gate opening on the boundary", but no source fixes the boundary line or the opening width.
- **Proposed resolution:** Adopt "midpoint of the Gate A opening between the fence ends on the Hàn Thuyên boundary" as the canonical origin definition; keep the current anchor coordinates; record the opening width as unverified.
- **User verification required:** Yes (Q1).
- **Owner decision (2026-11-10):** Accepted — origin = midpoint of the Gate A opening between the fence ends; anchor coordinates unchanged (Q1). Opening width remains unmeasured.

## C-13 — The 3D model is not uniformly scaled  — `ACCEPTED`
- **Evidence:** Pairwise OSM distances divided by model distances (S15/S09): gate A–gate B 24.3, gate A–Tòa A 22.2, gate A–Tòa E 20.2, gate A–Tòa D 25.3, Tòa A–Tòa D 25.9, Tòa B–Tòa D 25.1, **Tòa A–Tòa B 30.3**, **Tòa E–Tòa D 30.2** m/unit; E height 26.0. Reading error is ±5 m, far smaller than this spread.
- **Interpretation:** The Sketchfab model was hand-built in SketchUp (S23) and compresses the B–E–centre region relative to A, D and the gates. Any single scale leaves 10–25 m local errors; a rubber-sheet correction would move buildings relative to each other and their roads.
- **Proposed resolution:** Phase 1 records one global scale (C-01) and per-building residuals. P3a should decide per building from the residual table rather than apply one transform; roads/paths between moved buildings must be re-fitted.
- **Remaining uncertainty:** Exact distortion field; Tòa C, Nhà ăn, Café Vối lack OSM data.
- **User verification required:** Acceptance of the "per-building, evidence-gated" relocation policy for P3a (Q7).
- **Owner decision (2026-11-10):** Accepted — P3a moves are per building and evidence-gated; never one global transform; roads re-fitted between moved buildings (Q7).

## C-14 — Tòa B and Tòa E undersized relative to OSM; Tòa A matches  — `DEFERRED`
- **Evidence:** OSM bboxes (S15) vs model at 24.7 m/unit: A 61×94 m vs 54×98 m (match); **B 91×45 m vs 73×34 m** (model ≈20 % small; OSM arc may include the amphitheatre); **E 49×17 m vs 37×17 m**; D 18×17 m vs 25×13 m (model longer; OSM D is a 4-node box).
- **Interpretation:** B's and E's v02 sprites, measured from the model, are probably 15–25 % smaller than the real buildings relative to A. At 11 px/m a 16×24 px player is 1.5 m wide, so the undersize reads as "buildings slightly small", not as a glaring error.
- **Proposed resolution:** No sprite change in Phase 3 without explicit authorisation (approved art). Record the discrepancy; if the owner wants metric fidelity, schedule B/E v03 drafts in a later art phase.
- **Remaining uncertainty:** OSM bbox vs footprint for the B arc.
- **User verification required:** Whether metric fidelity of B/E matters for the vertical slice (Q8).
- **Owner decision (2026-11-10):** Not needed for the vertical slice (Q8). No B/E resize or v03 draft is planned.

## C-15 — Tòa B storey count: 9 (OSM, rooms) vs ≈6 corridor levels seen in the 360 "Sảnh nhà B" view  — `RECORDED`
- **Evidence:** OSM `building:levels=9` (S15), rooms up to B9.02 (S07, S16, S02), 3D site "9 TẦNG" (S10) vs the inspector's uncertain count of about six open-corridor levels from the courtyard (S01).
- **Interpretation:** The courtyard view shows the stepped blocks (ground+4…ground+9 per the B HANDOFF); the tallest block is cut off. 9 stands.
- **Proposed resolution:** Keep 9. No action.
- **User verification required:** No.

## C-16 — Campus area: 133,900 m² (planning) vs 12.3 ha vs >14 ha vs OSM ≈7.8 ha  — `RECORDED`
- **Evidence:** S04 (official planning area), S14 (Wikipedia, uncited), S26 (hocmai, uncited), S15 (mapped polygon).
- **Interpretation:** Planning area ≠ fenced campus; the OSM polygon is the only mapped boundary and probably omits undeveloped land. None of these is needed for the playable map.
- **Proposed resolution:** Record; do not use any of them for scale.
- **User verification required:** No.

## C-17 — Gate B appearance in the game (none) vs the 360 view  — `RESOLVED`
- **Evidence:** 360 "Công sau UIT" (S01): two tan/yellow-brick pillars, orange-painted metal swing gate, brown stone sign "ĐẠI HỌC QUỐC GIA TP. HỒ CHÍ MINH / TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN" with address lines on the left pillar, yellow single-storey guard house on the right, narrow hẻm outside. The model has three `gate_structure` records near `gate_b`. The game shows a Phase 02 marker and label only.
- **Interpretation:** Enough visual evidence exists for a Gate B art task; none for its exact position (C-06).
- **Proposed resolution:** Out of Phase 3 scope unless the owner adds it; keep the record for the art backlog.
- **User verification required:** No.
- **Owner decision (2026-11-10):** built as `World/GateBArtSet` — two tan brick piers, a **closed** yellow steel bar gate, a cream guard booth with yellow grilles west of the opening, the brown stone sign on the east pier, a red parasol with plastic chairs, a warning sign, a bin, two hedge blocks and a concrete apron with a lane out to the highway. Where the two sources disagree the 2026 panorama wins (yellow bars and a cream booth, not S01's orange leaves and yellow guard house), because the campus is depicted as of August 2026. **Not drawn:** the grey lattice shed, the green wheelie bins and the anniversary banner outside the gate, and the hẻm and viaduct beyond it. The gate opening is 96 px wide, taken from the two `gate_structure` bar fragments; the real gate line sits about 17° off horizontal and the set is drawn horizontal because `STYLE_GUIDE.md` forbids rotated sprites.


## C-18 — Source dates: Việt Panorama tour (≤2024-06) vs 3D site and its panoramas (2026-08) vs Ban QLCS photos (pre-2015 construction visible) vs model (SketchUp, published 2026-08)  — `DECIDED`
- **Evidence:** S01 server `lastModified` 2024-06-04, smaller trees, no pickleball courts; S10 `social-preview-20260812`, 53 newer panoramas incl. "Sân pickleball"; S05 photos show E/B under construction; S23 model published 2026-08-06.
- **Interpretation:** Appearance differences between sources (tree size, courts, Tòa B colours) are partly time-based. The game currently depicts a blend.
- **Proposed resolution:** Record source dates in the layout history; prefer the 2026 panoramas (S10) for current appearance when the user can supply captures.
- **User verification required:** Which date the game should depict (Q6).
- **Owner decision (2026-11-10):** Depict August 2026 (Q6). Where sources disagree by date, the 2026 panoramas of cs.uitmap.site take precedence for appearance (see C-21, C-22 and APPEARANCE_EVIDENCE.md).

## C-19 — Tòa B colour: 360 white/green (S01) vs model pale blue/cyan (S09) vs 3D-site navy rendering (S10) vs 2026 photo card white with blue-grey accents (S02)  — `SUPERSEDED by C-22`
- The v02 sprite follows the older 360 view (white walls). The owner's 2026 panorama shows light-blue walls, so this entry is re-opened as C-22.

## C-20 — Model provenance: repo claim vs site evidence  — `RECORDED` (confirmed)
- **Evidence:** cs.uitmap.site requests `/Models/NewMap.glb?v=adf68211` (S10), matching the pinned sha256 prefix in `campus_metadata.json`; the site credits "University of Information Technology - UIT" by Heli Ton, CC BY 4.0; Sketchfab API record d181e02670c6451e97c2469030c9a317 (S23) matches title, author and licence. The GitHub SketchUp source repo has no licence.
- **Interpretation:** The repo's provenance statement is confirmed to the site and the licence; the Sketchfab-hosted binary was not downloaded, so byte identity to the Sketchfab download is still an inference.
- **Proposed resolution:** Carry the attribution string (SOURCES §Attribution) in `PROVENANCE.md` and any credits screen. No other action.
- **User verification required:** No.

## C-21 — Tòa A wall colours: game cream/white vs 2026 panorama light blue  — `RESOLVED`
- **Evidence:** Owner screenshot of the 3D site's panorama 03 "Đường vào tòa nhà A" (S27, 2026): three storeys, **light-blue walls with darker blue horizontal bands** at the floor lines and plinth, **white louvred window panels**, a recessed open passage as the main entrance, a granite-paved approach lined with white concrete benches lettered "UIT JOB FAIR" / "UIT Career Day", large shade trees and lawns. The game's Tòa A (`uit_building_toa_a_v01`, 2026-11-07) draws **cream/white walls** with louvred windows under a green roof, after the satellite view and the older Việt Panorama tour (S01). The owner confirms the panorama shows the same main entrance the game's forecourt leads to.
- **Interpretation:** With the campus date fixed at August 2026 (C-18), the wall colour of the game's Tòa A is out of date; form, louvres, entrance position and bench row agree.
- **Proposed resolution:** No change now. Rank in the Phase 2 audit; a repaint (new `_vNN`, palette `upl_core_v1` cool ramp) needs explicit owner authorization because it alters integrated art.
- **Remaining uncertainty:** Colours of the other facades of Tòa A; roof colour from the ground is not visible in this view.
- **User verification required:** Authorization for a repaint, when Phase 2 ranks it.
- **Owner decision (2026-11-10):** repaint authorized and done. `uit_building_toa_a_v02` recolours the v01 wall faces to
  cool_3 and the floor lines, sills and bands to cool_2; the white louvred panels, the glass gallery and the silhouette
  are unchanged, and the v01 file is kept. **The green roof is unchanged**: no source shows the roof from above, so the
  roof and its round skylights stay unverified rather than disproved.

## C-22 — Tòa B wall colours: game white with green plinth vs 2026 panorama light blue with green base  — `RESOLVED`
- **Evidence:** Owner screenshot of the 3D site's panorama 21 "Sân khấu B" (S28, 2026), concave side: stepped blocks with **light-blue walls**, **darker blue vertical trims** around glazed stair strips, a **green base band**, open galleries with metal railings on every floor, small square windows on the solid ends, wide steps down to a paved stage area, a blue letter "B". The game's Tòa B (`uit_building_b_v02`, PD-024) follows the Việt Panorama view "Sảnh nhà B" (S01, ≤2024): **white walls**, green plinth, teal glass strips. The 3D model's own textures are pale blue/cyan (S09), which the v01 hand-off had rejected.
- **Interpretation:** The building appears to have been repainted between the older tour and 2026, or the older panorama's white balance misled. For an August 2026 campus the walls should be light blue. Structure (stepped blocks, galleries, stair strips, green base, steps) agrees with the sprite.
- **Proposed resolution:** No change now. Rank in the Phase 2 audit; repaint only with explicit authorization (integrated art).
- **Remaining uncertainty:** The convex side's colours (no source yet); exact hue under the panorama's wide-angle exposure.
- **User verification required:** Authorization for a repaint, when Phase 2 ranks it.
- **Owner decision (2026-11-10):** repaint authorized and done. `uit_building_b_v03` re-renders the v02 geometry with the
  wall ramp in cool_3/cool_2, the slab lines and trims in cool_2/cool_1 and darker glazing, so the walls read blue
  against the glass. The green base band, the white roofs and the railings are unchanged, and the atlas regions, pivots
  and offsets are identical to v02, so no scene node moved. The convex side still has no source (C-14 note stands).

## C-23 — Tòa C: centre block levels, roofs and ornament  — `RESOLVED` (height; ornament not drawn)
- **Evidence:** Panorama 40 "Sân bóng đá" (S29): the field-side centre block has **4 levels** (ground with red doors, two levels of blue triangular fins, an open top level), terracotta lattice panels, red parapet letters "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN"; wings are 3 storeys; the left wing's upper floors are unpainted grey. Panoramas 35, 40, 53: no red or orange roof visible from the ground. Game (PD-026): 3 storeys throughout, red-orange roofs on the lobby and west blocks after the Esri satellite view.
- **Interpretation:** This explains C-04: the wings have 3 storeys (room codes C1xx–C3xx) and the centre block rises one level higher. Roof colour cannot be judged from the ground; the satellite view remains the only roof evidence.
- **Proposed resolution:** Keep C-04 at "3 storeys for the wings"; record the taller centre block and its ornament as art differences for Phase 2.
- **User verification required:** Only if a repaint is ranked.
- **Owner decision (2026-11-10):** raise the centre block (the lobby block) by one 32 px storey and draw nothing else. Done as `uit_building_c_v03`: the lobby roof is at 144.8 px instead of the model's 112.8, and the added storey repeats the lobby's blue frame and loggias. The football pitch lies between Tòa C and Tòa D, so the field side of panorama 40 is the **back** of Tòa C, facing away from the game camera: its fins, terracotta lattice, red parapet letters and the unpainted left wing are not drawn. Still unverified: the roof colour (red-orange stays, after the satellite view), the stair tower heights (the tower in front of the lobby is now lower than it), and what the added storey looks like on the camera-facing side.

## C-24 — Tòa D roof and porch  — `RESOLVED`
- **Evidence:** Panorama 53 "Cổng B" (S29): the single-storey building just inside the gate has light-blue walls, a stepped flat parapet front with blue trim and a flat slab porch on round columns. Game (PD-028): hipped blue roof and a white two-post porch, chosen by the owner from photo `toad/1` and the older 360 view.
- **Interpretation:** Either the roof behind the parapet is hipped and hidden from this angle, or the panorama shows a different small building. No sign was legible.
- **Proposed resolution:** No change. Ask the owner to confirm which building this is before Phase 2 ranks it.
- **User verification required:** Yes, later.
- **Owner decision (2026-11-10):** the building in panorama 53 **is Tòa D**. Redrawn as `building_d_v03`: a flat roof (the 3D model's) behind a parapet with blue trim, stepped up twice over the door bay, a blue water tank on the roof, and a flat slab porch on three light-blue round columns, kept in front of the double door of the front long face (the model's porch at the far short end faces away from the camera). The banner over the door is blue. This replaces the hipped roof and two-post porch chosen on 2026-11-08. The roof itself is still not seen in any source; the parapet, step and tank heights and the porch position are game choices.

## C-25 — Tòa E spiral stair  — `RECORDED`
- **Evidence:** Panorama 41 "Lối vào tòa nhà E" shows a straight granite entrance stair; no spiral stair was visible in any viewed scene. The game draws a white spiral stair at the south-east end (from the model; the older tour showed an external white stair on the flank).
- **Proposed resolution:** None; the south-east end was not in view. Not verified either way.

## C-26 — Canteen umbrellas  — `RECORDED` (identity inferred)
- **Evidence:** Panorama 53 shows tables, benches, planters and a dark awning at the gable-roofed hall, but no umbrellas. The game places umbrellas after photo `voicafe/1` and the owner's layout of 2026-11-09.
- **Proposed resolution:** None; owner's layout stands.

