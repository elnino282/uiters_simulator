# Grass plot boundaries playtest

Run the campus and verify:

1. Walk the paved verge from Gate A toward Tòa E, then cross the forecourt and the paved area west of campus.
2. Walk around the north, west, south and east grass plots and try to cross between trees at different points, including
   corners. The character should stop at the boundary.
3. Check each tree's trunk stands on grass, especially beside Tòa A and the eastern pavement. Rows should be straight,
   follow the grass edges, and not bunch together at corners or with existing trees. Trees in a row stand about two
   canopy widths apart, with grass visible between them; the row still stops the character everywhere.
   At the southwest corner of the west lawn, check that the row encloses the grass down to the lower verge and runs
   alongside the diagonal road; try walking between trees and along both paved edges.
4. Check that the rows follow the approved map and that the nearby roads, sidewalks and building forecourts stay open.
5. Visit the campus locations, approach NPCs, and enter each sports court and the football pitch.

## Tòa A and the lawn edges

At 640×360, walk the diagonal from the south road to Tòa A and back with the HUD visible. Check both ends of the
five benches by the facade and the three lettered benches along the path. Keep the paving, trunks and seat backs
distinct. Stand beside the sign and approach from each side. Compare with collision debug off and on.
Check the seasonal trees at Sân cờ, the stage entrance and the sports signs with the walking player in view.
The minimum distances in `landscape_test` are 24 px campus-wide, 48 px between grass boundary trees and
40 px for pairs involving the loose lawn trees or the forecourt trees within the grass plot check.

## Motorbike parking

Walk the route of the owner's video:

1. From the junction by Tòa B, go west along the north road: through checkpoint 1 (walk under it; its roof fades),
   stand by the orange sign and press E to read "KHU VỰC KHÔNG ĐẬU XE", then over the speed bump.
2. Take the downhill bend at the west corner: the road reads as one surface, the red-and-white railing runs on its
   outside, and nothing snags the player.
3. From the lit reader at checkpoint 1, follow the paving beside the trees west into the rectangular lot.
   The north sidewalk stays continuous. Return to the bend and walk down the lane under the shade net: the net does not fade but the player stays visible.
   Walk the aisle east of the L1 roof, cross under it by one of its two ways between the bike blocks (the roof
   fades) and try to walk through a bike column (it must block). Next to the player a parked bike looks a little
   longer than the player is tall, and the eaves are well above the player's head. The guard desk reaches about the
   player's waist, the fan and the fee machines stand a little lower than the player, the sign rises above the player's head, and the tall white wall rises well above the net.
4. Walk between the four rows on the asphalt triangle, follow the paved edge and go past the guard umbrella (its canopy is above the player's head) into the big hall: walk its aisles and the cross aisle by the tree; the roof fades
   over the player. In the west aisle the "Nhà xe" stamp arrives (exploration goes up by one place).
5. Walk the strip by the south road: along the aisle under its long roof (the segment over the player fades), check
   the extra row beside the barrier and verify that every bike stands in its yellow bay and that the bikes mix five types and several colours, come in from the verge through a gap in the eave row, and use both ways
   in through the road-side barrier, each by a parking fee machine (the hall's north end, the strip's east end).
6. On a phone: watch the frame rate in the middle of the big hall.

Automated checks:

```text
godot --headless --path game --fixed-fps 60 --script res://tests/landscape_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_boundary_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/parking_area_test.gd
```

Visual spacing and tree placement still need an in-game review.
