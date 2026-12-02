## Unit tests for StageResolver — stage inference for stage-agnostic nodes.
extends TestCase


var registry: NodeRegistry
var compiler: ShaderGraphCompiler


func before_all() -> void:
	registry = Engine.get_singleton("NodeRegistry") as NodeRegistry


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _spatial() -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_name("Stages")
	doc.set_shader_domain("spatial")
	return doc


func test_flexible_node_feeding_only_vertex_moves_to_vertex() -> void:
	var doc := _spatial()
	var t := doc.add_node("input/time", Vector2.ZERO)
	var s := doc.add_node("trig/sin", Vector2(100, 0))
	var v := doc.add_node("swizzle/append_vec3", Vector2(200, 0))
	var off := doc.add_node("output/vertex_offset", Vector2(300, 0))
	doc.add_edge(t, "time", s, "x")
	doc.add_edge(s, "result", v, "y")
	doc.add_edge(v, "result", off, "offset")
	var stages := StageResolver.resolve(doc, registry)
	assert_eq(stages[t], "vertex")
	assert_eq(stages[s], "vertex")
	assert_eq(stages[v], "vertex")
	assert_eq(stages[off], "vertex")


func test_vertex_offset_chain_compiles_without_stage_scope() -> void:
	var doc := _spatial()
	var t := doc.add_node("input/time", Vector2.ZERO)
	var s := doc.add_node("trig/sin", Vector2(100, 0))
	var v := doc.add_node("swizzle/append_vec3", Vector2(200, 0))
	var off := doc.add_node("output/vertex_offset", Vector2(300, 0))
	doc.add_edge(t, "time", s, "x")
	doc.add_edge(s, "result", v, "y")
	doc.add_edge(v, "result", off, "offset")
	doc.add_node("output/spatial", Vector2(300, 200))
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], "chain feeding Vertex Offset must validate: %s" % str(result["issues"]))
	var code: String = result["shader_code"]
	var vtx := code.substr(code.find("void vertex()"))
	vtx = vtx.substr(0, vtx.find("}"))
	assert_contains(vtx, "TIME")
	assert_contains(vtx, "sin(")


func test_flexible_node_feeding_fragment_stays_in_fragment() -> void:
	var doc := _spatial()
	var t := doc.add_node("input/time", Vector2.ZERO)
	var out := doc.add_node("output/spatial", Vector2(300, 0))
	doc.add_edge(t, "time", out, "roughness")
	var stages := StageResolver.resolve(doc, registry)
	assert_eq(stages[t], "fragment")


func test_mixed_consumers_run_in_earliest_stage_and_use_varying() -> void:
	var doc := _spatial()
	var t := doc.add_node("input/time", Vector2.ZERO)
	var v := doc.add_node("swizzle/append_vec3", Vector2(100, 0))
	var off := doc.add_node("output/vertex_offset", Vector2(300, 0))
	var out := doc.add_node("output/spatial", Vector2(300, 200))
	doc.add_edge(t, "time", v, "x")
	doc.add_edge(v, "result", off, "offset")
	doc.add_edge(t, "time", out, "roughness")
	var stages := StageResolver.resolve(doc, registry)
	assert_eq(stages[t], "vertex")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_contains(result["shader_code"], "varying float _v0;")
	assert_contains(result["shader_code"], "ROUGHNESS = _v0;")


func test_explicit_stage_scope_wins() -> void:
	var doc := _spatial()
	var t := doc.add_node("input/time", Vector2.ZERO)
	var v := doc.add_node("swizzle/append_vec3", Vector2(100, 0))
	var off := doc.add_node("output/vertex_offset", Vector2(300, 0))
	doc.add_edge(t, "time", v, "x")
	doc.add_edge(v, "result", off, "offset")
	doc.get_node(v).set_stage_scope("fragment")
	var stages := StageResolver.resolve(doc, registry)
	assert_eq(stages[v], "fragment")
	var result := compiler.compile_gd(doc)
	assert_false(result["success"], "explicit fragment feeding vertex must still be rejected")


func test_fragment_only_input_keeps_consumer_in_fragment() -> void:
	var doc := _spatial()
	var f := doc.add_node("surface/facing", Vector2.ZERO)
	var v := doc.add_node("swizzle/append_vec3", Vector2(100, 0))
	var off := doc.add_node("output/vertex_offset", Vector2(300, 0))
	doc.add_edge(f, "result", v, "x")
	doc.add_edge(v, "result", off, "offset")
	var stages := StageResolver.resolve(doc, registry)
	assert_eq(stages[v], "fragment")
	var result := compiler.compile_gd(doc)
	assert_false(result["success"])
	var codes := []
	for issue in result["issues"]:
		codes.append(issue["code"])
	assert_array_has(codes, "E014")


func test_cycle_does_not_crash_resolver() -> void:
	var doc := _spatial()
	var a := doc.add_node("math/add", Vector2.ZERO)
	var b := doc.add_node("math/add", Vector2(100, 0))
	doc.add_edge(a, "result", b, "a")
	doc.add_edge(b, "result", a, "a")
	var stages := StageResolver.resolve(doc, registry)
	assert_eq(stages[a], "fragment")
	assert_eq(stages[b], "fragment")


func test_uniform_feeds_vertex_and_fragment_without_varying() -> void:
	var doc := _spatial()
	var p := doc.add_node("parameter/float", Vector2.ZERO)
	doc.get_node(p).set_property("param_name", "amp")
	var v := doc.add_node("swizzle/append_vec3", Vector2(100, 0))
	var off := doc.add_node("output/vertex_offset", Vector2(300, 0))
	var out := doc.add_node("output/spatial", Vector2(300, 200))
	doc.add_edge(p, "value", v, "y")
	doc.add_edge(v, "result", off, "offset")
	doc.add_edge(p, "value", out, "roughness")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	assert_not_contains(code, "varying")
	assert_contains(code, "ROUGHNESS = amp;")
	assert_contains(code, "vec3(0.0, amp, 0.0)")


func test_texture_parameter_feeds_vertex_lod_sample() -> void:
	var doc := _spatial()
	doc.add_node("output/spatial", Vector2(400, 200))
	var t := doc.add_node("parameter/texture2d", Vector2.ZERO)
	doc.get_node(t).set_property("param_name", "height_map")
	var s := doc.add_node("texture/sample_lod", Vector2(100, 0))
	doc.get_node(s).set_stage_scope("vertex")
	doc.add_edge(t, "value", s, "tex")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
