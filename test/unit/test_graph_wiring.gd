## How values travel between nodes: reroutes, implicit casts, stage crossings and
## subgraphs (inlined by SubgraphFlattener). tools/verify_graph_combinations.gd
## sweeps the same rules over the whole catalog through Godot's shader parser.
extends TestCase

const SubgraphContract = preload("res://addons/ss_godot_shader_studio/core/graph/subgraph_contract.gd")
const _TMP_DIR := "res://test/.tmp_graph_wiring"

var compiler: ShaderGraphCompiler
var validator: ValidationEngine
var registry: NodeRegistry


func before_all() -> void:
	registry = Engine.get_singleton("NodeRegistry") as NodeRegistry
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_TMP_DIR))


func after_all() -> void:
	var dir := DirAccess.open(_TMP_DIR)
	if dir != null:
		for f in dir.get_files():
			dir.remove(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_TMP_DIR))


func setup() -> void:
	compiler = ShaderGraphCompiler.new()
	validator = ValidationEngine.new()
	SubgraphContract._cache.clear()


# ---------------------------------------------------------------------------
# Reroutes
# ---------------------------------------------------------------------------

func test_reroute_does_not_hide_a_type_mismatch() -> void:
	var doc := _doc("spatial")
	var v2 := _param(doc, "parameter/vec2", "offset")
	var r := doc.add_node("utility/reroute", Vector2(100, 0))
	var om := doc.add_node("vector/one_minus", Vector2(200, 0))
	doc.add_edge(v2, "value", r, "in")
	doc.add_edge(r, "out", om, "v")   # vec2 → vec3: no implicit cast exists
	var result := validator.validate(doc, registry)
	assert_false(result["success"])
	assert_true(_has(result["issues"], "E010", om), "reported on the consumer, as without the reroute")


func test_reroute_chain_compiles_like_a_direct_wire() -> void:
	var doc := _doc("canvas_item")
	var f := _param(doc, "parameter/float", "amount")
	var r1 := doc.add_node("utility/reroute", Vector2(100, 0))
	var r2 := doc.add_node("utility/reroute", Vector2(150, 0))
	var om := doc.add_node("vector/one_minus", Vector2(200, 0))
	doc.add_edge(f, "value", r1, "in")
	doc.add_edge(r1, "out", r2, "in")
	doc.add_edge(r2, "out", om, "v")
	var code := _compile(doc)
	assert_contains(code, "vec3(1.0) - vec3(vec3(amount))", "float splat applied through two reroutes")


func test_reroute_between_stages_gets_a_varying() -> void:
	# vertex-stage value → reroute → consumers in vertex AND fragment. The reroute
	# used to settle in vertex and hand fragment the raw vertex variable.
	var doc := _doc("spatial")
	var src := doc.add_node("math/one_minus", Vector2(0, 0))
	doc.get_node(src).set_stage_scope("vertex")
	var r := doc.add_node("utility/reroute", Vector2(100, 0))
	var in_vertex := doc.add_node("math/one_minus", Vector2(200, 0))
	doc.get_node(in_vertex).set_stage_scope("vertex")
	var in_fragment := doc.add_node("math/one_minus", Vector2(200, 100))
	doc.get_node(in_fragment).set_stage_scope("fragment")
	doc.add_edge(src, "result", r, "in")
	doc.add_edge(r, "out", in_vertex, "x")
	doc.add_edge(r, "out", in_fragment, "x")
	var code := _compile(doc)
	assert_contains(code, "varying float _v0;")
	assert_contains(_function(code, "fragment"), "1.0 - _v0", "fragment reads the varying")


func test_dangling_and_looping_reroutes_leave_the_input_default() -> void:
	var doc := _doc("canvas_item")
	var r1 := doc.add_node("utility/reroute", Vector2(0, 0))
	var r2 := doc.add_node("utility/reroute", Vector2(50, 0))
	doc.add_edge(r1, "out", r2, "in")
	doc.add_edge(r2, "out", r1, "in")
	var om := doc.add_node("math/one_minus", Vector2(200, 0))
	doc.add_edge(r2, "out", om, "x")
	var lone := doc.add_node("utility/reroute", Vector2(0, 100))
	var sn := doc.add_node("trig/sin", Vector2(200, 100))
	doc.add_edge(lone, "out", sn, "x")
	var code := _compile(doc)
	assert_contains(code, "1.0 - 0.0", "looping chain: default input")
	assert_contains(code, "sin(0.0)", "unfed reroute: default input")


# ---------------------------------------------------------------------------
# Implicit casts
# ---------------------------------------------------------------------------

func test_int_parameter_feeds_float_and_vector_inputs() -> void:
	var doc := _doc("canvas_item")
	var i := _param(doc, "parameter/int", "steps")
	var sn := doc.add_node("trig/sin", Vector2(200, 0))
	var om := doc.add_node("vector/one_minus", Vector2(200, 100))
	doc.add_edge(i, "value", sn, "x")
	doc.add_edge(i, "value", om, "v")
	var code := _compile(doc)
	assert_contains(code, "sin(float(steps))")
	assert_contains(code, "vec3(float(steps))")


func test_matrix_inputs_accept_the_other_matrix_size() -> void:
	var doc := _doc("spatial")
	var n := doc.add_node("matrix/model_normal", Vector2.ZERO)
	var td := doc.add_node("vector/transform_direction", Vector2(200, 0))
	doc.add_edge(n, registry.get_definition("matrix/model_normal").outputs[0]["id"], td, "m")
	assert_contains(_compile(doc), "(mat4(", "mat3 widened to mat4")


func test_matrix_never_truncates_into_a_vector() -> void:
	var doc := _doc("spatial")
	var m := doc.add_node("matrix/model", Vector2.ZERO)
	var om := doc.add_node("vector/one_minus", Vector2(200, 0))
	doc.add_edge(m, registry.get_definition("matrix/model").outputs[0]["id"], om, "v")
	var result := validator.validate(doc, registry)
	assert_false(result["success"])
	assert_true(_has(result["issues"], "E010", om))


# ---------------------------------------------------------------------------
# Subgraphs
# ---------------------------------------------------------------------------

func test_subgraph_consumed_in_vertex_stage_runs_in_vertex() -> void:
	var path := _save_inverter("inv_vertex")
	var doc := _doc("spatial")
	var f := _param(doc, "parameter/float", "amount")
	var sg := _subgraph(doc, path)
	var off := doc.add_node("output/vertex_offset", Vector2(400, 0))
	doc.add_edge(f, "value", sg, "x")
	doc.add_edge(sg, "y", off, "offset")
	var code := _compile(doc)
	assert_contains(_function(code, "vertex"), "1.0 - ", "inner one_minus runs in vertex()")
	assert_not_contains(_function(code, "fragment"), "1.0 - ")


func test_subgraph_output_read_in_light_crosses_with_a_varying() -> void:
	var path := _save_inverter("inv_light")
	var doc := _doc("spatial")
	var t := doc.add_node("input/time", Vector2.ZERO)
	var sg := _subgraph(doc, path)
	var in_light := doc.add_node("math/one_minus", Vector2(400, 0))
	doc.get_node(in_light).set_stage_scope("light")
	var in_frag := doc.add_node("math/one_minus", Vector2(400, 100))
	doc.add_edge(t, "time", sg, "x")
	doc.add_edge(sg, "y", in_light, "x")
	doc.add_edge(sg, "y", in_frag, "x")
	var code := _compile(doc)
	assert_contains(code, "varying float _v0;")
	assert_contains(_function(code, "light"), "1.0 - _v0")


func test_nested_subgraphs_and_inner_reroutes_are_inlined() -> void:
	var inner := _save_inverter("inv_inner", true)
	var outer := ShaderGraphDocument.new()
	outer.set_shader_domain("subgraph")
	var i := _sg_port(outer, "subgraph/input", "x", Vector2.ZERO)
	var nested := _subgraph(outer, inner)
	var o := _sg_port(outer, "subgraph/output", "y", Vector2(400, 0))
	outer.add_edge(i, "value", nested, "x")
	outer.add_edge(nested, "y", o, "value")
	var outer_path := _TMP_DIR.path_join("inv_outer.gssubgraph")
	GraphSerializer.new().save(outer, outer_path)

	var doc := _doc("canvas_item")
	var f := _param(doc, "parameter/float", "amount")
	var sg := _subgraph(doc, outer_path)
	var sn := doc.add_node("trig/sin", Vector2(600, 0))
	doc.add_edge(f, "value", sg, "x")
	doc.add_edge(sg, "y", sn, "x")
	var code := _compile(doc)
	assert_contains(code, "1.0 - ", "the innermost node is emitted")
	assert_contains(code, "= amount;", "the parameter reaches it through two levels and a reroute")


func test_subgraph_input_uses_inline_value_when_unconnected() -> void:
	var path := _save_inverter("inv_inline")
	var doc := _doc("canvas_item")
	var sg := _subgraph(doc, path)
	doc.get_node(sg).set_property("x", "0.25")
	var sn := doc.add_node("trig/sin", Vector2(400, 0))
	doc.add_edge(sg, "y", sn, "x")
	assert_contains(_compile(doc), "= 0.25;")


func test_subgraph_port_type_is_applied_before_inner_nodes() -> void:
	# A vec4 into a vec2 subgraph input must be cut to vec2 at the port, then
	# widened by nothing: the inner vector/one_minus gets a vec2 → incompatible.
	var sub := ShaderGraphDocument.new()
	sub.set_shader_domain("subgraph")
	var i := _sg_port(sub, "subgraph/input", "x", Vector2.ZERO, "vec2")
	var sw := sub.add_node("vector2/one_minus", Vector2(200, 0))
	var o := _sg_port(sub, "subgraph/output", "y", Vector2(400, 0), "vec2")
	sub.add_edge(i, "value", sw, "v")
	sub.add_edge(sw, "result", o, "value")
	var path := _TMP_DIR.path_join("vec2_port.gssubgraph")
	GraphSerializer.new().save(sub, path)
	var doc := _doc("canvas_item")
	var c := _param(doc, "parameter/color", "tint")
	var sg := _subgraph(doc, path)
	doc.add_edge(c, "value", sg, "x")
	var add := doc.add_node("vector2/add", Vector2(400, 0))
	doc.add_edge(sg, "y", add, "a")
	assert_contains(_compile(doc), "vec2 _t0 = tint.xy;", "the port truncates to its declared vec2")


func test_issue_inside_a_subgraph_is_reported_on_the_subgraph_node() -> void:
	var sub := ShaderGraphDocument.new()
	sub.set_shader_domain("subgraph")
	var scr := sub.add_node("input/screen_uv", Vector2.ZERO)   # fragment-only
	var o := _sg_port(sub, "subgraph/output", "y", Vector2(300, 0), "vec2")
	sub.add_edge(scr, registry.get_definition("input/screen_uv").outputs[0]["id"], o, "value")
	var path := _TMP_DIR.path_join("frag_only.gssubgraph")
	GraphSerializer.new().save(sub, path)
	var doc := _doc("spatial")
	var sg := _subgraph(doc, path)
	var off := doc.add_node("output/vertex_offset", Vector2(400, 0))
	doc.add_edge(sg, "y", off, "offset")  # vertex consumer of fragment-only data
	var result := validator.validate(doc, registry)
	assert_false(result["success"])
	var found := false
	for issue in result["issues"]:
		if issue["severity"] == 2 and issue["node_id"] in [sg, off]:
			found = true
	assert_true(found, "error points at nodes the user can see: %s" % str(result["issues"]))


func test_self_referencing_subgraph_does_not_hang() -> void:
	var path := _TMP_DIR.path_join("self_ref.gssubgraph")
	var sub := ShaderGraphDocument.new()
	sub.set_shader_domain("subgraph")
	var i := _sg_port(sub, "subgraph/input", "x", Vector2.ZERO)
	var me := sub.add_node("utility/subgraph", Vector2(200, 0))
	sub.get_node(me).set_property("subgraph_path", path)
	var o := _sg_port(sub, "subgraph/output", "y", Vector2(400, 0))
	sub.add_edge(i, "value", me, "x")
	sub.add_edge(me, "y", o, "value")
	GraphSerializer.new().save(sub, path)
	var doc := _doc("canvas_item")
	var sg := _subgraph(doc, path)
	var sn := doc.add_node("trig/sin", Vector2(400, 0))
	doc.add_edge(sg, "y", sn, "x")
	var flat := SubgraphFlattener.flatten(doc)
	assert_true(flat.get_all_nodes().size() < 64, "recursion is cut off")


func test_hidden_port_nodes_are_not_offered_in_search() -> void:
	for def in registry.search(""):
		assert_false((def as ShaderNodeDefinition).id.begins_with(SubgraphFlattener.PORT_PREFIX))
	assert_not_null(registry.get_definition(SubgraphFlattener.PORT_PREFIX + "vec3"))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _doc(domain: String) -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain(domain)
	doc.add_node({
		"spatial": "output/spatial",
		"canvas_item": "output/canvas_item",
	}[domain], Vector2(900, 0))
	return doc


func _param(doc: ShaderGraphDocument, def_id: String, param_name: String) -> String:
	var nid := doc.add_node(def_id, Vector2.ZERO)
	doc.get_node(nid).set_property("param_name", param_name)
	return nid


func _subgraph(doc: ShaderGraphDocument, path: String) -> String:
	var nid := doc.add_node("utility/subgraph", Vector2(200, 0))
	doc.get_node(nid).set_property("subgraph_path", path)
	return nid


func _sg_port(doc: ShaderGraphDocument, def_id: String, port: String, pos: Vector2,
		type_name := "float") -> String:
	var nid := doc.add_node(def_id, pos)
	var is_input := def_id == "subgraph/input"
	doc.get_node(nid).set_property("input_name" if is_input else "output_name", port)
	doc.get_node(nid).set_property("input_type" if is_input else "output_type", type_name)
	doc.get_node(nid).set_property("port_id", port)
	return nid


## Subgraph "x" (float) → one_minus → "y" (float), optionally through a reroute.
func _save_inverter(file_name: String, with_reroute := false) -> String:
	var sub := ShaderGraphDocument.new()
	sub.set_shader_domain("subgraph")
	var i := _sg_port(sub, "subgraph/input", "x", Vector2.ZERO)
	var om := sub.add_node("math/one_minus", Vector2(200, 0))
	var o := _sg_port(sub, "subgraph/output", "y", Vector2(400, 0))
	if with_reroute:
		var r := sub.add_node("utility/reroute", Vector2(100, 0))
		sub.add_edge(i, "value", r, "in")
		sub.add_edge(r, "out", om, "x")
	else:
		sub.add_edge(i, "value", om, "x")
	sub.add_edge(om, "result", o, "value")
	var path := _TMP_DIR.path_join(file_name + ".gssubgraph")
	GraphSerializer.new().save(sub, path)
	return path


func _compile(doc: ShaderGraphDocument) -> String:
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	return result["shader_code"]


## Body of `void <name>() { ... }` in generated code ("" when absent).
func _function(code: String, fn_name: String) -> String:
	var start := code.find("void %s()" % fn_name)
	if start < 0:
		return ""
	var end := code.find("\n}", start)
	return code.substr(start, end - start)


func _has(issues: Array, code: String, node_id: String) -> bool:
	for issue in issues:
		if issue["code"] == code and issue["node_id"] == node_id:
			return true
	return false


# ---------------------------------------------------------------------------
# Parameter names (they become uniforms)
# ---------------------------------------------------------------------------

func test_parameter_names_must_be_usable_uniform_names() -> void:
	for bad in ["my param", "2x", "float", "TIME", "COLOR", "_t3", "_sgs_screen_tex", "gl_Position",
			"floor", "texture", "mix"]:
		var doc := _doc("canvas_item")
		var p := _param(doc, "parameter/float", bad)
		var sn := doc.add_node("trig/sin", Vector2(200, 0))
		doc.add_edge(p, "value", sn, "x")
		var result := validator.validate(doc, registry)
		assert_true(_has(result["issues"], "E060", p), "'%s' rejected" % bad)
	for good in ["speed", "Speed2", "_offset", "SPEED"]:
		assert_true(ValidationEngine.is_valid_parameter_name(good), good)


func test_one_parameter_name_cannot_have_two_types() -> void:
	var doc := _doc("canvas_item")
	var f := _param(doc, "parameter/float", "tint")
	var c := _param(doc, "parameter/color", "tint")
	var sc := doc.add_node("color/scale", Vector2(200, 0))
	doc.add_edge(f, "value", sc, "s")
	doc.add_edge(c, "value", sc, "v")
	var result := validator.validate(doc, registry)
	assert_false(result["success"], "used to compile, with the colour silently replaced by the float")
	assert_true(_has(result["issues"], "E061", c))
	# Same name and type: one shared uniform, fine.
	var ok := _doc("canvas_item")
	var a := _param(ok, "parameter/float", "speed")
	var b := _param(ok, "parameter/float", "speed")
	var add := ok.add_node("math/add", Vector2(200, 0))
	ok.add_edge(a, "value", add, "a")
	ok.add_edge(b, "value", add, "b")
	assert_contains(_compile(ok), "speed + speed")


func test_parameter_may_share_a_name_with_helper_internals() -> void:
	# _sgs_blur(sampler2D tex, vec2 uv, float radius) once clashed with a uniform
	# named "tex" and Godot rejected the shader ("Redefinition of 'tex'").
	var doc := _doc("canvas_item")
	var tex := _param(doc, "parameter/texture2d", "tex")
	var blur := doc.add_node("filter/blur", Vector2(200, 0))
	doc.add_edge(tex, "value", blur, "tex")
	var radius := _param(doc, "parameter/float", "radius")
	doc.add_edge(radius, "value", blur, "radius")
	var code := _compile(doc)
	assert_contains(code, "uniform sampler2D tex;")
	assert_contains(code, "_sgs_blur(sampler2D _sgsl_tex", "the helper's own names step aside")
	assert_contains(code, "_sgs_blur(tex, ", "the call still passes the uniform")


# ---------------------------------------------------------------------------
# Output nodes
# ---------------------------------------------------------------------------

func test_each_output_node_appears_once() -> void:
	var doc := _doc("spatial")   # already has one output/spatial
	var extra := doc.add_node("output/spatial", Vector2(900, 300))
	var result := validator.validate(doc, registry)
	assert_false(result["success"])
	assert_true(_has(result["issues"], "E031", extra), "the extra copy is the one flagged")
	var flagged := 0
	for issue in result["issues"]:
		if issue["code"] == "E031":
			flagged += 1
	assert_eq(flagged, 1, "the first output stays valid")


func test_different_output_nodes_can_coexist() -> void:
	var doc := _doc("spatial")
	doc.add_node("output/vertex_offset", Vector2(900, 300))
	var result := validator.validate(doc, registry)
	assert_false(_has_code(result["issues"], "E031"))
	var twice := _doc("spatial")
	twice.add_node("output/vertex_offset", Vector2(900, 300))
	var dup := twice.add_node("output/vertex_offset", Vector2(900, 400))
	assert_true(_has(validator.validate(twice, registry)["issues"], "E031", dup))


func _has_code(issues: Array, code: String) -> bool:
	for issue in issues:
		if issue["code"] == code:
			return true
	return false


# ---------------------------------------------------------------------------
# Custom Function types
# ---------------------------------------------------------------------------

func test_custom_function_defaults_to_float() -> void:
	var doc := _doc("canvas_item")
	var cf := doc.add_node("utility/custom_function", Vector2.ZERO)
	doc.get_node(cf).set_property("body", "{a} + 1.0")
	var sn := doc.add_node("trig/sin", Vector2(200, 0))
	doc.add_edge(cf, "result", sn, "x")
	assert_contains(_compile(doc), "float _t0 = 0.0 + 1.0;", "old graphs without types keep compiling the same")


func test_custom_function_takes_and_returns_vectors() -> void:
	var doc := _doc("canvas_item")
	var v := _param(doc, "parameter/vec3", "dir")
	var cf := doc.add_node("utility/custom_function", Vector2(200, 0))
	var n := doc.get_node(cf)
	n.set_property("input_type", "vec3")
	n.set_property("output_type", "vec3")
	n.set_property("body", "normalize({a}) * 0.5")
	doc.add_edge(v, "value", cf, "a")
	var om := doc.add_node("vector/one_minus", Vector2(400, 0))
	doc.add_edge(cf, "result", om, "v")
	var code := _compile(doc)
	assert_contains(code, "vec3 _t0 = normalize(dir) * 0.5;")
	var ports := SubgraphContract.get_output_ports(doc, n, registry)
	assert_eq(int(ports[0]["type"]), SGSTypes.ShaderType.VEC3)


func test_custom_function_types_are_checked() -> void:
	var doc := _doc("canvas_item")
	var cf := doc.add_node("utility/custom_function", Vector2.ZERO)
	doc.get_node(cf).set_property("output_type", "vec2")
	var om := doc.add_node("vector/one_minus", Vector2(200, 0))
	doc.add_edge(cf, "result", om, "v")   # vec2 → vec3: incompatible
	assert_true(_has(validator.validate(doc, registry)["issues"], "E010", om))
	doc.get_node(cf).set_property("output_type", "sampler2D")
	assert_eq(SubgraphContract.custom_function_type(doc.get_node(cf), false), "float",
			"samplers are not offered: an expression cannot produce one")
# Subgraph input defaults and presets
# ---------------------------------------------------------------------------

func test_subgraph_input_default_value_applies_when_unwired() -> void:
	var sub := ShaderGraphDocument.new()
	sub.set_shader_domain("subgraph")
	var i := _sg_port(sub, "subgraph/input", "x", Vector2.ZERO)
	sub.get_node(i).set_property("default_value", "0.75")
	var om := sub.add_node("math/one_minus", Vector2(200, 0))
	var o := _sg_port(sub, "subgraph/output", "y", Vector2(400, 0))
	sub.add_edge(i, "value", om, "x")
	sub.add_edge(om, "result", o, "value")
	var path := _TMP_DIR.path_join("with_default.gssubgraph")
	GraphSerializer.new().save(sub, path)
	var doc := _doc("canvas_item")
	var sg := _subgraph(doc, path)
	var sn := doc.add_node("trig/sin", Vector2(400, 0))
	doc.add_edge(sg, "y", sn, "x")
	assert_contains(_compile(doc), "= 0.75;", "the input's own default")
	doc.get_node(sg).set_property("x", "0.1")
	assert_contains(_compile(doc), "= 0.1;", "a value typed on the Subgraph node wins")


func test_every_preset_lists_with_name_and_domains() -> void:
	var presets := PresetLibrary.list(true)
	assert_eq(presets.size(), 6)
	for p in presets:
		assert_false(str(p["name"]).is_empty(), str(p["path"]))
		assert_true(int(p["domains"]) & SGSTypes.DOMAIN_SPATIAL != 0, "%s works in 3D" % p["name"])
		var contract := SubgraphContract.load_contract_from_path(p["path"])
		assert_true(contract.get("valid", false), str(p["path"]))
		assert_true(contract["outputs"].size() > 0)
	assert_eq(PresetLibrary.search("fire", SGSTypes.DOMAIN_CANVAS_ITEM).map(func(p): return p["name"]), ["Flame"])
	assert_eq(PresetLibrary.search("rim", SGSTypes.DOMAIN_CANVAS_ITEM).size(), 0, "3D-only")
