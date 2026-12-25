extends SceneTree
## Writes to an accounts database without a pause until it is killed (account_crash_test.gd starts it):
##   godot --headless --path game --script res://tests/support/account_writer.gd -- --db=<abs>/x.db --acks=<abs>/acks.txt --seed=N
##       [--kill-before=<start of an SQL statement> --kill-at=<n>]
## With --kill-before it kills itself (SIGKILL) just before the n-th statement that starts so; otherwise it waits to be killed.
## A line of JSON goes to the acks file once a write is said to be saved, as the server would tell a player then. The line
## is flushed to the system, so a killed writer has told exactly what the file holds.

const PLAYERS := 6
## Unix seconds of every write; the sessions outlive it by far.
const AT := 1795300000
## Nobody kills it any more: the suite that started it died.
const MAX_MSEC := 120_000


func _initialize() -> void:
	var args := {}
	for argument in OS.get_cmdline_user_args():
		args[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	var store := MortalStore.new()
	if not store.open(str(args["--db"])):
		quit(1)
		return
	# With room for a page or two SQLite writes changed pages into the file before the COMMIT: only the journal can undo them.
	store._exec("PRAGMA cache_size = 1")
	var acks := FileAccess.open(str(args["--acks"]), FileAccess.WRITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args["--seed"])
	for id in range(1, PLAYERS + 1):
		store.find_or_create("dev:player %d" % id, "Người chơi %d" % id)
	var token := "token %s" % args["--seed"]
	store.acks = acks
	store.kill_before = str(args.get("--kill-before", ""))
	store.kill_at = int(args.get("--kill-at", "0"))
	store.create_session(1, token.sha256_text(), AT * 2, AT)
	var turn := 0
	while true:
		turn += 1
		if Time.get_ticks_msec() > MAX_MSEC:
			quit(1)
			return
		var told := {}
		var a := rng.randi_range(1, PLAYERS)
		match rng.randi_range(0, 5):
			0, 1:
				var b := 1 + a % PLAYERS
				told.match = store.record_match({"game": "pool", "mode": "1v1", "room": "UIT", "court": "c", "score_a": 1, "score_b": 0,
						"winner": 0, "rated": true, "started_at": AT, "ended_at": AT + turn},
						[{"player_id": a, "team": 0, "seat": 0, "left": false, "rating_before": 1200, "rating_after": 1200 + turn, "won": true},
						{"player_id": b, "team": 1, "seat": 1, "left": false, "rating_before": 1200, "rating_after": 1200 - turn, "won": false}] as Array[Dictionary])
			2:
				var ref := "%s:%d" % [args["--seed"], turn]
				if store.add_drl_event(a, "minigame", ref, 10, 1, AT):
					told.award = [a, ref]
			3:
				told.score = store.add_score(a, "piano", turn, 1.0, "{}", AT)
			4:
				var next := "token %s %d" % [args["--seed"], turn]
				if store.rotate_session(token.sha256_text(), next.sha256_text(), AT * 2, AT * 2, AT):
					token = next
					told.session = token.sha256_text()
			5:
				# An account with rows of its own, deleted: all of it goes or none.
				var id := int(store.find_or_create("dev:short %s %d" % [args["--seed"], turn], "Ở Lại Ít").id)
				store.add_score(id, "piano", 1, 1.0, "{}", AT)
				store.add_drl_event(id, "checkin", "1", 3, 1, AT)
				store.create_session(id, ("short %s %d" % [args["--seed"], turn]).sha256_text(), AT * 2, AT)
				if store.delete_account(id, AT):
					told.deleted = id
		acks.store_line(JSON.stringify(told))
		acks.flush()


## A store that dies just before its `kill_at`-th statement starting with `kill_before`.
class MortalStore extends AccountStore:
	var acks: FileAccess
	var kill_before: String = ""
	var kill_at: int = 0

	func _exec(sql: String, bindings: Array = []) -> bool:
		if not kill_before.is_empty() and sql.begins_with(kill_before):
			kill_at -= 1
			if kill_at == 0:
				acks.store_line(JSON.stringify({"killed": kill_before}))
				acks.flush()
				OS.kill(OS.get_process_id())
		return super(sql, bindings)
