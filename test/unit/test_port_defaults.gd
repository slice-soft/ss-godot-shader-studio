## What an unconnected input compiles to (PortDefaults): typed inline value first,
## then the port's constant default, then the Godot built-in it stands for where
## the domain/stage has it, else zero. tools/verify_node_values.gd checks the
## rendered values on the GPU.
extends TestCase

var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func test_texture_sample_without_uv_uses_mesh_uv() -> void:
	var code := _single("canvas_item", "texture/sample_2d", "rgba", {}, true)
	assert_contains(code, ", UV);")


func test_builtin_only_where_godot_has_it() -> void:
	# No UV built-in in particle shaders: the old zero default stays.
	var code := _single("particles", "noise/gradient", "result", {})
	assert_contains(code, "_sgs_gradient_noise(vec2(0.0) * 4.0)")
	# Screen UV does not exist in vertex(): zero there, SCREEN_UV in fragment.
	assert_contains(_single("spatial", "filter/blur", "rgba", {}, true), "SCREEN_UV, 2.0)")


func test_spatial_fresnel_reads_normal_and_view() -> void:
	var code := _single("spatial", "effects/fresnel", "result", {})
	assert_contains(code, "normalize(VIEW), normalize(NORMAL)")


func test_world_position_builtin_depends_on_stage() -> void:
	var frag := _single("spatial", "noise/gradient_3d", "result", {})
	assert_contains(frag, "(INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz")
	var vert := _single("spatial", "noise/gradient_3d", "result", {}, false, "vertex")
	assert_contains(vert, "(MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz")


func test_inline_value_beats_builtin() -> void:
	var code := _single("canvas_item", "noise/gradient", "result", {"uv": "vec2(0.5, 0.5)"})
	assert_contains(code, "_sgs_gradient_noise(vec2(0.5, 0.5) * 4.0)")


func test_vector_constant_defaults() -> void:
	assert_contains(_single("canvas_item", "uv/tiling_offset", "result", {}), "UV * vec2(1.0, 1.0) + vec2(0.0)")
	assert_contains(_single("canvas_item", "uv/rotator", "result", {}), "UV - vec2(0.5, 0.5)")
	var mixer := _single("canvas_item", "image/channel_mixer", "result", {})
	assert_contains(mixer, "vec3(1.0, 0.0, 0.0)")
	assert_contains(mixer, "vec3(0.0, 0.0, 1.0)")


func test_dither_hash_has_no_float_overflow() -> void:
	var code := _single("canvas_item", "effects/dither", "result", {})
	assert_not_contains(code, "* 43758.5453, 1.0)", "the old hash lost all precision a few hundred pixels in")
	assert_contains(code, "FRAGCOORD.xy", "screen position defaults to the pixel")


func test_grayscale_matches_desaturate_luminance() -> void:
	var code := _single("canvas_item", "image/grayscale", "result", {})
	assert_contains(code, "vec3(0.2126, 0.7152, 0.0722)")


## Compiles one node (inputs typed inline) feeding the main output, optionally with
## a texture parameter on its sampler input and pinned to `stage`.
func _single(domain: String, def_id: String, out_port: String, inline: Dictionary,
		needs_texture := false, stage := "") -> String:
	var registry := Engine.get_singleton("NodeRegistry") as NodeRegistry
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain(domain)
	var out_id := doc.add_node({
		"spatial": "output/spatial", "canvas_item": "output/canvas_item",
		"particles": "output/particles"}[domain], Vector2(600, 0))
	var nid := doc.add_node(def_id, Vector2(300, 0))
	if not stage.is_empty():
		doc.get_node(nid).set_stage_scope(stage)
	for k in inline:
		doc.get_node(nid).set_property(k, inline[k])
	if needs_texture:
		var tex := doc.add_node("parameter/texture2d", Vector2.ZERO)
		doc.get_node(tex).set_property("param_name", "tex")
		doc.add_edge(tex, "value", nid, "tex")
	var def := registry.get_definition(def_id)
	var out_def := registry.get_definition(doc.get_node(out_id).definition_id)
	for port in out_def.inputs:
		if TypeSystem.are_compatible(def.get_output_type(out_port), port["type"]) \
				and (stage != "vertex" or port["id"] in ["offset", "vertex"]):
			doc.add_edge(nid, out_port, out_id, port["id"])
			break
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], "%s in %s: %s" % [def_id, domain, str(result["issues"])])
	return result["shader_code"]


# ---- slider parameters → hint_range ----

func _param_code(def_id: String, props: Dictionary) -> String:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	doc.add_node("output/canvas_item", Vector2(400, 0))
	var p := doc.add_node(def_id, Vector2.ZERO)
	doc.get_node(p).set_property("param_name", "amount")
	for k in props:
		doc.get_node(p).set_property(k, props[k])
	var sn := doc.add_node("trig/sin", Vector2(200, 0))
	doc.add_edge(p, "value", sn, "x")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	return result["shader_code"]


func test_slider_range_reaches_the_material_inspector() -> void:
	var code := _param_code("parameter/float",
			{"param_min": "0.5", "param_max": "4.0", "param_step": "0.1", "default_value": "1.0"})
	assert_contains(code, "uniform float amount: hint_range(0.5, 4.0, 0.1) = 1.0;")


func test_slider_defaults_match_the_editor() -> void:
	assert_contains(_param_code("parameter/float", {}), "uniform float amount: hint_range(0.0, 1.0, 0.01);")
	assert_contains(_param_code("parameter/int", {"param_max": "8"}), "uniform int amount: hint_range(0, 8, 1);")


func test_slider_range_never_clamps_the_default() -> void:
	var code := _param_code("parameter/float", {"param_max": "1.0", "default_value": "5.0"})
	assert_contains(code, "hint_range(0.0, 5.0, 0.01) = 5.0;")


func test_no_hint_without_slider_or_with_empty_range() -> void:
	assert_contains(_param_code("parameter/float", {"use_slider": "false"}), "uniform float amount;")
	assert_contains(_param_code("parameter/float", {"param_min": "0", "param_max": "0"}), "uniform float amount;")
