class_name CourtSigns
extends RefCounted
## Test helpers for the minigame signs at the courts (owner, 2026-12-02).

## The sign a court's entry stands at (a MinigameSign beside it in the same group, within 2 px), or null.
static func sign_of(entry: Node2D) -> MinigameSign:
	for node in entry.get_parent().get_children():
		var sign := node as MinigameSign
		if sign != null and sign.global_position.distance_to(entry.global_position) <= 2.0:
			return sign
	return null


## Why the entry's sign does not do its job ("" when it does): it names `title` on a shown tag, the [E] mark sits above
## the tag, and the player can stand just south of it.
static func problem(entry: MinigameEntry, title: String) -> String:
	var sign := sign_of(entry)
	if sign == null:
		return "no sign at the entry"
	var tag := sign.get_node("Tag") as Label
	if sign.title != title or tag.text != title or not tag.is_visible_in_tree():
		return "the tag reads '%s'" % tag.text
	if entry.marker_height < -tag.position.y:
		return "the [E] mark (%.0f px up) is under the tag" % entry.marker_height
	var query := PhysicsPointQueryParameters2D.new()
	query.position = entry.global_position + Vector2(0, 12)
	query.collision_mask = 2
	if not entry.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty():
		return "nowhere to stand in front of it"
	return ""
