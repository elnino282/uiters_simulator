extends SceneTree
## Renders the themed UI scenes at 640x360 over a flat backdrop (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_ui_preview.gd -- --out ../docs/art/ui_font_test
## Writes ui_theme_preview_1x.png and ui_theme_preview_2x.png, showing the quest HUD, prompt, dialogue box
## and the four button states. The longest stacked-mark strings are used so clipping would be visible.

const HUD_SCENE: PackedScene = preload("res://scenes/ui/quest_hud.tscn")
const PROMPT_SCENE: PackedScene = preload("res://scenes/ui/interaction_prompt.tscn")
const BOX_SCENE: PackedScene = preload("res://scenes/ui/dialogue_box.tscn")
const BACKDROP := Color("71936b")


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else "../docs/art/ui_font_test"
	out_dir = ProjectSettings.globalize_path("res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 360)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(viewport)
	var ui := Control.new()
	ui.size = Vector2(640, 360)
	viewport.add_child(ui)
	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP
	backdrop.size = ui.size
	ui.add_child(backdrop)

	var hud := HUD_SCENE.instantiate() as Label
	ui.add_child(hud)
	hud.text = "Nhiệm vụ: Ngày đầu đến trường\n• Đến Ẩ Ỗ ợ ữ Ặ ệ Tòa A"
	hud.show()

	var prompt := PROMPT_SCENE.instantiate() as Label
	ui.add_child(prompt)
	prompt.text = "[E] Nói chuyện với Bình"
	prompt.show()

	var box := BOX_SCENE.instantiate() as Control
	ui.add_child(box)
	(box.get_node("%Speaker") as Label).text = "Bình"
	(box.get_node("%Hint") as Label).text = "[E] tiếp (1/3)"
	(box.get_node("%Text") as Label).text = "Ỗ Ẩ Ặ: Chào bạn! Mình là An, tình nguyện viên đón tân sinh viên hôm nay. Bạn thử đi tới trước Tòa A rồi tìm Bình nhé, gặp ợ ữ."
	box.show()

	var states: Array[Button] = []
	for i in 4:
		var button := Button.new()
		button.text = ["Thường", "Focus", "Nhấn", "Khóa"][i]
		button.position = Vector2(344 + (i % 2) * 144, 8 + (i / 2) * 36)
		button.custom_minimum_size = Vector2(140, 0)
		ui.add_child(button)
		states.append(button)
	states[1].grab_focus()
	states[2].toggle_mode = true
	states[2].button_pressed = true
	states[3].disabled = true

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join("ui_theme_preview_1x.png"))
	img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	img.save_png(out_dir.path_join("ui_theme_preview_2x.png"))
	print("hud ", hud.get_rect(), " prompt ", prompt.get_rect(), " box ", box.get_rect())
	quit(0)
