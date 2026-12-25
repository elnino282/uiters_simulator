extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/side_view_test.gd
## G8R (PD-059, art v02): the side-view match screen. The match's geometry equals the court set's; a point (x, z) is
## drawn at (x, floor_y − z); every pose maps to an animation whose action-timed frames line up with the simulation;
## a mirrored athlete wears the jersey's left sheet; the player's look reaches the athlete; the held ball sits at the
## frame's hand anchor; the ball draws behind the hoops' front halves; the HUD shows the clock, the period, the Siêu
## ném bars, the shot meter, the words on events and the countdown; the feel (hitstop, shake) never changes the match.

const SCENE := "res://scenes/minigames/basketball/versus.tscn"
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const FEEL: VersusFeel = preload("res://data/minigames/basketball/versus_feel.tres")
const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
## Every name MatchSim.pose_of() can give.
const POSES: Array[StringName] = [&"idle", &"run", &"dribble", &"jump", &"shoot_charge", &"shoot", &"fake", &"dunk",
		&"steal", &"block", &"dash", &"super", &"stun", &"celebrate", &"stance", &"land"]
const DT := 1.0 / 60.0

var art := VersusArt.new()


func run_tests() -> void:
	_test_geometry()
	_test_pose_map()
	_test_layers_and_looks()
	await _test_screen()
	await _test_events()
	await _test_feel_keeps_the_match()
	await _test_defence_words()
	await _test_reduced_motion()
	await _test_court_redraws()
	check(true, "Ran to the end")


func _screen(rng_seed: int, look: AvatarLook = null) -> VersusScreen:
	var screen := (load(SCENE) as PackedScene).instantiate() as VersusScreen
	screen.my_look = look
	root.add_child(screen)
	screen.set_physics_process(false)
	screen.start(&"npc_1v1", &"normal", rng_seed)
	return screen


func _step(screen: VersusScreen, count: int) -> void:
	for i in count:
		screen._physics_process(DT)


func _test_geometry() -> void:
	var court := art.court
	var rims: Array = court.rim_centres
	check_eq([PARAMS.rim_x(-1), PARAMS.rim_x(1)], [float(rims[0][0]), float(rims[1][0])], "Rims: MatchParams and side_court_v02.json agree on x")
	check_eq(PARAMS.ball.rim_z, float(court.rim_height), "Rims: the same height above the floor")
	check_eq(art.floor_y() - PARAMS.ball.rim_z, float(rims[0][1]), "Rims: drawn on the art's rim row")
	check_eq(PARAMS.ball.rim_radius, float(court.rim_half_width), "Rims: the same half width")
	check_eq(PARAMS.three_point_distance, float(court.three_point_distance), "The three-point distance matches the painted line")
	check_eq([PARAMS.min_x(), PARAMS.max_x(), PARAMS.court_centre_x], [float(court.court_x[0]), float(court.court_x[1]), float(court.court_centre_x)], "The floor's ends and centre match")
	check_eq(art.floor_y(), 316.0, "The floor row is 316")
	check_eq(art.to_screen(100.0, 0.0), Vector2(100, 316), "Projection: a point on the floor is on the floor row")
	check_eq(art.to_screen(250.0, 40.0), Vector2(250, 276), "Projection: z pixels up is z rows higher")
	var hud: Dictionary = court.hud_calm
	check(int(hud.top[1]) >= 44 and int(hud.bottom[0]) <= 337, "The HUD bands fit the art's calm zones")


func _test_pose_map() -> void:
	for pose in POSES:
		var entry: Dictionary = FEEL.pose_anims.get(pose, {})
		var anim_name := StringName(entry.get("anim", &""))
		check(art.has_anim(anim_name), "Pose %s plays animation %s of the sheet" % [pose, anim_name])
		var count := int(art.anim(anim_name).get("count", 0))
		var frames: Array = entry.get("frames", [])
		check(not frames.is_empty() and frames.all(func(f: Variant) -> bool: return int(f) >= 0 and int(f) < count), "Pose %s shows frames inside its animation (%s of %d)" % [pose, frames, count])
		check(StringName(entry.get("clock", &"")) in [&"loop", &"ticks", &"air"], "Pose %s has a known clock" % pose)
		if entry.get("clock") == &"ticks":
			check_eq((entry.ticks as Array).size(), frames.size(), "Pose %s: one start tick per frame" % pose)
	check_eq(FEEL.pose_anims.shoot_charge.anim, &"shoot", "shoot_charge plays the shot's first frames (no row of its own)")
	check_eq(FEEL.pose_anims.shoot_charge.frames, [0, 1], "shoot_charge: the dip and the rise")
	check_eq(FEEL.pose_anims.shoot.frames, [2, 3], "shoot: the release and the follow-through")
	# The frames that matter land on the simulation's ticks.
	check(int(FEEL.pose_anims.shoot_charge.ticks[1]) < roundi(PARAMS.jump_velocity / PARAMS.jump_gravity * 60.0), "A jump with the ball rises before the top of the jump (G8T)")
	check_eq(int(FEEL.pose_anims.steal.ticks[1]), PARAMS.steal_active_tick, "The lunge reaches on the steal's active tick")
	check(int(FEEL.pose_anims.dunk.ticks.back()) < PARAMS.dunk_ticks, "The slam frame shows before the dunk scores")
	check(int(FEEL.pose_anims.super.ticks.back()) < PARAMS.super_ticks, "The super shot's release frame shows before the ball leaves")
	check(int(FEEL.pose_anims.dash.ticks.back()) < PARAMS.dash_ticks, "The dash's last frame shows within the dash")
	check(int(FEEL.pose_anims.fake.ticks.back()) <= 12, "The fake's frames all show within a short hold of S")


func _test_layers_and_looks() -> void:
	for team in 2:
		var right := art.athlete_layers(team, &"long", false)
		var left := art.athlete_layers(team, &"long", true)
		check_eq(right.size(), 3, "Team %d: body, jersey and hair" % team)
		check(not right[1].resource_path.ends_with("_mirror.png") and left[1].resource_path.ends_with("_mirror.png"), "Team %d: facing left wears the jersey's left sheet" % team)
		check(right[2].resource_path.ends_with("hair_long.png"), "Team %d: the look's hair style" % team)
	check(art.athlete_layers(0, &"no_such_style", false)[2].resource_path.ends_with("hair_short.png"), "An unknown hair style falls back to the default")
	var look := AvatarLook.new()
	look.set_id(&"skin", &"skin_tan")
	look.set_id(&"hair_colour", &"hair_red")
	var material := VersusArt.swap_material(look)
	check(material.shader.resource_path.ends_with("paperdoll_swap.gdshader"), "The athletes use the paperdoll's palette swap")
	check_eq(material.get_shader_parameter(&"skin_from"), CATALOG.skin_key, "with the paperdoll's skin key")
	check_eq(material.get_shader_parameter(&"skin_to"), CATALOG.find(&"skin", &"skin_tan").ramp, "recoloured to the look's skin")
	check_eq(material.get_shader_parameter(&"hair_to"), CATALOG.find(&"hair_colour", &"hair_red").ramp, "and hair")
	check(VersusArt.look_for("1:Gia Huy").equals(VersusArt.look_for("1:Gia Huy")), "A computer player's look is the same every time")


func _test_screen() -> void:
	var look := AvatarLook.new()
	look.set_id(&"hair_style", &"bun")
	var screen := _screen(42, look)
	await ticks(1)
	var sim := screen.sim
	var me := screen.views[0]
	check(me.look().equals(look) and me.is_local and me.display_name == "Bạn", "The player's athlete wears the player's look")
	check(not screen.views[1].look().equals(look) and screen.views[1].display_name == "Gia Huy", "The computer player has a look and a name of its own")
	check(screen.views[0].material is ShaderMaterial, "and is recoloured by its own material")
	# The hat and glasses are drawn in _draw from textures the view holds: one loaded inside _draw and dropped when
	# it returns is freed before the frame renders, and the head came out as a white box (live site, 2026-11-28).
	var gear := AvatarLook.new()
	gear.set_id(&"accessory", &"helmet_uit")
	gear.set_id(&"glasses", &"glasses_square")
	var geared := _screen(43, gear)
	await ticks(1)
	var held: Array[Array] = geared.views[0]._headgear
	check(held.size() == 2 and held.all(func(e: Array) -> bool: return e[0] is Texture2D and (e[0] as Texture2D).get_rid().is_valid()),
			"The player's athlete holds its hat and glasses textures for drawing")
	check(geared.views[1]._headgear.is_empty(), "the computer player wears none")
	geared.queue_free()
	# Draw order: court and back hoops, shadows, athletes, ball, front hoops, effects; then the HUD.
	var world := screen.world
	var order := [screen.court_back, screen.shadows, screen.athletes, screen.ball_view, screen.court_front, screen.fx].map(func(n: Node) -> int: return n.get_index())
	check(order == [0, 1, 2, 3, 4, 5] and world.get_index() < screen.hud.get_index(), "Back to front: court, shadows, athletes, ball, hoop fronts, effects, then the HUD (%s)" % [order])
	check_eq(screen.court_front.layer, SideCourt.Layer.FRONT, "The front node draws the rims' near halves and nets: the ball passes behind them")
	check(screen.court_back.layer == SideCourt.Layer.BACK, "and the back node the boards")

	# The countdown of the first inbound, then the start.
	check_eq(screen.hud.countdown(), "3", "The first inbound counts down from 3")
	_step(screen, PARAMS.inbound_ticks / 3 + 1)
	check_eq(screen.hud.countdown(), "2", "then 2")
	_step(screen, PARAMS.inbound_ticks / 3)
	check_eq(screen.hud.countdown(), "1", "then 1")
	_step(screen, PARAMS.inbound_ticks)
	check(sim.rules.phase == MatchRules.Phase.LIVE and screen.hud.countdown().is_empty() and screen.hud.banner() == "Bắt đầu!", "and says Bắt đầu! when the ball is live")

	# Projection of the athletes.
	var athlete := sim.athletes[0]
	_step(screen, 1)
	check_eq(me.position, Vector2(roundf(athlete.pos.x), 316), "Standing, the athlete's feet are on the floor row")
	athlete.z = 30.0
	screen._refresh()
	check_eq(me.position.y, 286.0, "30 px up, it is drawn 30 rows higher")
	athlete.z = 0.0
	athlete.facing = Vector2.LEFT
	screen._refresh()
	check(me.mirrored(), "Facing left mirrors the sprite")
	var hand := art.anchor(me.current_frame()[0], "hand", me.current_frame()[1])
	check_eq(me.anchor_point("hand"), me.position + Vector2(-hand.x, hand.y), "and the hand anchor with it")

	# The held ball at the frame's hand anchor: in a jump shot exactly there, dribbling between the hand and the floor.
	sim.athletes[1].pos = Vector2(40, 0)
	athlete.pos = Vector2(480, 0)
	sim._give(athlete)
	var lowest := 9999.0
	var highest := -9999.0
	for i in 40:
		_step(screen, 1)
		lowest = minf(lowest, screen.ball_view.position.y)
		highest = maxf(highest, screen.ball_view.position.y)
		if i % 10 == 0:
			check(absf(screen.ball_view.position.x - me.anchor_point("hand").x) <= 0.5, "Dribbling, the ball stays under the hand (tick %d)" % i)
	check(highest >= 316.0 - 7.5 * FEEL.ball_scale - 1.5 and lowest <= me.anchor_point("hand").y + 2.0, "The dribble bounces between the hand and the floor (%d to %d)" % [lowest, highest])
	var intents: Array[Intent] = [Intent.new(), Intent.new()]
	intents[0].buttons = Intent.THROW
	screen.inputs[0] = _Fixed.new(intents[0])
	screen.inputs[1] = _Fixed.new(Intent.new())
	_step(screen, 10)
	check_eq(me.pose, &"shoot_charge", "Holding J shows the shot's wind-up (G8T-2)")
	check_eq(me.current_frame(), [&"shoot", 1], "a few ticks up: the rise")
	check_eq(screen.ball_view.position, me.anchor_point("hand").round(), "In the shot the ball is at the frame's hand anchor")
	check(screen.hud.meter_shown(), "The shot meter shows over the player's athlete")

	# The HUD: clock, overtime, Siêu ném bars.
	sim.rules.ticks_left = 42 * 60
	athlete.energy = PARAMS.energy_max / 2.0
	sim.athletes[1].energy = PARAMS.energy_max
	screen._refresh()
	check_eq([str(screen.get_node("%WinLabel").get(&"text")), str(screen.get_node("%Period").get(&"text"))], ["0:42", "Hiệp 1"], "The clock reads 0:42 in Hiệp 1")
	check(is_equal_approx(screen.hud.energy(0), 0.5) and is_equal_approx(screen.hud.energy(1), 1.0), "The Siêu ném bars show each side's energy")
	check_eq([screen.hud.energy_label(0), screen.hud.energy_label(1)], ["Siêu ném", "Siêu ném"], "A full bar of the other side only glows")
	athlete.energy = PARAMS.energy_max
	screen._refresh()
	check_eq(screen.hud.energy_label(0), "SIÊU NÉM sẵn sàng · I", "The player's full bar says Siêu ném is ready")
	var board := (screen.get_node("%Scoreboard") as Control).get_rect()
	var left := screen.hud.panel_rect(0)
	var right := screen.hud.panel_rect(1)
	check(left.end.x == board.position.x and right.position.x == board.end.x and left.end.y == board.end.y and right.end.y == board.end.y, "The bars sit beside the scoreboard, bottom-aligned (%s %s %s)" % [left, board, right])
	check(screen.hud.bar_rect(0).size == Vector2(96, 6) and left.position.x >= 0.0 and right.end.x <= 640.0, "Each bar is 96 x 6 and on screen")
	check(board.position.y == 4.0 and board.end.y <= 44.0, "The scoreboard stays in the calm band at the top (%s)" % board)
	sim.rules.overtime = 1
	sim.rules.ticks_left = 15 * 60
	screen._refresh()
	check_eq([str(screen.get_node("%WinLabel").get(&"text")), str(screen.get_node("%Period").get(&"text"))], ["0:15", "Hiệp phụ"], "In an overtime it says Hiệp phụ")
	check(not (screen.get_node("%OnlineChip") as Control).visible and (screen.get_node("%Hints") as Control).visible, "Offline: no ping chip, the key strip shows")
	var hints := (screen.get_node("%Hints") as Control).get_global_rect()
	check(hints.position.y >= 336.0 and hints.end.y <= 360.0, "The key strip stays in the calm band at the bottom (%s)" % hints)
	screen.queue_free()
	await ticks(1)


func _test_events() -> void:
	var screen := _screen(7)
	await ticks(1)
	var sim := screen.sim
	_step(screen, PARAMS.inbound_ticks + 2)
	var rest := screen.court_front.net_frame(1)
	for case: Array in [[&"block", "CHẶN!"], [&"steal", "CƯỚP!"], [&"dunk", "ÚP RỔ!"], [&"super", "SIÊU NÉM!"]]:
		sim.event.emit(sim.tick, case[0], 1, 0)
		check(case[1] in screen.hud.words(), "%s pops up %s" % [case[0], case[1]])
	check(screen.shake_left > 0, "A dunk and a block shake the court")
	check(screen.hitstop_left > 0, "A block holds the court's drawing for a moment")
	sim.event.emit(sim.tick, &"score", 0, 3)
	check("+3" in screen.hud.words(), "A basket pops up its points")
	check(screen.fx.live_count(&"burst") == 1, "with the score burst under the rim")
	_step(screen, FEEL.block_hitstop_ticks + 1)
	check(screen.court_front.net_frame(1) != rest and screen.court_front.net_frame(-1) == rest, "and swishes the net of the hoop it went through")
	_step(screen, 60)
	check_eq(screen.court_front.net_frame(1), rest, "The net comes to rest")
	check(screen.hud.words().is_empty(), "and the words are gone")
	sim.event.emit(sim.tick, &"overtime", 1, 0)
	check_eq(screen.hud.banner(), "Hiệp phụ!", "An overtime starts with Hiệp phụ!")
	sim.event.emit(sim.tick, &"over", 0, 0)
	check_eq(screen.hud.banner(), "Hết giờ!", "The end says Hết giờ!")
	# G8T-3: the stamina bar under each name tag, red for a moment after a refused dash; the meter of a shot from the air.
	var tag := screen.views[0].tag_rect()
	var bar := screen.views[0].stamina_rect()
	check(is_equal_approx(bar.position.y, tag.end.y) and absf(bar.get_center().x - tag.get_center().x) <= 1.0, "The stamina bar sits under the name tag")
	check_eq(screen.views[0].stamina_colour(), AthleteView.TEAM_COLOURS[0], "full, in the team colour")
	sim.athletes[0].stamina = PARAMS.dash_cost - 1.0
	check_eq(screen.views[0].stamina_colour(), AthleteView.STAMINA_LOW, "grey when too low to dash")
	sim.event.emit(sim.tick, &"tired", 0, 0)
	check(screen.views[0].tired_ticks > 0 and screen.views[0].stamina_colour() == AthleteView.STAMINA_TIRED, "and red after a refused dash")
	sim.athletes[0].stamina = PARAMS.stamina_max
	sim._give(sim.athletes[0])
	sim.athletes[0].action = AthleteState.Action.AIR_SHOT
	sim.athletes[0].action_tick = 10
	screen._refresh()
	check(screen.hud.meter_shown(), "The shot meter shows for a shot from the air")
	sim.athletes[0].action = AthleteState.Action.FREE
	# Dust when someone lands.
	var athlete := sim.athletes[1]
	athlete.z = 20.0
	screen._refresh()
	athlete.z = 0.0
	screen._refresh()
	check(screen.fx.live_count(&"dust") >= 1, "Dust flies where an athlete lands")
	screen.queue_free()
	await ticks(1)


## Two screens play the same match; one is shaken and held again and again. The matches stay byte for byte equal.
func _test_feel_keeps_the_match() -> void:
	var calm := _screen(99)
	var shaken := _screen(99)
	await ticks(1)
	for screen in [calm, shaken]:
		screen.inputs[0] = AIInput.new(load("res://data/minigames/basketball/ai_hard.tres"), 0, 5)
		screen.inputs[1] = AIInput.new(load("res://data/minigames/basketball/ai_hard.tres"), 1, 6)
	var held_view := Vector2.ZERO
	var held_ok := true
	for tick in 900:
		if tick % 40 == 0:
			shaken.hitstop(FEEL.block_hitstop_ticks)
			shaken.shake(FEEL.dunk_shake, FEEL.dunk_shake_ticks)
			held_view = shaken.views[0].position
		calm._physics_process(DT)
		shaken._physics_process(DT)
		if tick % 40 > 0 and tick % 40 < FEEL.block_hitstop_ticks:
			held_ok = held_ok and shaken.views[0].position == held_view
	check(held_ok, "A hitstop holds the drawing")
	check_eq(shaken.sim.tick, calm.sim.tick, "but the match keeps its pace")
	check(shaken.sim.snapshot() == calm.sim.snapshot(), "and stays byte for byte the same match (score %s)" % [calm.sim.rules.score])
	calm.queue_free()
	shaken.queue_free()
	await ticks(1)


## An input source that always gives the same Intent.
class _Fixed:
	var intent_value: Intent

	func _init(value: Intent) -> void:
		intent_value = value

	func intent(_sim: MatchSim) -> Intent:
		return intent_value


## A defence that went wrong says so too, on a quieter plate than a good play.
func _test_defence_words() -> void:
	var screen := _screen(7)
	await ticks(1)
	_step(screen, PARAMS.inbound_ticks + 2)
	screen.sim.event.emit(screen.sim.tick, &"whiff", 0, 0)
	check("CƯỚP HỤT!" in screen.hud.words(), "A lunge that reaches nobody says CƯỚP HỤT!")
	screen.sim.event.emit(screen.sim.tick, &"bait", 1, 0)
	check("BỊ BẮT BÀI!" in screen.hud.words() and not "BẮT BÀI!" in screen.hud.words(), "The player who bit on a fake reads BỊ BẮT BÀI!")
	_step(screen, 90)
	screen.sim.event.emit(screen.sim.tick, &"bait", 0, 1)
	check("BẮT BÀI!" in screen.hud.words() and not "BỊ BẮT BÀI!" in screen.hud.words(), "and the player whose fake worked BẮT BÀI!")
	screen.queue_free()
	await ticks(1)


## Giảm chuyển động (the settings' switch): nothing shakes, holds or slows down, the words stay, and the match is the same.
func _test_reduced_motion() -> void:
	var path := "user://test_side_view_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var settings := LocalSettings.new(path)
	settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, true)
	var screen := (load(SCENE) as PackedScene).instantiate() as VersusScreen
	screen.settings = settings
	root.add_child(screen)
	screen.set_physics_process(false)
	screen.start(&"npc_1v1", &"normal", 99)
	var full := _screen(99)
	await ticks(1)
	check(screen.hud.reduced_motion and not full.hud.reduced_motion, "Giảm chuyển động is read from the settings; without it all moves")
	_step(screen, PARAMS.inbound_ticks + 2)
	_step(full, PARAMS.inbound_ticks + 2)
	for kind: StringName in [&"block", &"dunk"]:
		screen.sim.event.emit(screen.sim.tick, kind, 1, 0)
		full.sim.event.emit(full.sim.tick, kind, 1, 0)
	check(full.shake_left > 0 and full.hitstop_left > 0, "(a block and a dunk shake and hold the court)")
	check(screen.shake_left == 0 and screen.hitstop_left == 0, "Reduced: neither")
	check("CHẶN!" in screen.hud.words() and "ÚP RỔ!" in screen.hud.words(), "The words are still there")
	for i in 300:
		_step(screen, 1)
		while full.sim.tick < screen.sim.tick:
			_step(full, 1)
	check(screen.sim.snapshot() == full.sim.snapshot(), "and the match is byte for byte the same")
	screen.queue_free()
	full.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The court draws again only when the trees sway or a net changes: every tick, what was drawn last is the picture now.
func _test_court_redraws() -> void:
	var courts: Array[SideCourt] = []
	var drawn: Array[Array] = []
	var seen: Array[Array] = []
	for layer: SideCourt.Layer in [SideCourt.Layer.BACK, SideCourt.Layer.FRONT]:
		var court := SideCourt.new()
		court.layer = layer
		root.add_child(court)
		court.setup(art, FEEL)
		var shown: Array = []
		court.draw.connect(func() -> void:
			shown.assign([floori(court._ticks / (FEEL.tree_sway_seconds * 60.0)), court.net_frame(-1), court.net_frame(1)]))
		courts.append(court)
		seen.append(shown)
		drawn.append(record(court.draw))
	await ticks(1)
	drawn[0].clear()
	drawn[1].clear()
	var fresh := true
	var frames := {}
	for i in 180:
		if i == 20:
			courts[1].swish(1)
		elif i == 28:
			courts[1].swish(-1)
		courts[0].advance()
		courts[1].advance()
		await ticks(1)
		fresh = fresh and seen[0][0] == floori(courts[0]._ticks / (FEEL.tree_sway_seconds * 60.0))
		fresh = fresh and seen[1].slice(1) == [courts[1].net_frame(-1), courts[1].net_frame(1)]
		frames[courts[1].net_frame(1)] = true
	check(fresh and frames.size() > 1, "In every tick the court on screen has the current tree and net frames (net %s)" % [frames.keys()])
	check(drawn[0].size() >= 1 and drawn[0].size() <= 6 and drawn[1].size() >= 2 and drawn[1].size() <= 20,
			"with few redraws in 180 ticks (back %d, front %d)" % [drawn[0].size(), drawn[1].size()])
	for court in courts:
		court.free()
