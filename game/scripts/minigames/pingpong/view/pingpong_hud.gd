class_name PingpongHud
extends Control
## The HUD of the table-tennis match (PD-104): a small plate at the top centre with the score between the two sides'
## heads and a dot beside the head of the side that serves, and the words of a point under it for a moment.
## The heads are AthleteHead's. The score lights up when a point is scored. A view only: PingpongScreen tells it what
## to show.

const POINT_MINE := "Bạn ghi điểm!"
const POINT_THEIRS := "%s ghi điểm"
const REASONS := {PingpongMatch.DOUBLE_BOUNCE: "Bóng nảy hai lần", PingpongMatch.OWN_HALF: "Bóng không qua lưới",
		PingpongMatch.OUT: "Bóng ra ngoài", PingpongMatch.WINNER: "Không đỡ được",
		PingpongMatch.TIMEOUT: "Quá giờ giao bóng", PingpongMatch.FORFEIT: "Bỏ cuộc"}
## The score lights up for this long (seconds) after a point.
const FLASH_TIME := 0.5
const FLASH := Color("e5ac69")

## The score is lit (tests).
var flashing: bool = false
var _flash: Tween
var _network: OutlineLabel
var _clock: OutlineLabel

@onready var _score: OutlineLabel = %Score
## The other side's name, for the words of a point.
var _their_name: String = ""
@onready var _banner: OutlineLabel = %Banner
@onready var _reason: OutlineLabel = %Reason
@onready var _serve: Array[ColorRect] = [%ServeMine, %ServeTheirs]
@onready var _faces: Array[TextureRect] = [%FaceMine, %FaceTheirs]


func show_names(_mine: String, theirs: String) -> void:
	_their_name = theirs


## The two heads beside the names: the player's, then the other side's (a null keeps the place empty).
func show_faces(mine: Texture2D, theirs: Texture2D) -> void:
	_faces[0].texture = mine
	_faces[1].texture = theirs


func show_score(mine: int, theirs: int) -> void:
	_score.text = "%d : %d" % [mine, theirs]


## The dot beside the head of the side that serves.
func show_serve(mine: bool) -> void:
	_serve[0].self_modulate.a = 1.0 if mine else 0.0
	_serve[1].self_modulate.a = 0.0 if mine else 1.0


## Whether the dot says the player serves (tests).
func serve_is_mine() -> bool:
	return _serve[0].self_modulate.a > 0.5


func show_point(mine: bool, reason: StringName) -> void:
	_banner.text = POINT_MINE if mine else POINT_THEIRS % _their_name
	_reason.text = REASONS.get(reason, "")
	_banner.show()
	_reason.show()
	flashing = true
	_score.modulate = FLASH
	if _flash != null:
		_flash.kill()
	_flash = create_tween()
	_flash.tween_property(_score, ^"modulate", Color.WHITE, FLASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_flash.tween_callback(func() -> void: flashing = false)


## A word in the middle, alone (the drill).
func show_words(words: String) -> void:
	_banner.text = words
	_banner.show()
	_reason.hide()


## A line instead of the score, with no heads and no serve dot (the drill).
func show_count(words: String) -> void:
	_score.text = words
	for node: Control in _serve + _faces:
		node.hide()


func hide_clock() -> void:
	if _clock != null:
		_clock.hide()


func clear_point() -> void:
	_banner.hide()
	_reason.hide()


## The words on show (tests).
func status() -> String:
	return _banner.text if _banner.visible else ""


func online_status(client: PingpongMatchClient, names: Array[String]) -> void:
	var seat := client.seat
	if _network == null:
		_network = OutlineLabel.new()
		_network.position = Vector2(8, 5)
		add_child(_network)
		_clock = OutlineLabel.new()
		_clock.centred = true
		_clock.size.x = 640
		_clock.position.y = 32
		add_child(_clock)
		for side in 2:
			var label := OutlineLabel.new()
			add_child(label)
			var display: String = names[seat if side == 0 else 1 - seat]
			label.text = display
			while label.get_minimum_size().x > 155 and display.length() > 1:
				display = display.left(-1)
				label.text = display + "…"
			label.position = Vector2(255 - label.get_minimum_size().x if side == 0 else 385, 5)
	_network.text = "%d ms" % client.delay_ms if client.delay_ms > 0 else "Online"
	_network.modulate = FLASH if client.slow_connection() else Color.WHITE
	if client.slow_connection():
		_network.text = "Mạng yếu" if client.stalled or client.delay_ms < 150 else "! %d ms" % client.delay_ms
	var text := ""
	if client.stalled:
		text = "Đang chờ máy chủ…"
	elif client.away > 0:
		text = "Đối thủ mất kết nối · %d giây" % ceili(client.away / 60.0)
	elif client.countdown > 0 and client.frozen():
		text = "Bắt đầu sau %d" % ceili(client.countdown / 60.0)
	elif client.game.phase == PingpongMatch.Phase.SERVE:
		text = "%s giao bóng · %d giây" % ["Bạn" if client.game.server == seat else "Đối thủ", ceili(client.remaining / 60.0)]
	_clock.text = text
