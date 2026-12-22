class_name NpcTalkWiring
extends RefCounted
## Feeds the NPCs' memory from the shell (PX-32): whose account it is and its year (DrlWiring), the running event
## (DailyWiring) and every finished match (the minigames' match_finished).


## `daily` is null in a shell without a quest card.
static func bind(memory: NpcMemory, net: NetClient, drl: DrlWiring, daily: DailyWiring, minigames: MinigamesWiring) -> void:
	# Another account may have logged in: nothing is remembered until its state arrives.
	net.logged_in.connect(func(_name: String, _major: String, _is_new: bool, _avatar_json: String) -> void:
		memory.use_account(""))
	drl.changed.connect(func() -> void:
		memory.badge = drl.badge()
		var mssv := str(drl.state.get("mssv", ""))
		if not mssv.is_empty():
			memory.use_account(mssv))
	if daily != null:
		daily.changed.connect(func() -> void: memory.set_event(daily.event))
	var games := {&"basketball": minigames.basketball.match_finished, &"football": minigames.football.match_finished,
			&"badminton": minigames.badminton.match_finished, &"pool": minigames.pool.match_finished,
			&"pingpong": minigames.pingpong.match_finished}
	for game: StringName in games:
		(games[game] as Signal).connect(func(_court: StringName, summary: Dictionary) -> void:
			memory.note_match(game, summary))
