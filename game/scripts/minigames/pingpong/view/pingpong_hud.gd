class_name PingpongHud
extends Control
## The HUD of the table-tennis match (PD-104): the score at the top centre with the two names, the words of a point
## under it, and the line that says whose serve it is. Each name has its side's athlete head beside it (AthleteHead). The score lights up when a point is scored. A view only: PingpongScreen tells it what to show.

const YOUR_SERVE := "Quẹt vợt qua bóng để giao bóng"
const THEIR_SERVE := "%s giao bóng"
const POINT_MINE := "Bạn ghi điểm!"
const POINT_THEIRS := "%s ghi điểm"
const REASONS := {PingpongMatch.DOUBLE_BOUNCE: "Bóng nảy hai lần", PingpongMatch.OWN_HALF: "Bóng không qua lưới",
		PingpongMatch.OUT: "Bóng ra ngoài", PingpongMatch.WINNER: "Không đỡ được", PingpongMatch.VOLLEY: "Đánh khi bóng chưa nảy",
		PingpongMatch.FORFEIT: "Bỏ cuộc"}
const WON := "Bạn thắng!"
const LOST := "Bạn thua"
## The score lights up for this long (seconds) after a point.
const FLASH_TIME := 0.5
const FLASH := Color("e5ac69")

## The score is lit (tests).
var flashing: bool = false
var _flash: Tween

@onready var _score: OutlineLabel = %Score
@onready var _mine: Label = %Mine
@onready var _theirs: Label = %Theirs
@onready var _banner: OutlineLabel = %Banner
@onready var _reason: Label = %Reason
@onready var _hint: Label = %Hint
@onready var _faces: Array[TextureRect] = [%FaceMine, %FaceTheirs]


func show_names(mine: String, theirs: String) -> void:
	_mine.text = mine
	_theirs.text = theirs


## The two heads beside the names: the player's, then the other side's (a null keeps the place empty).
func show_faces(mine: Texture2D, theirs: Texture2D) -> void:
	_faces[0].texture = mine
	_faces[1].texture = theirs


func show_score(mine: int, theirs: int) -> void:
	_score.text = "%d : %d" % [mine, theirs]


## The line under the table: whose serve it is, or nothing in a rally.
func show_serve(mine: bool, on: bool) -> void:
	_hint.visible = on
	_hint.text = YOUR_SERVE if mine else THEIR_SERVE % _theirs.text


func show_point(mine: bool, reason: StringName) -> void:
	_banner.text = POINT_MINE if mine else POINT_THEIRS % _theirs.text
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


func show_end(won: bool) -> void:
	_banner.text = WON if won else LOST
	_reason.text = ""
	_banner.show()


func clear_point() -> void:
	_banner.hide()
	_reason.hide()


## The words on show (tests).
func status() -> String:
	return _banner.text if _banner.visible else (_hint.text if _hint.visible else "")
