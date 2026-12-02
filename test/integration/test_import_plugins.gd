## The .gshadergraph / .gssubgraph import plugins and the EditorPlugin lifecycle.
extends TestCase

const GRAPH_IMPORTER := preload("res://addons/ss_godot_shader_studio/editor/shader_graph_import_plugin.gd")
const SUBGRAPH_IMPORTER := preload("res://addons/ss_godot_shader_studio/editor/subgraph_import_plugin.gd")
const PLUGIN_CFG := "res://addons/ss_godot_shader_studio/plugin.cfg"
const _TMP_DIR := "user://sgs_import_tests"


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute(_TMP_DIR)


func after_all() -> void:
	var dir := DirAccess.open(_TMP_DIR)
	if dir != null:
		for f in dir.get_files():
			dir.remove(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_TMP_DIR))


func test_importers_declare_their_formats() -> void:
	var graph = GRAPH_IMPORTER.new()
	var sub = SUBGRAPH_IMPORTER.new()
	assert_eq(graph._get_importer_name(), "ss_godot_shader_studio.gshadergraph")
	assert_eq(sub._get_importer_name(), "ss_godot_shader_studio.gssubgraph")
	assert_eq(graph._get_recognized_extensions(), PackedStringArray(["gshadergraph"]))
	assert_eq(sub._get_recognized_extensions(), PackedStringArray(["gssubgraph"]))
	for imp in [graph, sub]:
		assert_eq(imp._get_save_extension(), "res")
		assert_eq(imp._get_resource_type(), "Resource")
		assert_eq(imp._get_preset_count(), 1)
		assert_eq(imp._get_import_options("", 0).size(), 0, "no options: the source file is the truth")


func test_import_writes_a_resource_pointing_at_the_source() -> void:
	for pair in [[GRAPH_IMPORTER, "res://shaders/screen_green.gshadergraph"],
			[SUBGRAPH_IMPORTER, "res://shader_assets/subgraphs/mescla.gssubgraph"]]:
		var imp = pair[0].new()
		var save := _TMP_DIR.path_join(String(pair[1]).get_file())
		var platforms: Array[String] = []
		var gen: Array[String] = []
		assert_eq(imp._import(pair[1], save, {}, platforms, gen), OK)
		var res := ResourceLoader.load(save + ".res", "", ResourceLoader.CACHE_MODE_IGNORE)
		assert_true(res is ShaderGraphResource, "imported as ShaderGraphResource")
		assert_eq((res as ShaderGraphResource).source_path, pair[1])


func test_every_graph_in_the_project_uses_its_importer() -> void:
	var files: Array = []
	_collect("res://", files)
	assert_true(files.size() > 0)
	for path in files:
		var import_file: String = path + ".import"
		if not FileAccess.file_exists(import_file):
			continue  # not imported yet in this checkout (fresh CI clone)
		var cfg := ConfigFile.new()
		assert_eq(cfg.load(import_file), OK, import_file)
		var expected := "ss_godot_shader_studio." + String(path).get_extension()
		assert_eq(str(cfg.get_value("remap", "importer", "")), expected, path)


func test_editor_opens_imported_graphs() -> void:
	var plugin := _plugin()
	if plugin == null:
		return
	var res := ShaderGraphResource.new()
	res.source_path = "res://shaders/screen_green.gshadergraph"
	assert_true(plugin._handles(res), "double-clicking a graph opens Shader Studio")
	assert_false(plugin._handles(Shader.new()))
	assert_true(plugin._has_main_screen())
	assert_eq(plugin._get_plugin_name(), "Shader Studio")


func test_plugin_can_be_disabled_and_enabled_again() -> void:
	if not EditorInterface.is_plugin_enabled(PLUGIN_CFG):
		print("  [SKIP] plugin not enabled in this editor session")
		return
	print("  lifecycle: disabling and re-enabling the plugin")
	var tree := Engine.get_main_loop() as SceneTree
	EditorInterface.set_plugin_enabled(PLUGIN_CFG, false)
	await tree.process_frame
	assert_false(EditorInterface.is_plugin_enabled(PLUGIN_CFG))
	assert_null(_find_main_screen_panel(), "the main-screen panel is removed")
	EditorInterface.set_plugin_enabled(PLUGIN_CFG, true)
	await tree.process_frame
	assert_true(EditorInterface.is_plugin_enabled(PLUGIN_CFG))
	assert_true(Engine.has_singleton("NodeRegistry"), "node registry available again")
	assert_not_null(_find_main_screen_panel(), "the panel is back")


# ---------------------------------------------------------------------------

func _collect(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		if not sub.begins_with("."):
			_collect(dir.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gshadergraph") or f.ends_with(".gssubgraph"):
			out.append(dir.path_join(f))


func _find_main_screen_panel() -> Node:
	for child in EditorInterface.get_editor_main_screen().get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("shader_editor_panel.gd"):
			if not child.is_queued_for_deletion():
				return child
	return null


## The plugin instance the editor runs, found through its main-screen panel's
## owner chain is not exposed, so a fresh instance of the same script is used
## for the stateless checks.
func _plugin() -> EditorPlugin:
	var script := load("res://addons/ss_godot_shader_studio/plugin.gd")
	return script.new() if script != null else null
