extends Node
## Runs every `test_*.gd` under res://tests and exits with a status code.
##
##   godot --headless --path . res://tests/test_runner.tscn
##   godot --headless --path . res://tests/test_runner.tscn -- --only=rhythm
##
## `--only=<text>` keeps the scripts and test methods whose path or name
## contains <text>. The exit code is 0 when everything passed, 1 otherwise.

const TEST_ROOT := "res://tests"
const SCRIPT_PREFIX := "test_"
const METHOD_PREFIX := "test_"
## Where the game keeps progress while the tests run. Scenes under test
## save as they would in play, and must not write over a real save.
const TEST_SAVE_PATH := "user://test_save.json"
## And where it keeps the options. The tests begin with none chosen,
## whatever the player has chosen for themselves.
const TEST_SETTINGS_PATH := "user://test_settings.json"
## And where it records its duels.
const TEST_REPLAY_DIR := "user://test_replays"
## And where the practice range keeps its best drills.
const TEST_DRILL_BESTS_PATH := "user://test_drill_bests_of_the_range.json"

## The longest one test may run, in seconds by the clock on the wall. A
## test that waits for something that never comes would otherwise hold
## the suite until CI gave up on it, without a word of which test it was.
## A test caught in a loop that never awaits cannot be stopped this way,
## so loops in tests have a limit of their own.
const TEST_PATIENCE_SECONDS := 120

var _catcher := TestErrorCatcher.new()
var _only := ""
var _passed := 0
var _failed: Array[String] = []
## The test that is running, as it is reported, or "" between tests.
var _running := ""
var _finished := false


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			_only = argument.trim_prefix("--only=")
	_keep_to_the_tests_files()
	DirAccess.remove_absolute(TEST_SAVE_PATH)
	_empty(TEST_REPLAY_DIR)
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	DirAccess.remove_absolute(TEST_DRILL_BESTS_PATH)
	Settings.reset()
	OS.add_logger(_catcher)
	await _run_all()
	_finish()


## Points the game at the tests' own files. A test may point it elsewhere
## for a while, and one that stopped part-way would leave it there for
## every test after it.
func _keep_to_the_tests_files() -> void:
	Session.save_path = TEST_SAVE_PATH
	Session.replay_dir = TEST_REPLAY_DIR
	Session.drill_bests_path = TEST_DRILL_BESTS_PATH
	Settings.path = TEST_SETTINGS_PATH


## Tidies up, says how it went and ends the run. It does so once: when the
## last test is done, or when a test has run out of time.
func _finish() -> void:
	if _finished:
		return
	_finished = true
	OS.remove_logger(_catcher)
	DirAccess.remove_absolute(TEST_SAVE_PATH)
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	DirAccess.remove_absolute(TEST_DRILL_BESTS_PATH)
	# And what was put aside, or left part-written, beside them.
	for path in [TEST_SAVE_PATH, TEST_SETTINGS_PATH, TEST_DRILL_BESTS_PATH]:
		DirAccess.remove_absolute(path + KeptFile.WRITING)
		DirAccess.remove_absolute(path + KeptFile.UNREADABLE)
	_empty(TEST_REPLAY_DIR)
	DirAccess.remove_absolute(TEST_REPLAY_DIR)
	StrokePace.settle_now()
	_report()
	get_tree().quit(0 if _failed.is_empty() and _passed > 0 else 1)


func _empty(directory: String) -> void:
	for path in DuelRecording.paths_in(directory):
		DirAccess.remove_absolute(path)


func _run_all() -> void:
	var scripts := _find_test_scripts(TEST_ROOT)
	scripts.sort()
	for path in scripts:
		await _run_script(path)


func _find_test_scripts(directory: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(directory)
	if dir == null:
		push_error("Could not open %s" % [directory])
		return found
	for subdirectory in dir.get_directories():
		found.append_array(_find_test_scripts(directory.path_join(subdirectory)))
	for file in dir.get_files():
		if file.begins_with(SCRIPT_PREFIX) and file.ends_with(".gd") and file != "test_runner.gd":
			found.append(directory.path_join(file))
	return found


func _run_script(path: String) -> void:
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		_failed.append("%s: could not be loaded" % [path])
		_catcher.take_errors()
		return
	var instance: Variant = script.new()
	if instance is not TestCase:
		_failed.append("%s: does not extend TestCase" % [path])
		if instance is Node:
			instance.free()
		return
	var test := instance as TestCase
	add_child(test)
	var label := path.trim_prefix(TEST_ROOT + "/")
	_fail_on_errors(label, "as the script was set up")
	for method in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with(METHOD_PREFIX):
			continue
		if not _only.is_empty() and not (_only in path or _only in method_name):
			continue
		await _run_test(test, label, method_name)
	remove_child(test)
	test.queue_free()
	# Let it go now, so that an error in its going is put down to this
	# script, and not to the first test of the next.
	await get_tree().process_frame
	_fail_on_errors(label, "as the script was let go")


## Fails the script `label` for each engine error raised outside its tests.
func _fail_on_errors(label: String, when: String) -> void:
	var errors := _catcher.take_errors()
	if errors.is_empty():
		return
	print("  FAIL  %s (%s)" % [label, when])
	for error in errors:
		print("          engine error: %s" % [error])
		_failed.append("%s: engine error %s: %s" % [label, when, error])


func _run_test(test: TestCase, label: String, method_name: String) -> void:
	var full_name := "%s::%s" % [label, method_name]
	_running = full_name
	get_tree().create_timer(TEST_PATIENCE_SECONDS, true, false, true).timeout.connect(
		_on_out_of_patience.bind(full_name)
	)
	test.reset_state()
	test.before_each()
	await test.call(method_name)
	# Before after_each, so that it tidies up the tests' own files.
	_keep_to_the_tests_files()
	test.after_each()
	test.free_managed()
	# Let queued frees and deferred calls settle before the next test.
	await get_tree().process_frame
	_running = ""

	var problems: Array[String] = test.failures.duplicate()
	var errors := _catcher.take_errors()
	if not test.allow_errors:
		for error in errors:
			problems.append("engine error: %s" % [error])
	if test.checks == 0:
		problems.append("made no checks")

	if problems.is_empty():
		_passed += 1
		print("  pass  %s" % [full_name])
		return
	print("  FAIL  %s" % [full_name])
	for problem in problems:
		print("          %s" % [problem])
		_failed.append("%s: %s" % [full_name, problem])


## Fails the test `full_name` if it is still running, and ends the run:
## whatever it waits for is still waited for, and more tests beside it
## would say little that could be trusted.
func _on_out_of_patience(full_name: String) -> void:
	if _finished or _running != full_name:
		return
	var problem := "did not finish within %d seconds" % [TEST_PATIENCE_SECONDS]
	print("  FAIL  %s" % [full_name])
	print("          %s" % [problem])
	_failed.append("%s: %s" % [full_name, problem])
	# What went wrong on the way is most likely why.
	for error in _catcher.take_errors():
		print("          engine error: %s" % [error])
		_failed.append("%s: engine error: %s" % [full_name, error])
	print("          the run stops here")
	_finish()


func _report() -> void:
	print("")
	if _passed == 0 and _failed.is_empty():
		print("No tests were found.")
		return
	var failed_tests := {}
	for entry in _failed:
		failed_tests[entry.get_slice(": ", 0)] = true
	print("%d passed, %d failed" % [_passed, failed_tests.size()])
