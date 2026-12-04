extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/character_sync_test.gd
## The look a player made (AvatarLook, avatar_json) is the look every minigame screen shows. VersusArt.look_of: a seat's
## avatar_json gives its look, an empty one the seeded look_for(key), a bad one the defaults. Online basketball: the
## server keeps each person's avatar_json in the seat and sends it with `started` ("" for the computer); a screen
## dresses the other person in it, and a server that sends no looks still gives the seeded look. Head football and
## badminton: the computer wears one look, the same on the field and on the scoreboard. The scoreboard heads wear the
## look's glasses and hat, and keep the textures alive for the frame that draws them.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
const FOOTBALL := "res://scenes/minigames/head_football/football_versus.tscn"
const BADMINTON := "res://scenes/minigames/badminton/badminton_versus.tscn"
const VERSUS := "res://scenes/minigames/basketball/versus.tscn"


func run_tests() -> void:
	_test_look_of()
	await _test_online_basketball()
	await _test_football()
	await _test_badminton()


func _dressed() -> AvatarLook:
	var look := AvatarLook.new()
	look.set_id(&"hair_style", &"bun")
	look.set_id(&"hair_colour", &"hair_red")
	look.set_id(&"skin", &"skin_tan")
	look.set_id(&"glasses", &"glasses_round")
	look.set_id(&"accessory", &"santa_hat")
	return look


func _test_look_of() -> void:
	var look := _dressed()
	check(VersusArt.look_of(look.to_json(), "1:Bao Ngoc").equals(look), "look_of: an avatar_json gives that look")
	check(VersusArt.look_of("", "1:Bao Ngoc").equals(VersusArt.look_for("1:Bao Ngoc")), "an empty one the seeded look")
	check(VersusArt.look_of("{not json", "1:Bao Ngoc").equals(AvatarLook.new()), "a bad one the defaults")


func _test_online_basketball() -> void:
	var sent: Array = []
	var server := ServerMatch.new(PARAMS, &"friend_1v1", "UIT", "loc_basketball_court_1",
			func(peer: int, kind: StringName, payload: Array) -> void: sent.append([peer, kind, payload]))
	var theirs := _dressed()
	check(server.join(1, 11, "Minh Khoa"), "A joins")
	check(server.join(2, 22, "Bao Ngoc", theirs.to_json()), "B joins with its look")
	server.set_ready(1, true)
	server.set_ready(2, true)
	check(server.start(1), "The host starts")
	var started := sent.filter(func(row: Array) -> bool: return row[0] == 1 and row[1] == &"started")
	check_eq(started.size(), 1, "A is told the match started")
	var info: Dictionary = started[0][2][0]
	check_eq(Array(info.get("looks", [])), ["", theirs.to_json()], "with each seat's look (A joined without one)")

	server.peer_left(2)
	check(server.rejoin(3, 22), "B comes back on a new connection")
	var resumed := sent.filter(func(row: Array) -> bool: return row[0] == 3 and row[1] == &"started")
	check_eq(Array(resumed.back()[2][0].looks)[1], theirs.to_json(), "and the seat still has its look")

	var mine := AvatarLook.new()
	mine.set_id(&"hair_style", &"long")
	var screen := await _versus_screen(info, started[0][2][1], Array(info.looks), mine)
	check(screen.views[0].look().equals(mine), "A's own athlete wears A's look")
	check(screen.views[1].look().equals(theirs), "B's athlete on A's screen wears B's look")
	screen.free()
	var old := await _versus_screen(info, started[0][2][1], [], mine)
	check(old.views[1].look().equals(VersusArt.look_for("1:Bao Ngoc")), "An older server (no looks): B gets the seeded look")
	old.free()


func _versus_screen(info: Dictionary, snapshot: PackedByteArray, looks: Array, mine: AvatarLook) -> VersusScreen:
	var screen := (load(VERSUS) as PackedScene).instantiate() as VersusScreen
	root.add_child(screen)
	await ticks(1)
	screen.my_look = mine
	var client := MatchClient.new(PARAMS, int(info.team_size), int(info.seat), int(info.tick), snapshot)
	client.send_input = func(_first: int, _view: int, _packed: PackedInt32Array) -> void: pass
	screen.start_online(client, &"friend_1v1", PackedStringArray(info.names), PackedStringArray(looks))
	return screen


func _test_football() -> void:
	var screen := (load(FOOTBALL) as PackedScene).instantiate() as FootballVersusScreen
	root.add_child(screen)
	await ticks(1)
	screen.my_look = _dressed()
	screen.start(&"easy", 3)
	await ticks(2)
	var rival := VersusArt.look_for("football:%s" % screen.opponent)
	check(_same_dress(screen.pitch.athletes[0], _football_athlete(0, _dressed())), "Football: the player wears its look on the pitch")
	check(_same_dress(screen.pitch.athletes[1], _football_athlete(1, rival)), "the computer wears its seeded look on the pitch")
	_check_faces(screen.hud, rival, "Football")
	screen.free()


func _football_athlete(seat: int, look: AvatarLook) -> FootballAthlete:
	var athlete := FootballAthlete.new()
	athlete.setup(VersusArt.new(), seat, look)
	return athlete


func _test_badminton() -> void:
	var screen := (load(BADMINTON) as PackedScene).instantiate() as BadmintonVersusScreen
	root.add_child(screen)
	await ticks(1)
	screen.my_look = _dressed()
	screen.begin(&"normal", 4)
	await ticks(2)
	var rival := VersusArt.look_for("badminton:%s" % screen.level.rival_name)
	var expected := BadmintonAthlete.new()
	expected.setup(screen.court.art, 1, rival)
	check(_same_dress(screen.court.athletes[1], expected), "Badminton: the computer wears its seeded look")
	var mine := BadmintonAthlete.new()
	mine.setup(screen.court.art, 0, _dressed())
	check(_same_dress(screen.court.athletes[0], mine), "and the player its own")
	expected.free()
	mine.free()
	screen.free()


## The scoreboard heads are the looks' heads (AthleteHead: glasses and hat included; the player is dressed with both),
## held by the HUD so they outlive the frame that draws them.
func _check_faces(hud: VersusHudBase, rival: AvatarLook, label: String) -> void:
	var art := VersusArt.new()
	for team in 2:
		var face := hud._faces[team]
		var look := _dressed() if team == 0 else rival
		check(face != null and face.get_size() == Vector2(18, 20), "%s: scoreboard head %d is 18 x 20" % [label, team])
		check(face != null and face.get_image().get_data() == AthleteHead.small(art, look, team).get_image().get_data(),
				"%s: scoreboard head %d is that seat's look, the same as on the field" % [label, team])
	var bare := AthleteHead.small(art, AvatarLook.new(), 0).get_image().get_data()
	check(hud._faces[0] != null and hud._faces[0].get_image().get_data() != bare, "%s: the player's head shows its glasses and hat" % label)


## Two athletes (football or badminton) dressed alike: the same body and hair sheets, palette swap and headgear (the
## jersey, sheet 1, is the team's and turns with the athlete).
func _same_dress(a: Node2D, b: Node2D) -> bool:
	var sheets_a: Array = a.get(&"sheets")
	var sheets_b: Array = b.get(&"sheets")
	if sheets_a.size() != sheets_b.size():
		return false
	for i in sheets_a.size():
		var one := sheets_a[i] as Sprite2D
		var two := sheets_b[i] as Sprite2D
		if i == 1:
			continue
		if one.texture != two.texture:
			return false
		for key: StringName in [&"skin_to", &"hair_to"]:
			if (one.material as ShaderMaterial).get_shader_parameter(key) != (two.material as ShaderMaterial).get_shader_parameter(key):
				return false
	var gear_a: Array = (a.get(&"headgear") as Array).map(func(entry: Dictionary) -> Texture2D: return (entry.sprite as Sprite2D).texture)
	var gear_b: Array = (b.get(&"headgear") as Array).map(func(entry: Dictionary) -> Texture2D: return (entry.sprite as Sprite2D).texture)
	return gear_a == gear_b
