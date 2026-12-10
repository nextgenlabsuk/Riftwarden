class_name TestCase
extends Node
## Base class for Riftwarden tests.
##
## Each test file extends TestCase and defines methods whose names start with
## "test_". The runner adds the test case to the scene tree, so integration
## tests can add child nodes and await frames. Failures are recorded, never
## raised, so one failing test does not stop the rest.

var _failures: PackedStringArray = PackedStringArray()
var _assert_count: int = 0


## Called before every test method. Override as needed.
func before_each() -> void:
	pass


## Called after every test method. Override as needed.
func after_each() -> void:
	pass


func reset_results() -> void:
	_failures = PackedStringArray()
	_assert_count = 0


func get_failures() -> PackedStringArray:
	return _failures


func get_assert_count() -> int:
	return _assert_count


func fail(message: String) -> void:
	_assert_count += 1
	_failures.append(message)


func assert_true(value: bool, message: String = "") -> void:
	_assert_count += 1
	if not value:
		_failures.append("expected true. %s" % message)


func assert_false(value: bool, message: String = "") -> void:
	_assert_count += 1
	if value:
		_failures.append("expected false. %s" % message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	_assert_count += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		_failures.append("expected <%s> but got <%s>. %s" % [str(expected), str(actual), message])


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	_assert_count += 1
	if typeof(actual) == typeof(unexpected) and actual == unexpected:
		_failures.append("did not expect <%s>. %s" % [str(actual), message])


func assert_almost_eq(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	_assert_count += 1
	if absf(actual - expected) > tolerance:
		_failures.append("expected %f ±%f but got %f. %s" % [expected, tolerance, actual, message])


func assert_null(value: Variant, message: String = "") -> void:
	_assert_count += 1
	if value != null:
		_failures.append("expected null but got <%s>. %s" % [str(value), message])


func assert_not_null(value: Variant, message: String = "") -> void:
	_assert_count += 1
	if value == null:
		_failures.append("expected a value but got null. %s" % message)


func assert_has(container: Variant, item: Variant, message: String = "") -> void:
	_assert_count += 1
	if not container.has(item):
		_failures.append("expected container to contain <%s>. %s" % [str(item), message])


## Waits the given number of process frames (integration tests).
func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
