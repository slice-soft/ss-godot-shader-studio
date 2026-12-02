## Runs tools/verify_graph_combinations.gd in a child Godot: every input of every
## node fed by every port type (directly and through reroutes), every stage
## crossing, subgraphs in every domain and stage, and seeded random graphs.
## Shader Studio must accept exactly the legal combinations, and Godot must
## accept every shader it generates.
extends TestCase


var _output: String = ""
var _exit_code: int = -1


func before_all() -> void:
	var out: Array = []
	_exit_code = OS.execute(OS.get_executable_path(), [
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tools/verify_graph_combinations.gd",
	], out, true)
	_output = "\n".join(out)


func _lines_after_marker(prefix: String) -> Array:
	var found: Array = []
	var current := "?"
	for line in _output.split("\n"):
		if line.begins_with("@@CASE "):
			current = line.substr(7)
		elif line.contains(prefix):
			found.append("%s :: %s" % [current, line.strip_edges()])
	return found


func test_sweep_finished() -> void:
	assert_eq(_exit_code, 0, "child Godot exited abnormally (crash?)")
	assert_contains(_output, "@@DONE cases=")


func test_parser_canary_fired() -> void:
	var errors := _lines_after_marker("SHADER ERROR")
	assert_true(errors.size() > 0 and String(errors[0]).begins_with("selftest-canary"),
			"the deliberately broken canary shader must be rejected, or the sweep proves nothing")


func test_godot_accepts_every_generated_shader() -> void:
	var errors := _lines_after_marker("SHADER ERROR").filter(
			func(e: String) -> bool: return not e.begins_with("selftest-canary"))
	assert_eq(errors.size(), 0, "Godot rejected generated code:\n" + "\n".join(errors.slice(0, 20)))


func test_shader_studio_accepts_exactly_the_legal_combinations() -> void:
	var bugs: Array = []
	for line in _output.split("\n"):
		if line.begins_with("@@BUG"):
			bugs.append(line)
	assert_eq(bugs.size(), 0, "\n".join(bugs.slice(0, 20)))


func test_no_script_errors_in_the_compiler() -> void:
	var errors := _lines_after_marker("SCRIPT ERROR")
	assert_eq(errors.size(), 0, "\n".join(errors.slice(0, 10)))


func test_sweeps_ran() -> void:
	for marker in ["@@CASE cast ", "@@CASE stage ", "@@CASE subgraph ", "@@CASE fuzz "]:
		assert_contains(_output, marker)
