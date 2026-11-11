class_name AlbumWiring
extends RefCounted
## Photo and album wiring (PD-035), split from GameplayRoot by feature (PD-002). On the shutter it checks the shot
## with PhotoRules against the album landmarks (anchors from the CampusLocations facade), records a valid one in
## JournalSystem and announces it; it fills the Sổ tay album page whenever the page opens or a photo is added.
## Holds no game state; the views and the toast are optional.

var _journal: JournalSystem
var _locations: CampusLocations
var _player: Node2D
var _photo: PhotoView
var _screen: JournalScreen
var _toast: Toast


func _init(journal: JournalSystem, locations: CampusLocations, player: Node2D, photo: PhotoView, screen: JournalScreen,
		toast: Toast) -> void:
	_journal = journal
	_locations = locations
	_player = player
	_photo = photo
	_screen = screen
	_toast = toast
	if _photo != null:
		_photo.shutter_pressed.connect(take_photo)
	if _screen != null:
		_screen.visibility_changed.connect(_on_screen_visibility_changed)
	# A method, not a lambda: a lambda would hold this object strongly from the journal, which this object holds.
	_journal.entry_unlocked.connect(_on_entry_unlocked)


## Checks a shot from where the player stands: a valid one closes the view and goes into the album; otherwise the
## view says why and stays open.
func take_photo() -> void:
	var landmarks: Array[CampusLocation] = []
	var subjects := PackedVector2Array()
	var radii := PackedFloat32Array()
	for location in _journal.entries():
		if not location.is_photographable():
			continue
		var anchor := _locations.get_location_anchor(location.location_id)
		if anchor == null:
			continue
		landmarks.append(location)
		subjects.append(anchor.global_position + location.photo_subject)
		radii.append(location.photo_radius)
	var result := PhotoRules.evaluate(_player.global_position, subjects, radii)
	match result["verdict"]:
		PhotoRules.Verdict.OK:
			var location := landmarks[result["index"]]
			_photo.finish_shot()
			var first := _journal.photograph(location.location_id)
			if _toast != null:
				_toast.show_message(Toast.PHOTO_SAVED % location.album_title if first else Toast.PHOTO_AGAIN)
		PhotoRules.Verdict.TOO_FAR:
			_photo.show_result(PhotoView.TOO_FAR % landmarks[result["index"]].album_title)
		_:
			_photo.show_result(PhotoView.NOTHING)


func _on_screen_visibility_changed() -> void:
	if _screen.visible:
		refresh_album()


func _on_entry_unlocked(_location_id: StringName) -> void:
	refresh_album()


func refresh_album() -> void:
	if _screen == null:
		return
	var entries := _journal.entries()
	for i in entries.size():
		var location := entries[i]
		_screen.set_place(i, location.album_title, _journal.has_photo(location.location_id), location.album_image,
			location.album_appearance, location.album_note)
	_screen.set_progress(_journal.percent())
