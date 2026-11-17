class_name LevelPresence
extends Node2D
## The other room members inside a shared interior (PD-050): a child of the interior's Y-sorted World, named by its
## LevelFacade. Each frame it looks at the joined room's players (replicated under the parked campus NetLobby) and
## keeps one PlayerProxy for every other member whose `level_id` is this level. Offline, or in a room nobody else is
## in, it draws nothing.

const PROXY := preload("res://scenes/net/player_proxy.tscn")

var _net: NetClient
var _level_id: StringName
## peer id → proxy.
var _proxies: Dictionary[int, PlayerProxy] = {}


func bind(net: NetClient, level_id: StringName) -> void:
	_net = net
	_level_id = level_id


## The proxy of `peer_id`, or null when that member is not in this level.
func proxy_of(peer_id: int) -> PlayerProxy:
	return _proxies.get(peer_id)


func _process(_delta: float) -> void:
	var inside: Dictionary[int, RemotePlayer] = {}
	if _net != null and _net.room != null and _net.is_online():
		for node in _net.room.players.get_children():
			var player := node as RemotePlayer
			if player != null and player.level_id == _level_id and not _net.is_me(player.peer_id):
				inside[player.peer_id] = player
	for peer_id: int in _proxies.keys():
		if not inside.has(peer_id) or _proxies[peer_id].source != inside[peer_id]:
			_proxies[peer_id].queue_free()
			_proxies.erase(peer_id)
	for peer_id in inside:
		if not _proxies.has(peer_id):
			var proxy := PROXY.instantiate() as PlayerProxy
			proxy.name = str(peer_id)
			proxy.follow(inside[peer_id])
			add_child(proxy)
			_proxies[peer_id] = proxy
