@tool
extends EditorScript
## Script Editor ▸ File ▸ Run (Ctrl+Shift+X): re-import the campus layout into Campus2DPrototype.
## 1. Opens the prototype scene if needed. 2. Backs the .tscn up to .tmp/campus_backups/<time>/.
## 3. Updates only importer-owned data (see docs/campus/LAYOUT_WORKFLOW.md). 4. Saves the scene.
## Not undoable with Ctrl+Z: restore from the backup or from git.


func _run() -> void:
	var inputs := CampusReimport.load_inputs()
	if not inputs.errors.is_empty():
		for e in inputs.errors:
			push_error(e)
		printerr("Campus re-import aborted: %d validation error(s). Nothing changed." % inputs.errors.size())
		return
	var scene: Node = EditorInterface.get_edited_scene_root()
	if scene == null or scene.scene_file_path != CampusReimport.SCENE_PATH:
		EditorInterface.open_scene_from_path(CampusReimport.SCENE_PATH)
		scene = EditorInterface.get_edited_scene_root()
	if scene == null or scene.scene_file_path != CampusReimport.SCENE_PATH:
		printerr("Open %s first, then run this script again." % CampusReimport.SCENE_PATH)
		return
	var builder := CampusSceneBuilder.new(inputs.result, inputs.converter)
	var p := builder.plan(scene)
	var extra := PackedStringArray()
	if (p.changes as Array).is_empty():
		extra.append("No changes: scene left untouched.")
	else:
		EditorInterface.save_scene()
		extra.append("Backup: %s" % CampusReimport.backup_scene())
		p = builder.apply(scene as Node2D)
		EditorInterface.mark_scene_as_unsaved()
		extra.append("Saved: %s" % error_string(EditorInterface.save_scene()))
	var text := CampusReimport.full_report(inputs, p, "Campus re-import (apply)", extra)
	print(CampusSceneBuilder.report_markdown(p, "Campus re-import (apply)"))
	for line in extra:
		print(line)
	print("Full report: %s" % CampusReimport.write_report(text))
