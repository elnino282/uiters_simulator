class_name CampusLayoutImporter
extends RefCounted
## Parses and validates the Phase 01 export (campus_layout.json, campus_metadata.json,
## optional assets_manifest.json). Parsing only: no coordinate conversion, no scene changes.
## Problems are reported in Result.errors / warnings / unsupported, never silently dropped.

const SUPPORTED_SCHEMA := "1.0.0"
const CATEGORIES: PackedStringArray = [
	"building", "structure_unidentified", "gate", "gate_structure", "fence", "road", "walkway", "pavement",
	"court_or_plaza", "court_marking", "lawn", "tree", "vegetation", "street_lamp", "site_furniture",
	"ground_surface_unidentified", "unclassified",
]
const REQUIRED_RECORD_FIELDS: PackedStringArray = [
	"id", "name", "category", "source", "transform", "footprint", "classification", "needsReview", "childIds",
]
const REQUIRED_TRANSFORM_FIELDS: PackedStringArray = ["position", "quaternion", "scale", "rotationY", "kind"]
const REQUIRED_FOOTPRINT_FIELDS: PackedStringArray = ["polygons", "area", "method", "confidence", "approximate"]


class Result:
	extends RefCounted
	var ok: bool = false
	var data_dir: String = ""
	var layout: Dictionary = {}
	var metadata: Dictionary = {}
	var manifest: Dictionary = {}
	## Valid records sorted by id.
	var records: Array[Dictionary] = []
	var by_id: Dictionary = {}
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	## Geometry the 2D prototype cannot represent exactly (holes, polylines, points).
	var unsupported: PackedStringArray = []
	var counts: Dictionary = {}

	func records_in(categories: Array) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for r in records:
			if r.category in categories:
				out.append(r)
		return out

	func report_text() -> String:
		var lines := PackedStringArray()
		lines.append("# Campus layout import report")
		lines.append("")
		lines.append("- Source: `%s`" % data_dir)
		lines.append("- schemaVersion: %s, exportedAt: %s" % [layout.get("schemaVersion", "?"), layout.get("exportedAt", "?")])
		lines.append("- Result: %s — %d records, %d errors, %d warnings, %d unsupported-geometry notes" % [
			"OK" if ok else "FAILED", records.size(), errors.size(), warnings.size(), unsupported.size()])
		lines.append("")
		lines.append("## Records per category")
		var keys := counts.keys()
		keys.sort()
		for k in keys:
			lines.append("- %s: %d" % [k, counts[k]])
		for section in [["Errors", errors], ["Warnings", warnings], ["Unsupported geometry", unsupported]]:
			lines.append("")
			lines.append("## %s" % section[0])
			if (section[1] as PackedStringArray).is_empty():
				lines.append("- none")
			for item in section[1]:
				lines.append("- %s" % item)
		return "\n".join(lines) + "\n"


static func load_dir(dir: String) -> Result:
	var r := Result.new()
	r.data_dir = dir
	r.layout = _read_json(dir.path_join("campus_layout.json"), r, true)
	r.metadata = _read_json(dir.path_join("campus_metadata.json"), r, true)
	r.manifest = _read_json(dir.path_join("assets_manifest.json"), r, false)
	if r.errors.is_empty():
		validate(r)
	return r


static func from_dictionaries(layout: Dictionary, metadata: Dictionary, manifest: Dictionary = {}) -> Result:
	var r := Result.new()
	r.data_dir = "<in-memory>"
	r.layout = layout
	r.metadata = metadata
	r.manifest = manifest
	validate(r)
	return r


static func _read_json(path: String, r: Result, required: bool) -> Dictionary:
	if not FileAccess.file_exists(path):
		if required:
			r.errors.append("Missing file %s" % path)
		else:
			r.warnings.append("Optional file %s not found" % path)
		return {}
	var parser := JSON.new()
	var err := parser.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		r.errors.append("%s: JSON parse error at line %d: %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return {}
	if typeof(parser.data) != TYPE_DICTIONARY:
		r.errors.append("%s: top level must be an object" % path)
		return {}
	return parser.data


static func _finite(v: Variant) -> bool:
	return (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and is_finite(float(v))


static func _numbers(arr: Variant, n: int) -> bool:
	if typeof(arr) != TYPE_ARRAY or (arr as Array).size() != n:
		return false
	for v in arr:
		if not _finite(v):
			return false
	return true


static func _ring_area(ring: Array) -> float:
	var s := 0.0
	for i in ring.size():
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % ring.size()]
		s += float(a[0]) * float(b[1]) - float(b[0]) * float(a[1])
	return s * 0.5


static func validate(r: Result) -> void:
	var versions := {}
	for doc_name in ["layout", "metadata", "manifest"]:
		var doc: Dictionary = r.get(doc_name)
		if doc.is_empty():
			continue
		var v: Variant = doc.get("schemaVersion")
		versions[doc_name] = v
		if v != SUPPORTED_SCHEMA:
			r.errors.append("%s.schemaVersion is %s; supported: %s" % [doc_name, v, SUPPORTED_SCHEMA])
	var stamps := {}
	for doc_name in ["layout", "metadata", "manifest"]:
		var doc: Dictionary = r.get(doc_name)
		if not doc.is_empty():
			stamps[doc.get("exportedAt")] = true
	if stamps.size() > 1:
		r.errors.append("exportedAt differs between files (mixed export runs): %s" % [stamps.keys()])
	var md := r.metadata
	for key in ["axes", "worldToImage", "image", "gates", "units", "north"]:
		if not md.has(key):
			r.errors.append("campus_metadata.json missing '%s'" % key)
	if md.has("units") and md.units.get("realWorldScale") != "UNVERIFIED":
		r.warnings.append("metadata.units.realWorldScale is '%s' (expected UNVERIFIED unless a survey was added)" % md.units.get("realWorldScale"))
	if typeof(r.layout.get("records")) != TYPE_ARRAY:
		r.errors.append("campus_layout.json has no records array")
		return
	var seen := {}
	var valid: Array[Dictionary] = []
	for i in (r.layout.records as Array).size():
		var rec: Variant = r.layout.records[i]
		var label := "records[%d]" % i
		if typeof(rec) != TYPE_DICTIONARY:
			r.errors.append("%s is not an object" % label)
			continue
		var missing := PackedStringArray()
		for f in REQUIRED_RECORD_FIELDS:
			if not rec.has(f):
				missing.append(f)
		var id: Variant = rec.get("id")
		if typeof(id) != TYPE_STRING or (id as String).strip_edges().is_empty():
			r.errors.append("%s has a missing or empty id" % label)
			continue
		label = "%s (%s)" % [id, label]
		if seen.has(id):
			r.errors.append("Duplicate id %s" % id)
			continue
		seen[id] = true
		if not missing.is_empty():
			r.errors.append("%s missing fields: %s" % [label, ", ".join(missing)])
			continue
		if not (rec.category in CATEGORIES):
			r.errors.append("%s has unknown category '%s'" % [label, rec.category])
			continue
		var t: Dictionary = rec.transform
		var bad := false
		for f in REQUIRED_TRANSFORM_FIELDS:
			if not t.has(f):
				r.errors.append("%s transform missing %s" % [label, f])
				bad = true
		if bad:
			continue
		if not _numbers(t.position, 3) or not _numbers(t.quaternion, 4) or not _numbers(t.scale, 3) or not _finite(t.rotationY):
			r.errors.append("%s has a non-finite or malformed transform" % label)
			continue
		var q: Array = t.quaternion
		var qn := sqrt(float(q[0]) ** 2 + float(q[1]) ** 2 + float(q[2]) ** 2 + float(q[3]) ** 2)
		if absf(qn - 1.0) > 1e-4:
			r.errors.append("%s quaternion is not unit length (%f)" % [label, qn])
			continue
		if absf(float(q[0])) > 1e-4 or absf(float(q[2])) > 1e-4:
			r.unsupported.append("%s has pitch/roll in its quaternion; only yaw (rotationY) is used in 2D" % label)
		var fp: Dictionary = rec.footprint
		for f in REQUIRED_FOOTPRINT_FIELDS:
			if not fp.has(f):
				r.errors.append("%s footprint missing %s" % [label, f])
				bad = true
		if bad:
			continue
		var rings_ok := true
		for p_index in (fp.polygons as Array).size():
			var poly: Dictionary = fp.polygons[p_index]
			var rings: Array = [poly.get("outer", [])]
			rings.append_array(poly.get("holes", []))
			for k in rings.size():
				var ring: Array = rings[k]
				if ring.size() < 3:
					r.errors.append("%s polygon %d ring %d has fewer than 3 points" % [label, p_index, k])
					rings_ok = false
					continue
				for pt in ring:
					if not _numbers(pt, 2):
						r.errors.append("%s polygon %d ring %d has a malformed point" % [label, p_index, k])
						rings_ok = false
						break
				if not rings_ok:
					continue
				var a := _ring_area(ring)
				if k == 0 and a <= 0.0:
					r.errors.append("%s polygon %d outer ring has signed area %f (expected > 0)" % [label, p_index, a])
					rings_ok = false
				elif k > 0 and a >= 0.0:
					r.errors.append("%s polygon %d hole %d has signed area %f (expected < 0)" % [label, p_index, k, a])
					rings_ok = false
			if not (poly.get("holes", []) as Array).is_empty():
				r.unsupported.append("%s polygon %d has %d hole(s): drawn as real holes (keyhole bridge); collision uses the outer ring only" % [label, p_index, (poly.holes as Array).size()])
		if not rings_ok:
			continue
		if fp.polygons.is_empty() and rec.category != "gate":
			r.warnings.append("%s has no footprint polygon" % label)
		if fp.approximate and rec.category == "building":
			r.warnings.append("%s footprint is approximate (%s, %s)" % [label, fp.method, fp.confidence])
		if rec.has("extras") and rec.extras.has("polylines"):
			r.unsupported.append("%s carries %d centre-line polyline(s); used for fence collision only" % [label, (rec.extras.polylines as Array).size()])
		if rec.needsReview:
			r.counts["needs_review"] = int(r.counts.get("needs_review", 0)) + 1
		valid.append(rec)
	valid.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.id) < String(b.id))
	r.records = valid
	for rec in valid:
		r.by_id[rec.id] = rec
		r.counts[rec.category] = int(r.counts.get(rec.category, 0)) + 1
	# Cross-references.
	for rec in valid:
		if rec.get("parentId") != null and not r.by_id.has(rec.parentId):
			r.errors.append("%s parentId %s does not exist" % [rec.id, rec.parentId])
		for c in rec.childIds:
			if not r.by_id.has(c):
				r.errors.append("%s child %s does not exist" % [rec.id, c])
	if md.has("gates"):
		for g in md.gates:
			if not r.by_id.has(g.get("id")):
				r.errors.append("metadata gate %s has no layout record" % g.get("id"))
	r.ok = r.errors.is_empty()
