## Showcase pack: retro nodes, depth fade, alpha scissor and the showcase graphs.
## Regenerate the graphs with:
##   godot --headless --editor --path . --script tools/generate_showcase_examples.gd
extends TestCase

const GRAPH_DIR := "res://demo/showcase/graphs"
const SHADER_DIR := "res://demo/showcase/shaders"
const GRAPHS := [
	"gameboy_screen", "beach_terrain_3d", "depth_water_3d", "dissolve_3d", "wind_grass_3d",
	"hologram_shield_3d", "fog_interactive_3d", "water_reflection_2d", "dissolve_sprite_2d", "lava_ramp_3d",
]

var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _compile_example(name: String) -> Dictionary:
	var path := "%s/%s.gshadergraph" % [GRAPH_DIR, name]
	var doc := GraphSerializer.new().load(path)
	assert_not_null(doc, path)
	if doc == null:
		return {"success": false, "shader_code": "", "issues": []}
	return compiler.compile_gd(doc, path)


func _spatial() -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	return doc


func test_every_showcase_graph_matches_committed_shader() -> void:
	for name in GRAPHS:
		var result := _compile_example(name)
		assert_true(result["success"], "%s: %s" % [name, str(result["issues"])])
		var committed := FileAccess.get_file_as_string("%s/%s.generated.gdshader" % [SHADER_DIR, name])
		assert_eq(result["shader_code"], committed,
			"%s.generated.gdshader is stale — rerun tools/generate_showcase_examples.gd" % name)


func test_showcase_scenes_load() -> void:
	for path in ["res://demo/showcase/showcase_3d.tscn", "res://demo/showcase/showcase_2d.tscn"]:
		assert_not_null(load(path), path)


func test_retro_chain_pixelate_bayer_palette_grid() -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	var uv := doc.add_node("input/uv", Vector2.ZERO)
	var px := doc.add_node("uv/pixelate", Vector2(200, 0))
	doc.add_edge(uv, "uv", px, "uv")
	var b := doc.add_node("effects/bayer_dither", Vector2(400, 0))
	doc.add_edge(px, "pixel", b, "pixel")
	var pal := doc.add_node("image/palette_4", Vector2(600, 0))
	doc.add_edge(b, "result", pal, "value")
	for c in ["c0", "c1", "c2", "c3"]:
		doc.get_node(pal).set_property(c, "vec4(0.5)")
	var grid := doc.add_node("effects/pixel_grid", Vector2(400, 200))
	doc.add_edge(px, "cell", grid, "cell")
	var sc := doc.add_node("vector/scale", Vector2(800, 0))
	doc.add_edge(pal, "rgb", sc, "v")
	doc.add_edge(grid, "mask", sc, "s")
	var app := doc.add_node("swizzle/vec3_append_w", Vector2(1000, 0))
	doc.add_edge(sc, "result", app, "v")
	var out := doc.add_node("output/canvas_item", Vector2(1200, 0))
	doc.add_edge(app, "result", out, "color")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	for needle in ["float _sgs_bayer4(", "vec3 _sgs_palette4(", "floor(", "fract("]:
		assert_contains(code, needle)


func test_depth_fade_compares_scene_depth_with_fragment_depth() -> void:
	var doc := _spatial()
	var df := doc.add_node("camera/depth_fade", Vector2.ZERO)
	var out := doc.add_node("output/spatial", Vector2(300, 0))
	doc.add_edge(df, "result", out, "alpha")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	var code: String = result["shader_code"]
	assert_contains(code, "hint_depth_texture")
	assert_contains(code, "INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0,")
	assert_contains(code, "-VERTEX.z")


func test_alpha_scissor_only_written_when_set() -> void:
	var doc := _spatial()
	var out := doc.add_node("output/spatial", Vector2.ZERO)
	var code: String = compiler.compile_gd(doc)["shader_code"]
	assert_false(code.contains("ALPHA_SCISSOR_THRESHOLD"), "unset scissor must not be written")
	doc.get_node(out).set_property("alpha_scissor", "0.5")
	doc.get_node(out).set_property("alpha", "0.3")
	code = compiler.compile_gd(doc)["shader_code"]
	assert_contains(code, "ALPHA_SCISSOR_THRESHOLD = 0.5;")


func test_grass_offsets_in_vertex_and_colours_in_fragment() -> void:
	var code: String = _compile_example("wind_grass_3d")["shader_code"]
	assert_contains(code, "render_mode cull_disabled;")
	var vtx := code.substr(code.find("void vertex()"))
	vtx = vtx.substr(0, vtx.find("\n}"))
	assert_contains(vtx, "VERTEX += ")
	assert_contains(vtx, "player_position")


func test_water_reflection_finds_mirror_line_from_derivatives() -> void:
	var code: String = _compile_example("water_reflection_2d")["shader_code"]
	assert_contains(code, "dFdy(")
	assert_contains(code, "hint_screen_texture")
