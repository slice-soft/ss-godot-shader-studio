## Generates the stylized (watercolor + line art) example graphs, compiles them and
## builds the 2D and 3D demo scenes that use them.
##
##   godot --headless --editor --path . --script tools/generate_stylized_examples.gd
##
## Outputs:
##   demo/stylized/graphs/*.gshadergraph            editable sources
##   demo/stylized/shaders/*.generated.gdshader     compiled shaders used by the scenes
##   demo/stylized/watercolor_3d.tscn, watercolor_2d.tscn
extends SceneTree

const ROOT := "res://demo/stylized"
const GRAPH_DIR := ROOT + "/graphs"
const SHADER_DIR := ROOT + "/shaders"

var _registry: NodeRegistry
var _shaders: Dictionary = {}  # graph name -> Shader


func _initialize() -> void:
	if Engine.has_singleton("NodeRegistry"):
		_registry = Engine.get_singleton("NodeRegistry")
	else:
		_registry = NodeRegistry.new()
		StdlibRegistration.register_all(_registry)
		Engine.register_singleton("NodeRegistry", _registry)
	for dir in [GRAPH_DIR, SHADER_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))

	var ok := true
	for entry in [
		["toon_watercolor_3d", _toon_watercolor_3d()],
		["inverted_hull_outline_3d", _inverted_hull_outline_3d()],
		["lineart_watercolor_post_3d", _lineart_watercolor_post_3d()],
		["fog_volume_3d", _fog_volume_3d()],
		["watercolor_post_2d", _watercolor_post_2d()],
		["sprite_outline_2d", _sprite_outline_2d()],
		["toon_light_2d", _toon_light_2d()],
		["fog_layer_2d", _fog_layer_2d()],
	]:
		ok = _write(entry[0], entry[1]) and ok
	if not ok:
		push_error("Stylized examples: at least one graph failed to compile.")
		quit(1)
		return

	_save_scene(_build_scene_3d(), ROOT + "/watercolor_3d.tscn")
	_save_scene(_build_scene_2d(), ROOT + "/watercolor_2d.tscn")
	print("Stylized examples generated.")
	quit(0)


# ---------------------------------------------------------------------------
# Tiny graph-building DSL
# ---------------------------------------------------------------------------

class G:
	var doc := ShaderGraphDocument.new()
	var _col := {}

	func _init(name: String, domain: String) -> void:
		doc.set_name(name)
		doc.set_shader_domain(domain)

	## Adds a node in column `col` (stacked top to bottom by estimated height).
	func n(def_id: String, col: int, props: Dictionary = {}, title: String = "") -> String:
		var def := (Engine.get_singleton("NodeRegistry") as NodeRegistry).get_definition(def_id)
		var y: float = _col.get(col, 40.0)
		_col[col] = y + _height(def) + 40.0
		# Column 0 holds parameter widgets, which are wider than regular nodes.
		var id := doc.add_node(def_id, Vector2(40 + col * 300 + (100 if col > 0 else 0), y))
		var inst := doc.get_node(id)
		inst.set_title(title if not title.is_empty() else def.display_name)
		for k in props:
			inst.set_property(k, props[k])
		return id

	## Rough widget height: header + one row per port; float parameters show a
	## slider block and colour parameters a picker row. Regular nodes also show
	## the editor's inline preview (80 px + margin) under their ports.
	func _height(def: ShaderNodeDefinition) -> float:
		if def.id == "parameter/float":
			return 200.0
		if def.id.begins_with("parameter/"):
			return 110.0
		var extra := 0.0 if def.id.begins_with("output/") else 88.0
		if def.id == "color/color_ramp":
			extra += 75.0
		elif def.id == "math/float_curve":
			extra += 160.0
		return 50.0 + 32.0 * maxi(def.inputs.size(), def.outputs.size()) + extra

	## Float parameters get a slider range that contains their default.
	func param(kind: String, name: String, default_value: String, title: String = "") -> String:
		var props := {"param_name": name, "default_value": default_value}
		if kind == "float":
			var dv := float(default_value)
			var hi := maxf(1.0, ceilf(dv * 2.0))
			props["param_min"] = "0.0"
			props["param_max"] = str(hi)
			props["param_step"] = "0.001" if hi <= 1.0 else "0.01"
		return n("parameter/" + kind, 0, props, title if not title.is_empty() else name.capitalize())

	func e(from_id: String, from_port: String, to_id: String, to_port: String) -> void:
		doc.add_edge(from_id, from_port, to_id, to_port)


func _write(name: String, g: G) -> bool:
	var graph_path := "%s/%s.gshadergraph" % [GRAPH_DIR, name]
	var shader_path := "%s/%s.generated.gdshader" % [SHADER_DIR, name]
	g.doc.set_generated_shader_dir(SHADER_DIR)
	var result := ShaderGraphCompiler.new().compile_gd(g.doc, graph_path)
	if not result["success"]:
		push_error("%s: %s" % [name, str(result["issues"])])
		return false
	GraphSerializer.new().save(g.doc, graph_path)
	var f := FileAccess.open(shader_path, FileAccess.WRITE)
	f.store_string(result["shader_code"])
	f.close()
	var sh := Shader.new()
	sh.code = result["shader_code"]
	sh.resource_path = shader_path
	_shaders[name] = sh
	print("  %s -> %s" % [graph_path, shader_path])
	return true


# ---------------------------------------------------------------------------
# 3D graphs
# ---------------------------------------------------------------------------

## Toon shading with coloured shadows and paper granulation, via a custom light().
func _toon_watercolor_3d() -> G:
	var g := G.new("Toon Watercolor 3D", "spatial")
	var base := g.param("color", "base_color", "vec4(0.86, 0.47, 0.36, 1.0)", "Base Color")
	var shadow := g.param("color", "shadow_tint", "vec4(0.42, 0.45, 0.72, 1.0)", "Shadow Tint")
	var bands := g.param("float", "bands", "2.0", "Bands")
	var soft := g.param("float", "band_softness", "0.12", "Band Softness")
	var gscale := g.param("float", "grain_scale", "24.0", "Grain Scale")
	var gamount := g.param("float", "granulation", "0.35", "Granulation")

	# fragment: albedo with paper granulation
	var uv := g.n("input/uv", 1)
	var grain := g.n("stylize/paper_grain", 2)
	g.e(uv, "uv", grain, "uv")
	g.e(gscale, "value", grain, "scale")
	var dens := g.n("math/subtract", 3, {"b": "0.5"}, "Grain - 0.5")
	g.e(grain, "grain", dens, "a")
	var dens2 := g.n("math/multiply", 3, {}, "× Granulation")
	g.e(dens, "result", dens2, "a")
	g.e(gamount, "value", dens2, "b")
	var dens3 := g.n("math/add", 3, {"a": "1.0"}, "Density")
	g.e(dens2, "result", dens3, "b")
	var pig := g.n("stylize/pigment_density", 4)
	g.e(base, "value", pig, "color")
	g.e(dens3, "result", pig, "density")
	var out := g.n("output/spatial", 5, {"roughness": "1.0"})
	g.e(pig, "result", out, "albedo")

	# light(): banded half-lambert × shadow attenuation, shadows tinted instead of black
	var ln := g.n("light/normal", 1)
	var ld := g.n("light/direction", 1)
	var att := g.n("light/attenuation", 1)
	var hl := g.n("lighting/half_lambert", 2)
	g.e(ln, "normal", hl, "normal")
	g.e(ld, "dir", hl, "light")
	var lit := g.n("math/multiply", 2, {}, "× Attenuation")
	g.e(hl, "result", lit, "a")
	g.e(att, "value", lit, "b")
	var band := g.n("lighting/toon_band", 3)
	g.e(lit, "result", band, "value")
	g.e(bands, "value", band, "steps")
	g.e(soft, "value", band, "softness")
	var tint := g.n("vector/mix", 4, {"b": "vec3(1.0)"}, "Shadow → Light")
	g.e(shadow, "value", tint, "a")
	g.e(band, "result", tint, "t")
	var lc := g.n("light/color", 4)
	var surf := g.n("light/surface", 4)
	var m1 := g.n("vector/multiply", 5)
	g.e(tint, "result", m1, "a")
	g.e(lc, "color", m1, "b")
	var m2 := g.n("vector/multiply", 5)
	g.e(m1, "result", m2, "a")
	g.e(surf, "albedo", m2, "b")
	var lo := g.n("output/light", 6)
	g.e(m2, "result", lo, "diffuse")
	return g


## Outline shell for a second material pass (next_pass): front faces culled.
func _inverted_hull_outline_3d() -> G:
	var g := G.new("Inverted Hull Outline 3D", "spatial")
	g.doc.set_render_modes(["cull_front", "unshaded", "shadows_disabled"])
	var col := g.param("color", "outline_color", "vec4(0.16, 0.12, 0.14, 1.0)", "Outline Color")
	var width := g.param("float", "outline_width", "0.004", "Outline Width")
	var sc := g.param("float", "screen_constant", "1.0", "Screen Constant")
	var hull := g.n("outline/hull_offset", 1)
	g.e(width, "value", hull, "width")
	g.e(sc, "value", hull, "screen_constant")
	var vo := g.n("output/vertex_offset", 2)
	g.e(hull, "offset", vo, "offset")
	var out := g.n("output/spatial", 2)
	g.e(col, "value", out, "albedo")
	return g


## Full-screen 3D pass: painterly colour (kuwahara + watercolor pigment + paper)
## plus ink lines from depth and normal discontinuities, all hand-wobbled.
func _lineart_watercolor_post_3d() -> G:
	var g := G.new("Line Art Watercolor Post 3D", "spatial")
	g.doc.set_render_modes(["unshaded", "fog_disabled", "shadows_disabled"])
	var ink := g.param("color", "ink_color", "vec4(0.14, 0.11, 0.13, 1.0)", "Ink Color")
	var paper_tint := g.param("color", "paper_tint", "vec4(0.97, 0.94, 0.86, 1.0)", "Paper Tint")
	var wobble := g.param("float", "wobble_strength", "0.004", "Wobble Strength")
	var line_w := g.param("float", "line_width", "1.2", "Line Width (px)")
	var depth_sens := g.param("float", "depth_sensitivity", "0.06", "Depth Edge Threshold")
	var normal_sens := g.param("float", "normal_sensitivity", "0.25", "Normal Edge Threshold")
	var darkening := g.param("float", "edge_darkening", "1.4", "Edge Darkening")
	var radius := g.param("float", "paint_radius", "2.0", "Paint Radius")

	# vertex: full-screen quad
	var quad := g.n("postprocess/fullscreen_quad", 1)
	var clip := g.n("output/clip_position", 2)
	g.e(quad, "position", clip, "position")

	var scr := g.n("sampler/screen", 1)
	var depth := g.n("sampler/depth", 1)
	var nrm := g.n("sampler/normal_roughness", 1)
	var suv := g.n("input/screen_uv", 1)
	var wob := g.n("stylize/uv_wobble", 2, {"scale": "9.0"})
	g.e(suv, "uv", wob, "uv")
	g.e(wobble, "value", wob, "strength")

	var paint := g.n("filter/kuwahara", 3)
	g.e(scr, "tex", paint, "tex")
	g.e(wob, "uv_out", paint, "uv")
	g.e(radius, "value", paint, "radius")
	var sob := g.n("edge/sobel", 3, {"thickness": "2.0"})
	g.e(scr, "tex", sob, "tex")
	g.e(wob, "uv_out", sob, "uv")
	var grain := g.n("stylize/paper_grain", 3, {"scale": "38.0"})
	g.e(suv, "uv", grain, "uv")

	var wc := g.n("stylize/watercolor", 4, {"granulation": "0.5"})
	g.e(paint, "rgb", wc, "color")
	g.e(sob, "edge", wc, "edge")
	g.e(grain, "grain", wc, "grain")
	g.e(darkening, "value", wc, "edge_darkening")
	var paper := g.n("vector/mix", 4, {"b": "vec3(1.0)"}, "Paper")
	g.e(paper_tint, "value", paper, "a")
	g.e(grain, "grain", paper, "t")
	var on_paper := g.n("vector/multiply", 5, {}, "Paint × Paper")
	g.e(wc, "result", on_paper, "a")
	g.e(paper, "result", on_paper, "b")

	var de := g.n("edge/depth", 3)
	g.e(depth, "tex", de, "tex")
	g.e(wob, "uv_out", de, "uv")
	g.e(line_w, "value", de, "thickness")
	var ne := g.n("edge/normal", 3)
	g.e(nrm, "tex", ne, "tex")
	g.e(wob, "uv_out", ne, "uv")
	g.e(line_w, "value", ne, "thickness")
	var dl := g.n("float/smoothstep", 4, {"edge0": "0.0"}, "Depth Lines")
	g.e(depth_sens, "value", dl, "edge1")
	g.e(de, "edge", dl, "x")
	var nl := g.n("float/smoothstep", 4, {"edge0": "0.05"}, "Normal Lines")
	g.e(normal_sens, "value", nl, "edge1")
	g.e(ne, "edge", nl, "x")
	var lines := g.n("math/max", 5, {}, "Lines")
	g.e(dl, "result", lines, "a")
	g.e(nl, "result", lines, "b")

	var inked := g.n("vector/mix", 6, {}, "Ink")
	g.e(on_paper, "result", inked, "a")
	g.e(ink, "value", inked, "b")
	g.e(lines, "result", inked, "t")
	var out := g.n("output/spatial", 7)
	g.e(inked, "result", out, "albedo")
	return g


## Volumetric FogVolume material: drifting 3D FBM with soft volume edges.
func _fog_volume_3d() -> G:
	var g := G.new("Fog Volume 3D", "fog")
	var col := g.param("color", "fog_color", "vec4(0.88, 0.9, 0.95, 1.0)", "Fog Color")
	var density := g.param("float", "density", "2.5", "Density")
	var glow := g.param("float", "glow", "0.35", "Glow")
	var scale := g.param("float", "noise_scale", "0.35", "Noise Scale")
	var fade := g.param("float", "edge_fade", "1.5", "Edge Fade")
	var drift := g.param("vec3", "drift", "vec3(0.25, 0.0, 0.1)", "Drift")
	var wp := g.n("input/fog_world_position", 1)
	var t := g.n("input/time", 1)
	var move := g.n("vector/scale", 2, {}, "Drift × Time")
	g.e(drift, "value", move, "v")
	g.e(t, "time", move, "s")
	var p := g.n("vector/add", 2, {}, "Sample Pos")
	g.e(wp, "pos", p, "a")
	g.e(move, "result", p, "b")
	var fbm := g.n("noise/fbm_3d", 3)
	g.e(p, "result", fbm, "pos")
	g.e(scale, "value", fbm, "scale")
	var shape := g.n("float/smoothstep", 4, {"edge0": "0.3", "edge1": "0.7"}, "Wisps")
	g.e(fbm, "result", shape, "x")
	var sdf := g.n("input/fog_sdf", 3)
	var neg := g.n("math/negate", 4)
	g.e(sdf, "sdf", neg, "x")
	var edge := g.n("math/divide", 5, {}, "Edge Falloff")
	g.e(neg, "result", edge, "a")
	g.e(fade, "value", edge, "b")
	var edge_c := g.n("float/saturate", 5)
	g.e(edge, "result", edge_c, "x")
	var d1 := g.n("math/multiply", 6)
	g.e(shape, "result", d1, "a")
	g.e(edge_c, "result", d1, "b")
	var d2 := g.n("math/multiply", 6)
	g.e(d1, "result", d2, "a")
	g.e(density, "value", d2, "b")
	var emit := g.n("vector/scale", 6, {}, "Self Light")
	g.e(col, "value", emit, "v")
	g.e(glow, "value", emit, "s")
	var out := g.n("output/fog", 7)
	g.e(d2, "result", out, "density")
	g.e(col, "value", out, "albedo")
	g.e(emit, "result", out, "emission")
	return g


# ---------------------------------------------------------------------------
# 2D graphs
# ---------------------------------------------------------------------------

## Screen-space watercolor for 2D games: wobble, kuwahara, pigment pooling, paper,
## optional "boiling" (stepped wobble animation, 0 = static).
func _watercolor_post_2d() -> G:
	var g := G.new("Watercolor Post 2D", "fullscreen")
	var paper_tint := g.param("color", "paper_tint", "vec4(0.97, 0.94, 0.86, 1.0)", "Paper Tint")
	var wobble := g.param("float", "wobble_strength", "0.006", "Wobble Strength")
	var boil := g.param("float", "boil_fps", "4.0", "Boil FPS")
	var radius := g.param("float", "paint_radius", "3.0", "Paint Radius")
	var darkening := g.param("float", "edge_darkening", "1.6", "Edge Darkening")
	var gran := g.param("float", "granulation", "0.6", "Granulation")

	var scr := g.n("sampler/screen", 1)
	var suv := g.n("input/screen_uv", 1)
	var t := g.n("input/time", 1)
	var tf := g.n("math/multiply", 2, {}, "Time × FPS")
	g.e(t, "time", tf, "a")
	g.e(boil, "value", tf, "b")
	var step_t := g.n("math/floor", 2, {}, "Boil Step")
	g.e(tf, "result", step_t, "x")
	var wob := g.n("stylize/uv_wobble", 3, {"scale": "12.0"})
	g.e(suv, "uv", wob, "uv")
	g.e(wobble, "value", wob, "strength")
	g.e(step_t, "result", wob, "time")

	var paint := g.n("filter/kuwahara", 4)
	g.e(scr, "tex", paint, "tex")
	g.e(wob, "uv_out", paint, "uv")
	g.e(radius, "value", paint, "radius")
	var sob := g.n("edge/sobel", 4, {"thickness": "2.0"})
	g.e(scr, "tex", sob, "tex")
	g.e(wob, "uv_out", sob, "uv")
	var grain := g.n("stylize/paper_grain", 4, {"scale": "36.0"})
	g.e(suv, "uv", grain, "uv")

	var wc := g.n("stylize/watercolor", 5)
	g.e(paint, "rgb", wc, "color")
	g.e(sob, "edge", wc, "edge")
	g.e(grain, "grain", wc, "grain")
	g.e(darkening, "value", wc, "edge_darkening")
	g.e(gran, "value", wc, "granulation")
	var paper := g.n("vector/mix", 5, {"b": "vec3(1.0)"}, "Paper")
	g.e(paper_tint, "value", paper, "a")
	g.e(grain, "grain", paper, "t")
	var final := g.n("vector/multiply", 6, {}, "Paint × Paper")
	g.e(wc, "result", final, "a")
	g.e(paper, "result", final, "b")
	var out := g.n("output/fullscreen", 7)
	g.e(final, "result", out, "color")
	return g


## Alpha-based sprite outline (needs transparent padding around the sprite).
func _sprite_outline_2d() -> G:
	var g := G.new("Sprite Outline 2D", "canvas_item")
	var col := g.param("color", "outline_color", "vec4(0.14, 0.1, 0.12, 1.0)", "Outline Color")
	var width := g.param("float", "outline_width", "3.0", "Outline Width (px)")
	var tex := g.n("sampler/canvas_texture", 1)
	var uv := g.n("input/uv", 1)
	var src := g.n("input/canvas_texture", 1)
	var ol := g.n("edge/sprite_outline", 2)
	g.e(tex, "tex", ol, "tex")
	g.e(uv, "uv", ol, "uv")
	g.e(width, "value", ol, "width")
	var split := g.n("swizzle/split_vec4", 2, {}, "Outline RGBA")
	g.e(col, "value", split, "v")
	var rgb := g.n("vector/mix", 3, {}, "Outline → Sprite")
	g.e(col, "value", rgb, "a")
	g.e(src, "rgb", rgb, "b")
	g.e(src, "a", rgb, "t")
	var oa := g.n("math/multiply", 3, {}, "Outline Alpha")
	g.e(ol, "mask", oa, "a")
	g.e(split, "w", oa, "b")
	var a := g.n("math/max", 4, {}, "Alpha")
	g.e(src, "a", a, "a")
	g.e(oa, "result", a, "b")
	var rgba := g.n("swizzle/vec3_append_w", 5)
	g.e(rgb, "result", rgba, "v")
	g.e(a, "result", rgba, "w")
	var out := g.n("output/canvas_item", 6)
	g.e(rgba, "result", out, "color")
	return g


## Light2D quantized into toon bands: keeps the light's colour, bands its intensity
## (PointLight2D falloff becomes hard rings).
func _toon_light_2d() -> G:
	var g := G.new("Toon Light 2D", "canvas_item")
	var bands := g.param("float", "bands", "3.0", "Tones")
	var soft := g.param("float", "band_softness", "0.15", "Band Softness")
	g.n("output/canvas_item", 6)
	var lc := g.n("light2d/color", 1)
	var surf := g.n("light2d/surface", 1)
	var luma := g.n("image/grayscale", 2, {}, "Intensity")
	g.e(lc, "light", luma, "color")
	var band := g.n("lighting/toon_band", 3)
	g.e(luma, "result", band, "value")
	g.e(bands, "value", band, "steps")
	g.e(soft, "value", band, "softness")
	var safe := g.n("math/max", 3, {"b": "0.001"}, "Safe Intensity")
	g.e(luma, "result", safe, "a")
	var ratio := g.n("math/divide", 4, {}, "Band / Intensity")
	g.e(band, "result", ratio, "a")
	g.e(safe, "result", ratio, "b")
	var banded := g.n("vector/scale", 4, {}, "Banded Light")
	g.e(lc, "light", banded, "v")
	g.e(ratio, "result", banded, "s")
	var split := g.n("swizzle/split_vec4", 2, {}, "Surface")
	g.e(surf, "color", split, "v")
	var albedo := g.n("color/color_to_vec3", 2, {}, "Surface RGB")
	g.e(surf, "color", albedo, "color")
	var lit := g.n("vector/multiply", 5, {}, "Surface × Light")
	g.e(albedo, "rgb", lit, "a")
	g.e(banded, "result", lit, "b")
	var rgba := g.n("swizzle/vec3_append_w", 5)
	g.e(lit, "result", rgba, "v")
	g.e(split, "w", rgba, "w")
	var lo := g.n("output/canvas_light", 6)
	g.e(rgba, "result", lo, "light")
	return g


## Drifting fog band for 2D scenes (thicker at the bottom of the rect).
func _fog_layer_2d() -> G:
	var g := G.new("Fog Layer 2D", "canvas_item")
	var col := g.param("color", "fog_color", "vec4(0.92, 0.93, 0.96, 1.0)", "Fog Color")
	var density := g.param("float", "density", "0.85", "Density")
	var speed := g.param("vec2", "speed", "vec2(0.015, 0.0)", "Speed")
	var scale := g.param("float", "noise_scale", "3.0", "Noise Scale")
	var height := g.param("float", "fade_height", "0.75", "Fade Height")
	var uv := g.n("input/uv", 1)
	var t := g.n("input/time", 1)
	var pan := g.n("uv/panner", 2)
	g.e(uv, "uv", pan, "uv")
	g.e(speed, "value", pan, "speed")
	g.e(t, "time", pan, "time")
	var fbm := g.n("noise/fbm", 3)
	g.e(pan, "result", fbm, "uv")
	g.e(scale, "value", fbm, "scale")
	var wisps := g.n("float/smoothstep", 4, {"edge0": "0.35", "edge1": "0.75"}, "Wisps")
	g.e(fbm, "result", wisps, "x")
	var split := g.n("swizzle/split_vec2", 2, {}, "UV.y")
	g.e(uv, "uv", split, "v")
	var fade := g.n("float/smoothstep", 4, {"edge0": "0.0"}, "Vertical Fade")
	g.e(height, "value", fade, "edge1")
	g.e(split, "y", fade, "x")
	var a1 := g.n("math/multiply", 5)
	g.e(wisps, "result", a1, "a")
	g.e(fade, "result", a1, "b")
	var a2 := g.n("math/multiply", 5)
	g.e(a1, "result", a2, "a")
	g.e(density, "value", a2, "b")
	var rgb := g.n("color/color_to_vec3", 5)
	g.e(col, "value", rgb, "color")
	var rgba := g.n("swizzle/vec3_append_w", 6)
	g.e(rgb, "rgb", rgba, "v")
	g.e(a2, "result", rgba, "w")
	var out := g.n("output/canvas_item", 7)
	g.e(rgba, "result", out, "color")
	return g


# ---------------------------------------------------------------------------
# Demo scenes
# ---------------------------------------------------------------------------

func _mat(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("%s/%s.generated.gdshader" % [SHADER_DIR, name])
	return m


func _own(node: Node, owner: Node) -> void:
	node.owner = owner
	for c in node.get_children():
		_own(c, owner)


func _save_scene(root_node: Node, path: String) -> void:
	for c in root_node.get_children():
		_own(c, root_node)
	var packed := PackedScene.new()
	packed.pack(root_node)
	ResourceSaver.save(packed, path)
	root_node.free()
	print("  scene -> %s" % path)


func _toon(color: Color, outline: ShaderMaterial) -> ShaderMaterial:
	var m := _mat("toon_watercolor_3d")
	m.set_shader_parameter("base_color", color)
	m.next_pass = outline
	return m


func _build_scene_3d() -> Node:
	# Shaders must be loadable from disk for the scene to reference them.
	for k in _shaders:
		ResourceLoader.load("%s/%s.generated.gdshader" % [SHADER_DIR, k], "", ResourceLoader.CACHE_MODE_REPLACE)
	var root_node := Node3D.new()
	root_node.name = "Watercolor3D"

	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.95, 0.93, 0.88)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.58, 0.7)
	e.ambient_light_energy = 0.35
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.0
	e.volumetric_fog_albedo = Color(1, 1, 1)
	e.volumetric_fog_ambient_inject = 1.0
	env.environment = e
	root_node.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	root_node.add_child(sun)

	var outline := _mat("inverted_hull_outline_3d")
	var palette := [Color(0.86, 0.47, 0.36), Color(0.38, 0.6, 0.82), Color(0.55, 0.74, 0.42),
		Color(0.93, 0.76, 0.38), Color(0.72, 0.5, 0.78)]
	var meshes := [SphereMesh.new(), TorusMesh.new(), BoxMesh.new(), CylinderMesh.new(), PrismMesh.new()]
	for i in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "Prop%d" % i
		mi.mesh = meshes[i]
		mi.material_override = _toon(palette[i], outline)
		mi.position = Vector3(-3.2 + i * 1.6, 0.6, -0.3 * (i % 2))
		mi.rotation_degrees = Vector3(0, 25 * i, 0 if i != 1 else 70)
		root_node.add_child(mi)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(14, 8)
	ground.mesh = plane
	ground.material_override = _toon(Color(0.78, 0.74, 0.6), null)
	root_node.add_child(ground)

	var fog := FogVolume.new()
	fog.name = "FogVolume"
	fog.size = Vector3(16, 1.6, 5)
	fog.position = Vector3(0, 0.4, -3.0)
	fog.material = _mat("fog_volume_3d")
	root_node.add_child(fog)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 3.2, 6.2)
	cam.rotation_degrees = Vector3(-24, 0, 0)
	cam.fov = 50
	root_node.add_child(cam)

	var post := MeshInstance3D.new()
	post.name = "LineArtWatercolorPost"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	post.mesh = quad
	post.extra_cull_margin = 16384.0
	post.material_override = _mat("lineart_watercolor_post_3d")
	cam.add_child(post)
	return root_node


func _build_scene_2d() -> Node:
	var root_node := Node2D.new()
	root_node.name = "Watercolor2D"

	var bg := Polygon2D.new()
	bg.name = "Sky"
	bg.polygon = PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)])
	bg.color = Color(0.83, 0.88, 0.92)
	root_node.add_child(bg)

	var mountains := Polygon2D.new()
	mountains.name = "Mountains"
	mountains.polygon = PackedVector2Array([Vector2(0, 470), Vector2(180, 250), Vector2(330, 380),
		Vector2(520, 190), Vector2(720, 400), Vector2(900, 230), Vector2(1100, 360), Vector2(1280, 280),
		Vector2(1280, 720), Vector2(0, 720)])
	mountains.color = Color(0.48, 0.55, 0.68)
	root_node.add_child(mountains)

	var fog_far := ColorRect.new()
	fog_far.name = "FogFar"
	fog_far.position = Vector2(0, 260)
	fog_far.size = Vector2(1280, 260)
	fog_far.material = _mat("fog_layer_2d")
	root_node.add_child(fog_far)

	var hills := Polygon2D.new()
	hills.name = "Hills"
	hills.polygon = PackedVector2Array([Vector2(0, 560), Vector2(240, 470), Vector2(520, 540),
		Vector2(800, 450), Vector2(1080, 520), Vector2(1280, 470), Vector2(1280, 720), Vector2(0, 720)])
	hills.color = Color(0.36, 0.52, 0.34)
	hills.material = _mat("toon_light_2d")
	root_node.add_child(hills)

	var ground := Polygon2D.new()
	ground.name = "Ground"
	ground.polygon = PackedVector2Array([Vector2(0, 640), Vector2(1280, 640), Vector2(1280, 720), Vector2(0, 720)])
	ground.color = Color(0.55, 0.42, 0.3)
	ground.material = _mat("toon_light_2d")
	root_node.add_child(ground)

	var icon := _disc_texture(Color(0.95, 0.62, 0.35), Color(0.8, 0.35, 0.3))
	var hero := Sprite2D.new()
	hero.name = "OutlinedSprite"
	hero.texture = icon
	hero.position = Vector2(420, 560)
	hero.material = _mat("sprite_outline_2d")
	root_node.add_child(hero)

	var lit := Sprite2D.new()
	lit.name = "ToonLitSprite"
	lit.texture = icon
	lit.position = Vector2(820, 560)
	lit.material = _mat("toon_light_2d")
	root_node.add_child(lit)

	var torch := PointLight2D.new()
	torch.name = "Torch"
	torch.position = Vector2(770, 520)
	torch.color = Color(1.0, 0.72, 0.4)
	torch.energy = 1.2
	torch.texture = _radial_light_texture()
	torch.texture_scale = 1.4
	root_node.add_child(torch)

	var fog_near := ColorRect.new()
	fog_near.name = "FogNear"
	fog_near.position = Vector2(0, 520)
	fog_near.size = Vector2(1280, 200)
	var fm := _mat("fog_layer_2d")
	fm.set_shader_parameter("density", 0.55)
	fm.set_shader_parameter("noise_scale", 2.0)
	fm.set_shader_parameter("speed", Vector2(-0.025, 0.0))
	fog_near.material = fm
	root_node.add_child(fog_near)

	var layer := CanvasLayer.new()
	layer.name = "PostProcess"
	root_node.add_child(layer)
	var post := ColorRect.new()
	post.name = "WatercolorPost"
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.material = _mat("watercolor_post_2d")
	layer.add_child(post)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.position = Vector2(640, 360)
	root_node.add_child(cam)
	return root_node


## Opaque disc with transparent padding: a stand-in sprite that needs no image file.
func _disc_texture(inner: Color, outer: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.78, 0.8, 1.0])
	grad.colors = PackedColorArray([inner, outer, Color(outer, 0.0), Color(outer, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


func _radial_light_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex
