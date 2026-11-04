extends SceneTree
## Headless campus re-import.
##   godot --headless --path game --script res://scripts/campus/campus_reimport_cli.gd -- --dry-run
##   godot --headless --path game --script res://scripts/campus/campus_reimport_cli.gd -- --apply
## --dry-run prints the diff only. --apply backs up the scene to .tmp/campus_backups/, applies and saves.
## Exit code 1 on validation errors. Report: .tmp/campus_reimport_report.md


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var apply := "--apply" in args
	var inputs := CampusReimport.load_inputs()
	if not inputs.errors.is_empty():
		for e in inputs.errors:
			push_error(e)
		print("Campus re-import aborted: %d validation error(s). Nothing changed." % inputs.errors.size())
		quit(1)
		return
	var packed := load(CampusReimport.SCENE_PATH) as PackedScene
	# Not added to the tree: gameplay _ready() must not run while re-importing.
	var scene := packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node2D
	var builder := CampusSceneBuilder.new(inputs.result, inputs.converter)
	var p: Dictionary
	var extra := PackedStringArray()
	if apply:
		p = builder.plan(scene)
		if (p.changes as Array).is_empty():
			extra.append("No changes: scene file left untouched.")
		else:
			var backup := CampusReimport.backup_scene()
			extra.append("Backup: %s" % (backup if backup != "" else "none (new scene)"))
			p = builder.apply(scene)
			var out := PackedScene.new()
			var err := out.pack(scene)
			if err == OK:
				err = ResourceSaver.save(out, CampusReimport.SCENE_PATH)
			extra.append("Saved %s: %s" % [CampusReimport.SCENE_PATH, error_string(err)])
			if err != OK:
				push_error("Saving failed: %s" % error_string(err))
	else:
		p = builder.plan(scene)
		extra.append("Dry run: nothing written.")
	var text := CampusReimport.full_report(inputs, p, "Campus re-import (%s)" % ("apply" if apply else "dry run"), extra)
	var report := CampusReimport.write_report(text)
	print(CampusSceneBuilder.report_markdown(p, "Campus re-import (%s)" % ("apply" if apply else "dry run")).split("\n").slice(0, 3))
	for line in extra:
		print(line)
	print("Report: %s" % report)
	scene.free()
	quit(0 if (p.get("errors", []) as Array).is_empty() else 1)
