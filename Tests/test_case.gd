extends Node
class_name GameTestCase

## Base class for a headless regression suite.
##
## Subclasses override `run()` and use `check()` / `eq()`. Nothing here needs an
## addon: the suites are plain scenes run by `Tests/test_runner.tscn`.
##
## Suites may be coroutines — `run()` is awaited by the runner, so `await` inside
## it is fine (needed for anything that touches physics/process frames).

var checks: int = 0
var failures: PackedStringArray = []


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures.append(what)


func eq(actual: Variant, expected: Variant, what: String) -> void:
	check(actual == expected, "%s — expected %s, got %s" % [what, expected, actual])


func approx(actual: float, expected: float, tolerance: float, what: String) -> void:
	check(absf(actual - expected) <= tolerance,
		"%s — expected ~%f, got %f" % [what, expected, actual])


func read_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	return "" if file == null else file.get_as_text()


## Override. Called with the suite already in the tree, so `get_tree()` works.
func run() -> void:
	push_error("GameTestCase.run() not implemented")
