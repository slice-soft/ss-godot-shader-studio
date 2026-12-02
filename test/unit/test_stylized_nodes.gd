## Stylized / NPR pack: sampler aliases, filters, edges, watercolor helpers.
extends TestCase

const SubgraphContract = preload("res://addons/ss_godot_shader_studio/core/graph/subgraph_contract.gd")


var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _codes(issues: Array) -> Array:
	var out := []
	for i in issues:
		out.append(i["code"])
	return out


func _fullscreen() -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_name("Post")
	doc.set_shader_domain("fullscreen")
	return doc


func test_screen_sampler_is_referenced_by_uniform_name() -> void:
	var doc := _fullscreen()
	var scr := doc.add_node("sampler/screen", Vector2.ZERO)
	var uv := doc.add_node("input/screen_uv", Vector2(0, 100))
	var blur := doc.add_node("filter/blur", Vector2(200, 0))
	var out := doc.add_node("output/fullscreen", Vector2(400, 0))
	doc.add_edge(scr, "tex", blur, "tex")
	doc.add_edge(uv, "uv", blur, "uv")
	doc.add_edge(blur, "rgba", out, "color")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	assert_contains(code, "uniform sampler2D _sgs_screen_sampler : hint_screen_texture, filter_linear_mipmap, repeat_disable;")
	assert_contains(code, "_sgs_blur(_sgs_screen_sampler, ")
	assert_not_contains(code, "sampler2D _t", "no local sampler variables")


func test_canvas_texture_sampler_aliases_TEXTURE() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	var tex := doc.add_node("sampler/canvas_texture", Vector2.ZERO)
	var uv := doc.add_node("input/uv", Vector2(0, 100))
	var ol := doc.add_node("edge/sprite_outline", Vector2(200, 0))
	var out := doc.add_node("output/canvas_item", Vector2(400, 0))
	doc.add_edge(tex, "tex", ol, "tex")
	doc.add_edge(uv, "uv", ol, "uv")
	doc.add_edge(ol, "mask", out, "color")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_contains(result["shader_code"], "_sgs_sprite_outline(TEXTURE, ")
	assert_not_contains(result["shader_code"], "uniform sampler2D TEXTURE")


func test_unconnected_texture_input_is_E018() -> void:
	var doc := _fullscreen()
	doc.add_node("output/fullscreen", Vector2.ZERO)
	doc.add_node("edge/sobel", Vector2.ZERO)
	var result := compiler.compile_gd(doc)
	assert_false(result["success"])
	assert_array_has(_codes(result["issues"]), "E018")


func test_depth_edges_use_inverse_projection() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	var d := doc.add_node("sampler/depth", Vector2.ZERO)
	var uv := doc.add_node("input/screen_uv", Vector2(0, 100))
	var e := doc.add_node("edge/depth", Vector2(200, 0))
	var out := doc.add_node("output/spatial", Vector2(400, 0))
	doc.add_edge(d, "tex", e, "tex")
	doc.add_edge(uv, "uv", e, "uv")
	doc.add_edge(e, "edge", out, "albedo")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	assert_contains(code, "hint_depth_texture")
	assert_contains(code, "INV_PROJECTION_MATRIX")
	assert_true(code.find("float _sgs_linear_depth(") < code.find("float _sgs_depth_edge("),
		"helpers emitted in dependency order")


func test_noise_helpers_are_deduplicated() -> void:
	var doc := _fullscreen()
	var uv := doc.add_node("input/screen_uv", Vector2.ZERO)
	var a := doc.add_node("noise/fbm", Vector2(200, 0))
	var b := doc.add_node("stylize/paper_grain", Vector2(200, 100))
	var mix := doc.add_node("math/multiply", Vector2(400, 0))
	var out := doc.add_node("output/fullscreen", Vector2(600, 0))
	doc.add_edge(uv, "uv", a, "uv")
	doc.add_edge(uv, "uv", b, "uv")
	doc.add_edge(a, "result", mix, "a")
	doc.add_edge(b, "grain", mix, "b")
	doc.add_edge(mix, "result", out, "color")
	var code: String = compiler.compile_gd(doc)["shader_code"]
	assert_eq(code.count("float _sgs_fbm("), 1)
	assert_eq(code.count("vec2 _sgs_grad_hash("), 1)


func test_hull_offset_drives_vertex_offset() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	doc.add_node("output/spatial", Vector2(400, 200))
	var h := doc.add_node("outline/hull_offset", Vector2.ZERO)
	var vo := doc.add_node("output/vertex_offset", Vector2(200, 0))
	doc.add_edge(h, "offset", vo, "offset")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	var vtx := code.substr(code.find("void vertex()"))
	assert_contains(vtx.substr(0, vtx.find("}")), "normalize(NORMAL)")


func test_fullscreen_quad_writes_clip_position() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	doc.add_node("output/spatial", Vector2(400, 200))
	var q := doc.add_node("postprocess/fullscreen_quad", Vector2.ZERO)
	var cp := doc.add_node("output/clip_position", Vector2(200, 0))
	doc.add_edge(q, "position", cp, "position")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_contains(result["shader_code"], "POSITION = ")


func test_subgraph_nodes_bring_their_helpers() -> void:
	var sg_path := "user://sgs_noise_subgraph.gssubgraph"
	var sg := ShaderGraphDocument.new()
	sg.set_name("NoiseSG")
	sg.set_shader_domain("subgraph")
	var sin_ := sg.add_node("subgraph/input", Vector2.ZERO)
	sg.get_node(sin_).set_property("input_name", "uv")
	sg.get_node(sin_).set_property("input_type", "vec2")
	var n := sg.add_node("noise/gradient", Vector2(200, 0))
	var sout := sg.add_node("subgraph/output", Vector2(400, 0))
	sg.get_node(sout).set_property("output_name", "value")
	sg.get_node(sout).set_property("output_type", "float")
	sg.add_edge(sin_, "value", n, "uv")
	sg.add_edge(n, "result", sout, "value")
	assert_eq(GraphSerializer.new().save(sg, sg_path), OK)

	var doc := _fullscreen()
	var uv := doc.add_node("input/screen_uv", Vector2.ZERO)
	var node := doc.add_node("utility/subgraph", Vector2(200, 0))
	doc.get_node(node).set_property("subgraph_path", sg_path)
	var out := doc.add_node("output/fullscreen", Vector2(400, 0))
	var contract := SubgraphContract.load_contract_from_path(sg_path)
	assert_true(contract.get("valid", false), "subgraph contract loads")
	doc.add_edge(uv, "uv", node, contract["inputs"][0]["id"])
	doc.add_edge(node, contract["outputs"][0]["id"], out, "color")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_contains(result["shader_code"], "float _sgs_gradient_noise(")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sg_path))


## Godot rejects one function receiving samplers with different filter/hint settings,
## so a graph mixing screen (mipmapped) and depth (nearest) filters must not route
## both through a shared sampler helper.
func test_mixed_sampler_kinds_do_not_share_a_sampler_helper() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	var scr := doc.add_node("sampler/screen", Vector2.ZERO)
	var dep := doc.add_node("sampler/depth", Vector2.ZERO)
	var uv := doc.add_node("input/screen_uv", Vector2.ZERO)
	var sob := doc.add_node("edge/sobel", Vector2.ZERO)
	var de := doc.add_node("edge/depth", Vector2.ZERO)
	var mx := doc.add_node("math/max", Vector2.ZERO)
	var out := doc.add_node("output/spatial", Vector2.ZERO)
	doc.add_edge(scr, "tex", sob, "tex")
	doc.add_edge(uv, "uv", sob, "uv")
	doc.add_edge(dep, "tex", de, "tex")
	doc.add_edge(uv, "uv", de, "uv")
	doc.add_edge(sob, "edge", mx, "a")
	doc.add_edge(de, "edge", mx, "b")
	doc.add_edge(mx, "result", out, "roughness")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	assert_not_contains(result["shader_code"], "_sgs_texel(")
