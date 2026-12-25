class_name DayFiles
extends RefCounted
## Files of JSON lines, one for each Vietnam day (`<folder>/<YYYY-MM-DD>.jsonl`), as ServerMeasure and ServerHealth
## write them (PD-122, PD-128). Static and without shared state: read() runs on a worker thread.

const ENDING := ".jsonl"
## No file grows past it: a day of a few thousand visits is far below, and somebody who opens connections without end must
## not fill the disk.
const MAX_BYTES := 8 << 20


## Adds `line` to the file of day `day`. False when it cannot be written.
static func append(folder: String, day: int, line: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := path_of(folder, day)
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return false
	if file.get_length() >= MAX_BYTES:
		return true
	file.seek_end()
	return file.store_line(JSON.stringify(line))


## The lines of the days `first` to `last`, at most `most` of each: [{…line, day}], in the order they were written. A
## line that does not parse (a crash while it was written) is left out. A line takes some 5 KB of memory.
static func read(folder: String, first: int, last: int, most: int = MAX_BYTES) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for day in range(first, last + 1):
		var path := path_of(folder, day)
		if folder.is_empty() or not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var parser := JSON.new()
		var left := most
		while left > 0 and file.get_position() < file.get_length():
			left -= 1
			if parser.parse(file.get_line()) == OK and parser.data is Dictionary:
				var line: Dictionary = parser.data
				line.day = day
				out.append(line)
	return out


## The lines of the last day that has a file; null when none has.
static func read_latest(folder: String) -> Variant:
	var files := Array(DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray()).filter(
			func(file: String) -> bool: return file.ends_with(ENDING))
	if files.is_empty():
		return null
	var day := int(Time.get_unix_time_from_datetime_string((files.max() as String).trim_suffix(ENDING))) / DailyRules.DAY
	return read(folder, day, day)


## Deletes the files of the days before `day`.
static func drop_before(folder: String, day: int) -> void:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(ENDING) and file.trim_suffix(ENDING) < date_of(day):
			DirAccess.remove_absolute(folder.path_join(file))


static func path_of(folder: String, day: int) -> String:
	return folder.path_join(date_of(day) + ENDING)


## Day `day` (DailyRules.day_of) as YYYY-MM-DD.
static func date_of(day: int) -> String:
	return Time.get_date_string_from_unix_time(day * DailyRules.DAY)
