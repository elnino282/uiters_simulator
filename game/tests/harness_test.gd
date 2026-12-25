extends SceneTreeTest
## godot --headless --path game --script res://tests/harness_test.gd
## The harness itself (support/scene_tree_test.gd, support/net_test_support.gd): small suites that go wrong in one way each
## run as their own process, so that their exit code and their summary line, which the runner reads, are the real ones.
## A check that fails, an error nobody declared (from a script, the engine or another thread), a script error, a wait that
## ran out and a fixed known bug make a suite red; declared errors and an open known bug do not.

const CHILD := "user://harness_child_%d.gd"
const EMPTY := "\tpass"

var _child := CHILD % OS.get_process_id()


func run_tests() -> void:
	# [what, body, helpers, checks, failures, text of the output]
	var cases: Array[Array] = [
		["A suite whose checks hold", "\tcheck(1 + 1 == 2, \"sum\")", "", 1, 0, ""],
		["A suite that checks nothing says so", EMPTY, "", 0, 0, ""],
		["A failed check", "\tcheck(1 + 1 == 3, \"sum\")", "", 1, 1, "FAIL: sum"],
		["A failed check_eq names both values", "\tcheck_eq(2, 3, \"sum\")", "", 1, 1, "FAIL: sum (expected 3, got 2)"],
		["An error of a script", "\tpush_error(\"the ball is lost\")", "", 1, 1, "Unexpected error: the ball is lost"],
		["An error of the engine", "\tload(\"res://no_such_scene.tscn\")", "", 2, 2, "Unexpected error: Failed loading resource: res://no_such_scene.tscn"],
		["An error in another thread", "\tvar thread := Thread.new()\n\tthread.start(func() -> void: push_error(\"the ball is lost\"))\n\tthread.wait_to_finish()",
				"", 1, 1, "Unexpected error: the ball is lost"],
		["A warning is no error", "\tpush_warning(\"the ball is lost\")", "", 0, 0, ""],
		["A script error", "\t_break()", "func _break() -> void:\n\tvar none := []\n\tprint(none[3])", 1, 1, "Unexpected error: Out of bounds"],
		["A script error cannot be declared", "\texpect_error(\"Out of bounds get index\")\n\t_break()",
				"func _break() -> void:\n\tvar none := []\n\tprint(none[3])", 2, 1, "Unexpected error: Out of bounds"],
		["An expected error that comes", "\texpect_error(\"the ball is lost\")\n\tpush_error(\"the ball is lost in round 3\")", "", 1, 0, ""],
		["An expected error that never comes", "\texpect_error(\"the ball is lost\")", "", 1, 1, "The expected error \"the ball is lost\" came"],
		["An expected error excuses no other", "\texpect_error(\"the ball is lost\")\n\tpush_error(\"the ball is lost\")\n\tpush_error(\"the net is torn\")",
				"", 2, 1, "Unexpected error: the net is torn"],
		["An allowed error may come", "\tallow_error(\"the ball is lost\", \"only on some runs\")\n\tpush_error(\"the ball is lost\")", "", 0, 0, ""],
		["An allowed error may stay away", "\tallow_error(\"the ball is lost\", \"only on some runs\")", "", 0, 0, ""],
		["A declaration that fits everything", "\tallow_error(\"a\", \"noise\")\n\tpush_error(\"the ball is lost\")", "", 1, 1, "is too short to name one"],
		["An open known bug", "\tknown_bug(\"TB-00\", false, \"the ball stays in\")", "", 1, 0, "KNOWN BUG TB-00: the ball stays in"],
		["A known bug that is fixed", "\tknown_bug(\"TB-00\", true, \"the ball stays in\")", "", 1, 1, "FAIL: TB-00 looks fixed"],
		["A wait that ran out and was ignored", "\tawait NetTestSupport.wait_until(self, _never, 0.05)", "", 1, 1, "Timed out: await NetTestSupport.wait_until"],
		["the same through a suite's own helper", "\tawait _wait(_never)",
				"func _wait(condition: Callable) -> bool:\n\treturn await NetTestSupport.wait_until(self, condition, 0.05)", 1, 1, "Timed out: await _wait(_never)"],
		["A wait that ran out and was read", "\tcheck(not await NetTestSupport.wait_until(self, _never, 0.05), \"nothing came\")", "", 1, 0, ""],
		["A wait that was answered", "\tawait NetTestSupport.wait_until(self, func() -> bool: return true, 0.05)", "", 0, 0, ""],
	]
	for case in cases:
		_run_case(case)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_child))


func _run_case(case: Array) -> void:
	var file := FileAccess.open(_child, FileAccess.WRITE)
	file.store_string("extends SceneTreeTest\n\n\nfunc run_tests() -> void:\n%s\n\n\nfunc _never() -> bool:\n\treturn false\n\n\n%s\n" % [case[1], case[2]])
	file.close()
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script",
			ProjectSettings.globalize_path(_child)], output, true)
	var text := "".join(output)
	var summary := "%s: %d checks, %d failures" % [_child.get_file().get_basename().to_upper(), case[3], case[4]]
	var ok: bool = code == (1 if case[4] > 0 else 0) and text.contains(summary) and (str(case[5]).is_empty() or text.contains(case[5]))
	check(ok, "%s: exit %d; expected \"%s\" and \"%s\" in:\n%s" % [case[0], code, summary, case[5], text.indent("    | ")])
