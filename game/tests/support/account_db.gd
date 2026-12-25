extends RefCounted
## The accounts database seen from outside AccountStore, for the account_* suites: a bare godot-sqlite connection that runs
## none of open()'s statements, a file's rows and schema as values to compare, and the SQL fixtures of
## tests/fixtures/db (written by account_fixture_cli.gd).

const FIXTURES := "res://tests/fixtures/db"


static func fixture(version: int) -> String:
	return "%s/v%02d.sql" % [FIXTURES, version]


## A bare connection to `path` (globalized), or null when the file cannot be opened.
static func connect_to(path: String) -> Object:
	var db: Object = ClassDB.instantiate(&"SQLite")
	db.set(&"path", path)
	db.set(&"verbosity_level", 0)
	return db if db.call(&"open_db") else null


## The rows of a query; [] also when it failed.
static func rows(db: Object, sql: String, bindings: Array = []) -> Array:
	return (db.get(&"query_result") as Array).duplicate(true) if db.call(&"query_with_bindings", sql, bindings) else []


## The tables of the game (not SQLite's own), by name.
static func tables(db: Object) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows(db, "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name"):
		out.append(str(row.name))
	return out


## What to order the rows of `table` by: as they were written, or by the key of a table WITHOUT ROWID.
static func _order(db: Object, table: String) -> String:
	if not str(rows(db, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?", [table])[0].sql).contains("WITHOUT ROWID"):
		return "rowid"
	var keys := rows(db, "PRAGMA table_info(%s)" % table).filter(func(row: Dictionary) -> bool: return row.pk > 0)
	keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pk < b.pk)
	return ", ".join(PackedStringArray(keys.map(func(row: Dictionary) -> String: return str(row.name))))


## table → every row of it, in the order of _order().
static func dump(db: Object) -> Dictionary:
	var out := {}
	for table in tables(db):
		out[table] = rows(db, "SELECT * FROM %s ORDER BY %s" % [table, _order(db, table)])
	return out


## What the schema says, whatever order the columns were added in: "table x" → {column: [type, not null, default, key]},
## "keys x" → its foreign keys, "index y" → [table, unique, columns, SQL].
static func shape(db: Object) -> Dictionary:
	var out := {}
	for table in tables(db):
		var columns := {}
		for column: Dictionary in rows(db, "PRAGMA table_info(%s)" % table):
			columns[column.name] = [column.type, column.notnull, column.dflt_value, column.pk]
		out["table " + table] = columns
		out["keys " + table] = rows(db, "PRAGMA foreign_key_list(%s)" % table)
		for index: Dictionary in rows(db, "PRAGMA index_list(%s)" % table):
			var sql := rows(db, "SELECT sql FROM sqlite_master WHERE type = 'index' AND name = ?", [index.name])
			out["index %s" % index.name] = [table, index.unique,
					rows(db, "PRAGMA index_info(%s)" % index.name).map(func(row: Dictionary) -> Variant: return row.name),
					sql[0].sql if not sql.is_empty() else null]
	return out


## What is wrong with the file itself: SQLite's own integrity check and rows that point at a row that is not there
## (foreign keys are off in the game, so nothing else would tell).
static func damage(db: Object) -> Array[String]:
	var out: Array[String] = []
	var integrity := rows(db, "PRAGMA integrity_check")
	if integrity.size() != 1 or str(integrity[0].integrity_check) != "ok":
		out.append("integrity_check: %s" % [integrity])
	for row: Dictionary in rows(db, "PRAGMA foreign_key_check"):
		out.append("%s row %s points at a missing row of %s" % [row.table, row.rowid, row.parent])
	return out


## The database as SQL text, one statement after the other, each ending with ";\n": tables, rows, then indexes.
static func to_sql(db: Object) -> String:
	var out := ""
	var schema := rows(db, "SELECT type, sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%' ORDER BY rowid")
	for entry: Dictionary in schema.filter(func(row: Dictionary) -> bool: return row.type == "table"):
		out += str(entry.sql) + ";\n"
	for table in tables(db) + (["sqlite_sequence"] as Array[String]):
		var columns := rows(db, "PRAGMA table_info(%s)" % table).map(func(row: Dictionary) -> String: return str(row.name))
		if table == "sqlite_sequence":
			columns = ["name", "seq"]
			out += "DELETE FROM sqlite_sequence;\n"  # the inserts above filled it; the last IDs may be of deleted rows
		var literals := columns.map(func(column: String) -> String: return "quote(\"%s\") AS \"%s\"" % [column, column])
		for row: Dictionary in rows(db, "SELECT %s FROM %s ORDER BY %s" % [", ".join(PackedStringArray(literals)), table, _order(db, table)]):
			out += "INSERT INTO %s (%s) VALUES (%s);\n" % [table, ", ".join(PackedStringArray(columns)),
					", ".join(PackedStringArray(columns.map(func(column: String) -> String: return str(row[column]))))]
	for entry: Dictionary in schema.filter(func(row: Dictionary) -> bool: return row.type != "table"):
		out += str(entry.sql) + ";\n"
	return out


## Makes the database file `path` from the SQL text at `sql_path`; false when a statement fails.
static func build(sql_path: String, path: String) -> bool:
	remove(path)
	var db := connect_to(path)
	if db == null:
		return false
	var ok: bool = db.call(&"query", "BEGIN")
	for statement in FileAccess.get_file_as_string(sql_path).replace("\r\n", "\n").split(";\n", false):
		ok = bool(db.call(&"query", statement)) and ok
	ok = bool(db.call(&"query", "COMMIT")) and ok
	db.call(&"close_db")
	return ok


## Removes a database file and what SQLite may have left beside it.
static func remove(path: String) -> void:
	for suffix: String in ["", "-journal", "-wal", "-shm"]:
		if FileAccess.file_exists(path + suffix):
			FileAccess.set_unix_permissions(path + suffix, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
			DirAccess.remove_absolute(path + suffix)
