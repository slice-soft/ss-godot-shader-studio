## Per-node preview shaders (ShaderGraphCompiler.compile_node_previews).
## tools/verify_node_catalog.gd additionally feeds every preview of every project
## graph to Godot's shader parser (see test_godot_shader_parser.gd).
extends TestCase

var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _doc(domain: String) -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain(domain)
	return doc


func test_spatial_preview_is_unshaded_and_paints_albedo() -> void:
	var doc := _doc("spatial")
	var t := doc.add_node("input/time", Vector2.ZERO)
	var s := doc.add_node("trig/sin", Vector2(200, 0))
	doc.add_edge(t, "time", s, "x")
	var out := doc.add_node("output/spatial", Vector2(400, 0))
	doc.add_edge(s, "result", out, "albedo")

	var previews := compiler.compile_node_previews(doc)
	assert_true(previews.has(s), "sin node gets a preview")
	var code: String = previews[s]
	assert_contains(code, "shader_type spatial;")
	assert_contains(code, "render_mode unshaded;")
	assert_contains(code, "ALBEDO = (vec4(vec3(float(")
	assert_false(previews.has(out), "output nodes get no preview")


func test_preview_stops_at_its_node() -> void:
	var doc := _doc("canvas_item")
	var uv := doc.add_node("input/uv", Vector2.ZERO)
	var a := doc.add_node("math/add", Vector2(200, 0))
	var m := doc.add_node("math/multiply", Vector2(400, 0))
	doc.add_edge(a, "result", m, "a")
	var out := doc.add_node("output/canvas_item", Vector2(600, 0))
	doc.add_edge(m, "result", out, "color")

	var previews := compiler.compile_node_previews(doc)
	var add_code: String = previews[a]
	var mul_code: String = previews[m]
	assert_contains(add_code, "shader_type canvas_item;")
	assert_contains(add_code, "COLOR = vec4(")
	assert_not_contains(add_code, " * ", "the add preview does not run the multiply")
	assert_contains(mul_code, " * ")
	assert_true(previews.has(uv), "built-in aliases are previewed too")


func test_vertex_only_node_goes_through_a_varying() -> void:
	var doc := _doc("spatial")
	var wp := doc.add_node("input/world_position", Vector2.ZERO)
	var out := doc.add_node("output/spatial", Vector2(300, 0))
	doc.add_edge(wp, "pos", out, "albedo")

	var code: String = compiler.compile_node_previews(doc).get(wp, "")
	assert_contains(code, "varying vec4 %s;" % ShaderGraphCompiler.PREVIEW_VARYING)
	assert_contains(code, "void vertex()")
	assert_contains(code, "ALBEDO = %s.rgb;" % ShaderGraphCompiler.PREVIEW_VARYING)


func test_only_texture_parameters_get_a_preview() -> void:
	var doc := _doc("spatial")
	var p := doc.add_node("parameter/color", Vector2.ZERO)
	doc.get_node(p).set_property("param_name", "tint")
	var tex := doc.add_node("parameter/texture2d", Vector2(0, 200))
	doc.get_node(tex).set_property("param_name", "albedo_tex")
	var out := doc.add_node("output/spatial", Vector2(300, 0))
	doc.add_edge(p, "value", out, "albedo")

	var previews := compiler.compile_node_previews(doc)
	assert_false(previews.has(p), "colour parameters show their value inline already")
	assert_contains(previews.get(tex, ""), "ALBEDO = (texture(albedo_tex, UV)).rgb;")


func test_no_previews_for_unsupported_domains_or_invalid_graphs() -> void:
	var sky := _doc("sky")
	sky.add_node("input/time", Vector2.ZERO)
	assert_eq(compiler.compile_node_previews(sky).size(), 0, "sky has no node previews")

	var broken := _doc("spatial")
	broken.add_node("math/add", Vector2.ZERO)  # no output node → validation fails
	assert_eq(compiler.compile_node_previews(broken).size(), 0)


func test_preview_expression_by_type() -> void:
	var T := SGSTypes.ShaderType
	assert_eq(ShaderGraphCompiler.preview_expression("x", T.FLOAT), "vec4(vec3(float(x)), 1.0)")
	assert_eq(ShaderGraphCompiler.preview_expression("x", T.UV), "vec4(x, 0.0, 1.0)")
	assert_eq(ShaderGraphCompiler.preview_expression("x", T.NORMAL), "vec4(x, 1.0)")
	assert_eq(ShaderGraphCompiler.preview_expression("x", T.COLOR), "x")
	assert_eq(ShaderGraphCompiler.preview_expression("x", T.SAMPLER2D), "texture(x, UV)")
	assert_eq(ShaderGraphCompiler.preview_expression("x", T.MAT4), "")
