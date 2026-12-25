extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/boot_order_test.gd
## The boot splash is drawn before the game's scripts compile (PD-071, PD-113). A suite of its own that names no class of
## the game: what a script names is compiled with it, so in any other suite the shell would be loaded from the start.

const SPLASH := "res://scenes/boot/splash.tscn"
const SHELL := "res://scripts/main/game_shell.gd"
const NET_CLIENT := "res://scripts/net/net_client.gd"
const SETTINGS := "user://test_boot_order.cfg"


func run_tests() -> void:
	var packed := load(SPLASH) as PackedScene
	check(not _compiled(), "Loading the splash compiles neither the shell nor the network client")
	await _test_android(packed)
	await _test_web(packed)
	await _test_enter_game()
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _compiled() -> bool:
	return ResourceLoader.has_cached(SHELL) or ResourceLoader.has_cached(NET_CLIENT)


func _mount(packed: PackedScene, properties: Dictionary) -> Control:
	var splash := packed.instantiate() as Control
	splash.set(&"settings_path", SETTINGS)
	splash.set(&"probe_url", "")
	splash.set(&"handle_navigation", false)
	for key: String in properties:
		splash.set(key, properties[key])
	root.add_child(splash)
	return splash


func _test_android(packed: PackedScene) -> void:
	var splash := _mount(packed, {"is_android": true})
	await ticks(3)
	check(int(splash.get(&"voice_plays")) == 1 and not _compiled(), "Android: the logo and the voice start with nothing of the game loaded")
	splash.free()


func _test_web(packed: PackedScene) -> void:
	var splash := _mount(packed, {"is_web": true, "opening_done": func() -> bool: return true})
	var prompt := splash.get_node("%Prompt") as Label
	await process_frame
	check(not _compiled(), "Web: the first frame is drawn before the shell loads")
	check(int(splash.get(&"logo_block")) == 1 and prompt.visible and prompt.text == "Đang khởi động…", "with the logo and the loading page's last line")
	await ticks(3)
	check(_compiled(), "The shell is loaded right after it")
	check(prompt.text == "NHẤN ĐỂ BẮT ĐẦU", "and only then the splash asks for a press")
	splash.free()


## The title hands the shell over without naming its classes, so nothing but this check sees a renamed property.
func _test_enter_game() -> void:
	const ADDRESS := "ws://127.0.0.1:1"  # nothing answers there
	ProjectSettings.set_setting("uiters/network/server_url", ADDRESS)
	(load("res://scripts/ui/title_screen.gd") as GDScript).call(&"enter_game", self)
	await ticks(3)
	var game := current_scene
	check(game != null and game.scene_file_path == "res://scenes/main/game.tscn", "Bắt đầu goes into the game")
	check(game.get(&"campus_audio").get(&"web_gate") == false, "with the sound unlocked by the press")
	check_eq(game.get_node("Net").get(&"server_url"), ADDRESS, "and the server's address")
	game.queue_free()
	await ticks(1)
