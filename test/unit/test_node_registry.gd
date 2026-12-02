extends TestCase


var registry: NodeRegistry


func before_all() -> void:
	registry = NodeRegistry.new()
	StdlibRegistration.register_all(registry)


func after_all() -> void:
	registry.free()


func test_register_all_exposes_extended_builtin_nodes() -> void:
	for def_id in [
		"math/add",
		"logical/select",
		"matrix/model",
		"image/hue_shift",
		"parameter/vec3",
		"parameter/sampler_cube",
		"input/particles_random",
		"output/fullscreen",
	]:
		assert_not_null(registry.get_definition(def_id), def_id)


func test_search_matches_keywords_and_display_names() -> void:
	assert_true(_search_has_id("contrast", "image/simple_contrast"))
	assert_true(_search_has_id("cubemap", "parameter/sampler_cube"))
	assert_true(_search_has_id("screen effect", "output/fullscreen"))


func test_categories_are_sorted_and_include_new_groups() -> void:
	var cats: Array = registry.get_categories()
	var sorted := cats.duplicate()
	sorted.sort()

	assert_eq(cats, sorted)
	assert_array_has(cats, "Image Effects")
	assert_array_has(cats, "Logical")
	assert_array_has(cats, "Matrix")


func test_extended_parameter_nodes_keep_expected_output_types() -> void:
	var int_def := registry.get_definition("parameter/int")
	var toggle_def := registry.get_definition("parameter/toggle")
	var cube_def := registry.get_definition("parameter/sampler_cube")

	assert_not_null(int_def)
	assert_not_null(toggle_def)
	assert_not_null(cube_def)
	assert_eq(int_def.get_output_type("value"), SGSTypes.ShaderType.INT)
	assert_eq(toggle_def.get_output_type("value"), SGSTypes.ShaderType.FLOAT)
	assert_eq(cube_def.get_output_type("value"), SGSTypes.ShaderType.SAMPLER_CUBE)


func _search_has_id(query: String, def_id: String) -> bool:
	for entry in registry.search(query):
		var def := entry as ShaderNodeDefinition
		if def != null and def.get_id() == def_id:
			return true
	return false


# ---- Catalog fixes found by tools/verify_node_catalog.gd (#46) ----

func _reg() -> NodeRegistry:
	return Engine.get_singleton("NodeRegistry") as NodeRegistry


func test_uv_not_offered_in_particles() -> void:
	assert_false(_reg().get_definition("input/uv").supports_domain(SGSTypes.DOMAIN_PARTICLES))
	assert_true(_reg().get_definition("input/uv").supports_domain(SGSTypes.DOMAIN_FULLSCREEN))


func test_uv2_is_spatial_only() -> void:
	assert_false(_reg().get_definition("input/uv2").supports_domain(SGSTypes.DOMAIN_CANVAS_ITEM))


func test_derivatives_not_offered_in_particles_or_fog() -> void:
	for id in ["math/ddx", "math/ddy", "math/fwidth"]:
		var def := _reg().get_definition(id)
		assert_false(def.supports_domain(SGSTypes.DOMAIN_PARTICLES), id)
		assert_false(def.supports_domain(SGSTypes.DOMAIN_FOG), id)
		assert_true(def.supports_domain(SGSTypes.DOMAIN_CANVAS_ITEM), id)


func test_screen_params_split_by_domain() -> void:
	assert_false(_reg().get_definition("camera/screen_params").supports_domain(SGSTypes.DOMAIN_CANVAS_ITEM))
	var d2 := _reg().get_definition("camera/screen_params_2d")
	assert_not_null(d2)
	assert_contains(d2.compiler_template, "SCREEN_PIXEL_SIZE")


func test_fog_inputs_use_real_builtins() -> void:
	assert_null(_reg().get_definition("input/fog_view_direction"))
	assert_null(_reg().get_definition("input/fog_sky_color"))
	for id in ["input/fog_object_position", "input/fog_uvw", "input/fog_size", "input/fog_sdf"]:
		assert_not_null(_reg().get_definition(id), id)
