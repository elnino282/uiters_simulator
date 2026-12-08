extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/character_sync_ui_test.gd
## Character sync, phase 3 (Figma S1–S8): the screens around the minigames show the player's own look. AthleteFace and
## LookPortrait, the shared pictures; S3 the versus lobby rows (the server sends each seat's look); later sections cover
## the result, HUD, podium, shootout and piano screens.

const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const SAFE := Rect2(8, 8, 624, 344)
const RESULTS: PackedStringArray = ["res://scenes/minigames/basketball/versus_result.tscn",
		"res://scenes/minigames/head_football/football_result.tscn", "res://scenes/minigames/badminton/badminton_result.tscn"]
const CLASSROOM := preload("res://scenes/minigames/classroom/classroom_screen.tscn")
const SHOOTOUT_RESULT := "res://scenes/minigames/basketball/shootout_result.tscn"
const PIANO_RESULT := "res://scenes/minigames/piano/piano_result.tscn"
const PIANO_SCREEN := "res://scenes/minigames/piano/piano_screen.tscn"
const CREATOR := "res://scenes/ui/character_screen.tscn"
const WARDROBE := "res://scenes/ui/wardrobe_screen.tscn"
const LOBBY := "res://scenes/minigames/basketball/versus_lobby.tscn"


func run_tests() -> void:
	_test_athlete_face()
	await _test_look_portrait()
	_test_server_lobby_looks()
	await _test_lobby_faces()
	for scene: String in RESULTS:
		await _test_result_faces(scene)
	await _test_badminton_strip()
	await _test_podium()
	await _test_shootout()
	await _test_piano()
	_test_figure()
	await _test_creator_sport()
	await _test_wardrobe_sport()


func _dressed() -> AvatarLook:
	var look := AvatarLook.new()
	look.set_id(&"hair_style", &"bun")
	look.set_id(&"hair_colour", &"hair_red")
	look.set_id(&"skin", &"skin_tan")
	look.set_id(&"glasses", &"glasses_round")
	look.set_id(&"accessory", &"santa_hat")
	return look


func _test_athlete_face() -> void:
	var look := _dressed()
	var face := AthleteFace.new()
	check_eq(face.custom_minimum_size, Vector2(36, 40), "AthleteFace is the 36 x 40 head box at x1")
	check(face.is_empty(), "with no look it is a free seat")
	face.show_look(look, 0)
	check(not face.is_empty() and face.texture().get_size() == Vector2(36, 40), "a look gives its 36 x 40 head")
	var red := AthleteHead.image(VersusArt.new(), look, 0)
	check_eq(face.texture().get_image().get_data(), red.get_data(), "the same pixels as AthleteHead (glasses and hat)")
	face.show_look(look, 1)
	var green := AthleteHead.image(VersusArt.new(), look, 1, true)
	green.flip_x()
	check_eq(face.texture().get_image().get_data(), green.get_data(), "team 1 wears its jersey and faces left")
	face.show_look(null, 1)
	check(face.is_empty(), "null clears it back to a free seat")
	face.free()


func _test_look_portrait() -> void:
	var portrait := LookPortrait.new()
	portrait.zoom = 2.0
	portrait.size = Vector2(40, 40)
	var look := _dressed()
	portrait.show_look(look)
	root.add_child(portrait)
	await ticks()
	var doll := portrait.paperdoll()
	check(portrait.clip_contents and doll.scale == Vector2(2, 2), "LookPortrait clips a paperdoll at its zoom")
	check(doll.look.equals(look), "wearing the look it was given (before it entered the tree)")
	check_eq(doll.position, Vector2(20, StudentCard.PORTRAIT_TOP - Paperdoll.CELL_OFFSET.y * 2.0), "placed like the student card's portrait")
	check(portrait.get_node_or_null("Frame") is Control, "inside its frame")
	portrait.size = Vector2(60, 60)
	await ticks()
	check_eq(doll.position.x, 30.0, "and re-centred when it is resized")
	portrait.queue_free()


func _test_server_lobby_looks() -> void:
	var server := ServerMatch.new(PARAMS, &"friend_1v1", "UIT", "court_a", func(_peer: int, _kind: StringName, _payload: Array) -> void: pass)
	var json := _dressed().to_json()
	server.join(10, 1, "An", json)
	var rows: Array = server.lobby_state().seats
	var mine: Dictionary = rows.filter(func(row: Dictionary) -> bool: return int(row.peer_id) == 10)[0]
	check_eq(str(mine.look), json, "S3: the lobby state carries each seat's avatar_json")
	check(rows.filter(func(row: Dictionary) -> bool: return bool(row.npc)).all(func(row: Dictionary) -> bool: return str(row.look) == ""), "and \"\" for a free seat")


func _test_lobby_faces() -> void:
	var lobby := (load(LOBBY) as PackedScene).instantiate() as VersusLobby
	root.add_child(lobby)
	lobby.my_peer = 10
	var look := _dressed()
	lobby.show_state({"mode": "friend_1v1", "host": 10, "can_start": false, "rated": false, "candidates": [], "seats": [
		{"seat": 0, "team": 0, "npc": false, "name": "An", "ready": true, "peer_id": 10, "elo": 1240, "look": look.to_json()},
		{"seat": 1, "team": 1, "npc": true, "name": "", "ready": false, "peer_id": 0, "look": ""}]})
	await ticks()
	var faces: Array[AthleteFace] = []
	for column: Node in [lobby.get_node("%Red"), lobby.get_node("%Green")]:
		for node in column.find_children("Face", "AthleteFace", true, false):
			faces.append(node as AthleteFace)
	check_eq(faces.size(), 2, "S3: every seat row has a face")
	check(not faces[0].is_empty() and faces[0].team == 0, "a person's row shows the head of their look")
	check_eq(faces[0].texture().get_image().get_data(), AthleteHead.image(VersusArt.new(), look, 0).get_data(), "the look the server sent")
	check(faces[1].is_empty(), "a free seat shows the dotted outline")
	var row := faces[0].get_parent().get_parent().get_parent() as Control
	check(faces[0].get_global_rect().position.y >= row.get_global_rect().position.y and faces[0].get_global_rect().end.y <= row.get_global_rect().end.y, "inside its row")
	lobby.show_state({"mode": "friend_1v1", "host": 10, "can_start": false, "rated": false, "candidates": [], "seats": [
		{"seat": 0, "team": 0, "npc": false, "name": "An", "ready": true, "peer_id": 10, "elo": 1240}]})
	await ticks()
	var old := lobby.get_node("%Red").find_children("Face", "AthleteFace", true, false)
	check(old.size() == 1 and not (old[0] as AthleteFace).is_empty(), "an older server without looks still gives the seeded look")
	lobby.queue_free()


func _test_result_faces(scene: String) -> void:
	var result := (load(scene) as PackedScene).instantiate() as VersusResult
	root.add_child(result)
	await ticks(2)
	var red := result.get_node("%RedFace") as AthleteFace
	var green := result.get_node("%GreenFace") as AthleteFace
	var label := scene.get_file().get_basename()
	check(not red.visible and not green.visible, "S4 %s: no faces before the wiring gives the looks" % label)
	result.show_result({"winner": 1, "my_team": 0, "score": [9, 14], "stats": {}, "opponent_stats": {},
			"opponent": "Nguyễn Gia Huy", "rated": false})
	result.show_faces([_dressed(), VersusArt.look_for("1:Gia Huy")])
	await ticks(2)
	check(red.visible and green.visible and not red.is_empty() and green.team == 1, "S4 %s: both sides' heads beside their chips" % label)
	check(green.star and not red.star, "S4 %s: the winner's head has the star" % label)
	var row := result.get_node("Center/Card/Columns/Left/ScoreRow") as HBoxContainer
	check(row.get_node("Heading") == result.get_node("%Heading"), "S4 %s: the heading shares the score row" % label)
	var order := row.get_children().map(func(n: Node) -> String: return n.name)
	check_eq(order, ["Heading", "RedFace", "RedChip", "Score", "GreenChip", "GreenFace"], "S4 %s: heading, face, chip, score, chip, face" % label)
	var left := result.get_node("Center/Card/Columns/Left") as Control
	check(row.get_combined_minimum_size().x <= left.size.x + 0.5, "S4 %s: the row fits its column" % label)
	var card := (result.get_node("Center/Card") as Control).get_global_rect()
	check(SAFE.encloses(card), "S4 %s: the card stays inside the safe area" % label)
	check(card.encloses(green.get_global_rect()) and card.encloses(red.get_global_rect()), "S4 %s: the faces stay inside the card" % label)
	result.show_faces([])
	check(not red.visible and not green.visible, "S4 %s: no looks, no faces" % label)
	result.queue_free()


func _test_badminton_strip() -> void:
	var live := (load(BadmintonWiring.MATCH) as PackedScene).instantiate() as BadmintonVersusScreen
	live.my_look = _dressed()
	root.add_child(live)
	live.begin(&"easy", 5)
	await ticks(2)
	check(live.team_looks[0].equals(_dressed()) and live.team_looks[1].equals(VersusArt.look_for("badminton:%s" % live.level.rival_name)), "S5: the strip's looks are the court's")
	var red := live.get_node("%HUD/RedFace") as TextureRect
	var green := live.get_node("%HUD/GreenFace") as TextureRect
	check(red.visible and green.visible and red.size == Vector2(18, 20), "S5: two 18 x 20 heads in the score strip")
	var small := AthleteHead.small(VersusArt.new(), _dressed(), 0)
	check_eq(red.texture.get_image().get_data(), small.get_image().get_data(), "S5: the player's head is AthleteHead.small of their look")
	var score := live.get_node("%Score") as Label
	var half := score.get_theme_font(&"font").get_string_size(score.text, HORIZONTAL_ALIGNMENT_LEFT, -1, score.get_theme_font_size(&"font_size")).x / 2.0
	check(red.get_global_rect().end.x <= 320.0 - half and green.position.x >= 320.0 + half, "S5: one on each side of the score text")
	check(red.position.y >= 0.0 and red.get_global_rect().end.y <= 32.0, "S5: inside the strip")
	check(not green.get_global_rect().intersects((live.get_node("%Pause") as Control).get_global_rect()), "S5: clear of Tạm dừng")
	live.free()


func _test_podium() -> void:
	var screen := CLASSROOM.instantiate() as ClassroomScreen
	root.add_child(screen)
	await ticks(1)
	var mine := _dressed()
	screen.show_podium({"top": [{"name": "Bot Mọt sách", "score": 5200, "bot": true, "me": false, "look": "", "look_seed": 77},
			{"name": "Lan", "score": 4100, "bot": false, "me": true, "look": mine.to_json(), "look_seed": 0},
			{"name": "Huy", "score": 3900, "bot": false, "me": false}], "rank": 2, "count": 12, "ms": 6000})
	await ticks(1)
	var dolls: Array[Paperdoll] = []
	for place in 3:
		dolls.append(screen.find_child("Podium%d" % (place + 1), true, false) as Paperdoll)
	check(dolls.all(func(d: Paperdoll) -> bool: return d != null), "S6: a paperdoll stands on each step")
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	check(dolls[0].look.equals(AvatarLook.random(CATALOG, rng)), "S6: an NPC wears the look its seed gives in its seat")
	check(dolls[1].look.equals(mine), "S6: a person wears the look the server sent")
	check(dolls[2].look.equals(AvatarLook.new()), "S6: an older server's row without a look gives the defaults")
	check(dolls[0].raising_hand and not dolls[1].raising_hand and not dolls[2].raising_hand, "S6: first place has a hand up")
	check(dolls[1].look.get_id(&"accessory") == &"santa_hat" and dolls[1].layer_texture(&"hair") == CATALOG.find(&"hair_style", &"bun").capped,
			"S6: a covering hat wears the capped hair")
	var panel := dolls[0].get_parent().get_parent().get_parent() as Control
	for doll in dolls:
		var stage := doll.get_parent() as Control
		var feet := doll.position.y + (Paperdoll.CELL_OFFSET.y + Paperdoll.CELL_SIZE.y) * doll.scale.y
		var step: ColorRect = null
		for node in stage.get_children():
			if node is ColorRect and absf((node as ColorRect).position.x + 51.0 - doll.position.x) < 0.5:
				step = node
		check(step != null and is_equal_approx(feet, step.position.y), "S6: %s's feet on its step" % doll.name)
		var cell := Rect2(doll.global_position + Paperdoll.CELL_OFFSET * doll.scale, Vector2(Paperdoll.CELL_SIZE) * doll.scale)
		check(panel.get_global_rect().encloses(cell) and doll.scale == Vector2(2, 2), "S6: %s at x2 inside the panel" % doll.name)
	for node in panel.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text in ["Bot Mọt sách", "Bạn", "Huy"]:
			var doll := dolls[["Bot Mọt sách", "Bạn", "Huy"].find(label.text)]
			check(label.get_global_rect().end.y <= doll.global_position.y + Paperdoll.CELL_OFFSET.y * doll.scale.y + 1.0, "S6: %s's name above the paperdoll" % label.text)
	check(SAFE.encloses(panel.get_global_rect()), "S6: the podium panel inside the safe area")
	screen.queue_free()
	await ticks(1)


func _test_shootout() -> void:
	var screen := (load("res://scenes/minigames/basketball/shootout.tscn") as PackedScene).instantiate() as ShootoutScreen
	root.add_child(screen)
	await ticks(1)
	screen.start(41, false)
	screen.show_player(_dressed(), "Nguyễn Văn A")
	await ticks(2)
	var chip := screen.find_child("PlayerChip", true, false) as Control
	check(chip != null and chip.visible and chip.size.y == 20.0, "S7a: a 20 px player chip on the HUD")
	check_eq((chip.find_child("PlayerName", true, false) as Label).text, "Nguyễn Văn A", "S7a: with the player's name")
	var name_label := chip.find_child("PlayerName", true, false) as Label
	check(chip.get_global_rect().encloses(name_label.get_global_rect()), "S7a: the name fits the chip")
	check(chip.get_global_rect().position.x <= 16.0 and chip.get_global_rect().end.y <= 120.0, "S7a: top left, under the score")
	check(screen.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return (n as Control).is_visible_in_tree() and (n as Control).theme_type_variation != &"HudPlate").is_empty(), "S7a: still no panels on the court but the HUD's ink plates")
	check(screen.find_children("*", "Paperdoll", true, false).is_empty(), "S7a: and no paperdoll (first person)")
	screen.queue_free()
	var result := (load(SHOOTOUT_RESULT) as PackedScene).instantiate() as ShootoutResult
	root.add_child(result)
	result.show_summary({"makes": 18, "attempts": 26, "points": 41, "accuracy": 0.69, "best_streak": 6, "bonus_points": 8,
			"clean_makes": 7, "perfect_makes": 2}, true, false)
	result.show_player(_dressed())
	await ticks(2)
	var portrait := result.get_node("%Portrait") as LookPortrait
	check(portrait.visible and portrait.paperdoll().look.equals(_dressed()), "S7b: the player's portrait heads the result")
	var head := portrait.get_parent() as HBoxContainer
	check(head.get_child(0) == portrait and head.get_child(1).name == "BallIcon", "S7b: beside the ball")
	var card := result.get_node("Card") as Control
	check(head.get_combined_minimum_size().x <= card.size.x and card.get_global_rect().encloses(portrait.get_global_rect()), "S7b: the head row fits the card")
	result.queue_free()


func _test_piano() -> void:
	var screen := (load(PIANO_SCREEN) as PackedScene).instantiate() as PianoScreen
	root.add_child(screen)
	await ticks(1)
	check(not (screen.get_node("%Player") as Control).visible, "S8a: no player row until the wiring gives one")
	screen.show_player(_dressed(), "Nguyễn Văn A")
	await ticks(2)
	var row := screen.get_node("%Player") as Control
	var panel := screen.get_node("InfoPanel") as Control
	check(row.visible and row.get_index() == 0, "S8a: the player row heads the info panel")
	check((screen.get_node("%Portrait") as LookPortrait).paperdoll().look.equals(_dressed()), "S8a: the portrait wears the look as it is (no headphones added)")
	check_eq((screen.get_node("%PlayerName") as Label).text, "Nguyễn Văn A", "S8a: with the name")
	check(panel.get_global_rect().encloses(row.get_global_rect()) and SAFE.encloses(panel.get_global_rect()), "S8a: inside the panel")
	screen.queue_free()
	var result := (load(PIANO_RESULT) as PackedScene).instantiate() as PianoResult
	root.add_child(result)
	result.show_player(_dressed())
	await ticks(2)
	var portrait := result.get_node("%Portrait") as LookPortrait
	check(portrait.visible and portrait.get_index() == 0 and portrait.get_parent().get_child(1).name == "LetterBox", "S8b: the portrait before the letter")
	check(portrait.size == Vector2(56, 56) and portrait.paperdoll().scale == Vector2(2, 2), "S8b: as big as the letter box, head and shoulders")
	result.queue_free()
	await ticks(1)


func _test_figure() -> void:
	var art := VersusArt.new()
	var bare := AvatarLook.new()
	var figure := AthleteHead.figure(art, bare, 0)
	check_eq(figure.get_size(), Vector2i(64, 96 + AthleteHead.FIGURE_HEADROOM), "S1: the figure is the 64 x 96 frame with headroom for a hat")
	var top_clear := true
	for y in AthleteHead.FIGURE_HEADROOM:
		for x in figure.get_width():
			top_clear = top_clear and figure.get_pixel(x, y).a < 0.5
	check(top_clear, "S1: the headroom holds nothing of the sheet above the frame")
	var hatted := AthleteHead.figure(art, _dressed(), 0)
	var crop := hatted.get_region(Rect2i(Vector2i(art.origin() + art.anchor(&"idle", "head", 0)) + Vector2i(0, AthleteHead.FIGURE_HEADROOM) + AthleteHead.CROP_FROM, AthleteHead.CROP))
	check_eq(crop.get_data(), AthleteHead.image(art, _dressed(), 0).get_data(), "S1: its head is the lobby's head (hat and glasses)")


func _test_creator_sport() -> void:
	var screen := (load(CREATOR) as PackedScene).instantiate() as CharacterScreen
	root.add_child(screen)
	await ticks(1)
	screen.open("Nguyễn Văn A", &"major_se", _dressed().to_json())
	await ticks(2)
	var athlete := screen.get_node("%Athlete") as AthleteFigure
	check(not screen.sport and not athlete.visible and (screen.get_node("%RotateLeft") as Control).visible, "S1: Đi học first, with the turn buttons")
	(screen.get_node("%SportMode") as Button).button_pressed = true
	await ticks(1)
	check(screen.sport and athlete.visible and not (screen.get_node("%Preview") as Node2D).visible, "S1: Thể thao shows the athlete instead of the paperdoll")
	check(not (screen.get_node("%RotateLeft") as Control).visible and not (screen.get_node("%RotateRight") as Control).visible, "S1: no turning in Thể thao")
	check_eq(athlete.texture().get_image().get_data(), AthleteHead.figure(VersusArt.new(), _dressed(), 0).get_data(), "S1: the athlete wears the look being made, in Đội Đỏ's jersey")
	screen.randomize_look()
	await ticks(1)
	check_eq(athlete.texture().get_image().get_data(), AthleteHead.figure(VersusArt.new(), screen.look, 0).get_data(), "S1: and changes with it")
	var stage := screen.get_node("%PreviewStage") as Control
	var feet := athlete.get_global_rect().position + athlete.feet()
	var art := VersusArt.new()
	var drawn := Rect2(feet - AthleteHead.figure_feet(art), Vector2(AthleteHead.figure(art, screen.look, 0).get_size()))
	check(stage.get_global_rect().grow(0.5).encloses(drawn), "S1: the athlete fits the preview box")
	for touch: bool in [true, false]:
		screen.set_touch_enabled(touch)
		(screen.get_node("%SchoolMode") as Button).button_pressed = true
		await ticks(2)
		var panel := (screen.get_node("PreviewPanel") as Control).get_global_rect()
		check(SAFE.encloses(panel), "S1: Xem trước stays in the safe area (touch %s)" % touch)
		for path: String in ["%RotateLeft", "%RotateRight", "%SchoolMode", "%SportMode", "%Random"]:
			check(panel.encloses((screen.get_node(path) as Control).get_global_rect()), "S1: %s inside Xem trước (touch %s)" % [path, touch])
		var cell := Rect2((screen.get_node("%Preview") as Node2D).global_position + Vector2(-48, -96), Vector2(96, 128))
		for path: String in ["%RotateLeft", "%RotateRight"]:
			var button := (screen.get_node(path) as Control).get_global_rect()
			check(stage.get_global_rect().encloses(button), "S1: %s in the box's corner (touch %s)" % [path, touch])
	check(not screen.sport and (screen.get_node("%Preview") as Node2D).visible, "S1: Đi học brings the paperdoll back")
	screen.queue_free()
	await ticks(1)


## The wardrobe's athlete wears the look's own clothes (char_athlete_outfit_v01): a layer for every top and bottom a
## player can own, the jersey gone, a full-body top hiding the bottom; a match keeps the jersey.
func _check_sport_outfits(stage: WardrobeStage) -> void:
	var art := VersusArt.new()
	var catalog := VersusArt.CATALOG
	var missing: Array[String] = []
	for slot: StringName in [&"top", &"bottom"]:
		for option in catalog.options(slot):
			if not option.npc_only and not ResourceLoader.exists(AthleteHead.OUTFIT_PATH % [slot, option.id]):
				missing.append("%s/%s" % [slot, option.id])
	check(missing.is_empty(), "S2: every top and bottom of the wardrobe has its athlete layer (missing %s)" % [missing])
	var tee := _dressed()
	var hoodie := _dressed()
	hoodie.set_id(&"top", &"hoodie")
	var jersey := AthleteHead.figure(art, tee, 0)
	var in_tee := AthleteHead.figure(art, tee, 0, true)
	check(in_tee.get_data() != jersey.get_data(), "S2: the wardrobe's athlete wears the look's top, not the jersey")
	check(AthleteHead.figure(art, hoodie, 0, true).get_data() != in_tee.get_data(), "S2: another top is another picture")
	var kaki := _dressed()
	kaki.set_id(&"bottom", &"kaki")
	check(AthleteHead.figure(art, kaki, 0, true).get_data() != in_tee.get_data(), "S2: and so is another bottom")
	var gown := _dressed()
	gown.set_id(&"top", &"grad_gown")
	var gown_kaki := gown.duplicate_look()
	gown_kaki.set_id(&"bottom", &"kaki")
	check_eq(AthleteHead.figure(art, gown, 0, true).get_data(), AthleteHead.figure(art, gown_kaki, 0, true).get_data(), "S2: a full-body top hides the bottom")
	check_eq(in_tee.get_size(), jersey.get_size(), "S2: in the same box as the jersey's figure")
	var skin_keys := catalog.skin_key
	var layer := (load(AthleteHead.OUTFIT_PATH % [&"top", &"tee"]) as Texture2D).get_image()
	var clash := false
	for y in layer.get_height():
		for x in layer.get_width():
			var c := layer.get_pixel(x, y)
			clash = clash or (c.a > 0.5 and Color(c.r, c.g, c.b) in Array(skin_keys))
	check(not clash and layer.get_size() == Vector2i(art.frame_size()), "S2: a layer is one frame and uses none of the skin's key colours")
	check(stage.athlete().outfit, "S2: the stage asks for the look's clothes")


func _test_wardrobe_sport() -> void:
	var screen := (load(WARDROBE) as PackedScene).instantiate() as WardrobeScreen
	screen.settings_path = "user://character_sync_ui_test.cfg"
	root.add_child(screen)
	await ticks(1)
	screen.open(_dressed(), "Quỳnh", &"major_se", true, [] as Array[ItemDefinition])
	screen.show_page(WardrobeScreen.Page.WARDROBE)
	await ticks(2)
	var stage := screen.find_child("Stage", true, false) as WardrobeStage
	var modes := stage.find_child("Modes", false, false) as Control
	check(modes != null and stage.get_global_rect().encloses(modes.get_global_rect()), "S2: Đi học / Thể thao on the stage")
	(modes.find_child("SportMode", false, false) as Button).button_pressed = true
	await ticks(1)
	check(stage.sport and stage.athlete().visible and not stage.doll().visible, "S2: Thể thao puts the athlete on the platform")
	check(not (screen.find_child("RotateLeft", true, false) as Control).visible, "S2: and hides the turn buttons")
	check_eq(stage.athlete().texture().get_image().get_data(), AthleteHead.figure(VersusArt.new(), _dressed(), 0, true).get_data(), "S2: wearing the look being tried")
	_check_sport_outfits(stage)
	for on: bool in [true, false]:
		stage.set_sport(on)
		await ticks(1)
		var mode := "Thể thao" if on else "Đi học"
		check(absf(modes.get_global_rect().get_center().x - stage.get_global_rect().get_center().x) <= 1.0, "S2: the two modes are centred on the stage (%s)" % mode)
		stage.show_look(_dressed(), "Quỳnh", 2, "Thủ khoa")
		await ticks(2)
		var tag_top := INF
		for label: Label in [stage.tag().get_node("Tag"), stage.tag().get_node("Title")]:
			check(label.visible, "S2: the tag shows its %s" % label.name)
			tag_top = minf(tag_top, label.get_global_rect().position.y)
		check(modes.get_global_rect().end.y <= tag_top, "S2: and stay clear of the name tag and its title (%s: %s, %s)" % [mode, modes.get_global_rect().end.y, tag_top])
	stage.set_sport(true)
	check_eq(stage.athlete().feet().y, float(WardrobeStage.PLATFORM_Y + 4), "S2: standing where the paperdoll stands")
	var hatless := _dressed()
	hatless.set_id(&"accessory", &"")
	stage.show_look(hatless, "Quỳnh", 2, "")
	check_eq(stage.athlete().texture().get_image().get_data(), AthleteHead.figure(VersusArt.new(), hatless, 0, true).get_data(), "S2: and changes at once with a try-on")
	(modes.find_child("SchoolMode", false, false) as Button).button_pressed = true
	await ticks(1)
	check(not stage.sport and stage.doll().visible and (screen.find_child("RotateLeft", true, false) as Control).visible, "S2: Đi học brings the doll and the turn buttons back")
	screen.queue_free()
	await ticks(1)
