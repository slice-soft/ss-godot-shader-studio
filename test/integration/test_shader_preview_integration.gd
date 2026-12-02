extends TestCase

const PREVIEW_SCENE = preload("res://addons/ss_godot_shader_studio/preview/shader_preview.tscn")

var _tree: SceneTree
var _preview: SubViewportContainer


func before_all() -> void:
	_tree = Engine.get_main_loop() as SceneTree


func setup() -> void:
	_preview = PREVIEW_SCENE.instantiate()
	_tree.root.add_child(_preview)
	await _tree.process_frame


func teardown() -> void:
	_free_node(_preview)
	_preview = null


func test_spatial_shader_uses_3d_preview() -> void:
	_preview.apply_shader("shader_type spatial;\nvoid fragment() {\n\tALBEDO = vec3(1.0);\n}\n")

	assert_true(_preview._node3d.visible)
	assert_false(_preview._container_2d.visible)
	assert_not_null(_preview._mesh.material_override)
	assert_null(_preview._color_rect.material)


func test_canvas_item_shader_uses_2d_preview() -> void:
	_preview.apply_shader("shader_type canvas_item;\nvoid fragment() {\n\tCOLOR = vec4(1.0);\n}\n")

	assert_true(_preview._node3d.visible)
	assert_true(_preview._container_2d.visible)
	assert_not_null(_preview._color_rect.material)


func test_sky_shader_becomes_the_preview_sky() -> void:
	var code := "shader_type sky;\nvoid sky() {\n\tCOLOR = vec3(0.2, 0.4, 0.9);\n}\n"
	_preview.apply_shader(code)
	var env: Environment = _preview._world_env.environment
	assert_true(_preview._node3d.visible)
	assert_false(_preview._container_2d.visible)
	assert_eq(env.background_mode, Environment.BG_SKY)
	assert_eq(((env.sky.sky_material as ShaderMaterial).shader).code, code)
	assert_eq(env.reflected_light_source, Environment.REFLECTION_SOURCE_SKY, "the mesh reflects it")
	assert_false(_preview._fog_volume.visible)


func test_fog_shader_fills_a_volume_around_the_mesh() -> void:
	var code := "shader_type fog;\nvoid fog() {\n\tDENSITY = 1.0;\n}\n"
	_preview.apply_shader(code)
	var env: Environment = _preview._world_env.environment
	assert_true(env.volumetric_fog_enabled)
	assert_true(_preview._fog_volume.visible)
	assert_eq(((_preview._fog_volume.material as ShaderMaterial).shader).code, code)
	assert_eq(_preview._notice.visible, not _preview.fog_is_supported(),
			"a notice explains a renderer without volumetric fog")


func test_preview_world_is_isolated_and_resets() -> void:
	assert_true((_preview.get_node("SubViewport") as SubViewport).own_world_3d,
			"sky/fog never leak into the edited scene")
	_preview.apply_shader("shader_type fog;\nvoid fog() {\n\tDENSITY = 1.0;\n}\n")
	_preview.apply_shader("shader_type spatial;\nvoid fragment() {\n\tALBEDO = vec3(1.0);\n}\n")
	var env: Environment = _preview._world_env.environment
	assert_false(env.volumetric_fog_enabled)
	assert_eq(env.background_mode, Environment.BG_CLEAR_COLOR)
	assert_false(_preview._fog_volume.visible)
	assert_false(_preview._notice.visible)


func test_empty_shader_resets_preview_state() -> void:
	_preview.apply_shader("shader_type spatial;\nvoid fragment() {\n\tALBEDO = vec3(0.2);\n}\n")
	_preview.apply_shader("")

	assert_true(_preview._node3d.visible)
	assert_false(_preview._container_2d.visible)
	assert_null(_preview._mesh.material_override)
	assert_null(_preview._color_rect.material)


func _free_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


# ---- R / G / B / Alpha / UV views ----

const _SPATIAL_WITH_LIGHT := "shader_type spatial;\nrender_mode cull_disabled;\n\nvoid fragment() {\n\tALBEDO = vec3(0.2, 0.4, 0.6);\n\tif (true) { ALBEDO.r = 0.3; }\n}\n\nvoid light() {\n\tDIFFUSE_LIGHT += vec3(1.0);\n}\n"
const _CANVAS := "shader_type canvas_item;\n\nvoid fragment() {\n\tCOLOR = vec4(0.2, 0.4, 0.6, 0.5);\n}\n"


func _fragment_body(code: String) -> String:
	var start := code.find("void fragment()")
	return code.substr(start, code.find("void light()") - start) if code.contains("void light()") \
			else code.substr(start)


func test_mode_dropdown_switches_the_view() -> void:
	var dd: OptionButton = _preview._mode_dropdown
	assert_not_null(dd, "the toolbar offers the views")
	assert_eq(dd.item_count, 6)
	_preview.apply_shader(_CANVAS)
	dd.select(1)
	dd.item_selected.emit(1)
	assert_eq(_preview.get_preview_mode(), 1)
	assert_contains((_preview._color_rect.material as ShaderMaterial).shader.code, "COLOR = vec4(vec3(COLOR.r), 1.0);")
	_preview.set_preview_mode(0)
	assert_eq(dd.selected, 0, "the dropdown follows set_preview_mode")
	assert_eq((_preview._color_rect.material as ShaderMaterial).shader.code, _CANVAS)


func test_channel_view_lands_in_fragment_not_light() -> void:
	var code: String = _preview.wrap_with_mode(_SPATIAL_WITH_LIGHT, 2)  # G
	assert_contains(_fragment_body(code), "ALBEDO = vec3(ALBEDO.g);", "after the nested block, inside fragment()")
	assert_not_contains(code.substr(code.find("void light()")), "ALBEDO", "light() untouched")
	assert_contains(code, "render_mode unshaded;")


func test_alpha_view_reads_alpha() -> void:
	var spatial: String = _preview.wrap_with_mode(_SPATIAL_WITH_LIGHT, 4)
	assert_contains(spatial, "ALBEDO = vec3(ALPHA);")
	assert_not_contains(spatial, "ALBEDO.a")
	assert_contains(_preview.wrap_with_mode(_CANVAS, 4), "COLOR = vec4(vec3(COLOR.a), 1.0);")


func test_uv_view_keeps_the_graph() -> void:
	var code: String = _preview.wrap_with_mode(_CANVAS, 5)
	assert_contains(code, "COLOR = vec4(0.2, 0.4, 0.6, 0.5);")
	assert_contains(code, "COLOR = vec4(UV, 0.0, 1.0);")


func test_unshaded_is_not_added_twice() -> void:
	var already := "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() {\n\tALBEDO = vec3(1.0);\n}\n"
	var code: String = _preview.wrap_with_mode(already, 1)
	assert_eq(code.count("unshaded"), 1)


func test_views_leave_sky_fog_untouched() -> void:
	var sky := "shader_type sky;\nvoid sky() {\n\tCOLOR = vec3(1.0);\n}\n"
	assert_eq(_preview.wrap_with_mode(sky, 1), sky)
