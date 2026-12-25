extends SceneTree
## Writes one database fixture of account_store_test.gd: a file made by a store script as it was at one schema version,
## filled through that store's own functions with made-up players, and dumped as SQL text (CI clones without history, so
## the old stores cannot be read there).
##   godot --headless --path game --script res://tests/support/account_fixture_cli.gd -- --out=<abs>/game/tests/fixtures/db/vNN.sql
## Without --store it uses the store of the checkout. When the schema moves on (SCHEMA_VERSION 14), run exactly that once
## the new version is final, keep the older files untouched, and extend _fill() with the new tables: the suite fails until
## vNN.sql of the current version is there. The files v01 to v11 come from the last commit of each version:
##   git show <commit>:game/scripts/net/account_store.gd | sed '/^class_name /d' > <store>.gd
##   … account_fixture_cli.gd -- --store=<store>.gd --out=<abs>/vNN.sql
## with 7b77f786, d5b21c4e, d85a4f80, 750a5eb2, f03c61b3, 5ce0a96e, 8007ee7d, 94155c7b, 61830a40, 5e185dd1 and 250af651.
## The people, numbers and tokens are invented: the student numbers are of the guest range (YY99xxxx).

const AccountDb := preload("res://tests/support/account_db.gd")
## Saturday 2026-11-21, 10:00 in Vietnam.
const START := 1795230000
const DAY := 86400
const NAMES := ["Nguyễn Thị Ánh Tuyết", "Trần Đình Phước", "Lê O'Neil", "Phạm Gia Bảo", "Đặng Hữu Nghĩa", "Võ Uyên Nhi", "Huỳnh Kỳ Lân"]


func _initialize() -> void:
	var args := {}
	for argument in OS.get_cmdline_user_args():
		args[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)
	var script := load(str(args.get("--store", "res://scripts/net/account_store.gd"))) as GDScript
	var store := script.new() as RefCounted
	var path := OS.get_user_data_dir().path_join("fixture.db")
	AccountDb.remove(path)
	if not args.has("--out") or not store.call(&"open", path):
		printerr("Usage: … -- --out=<file.sql> [--store=<account_store.gd of another commit>]")
		quit(1)
		return
	_fill(store)
	var version := int(store.call(&"schema_version"))
	store.call(&"close")
	var db := AccountDb.connect_to(path)
	var file := FileAccess.open(str(args["--out"]), FileAccess.WRITE)
	file.store_string("-- Accounts database, schema %d. Made by tests/support/account_fixture_cli.gd; do not edit.\n%s" % [version, AccountDb.to_sql(db)])
	file.close()
	db.call(&"close_db")
	AccountDb.remove(path)
	print("schema %d → %s" % [version, args["--out"]])
	quit()


## Every table the store has gets rows, through the store's own functions where it has them.
func _fill(store: RefCounted) -> void:
	var ids: Array[int] = []
	for i in NAMES.size():
		ids.append(int(store.call(&"find_or_create", "google:90000000000000000%04d" % (i + 1), NAMES[i]).id))
		store.call(&"set_profile", ids[i], NAMES[i], ["major_se", "major_cs", "major_is"][i % 3],
				'{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":%s,"skin":"skin_tan","top":"hoodie"}' % str(i % 2 == 0))
		# The store writes the clock's time: a fixed one keeps the file the same when it is made again.
		store.call(&"_exec", "UPDATE players SET created_at = ? WHERE id = ?", ["2026-11-21T03:%02d:00" % i, ids[i]])
		if store.has_method(&"set_progress"):
			store.call(&"set_progress", ids[i], '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":%d},"quest_step":{"quest_first_day":%d},"visited":["loc_gate","loc_toa_a"]}' % [1 + i % 2, i])
		if store.has_method(&"set_mssv"):
			store.call(&"set_mssv", ids[i], "2399%04d" % (i + 1))
			store.call(&"touch_login", ids[i], START + i * DAY)
	if store.has_method(&"add_score"):
		for i in 21:
			store.call(&"add_score", ids[i % 7], ["basketball_shootout", "piano", "classroom_hotseat"][i % 3], 10 + i * 7,
					[0.5, 0.875, 1.0 / 3.0][i % 3], '{"helps":%d,"made":%d,"streak":%d}' % [i % 4, 5 + i, i], START + i * 3600,
					["", "song_lac_troi:hard", "standard"][i % 3])
	if store.has_method(&"record_match"):
		for i in 6:
			var a := ids[i]
			var b := ids[(i + 1) % 6]
			var rated := i % 3 != 2
			store.call(&"record_match", {"game": ["basketball_versus", "badminton"][i % 2], "mode": "1v1", "room": "UIT",
					"court": "loc_court_%d" % (1 + i % 2), "score_a": 11, "score_b": i, "winner": 0, "rated": rated,
					"started_at": START + i * 600, "ended_at": START + i * 600 + 240},
					[{"player_id": a, "team": 0, "seat": 0, "left": false, "rating_before": 1200, "rating_after": 1216 if rated else 1200, "won": true},
					{"player_id": b, "team": 1, "seat": 1, "left": i == 4, "rating_before": 1200, "rating_after": 1184 if rated else 1200, "won": false}] as Array[Dictionary])
		store.call(&"add_friend_request", ids[0], ids[1], START)
		store.call(&"accept_friend", ids[0], ids[1])
		store.call(&"add_friend_request", ids[2], ids[0], START + 60)
		store.call(&"add_friend_request", ids[6], ids[1], START + 90)
	if store.has_method(&"add_drl_event"):
		for i in 14:
			store.call(&"add_drl_event", ids[i % 7], ["checkin", "minigame"][i % 2], "%d" % (20778 + i), [3, 10][i % 2], 20778 + i, START + i * DAY)
	if store.has_method(&"block"):
		store.call(&"block", ids[1], ids[4], START)
		store.call(&"add_report", ids[1], ids[4], 2, "UIT", JSON.stringify([{"at": START, "name": NAMES[4], "text": "câu chat bị báo cáo; có dấu ' và \""}]), START + 5)
		var handled := int(store.call(&"add_report", ids[0], ids[4], 1, "UIT", "[]", START + 9))
		store.call(&"set_report_handled", handled)
		store.call(&"set_chat_muted_until", ids[3], START + 2 * DAY)
		store.call(&"set_banned_until", ids[4], START + 30 * DAY)
	if store.has_method(&"create_session"):
		for i in 5:
			store.call(&"create_session", ids[i], ("token %d" % i).sha256_text(), START + (20 + i) * DAY, START)
	if store.has_method(&"rotate_session"):
		store.call(&"rotate_session", "token 0".sha256_text(), "token 0b".sha256_text(), START + 40 * DAY, START + 120, START + 60)
	if store.has_method(&"add_letter"):
		store.call(&"add_letter", ids[0], ids[1], "[[0,60],[250,64],[500,67]]", 0, START)
		store.call(&"hear_letter", store.call(&"add_letter", ids[1], ids[0], "[[0,72]]", 1, START + 30), ids[0])
	if store.has_method(&"discord_link"):
		for i: int in [0, 2, 6]:
			store.call(&"discord_link", ids[i], "90000000000000%d" % i, "sinhvien_%d" % i, "Sinh viên %d" % i, START)
		store.call(&"discord_set_visible", ids[0], true)
	if store.has_method(&"discord_roles_enable"):
		store.call(&"discord_roles_enable", ids[0], "c2VhbGVkLXRva2VuLW1hZGUtdXA=", "key-1", START)
		store.call(&"discord_roles_pushed", ids[0], '{"year":1,"drl":3}', START + 60, true)
	if store.has_method(&"meta_set"):
		store.call(&"meta_set", "discord_feed_week", str(START - DAY))
	if store.has_method(&"audited"):
		store.call(&"audited", "cli", "ban", "player:%d" % ids[4], "Chửi bậy nhiều lần", {"until": START + 30 * DAY}, START, func() -> bool: return true)
		store.call(&"add_revision", "questions", '{"rows":[{"id":"q_1","text":"1 + 1 = ?"}]}', "Sửa câu 1", "admin-1", START, START, 20779)
		store.call(&"add_revision", "daily", '{"rows":[]}', "", "admin-1", START, 0)
	if store.has_method(&"add_player_days"):
		var online: Array = []
		for i in 14:
			online.append({"player_id": ids[i % 7], "day": 20778 + i, "visits": 1 + i % 3, "minutes": 5 * i, "last_at": START + i * DAY})
		store.call(&"add_player_days", online)
		store.call(&"meta_set", "activity_since", "20778")  # the store writes the clock's day
	if store.has_method(&"delete_account"):
		store.call(&"delete_account", ids[6], START + 15 * DAY)
