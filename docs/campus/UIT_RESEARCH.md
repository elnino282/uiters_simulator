# UIT campus reconstruction research — Phase 01

Reviewed 2026-11-04. This is a playable **schematic reconstruction**, not a
survey or current campus access guide. Names and broad topology have evidence;
exact geometry remains provisional. The earlier [layout evidence](../archive/campus/UIT_LAYOUT.md)
and user-provided reference copies were inspected before implementation.

## Sources and what they establish

| Source | Inspection and use | Limit |
| --- | --- | --- |
| [UIT Tour 360](https://tuyensinh.uit.edu.vn/uit-tour-360/) | Interactive browser scene list and rendered outdoor/semi-outdoor views | Undated imagery; panorama headings/hotspots supply no coordinates or dimensions |
| [Official exam guidance](https://www.uit.edu.vn/bai-viet/danhgianangluc2026-thi-sinh-luu-y-khi-tham-du-ky-thi-danh-gia-nang-luc-2026-tai-uit), 2026-03-31 | Existing reference copies of both labeled diagrams visually inspected | Event-specific schematic, two depictions of one source, not independent surveys |
| [Bottom-gate diagram](https://www.uit.edu.vn/media/657461366_1425929469573053_2768421340059651027_n_dfb55234d9.jpg) | Primary building/gate and broad outdoor topology | No usable measured scale or calibrated compass transform |
| [North-up independent map](https://www.google.com/maps/@10.8700089,106.8030541,18z) | Browser map reviewed at campus/detail levels, including labels for A/B/C/E/D, gate A/B and canteen | Approximate cartographic footprints; no polygons traced or imagery downloaded |
| [Official planning information](https://www.uit.edu.vn/bai-viet/thong-tin-quy-hoach-truong-dh-cntt-dhqg-hcm) | Historical planning text describes neighboring institutions and highway | Planned area 133,900m² does not establish current cadastral vertices or game scale |
| [Facilities overview](https://banqlcs.uit.edu.vn/so-do-tong-cac-toa-nha-truong-dai-hoc-cong-nghe-thong-tin), 2024-08-21 | Page and campus photograph link inspected | Photography is oblique, capture date/current conditions unknown |
| [Official UIT site](https://www.uit.edu.vn/) | Current institutional context and Linh Xuân address | No detailed georeferenced campus plan recovered |
| [OpenStreetMap](https://www.openstreetmap.org/#map=18/10.8700/106.8030) | Attempted browser inspection | Site returned “heavy load (queue full)”; no OSM geometry obtained |

Text-only fetching of the tour exposed almost no content, but the interactive
browser rendered panoramas. The exam article's text extraction omitted its
map body; local official reference copies and their provenance were available
in `game/references/uit_layout/`. No access control was bypassed. No satellite
image with a usable scale/rights record was recovered. The independent street
map therefore corroborates broad arrangement and rotation, not measured ground
coordinates. No OSM-derived database is shipped.

## Orientation, boundaries and scale

The game retains the official diagram with main gate A at screen bottom. In the
independent north-up map, gate A is on the Hàn Thuyên side and gate B is toward
the highway side; A/B/C/E ordering matches the diagram after rotation. Geographic
north is consequently **estimated toward screen lower-left**. JSON records a
qualitative vector (-0.8,0.6), not a compass calibration or geotransform.

Historical planning identifies USSH to the north, Security University to the
east, the Hanoi highway to the south and software park phase 2 to the west.
These constrain campus context but do not verify today's fences. The playable
rectangular enclosure and internal gate apertures are game accommodations.

Keep the established **16px tile / 1280×896 world / 640×360 viewport** scale.
The campus covers about five viewport areas and supports continuous exploration.
`metres_per_tile`, surveyed footprints and geographic transform are null. The
Google listing's (10.8700089,106.8030541) is retained solely as a reference pin;
it is not a fabricated building vertex, origin or entrance coordinate.

## Evidence-backed topology and uncertainty

A is left of the main approach/E and below B; B is left of C; C is above E;
D is by the rear/secondary gate beyond C. The diagram's crescent B and long C
are also recognizable on the independent map. Existing modular collision shells
remain simplified proxies, including rectangular B; they are not architectural
footprint reproductions. All current shell dimensions and south-facing recesses
are inherited gameplay choices.

The diagram places main parking on the A/front-left side and sports on the
outer C/rear side. The tour names an additional E parking viewpoint and shows
planted roadsides, paving and a lawn facing C. Their exact extents, individual
trees and sports equipment are unknown. Two parking shelters and generic sports
markings make those areas legible without claiming capacities or regulation
dimensions. Existing gate art is reused for the rear-gate proxy; its appearance
has not been verified as matching the real rear gate.

The tour's service viewpoint and the diagram/map's canteen label may refer to
different buildings. That correspondence is **UNKNOWN**. A provisional service
proxy reserves the B/rear-side area and is labeled accordingly. The paved
courtyard represents the tour's outdoor paving in a navigable central position;
its exact boundary and scene-to-plan match are UNKNOWN. Roads and pedestrian
connections follow broad topology, with authored widths and right-angle turns.

## Confidence and inventory

[UIT_LANDMARKS.json](UIT_LANDMARKS.json) records 36 stable IDs: A–E, two gates,
courtyard, two parking areas, lawn/court, service proxy, perimeter, circulation,
green area, 18 tree proxies and a game-only directory sign. The canonical copy
is `data/campus/uit_layout.json`; the inventory is generated from it.

- **VERIFIED** applies to a supported identity or named relative relationship.
- **ESTIMATED** applies to an interpreted relative placement/game proxy.
- **UNKNOWN** applies where evidence is missing. Every exact footprint is UNKNOWN.

Each entry has name, type, relative location, game footprint, null metric
footprint, orientation, source URL/references, evidence note, overall confidence
and separate identity/geometry confidence. A verified identity never promotes
its coordinates to verified. Tree species/positions and the directory's real
existence are not asserted.

## Rights, review and next evidence

### Tour coverage record

The visible tour listed 46 entries. All 26 outdoor, semi-outdoor or ambiguous
candidates below were opened and their rendered views inspected. Numbers are
the menu order observed during this review, not geographic coordinates or
permanent panorama IDs. Twenty explicitly named rooms, labs, libraries, offices,
restroom and auditorium entries were screened out of outdoor reconstruction.

| Menu entries | View group / observation |
| --- | --- |
| 1, 2, 31 | Front, inward and rear entrance: gates, paving, planting; access status unknown |
| 3–5 | A/E frontage, covered E walkway, E parking-named roadside viewpoint |
| 6–7 | C ground lobby and upper open corridor; no measured footprint |
| 11–14 | Sports lawn, paved court, service-named roadside, parking-named roadside |
| 15–16, 18, 42 | A entrance/parking thresholds, upper lobby and shuttle-side threshold |
| 20, 22, 30 | E ground/upper lobby and auditorium foyer; predominantly indoor |
| 33–36, 41 | B open curved forecourt, three covered corridors, upper open corridor |
| 43 | Enterprise menu entry resolves to an indoor upper-floor heading; no outdoor geometry inferred |
| 46 | E roof terrace; uncalibrated horizon, no coordinate/scale inference |

This records viewpoint coverage, not exhaustive rotation through every panorama
angle. In particular, a parking-named view does not prove shelter dimensions.
Tour evidence supports appearance/context; the independent map and official
diagram carry the broader topology. No additional geometry was inferred from
the later interior/threshold review.

No third-party map, panorama or satellite image is a runtime texture. Existing
reference originals remain `.gdignore` protected with their prior rights notes.
No new reference-image collection or bulk download occurred. Runtime texture
reuse and temporary scene presentation are documented in
[art provenance](../archive/art/CAMPUS_PHASE01_PROVENANCE.md).

Agent review covers visible source relationships and rendering, not campus-owner
approval. Priorities for a local reviewer: current gate access and fence outline;
scaled building footprints and door sides; service/canteen identity; parking and
sports extents; post-March 2026 construction. A current labeled orthographic plan
or measured field notes should precede metre calibration and detailed sprites.
