## Asks Godot itself whether the code Shader Studio generates compiles.
##
## Spawns a child Godot (headless) running tools/verify_node_catalog.gd, which
## compiles every catalog node in every domain/stage it declares plus every
## .gshadergraph in the project, and feeds each result to Godot's shader parser.
## Any "SHADER ERROR" or a crash of the child fails this suite.
extends TestCase


var _output: String = ""
var _exit_code: int = -1


func before_all() -> void:
	var out: Array = []
	_exit_code = OS.execute(OS.get_executable_path(), [
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tools/verify_node_catalog.gd",
	], out, true)
	_output = "\n".join(out)


func _shader_errors() -> Array:
	var errors: Array = []
	var current := "?"
	for line in _output.split("\n"):
		if line.begins_with("@@CASE "):
			current = line.substr(7)
		elif line.contains("SHADER ERROR"):
			errors.append("%s :: %s" % [current, line.strip_edges()])
	return errors


func test_child_godot_finished_the_sweep() -> void:
	assert_eq(_exit_code, 0, "child Godot exited abnormally (crash?)")
	assert_contains(_output, "@@DONE cases=")


func test_godot_accepts_every_generated_shader() -> void:
	var errors := _shader_errors()
	assert_eq(errors.size(), 0, "Godot rejected generated code:\n" + "\n".join(errors.slice(0, 20)))


func test_sweep_covers_catalog_and_project_graphs() -> void:
	assert_contains(_output, "@@CASE math/add ")
	assert_contains(_output, " graph")
