## Runs tools/verify_node_values.gd, which renders nodes on the GPU with known
## inputs and compares the pixels with the values each node should compute.
## It needs a real renderer, so it only runs when SGS_GPU=1 is set:
##   SGS_GPU=1 godot --headless --editor --path . --script test/runner.gd
## (the child Godot opens a small window; CI runs headless and skips this suite).
extends TestCase


var _output: String = ""
var _exit_code: int = -1
var _enabled := false


func before_all() -> void:
	_enabled = OS.get_environment("SGS_GPU") == "1"
	if not _enabled:
		print("  [SKIP] set SGS_GPU=1 to render node values on the GPU")
		return
	var out: Array = []
	_exit_code = OS.execute(OS.get_executable_path(), [
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tools/verify_node_values.gd",
	], out, true)
	_output = "\n".join(out)


func test_every_node_value_matches() -> void:
	if not _enabled:
		return
	var fails: Array = []
	for line in _output.split("\n"):
		if line.begins_with("@@FAIL"):
			fails.append(line)
	assert_contains(_output, "@@DONE checked=")
	assert_eq(fails.size(), 0, "\n".join(fails.slice(0, 20)))
	assert_eq(_exit_code, 0)
