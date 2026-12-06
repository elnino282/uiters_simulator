class_name PianoAudience
extends RefCounted
## The listeners' side of a piano play (PD-094), split from the shell: when someone in the level finishes a song the
## ClapCard offers Vỗ tay while `may_show` (the player walks around in a room); a clap goes to the server, and everyone
## in the level sees it as a bubble over the one who claps. The card goes when the pianist starts again or the player
## leaves the level. The pianist reads the claps on the result (PianoWiring), never during a play.

const CLAP_TEXT := "Vỗ tay!"

var _net: NetClient
var _card: ClapCard
var _may_show: Callable
var _bubble: Callable


## `bubble` shows a line over a peer's head: (peer_id: int, text: String).
func _init(net: NetClient, card: ClapCard, may_show: Callable, bubble: Callable) -> void:
	_net = net
	_card = card
	_may_show = may_show
	_bubble = bubble
	card.clapped.connect(net.send_piano_clap)
	net.piano_finished_received.connect(_on_finished)
	net.piano_clap_received.connect(_on_clap)
	net.piano_session_received.connect(_on_session)
	net.level_changed.connect(_on_level_changed)
	net.disconnected.connect(card.dismiss)


func _on_finished(pianist_id: int) -> void:
	var node := _net.room.player_node(pianist_id) if _net.room != null else null
	if node != null and bool(_may_show.call()):
		_card.offer(node.display_name, pianist_id)


func _on_clap(_pianist_id: int, clapper_id: int) -> void:
	_bubble.call(clapper_id, CLAP_TEXT)


func _on_session(peer_id: int, playing: bool, _at_ms: int, _song_key: String) -> void:
	if playing and _card.pianist() == peer_id:
		_card.dismiss()


func _on_level_changed(_level: StringName) -> void:
	_card.dismiss()
