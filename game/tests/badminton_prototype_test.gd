extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/badminton_prototype_test.gd
## The badminton playtest scene (PD-074): its keys (no new physical key, PD-046), the flow setup → match → pause →
## result → again, the records kept on the device, the view following the match with the badminton art (the court
## set's table agrees with the match, the athletes' poses and rackets, the net's two layers), and that the feel never
## changes the match.

const SCREEN := preload("res://scenes/minigames/badminton/prototype.tscn")
const Page = BadmintonScreen.Page
const Phase = BadmintonMatch.Phase
const SETTINGS := "user://badminton_prototype_test.cfg"

var _bot: BadmintonAI
var _screen: BadmintonScreen


func run_tests() -> void:
	_bindings()
	_art_tables()
	await _art_on_court()
	await _words_on_court()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	physics_frame.connect(_drive)
	await _flow()
	await _input_edges()
	await _feel_leaves_the_match_alone()
	physics_frame.disconnect(_drive)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	check(true, "Ran to the end")


## Before each tick of the screen: a computer player holds seat 0's buttons, as a person's keys would.
func _drive() -> void:
	if _bot != null and is_instance_valid(_screen) and _screen.page == Page.LIVE and _screen.sim != null:
		_screen.pressed_between_ticks = _bot.decide(_screen.sim)


func _bindings() -> void:
	var others := {}
	for action in InputMap.get_actions():
		if String(action).begins_with("bd_") or String(action).begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				others[(event as InputEventKey).physical_keycode] = true
	for action: StringName in BadmintonScreen.ACTIONS:
		check(InputMap.has_action(action), "%s is an InputMap action" % action)
		var keys := InputMap.action_get_events(action)
		check(not keys.is_empty(), "%s has a key" % action)
		for event in keys:
			check(others.has((event as InputEventKey).physical_keycode), "%s uses a key the game already had (PD-046)" % action)
	check_eq(BadmintonScreen.ACTIONS.size(), 5, "Five actions: left, right, jump, one swing and the slide")
	for i in BadmintonScreen.ACTIONS.size():
		check_eq(1 << i, [BadmintonPlayer.Action.LEFT, BadmintonPlayer.Action.RIGHT, BadmintonPlayer.Action.JUMP, BadmintonPlayer.Action.SWING,
				BadmintonPlayer.Action.DASH][i], "%s is bit %d of the match's buttons" % [BadmintonScreen.ACTIONS[i], i])


## The art tables keep the match's geometry and every sprite they name loads.
func _art_tables() -> void:
	var art := BadmintonArt.new()
	check_eq(art.floor_y(), BadmintonMatch.FLOOR, "The court set stands on the match's floor")
	check_eq([float(art.court["net_x"]), float(art.court["net_top"]), float(art.court["net_depth"])],
			[BadmintonMatch.NET_X, BadmintonMatch.NET_TOP, BadmintonMatch.NET_DEPTH], "The drawn net is the match's net")
	check_eq(VersusArt.vector(art.court["back_lines"]), Vector2(BadmintonMatch.LINE_LEFT, BadmintonMatch.LINE_RIGHT), "The drawn back lines are the match's")
	check_eq(float(art.court["service_line"]), BadmintonMatch.SERVICE_LINE, "The drawn service lines are the match's")
	var net := art.part("net_back")
	check_eq(VersusArt.vector(net["position"]).y + float(net["tape_row"]), BadmintonMatch.NET_TOP, "The tape's top row is the height to clear")
	var missing := PackedStringArray()
	for layer: Dictionary in art.court["layers"]:
		if art.texture(str(layer["path"])) == null:
			missing.append(str(layer["id"]))
	for id: String in ["net_back", "net_front", "racket", "shuttle", "shuttle_shadow", "athlete_shadow", "fx_hit", "fx_dust", "fx_mark", "fx_arrow"]:
		if art.part_texture(id) == null:
			missing.append(id)
	check(missing.is_empty(), "Every sprite of the court set loads (%s)" % ", ".join(missing))
	check_eq(art.athlete_layers(1, &"ponytail", true).size(), 3, "An athlete is body, jersey and hair")
	for move: StringName in [&"idle", &"run", &"jump", &"serve", &"over", &"smash", &"under", &"net", &"slide", &"stun", &"celebrate"]:
		check(art.has_anim(move) and (art.anim(move)["racket"] as Array).size() == int(art.anim(move)["count"]), "%s has a racket frame for every pose" % move)
	check_eq([BadmintonArt.direction(Vector2.RIGHT), BadmintonArt.direction(Vector2.DOWN), BadmintonArt.direction(Vector2.LEFT), BadmintonArt.direction(Vector2.UP), BadmintonArt.direction(Vector2(1, -1))],
			[0, 4, 8, 12, 14], "Sixteen directions, clockwise from screen right")


## One tick of `sim` and of the view on it.
func _advance(court: BadmintonCourtView, sim: BadmintonMatch, left: int = 0, right: int = 0) -> void:
	sim.step(left, right)
	court.advance()


## The shuttle held at `rel` from seat 0's chest, seat 0 swinging until its racket meets it; the view follows.
func _struck(court: BadmintonCourtView, rel: Vector2, keys: int, jump_first: bool = false) -> BadmintonMatch:
	var sim := BadmintonMatch.new()
	sim.players[0].feet = Vector2(150, BadmintonMatch.FLOOR)
	sim.put_in_play(Vector2(400, 100), Vector2.ZERO, 1)
	court.bind(sim, true, false)
	if jump_first:
		for i in 12:
			sim.put_in_play(Vector2(400, 100), Vector2.ZERO, 1)
			_advance(court, sim, BadmintonPlayer.Action.JUMP if i == 0 else 0)
	for i in 14:
		sim.put_in_play(sim.players[0].chest() + rel, Vector2.ZERO, 1)
		_advance(court, sim, keys | (BadmintonPlayer.Action.SWING if i == 0 else 0))
		if sim.players[0].hit:
			break
	# A hard stroke holds the view for a moment (hitstop): let it show the contact.
	var held := court.hold > 0
	while court.hold > 0:
		court.advance()
	if held:
		court.advance()
	return sim


## The athletes take the badminton poses, the racket follows the hand and points at the shuttle on contact, and the
## net shakes when the shuttle meets it.
func _art_on_court() -> void:
	var court := BadmintonCourtView.new()
	root.add_child(court)
	await ticks(1)
	var serve := BadmintonMatch.new(BadmintonMatch.PARAMS, 0)
	court.bind(serve, true, false)
	_advance(court, serve)
	check_eq([court.athletes[0].stance, court.athletes[0].frame, court.athletes[1].stance], [&"serve", 0, &"idle"], "The server holds the shuttle out, the receiver stands ready")
	check_eq(court.shuttle_frame, 4, "The shuttle is held cork down")
	check(court.athletes[0].racket.texture != null and court.athletes[0].racket.region_rect.size == Vector2(80, 80), "The athlete carries the racket sprite")
	_advance(court, serve, BadmintonPlayer.Action.SWING)
	check_eq([court.athletes[0].stance, court.athletes[0].frame], [&"serve", 1], "A serve is struck underhand")
	var hand := court.art.anchor(&"serve", "hand", 1)
	check_eq(court.athletes[0].racket.position, hand - Vector2(40, 40), "The racket's grip is on the pose's hand")
	for i in 14:
		_advance(court, serve)
	check(absf(wrapf(court._vane - serve.velocity.angle(), -PI, PI)) < 0.35, "Struck feathers first, the shuttle flips and settles cork first within a quarter of a second")
	# [where the shuttle is from the chest, extra keys, jumping, the pose at contact, the stroke]
	for case: Array in [[Vector2(4, -50), 0, false, &"over", &"drive"], [Vector2(30, 26), 0, false, &"under", &"lift"],
			[Vector2(30, 26), BadmintonPlayer.Action.RIGHT, false, &"net", &"drop"], [Vector2(40, -30), 0, true, &"smash", &"jump_smash"]]:
		var sim := _struck(court, case[0], case[1], case[2])
		var athlete := court.athletes[0]
		check_eq([sim.last_shot, athlete.stance], [case[4], case[3]], "A %s shows the %s pose" % [case[4], case[3]])
		var reach := sim.hit_at - sim.players[0].feet - court.art.anchor(athlete.stance, "hand", athlete.frame)
		check_eq(athlete.racket_frame, BadmintonArt.direction(reach), "At contact the %s racket points at the shuttle" % case[4])
		check(court.flash_ticks > 0, "A %s sparks" % case[4])
	_racket_reaches(court)
	_smash_on_show(court)
	# A slide: the pose, the save, the stamina bar going down and grey, the red flash when the breath is gone.
	var save := BadmintonMatch.new()
	save.players[0].feet = Vector2(150, BadmintonMatch.FLOOR)
	var spot := Vector2(290, BadmintonMatch.FLOOR - 12)
	save.put_in_play(spot, Vector2.ZERO, 1)
	court.bind(save, true, false)
	var athlete := court.athletes[0]
	check(athlete.stamina_share == 1.0 and athlete.can_slide and athlete.stamina_colour() == BadmintonAthlete.STAMINA_COLOURS[0], "A fresh player's bar is full, in its colour")
	for i in save.params.slide_ticks:
		if save.last_hitter != 0:
			save.put_in_play(spot, Vector2.ZERO, 1)
		_advance(court, save, (BadmintonPlayer.Action.DASH | BadmintonPlayer.Action.RIGHT) if i == 0 else 0)
		if i == 0:
			check_eq([athlete.stance, athlete.frame], [&"slide", 0], "The dash key shows the slide")
	check_eq([save.last_shot, athlete.stance, athlete.frame], [&"save", &"slide", 1], "A save is made sliding low")
	check(court.audio.played.has(&"slide") and court.dust_ticks > 0, "The slide is heard, and raises dust")
	check(athlete.stamina_share < 0.7 and athlete.stamina_share > 0.6, "The bar shows what the slide cost (%.2f)" % athlete.stamina_share)
	save.players[0].stamina = save.params.slide_cost - 5.0
	_advance(court, save)
	check(not athlete.can_slide and athlete.stamina_colour() == BadmintonAthlete.STAMINA_LOW, "Too little for a slide: the bar is grey")
	var tired := BadmintonMatch.new()
	tired.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
	tired.players[0].stamina = 10.0
	court.bind(tired, true, false)
	_advance(court, tired, BadmintonPlayer.Action.DASH)
	check(court.athletes[0].tired_ticks > 0 and court.athletes[0].stamina_colour() == BadmintonAthlete.STAMINA_TIRED and court.audio.played.has(&"tired"),
			"A slide refused for want of breath flashes the bar red, and is heard")
	check_eq(court.callout, "MỆT!", "The player is told it is out of breath")
	var miss := BadmintonMatch.new()
	miss.put_in_play(Vector2(500, 60), Vector2.ZERO, 1)
	court.bind(miss, true, false)
	_advance(court, miss, BadmintonPlayer.Action.SWING)
	for i in 12:
		miss.put_in_play(Vector2(500, 60), Vector2.ZERO, 1)
		_advance(court, miss)
	check(court.audio.played.has(&"whiff"), "A swing through the air is heard")
	# Into the mesh: both layers of the net shake together, then rest.
	var netted := BadmintonMatch.new()
	netted.put_in_play(Vector2(BadmintonMatch.NET_X - 6, BadmintonMatch.NET_TOP + 12), Vector2(700, 0), 0)
	court.bind(netted, true, false)
	_advance(court, netted)
	check(court.net_shake > 0, "A shuttle in the mesh shakes the net")
	_advance(court, netted)
	check(court.net_frame != 0 and court.net_front.region_rect == court.art.part_region("net_front", court.net_frame), "The net's front layer shakes with the back one")
	for i in BadmintonCourtView.NET_SHAKE_TICKS:
		_advance(court, netted)
	check_eq(court.net_frame, 0, "The net comes to rest")
	check(court.get_children().find(court.net_front) > court.get_children().find(court.shuttle_node), "The near half of the net is drawn over the shuttle")
	court.queue_free()
	await ticks(1)


## Wherever around the player a stroke meets the shuttle, the racket drawn reaches it: a pose near it and, for the last
## few pixels, a lunge.
func _racket_reaches(court: BadmintonCourtView) -> void:
	var worst := 0.0
	var worst_at := ""
	for jumping: bool in [false, true]:
		for x in range(-20, 65, 12):
			for y in range(-60, 31, 10):
				var rel := Vector2(x, y)
				if rel.length() < 34.0 or rel.length() > 66.0:
					continue
				var sim := _struck(court, rel, 0, jumping)
				if not sim.players[0].hit:
					continue
				var athlete := court.athletes[0]
				var hand := athlete.to_position + court.art.anchor(athlete.stance, "hand", athlete.frame)
				var gap := sim.hit_at.distance_to(hand) - BadmintonAthlete.RACKET_LENGTH - BadmintonAthlete.STRINGS
				if gap > worst:
					worst = gap
					worst_at = "%s %s jumping %s" % [rel, athlete.stance, jumping]
	check(worst <= 10.0, "The racket on show reaches the shuttle it strikes (%.0f px short at most: %s)" % [worst, worst_at])


## A smash: the view holds on the contact and then shows all of the flight, a little faster, without a leap; its speed is
## told, feathers fly. With reduced motion it neither holds nor sheds feathers.
func _smash_on_show(court: BadmintonCourtView) -> void:
	for reduced: bool in [false, true]:
		var sim := BadmintonMatch.new()
		sim.players[0].feet = Vector2(150, BadmintonMatch.FLOOR)
		sim.put_in_play(Vector2(400, 100), Vector2.ZERO, 1)
		court.bind(sim, true, reduced)
		for i in 12:
			sim.put_in_play(Vector2(400, 100), Vector2.ZERO, 1)
			_advance(court, sim, BadmintonPlayer.Action.JUMP if i == 0 else 0)
		for i in 14:
			sim.put_in_play(sim.players[0].chest() + Vector2(40, -30), Vector2.ZERO, 1)
			_advance(court, sim, BadmintonPlayer.Action.SWING if i == 0 else 0)
			if sim.players[0].hit:
				break
		check_eq(sim.last_shot, &"jump_smash", "A smash off a jump")
		check(court.shown_shuttle.distance_to(sim.hit_at) <= sim.hit_speed / 60.0 + 1.0, "The contact is on show before the view holds")
		check_eq(court.hold > 0, not reduced, "Hitstop, unless motion is reduced")
		check_eq(court.feathers.size() > 0, not reduced, "Feathers too")
		check(court.callout_note == "%d km/h" % roundi(sim.hit_speed * BadmintonParams.KMH_PER_PX), "Its speed is told (%s)" % court.callout_note)
		var most := 0.0
		var step := sim.hit_speed / 60.0
		for i in 12:
			var before := court._to
			_advance(court, sim)
			if sim.phase != Phase.RALLY:
				break
			most = maxf(most, court._to.distance_to(before))
		check(most <= step * BadmintonCourtView.CATCH_UP + 1.0, "The shuttle is never seen to leap (%.0f px, %.0f a tick)" % [most, step])
		check(sim.phase != Phase.RALLY or court._to.distance_to(sim.shuttle) < 1.0, "And the view catches up with the match")


## What the court tells the player: why a swing missed, that it is about to play a touch, where the shuttle comes down
## (the net included), the drill's ring, and a save that turned into a point. None of it reaches the match.
func _words_on_court() -> void:
	var court := BadmintonCourtView.new()
	root.add_child(court)
	await ticks(1)
	for case: Array in [[Vector2(10, -230), Vector2.ZERO, "HỤT · Sớm"], [Vector2(-20, -55), Vector2(-900, -200), "HỤT · Muộn"],
			[Vector2(-120, -150), Vector2.ZERO, "HỤT · Ngoài tầm"], [Vector2(330, -200), Vector2(-100, -300), "HỤT"]]:
		for coached: int in [0, -1]:
			var sim := BadmintonMatch.new()
			sim.put_in_play(sim.players[0].chest() + case[0], case[1], 1)
			court.coached_seat = coached
			court.bind(sim, true, false)
			for i in 12:
				_advance(court, sim, BadmintonPlayer.Action.SWING if i == 0 else 0)
			check_eq(court.callout, case[2] if coached == 0 else "", "A missed swing is told why, to its player only")
	court.coached_seat = 0
	# The touch's word: held toward the net, feet down, the shuttle on its way.
	for case: Array in [[BadmintonPlayer.Action.RIGHT, true], [0, false], [BadmintonPlayer.Action.LEFT, false],
			[BadmintonPlayer.Action.RIGHT | BadmintonPlayer.Action.JUMP, false]]:
		var sim := BadmintonMatch.new()
		sim.put_in_play(sim.players[0].chest() + Vector2(40, -90), Vector2.ZERO, 1)
		court.bind(sim, true, false)
		for i in 4:
			_advance(court, sim, case[0])
		check_eq(court.touch_cue, case[1], "Keys %d: the touch's word is %s" % [case[0], "up" if case[1] else "not up"])
	var away := BadmintonMatch.new()
	away.put_in_play(Vector2(200, 100), Vector2(600, -300), 0)
	court.bind(away, true, false)
	_advance(court, away, BadmintonPlayer.Action.RIGHT)
	check(not court.touch_cue, "Not while the shuttle flies away")
	# The mark on the floor: a shuttle into the mesh drops on its own side.
	var netted := BadmintonMatch.new()
	netted.put_in_play(Vector2(220, 260), Vector2(700, 0), 0)
	court.bind(netted, true, false)
	_advance(court, netted)
	var mark := court._landing_x
	while netted.phase == Phase.RALLY:
		_advance(court, netted)
	check(mark < BadmintonMatch.NET_X and absf(mark - netted.landed_at.x) <= 2.0, "The mark counts the net (%.1f, %.1f)" % [mark, netted.landed_at.x])
	# The drill's ring.
	for shown: bool in [true, false]:
		var sim := BadmintonMatch.new()
		sim.put_in_play(sim.players[0].chest() + Vector2(20, -50), Vector2.ZERO, 1)
		court.show_reach = shown
		court.bind(sim, true, false)
		_advance(court, sim)
		check_eq(court.in_reach, shown, "The ring is only for the drill")
	court.show_reach = false
	# A save, then a stroke, then the point on the floor.
	for case: Array in [[[&"save", &"drive"], &"in", BadmintonCourtView.COUNTER_WORD], [[&"save"], &"in", "ĂN ĐIỂM!"],
			[[&"drive", &"drive"], &"in", "ĂN ĐIỂM!"], [[&"save", &"drive"], &"out", "RA NGOÀI!"]]:
		for seat in 2:
			var sim := BadmintonMatch.new()
			court.bind(sim, true, false)
			sim.event.emit(&"serve", seat)
			for shot: StringName in case[0]:
				sim.last_shot = shot
				sim.event.emit(&"hit", seat)
			sim.point_reason = case[1]
			sim.point_winner = seat
			sim.event.emit(&"point", seat)
			check_eq(court.callout, case[2], "%s then %s" % [case[0], case[1]])
			check_eq(sim.score, PackedInt32Array([0, 0]), "A word gives no point")
			sim.event.emit(&"serve", seat)
			sim.last_shot = &"drive"
			sim.event.emit(&"hit", seat)
			sim.point_reason = &"in"
			sim.event.emit(&"point", seat)
			check_eq(court.callout, "ĂN ĐIỂM!", "The next rally starts over")
	court.queue_free()
	await ticks(1)


func _open() -> BadmintonScreen:
	var screen := SCREEN.instantiate() as BadmintonScreen
	screen.settings_path = SETTINGS
	root.add_child(screen)
	_screen = screen
	return screen


func _button(name: String) -> Button:
	return _screen.get_node("%" + name) as Button


func _label(name: String) -> Label:
	return _screen.get_node("%" + name) as Label


## Runs the live match until it is over and the result is on show.
func _play_out(limit: int = 30000) -> void:
	var count := 0
	while _screen.page == Page.LIVE and count < limit:
		await physics_frame
		count += 1
	await process_frame


func _flow() -> void:
	var screen := _open()
	await ticks(2)
	check(screen.page == Page.SETUP and screen.get_node("%Setup").visible and not screen.get_node("%HUD").visible, "It opens on the setup card")
	check_eq(screen.rival.item_count, 4, "Practice and three levels to pick from")
	check(_label("Controls").text.contains("J") and _label("Controls").text.contains("A"), "The card tells the keys")
	check(_label("Records").text.contains("0/3 sao"), "No stars yet")
	check_eq(screen.court.athletes.size(), 2, "Two athletes stand on the court")
	# Practice: the other side stands still, the player serves with the real key.
	screen.rival.select(0)
	_button("Start").pressed.emit()
	await ticks(2)
	check(screen.page == Page.LIVE and screen.ai == null and screen.sim.phase == Phase.SERVE and screen.sim.server == 0, "Practice starts on the player's serve")
	check(_label("Status").text.contains("giao cầu"), "The HUD says how to serve")
	var seen := record(screen.sim.event)
	await tap_action(&"bd_swing")
	await ticks(2)
	check(seen.any(func(e: Array) -> bool: return e[0] == &"serve" and e[1] == 0), "The swing key serves")
	check(screen.court.shown_shuttle.distance_to(screen.sim.shuttle) < 30.0, "The view follows the shuttle")
	var before := screen.sim.players[0].feet.x
	var hold := InputEventAction.new()
	hold.action = &"bd_right"
	hold.pressed = true
	Input.parse_input_event(hold)
	await ticks(10)
	hold = InputEventAction.new()
	hold.action = &"bd_right"
	hold.pressed = false
	Input.parse_input_event(hold)
	check(screen.sim.players[0].feet.x > before + 10.0, "The run key moves the player")
	check(screen.court.athletes[0].position.distance_to(screen.sim.players[0].feet) < 6.0, "The athlete stands where the player is")
	# Pause and resume with Esc; the match waits.
	await tap_action(&"pause")
	check(screen.page == Page.PAUSED and _label("BreakHeading").text == "Tạm dừng" and _button("Continue").visible, "Esc pauses")
	var frozen := screen.sim.ticks
	await ticks(5)
	check_eq(screen.sim.ticks, frozen, "A paused match does not run")
	await tap_action(&"pause")
	check_eq(screen.page, Page.LIVE, "Esc resumes")
	_button("Pause").pressed.emit()
	_button("SetupButton").pressed.emit()
	await ticks(1)
	check_eq(screen.page, Page.SETUP, "The pause leads back to the setup card")
	# A whole match against the easy level, seat 0 played by a strong computer player.
	screen.rival.select(1)
	screen.next_seed = 5
	_bot = BadmintonAI.new(load("res://data/minigames/badminton/ai_hard.tres") as BadmintonAIParams, 0, 77)
	_button("Start").pressed.emit()
	await ticks(2)
	check(screen.ai != null and screen.level.level_id == &"easy" and screen.sim.phase == Phase.COUNTDOWN, "A match against the computer opens with the 3-2-1")
	check(_label("Banner").visible and _label("Score").text.contains(screen.level.rival_name), "The HUD counts down and names the rival")
	await _play_out()
	check(screen.page == Page.RESULT and screen.sim.phase == Phase.FINISHED, "The match ends on the result card")
	check_eq(screen.sim.winner, 0, "The strong seat won it")
	check(_label("BreakHeading").text == "Thắng!" and _label("FinalScore").text.begins_with(str(screen.sim.score[0])), "The card tells the result")
	check(screen.stars >= 1 and screen.stars == BadmintonScreen.stars_for(screen.sim) and _label("Stars").text == "%d/3 sao" % screen.stars, "And the stars")
	check(_label("Stats").text.contains("Hoàn hảo") and _label("Stats").text.contains(str(screen.sim.longest_rally)), "And the match's numbers")
	check(not _button("Continue").visible and _button("Replay").text == "Đấu lại", "Play again is offered")
	var settings := LocalSettings.new(SETTINGS)
	check_eq(int(settings.value(BadmintonScreen.SETTINGS_SECTION, "stars_easy", 0)), screen.stars, "The stars are kept on the device")
	check_eq(int(settings.value(BadmintonScreen.SETTINGS_SECTION, "longest_rally", 0)), screen.sim.longest_rally, "And the longest rally")
	check(screen.court.audio.played.has(&"hit") or screen.court.audio.played.has(&"lift") or screen.court.audio.played.has(&"smash"), "The strokes were heard")
	# Again, at once.
	var old := screen.sim
	_button("Replay").pressed.emit()
	await ticks(2)
	check(screen.page == Page.LIVE and screen.sim != old and screen.sim.score[0] == 0, "Play again starts a new match")
	_button("Pause").pressed.emit()
	_button("SetupButton").pressed.emit()
	await ticks(1)
	check(_label("Records").text.contains("%d/3 sao" % screen.stars), "The setup card shows the stars")
	_bot = null
	screen.queue_free()
	await ticks(2)


## Keys at the edges: let go and pressed again within a tick, and the window left with a key held.
func _input_edges() -> void:
	var screen := _open()
	await ticks(2)
	screen.rival.select(0)
	_button("Start").pressed.emit()
	await ticks(2)
	# In play: nothing flies, so a swing is only the key's.
	screen.sim.put_in_play(Vector2(500, -4000), Vector2.ZERO, 0)
	Input.action_press(&"bd_jump")
	await ticks(60)
	check(screen.sim.players[0].feet.y == BadmintonMatch.FLOOR, "A held jump key jumps once")
	screen.pressed_between_ticks = BadmintonPlayer.Action.JUMP
	await ticks(2)
	check(screen.sim.players[0].feet.y < BadmintonMatch.FLOOR, "Let go and pressed again within a tick, it jumps again")
	Input.action_release(&"bd_jump")
	for notice: int in BadmintonScreen.LEFT_NOTICES:
		Input.action_press(&"bd_right")
		Input.action_press(&"bd_swing")
		screen.pressed_between_ticks = BadmintonPlayer.Action.SWING
		screen.notification(notice)
		check(screen.page == Page.PAUSED and screen.pressed_between_ticks == 0, "Leaving the window pauses the match")
		check(not Input.is_action_pressed(&"bd_right") and not Input.is_action_pressed(&"bd_swing"), "And lets go of every key")
		screen._resume()
		await ticks(2)
		check(screen.sim.players[0].swing_tick == 0 and screen.sim.players[0].previous == 0, "Nothing is held or swung on coming back")
	screen.show_setup()
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check_eq(screen.page, Page.SETUP, "Off the court there is nothing to pause")
	screen.queue_free()
	await ticks(2)


## The same match with the feel on and with reduced motion: hitstop, shake and slow motion never reach the match, and
## every frame of play is a tick of it up to its last.
func _feel_leaves_the_match_alone() -> void:
	var results: Array = []
	for reduced: bool in [false, true]:
		var screen := _open()
		await ticks(2)
		screen.rival.select(1)
		(screen.get_node("%Reduced") as CheckButton).button_pressed = reduced
		screen.next_seed = 9
		_bot = BadmintonAI.new(load("res://data/minigames/badminton/ai_hard.tres") as BadmintonAIParams, 0, 31)
		_button("Start").pressed.emit()
		await ticks(1)
		check_eq(screen.court.reduced_motion, reduced, "Reduced motion reaches the court")
		var frames := 0
		while screen.sim.phase != Phase.FINISHED and frames < 30000:
			var before := screen.sim.ticks
			await physics_frame
			await process_frame
			frames += int(screen.sim.ticks == before)
		check_eq(frames, 0, "No frame of play is skipped: the keys answer at one pace")
		await _play_out()
		results.append([screen.sim.score, screen.sim.ticks, screen.sim.stats[0], screen.sim.stats[1], screen.sim.longest_rally])
		_bot = null
		screen.queue_free()
		await ticks(2)
	check(results[0] == results[1], "The feel does not change the match (%s against %s)" % [results[0], results[1]])
