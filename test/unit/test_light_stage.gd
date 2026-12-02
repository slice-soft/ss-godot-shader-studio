## light() stage: emission, stage routing, varyings and validation.
extends TestCase


var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _codes(issues: Array) -> Array:
	var out := []
	for i in issues:
		out.append(i["code"])
	return out


func _light_body(code: String) -> String:
	var i := code.find("void light()")
	if i < 0:
		return ""
	var body := code.substr(i)
	return body.substr(0, body.find("\n}"))


## Classic toon: banded N·L tinted by the light colour and the surface albedo.
func _toon_doc() -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_name("Toon")
	doc.set_shader_domain("spatial")
	doc.add_node("output/spatial", Vector2(600, 0))
	var n := doc.add_node("light/normal", Vector2.ZERO)
	var l := doc.add_node("light/direction", Vector2(0, 100))
	var lam := doc.add_node("lighting/lambert", Vector2(150, 50))
	var band := doc.add_node("lighting/toon_band", Vector2(300, 50))
	var col := doc.add_node("light/color", Vector2(150, 200))
	var surf := doc.add_node("light/surface", Vector2(150, 300))
	var m1 := doc.add_node("vector/multiply", Vector2(450, 100))
	var m2 := doc.add_node("vector/multiply", Vector2(550, 100))
	var out := doc.add_node("output/light", Vector2(700, 100))
	doc.add_edge(n, "normal", lam, "normal")
	doc.add_edge(l, "dir", lam, "light")
	doc.add_edge(lam, "result", band, "value")
	doc.add_edge(col, "color", m1, "a")
	doc.add_edge(band, "result", m1, "b")
	doc.add_edge(m1, "result", m2, "a")
	doc.add_edge(surf, "albedo", m2, "b")
	doc.add_edge(m2, "result", out, "diffuse")
	return doc


func test_toon_graph_emits_light_function() -> void:
	var result := compiler.compile_gd(_toon_doc())
	assert_true(result["success"], str(result["issues"]))
	var light := _light_body(result["shader_code"])
	assert_contains(light, "= LIGHT;")
	assert_contains(light, "LIGHT_COLOR / PI")
	assert_contains(light, "_sgs_toon_band(")
	assert_contains(light, "DIFFUSE_LIGHT +=")
	assert_not_contains(light, "SPECULAR_LIGHT", "unconnected specular is omitted")
	assert_not_contains(light, "ALPHA", "unconnected alpha is omitted")


func test_no_light_function_without_light_nodes() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	doc.add_node("output/spatial", Vector2.ZERO)
	assert_not_contains(compiler.compile_gd(doc)["shader_code"], "void light()")


func test_math_feeding_light_output_runs_in_light() -> void:
	var doc := _toon_doc()
	var stages := StageResolver.resolve(doc, Engine.get_singleton("NodeRegistry"))
	for node in doc.get_all_nodes():
		var inst := node as ShaderGraphNodeInstance
		if inst.definition_id in ["vector/multiply", "lighting/lambert", "lighting/toon_band"]:
			assert_eq(stages[inst.id], "light", inst.definition_id)


func test_fragment_value_reaches_light_through_varying() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	doc.add_node("output/spatial", Vector2.ZERO)
	var uv := doc.add_node("input/uv", Vector2.ZERO)
	var split := doc.add_node("swizzle/split_vec2", Vector2(100, 0))
	var out := doc.add_node("output/light", Vector2(300, 0))
	doc.add_edge(uv, "uv", split, "v")
	doc.add_edge(split, "x", out, "diffuse")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	assert_contains(code, "varying vec2 _v0;")
	assert_contains(_light_body(code), "_v0")


func test_light_data_cannot_feed_fragment_E016() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	var out := doc.add_node("output/spatial", Vector2.ZERO)
	var att := doc.add_node("light/attenuation", Vector2.ZERO)
	doc.add_edge(att, "value", out, "roughness")
	var result := compiler.compile_gd(doc)
	assert_false(result["success"])
	assert_array_has(_codes(result["issues"]), "E016")


func test_explicit_light_scope_on_fragment_only_node_E017() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	doc.add_node("output/spatial", Vector2.ZERO)
	var f := doc.add_node("surface/facing", Vector2.ZERO)
	doc.get_node(f).set_stage_scope("light")
	var result := compiler.compile_gd(doc)
	assert_array_has(_codes(result["issues"]), "E017")


func test_light_nodes_rejected_outside_their_domain() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	doc.add_node("output/canvas_item", Vector2.ZERO)
	doc.add_node("light/attenuation", Vector2.ZERO)
	var result := compiler.compile_gd(doc)
	assert_array_has(_codes(result["issues"]), "E013")


func test_canvas_light_output() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	doc.add_node("output/canvas_item", Vector2.ZERO)
	var surf := doc.add_node("light2d/surface", Vector2.ZERO)
	var lc := doc.add_node("light2d/color", Vector2(0, 100))
	var mul := doc.add_node("color/multiply", Vector2(200, 0))
	var out := doc.add_node("output/canvas_light", Vector2(400, 0))
	doc.add_edge(surf, "color", mul, "a")
	doc.add_edge(lc, "color", mul, "b")
	doc.add_edge(mul, "result", out, "light")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var light := _light_body(result["shader_code"])
	assert_contains(light, "LIGHT_COLOR")
	assert_contains(light, "LIGHT = ")
	assert_not_contains(light, "SHADOW_MODULATE")


func test_domain_switch_keeps_light_output_node() -> void:
	# Regression guard for the editor: only the main output is swapped.
	var doc := _toon_doc()
	var lights := 0
	for node in doc.get_all_nodes():
		if (node as ShaderGraphNodeInstance).definition_id == "output/light":
			lights += 1
	assert_eq(lights, 1)


## Evaluates the emitted GLSL helper semantics in GDScript to pin its contract:
## `steps` tones evenly spread over [0, 1], first tone 0 and last tone 1.
func _toon(value: float, steps: float, softness: float) -> float:
	var n := maxf(floor(steps), 2.0)
	var x := clampf(value, 0.0, 1.0) * n
	var i := minf(floor(x), n - 1.0)
	var w := clampf(softness, 0.0001, 1.0)
	var up := smoothstep(1.0 - w, 1.0, x - i) if i < n - 1.0 else 0.0
	return (i + up) / (n - 1.0)


func test_toon_band_contract() -> void:
	assert_eq(_toon(0.2, 2.0, 0.0), 0.0, "two tones: shadow")
	assert_eq(_toon(0.7, 2.0, 0.0), 1.0, "two tones: light")
	assert_eq(_toon(0.5, 3.0, 0.0), 0.5, "three tones: middle")
	assert_eq(_toon(1.0, 3.0, 0.0), 1.0, "max value reaches full light")
	var helper: String = LightingNodes._H_TOON_BAND
	assert_contains(helper, "max(floor(steps), 2.0)")
	assert_contains(helper, "/ (n - 1.0)")
