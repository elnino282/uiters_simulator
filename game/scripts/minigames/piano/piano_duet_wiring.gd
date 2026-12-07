class_name PianoDuetWiring
extends RefCounted
## Song tấu on the client (PD-095), split from PianoWiring: the duet someone in the level waits with (the offer), this
## client's own duet (waiting or playing) and its partner. It only talks to the server and reports through signals;
## PianoWiring swaps the screens.

## The offer appeared or went.
signal offer_changed
## The duet begins: play `run`.
signal started(run: PianoRun)
## The server would not open or join the duet, or the connection ended while waiting.
signal refused
## The partner left the running duet.
signal partner_left
## A short line for the shell's notice.
signal notice(text: String)

const OFFER_FORMAT := "%s chờ người chơi cùng ở đàn"

## This client waits for a partner or plays a duet.
var active: bool = false
var playing: bool = false
var partner_id: int = 0
var partner_name: String = ""
## The partner left this duet.
var partner_gone: bool = false
var offer_host: int = 0
var offer_name: String = ""
var offer_key: String = ""
var _net: NetClient


func _init(net: NetClient) -> void:
	_net = net
	net.piano_duet_received.connect(_on_told)
	net.disconnected.connect(_on_disconnected)
	net.level_changed.connect(_on_level_changed)


func has_offer() -> bool:
	return offer_host != 0


## Joins the duet someone waits with, or opens one of `song_key` and waits.
func ask(song_key: String) -> void:
	active = true
	playing = false
	_net.send_piano_duet(PianoDuet.Ask.JOIN if has_offer() else PianoDuet.Ask.OPEN, song_key)


## Gives up waiting, or leaves the running duet.
func leave() -> void:
	_stop(PianoDuet.Ask.LEAVE)


## The player's play ended.
func done() -> void:
	_stop(PianoDuet.Ask.DONE)


func _stop(what: PianoDuet.Ask) -> void:
	if active:
		active = false
		playing = false
		_net.send_piano_duet(what)


func _on_told(what: int, other: int, other_name: String, song_key: String) -> void:
	match what:
		PianoDuet.Tell.OFFER:
			offer_host = other
			offer_name = other_name
			offer_key = song_key
			offer_changed.emit()
			notice.emit(OFFER_FORMAT % other_name)
		PianoDuet.Tell.CLOSED:
			if other == offer_host:
				_drop_offer()
		PianoDuet.Tell.FIRST, PianoDuet.Tell.SECOND:
			_start(0 if what == PianoDuet.Tell.FIRST else 1, other, other_name, song_key)
		PianoDuet.Tell.LEFT:
			_lose_partner()
		PianoDuet.Tell.REFUSED:
			_refuse()


func _start(part: int, other: int, other_name: String, song_key: String) -> void:
	_drop_offer()
	var chart := PianoDuet.chart_of(song_key)
	if not active or chart == null:
		_net.send_piano_duet(PianoDuet.Ask.LEAVE)
		return
	playing = true
	partner_id = other
	partner_name = other_name
	partner_gone = false
	started.emit(PianoRun.duet(chart, StringName(song_key.get_slice(":", 1)), part))


func _lose_partner() -> void:
	if active and playing and not partner_gone:
		partner_gone = true
		partner_left.emit()


func _refuse() -> void:
	if active and not playing:
		active = false
		refused.emit()


func _drop_offer() -> void:
	if offer_host != 0:
		offer_host = 0
		offer_changed.emit()


func _on_disconnected() -> void:
	_drop_offer()
	_lose_partner()
	_refuse()


func _on_level_changed(_level: StringName) -> void:
	_drop_offer()
