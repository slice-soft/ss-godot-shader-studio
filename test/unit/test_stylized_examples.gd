## The stylized demo graphs compile, their committed shaders match the compiler
## output, and the demo scenes load. Regenerate with:
##   godot --headless --editor --path . --script tools/generate_stylized_examples.gd
extends TestCase

const GRAPH_DIR := "res://demo/stylized/graphs"
const SHADER_DIR := "res://demo/stylized/shaders"
const GRAPHS := [
	"toon_watercolor_3d", "inverted_hull_outline_3d", "lineart_watercolor_post_3d", "fog_volume_3d",
	"watercolor_post_2d", "sprite_outline_2d", "toon_light_2d", "fog_layer_2d",
]


func _compile(name: String) -> Dictionary:
	var path := "%s/%s.gshadergraph" % [GRAPH_DIR, name]
	var doc := GraphSerializer.new().load(path)
	assert_not_null(doc, path)
	if doc == null:
		return {"success": false, "shader_code": "", "issues": []}
	return ShaderGraphCompiler.new().compile_gd(doc, path)


func test_every_example_compiles_and_matches_committed_shader() -> void:
	for name in GRAPHS:
		var result := _compile(name)
		assert_true(result["success"], "%s: %s" % [name, str(result["issues"])])
		var committed := FileAccess.get_file_as_string("%s/%s.generated.gdshader" % [SHADER_DIR, name])
		assert_eq(result["shader_code"], committed,
			"%s.generated.gdshader is stale — rerun tools/generate_stylized_examples.gd" % name)


func test_toon_example_uses_custom_light() -> void:
	var code: String = _compile("toon_watercolor_3d")["shader_code"]
	assert_contains(code, "void light()")
	assert_contains(code, "_sgs_toon_band(")
	assert_contains(code, "_sgs_pigment(")


func test_outline_example_declares_hull_render_modes() -> void:
	var code: String = _compile("inverted_hull_outline_3d")["shader_code"]
	assert_contains(code, "render_mode cull_front, unshaded, shadows_disabled;")
	assert_contains(code, "VERTEX += ")


func test_post_3d_example_reads_depth_normal_and_screen() -> void:
	var code: String = _compile("lineart_watercolor_post_3d")["shader_code"]
	for needle in ["hint_depth_texture", "hint_normal_roughness_texture", "hint_screen_texture",
			"POSITION = ", "_sgs_depth_edge(", "_sgs_normal_edge(", "_sgs_kuwahara("]:
		assert_contains(code, needle)


func test_2d_examples_cover_post_outline_light_and_fog() -> void:
	assert_contains(_compile("watercolor_post_2d")["shader_code"], "shader_type canvas_item;")
	assert_contains(_compile("sprite_outline_2d")["shader_code"], "_sgs_sprite_outline(TEXTURE, ")
	var toon2d: String = _compile("toon_light_2d")["shader_code"]
	assert_contains(toon2d, "void light()")
	assert_contains(toon2d, "LIGHT = ")
	assert_contains(_compile("fog_layer_2d")["shader_code"], "_sgs_fbm(")
	assert_contains(_compile("fog_volume_3d")["shader_code"], "shader_type fog;")


func test_demo_scenes_load() -> void:
	for path in ["res://demo/stylized/watercolor_3d.tscn", "res://demo/stylized/watercolor_2d.tscn"]:
		var scene := load(path) as PackedScene
		assert_not_null(scene, path)
		if scene != null:
			var inst := scene.instantiate()
			assert_not_null(inst, path)
			inst.free()
