@tool
extends EditorScript
## Script Editor ▸ File ▸ Run (Ctrl+Shift+X): preview what a campus re-import would change.
## Read-only: prints added / removed / moved / changed / locked objects and writes
## .tmp/campus_reimport_report.md. Nothing in the scene or on disk under res:// changes.


func _run() -> void:
	var inputs := CampusReimport.load_inputs()
	if not inputs.errors.is_empty():
		for e in inputs.errors:
			push_error(e)
		printerr("Campus re-import preview: %d validation error(s)." % inputs.errors.size())
		return
	var scene: Node = EditorInterface.get_edited_scene_root()
	var temporary := false
	if scene == null or scene.scene_file_path != CampusReimport.SCENE_PATH:
		scene = (load(CampusReimport.SCENE_PATH) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		temporary = true
	var p := CampusSceneBuilder.new(inputs.result, inputs.converter).plan(scene)
	var text := CampusReimport.full_report(inputs, p, "Campus re-import preview (dry run)")
	print(CampusSceneBuilder.report_markdown(p, "Campus re-import preview (dry run)"))
	print("Full report: %s" % CampusReimport.write_report(text))
	if temporary:
		scene.free()
