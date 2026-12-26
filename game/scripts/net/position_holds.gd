class_name PositionHolds
extends RefCounted
## Server-authoritative campus and shared-level position holds persisted beside the database
## (NetServer.maintenance_dir), so a restart or crash does not send reconnecting players back to SPAWN
## and clamp them off-camera under SEC-M2. Follows OpenRooms: static, atomic temp+rename writes,
## zero I/O when `dir` is empty. Only confirmed server positions and account IDs are stored — never
## peer IDs, session tokens, emails, Google IDs or `placed` flags.

const FILE_NAME := "position_holds.json"
const SCHEMA_VERSION := 1
const MAX_FILE_BYTES := 2 * 1024 * 1024
const MAX_ENTRIES := 10000
const MAX_LEVEL_LEN := 64


## Loads valid, non-expired holds from `dir/position_holds.json`.
## Returns `{account_id: {"campus": Vector2, "level": StringName, "at": Vector2, "until_unix": float}}`.
## Rejects corrupt JSON, wrong types, non-finite or out-of-bounds coordinates, unknown shared levels,
## expired timestamps and excessive file sizes without crashing startup.
static func read(dir: String, now_unix: float, max_ttl: float, shared_levels: SharedLevels) -> Dictionary[int, Dictionary]:
	var out: Dictionary[int, Dictionary] = {}
	if dir.is_empty():
		return out
	var path := dir.path_join(FILE_NAME)
	if not FileAccess.file_exists(path):
		return out
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("NetServer: cannot read %s; starting without persisted position holds" % path)
		return out
	var length := file.get_length()
	if length <= 0 or length > MAX_FILE_BYTES:
		file.close()
		push_warning("NetServer: ignoring %s (unexpected size %d bytes)" % [path, length])
		return out
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_warning("NetServer: ignoring corrupt %s" % path)
		return out
	var root := json.data as Dictionary
	if not _is_number(root.get("version")) or int(root.get("version")) != SCHEMA_VERSION:
		push_warning("NetServer: ignoring %s (unsupported version)" % path)
		return out
	var raw_holds: Variant = root.get("holds")
	if not (raw_holds is Dictionary):
		push_warning("NetServer: ignoring %s (missing holds object)" % path)
		return out
	var count := 0
	for raw_account: Variant in (raw_holds as Dictionary).keys():
		if count >= MAX_ENTRIES:
			break
		var account := _parse_account_id(raw_account)
		if account <= 0:
			continue
		var entry: Variant = (raw_holds as Dictionary)[raw_account]
		if not (entry is Dictionary):
			continue
		var parsed := _parse_entry(entry as Dictionary, now_unix, max_ttl, shared_levels)
		if parsed.is_empty():
			continue
		out[account] = parsed
		count += 1
	return out


## Atomically writes `holds` (`{account_id: {"campus": Vector2, "level": StringName, "at": Vector2, "until_unix": float, "online"?: bool}}`)
## to `dir/position_holds.json`. Enforces the same MAX_ENTRIES and UTF-8 MAX_FILE_BYTES limits as read():
## when trimming is needed, online entries are kept first, then offline holds with the latest expiry.
## Preserves any existing snapshot if writing or renaming fails.
static func write(dir: String, holds: Dictionary, now_unix: float, max_ttl: float) -> bool:
	if dir.is_empty():
		return false
	var candidates: Array[Dictionary] = []
	for raw_account: Variant in holds.keys():
		var account := int(raw_account)
		if account <= 0 or not (holds[raw_account] is Dictionary):
			continue
		var h: Dictionary = holds[raw_account]
		var until_unix := minf(float(h.get("until_unix", 0.0)), now_unix + max_ttl)
		if not is_finite(until_unix) or until_unix <= now_unix:
			continue
		var campus: Variant = h.get("campus")
		var at: Variant = h.get("at")
		if not (campus is Vector2) or not (at is Vector2):
			continue
		var c: Vector2 = campus
		var a: Vector2 = at
		if not c.is_finite() or not a.is_finite():
			continue
		if not _in_campus_bounds(c):
			continue
		var level_str := String(h.get("level", &""))
		if level_str.length() > MAX_LEVEL_LEN:
			continue
		candidates.append({
			"key": str(account),
			"online": bool(h.get("online", false)),
			"until_unix": until_unix,
			"data": {
				"campus": [c.x, c.y],
				"level": level_str,
				"at": [a.x, a.y],
				"expires_at_unix": until_unix,
			},
		})
	# Keep online entries first, then newest/latest-expiring offline holds.
	candidates.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if bool(x.online) != bool(y.online):
			return bool(x.online)
		return float(x.until_unix) > float(y.until_unix)
	)
	if candidates.size() > MAX_ENTRIES:
		candidates.resize(MAX_ENTRIES)
	# Single-pass O(N) UTF-8 byte budget so we never re-stringify the whole snapshot in a loop.
	var base_overhead := JSON.stringify({"version": SCHEMA_VERSION, "holds": {}}).to_utf8_buffer().size()
	var budget := MAX_FILE_BYTES - base_overhead
	var serialized: Dictionary = {}
	var used := 0
	for i in candidates.size():
		var item: Dictionary = candidates[i]
		var entry_json := JSON.stringify({String(item.key): item.data})
		# Strip surrounding '{' and '}' (2 bytes), add ',' separator (1 byte) after first entry.
		var entry_bytes := entry_json.to_utf8_buffer().size() - 2 + (1 if not serialized.is_empty() else 0)
		if used + entry_bytes > budget:
			break
		serialized[item.key] = item.data
		used += entry_bytes
	var payload := JSON.stringify({
		"version": SCHEMA_VERSION,
		"holds": serialized,
	})
	if payload.to_utf8_buffer().size() > MAX_FILE_BYTES:
		push_warning("NetServer: position_holds snapshot exceeds %d UTF-8 bytes; keeping previous snapshot" % MAX_FILE_BYTES)
		return false
	var path := dir.path_join(FILE_NAME)
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("NetServer: cannot write %s; position holds will not outlast a restart" % tmp)
		return false
	file.store_string(payload)
	file.flush()  # a full disk shows only once the buffer is written
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("NetServer: failed writing %s (error %d)" % [tmp, write_err])
		return false
	var rename_err := DirAccess.rename_absolute(tmp, path)
	if rename_err != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("NetServer: failed replacing %s (error %d)" % [path, rename_err])
		return false
	return true


static func _parse_entry(entry: Dictionary, now_unix: float, max_ttl: float, shared_levels: SharedLevels) -> Dictionary:
	var raw_exp: Variant = entry.get("expires_at_unix")
	if not _is_number(raw_exp):
		return {}
	var exp := float(raw_exp)
	if not is_finite(exp) or exp <= now_unix:
		return {}
	exp = minf(exp, now_unix + max_ttl)
	var campus := _parse_vec2(entry.get("campus"))
	if not campus.is_finite() or not _in_campus_bounds(campus):
		return {}
	var raw_level: Variant = entry.get("level", "")
	if not (raw_level is String):
		return {}
	var level_str := raw_level as String
	if level_str.length() > MAX_LEVEL_LEN:
		return {}
	var level_id := StringName()
	var at := campus
	if not level_str.is_empty():
		var candidate := StringName(level_str)
		if shared_levels == null or not shared_levels.is_shared(candidate):
			return {}
		var parsed_at := _parse_vec2(entry.get("at"))
		if not parsed_at.is_finite():
			return {}
		level_id = candidate
		at = shared_levels.clamp_to(candidate, parsed_at)
	else:
		if entry.has("at"):
			var parsed_at := _parse_vec2(entry.get("at"))
			if not parsed_at.is_finite():
				return {}
			at = parsed_at
	return {
		"campus": campus,
		"level": level_id,
		"at": at,
		"until_unix": exp,
	}


static func _parse_account_id(raw: Variant) -> int:
	if not (raw is String):
		return 0
	var s := raw as String
	if s.is_empty() or not s.is_valid_int():
		return 0
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 48 or c > 57:
			return 0
	var id := s.to_int()
	return id if id > 0 else 0


static func _parse_vec2(raw: Variant) -> Vector2:
	if not (raw is Array):
		return Vector2.INF
	var arr := raw as Array
	if arr.size() != 2 or not _is_number(arr[0]) or not _is_number(arr[1]):
		return Vector2.INF
	var v := Vector2(float(arr[0]), float(arr[1]))
	return v if v.is_finite() else Vector2.INF


static func _is_number(v: Variant) -> bool:
	return v is float or v is int


static func _in_campus_bounds(p: Vector2) -> bool:
	var r := NetMovementRules.CAMPUS_AREA
	return p.x >= r.position.x and p.x <= r.end.x and p.y >= r.position.y and p.y <= r.end.y
