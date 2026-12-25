class_name FivesHud
extends Control
const INK := Color("222034")
const PAPER := Color("eee5cf")
const GOLD := Color("e5ac69")
const RED := Color("914b4b")
const MINT := Color("a4bb72")

const KEY_LESSONS := [
	"Dùng WASD hoặc phím mũi tên để dẫn bóng. Giữ Shift để tăng tốc.",
	"Thả phím hướng rồi nhấn J để chuyền cho Văn Tùng.",
	"Đối phương giữ bóng. Nhấn L để đổi cầu thủ.",
	"Nhấn K để sút vào khung thành bên phải.",
]
const TOUCH_LESSONS := [
	"Kéo cần gạt để dẫn bóng. Giữ thêm nút Chạy để tăng tốc.",
	"Thả cần gạt rồi chạm Chuyền để đưa bóng cho Văn Tùng.",
	"Đối phương giữ bóng. Chạm Đổi để đổi cầu thủ.",
	"Chạm Sút để ghi bàn vào khung thành bên phải.",
]
const PRAISE := ["Dẫn bóng tốt!", "Chuyền chính xác!", "Đã đổi cầu thủ!", "Vào rồi!"]

var client: FivesClient
var ball_center := Vector2.ZERO
var touch := false
var ended := false


func _draw() -> void:
	if client == null or client.tick < 0:
		return
	var game := client.game
	_markers(game)
	_players(game)
	_radar(game)
	if client.practice != null:
		var step := client.practice.stage
		var hint: String = TOUCH_LESSONS[step] if touch else KEY_LESSONS[step]
		var success := client.practice.success_ticks > 0 or ended
		_label(Rect2(12, 8, 102, 28), "Học chơi  %d/4" % (step + 1), GOLD, INK)
		_label(Rect2(116, 8, 454, 28), PRAISE[step] if success else hint, MINT if success else INK, INK if success else PAPER)
		return
	var line := banner()
	if not line.is_empty():
		_label(Rect2(191, 92, 258, 30), line, INK, GOLD, &"UiSection")
	if game.keeper_holding():
		_label(Rect2(348, 10, 222, 24), FivesRules.NAMES[game.owner] + " bắt gọn bóng", INK, GOLD)
	elif not touch:
		_label(Rect2(348, 10, 222, 24), "J Chuyền / cướp · K Sút · L Đổi · Shift Chạy", INK, PAPER)
	var seconds := ceili(game.ticks_left / 60.0)
	_label(Rect2(12, 10, 59, 24), "%02d:%02d" % [int(seconds / 60.0), seconds % 60], INK, GOLD)
	_label(Rect2(72, 10, 44, 24), "ĐỎ", RED, PAPER)
	_label(Rect2(116, 10, 54, 24), "%d - %d" % game.score, INK, PAPER)
	var white := "TRẮNG" if game.humans == FivesRules.SEATS else "Máy %s" % MatchEntry.LEVEL_NAMES[game.difficulty]
	_label(Rect2(170, 10, 57, 24), white, PAPER, INK)


func _label(box: Rect2, caption: String, bg: Color, ink: Color, style: StringName = &"OnlineTitle") -> void:
	draw_rect(box, bg)
	var font := get_theme_font(&"font", style)
	var height := get_theme_default_font_size() if style == &"OnlineTitle" else get_theme_font_size(&"font_size", style)
	var y := roundf((box.size.y - font.get_height(height)) / 2.0 + font.get_ascent(height))
	draw_string(font, box.position + Vector2(0, y), caption, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, height, ink)


func _players(game: FivesMatch) -> void:
	var me := game.controlled[client.seat]
	var partner := game.controlled[client.seat ^ 1]
	var side := FivesRules.team(me)
	var x := 101 if touch else 14
	_label(Rect2(x, 319, 166, 17), "BẠN  ·  " + FivesRules.NAMES[me], GOLD, INK)
	var mate := "MÁY" if game.humans == 1 else "ĐỒNG ĐỘI"
	_label(Rect2(x, 337, 166, 17), mate + "  ·  " + FivesRules.NAMES[partner], PAPER, INK)
	if not touch:
		var other := game.owner
		if other < 0 or FivesRules.team(other) == side:
			other = game.controlled[(1 - side) * 2]
		_label(Rect2(468, 324, 155, 24), "ĐỐI THỦ  ·  " + FivesRules.NAMES[other], Color("3f3f55"), PAPER)
	if client.practice == null:
		_label(Rect2(232, 10, 108, 24), "ĐỎ  ·  Sang phải" if side == 0 else "TRẮNG  ·  Sang trái", INK, PAPER)


func _markers(game: FivesMatch) -> void:
	for seat in game.humans:
		var at := FivesPitch.ORIGIN + client.feet[game.controlled[seat]].round()
		var color := GOLD if seat == client.seat else MINT if seat == (client.seat ^ 1) else PAPER
		var width := 6 if seat == client.seat else 4
		var top := maxf(36, at.y - 52)
		for row in width:
			draw_rect(Rect2(at.x - width + row, top + row, 2 * (width - row), 1).grow(1), INK)
		for row in width:
			draw_rect(Rect2(at.x - width + row, top + row, 2 * (width - row), 1), color)
		if seat == client.seat:
			draw_rect(Rect2(at + Vector2(-9, 1), Vector2(18, 3)), INK)
			draw_rect(Rect2(at + Vector2(-8, 2), Vector2(16, 1)), GOLD)
	var pos := ball_center
	if game.release_ticks > 0 and FivesRules.keeper(game.last_kicker):
		draw_rect(Rect2(FivesPitch.ORIGIN + client.ball.round() - Vector2(4, 1), Vector2(8, 2)), Color("365b3d"))
	draw_circle(pos, 5, INK)
	draw_circle(pos, 4, PAPER)
	draw_rect(Rect2(pos - Vector2(2, 1), Vector2(3, 3)), INK)
	draw_rect(Rect2(pos + Vector2(1, -3), Vector2(2, 2)), INK)
	draw_rect(Rect2(pos + Vector2(2, 2), Vector2(2, 1)), INK)


func _radar(game: FivesMatch) -> void:
	var box := Rect2(277, 319, 86, 37)
	draw_rect(box, Color("365b3d"))
	draw_rect(box, Color("9b9c91"), false, 1)
	draw_rect(Rect2(320, 319, 1, 37), Color("9b9c91"))
	draw_arc(box.get_center(), 6, 0, TAU, 20, Color("9b9c91"))
	for i in game.positions.size():
		var point := (box.position + box.size * game.positions[i] / FivesRules.SIZE).round()
		var dot := Rect2(point - Vector2.ONE, Vector2(3, 3))
		if game.controlled[client.seat] == i:
			draw_rect(dot.grow(1), GOLD)
		draw_rect(dot, Color("ec8a6e") if i < 5 else PAPER)
	var ball := (box.position + box.size * game.ball / FivesRules.SIZE).round()
	draw_rect(Rect2(ball, Vector2(2, 2)), INK)


func banner() -> String:
	if ended:
		return ""
	if client.game.humans > 1 and (client.quiet > 30 or not client.send_input.is_valid()):
		return "Đang chờ máy chủ…"
	if client.away > 0:
		return "Chờ kết nối lại · %d giây" % ceili(client.away / 60.0)
	var game := client.game
	if game.countdown <= 0:
		return ""
	if game.last_goal >= 0 and game.countdown > 100:
		return "VÀO!  Đội " + ("Đỏ" if game.last_goal == 0 else "Trắng") + " ghi bàn"
	return "Bắt đầu sau %d" % ceili(game.countdown / 60.0)
