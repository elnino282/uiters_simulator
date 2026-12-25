-- Accounts database, schema 2. Made by tests/support/account_fixture_cli.gd; do not edit.
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE players (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		google_sub TEXT NOT NULL UNIQUE,
		name TEXT NOT NULL DEFAULT '',
		major TEXT NOT NULL DEFAULT '',
		avatar_json TEXT NOT NULL DEFAULT '',
		created_at TEXT NOT NULL,
		progress_json TEXT NOT NULL DEFAULT '');
INSERT INTO meta (key, value) VALUES ('schema_version', '2');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (1, 'google:900000000000000000001', 'Nguyễn Thị Ánh Tuyết', 'major_se', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:00:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":0},"visited":["loc_gate","loc_toa_a"]}');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (2, 'google:900000000000000000002', 'Trần Đình Phước', 'major_cs', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":false,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:01:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":2},"quest_step":{"quest_first_day":1},"visited":["loc_gate","loc_toa_a"]}');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (3, 'google:900000000000000000003', 'Lê O''Neil', 'major_is', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:02:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":2},"visited":["loc_gate","loc_toa_a"]}');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (4, 'google:900000000000000000004', 'Phạm Gia Bảo', 'major_se', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":false,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:03:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":2},"quest_step":{"quest_first_day":3},"visited":["loc_gate","loc_toa_a"]}');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (5, 'google:900000000000000000005', 'Đặng Hữu Nghĩa', 'major_cs', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:04:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":4},"visited":["loc_gate","loc_toa_a"]}');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (6, 'google:900000000000000000006', 'Võ Uyên Nhi', 'major_is', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":false,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:05:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":2},"quest_step":{"quest_first_day":5},"visited":["loc_gate","loc_toa_a"]}');
INSERT INTO players (id, google_sub, name, major, avatar_json, created_at, progress_json) VALUES (7, 'google:900000000000000000007', 'Huỳnh Kỳ Lân', 'major_se', '{"bottom":"jeans","hair_colour":"hair_black","hair_style":"bun","lanyard":true,"skin":"skin_tan","top":"hoodie"}', '2026-11-21T03:06:00', '{"flags":["flag_opening_seen"],"items":["item_student_card"],"quest_status":{"quest_first_day":1},"quest_step":{"quest_first_day":6},"visited":["loc_gate","loc_toa_a"]}');
DELETE FROM sqlite_sequence;
INSERT INTO sqlite_sequence (name, seq) VALUES ('players', 7);
