extends SceneTree
## Headless test runner.
##
## Usage: godot --headless --path . -s res://tests/framework/runner.gd [-- --filter=<text>]
## Discovers every test_*.gd under res://tests/unit and res://tests/integration,
## runs every method whose name starts with "test_", and exits with code 1 if
## any test failed. tools/run_tests.sh additionally fails the run if Godot
## printed any script or engine error, because Godot can exit 0 after them.

const TEST_ROOTS: Array[String] = ["res://tests/unit", "res://tests/integration"]

var _passed: int = 0
var _failed: int = 0
var _failure_lines: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter := _read_filter()
	var files: PackedStringArray = PackedStringArray()
	for root_dir in TEST_ROOTS:
		_collect_test_files(root_dir, files)
	files.sort()

	var started_ms := Time.get_ticks_msec()
	for path in files:
		if filter != "" and not path.contains(filter):
			continue
		await _run_file(path)

	var elapsed := (Time.get_ticks_msec() - started_ms) / 1000.0
	print("")
	for line in _failure_lines:
		print(line)
	print("Tests: %d passed, %d failed (%.2fs)" % [_passed, _failed, elapsed])
	quit(1 if _failed > 0 or (_passed == 0) else 0)


func _read_filter() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			return arg.trim_prefix("--filter=")
	return ""


func _collect_test_files(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_collect_test_files(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			out.append(dir_path.path_join(file))


func _run_file(path: String) -> void:
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		_failed += 1
		_record_failure(path, "<load>", "script failed to load or compile")
		return
	var instance: Object = script.new()
	var test_case := instance as TestCase
	if test_case == null:
		_failed += 1
		_record_failure(path, "<load>", "script does not extend TestCase")
		if instance is Node:
			(instance as Node).free()
		return

	test_case.name = path.get_file().get_basename()
	root.add_child(test_case)
	print("%s" % path.trim_prefix("res://"))

	for method in test_case.get_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		test_case.reset_results()
		await test_case.before_each()
		await test_case.call(method_name)
		await test_case.after_each()
		var failures := test_case.get_failures()
		if failures.is_empty() and test_case.get_assert_count() > 0:
			_passed += 1
			print("  ok   %s" % method_name)
		else:
			_failed += 1
			print("  FAIL %s" % method_name)
			if failures.is_empty():
				_record_failure(path, method_name, "test made no assertions")
			for failure in failures:
				_record_failure(path, method_name, failure)

	root.remove_child(test_case)
	test_case.free()


func _record_failure(path: String, method_name: String, message: String) -> void:
	_failure_lines.append("FAIL %s :: %s :: %s" % [path.trim_prefix("res://"), method_name, message])
