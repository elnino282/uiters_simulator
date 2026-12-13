class_name ServerRatings
extends RefCounted
## PD-115. The same board, repeat-opponent policy and atomic match write for each sport.

static func board(accounts: AccountStore, account_id: int, game: String, initial: int = 1200) -> Dictionary:
	var top: Array[Dictionary] = []
	for row in accounts.rating_board(game, 5):
		top.append({"rank": top.size() + 1, "name": row.name, "score": row.score, "mine": row.player_id == account_id})
	var own := accounts.rating_row(account_id, game, initial)
	var rank := accounts.rating_rank(account_id, game)
	return {"rating": own.rating, "wins": own.wins, "losses": own.losses, "rank": rank,
			"board": {"top": top, "own": {"rank": rank, "score": own.rating if rank > 0 else -1}}}


static func save(accounts: AccountStore, game: String, result: Dictionary, started: int, now: int,
		initial: int = 1200, k: int = 32) -> Dictionary:
	var players: Array = result.players
	var before: Dictionary[int, int] = {}
	for entry: Dictionary in players:
		before[int(entry.account_id)] = accounts.rating(int(entry.account_id), game, initial)
	var after := before.duplicate()
	if bool(result.rated):
		var teams: Array = [[] as Array[int], [] as Array[int]]
		var left: Array = [[] as Array[bool], [] as Array[bool]]
		var ids: Array = [[] as Array[int], [] as Array[int]]
		for entry: Dictionary in players:
			(teams[int(entry.team)] as Array[int]).append(before[int(entry.account_id)])
			(left[int(entry.team)] as Array[bool]).append(bool(entry.left))
			(ids[int(entry.team)] as Array[int]).append(int(entry.account_id))
		# SEC-L5: each player's K halves for every rated match it played against one of these opponents in the last day.
		var since := now - EloRules.REPEAT_SECONDS
		for team in 2:
			for index in (ids[team] as Array).size():
				var earlier := accounts.rated_meetings(int(ids[team][index]), ids[1 - team], game, since)
				var deltas := EloRules.team_deltas(teams[0], teams[1], int(result.winner), left[0], left[1],
						EloRules.repeat_k(k, earlier))
				after[int(ids[team][index])] += int(deltas[team][index])
	var rows: Array[Dictionary] = []
	for entry: Dictionary in players:
		var account := int(entry.account_id)
		rows.append({"player_id": account, "team": int(entry.team), "seat": int(entry.seat), "left": bool(entry.left),
				"rating_before": before[account], "rating_after": after[account],
				"won": int(entry.team) == int(result.winner) and not bool(entry.left)})
	var match_id := accounts.record_match({"game": game, "mode": result.mode, "room": result.room, "court": result.court,
			"score_a": int(result.score[0]), "score_b": int(result.score[1]), "winner": int(result.winner),
			"rated": bool(result.rated), "started_at": started, "ended_at": now}, rows)
	return {"id": match_id, "before": before, "after": after}
