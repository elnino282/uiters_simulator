# Campus Reference & Verification

## Gameplay placements on the pixel campus — 2026-11-05

The first quest adds **game-only, provisional** placements to `scenes/main/main.tscn`. None of
them is a claim about the real campus:

| ID | Position (main-scene px) | Basis |
|---|---|---|
| `loc_gate_a_arrival` | (-4, -70), 220 x 40 | Just inside Gate A, across the whole opening, so that every way in passes it; convenience point |
| `loc_toa_a_front` | (-716, -436), r 40 | Next to the front-most corner of the Tòa A draft footprint (`building_sprites.json` pivot). No real entrance, door or access route is implied. |
| `npc_guide_an` | (40, -168) until 2026-11-11, now (-262, -866) | Was near spawn as the quest giver; now behind the card desk (below) |
| `npc_student_binh` | (-466, -2262) | Beside `loc_cafe_voi`, in front of the Canteen (VS4, 2026-11-11); game choice, not a campus claim |

All NPCs, names and dialogue are fictional, except the classroom's lecturer `npc_lecturer_bien` ("Thầy Đông"), who is
named and drawn after a real lecturer with his consent, as the owner reported on 2026-12-13; his lines are written for
the game. `placement_verified` stays false for these
locations, and quest text only names the documented building identity ("Tòa A").

Tòa B placements (2026-11-08, `main.tscn`, PD-024) are game-only as well:

| ID | Position (main-scene px) | Basis |
|---|---|---|
| `loc_toa_b_door` | (-853, -1435), r 32 | In front of the convex-side door that the owner asked for so players coming from gate A find an entrance. No 360 view covers that side; the real facade has no verified door there. `World/ToaBFrontDoor` (`door_toa_b_front`, key `E`) sits at the steps `(-849, -1444)` with spawn `(-849, -1410)` facing south. |
| `loc_toa_b_lobby` | (-917, -1723), r 32 | On the plaza side, at the foot of the steps between blocks 3 and 4. The tour view "Sảnh nhà B" shows entrances between blocks there; which gap is the main lobby is unverified. |
| `World/ToaBBackDoor` (`door_toa_b_west`, key `E`), spawn `World/Spawns/toa_b_west_door` | door (-1159, -1824), spawn (-1170, -1824) facing west | West facade sidewalk opposite the asphalt T-junction (`building_06` Apron, owner chat 2026-12-06); bidirectional with Floor G's west ramp (`exit_elevator_3` / `ExitCampusBack`, `PD-091`, game-only). |
| `World/Spawns/toa_b_courtyard_door` | spawn (-928, -1886) facing east | Courtyard apron beside the mini stage (`StageCourt`) near the painted gap between blocks 5 and 6; destination of Floor 1's clickable `[O] Ra sân khấu mini` exit (`PD-091`, game-only). |

`loc_toa_b_lobby` stays where it is (owner, 2026-11-10): the concave side faces away from the game camera, so the
player is hidden behind the building there and only the PD-073 window shows them. No quest uses the point.

Both campus doors of Tòa B are **open** (owner, 2026-12-09, after the floor G redesign). They were shut from
2026-12-08 with `LevelExit.closed` (`[E] Vào Tòa B` played `toa_b_closed`); the property and the line stay for reuse.

Tòa B interior floors (PD-091). Floor G follows the owner's two walk videos of the real ground floor (58 s and 38 s,
2026-12-09; stills in `game/references/uit_toa_b_g_video_v01/`, cited below as v1 and v2 with the second). Not a
survey: sizes are read by eye at about 17 px to the metre. The guard is fictional.

- **Floor G (`toa_b_g.tscn`, `level_toa_b_g`):** 1536 × 480 px, the camera follows the player and looks north as on
  every floor. The layout is held once as data in `game/art_source/toa_b_interior_v01/toa_b_g.py`
  (`review/toa_b_g_placements.json`); the scene, the tests and the other docs point here for the order.
  - **Seen in the videos:** an open ground-floor car park with no outer walls: square pale turquoise columns inside
    and deep blue ones on the perimeter (v1 0:13), polished grey concrete with worn yellow bay lines (v1 0:13), and
    a yellow epoxy walkway that follows the convex side of the building's curved core (v1 0:41). The core wall is
    pale turquoise with a red sprinkler main and a cable tray high on it. Along it, east to west: the glazed east
    end with green wheelie bins and stacked cabinets (v1 0:28), stair 1 with black stone treads and a steel rail
    (v1 0:28), a red fire hose cabinet, lift lobby 1 with a cream wall, a granite band, two steel lifts and a
    screen (v1 0:32), white-framed green glass doors and louvres (v1 0:37), WC Nam and a water dispenser (v1 0:45),
    stair 2 with a fire bell on its pier (v1 0:55), lift lobby 2 with no-motorbike signs beside it (v2 0:18), a
    dolphin bin and WC Nữ (v2 0:21). The guard's wooden desk stands out on the floor by a column with the CCTV
    monitor (v2 0:09). The way in from the street is a granite ramp with a drain grate between slate-clad planters
    (v1 0:07).
  - **Game choices:** the curved core is drawn as five flat faces that step 16 px toward the camera in the middle
    (collision stays rectangular, PD-091); the walkway's outer edge is one arc. Ten cars of four colours stand nose
    out in the bays. The open south edge is closed to walking by the planters except for two ramps, because the
    campus has exactly two Tòa B doors: `ToaBFrontDoor` leads to the east ramp (`entrance`, x 1208, by lift lobby 1,
    `ExitCampusFront` → `toa_b_door`) and `ToaBBackDoor` to the west ramp (`exit_elevator_3`, x 496, by lift
    lobby 3, `ExitCampusBack` → `toa_b_west_door`). Where the real ramps and the west door are is unverified.
  - **Not filmed, kept from the owner's plan of 2026-12-06:** everything west of WC Nữ (stair 3, lift lobby 3 with
    its fire cabinet, WC Nữ 2, stair 4 and the doors between them), and that there are three lift lobbies, four
    stairs and three WCs in all (owner, 2026-12-09: keep them so Floor 1 is unchanged).
  - **Order along the core, west to east:** stair 4 → WC Nữ 2 → lift lobby 3 → fire cabinet 3 → stair 3 → WC Nữ →
    lift lobby 2 → fire cabinet 2 → stair 2 → water dispenser → WC Nam → glass doors → lift lobby 1 → fire
    cabinet 1 → stair 1 → the glazed east end. The guard `npc_toa_b_guard` and the desk stand south of the walkway
    across from WC Nam.
- **Floor 1 (`toa_b_f1.tscn`, `level_toa_b_f1`):** 1536 × 368 px. References: the owner's walk
  `tang 1 toa b.mp4` (105 s), marked start and view from the stage. From the courtyard looking in, the
  camera faces the full-height classroom doors. After turning around at the first window the filmed route
  runs right to left, toward the lower-right wing on the campus screenshot. These are screen directions.
  - **Observed:** 0:00–0:18 window, men's WC, fire cabinet, stair and B1.02. 0:19–0:38 first opening to
    the plaza, B1.04, women's WC, B1.06, desk, twin lifts and B1.08. 0:39–0:56 stair, B1.10, wooden
    desk, B1.12, middle opening and B1.14. 0:57–1:17 twin lifts, directory, stair, drinking water and
    men's WC. 1:18–1:44 study desks, third opening, B1.18, B1.20, twin lifts, B1.22, end window,
    women's WC and stair. The even room sequence includes B1.16 based on the directory and door at 1:12.
  - **Game choices:** five stepped wall faces, 128 px between walls, low foreground cutaway,
    simplified shafts and furniture, classroom interiors suggested through glass. Shaft numbering is
    inherited from G, mirrored at x = 1536 − x on G, not a claim about campus numbering. Of the three
    openings only the centre leads outside (`ExitStageCourt` at 808,288). The two ropes, exact door
    spacing and desk count are game choices. The auxiliary door near 1:08 and room interiors are unverified.
    Run `capture_toa_b_tour.gd` with `-- --f1` for the nine comparison views.

Around the stage the game also draws, as **game choices** with no survey: the lawn and paving overlays
`StageCourt/GroundOverlay` (`NorthLawnExt`, `EastLawnExt`, `EseWalkwayPaving`; display only, z -48), the north-west
extension of the C–E link terrace (`World/LinkCE/TerraceNorthwestExt`, `…TrimPaving`, `…Border`) and the street lamp
`World/ToaB/StreetLamp2` at (-1038, -2152). The nine stage benches stand straight (unrotated) along the ring walk;
their number and spacing are game choices too.

The owner's overhead render matches the local Phase 01 model export (S09). In the game frame, the stage pavement
`pavement_fbee54ea` lies about 5 px west and 3 px north of the building arc center from
`building_b_geometry_v01.json`. Its outer radius is about 66 px. The inner edge of the stair footprint
in `pavement_95957e27` sits about 126 px from the stage center, and `lawn_91892267` runs along the stage's
north and east edges. The game rounds these outlines and uses the lobby photos for tread detail. The dark
side flights and planter junctions follow the owner views, with openings adjusted to the live collision footprint.
These positions describe the model and the game, with no surveyed dimensions.

Card desk placements (decided 2026-11-11):

| ID | Position | Basis |
|---|---|---|
| `loc_courtyard_a_e` | (-220, -824), r 40; desk `World/CardDesk` at (-220, -840), An (-232, -862), Huy (-208, -862) (moved 2026-11-11 so the banner clears the Tòa A sprite). In the paving in front of the Tòa A facade that faces the A–E courtyard (its ground line runs about (-443, -755) → (-228, -910)), near its Tòa E end. The art has no drawn side entrance there | **Place verified:** UIT 360 scene 07 "Sân giữa tòa nhà A - E" (SOURCES S29; `campus/APPEARANCE_EVIDENCE.md`: dark granite steps with yellow-black nosings, red carpet, wood-panelled lobby). **Fictional:** the two-person student-card desk is a game enrolment event, chosen by the owner on 2026-11-11. `identity_verified = true`, `placement_verified = false`. |

Tòa A doors (G5a, 2026-11-16; back door PD-092, 2026-12-06):

| ID | Position | Basis |
|---|---|---|
| `World/ToaADoor` (`door_toa_a`), spawn `World/Spawns/toa_a_door` | door (-712, -728), spawn (-712, -706) | The middle of the Tòa A facade where the forecourt path meets the plaza, chosen because the path leads there. The art shows glass at ground level but no verified entrance. The **owner** made it the dark granite steps of the walk videos (chat 2026-12-06), below. |
| `World/ToaABackDoor` (`door_toa_a_back`), spawn `World/Spawns/toa_a_back_door` | door (-716, -1244), spawn (-716, -1272) facing north | The **owner** asked for a second way in at the back of Tòa A, leading to the main lobby with the reception (chat 2026-12-06). The spot, on the paved yard against the north-west edge of the Tòa A roof by the road to Tòa B, is **game-only**. |
| `World/GuideRoutes/ToaADoor` (`GateA`, `PathStart`, `Plaza`, `ToaASteps`), the door's `guide_route` | (-60, -110), (-460, -150), (-722, -412), (-716, -660) | **Game-only** waypoints of the first quest's arrow (MAP-01): just inside gate A, the road at the foot of the diagonal park path (past the hedge by the road), the bend of that path in the middle of the park, the forecourt in front of the steps. Not a claim about real walking routes. How to place them: [campus/FULL_CAMPUS_PIXEL.md](campus/FULL_CAMPUS_PIXEL.md#guidance-waypoints). |

Tòa A floor 1 (PD-092, 2026-12-06). Source: the owner's two walk videos of floor 1 (v1 2:15, v2 0:31, files dated
2026-12-02) and the owner's photos 3 and 4; the stills cited below are in `game/references/uit_toa_a_video_v01/`
(`v1_t0021s` = video 1 at 0:21). Extra: the room grid of the third-party map myuit.vercel.app (read in the browser
2026-12-06; not official, not copied into the repo). The level is `scenes/levels/toa_a/toa_a_f1.tscn` (`level_toa_a`),
1600 × 704 px, the camera follows the player; corridors are 64 px wide or more for walking room, and lengths are
compressed, as on Tòa C. The owner approved the greybox (chat 2026-12-06). In the frame the plaza is south. Every
position is in the kit's data (`game/art_source/toa_a_interior_v01/make_toa_a_kit.py`) and its review sheet
`review/toa_a_f1_layout_1x.png`.

| Item | Status | Basis |
|---|---|---|
| The plaza door is the dark granite steps with yellow-black nosings and a red mat into the piano hall; turning right leads to the A.113/A.111 corridor | the steps and the turn are **observed** (v1 0:00–0:13); that the plaza door is these steps is the **owner's** choice. The real steps open onto the A–E courtyard (360 scene 07, card desk row above), not the plaza: a known mismatch, **game-only** | video, chat 2026-12-06 |
| The east corridor: an open porch with blue columns, then A.113 and A.111 on the south side with old folding wood gates in front of the glass doors, a glass A-frame sign, stair 1 with the fire cabinet, alarm box and extinguisher beside it, then A.109 with a card reader | **observed** (v1 0:12–0:31); the order is drawn west to east, A.113 → A.111 → stair 1 → A.109; the north side of the corridor is the wood wall with the orange "20 năm UIT" poster (v1 0:17) | video |
| A.111 is the Phòng Kế hoạch Tài chính | **observed** (its blue plate, v1 0:21–0:25) | video |
| The science corridor (east end): cream 60 cm tiles, red-brown wood panels about 1.6 m high with A0 research posters on both sides, a jog half way, a pale blue end wall with two white doors, a dark double door and an EXIT sign | **observed** (v1 0:32–1:03); its length and the jog's place are **game-only** | video |
| The back corridor: big 3D letters "UIT" on a dark wall, a WC door with a green mat, a wood wall with hexagon photo frames and "DẪN DẮT TƯƠNG LAI", a directory board, stair 2 | **observed** (v1 1:04–1:15); their order along the north wall is **inferred** | video |
| The garden hall: one side open onto a garden with purple orchid pots, grass, a blackboard and three black bins, a black granite edge | **observed** (v1 1:17–1:25, v2 0:19, 0:24) | video |
| The wood box of A116 and A118: double glass doors in white frames, blue plates, a wall tablet; the piano at its south-west corner | **observed** (v1 1:19–1:30, 2:06, v2 0:20–0:22); the box's size is **game-only** | video |
| The piano: one black upright piano with a red fringed cover, a vase and a bench, a granite strip in the floor leading to it | **observed** (v1 2:06, v2 0:21). A cream cover shows at v1 0:08; whether that is a second piano is **unknown**. The 360 scene "Phía trước phòng A116 - A118" (cs.uitmap.site, viewed 2026-11-17) shows the piano there with a green cloth; the game follows the newer videos. The game draws one piano (`loc_piano_toa_a`, server box `Rect2(640, 484, 48, 24)` in `piano_places.tres`) | video, 360 |
| The pigeonhole cabinet and a roll-up standee by the passage beside the wood box, between the garden hall and the main lobby | **observed** (v1 1:31–1:35, v2 0:23–0:30); the passage itself is **inferred** | video |
| The pale blue corridor with white single doors with glass, navy name plates and round numbers | **observed** (v1 1:31–1:35, v2 0:28); its place along the garden hall is **inferred**; its rooms' numbers and names are **unknown** (plates drawn blank) | video |
| The west corridor: wood walls with hexagon frames and an orange "20 năm UIT" banner; room 123, the Phòng Truyền thông và Tư vấn tuyển sinh; stair 3 with an alarm box | **observed** (v1 1:39–1:52); myuit lists 123 as a classroom, the game follows the video | video, myuit |
| The colour-glass hall: a glass wall in pink, yellow, green and blue, long wood tables with benches where students eat, a big mural with the UIT logo, a yellow poster board, dark wood armchairs | **observed** (v1 1:53–2:05, photo 3) | video, photo |
| Two white WC doors with glass and blue plates, a blue square column, a dark blue mat; an open side with a black railing and a stone bench | **observed** (photo 4, v2 0:00) | photo, video |
| The main lobby: an L-shaped dark wood reception counter, white shelves with a TV behind it, a glass display case on a dark wall, louvred glass, blue square columns, a black granite band at the threshold, a red mat; it opens onto the road with parked cars | **observed** (v1 2:09–2:15, v2 0:00–0:18) | video |
| Where the garden hall, the colour-glass hall and the main lobby lie relative to each other | **inferred**; the owner approved the greybox (chat 2026-12-06) | chat 2026-12-06 |
| The main lobby's opening is the back door to the campus | **owner** (chat 2026-12-06); where it comes out on the campus is **game-only** (above) | chat 2026-12-06 |
| An and Huy, with the student-card desk (PD-036), stand by the reception counter | **owner** (chat 2026-12-06); the desk is a game event, **game-only** | chat 2026-12-06 |
| Stairs 1 and 3 lead up to floor 2 (below); stair 2 is drawn closed | **owner** (chat 2026-12-06, PD-093) | chat 2026-12-06 |
| Room plates carry text only for the rooms read in the video (A113, A111, A109, A116, A118, 123, WC); every other plate is blank | **owner** (chat 2026-12-06) | chat 2026-12-06 |
| Real dimensions, which room is behind each closed block, the rooms of the science and pale blue corridors, what lies behind the glass doors of the piano hall | **unknown**; not filmed | — |

Tòa A floor 2 (PD-093, 2026-12-06). Source: the owner's walk video of floor 2 (`8.mp4`, 2:10, portrait, dated
2026-12-06; not in the repo); the stills cited below are in `game/references/uit_toa_a_f2_video_v01/` (`v8_t0029s` =
0:29). The walk starts at the top of stair 3, loops round the floor with four left turns (estimated from the frame-to-
frame image shift, about 360°) and ends back in the game hall. The level is `scenes/levels/toa_a/toa_a_f2.tscn`
(`level_toa_a_f2`), in floor 1's 1600 × 704 frame so that stairs 1 and 3 arrive where they leave; bands are 64 px wide or
more and lengths are compressed, as on floor 1. The owner approved the greybox (chat 2026-12-06). Every position is in
`game/art_source/toa_a_interior_v01/toa_a_f2.py` and its review sheet `review/toa_a_f2_layout_1x.png`.

| Item | Status | Basis |
|---|---|---|
| Stair 3 arrives by a colour glass partition, a frosted single door and a glass WC door with a blue mat | **observed** (v8 0:00, 2:08) | video |
| An open balcony with a black railing and potted plants, looking over trees onto the road with cars | **observed** (v8 0:01); that it lies at the stair 3 landing, south, is **inferred** | video |
| A cleaning store behind a bright blue wall with a louvre vent: brooms, red and yellow buckets | **observed** (v8 0:01.5); drawn on the game hall's north wall, **inferred** | video |
| A double-height game hall: white louvred windows, wall fans, tube lights, a red and black stair with a stainless rail up to a mezzanine with a black railing | **observed** (v8 0:02–0:15, 1:53–2:07) | video |
| A wall of big orange and blue panels; only "SÁNG TẠO" and "PHỤNG SỰ" are legible | **observed** (v8 0:03–0:05); the other panels are drawn without text | video |
| Foosball tables printed "SOCCER" and an exercise bike before the panel wall; four billiard tables with blue cloth and curved wooden aprons along the windows; a row of blue chairs | **observed** (v8 0:03–0:12): three foosball tables are drawn (three or four are seen); the count of chairs is **game-only** | video |
| The space under the mezzanine is darker, with glass doors and tables further in | **observed** (v8 0:15–0:17); what is behind the doors is **unknown** | video |
| The south study hall: blue desks with yellow legs, blue chairs, red sprinkler pipes and a cable tray, EXIT signs, a frosted door; stair 1 with a red fire cabinet, alarm box, two extinguishers and a bin; two grey steel cabinets and a standee | **observed** (v8 0:16–0:41) | video |
| The east corner with a tall wood cabinet; the east study hall along the windows with white and blue desks and black swivel chairs | **observed** (v8 0:42–1:06) | video |
| The north column hall: square white columns, glass double doors in yellow aluminium frames, blue chairs, a fire cabinet | **observed** (v8 1:08–1:19); the doors are drawn on the middle block's wall top (game convention, as floor 1) | video |
| A dark stretch past a glass-partitioned office with computer desks | **observed** (v8 1:20–1:27) | video |
| A bright hall with rows of blue chairs under big louvred windows, a bin | **observed** (v8 1:28–1:35) | video |
| Four table-tennis tables among white columns | **observed** (v8 1:35–1:43); that they stand in the north-west corner is **inferred** | video |
| The west corridor with dark doorways, a violet door and a white door with glass back into the game hall | **observed** (v8 1:44–1:52) | video |
| Which side of the building each zone lies on, the widths of the bands, the closed middle block | **inferred**; the owner approved the greybox (chat 2026-12-06) | chat 2026-12-06 |
| Only stairs 1 and 3 link floors 1 and 2; stair 2 is not drawn on floor 2 | **owner** (chat 2026-12-06) | chat 2026-12-06 |
| The mezzanine is drawn but closed; the flights up to floor 3 are drawn closed | **owner** (mezzanine, chat 2026-12-06); floor 3 **game-only** | chat 2026-12-06 |
| The four billiard tables open the pool minigame (PD-102); the foosball and table-tennis tables say their minigame is coming | **owner** (chat 2026-12-06 and 2026-12-09); foosball and table tennis are future work | chat 2026-12-06, 2026-12-09 |
| Real dimensions, the rooms of the middle block, room names and numbers, the poster texts, what is on the mezzanine | **unknown**; not legible or not filmed (plates drawn blank) | — |

Tòa C classroom door and interior (C1, PD-067, 2026-11-23, game-only and unverified):

| ID | Position | Basis |
|---|---|---|
| `World/ToaCClassroomDoor` (`door_toa_c_classroom`), spawn `World/Spawns/toa_c_door` | door (-214, -1906), spawn (-210, -1884) facing south | In the west opening of the open Tòa C lobby, just north of the `loc_toa_c_door` trigger (-207, -1890), so the door reads as "going into Tòa C". Since PD-090 it leads into the T1 lobby (`level_toa_c_f1`, below); the CLC door is there. Which floor and which room the CLC classroom really is (UIT Tour 360 "Phòng học CLC nhà C") is **not verified**. |
| `World/ToaCCafeDoor` (`door_toa_c_cafe`), spawn `World/Spawns/toa_c_cafe_door` | door (-366, -2191), spawn (-380, -2201) facing west | A side entrance at the foot of Tòa C's east stair tower, facing the café: the **owner** says there is an entrance there (chat 2026-12-05). It leads into stair tower C at the left end of T1 (`street_c`). The spot, on free ground just outside the footprint collision, is **game-only**. |
| `World/ToaCTowerBDoor` (`door_toa_c_tower_b`), spawn `World/Spawns/toa_c_tower_b_door` | door (316, -1453), spawn (300, -1437) facing southwest | The paved side near Tòa E leads to the foot of stair B at the right end of T1 (`street_b`). The pairing and coordinates are **game-only**, based on the owner's screenshots. |
| `World/ToaCBackDoor` (`door_toa_c_back`), spawn `World/Spawns/toa_c_back_door` | door (-66, -2103), spawn (-58, -2112) facing north | The back of the lobby, near the `south_exit` landmark (-87.9, -2079.9), on the football-pitch side: the **owner** says the torii can be entered, from the pitch side (chat 2026-12-05). It leads to the torii of T1 (`torii`). The spot is **game-only**. |
| `level_toa_c_classroom` | interior px: floor `Rect2(-112, -144, 224, 304)`, front door spawn (-96, -120), doors on the left wall at y -120 and 137, 18 two-seat desks in 6 rows | Layout after the 360 scene and the owner's confirmation (two doors on the corridor wall, one whiteboard right of the screen; see the CLC classroom notes below). Room size, row count and seat count are **game-only**. Since audit Sprint 3 the floor, walls, windows, door glass, curtains and air conditioners carry code-drawn art in the greybox's colours; these finishes are a game choice, **not verified**. |

Tòa C interior floors (PD-090, 2026-12-04). Source: the owner's video of Tòa C (3:23, filmed from T3 down the stairs to
T1, the courtyard and out; keyframes K1–K14, not in the repo), the owner's lobby photos K15/K16 and the owner's
comments on the Figma page "Tòa C – Nội thất", and the 360 panoramas of the map the owner sent, cs.uitmap.site:
"Sảnh tòa nhà C", "Hành lang tầng 1 tòa nhà C" and "Hồ cá tòa nhà C" (viewed in the browser only; nothing copied into
the repo), and the room grid of the third-party campus map myuit.vercel.app (its Tòa C floor plans, read in the browser
2026-12-04; not official, not copied into the repo). The layout is a game slice: 1 m ≈ 19 px, corridors about 75 % long; on every floor the corridors are drawn
64 px wide (about 3.4 m) for walking room at the owner's request (chat 2026-12-04), which is **game-only**. The owner kept
the approved layout (chat 2026-12-04): the torii on the north face, the courtyard east, stair A south, the wing west.
The main entrance is the opening in the lobby's south wall, facing the torii, and the torii is the back way out to the
football pitch (owner, chat 2026-12-05); in the frame the campus street side is south.
In the panoramas the T1 corridor and the fish pond lie on opposite sides of the real lobby, and the owner placed the
pond west, between the wing corridors, so the two agree; the other sides are **game-only**.

| Item | Status | Basis |
|---|---|---|
| Two classroom rows facing each other across the courtyard, even numbers on one side and odd on the other | **owner** | Figma comment 2026-12-03 |
| Classrooms (others are rooms that are not classrooms): T1 C104, C106, C109, C111; T2 C201, C202, C205–C214, C216, C218; T3 C301, C302, C305–C316, C318 | **owner** | chat 2026-12-03 |
| Rooms outside the filmed stretch are "trước sảnh" (in front of the lobby) | **owner**; drawn as a three-bay wing west of the lobby | chat 2026-12-03 |
| Room order on every floor, from the myuit grid: by stair A C?01 (odd side) and C?02, C?04 (even side) with a WC beyond C?01; on the other side of the lobby the long rows C?03–C?13 (C315 on T3) and C?06–C?18 (T1: C104–C110); at the far end a WC and a store room "Kho"; on T1 C104, C110 and C102 span about two bays | **myuit** (third-party map, not verified), followed at the **owner's** choice; matched to the game frame by what stands next to stair A, not by compass; widths are **game-only**; WC and Kho are drawn as doors only | myuit.vercel.app, chat 2026-12-04 |
| On T2 and T3 the room over the lobby (C206, C306) is the wall behind the atrium, with two glass doors | myuit puts C?06 over the lobby column; the doors and the wall are **game-only** (T3 keeps the cyan porthole wall, K2, K5) | myuit.vercel.app, chat 2026-12-04 |
| On T2 and T3 the lobby around the atrium is symmetric about the entrance axis: one floor tile across it (T3 tumbling blocks, T2 grey), black granite bands at the corridor mouths as on T1, four study sets, one beside each atrium column, and planters in mirrored pairs (the two small benches were removed) | **game-only** (owner's request, chat 2026-12-04 and 2026-12-08) | chat 2026-12-04, 2026-12-08 |
| T1 lobby under a multi-storey atrium, cream stone columns, black tile border, national-flag strings, desks along the sides | **observed** (K10, K11, K15, K16); only national flags (owner) | video, photos |
| T1 lobby north face: an open colonnade (stone pillars, a wide opening onto cypresses, a green corrugated site fence and paving), two slim cyan columns either side of the torii, cyan walls and upper beams | **observed** (K16, video 2:48–3:10) | photo, video |
| T1 lobby floor of big plain cream tiles (about 60 cm), a black granite band across the floor where a corridor enters the lobby | **observed** (K16, video 2:52) | photo, video |
| Square columns clad in speckled light granite with a tall plinth and a moulding; flag strings running across the hall, sagging between pairs of columns, several near the entrance | **observed** (K16, video 2:56, 360 "Sảnh") | photo, video, 360 |
| A hypostyle lobby: a grid of such columns, about three rows deep | **observed** (360 "Sảnh"); the game draws two lines of three, the count, the spacing and the sizes (column about 0.8 m, desk about 2.4 m at 1 m ≈ 19 px, sized for walking room) are **game-only** | 360 |
| Rows of long desks with an orange wooden top on a steel frame and fixed benches, side by side like a canteen; white benches with backrests near the openings | **observed** (K16, video 3:06, 360 "Sảnh"); how many and their places are **game-only** | photo, video, 360 |
| A green mesh folding gate across the stair, pulled half way; a small decorative tree with orange leaves by a column; a stainless trough sink on a cyan wall | **observed** (360 "Sảnh"); their places in the game lobby are **game-only** | 360 |
| T1 room fronts: white walls, small dark windows set high, white louvred double doors, dark single doors, navy room plates, a blue strip at the wall foot | **observed** (360 "Hành lang tầng 1"); which room has which door is **inferred** (louvred doors drawn for classrooms) | 360 |
| The lobby opens onto the turf and the fish pond: a long oval basin with a raised curb of grey stacked slate under a black granite top, a blue tiled lining, a rockery covered all over with ferns, shrubs and small trees, a row of terracotta and white pots on the rim; a white fluted pot with an areca palm and a wooden bench at the lobby corner | **observed** (360 "Hồ cá", owner's video 3:05–3:10); its place, the open ground left of the torii between the wing corridors, is the **owner's**; its size and the exact spot are **game-only** | 360, video, chat 2026-12-04 |
| On T1 the turf meets the corridor and lobby floor flush, behind a black granite strip; no ledge | **observed** (owner's video 3:05–3:12) | video |
| T1 courtyard: grass with clipped box hedges in rectangles, tall palms, fan palms, stepping stones | **observed** (360 "Hành lang tầng 1"); the bed layout is **game-only** | 360 |
| T1 courtyard seen from the lobby desks: only greenery, a tall tree on a slim trunk with very large leaves held in tiers, a low cream planter box with a clipped hedge in front of it, areca palms; corridors with white walls and blue parapets either side | **observed** (360 "Sảnh" toward "Hành lang tầng 1", owner's screenshot); the species is **unknown**; the spots are **game-only** | 360, chat 2026-12-04 |
| A "Phòng Mac" and a "Phòng máy tính" in Tòa C | **observed** as 360 scene names; their floor and place are **unknown**, not drawn | 360 |
| Small orange notices on stands by the entrance; in the 360 view they stand on the lawn outside the opening, with grass, pines and the tree line beyond | **observed** (K16, 360 "Sảnh"); drawn in the view through the opening, their text is **unknown**, drawn blank | photo, 360 |
| The red torii-style gate with two lanterns stands in the north opening of the T1 lobby, permanent | **owner** | photo K16, chat 2026-12-03 |
| The four playable entrances each lead back to the same campus spot. The main entrance faces the torii across the lobby. The torii opens towards the football pitch, tower C towards the café and tower B towards Tòa E | **owner** for the first three, **game-only** for the connection to Tòa E | chat 2026-12-05, owner screenshots |
| On T1 the main entrance is a 64 px opening in the south wall on the torii axis, with a granite sill and a door mat whose chevron points out; the player arrives there facing the torii | **game-only** | chat 2026-12-05 |
| The CLC door in the T1 lobby, left of the entrance | **game-only** (owner's choice for the classroom minigame); the real CLC room is **not verified** | chat 2026-12-04 |
| T1 corridor signs C111 → C109 → C105, a ground-floor garden with turf, a rockery pond and areca palms | **observed** (K9, K12, K14); the pond is in the west yard (owner, see above) | video |
| Stair tower B at the east end: two-flight terrazzo stair, louvre walls, folding iron gate to the street at its foot | **observed** (K5–K8, K13) | video |
| On T1 tower B is drawn as one terrazzo floor with a single flight up along the east wall, marked at its foot by the same green bar as stair A. The street gate in the south wall uses the open threshold from tower C | **game-only** (owner's request, chat 2026-12-04); the real flights' layout is **observed** only in part | video, chat 2026-12-04 |
| The flights of towers B and C: even treads with a nosing, a stringer and balusters with a wooden rail on both sides, a landing band at each end, a slim plinth instead of a wall beside them, granite bands at the tower mouth and a navy plate "THANG B" / "THANG C" | **game-only** (owner's request for a cleaner stair, chat 2026-12-05) | chat 2026-12-05 |
| Stair tower C at the west end of every floor (x 0–128, in the two wing bays that had no room), built like tower B: T1 a flight up and a street door to the campus (the café entrance), T2 a flight down beside a flight up, T3 a flight down | the café entrance is the **owner's**; that it opens into a stair tower like B is the **owner's choice** (chat 2026-12-05); the tower, its place in the frame and its layout are **game-only** | chat 2026-12-05 |
| Stair A: one shaft for all floors at the south edge of the lobby | **owner's choice**, real position **inferred** | chat 2026-12-04 |
| Stair A on T1: a flight going up between two columns, a green mesh folding gate beside it, white benches either side | **observed** (owner's photo of the stair, 360 "Sảnh") | photo, 360 |
| On T1 the game draws stair A left of the main entrance as a short flight up against the south wall (treads, rails, a landing band), closed at its foot by the green bar, with a "THANG A" plate | **game-only** (owner's requests: the full flight was too big, chat 2026-12-04; the stair must be seen on entering, chat 2026-12-05; shortened to 24 px to free lobby floor, and the long desks moved against the column lines, chat 2026-12-08) | chat 2026-12-04, chat 2026-12-05, chat 2026-12-08 |
| On T2 and T3 the wing corridors look down over parapets onto the T1 fish-pond yard, like the east courtyard | place follows the **owner's** pond; the view is **game-only** | chat 2026-12-04 |
| On T2 and T3 stair A is marked like T1 by the green bar at the lobby's south wall (T2: a down bar and an up bar side by side; T3: a down bar), and tower B is one terrazzo floor with its flights along the east wall (T2: the flight down beside the flight up, as in the real two-flight stair; T3: one flight down) | stair A's markers are **game-only** (owner's request, chat 2026-12-04); the two-flight stair is **observed** (K5–K8), its drawn layout **game-only** | video, chat 2026-12-04 |
| Which room has which door, and the rooms' real widths | **unknown**; myuit gives only the order on its grid | not filmed |

- Album titles use the 360 scene names (S29). Tòa B is photographed from `loc_toa_b_door` with the title "Tòa nhà B",
  not from `loc_toa_b_lobby`, where the player is hidden behind the building.
- **Not found** (searched 2026-11-11): the real location of the student-card desk or the Phòng Công tác Sinh viên, and
  an official source for a "new-student uniform". The UIT polo (`shirt_polo_uit_v01`, white with blue collar and cuffs
  and the UIT logo) follows the owner's sample, and the owner confirmed it as the school shirt and allowed the UIT
  lettering and logo on it (2026-11-11). The logo belongs to UIT.
- **Verified rule** used in the guard's lines: students must wear the student card on campus; without it they may be
  refused or asked for their national ID ([UIT CITD, 2024-01-10](https://en.uit.edu.vn/article/citd-guidance-students-entering-and-exiting-main-campus-thu-duc)).

Basketball courts (G0, 2026-11-15): **"2 sân bóng rổ sau Tòa C – chủ dự án xác nhận 15/11/2026"**. The owner confirmed
this on a screenshot of the game map (two blue court surfaces on the lawn behind the long Tòa C block). No other
source shows what these courts are used for, so `placement_verified` stays false. They are drawn by the ground v02
overlay (PD-031) from these two records of `game/data/campus/ground_v02_surfaces.json`:

| Polygon ID | Ground v02 centre (main-scene px) | Bounding box (px) | Layout centre (x, z) | Entry point (placed G6a; since 2026-12-02 at a sign on the court's west corner, a game choice) |
|---|---|---|---|---|
| `court_or_plaza_f087a84d` | (478, -1886) | x 390…566, y -1975…-1796 | (-3.8, 6.2) | `loc_basketball_court_1` |
| `court_or_plaza_ea31bca0` | (324, -2032) | x 236…412, y -2122…-1943 | (-3.0, 6.2) | `loc_basketball_court_2` |

Third basketball court (2026-12-09): **"sân đối diện cầu lông là sân bóng rổ – chủ dự án xác nhận 09/12/2026"**. The
owner named the long court surface across the paved path from the badminton courts, by Nhà ăn, on a screenshot of the
campus scene. It is ground v02 polygon `court_or_plaza_96fd0bea` (centre (-1739, -2018), bounding box x -1866…-1613,
y -2142…-1895, about 266 × 87 px along a line turned 0.762 rad); the model draws a centre circle and a notch at each end
in it. No other source shows its use, so `loc_basketball_court_3` has `placement_verified = false`. Its lines and hoop
stands (`BasketballCourtMarkings3`, `basketball_court_markings_large.tscn`) and the entry at a sign on the paving by the
court's south corner (-1648, -1868) are game choices.

Badminton courts (2026-11-27): **"2 bãi sân cầu lông – chủ dự án xác nhận 27/11/2026"**. The owner pointed at two of
the court surfaces by Nhà phục vụ sinh viên on a screenshot of the campus scene ("hai sân bên trái màu xanh"). The
panoramas 26–29 show blue badminton surfaces on concrete somewhere in this group (`docs/campus/APPEARANCE_EVIDENCE.md`),
but which surface is which, how many courts each holds and their exact place are **not surveyed**, so
`placement_verified` stays false. The game draws one regulation doubles court in each, along the area's long
axis (the owner's choice on 2026-12-05), and puts a `MinigameEntry` at each (PD-074 part b), at a sign on the paving
(a game choice). Since 2026-12-08 both signs stand on the east side, which a player walking from Tòa B reaches first:
court 1's at (-2006, -1920) on the paved corner between the two areas, court 2's at (-1919, -1873) by its east tip
beside the diagonal road; court 2's server box reaches 14 px past the area to take in its sign:

| Polygon ID | Ground v02 centre (main-scene px) | Size and rotation | Bounding box used by the server | Entry point |
|---|---|---|---|---|
| `court_or_plaza_4a61f474` | (-2081, -1992) | 176.6 × 74.2 px, -2.380 rad | x -2171…-1991, y -2080…-1904 | `loc_badminton_court_1` |
| `court_or_plaza_1355dcb5` | (-1996, -1859) | 151 × 74.2 px, -0.809 rad | x -2075…-1903, y -1940…-1778 | `loc_badminton_court_2` |

What one of the courts looks like (owner's photo, 2026-11-16, `game/references/basketball/uit_court_1_reference.png`;
which of the two it shows is not stated): a green hard surface with white lines (baseline, key with hash marks,
free-throw arc, a small arc under the hoop, three-point line); the main hoop on a white lattice ladder stand with a
rectangular frame base on the walk behind the baseline; a smaller portable hoop to the right; a concrete walk, a low
hedge with round bushes and a row of tall slim trees; behind them a building with a blue ground floor and white upper
floors with windows and air conditioners. A second photo the same day
(`game/references/basketball/uit_walkway_reference.png`) shows the walk: light grey poured concrete in big slabs, old
and mottled, with joints and hairline cracks, leaf shade and dry leaves, and a concrete kerb along the grass. The Ném
bóng view (G6a) is drawn after these photos, leaving out the portable hoop on the owner's request; no names or signs
are shown and nothing else about the courts is claimed.

Court lines, hoops and the football pitch on the map (2026-11-18, owner's request). All three are hand-owned
display-only overlays above the ground (PD-031, z -48, no collision); the generated ground scene is unchanged.
- `scenes/world/basketball_court_markings.tscn`, one instance per court at its centre and rotation (-0.8087828):
  boundary, halfway line, centre circle, painted key with hash marks, free-throw half circle, three-point line and a
  lattice hoop stand (base behind the baseline, arm, backboard, orange rim) at each end. A `Surface` of the existing
  `uit_concrete_flat_v01` texture (a blue-green band and play area, clay-red keys and centre circle; before that a plain
  concrete tone) covers the whole generated court fill, including the green court markings and the hole in
  court 1's outline. The generated courts are only 176.6 × 74.2 px (about 16 × 6.7 m at 11 px/m), so the lines are
  stylised to fit (about 5.7 px/m along, 3.9 px/m across), after the owner's photo. A game choice; the real surface
  colour and line style beyond the photo are unknown.
- `scenes/world/football_pitch.tscn` at (118.2, -2268), rotation 0.7620135 (parallel to the main road along Tòa C and
  to the courts): 336 × 208 px of striped grass with white lines and two goals, inside an 8 px paved apron, on the lawn
  bounded by that road, the spur road towards the courts and the Tòa D plaza, where the owner's sketch of 2026-11-18
  puts it. The layout record `sports_san_bong_da` (OSM, about 65 × 51 m, "between Tòa C and Tòa D") would be about
  715 × 561 px and does not fit, so the pitch is scaled down like the courts. **Its size is a game choice, not
  verified.** The lawn trees Tree029, Tree031 and Tree032 that stood there were removed.
  `tests/sports_ground_test.gd` keeps it off the courts, roads and verges, 16 px inside the campus edge and
  free of trees.

How they were matched to Tòa C:
- Tòa C is `building_02`: layout centre (-2.8, 4.7), 4.4 × 1.2 units, so it spans x -5.0…-0.6 and z 4.1…5.3.
- Both courts lie within that x span at z 6.2, side by side along the long face. That face is opposite Tòa E, the C–E
  canopy and the lobby entrance `loc_toa_c_door` at (-207, -1890).
- Each court is about 177 × 74 px, rotated about -46°, square to Tòa C's walls. The ground v02 basis for both is
  "court rectangle with markings in the model". The model's three `court_marking` records (`court_marking_3ca4a2c7`,
  `_91f0c819`, `_944c36d8`) fall inside `f087a84d`.
- These are the only two court surfaces near Tòa C. The other `court` records (`1355dcb5`, `1736d837`, `22ede3f7`,
  `5c441083`, `84e3f98d`, `4a61f474`, `96fd0bea`) lie at layout x 1.8…4.3, by Nhà phục vụ sinh viên; `96fd0bea` is the
  third basketball court (above). The former court
  record `2f155981`, by the west lane, is parking since 2026-12-05, drawn by `ParkingGround/NorthLot` (below).
- Court 1 is `f087a84d` because it is on the side of Tòa C's west end (layout x -3.8) and nearer gate A. The owner said
  the courts need no order (2026-12-02), so this numbering is only the IDs' and stays.

Map edge (2026-11-10, P3a): the campus data has no perimeter fence. `World/Boundary` in `main.tscn` is a game choice: an
invisible blocker along the painted ground edge on the west, north and east sides, two staggered tree rows outside it,
and a lawn under the whole frame (`campus_boundary.tscn`). The real boundary, its fences and the neighbouring plots are
not represented.

Outdoor landscaping (2026-11-10, P3c, `World/Landscape` in `main.tscn`): the kinds of props follow the 2026 panoramas of
cs.uitmap.site (`docs/campus/APPEARANCE_EVIDENCE.md`): white lettered concrete benches, dolphin bins, bowl planters,
flagpoles and palms at Sân cờ, hedges, shade trees, motorbike sheds. **Every position, count and spacing is a game
choice.** In particular: the parking follows the owner's walk video (below); the trees
on the open lawns are hand-placed in staggered clusters in `main.tscn`. The original scatter script does not
reproduce this arrangement. The forecourt rows frame the approach to Tòa A and leave the benches in view. The
**owner** confirmed a walkway along the bench row in front of Tòa A (chat 2026-12-22): the plaza paving runs 40 px further
south there, from the path to the east side, and the benches line its south edge (owner, same day), so people walk between
them and the planted bed; its width is a game choice. The
direction signs carry no text; the ATM kiosk at Gate A, the Sân cờ letters and sculpture, the court fences and the
stone tables at Tòa C seen in the panoramas are not drawn. Two Gate A dressing trees were moved off the road.
Since 2026-12-09 (owner) no two trees on the campus stand closer than 24 px and none stands on a road or its kerb
(`landscape_test.gd`): the model trees and hand-placed trees that broke this were hidden or removed, and three tree
rows were shortened where they ran into another row. The tree rows along the grass plots are spaced about 64 px (owner,
2026-12-10), so they read as lines of trees and not as hedges. The invisible barriers along them were
removed on 2026-12-22 (owner): the lawns are open to walk on.

The apron, the curved planters, the parked motorbikes and the trees, lamps, bench, bin and notice board around Tòa B are
game choices. Their species, count and positions are not surveyed.

Motorbike parking (2026-12-05, `World/Landscape/Parking`, `World/Boundary/WestBank`, `scenes/world/parking_ground.tscn`).
Source: the owner's walk video of 2026-12-03 (`campus/SOURCES.md` S31; stills in `game/references/uit_parking_video_v01/`;
what it shows: `campus/APPEARANCE_EVIDENCE.md`, Motorbike parking). The walk starts at the junction by Tòa B, goes west
along the north road, turns down the west corner and south along the lane inside the west edge to the big hall by the
south road. The owner confirmed this route on the map and allowed the changes below (chat 2026-12-05). Scale along the
lane: about 120 m of video ↔ 1500 px, 12.5 px/m. The bikes and the roofs are drawn at character scale instead
(`art/STYLE_GUIDE.md`, about 17 px/m: a bike 32 × 12 px, eaves 48 px, the net 60 px; owner, 2026-12-05), so fewer bikes
fit than the real lane holds. The props follow the same scale (owner, 2026-12-06): desk 1.0 m, cabinet 1.2 m, fan
1.25 m, umbrella 2.4 m, the sign board up to 2.1 m, fee machines
1.5 m, barriers about 1 m; these heights are common sizes, **not measured** at UIT. The tall white wall is drawn about
6 m high (102 px), an estimate from the video (several times a parked bike), **not measured**. The five bike types follow photos of common commuter bikes the owner shared in chat
(2026-12-05), not bikes seen at UIT; no brand or logo is drawn.

| Video | Game | Position (main-scene px) | Basis |
|---|---|---|---|
| 0:00 | start, the junction by Tòa B | (-1237, -1818) | the owner's marked spot |
| 0:03–0:15 | `Parking/Gate1`: checkpoint 1 over the west road and its north footpath, desk, cabinet, fan, lit card reader (owner annotation), the readable no-parking sign `Gate1/Sign` | shed (-1512, -1740) on the 3D model's parking patch `3e061c18` | **observed** look and order; position **inferred** from the patch; prop spacing **game** |
| 0:15 | speed bump | (-1606, -1810) | **observed**; distance **inferred** from timing |
| 0:28–0:45 | the bend: `CampusRoadRemasterGround` draws a continuous bend (display only; the filmed stop line went with checkpoint 2), `WestBank/BendRail` on its outside | centre line through about (-1990, -1735), (-2130, -1690), (-2151, -1580) | bend and railing **observed**; curve shape **game** (the 3D road data and its blocker are unchanged) |
| 0:45–0:53 | `Parking/Gate2`: retired checkpoint with an unlit reader only | (-2139, -1579) | **owner** annotation supersedes the filmed cabin and rails for gameplay scenery. The reference photo guides styling, not campus verification |
| 0:54–1:42 | `Lane/L1`: lane shed on the strip east of the lane; two columns of side-view bikes nose to nose fill it, with two ways across (y -1394…-1358 and -1274…-1226) and the aisle east of it | x -2110…-2046, y -1540…-1120 | **observed** shed and bikes; rows, counts and the aisle **game** (in the video the aisle is under the shed; at character scale the two columns fill its 64 px width) |
| — | `Marks/LotBays*`: straight bays east of L1 on `ParkingGround/NorthLot`, replacing `2f155981`. The tree-lined path from Gate1 curves into the northeast corner of the lot. | lot x -1980…-1828, y -1631…-1334 | Owner-directed connection. The model draws bays here. The lot is outside the video and has no bikes. |
| 0:54–2:21 | `Lane/Net`: the shade net over the lane on teal posts | posts y -1404…-540 | **observed**; post spacing **game** |
| 1:15–2:39 | `WestBank`: bank, then the tall white wall with vent slots, outside the west blocker; the boundary trees there were removed | y -1612…-130 | **observed**; the shrubs and the concrete retaining wall are not drawn |
| 1:44–2:21 | `Lane/L2` (portable barriers, drain), `Lane/L3` (four rows in the widened asphalt apron with a paved outer walk, per owner review) | y -1100…-474 | **observed**; layout **game** |
| 2:24–2:39 | `Lane/L4`: bikes along the wall, guard umbrella, desk, chair, extinguisher | umbrella (-2064, -262) | **observed**; positions **game** |
| 2:39–3:00, v2 | `Parking/Hall`, `HallBikes`: the big hall with yellow bay lines, arrows and the tree through its roof, one double column of bikes nose to nose down its middle between a west and an east aisle, a cross aisle round the tree; `Parking/SouthStrip`: one long roof from the hall to the east end over a straight pad (`ParkingGround/StripPad`), 30 bikes on the extended apron, a row of 66 bikes under the roof (seen from the rear) and one under the eave (seen from the front, 7 + 3 per segment with a way in from the verge between), every bike in a yellow bay, an aisle between | hall (-2016, 102) on `3f2de18b_0`; strip roof x -1946…-986, plan y -38…72 on `3f2de18b_1` | hall **observed**; aisles, bay layout, tree spot and the strip **game** (the strip is not in the video; one continuous roof, a straight pad and bikes in their bays on the owner's request, 2026-12-05) |
| — | `Parking/RoadSide`: movable red-and-white barriers along the road side of the hall's north end and the whole strip, two ways in, each by a parking fee machine (`Kiosk1` at the hall's west aisle, `Kiosk2` at the strip's east end) | barriers y -84 (hall) and -100 (strip); kiosks (-2035, -76), (-976, -94) | the owner's annotated screenshot and a reference photo of a fee machine (chat 2026-12-05); the photo is not of UIT, so the machine's look and both places are **game** |
| — | `World/Locations/NhaXe` (`loc_nha_xe`, exploration place 10), r 40 | (-2064, -20), the hall's west aisle | identity **verified** (OSM way 493448423, "Nhà gửi xe" in the 360 tour); placement **game** |

Not drawn, for lack of evidence or room: a shed on the east side of L4 (2:24–2:39; the east margin there stays open),
the yellow boundary wall with barbed wire seen far ahead at 0:15–0:45, the bank's shrubs and retaining wall, the
yard's retaining wall in video 2, bikes on the north lot. Unknown: the real
lane width, the hall's size and post grid, the number of bays and the walls behind the white wall.

## Fence sprite reference review — 2026-11-04

The user supplied a fence photograph for two modular art candidates, preserved
at `game/references/uit_fence_review_v1/user_fence_photo.png`. It shows yellow
concrete pillars with shallow pyramid caps, pointed metal pickets, two rails
and a low irregular dark-stone base. Location, date, physical dimensions and
reference rights have not been independently verified. Fresh pastel-yellow
paint and pristine white metal are requested artistic renovations, not verified
current campus conditions. Candidates in `game/art_source/uit_fence_review_v1/review/` await approval;
no placement, campus mapping claim or Godot integration is authorized by them.

## Phase 01 research — 2026-11-04

A playable **schematic reconstruction**, not a survey or a current access guide. Names and broad
topology have evidence; exact geometry is provisional. (Merged from the former
`campus/UIT_RESEARCH.md`.)

### Sources

| Source | Use | Limit |
| --- | --- | --- |
| [UIT Tour 360](https://tuyensinh.uit.edu.vn/uit-tour-360/) | Rendered outdoor/semi-outdoor views | Undated; no coordinates or dimensions |
| [Official exam guidance](https://www.uit.edu.vn/bai-viet/danhgianangluc2026-thi-sinh-luu-y-khi-tham-du-ky-thi-danh-gia-nang-luc-2026-tai-uit), 2026-03-31, with its [bottom-gate diagram](https://www.uit.edu.vn/media/657461366_1425929469573053_2768421340059651027_n_dfb55234d9.jpg) | Building/gate identities and broad topology | Event schematic; no measured scale or compass |
| [North-up map](https://www.google.com/maps/@10.8700089,106.8030541,18z) | Labels for A/B/C/D/E, gates A/B, canteen; confirms rotation | Approximate footprints; nothing traced or downloaded |
| [Planning information](https://www.uit.edu.vn/bai-viet/thong-tin-quy-hoach-truong-dh-cntt-dhqg-hcm) | Neighbours: USSH north, Security University east, highway south, software park west | 133,900 m² planned area is not a boundary or scale |
| [Facilities overview](https://banqlcs.uit.edu.vn/so-do-tong-cac-toa-nha-truong-dai-hoc-cong-nghe-thong-tin), 2024-08-21 | Campus photography | Oblique; capture date unknown |
| [OpenStreetMap](https://www.openstreetmap.org/#map=18/10.8700/106.8030) | Attempted | Server overload; no geometry obtained |

Reference copies and provenance are in `game/references/uit_layout/` (`.gdignore`, redistribution
rights unknown). No access control was bypassed, and no third-party image is a runtime texture.

### Orientation, scale and topology

- The game keeps the official diagram with main gate A at screen bottom. Geographic north is
  **estimated toward screen lower-left** (JSON records the qualitative vector (-0.8, 0.6), not a
  calibration). The rectangular enclosure and internal gate gaps are game accommodations.
- Scale stays **16 px tile / 1280×896 world / 640×360 viewport**. `metres_per_tile`, surveyed
  footprints and the geotransform are null; the map coordinate is only a reference pin.
- A is left of the main approach/E and below B; B is left of C; C is above E; D is by the rear
  gate beyond C. Collision shells (including rectangular B) are simplified proxies.
- Parking (A/front-left) and sports (outer C/rear) follow the diagram; their extents, shelters,
  markings, trees and rear-gate appearance are generic and unverified. The tour's service viewpoint
  vs. the map's canteen label is **UNKNOWN**; a labelled service proxy reserves the area.

### Confidence model

[UIT_LANDMARKS.json](campus/UIT_LANDMARKS.json) (generated from `docs/campus/uit_layout.json`) records
36 stable IDs with separate identity and geometry confidence: **VERIFIED** (supported identity or
named relative relationship), **ESTIMATED** (interpreted placement or game proxy), **UNKNOWN** (no
evidence; every exact footprint). A verified identity never promotes its coordinates.

### Tour coverage

Of 46 tour entries, the 26 outdoor, semi-outdoor or ambiguous ones were opened (gates 1, 2, 31;
A/E frontage 3–5; C lobby 6–7; sports, service and parking roadsides 11–14; A thresholds 15–16, 18,
42; E lobbies 20, 22, 30; B forecourt and corridors 33–36, 41; 43; E roof 46). The 20 named indoor
rooms were screened out. Numbers are menu order, not coordinates. Coverage does not prove dimensions.

### Next evidence for a local reviewer

Current gate access and fence outline; scaled footprints and door sides; service/canteen identity;
parking and sports extents; construction after March 2026. A current labelled orthographic plan or
measured field notes should precede metre calibration and detailed sprites.

## Layout correction — 2026-11-04

The labeled diagrams in the [official 2026 exam article](https://www.uit.edu.vn/bai-viet/danhgianangluc2026-thi-sinh-luu-y-khi-tham-du-ky-thi-danh-gia-nang-luc-2026-tai-uit) now establish relative A–E placement and the main/secondary gate relationships. The rendered article exposed content omitted by text fetching. The bottom-main-gate diagram is the game orientation: A left/E right near arrival, B above A, C right of B/above E, D beside the upper secondary gate. This supersedes the historical statement below that no labeled plan was verified.

Reference-only diagram copies and hashes are under `game/references/uit_layout/`; redistribution rights are unknown. No reference image is a runtime asset. Exact footprints, entrance sides, scale, geographic bearings, boundary and current access remain unverified. `placement_verified` stays false for exact geometry; placement resources record the narrower relative evidence. Existing gate props and all art remain unchanged.

## UIT entrance concept references — 2026-11-04

The user supplied a wide entrance photograph and a stone-sign close-up for
concept generation. Copies are in `game/references/uit_gate/`; their capture
dates, photographer and redistribution rights are unknown. They visibly support
low white retractable accordion gates, a blue-white booth behind/left of a broad
brown-gold stone sign on the right, dense trees and a tall glass building behind.
No overhead entrance arch is visible. This does not establish current conditions,
surveyed dimensions or a campus map. Main sign lettering is visible; fine contact
details and historical address require human confirmation.

The in-game sign close-up (`uit_gate_stone_sign_closeup_v04`, 2026-11-06) transcribes all five lines from the
user's photo. Its address and contact lines are still unverified, as are the booth, sign and leaf positions.

The gate A frontage in `main.tscn` (`World/GateFrontage`, 2026-11-06) is a game layout, not a survey. The two long
runs follow the 3D site's fence data within a few pixels. They lie on one straight 1:10 line, and the gate sits about
100 px behind it through a funnel. The left funnel follows the data. The right funnel starts at the stone sign, about
80 px from the data line, because the owner placed the booth and sign in line with the gate. The photos show a
slight flare, not its exact angle. The fence style follows `user_fence_photo.png`. Post spacing, funnel angles and the
folded leaf size are unverified.

Repaint of Tòa A and Tòa B (2026-11-10, owner authorized): both buildings now have the light-blue walls of the 2026
panoramas of cs.uitmap.site (`docs/campus/SOURCES.md` S27, S28; CONFLICTS C-21, C-22). `uit_building_toa_a_v02`
recolours the v01 wall faces and floor bands and keeps the white louvres, the glass gallery, the silhouette and the
green roof; the roof is **unverified, not confirmed** — no source shows it from above. `uit_building_b_v03` re-renders
the v02 geometry with blue wall ramps and keeps the green base band, the white roofs and the railings. The exact hues
are a game choice within `upl_core_v1`: the panoramas are heavily saturated, so only the hue family is evidence. The
colours of the facades no panorama covers (the convex side of Tòa B, the other sides of Tòa A) are unverified.

Tòa A (`uit_building_toa_a_v01`, 2026-11-07) follows the satellite view and the tour's Nhà A views: a green roof over two
octagonal wings with round skylights, white walls with louvred windows, a ground-floor gallery, stepping slabs with grass
joints, patterned plaza tiles and white benches. The footprint is still the 3D site's. Window rhythm, skylight size,
entrances, the plaza and path shapes and all planting are game choices. The real entrance positions are unverified.

Tòa B draft (`building_b_v01`, 2026-11-08, not in any scene yet) is a half ring of six stepped blocks, measured from the
3D site model (NewMap.glb). Floor counts (ground + 9 down to ground + 4) are estimated from the model's 0.125-unit storeys and
are not verified. Colours follow the UIT Tour 360 "Sảnh nhà B" view (white walls, green plinth, teal glass strips, corridors
with railings on the plaza side), which contradicts both the model's textures (pale blue/cyan) and the cs.uitmap.site
rendering (navy). That view shows entrances at the foot of the plaza steps between blocks; which gap is the main lobby is
unverified. No 360 view covers the convex side: its windows and the door there (requested by the owner so players coming
from gate A find one) are game choices. The satellite view matches the footprint's shape; nothing was traced.

Tòa E draft (`building_e_v01`, 2026-11-08, not in any scene yet) is a 12-storey slab measured from the 3D site model
(NewMap.glb, `building_04`):
- Layout: a raised lobby on a stone podium, floors 2-12, round columns two storeys high, a roof canopy on posts, a spiral
  stair at the south-east end and a white-silver volume at the north-west end.
- Storeys: the model's storeys are 32 px like Tòa B's, and "12 tầng" matches the local UIT 3D site's text (Hội trường E
  on floor 12). The floors were not counted on a photo.
- Colours: they follow the UIT Tour 360 views "Lối vào tòa E" and "Sân giữa tòa nhà A – E" and the real photo on the UIT
  site (`images/locations/toae/1.webp`): teal grid curtain glass, a light volume with small windows, a grey stone podium,
  silver columns. The model's navy core does not match these sources and is not used.
- Roof sign: the photo confirms the model's blue letters "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN" standing on the roof edge
  along the glass facade. The back row exists only in the model. The game draws both rows as light letters on a dark
  stepped plate and lets the back row read left to right (owner, 2026-12-08): a legibility choice, **game-only**.
- Main entrance: the stair up to the lobby on the face towards the A–E courtyard (360 view, position from the model).
- Unverified: the yellow UIT plate's place along the facade, the flagpole, the palms, the topiaries and the UIT letter
  sculpture are estimates from the photo and the 360 views.
- Satellite view: it shows the slab, a low wing and a rounded end; the building leans in the imagery, so the outline
  could not be checked closely. Nothing was traced, and a web search found nothing specific on Tòa E.
- In the game (v02, 2026-11-08, PD-025): `World/ToaE` in `main.tscn` replaces the draft. Location `loc_toa_e_door` (the
  stair foot) has `placement_verified = false`. The roof letters are drawn upright on stepped baselines along the canopy
  edges so they read at 1x; the real letters stand straight along the edge. The new props were placed in the gaps between
  the campus's generated trees around E, so their positions are game choices. The ten generated trees stacked on the
  paving in front of E and the doubled ones beside it are hidden since 2026-12-09 (owner).

Sân cờ in front of Tòa E, owner's photos (2026-11-24; copies in `game/art_source/ui_title_flag_yard_v01/reference/`,
rights: the owner says the photos are free to use):
- Seen on six real photos from the front and from the low left: three free-standing letters "U", "I", "T" (steel
  frames with dark teal glass, on short legs); below them one band of yellow letters "WELCOME TO / UNIVERSITY OF
  INFORMATION TECHNOLOGY" on thin posts; five flagpoles, the middle three with flags (white UIT flag, the national
  flag, white UIT flag); date palms between the poles; behind, the teal glass slab with a white tower of round balconies
  and a spiral stair on its right.
- One dusk photo shows lit edges on the letters and scaffolding beside them: the letters may have been rebuilt, date
  unknown.
- **Open:** the photos with the row of white bowl planters show asphalt in front; the photos with the granite plaza and
  its dark inlaid lines show no planters. Whether both exist today is not known. The owner's AI-sharpened front view
  (`hero_front_ai_enhanced.webp`), which the title art follows, shows both.
- Used by the title screen's key art (`ui_title_flag_yard_v01`, a front view, `campus_verified: false`), and now also drawn provisionally on the playable campus under `World/Landscape/SanCo` (`main.tscn`): five flagpoles (`Flagpole0..4`, `san_co_flagpole.tscn`, art `uit_flagpole_v02` and `uit_flag_*_v02`), the `UITSculpture` (`san_co_uit_sculpture.tscn`, art `uit_sanco_letters_v02`), the gold `WelcomeSign` (`san_co_welcome_sign.tscn`, art `uit_sanco_welcome_sign_v02`, "WELCOME TO / UNIVERSITY OF INFORMATION TECHNOLOGY"; letter shapes and post count are game choices), and the `8×8` grey courtyard maze inlaid along the 16 px paving seams (`SanCoGround`, `san_co_ground.tscn`). Exact positions and counts remain provisional game choices (`campus_verified: false`); stray `CampusGroundV02` slivers under the flagpoles (`lawn_7c516110_0`, `pavement_95957e27_0_hole4/5`, `road_12bdbb69_0/1`) are hidden via scene overrides in `main.tscn`.
  The flag line-up follows the owner's photos: the centre pole is the tallest and flies the national flag, the pole to
  its right a white UIT flag, the pole to its left a white flag with a blue round emblem, and the two outer poles are
  bare. **Open:** which emblem the left white flag carries is not known (drawn as a generic blue disc); whether the
  outer poles ever fly flags is not known. The poles stand a few pixels behind the sculpture so they read as a row
  behind the letters; the real distance is a game choice.
  The front follows the same photos: the welcome sign stands right in front of the letters and hides their posts, a
  clipped hedge runs along the sign's foot (one continuous `uit_sanco_hedge_v02` sprite; its length is a game choice), and six white bowl planters stand in an even row in front; palms grow
  between and beside the flagpoles. The letters' proportions (block about 0.53 of the sign's width, U and T almost
  square, wider gap between U and I) are read from the photos; their real size and the number of planters and palms
  are not measured.

Tòa C (`building_c_v01` draft, then v02 in the game, 2026-11-08) is measured from the 3D site model (NewMap.glb,
`building_02`):
- Layout: two long parallel wings with open galleries round two courtyards, a lobby block with an open, pillared ground
  floor (Sảnh C) and loggias above, a west block and three stair towers.
- Storeys: three everywhere in the model (ground floor 35 px, two 32 px storeys), as "3 tầng" on the local UIT 3D site.
  The real photo (`images/locations/toac/1.webp`, south side) seems to show four levels on one block. This conflict is
  unresolved; the owner chose the model's heights.
- Colours: they follow the local 360 panoramas "Sân trước tòa C" and "Sảnh tòa C" and the photo: sky-blue walls, darker
  blue box sun hoods, white louvres on the gable ends, stone-clad lobby pillars. The roofs follow the Esri satellite view
  (light wing roofs, red-orange roofs on the lobby and west blocks), not the model's textures.
- Entrances: the open lobby goes through to both faces. The main entrance is the west opening on the north face (owner's
  choice); the south exit is recorded but not drawn.
- Shared with Tòa E, not drawn: a blue canopy walkway on posts that leaves the north face and runs past Tòa E's east end,
  and a raised stone terrace with benches between the two buildings. Both come from the model and the 360 views; their
  real extents are unverified.
- Unverified (model or estimate): the lobby loggias, the stair towers' look, the lobby interior, a flat "glass" patch on
  the ground in front of the lobby (meaning unknown), a small marking on the west block's north face, and all prop
  positions.
- Satellite view: it matches the model's layout (wings, courtyard, cross block, west block). Nothing was traced, and the
  scale was not calibrated.
Tòa D (`building_d_v01` draft, then v02 in the game, 2026-11-08, PD-028), 'Văn phòng Đoàn - Hội', measured from the
model (`building_01`): one storey, a 256 × 128 px wall box rotated 25° against Tòa C, one double door and three pairs
of windows on the front long face. The model has a flat roof behind a blue fascia and a porch at the far short end;
after the real photo (`images/locations/toad/1.webp`) and the 360 view 'Cổng B' the owner chose a hipped blue roof
and a white two-post porch in front of the front door. The sign board and banner positions, the props and the porch
position are game choices or estimates. Location `loc_toa_d_door` has `placement_verified = false`. Nothing connects
D to Tòa C (the football field lies between them).

Naming (owner, 2026-11-10): the drum-fronted building beside Tòa B (`building_05`) is 'Nhà phục vụ sinh viên', also
called Nhà ăn; the game label stays "Nhà ăn". The hall beside Tòa C (`building_03`) is shown in the game as
"Canteen"; it was labelled Café Vối after the 3D site until then, and its ids, files and assets keep `cafe_voi`.

Nhà ăn (`canteen_v01` draft, then v02 in the game, 2026-11-09, PD-029), 'nhà phục vụ sinh viên', measured from the
model (`building_05`): two storeys, a large drum (r 128.7 px) and a small drum (r 78.9 px) joined by a V, a straight
north-west wall and a back block; glass bands, white floor ledges and a parapet; a covered walkway 264 × 52.5 px along
the north-east side (crown 29.7 px). The real door is at the walkway's inner end, hidden from the game camera by the
large drum; the entrance point `loc_nha_an_door` is at the walkway's outer end by the steps, where the 360 view 'Trước
nhà phục vụ sinh viên' stands (owner, 2026-11-09). The walkway's form (round red arches, white sheets), the louvre fins,
the blinds, the railing, the steps, the turf-block slope and the lily bed follow that 360 view; the roof colour is the
model's. Unverified: the pine (position estimated from the photo, drawn with the generic tall tree), the canteen staff
spot (a game choice) and the easel's exact place. `loc_nha_an_door` has `placement_verified = false`. Quest step 4
("visited căng tin") and the canteen NPC do not exist yet (MVP step 2). The two coloured patches south-west of the small
drum (model materials of unknown purpose; ground v02 marking `court_marking_164e8dea` and the paver strips
`pavement_490396e8` round it) read as a second court beside the
basketball court and are not drawn since 2026-12-09 (owner): lawn shows there.

Canteen, formerly Café Vối (`cafe_voi_v01` draft, then v02 in the game, 2026-11-09, PD-030), building_03,
measured from the model: a tall one-storey hall 232 × 64 px with a blue gable roof (eaves 46 px, ridge 66.5 px above its
terrace), lean-to rooms behind and on the south-west end, a double door and five windows on the front, four brick-red
planters along a 23 px front strip (the gap in front of the door is the model's). Tables, chairs, umbrellas, the
outdoor stair, the landing and the dark tarp are placed after `voicafe/1` and the owner's 360 frame (owner's layout,
2026-11-09): seating on the front strip, stair, landing and tarp at the north-east end where the model has a small roof.
Unverified: the number and spacing of tables and umbrellas, the stair's run, the counter beside the door and the info
board at the door gap (game choices; the photos show neither). No sign is drawn (the photos show none); the umbrellas'
brand lettering is left out. `loc_cafe_voi` has `placement_verified = false`.

- The C–E link (`c_e_link_v01`, 2026-11-08, PD-027): the blue canopy walkway and the stone terrace between Tòa C and
  Tòa E, measured from the model (10 bays and 20 posts, roof at 41–45 px, two 5-step flights rising towards Tòa E,
  planters, beds and six umbrellas). The umbrellas are blue after the 360 view 'Sân trước tòa C' (the model's are
  yellow, red and blue). The game ground is flat, so the terrace levels and steps are drawn on the ground. Tòa E's
  tower hides most of the canopy from the game camera. Umbrella positions, planter shapes and the terrace levels are
  the model's and are not surveyed.
- In the game (v02, 2026-11-08, PD-026): `World/ToaC` in `main.tscn` replaces the draft. Location `loc_toa_c_door` (in
  front of the lobby's west opening) has `placement_verified = false`. The notice board, lamps, benches and bins are
  game choices; v02 moved the board, a lamp and the terrace-side benches so they do not block the walkway or the door.
  The path between Tòa C and Tòa E's spiral stair is clear of shrub beds and their collision shapes.
- CLC classroom (interior, 2026-11-22, for the classroom minigame in [CLASSROOM.md](CLASSROOM.md) section 3): two
  owner screenshots of the UIT Tour 360 scene "Phòng học CLC nhà C", plus the same scene viewed in every direction in a
  browser on 2026-11-22. It is described in words only; nothing was downloaded, copied or traced. Seen:
  - **Room:** long and rectangular, with cream walls and skirting. The ceiling is a grid of about 60×60 tiles with
    louvred fluorescent panels and square vents, and the projector hangs from the ceiling mid-room. The floor is large
    glossy beige tiles. The back wall is bare.
  - **Front wall:** a pull-down screen with a case on top, and one aluminium-framed whiteboard to its right (the owner
    confirmed on 2026-11-23 that there is only one whiteboard).
  - **Doors:** two, both on the corridor wall (the owner confirmed this on 2026-11-23). The front door is in the front
    corner next to the front wall: a double aluminium glass door with four panes and a transom. A small box above it may
    be a speaker, and a switch panel is beside it. The back door is in the back corner; its style was not seen.
  - **Corridor wall:** a band of high windows.
  - **Window wall:** large windows with green eyelet curtains on a steel rod, and two split air conditioners mounted
    above the windows.
  - **Front corner, window side:** the lecturer's desk is a blue desk of the student type. Beside it is a brown wooden
    side table with a blue plastic basket.
  - **Desks and chairs:** blue tops with yellow edges and legs. The chairs are padded blue with chrome cantilever frames.
    The owner's photo of a classroom chair (shown in chat on 2026-11-23, not stored) adds: navy fabric seat and backrest
    with rounded corners, the backrest raised on two chrome brackets with screws, black plastic armrests on chrome posts,
    and one chrome tube bent into a sled on the floor. The game chairs (`prop_class_chair_{back,front}_v01`) follow it;
    their size is game-only.
    There are two blocks with a centre aisle: two-seat desks on the window side and two joined two-seat desks on the
    corridor side, about six rows.
  - **Unverified:** the back door's style, the exact rows and seats, the floor and the room number. The Figma sketch room (16×22 tiles) is game-only.

Hàn Thuyên in `gate_street.tscn` (2026-11-06) follows the owner's photos in `game/references/uit_sidewalk/`, the "Cổng trước
UIT" view of the tour and the Google Maps satellite view: square pavers that follow the fence corner, a red curb with a
white edge line, street trees in long pits, a median with trees that opens in front of the gate, and two crossings.
Nothing was traced. Sidewalk and lane widths, tree spacing, the median gap and the far side are game choices. The real
far side has other buildings. Positions of the sign, bin, board and lamps are not surveyed, and the photos' exact
locations are not recorded. The tree species is not identified. The shrub bed and the trees behind the fence follow the
photos in spirit only; species, count and positions are a game-art choice.

Two built-in image_gen concepts are registered in `uit_gate_concepts.json`.
The user selected A and subsequently requested individual props and Godot
integration. The concepts, prompts and review notes are under
`game/art_source/uit_gate/concepts/`.
The original concepts retain camera/proportion/grid limitations. Reduced prop
variants now run in a local prototype at gameplay position (640,800); this is
not a surveyed entrance or a claim of current contact/address details. No tree
or glass-building replacement was generated. Photo redistribution rights and
final production visual review remain open; manifests stay at review while
recording runtime files and integration links. The 16px runtime baseline remains
unchanged; concepts use a 32px reference.

## Building identity sources (2026-11-03)

**The Day 3 map is a provisional gameplay layout, not a surveyed UIT plan.** Building names A–E are verified; their placement, footprints, entrances, paths, planting and perimeter are provisional. Screen up is not geographic north. Pixels do not imply real-world distances.

Sources inspected:

1. [Ban Quản lý Cơ sở: Sơ đồ tổng thể các tòa nhà](https://banqlcs.uit.edu.vn/so-do-tong-cac-toa-nha-truong-dai-hoc-cong-nghe-thong-tin), published 2024-08-21. The page and six linked photos were accessible. Despite the title, the supplied material is oblique aerial/ground photography, without a labeled, scaled site plan. It supports a campus with buildings, paved circulation and green space; it does **not** reliably identify A–E or establish their geometry. Photograph capture dates/currentness are unknown.
2. [UIT training portal: Lịch phòng](https://daa.uit.edu.vn/lichphong). Its building tabs explicitly list **TÒA NHÀ A, B, C, E**. Used only to confirm building identities, not room functions, schedules or positions.
3. [UIT: Đăng ký lớp cảm tình Đoàn năm 2025](https://www.uit.edu.vn/bai-viet/dang-ky-lop-cam-tinh-doan-nam-2025), published 2025-03-05. The contact address explicitly names **Tòa nhà D**. Used only to confirm D exists; no office or event system is implemented.

The linked 2023 English terminology PDF returned 404, and some UIT news pages exposed only article headings. Those sources are not used as verification evidence. No current, labeled campus site plan was verified.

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
- Gate B art (2026-11-10, `World/GateBArtSet`) follows panorama 53 for its look: tan brick piers, a yellow steel
  bar gate, a cream booth with yellow grilles, a brown stone sign, a red parasol and plastic chairs. The gate is
  drawn **closed** and has no gameplay. Its position is the model anchor, still provisional ±30 m (C-06); the
  96 px opening is inferred from two model fragments and the opening geometry stays **unverified**; the real gate
  line is about 17° off the screen horizontal and the art is horizontal, which is a game choice. Which side the
  booth stands on follows the panorama; the exact dressing positions do not.
- 335 Phase 01 records are flagged for review (unidentified structures, surfaces and furniture).

See `docs/campus/COORDINATE_SYSTEM.md` and `docs/campus/LAYOUT_WORKFLOW.md`.
