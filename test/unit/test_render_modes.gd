## Render mode catalog, validation, emission and serialization.
extends TestCase


var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _doc(domain: String, output_id: String) -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_name("RM")
	doc.set_shader_domain(domain)
	doc.add_node(output_id, Vector2.ZERO)
	return doc


func _codes(issues: Array) -> Array:
	var out := []
	for i in issues:
		out.append(i["code"])
	return out


func test_compiler_emits_render_mode_line_after_shader_type() -> void:
	var doc := _doc("spatial", "output/spatial")
	doc.set_render_modes(["unshaded", "cull_front"])
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_contains(result["shader_code"], "shader_type spatial;\n\nrender_mode unshaded, cull_front;\n")


func test_no_render_mode_line_when_empty() -> void:
	var doc := _doc("canvas_item", "output/canvas_item")
	assert_not_contains(compiler.compile_gd(doc)["shader_code"], "render_mode")


func test_fullscreen_uses_canvas_item_modes() -> void:
	var doc := _doc("fullscreen", "output/fullscreen")
	doc.set_render_modes(["unshaded"])
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_contains(result["shader_code"], "render_mode unshaded;")


func test_unknown_mode_is_error_E050() -> void:
	var doc := _doc("canvas_item", "output/canvas_item")
	doc.set_render_modes(["cull_front"])
	var result := compiler.compile_gd(doc)
	assert_false(result["success"])
	assert_array_has(_codes(result["issues"]), "E050")


func test_conflicting_exclusive_modes_is_error_E051() -> void:
	var doc := _doc("spatial", "output/spatial")
	doc.set_render_modes(["cull_back", "cull_front"])
	var result := compiler.compile_gd(doc)
	assert_false(result["success"])
	assert_array_has(_codes(result["issues"]), "E051")


func test_with_mode_replaces_member_of_exclusive_group() -> void:
	var modes := SGSRenderModes.with_mode("spatial", ["cull_back", "unshaded"], "cull_front")
	assert_eq(modes, ["unshaded", "cull_front"])


func test_with_mode_keeps_non_exclusive_modes() -> void:
	var modes := SGSRenderModes.with_mode("spatial", ["unshaded"], "fog_disabled")
	assert_eq(modes, ["unshaded", "fog_disabled"])


func test_filter_for_domain_drops_foreign_modes() -> void:
	var modes := SGSRenderModes.filter_for_domain("canvas_item", ["cull_front", "unshaded", "unshaded", "blend_add"])
	assert_eq(modes, ["unshaded", "blend_add"])


func test_fog_has_no_modes() -> void:
	assert_eq(SGSRenderModes.groups_for_domain("fog").size(), 0)


func test_serializer_round_trip() -> void:
	var path := "user://sgs_render_modes_roundtrip.gshadergraph"
	var doc := _doc("spatial", "output/spatial")
	doc.set_render_modes(["unshaded", "cull_front"])
	var ser := GraphSerializer.new()
	assert_eq(ser.save(doc, path), OK)
	var loaded := ser.load(path)
	assert_eq(loaded.get_render_modes(), ["unshaded", "cull_front"])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_serializer_omits_key_when_empty() -> void:
	var path := "user://sgs_render_modes_empty.gshadergraph"
	var ser := GraphSerializer.new()
	ser.save(_doc("spatial", "output/spatial"), path)
	var text := FileAccess.get_file_as_string(path)
	assert_not_contains(text, "render_modes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
