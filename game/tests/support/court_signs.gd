class_name CourtSigns
extends RefCounted
## Test helpers for the minigame signs at the courts (owner, 2026-12-02).

## How high a player's overhead labels reach above their feet, name and title shown (player.tscn: OverheadLabels at
## -24, the title over the name). badminton_campus_test measures the real ones against it.
const NAMEPLATE_TOP := 63.0
## The nearest a player's feet come to the board's foot from the south: the board's 3 px footprint centred 2 px up and
## half of the player's 14 px body.
const CLOSEST_FEET := 6.5
## How far from the player's origin their [E] reaches (player.tscn: InteractionDetector/Reach).
const PLAYER_REACH := 18.0

## The sign a court's entry stands at (a MinigameSign beside it in the same group, within 2 px), or null.
static func sign_of(entry: Node2D) -> MinigameSign:
	for node in entry.get_parent().get_children():
		var sign := node as MinigameSign
		if sign != null and sign.global_position.distance_to(entry.global_position) <= 2.0:
			return sign
	return null


## Why the entry's sign does not do its job ("" when it does): it names `title` on a shown tag, a player standing at
## the board does not cover the tag with their nameplate, the [E] mark sits above the tag, and the player can stand
## just south of it.
static func problem(entry: MinigameEntry, title: String) -> String:
	var sign := sign_of(entry)
	if sign == null:
		return "no sign at the entry"
	var tag := sign.get_node("TitleLayer/Tag") as Label
	if sign.title != title or tag.text != title or not tag.is_visible_in_tree():
		return "the tag reads '%s'" % tag.text
	var tag_top := tag.position.y
	var tag_bottom := tag.position.y + tag.size.y
	if tag_bottom > CLOSEST_FEET - NAMEPLATE_TOP:
		return "a player at the board covers the tag (its foot %.0f px up, their nameplate %.0f)" % [-tag_bottom, NAMEPLATE_TOP - CLOSEST_FEET]
	if entry.marker_height < -tag_top:
		return "the [E] mark (%.0f px up) is under the tag" % entry.marker_height
	var query := PhysicsPointQueryParameters2D.new()
	query.position = entry.global_position + Vector2(0, 12)
	query.collision_mask = 2
	if not entry.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty():
		return "nowhere to stand in front of it"
	return ""


## Whether the server takes a player as at the entry's court wherever its [E] can be pressed, all around the sign.
static func all_at_court(entry: MinigameEntry, places: CourtAreas) -> bool:
	var reach := ((entry.get_node("Reach") as CollisionShape2D).shape as CircleShape2D).radius + PLAYER_REACH
	for i in 16:
		if not places.is_at(entry.court_id, entry.global_position + Vector2.from_angle(TAU * i / 16.0) * reach):
			return false
	return true
