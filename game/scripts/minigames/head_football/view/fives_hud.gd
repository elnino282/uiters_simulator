class_name FivesHud
extends Control
const INK := Color("222034")
const PAPER := Color("eee5cf")
const GOLD := Color("e5ac69")
const RED := Color("914b4b")
const MINT := Color("a4bb72")

var client: FivesClient
var touch := false


func _draw() -> void:
	if client == null or client.tick < 0:
		return
	var game := client.game
	_players(game)
	var seconds := ceili(game.ticks_left / 60.0)
	_label(Rect2(12, 10, 59, 24), "%02d:%02d" % [int(seconds / 60.0), seconds % 60], INK, GOLD)
	_label(Rect2(72, 10, 44, 24), "ĐỎ", RED, PAPER)
	_label(Rect2(116, 10, 54, 24), "%d - %d" % game.score, INK, PAPER)
	_label(Rect2(170, 10, 57, 24), "TRẮNG", PAPER, INK)


func _label(box: Rect2, caption: String, bg: Color, ink: Color, style: StringName = &"OnlineTitle") -> void:
	draw_rect(box, bg)
	var font := get_theme_font(&"font", style)
	var height := get_theme_font_size(&"font_size", style)
	var y := roundf((box.size.y - font.get_height(height)) / 2.0 + font.get_ascent(height))
	draw_string(font, box.position + Vector2(0, y), caption, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, height, ink)


func _players(game: FivesMatch) -> void:
	var me := game.controlled[client.seat]
	var partner := game.controlled[client.seat ^ 1]
	var side := FivesRules.team(me)
	var x := 112 if touch else 14
	_label(Rect2(x, 319, 147, 17), "BẠN  ·  " + FivesRules.NAMES[me], GOLD, INK)
	_label(Rect2(x, 337, 147, 17), "CẶP  ·  " + FivesRules.NAMES[partner], PAPER, INK)
	if not touch:
		var other := game.owner
		if other < 0 or FivesRules.team(other) == side:
			other = game.controlled[(1 - side) * 2]
		_label(Rect2(468, 324, 155, 24), "ĐỐI THỦ  ·  " + FivesRules.NAMES[other], Color("3f3f55"), PAPER)
	_label(Rect2(232, 10, 108, 24), "BẠN  ·  " + ("ĐỎ  →" if side == 0 else "←  TRẮNG"), INK, PAPER)
