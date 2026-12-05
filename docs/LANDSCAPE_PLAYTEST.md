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

Automated checks:

```text
godot --headless --path game --fixed-fps 60 --script res://tests/landscape_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_boundary_test.gd
```

Visual spacing and tree placement still need an in-game review.
