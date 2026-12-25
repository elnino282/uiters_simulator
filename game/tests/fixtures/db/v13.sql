-- Accounts database, schema 13. Made by tests/support/account_fixture_cli.gd; do not edit.
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE players (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		google_sub TEXT NOT NULL UNIQUE,
		name TEXT NOT NULL DEFAULT '',
		major TEXT NOT NULL DEFAULT '',
		avatar_json TEXT NOT NULL DEFAULT '',
		created_at TEXT NOT NULL,
		progress_json TEXT NOT NULL DEFAULT '',
		mssv TEXT NOT NULL DEFAULT '',
		drl_total INTEGER NOT NULL DEFAULT 0,
		last_login INTEGER NOT NULL DEFAULT 0,
		chat_muted_until INTEGER NOT NULL DEFAULT 0,
		banned_until INTEGER NOT NULL DEFAULT 0);
CREATE TABLE scores (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		player_id INTEGER NOT NULL REFERENCES players(id),
		game TEXT NOT NULL,
		song_id TEXT NOT NULL DEFAULT '',
		score INTEGER NOT NULL,
		accuracy REAL NOT NULL DEFAULT 0,
		detail_json TEXT NOT NULL DEFAULT '',
		created_at INTEGER NOT NULL);
CREATE TABLE ratings (
		player_id INTEGER NOT NULL REFERENCES players(id),
		game TEXT NOT NULL,
		rating INTEGER NOT NULL,
		wins INTEGER NOT NULL DEFAULT 0,
		losses INTEGER NOT NULL DEFAULT 0,
		updated_at INTEGER NOT NULL,
		PRIMARY KEY (player_id, game));
CREATE TABLE matches (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		game TEXT NOT NULL,
		mode TEXT NOT NULL,
		room TEXT NOT NULL DEFAULT '',
		court TEXT NOT NULL DEFAULT '',
		score_a INTEGER NOT NULL,
		score_b INTEGER NOT NULL,
		winner INTEGER NOT NULL,
		rated INTEGER NOT NULL,
		started_at INTEGER NOT NULL,
		ended_at INTEGER NOT NULL);
CREATE TABLE match_players (
		match_id INTEGER NOT NULL REFERENCES matches(id),
		player_id INTEGER NOT NULL REFERENCES players(id),
		team INTEGER NOT NULL,
		seat INTEGER NOT NULL,
		left INTEGER NOT NULL DEFAULT 0,
		rating_before INTEGER NOT NULL,
		rating_after INTEGER NOT NULL,
		PRIMARY KEY (match_id, player_id));
CREATE TABLE friendships (
		user_a INTEGER NOT NULL REFERENCES players(id),
		user_b INTEGER NOT NULL REFERENCES players(id),
		status INTEGER NOT NULL,
		created_at INTEGER NOT NULL);
CREATE TABLE drl_events (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		player_id INTEGER NOT NULL REFERENCES players(id),
		source TEXT NOT NULL,
		ref TEXT NOT NULL,
		amount INTEGER NOT NULL,
		day INTEGER NOT NULL,
		created_at INTEGER NOT NULL,
		UNIQUE (player_id, source, ref));
CREATE TABLE blocks (
		blocker INTEGER NOT NULL REFERENCES players(id),
		blocked INTEGER NOT NULL REFERENCES players(id),
		created_at INTEGER NOT NULL,
		PRIMARY KEY (blocker, blocked));
CREATE TABLE reports (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		reporter INTEGER NOT NULL REFERENCES players(id),
		target INTEGER NOT NULL REFERENCES players(id),
		reason INTEGER NOT NULL,
		room TEXT NOT NULL,
		context_json TEXT NOT NULL,
		created_at INTEGER NOT NULL,
		handled INTEGER NOT NULL DEFAULT 0);
CREATE TABLE sessions (
		token_hash TEXT PRIMARY KEY,
		player_id INTEGER NOT NULL REFERENCES players(id),
		expires_at INTEGER NOT NULL,
		created_at INTEGER NOT NULL,
		replaced_by TEXT NOT NULL DEFAULT '');
CREATE TABLE piano_letters (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		from_account INTEGER NOT NULL REFERENCES players(id),
		to_account INTEGER NOT NULL REFERENCES players(id),
		notes_json TEXT NOT NULL,
		reply_to INTEGER NOT NULL DEFAULT 0,
		created_at INTEGER NOT NULL,
		heard INTEGER NOT NULL DEFAULT 0);
CREATE TABLE discord_links (
		player_id INTEGER PRIMARY KEY REFERENCES players(id),
		discord_user_id TEXT NOT NULL UNIQUE,
		discord_username TEXT NOT NULL,
		discord_display_name TEXT NOT NULL DEFAULT '',
		discord_linked_at INTEGER NOT NULL,
		discord_visible INTEGER NOT NULL DEFAULT 0);
CREATE TABLE discord_role_sync (
		player_id INTEGER PRIMARY KEY REFERENCES players(id),
		refresh_sealed TEXT NOT NULL,
		key_id TEXT NOT NULL,
		enabled_at INTEGER NOT NULL,
		last_push_at INTEGER NOT NULL DEFAULT 0,
		checked_at INTEGER NOT NULL DEFAULT 0,
		last_values_json TEXT NOT NULL DEFAULT '',
		failures INTEGER NOT NULL DEFAULT 0);
CREATE TABLE admin_audit (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		at INTEGER NOT NULL,
		actor TEXT NOT NULL,
		action TEXT NOT NULL,
		target TEXT NOT NULL DEFAULT '',
		reason TEXT NOT NULL DEFAULT '',
		detail_json TEXT NOT NULL DEFAULT '');
CREATE TABLE content_revisions (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		kind TEXT NOT NULL,
		body_json TEXT NOT NULL,
		note TEXT NOT NULL DEFAULT '',
		actor TEXT NOT NULL,
		created_at INTEGER NOT NULL,
		published_at INTEGER NOT NULL DEFAULT 0,
		effective_day INTEGER NOT NULL DEFAULT 0);
CREATE TABLE player_days (
		player_id INTEGER NOT NULL REFERENCES players(id),
		day INTEGER NOT NULL,
		visits INTEGER NOT NULL DEFAULT 0,
		minutes INTEGER NOT NULL DEFAULT 0,
		last_at INTEGER NOT NULL DEFAULT 0,
		PRIMARY KEY (player_id, day)) WITHOUT ROWID;
INSERT INTO admin_audit (id, at, actor, action, target, reason, detail_json) VALUES (1, 1795230000, 'cli', 'ban', 'player:5', 'Chửi bậy nhiều lần', '{"until":1797822000}');
INSERT INTO blocks (blocker, blocked, created_at) VALUES (2, 5, 1795230000);
INSERT INTO content_revisions (id, kind, body_json, note, actor, created_at, published_at, effective_day) VALUES (1, 'questions', '{"rows":[{"id":"q_1","text":"1 + 1 = ?"}]}', 'Sửa câu 1', 'admin-1', 1795230000, 1795230000, 20779);
INSERT INTO content_revisions (id, kind, body_json, note, actor, created_at, published_at, effective_day) VALUES (2, 'daily', '{"rows":[]}', '', 'admin-1', 1795230000, 0, 0);
INSERT INTO discord_links (player_id, discord_user_id, discord_username, discord_display_name, discord_linked_at, discord_visible) VALUES (1, '900000000000000', 'sinhvien_0', 'Sinh viên 0', 1795230000, 1);
INSERT INTO discord_links (player_id, discord_user_id, discord_username, discord_display_name, discord_linked_at, discord_visible) VALUES (3, '900000000000002', 'sinhvien_2', 'Sinh viên 2', 1795230000, 0);
INSERT INTO discord_role_sync (player_id, refresh_sealed, key_id, enabled_at, last_push_at, checked_at, last_values_json, failures) VALUES (1, 'c2VhbGVkLXRva2VuLW1hZGUtdXA=', 'key-1', 1795230000, 1795230060, 1795230060, '{"year":1,"drl":3}', 0);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (1, 1, 'checkin', '20778', 3, 20778, 1795230000);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (2, 2, 'minigame', '20779', 10, 20779, 1795316400);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (3, 3, 'checkin', '20780', 3, 20780, 1795402800);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (4, 4, 'minigame', '20781', 10, 20781, 1795489200);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (5, 5, 'checkin', '20782', 3, 20782, 1795575600);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (6, 6, 'minigame', '20783', 10, 20783, 1795662000);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (8, 1, 'minigame', '20785', 10, 20785, 1795834800);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (9, 2, 'checkin', '20786', 3, 20786, 1795921200);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (10, 3, 'minigame', '20787', 10, 20787, 1796007600);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (11, 4, 'checkin', '20788', 3, 20788, 1796094000);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (12, 5, 'minigame', '20789', 10, 20789, 1796180400);
INSERT INTO drl_events (id, player_id, source, ref, amount, day, created_at) VALUES (13, 6, 'checkin', '20790', 3, 20790, 1796266800);
INSERT INTO friendships (user_a, user_b, status, created_at) VALUES (1, 2, 1, 1795230000);
INSERT INTO friendships (user_a, user_b, status, created_at) VALUES (3, 1, 0, 1795230060);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (1, 1, 0, 0, 0, 1200, 1216);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (1, 2, 1, 1, 0, 1200, 1184);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (2, 2, 0, 0, 0, 1200, 1216);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (2, 3, 1, 1, 0, 1200, 1184);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (3, 3, 0, 0, 0, 1200, 1200);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (3, 4, 1, 1, 0, 1200, 1200);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (4, 4, 0, 0, 0, 1200, 1216);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (4, 5, 1, 1, 0, 1200, 1184);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (5, 5, 0, 0, 0, 1200, 1216);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (5, 6, 1, 1, 1, 1200, 1184);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (6, 6, 0, 0, 0, 1200, 1200);
INSERT INTO match_players (match_id, player_id, team, seat, left, rating_before, rating_after) VALUES (6, 1, 1, 1, 0, 1200, 1200);
INSERT INTO matches (id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at) VALUES (1, 'basketball_versus', '1v1', 'UIT', 'loc_court_1', 11, 0, 0, 1, 1795230000, 1795230240);
INSERT INTO matches (id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at) VALUES (2, 'badminton', '1v1', 'UIT', 'loc_court_2', 11, 1, 0, 1, 1795230600, 1795230840);
INSERT INTO matches (id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at) VALUES (3, 'basketball_versus', '1v1', 'UIT', 'loc_court_1', 11, 2, 0, 0, 1795231200, 1795231440);
INSERT INTO matches (id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at) VALUES (4, 'badminton', '1v1', 'UIT', 'loc_court_2', 11, 3, 0, 1, 1795231800, 1795232040);
INSERT INTO matches (id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at) VALUES (5, 'basketball_versus', '1v1', 'UIT', 'loc_court_1', 11, 4, 0, 1, 1795232400, 1795232640);
INSERT INTO matches (id, game, mode, room, court, score_a, score_b, winner, rated, started_at, ended_at) VALUES (6, 'badminton', '1v1', 'UIT', 'loc_court_2', 11, 5, 0, 0, 1795233000, 1795233240);
INSERT INTO meta (key, value) VALUES ('schema_version', '13');
INSERT INTO meta (key, value) VALUES ('activity_since', '20778');
INSERT INTO meta (key, value) VALUES ('discord_feed_week', '1795143600');
INSERT INTO piano_letters (id, from_account, to_account, notes_json, reply_to, created_at, heard) VALUES (1, 1, 2, '[[0,60],[250,64],[500,67]]', 0, 1795230000, 0);
INSERT INTO piano_letters (id, from_account, to_account, notes_json, reply_to, created_at, heard) VALUES (2, 2, 1, '[[0,72]]', 1, 1795230030, 1);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (1, 20778, 1, 0, 1795230000);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (1, 20785, 2, 35, 1795834800);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (2, 20779, 2, 5, 1795316400);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (2, 20786, 3, 40, 1795921200);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (3, 20780, 3, 10, 1795402800);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (3, 20787, 1, 45, 1796007600);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (4, 20781, 1, 15, 1795489200);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (4, 20788, 2, 50, 1796094000);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (5, 20782, 2, 20, 1795575600);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (5, 20789, 3, 55, 1796180400);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (6, 20783, 3, 25, 1795662000);
INSERT INTO player_days (player_id, day, visits, minutes, last_at) VALUES (6, 20790, 1, 60, 1796266800);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (1, 'google:900000000000000000001', 'Nguyễn Thị Ánh Tuyết', 'major_se', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:00:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":0},"visited":["loc_gate","loc_toa_a"]}', '23990001', 13, 1795230000, 0, 0);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (2, 'google:900000000000000000002', 'Trần Đình Phước', 'major_cs', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":false,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:01:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":2},"quest_step":{"quest_first_day":1},"visited":["loc_gate","loc_toa_a"]}', '23990002', 13, 1795316400, 0, 0);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (3, 'google:900000000000000000003', 'Lê O''Neil', 'major_is', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:02:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":2},"visited":["loc_gate","loc_toa_a"]}', '23990003', 13, 1795402800, 0, 0);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (4, 'google:900000000000000000004', 'Phạm Gia Bảo', 'major_se', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":false,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:03:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":2},"quest_step":{"quest_first_day":3},"visited":["loc_gate","loc_toa_a"]}', '23990004', 13, 1795489200, 1795402800, 0);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (5, 'google:900000000000000000005', 'Đặng Hữu Nghĩa', 'major_cs', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:04:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":4},"visited":["loc_gate","loc_toa_a"]}', '23990005', 13, 1795575600, 0, 1797822000);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (6, 'google:900000000000000000006', 'Võ Uyên Nhi', 'major_is', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":false,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:05:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":2},"quest_step":{"quest_first_day":5},"visited":["loc_gate","loc_toa_a"]}', '23990006', 13, 1795662000, 0, 0);
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json, mssv, drl_total, last_login, chat_muted_until, banned_until) VALUES (7, 'deleted:7', 'Đã xóa', '', '', '', '', '', 0, 0, 0, 0);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (1, 'basketball_versus', 1216, 1, 0, 1795230240);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (2, 'basketball_versus', 1184, 0, 1, 1795230240);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (2, 'badminton', 1216, 1, 0, 1795230840);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (3, 'badminton', 1184, 0, 1, 1795230840);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (4, 'badminton', 1216, 1, 0, 1795232040);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (5, 'badminton', 1184, 0, 1, 1795232040);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (5, 'basketball_versus', 1216, 1, 0, 1795232640);
INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (6, 'basketball_versus', 1184, 0, 1, 1795232640);
INSERT INTO reports (id, reporter, target, reason, room, context_json, created_at, handled) VALUES (1, 2, 5, 2, 'UIT', '[{"at":1795230000,"name":"Đặng Hữu Nghĩa","text":"câu chat bị báo cáo; có dấu '' và \""}]', 1795230005, 0);
INSERT INTO reports (id, reporter, target, reason, room, context_json, created_at, handled) VALUES (2, 1, 5, 1, 'UIT', '[]', 1795230009, 1);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (1, 1, 'basketball_shootout', '', 10, 0.5, '{"helps":0,"made":5,"streak":0}', 1795230000);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (2, 2, 'piano', 'song_lac_troi:hard', 17, 0.875, '{"helps":1,"made":6,"streak":1}', 1795233600);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (3, 3, 'classroom_hotseat', 'standard', 24, 3.333333333333333148e-01, '{"helps":2,"made":7,"streak":2}', 1795237200);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (4, 4, 'basketball_shootout', '', 31, 0.5, '{"helps":3,"made":8,"streak":3}', 1795240800);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (5, 5, 'piano', 'song_lac_troi:hard', 38, 0.875, '{"helps":0,"made":9,"streak":4}', 1795244400);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (6, 6, 'classroom_hotseat', 'standard', 45, 3.333333333333333148e-01, '{"helps":1,"made":10,"streak":5}', 1795248000);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (8, 1, 'piano', 'song_lac_troi:hard', 59, 0.875, '{"helps":3,"made":12,"streak":7}', 1795255200);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (9, 2, 'classroom_hotseat', 'standard', 66, 3.333333333333333148e-01, '{"helps":0,"made":13,"streak":8}', 1795258800);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (10, 3, 'basketball_shootout', '', 73, 0.5, '{"helps":1,"made":14,"streak":9}', 1795262400);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (11, 4, 'piano', 'song_lac_troi:hard', 80, 0.875, '{"helps":2,"made":15,"streak":10}', 1795266000);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (12, 5, 'classroom_hotseat', 'standard', 87, 3.333333333333333148e-01, '{"helps":3,"made":16,"streak":11}', 1795269600);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (13, 6, 'basketball_shootout', '', 94, 0.5, '{"helps":0,"made":17,"streak":12}', 1795273200);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (15, 1, 'classroom_hotseat', 'standard', 108, 3.333333333333333148e-01, '{"helps":2,"made":19,"streak":14}', 1795280400);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (16, 2, 'basketball_shootout', '', 115, 0.5, '{"helps":3,"made":20,"streak":15}', 1795284000);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (17, 3, 'piano', 'song_lac_troi:hard', 122, 0.875, '{"helps":0,"made":21,"streak":16}', 1795287600);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (18, 4, 'classroom_hotseat', 'standard', 129, 3.333333333333333148e-01, '{"helps":1,"made":22,"streak":17}', 1795291200);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (19, 5, 'basketball_shootout', '', 136, 0.5, '{"helps":2,"made":23,"streak":18}', 1795294800);
INSERT INTO scores (id, player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (20, 6, 'piano', 'song_lac_troi:hard', 143, 0.875, '{"helps":3,"made":24,"streak":19}', 1795298400);
INSERT INTO sessions (token_hash, player_id, expires_at, created_at, replaced_by) VALUES ('5985e1752c7ca6cae56d5d1ef2d8412b28b0768e71d271dc2ee955a44e99459a', 1, 1795230120, 1795230000, 'b2150d9abce7024cdf966a1f55fa628b98121a78e3cbfd932c04f6a46433bc80');
INSERT INTO sessions (token_hash, player_id, expires_at, created_at, replaced_by) VALUES ('00903b35b33dc80d9058e53bea6d93acca59e2dbd81e4dd47a346422c51729f2', 2, 1797044400, 1795230000, '');
INSERT INTO sessions (token_hash, player_id, expires_at, created_at, replaced_by) VALUES ('17b9639c99eebb8bf27dc599a4ae762accf05843cd8d926270098df9403f6c83', 3, 1797130800, 1795230000, '');
INSERT INTO sessions (token_hash, player_id, expires_at, created_at, replaced_by) VALUES ('52300c648d7bf3be9967637971f2df7210fc207355efc3cffdd86324cc972f20', 4, 1797217200, 1795230000, '');
INSERT INTO sessions (token_hash, player_id, expires_at, created_at, replaced_by) VALUES ('157e5cb60fc7878567fdfe13b440da4eb5ff2c7c4047602551de80dd6e2138b3', 5, 1797303600, 1795230000, '');
INSERT INTO sessions (token_hash, player_id, expires_at, created_at, replaced_by) VALUES ('b2150d9abce7024cdf966a1f55fa628b98121a78e3cbfd932c04f6a46433bc80', 1, 1798686000, 1795230000, '');
DELETE FROM sqlite_sequence;
INSERT INTO sqlite_sequence (name, seq) VALUES ('players', 7);
INSERT INTO sqlite_sequence (name, seq) VALUES ('scores', 21);
INSERT INTO sqlite_sequence (name, seq) VALUES ('matches', 6);
INSERT INTO sqlite_sequence (name, seq) VALUES ('drl_events', 14);
INSERT INTO sqlite_sequence (name, seq) VALUES ('reports', 2);
INSERT INTO sqlite_sequence (name, seq) VALUES ('piano_letters', 2);
INSERT INTO sqlite_sequence (name, seq) VALUES ('admin_audit', 1);
INSERT INTO sqlite_sequence (name, seq) VALUES ('content_revisions', 2);
CREATE INDEX scores_by_game ON scores (game, created_at);
CREATE INDEX scores_by_song ON scores (game, song_id, created_at);
CREATE UNIQUE INDEX friendships_pair ON friendships (min(user_a, user_b), max(user_a, user_b));
CREATE INDEX drl_by_day ON drl_events (player_id, day);
CREATE INDEX piano_letters_to ON piano_letters (to_account, created_at);
CREATE INDEX admin_audit_by_target ON admin_audit (target, id);
CREATE INDEX content_revisions_by_kind ON content_revisions (kind, id);
CREATE INDEX player_days_by_day ON player_days (day);
CREATE INDEX scores_by_player ON scores (player_id, game, song_id, created_at);
CREATE INDEX sessions_by_player ON sessions (player_id);
CREATE INDEX sessions_by_replaced ON sessions (replaced_by);
CREATE INDEX friendships_by_a ON friendships (user_a, status);
CREATE INDEX friendships_by_b ON friendships (user_b, status);
CREATE INDEX match_players_by_player ON match_players (player_id, match_id);
CREATE INDEX scores_by_time ON scores (created_at, game, player_id);
CREATE INDEX matches_by_end ON matches (ended_at);
CREATE INDEX drl_by_time ON drl_events (day, source, player_id);
