# Grass plot boundaries playtest

Run the campus and verify:

1. Walk the paved verge from Gate A toward Tòa E, then cross the forecourt and the paved area west of campus.
2. Walk around the north, west, south and east grass plots and try to cross between trees at different points, including
   corners. The character should stop at the boundary.
3. Check each tree's trunk stands on grass, especially beside Tòa A and the eastern pavement. Rows should be straight,
   follow the grass edges, and not bunch together at corners or with existing trees.
   At the southwest corner of the west lawn, check that the row encloses the grass down to the lower verge and runs
   alongside the diagonal road; try walking between trees and along both paved edges.
4. Check that the rows follow the approved map and that the nearby roads, sidewalks and building forecourts stay open.
5. Visit the campus locations, approach NPCs, and enter each sports court and the football pitch.

## Motorbike parking

Walk the route of the owner's video:

1. From the junction by Tòa B, go west along the north road: through checkpoint 1 (walk under it; its roof fades),
   stand by the orange sign and press E to read "KHU VỰC KHÔNG ĐẬU XE", then over the speed bump.
2. Take the downhill bend at the west corner: the road reads as one surface, the red-and-white railing runs on its
   outside, and nothing snags the player.
3. Pass checkpoint 2 and walk down the lane under the shade net: the net does not fade but the player stays visible.
   Enter the aisle between the two bike rows under the L1 roof (the roof fades) and try to walk through a bike row
   (it must block).
4. Go on past the guard umbrella into the big hall: walk its aisles and the cross aisle by the tree; the roof fades
   over the player. In the west aisle the "Nhà xe" stamp arrives (exploration goes up by one place).
5. Walk along the sheds by the south road and in and out between them.
6. On a phone: watch the frame rate in the middle of the big hall.

Automated checks:

```text
godot --headless --path game --fixed-fps 60 --script res://tests/landscape_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_boundary_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/parking_area_test.gd
```

Visual spacing and tree placement still need an in-game review.
