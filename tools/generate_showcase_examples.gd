## Generates the general-purpose showcase graphs (retro, terrain, water, dissolve,
## wind, hologram, interactive fog, 2D reflection) and the two interactive demo scenes.
##
##   godot --headless --editor --path . --script tools/generate_showcase_examples.gd
##
## Outputs:
##   demo/showcase/graphs/*.gshadergraph            editable sources
##   demo/showcase/shaders/*.generated.gdshader     compiled shaders used by the scenes
##   demo/showcase/showcase_3d.tscn, showcase_2d.tscn
##
## The scenes only hold nodes and materials; meshes (island, grass) are built at
## runtime by demo/showcase/scripts/*.gd so the .tscn files stay small.
extends SceneTree

const Stylized := preload("res://tools/generate_stylized_examples.gd")
const G := Stylized.G

const ROOT := "res://demo/showcase"
const GRAPH_DIR := ROOT + "/graphs"
const SHADER_DIR := ROOT + "/shaders"
const STYLIZED_SHADERS := "res://demo/stylized/shaders"

var _registry: NodeRegistry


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
		["gameboy_screen", _gameboy_screen()],
		["beach_terrain_3d", _beach_terrain_3d()],
		["depth_water_3d", _depth_water_3d()],
		["dissolve_3d", _dissolve_3d()],
		["wind_grass_3d", _wind_grass_3d()],
		["hologram_shield_3d", _hologram_shield_3d()],
		["fog_interactive_3d", _fog_interactive_3d()],
		["water_reflection_2d", _water_reflection_2d()],
		["dissolve_sprite_2d", _dissolve_sprite_2d()],
		["lava_ramp_3d", _lava_ramp_3d()],
	]:
		ok = _write(entry[0], entry[1]) and ok
	if not ok:
		push_error("Showcase examples: at least one graph failed to compile.")
		quit(1)
		return

	for f in DirAccess.get_files_at(SHADER_DIR):
		if f.ends_with(".gdshader"):
			ResourceLoader.load("%s/%s" % [SHADER_DIR, f], "", ResourceLoader.CACHE_MODE_REPLACE)
	_save_scene(_build_scene_3d(), ROOT + "/showcase_3d.tscn")
	_save_scene(_build_scene_2d(), ROOT + "/showcase_2d.tscn")
	print("Showcase examples generated.")
	quit(0)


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
	print("  %s -> %s" % [graph_path, shader_path])
	return true


## Float parameter with an explicit slider range.
func _range(g: G, name: String, default_value: String, lo: float, hi: float, title: String) -> String:
	var id := g.param("float", name, default_value, title)
	var inst := g.doc.get_node(id)
	inst.set_property("param_min", str(lo))
	inst.set_property("param_max", str(hi))
	inst.set_property("param_step", "0.001" if hi - lo <= 2.0 else "0.01")
	return id


# ---------------------------------------------------------------------------
# Retro
# ---------------------------------------------------------------------------

## Full-screen Game Boy look: low-res pixel grid, 4x4 Bayer dither, 4-colour
## palette and a faint LCD grid. Works over 2D and over a 3D camera (CanvasLayer).
func _gameboy_screen() -> G:
	var g := G.new("Game Boy Screen", "fullscreen")
	var w := _range(g, "pixel_width", "160.0", 16.0, 640.0, "Pixels X")
	var h := _range(g, "pixel_height", "144.0", 16.0, 480.0, "Pixels Y")
	var lod := _range(g, "softness_lod", "2.0", 0.0, 6.0, "Downsample Blur (LOD)")
	var bright := _range(g, "brightness", "1.0", 0.0, 2.0, "Brightness")
	var contrast := _range(g, "contrast", "1.6", 0.0, 4.0, "Contrast")
	var spread := _range(g, "dither_spread", "0.25", 0.0, 1.0, "Dither")
	var grid := _range(g, "grid_strength", "0.2", 0.0, 1.0, "LCD Grid")
	var c0 := g.param("color", "darkest", "vec4(0.03, 0.09, 0.13, 1.0)", "Darkest")
	var c1 := g.param("color", "dark", "vec4(0.2, 0.41, 0.34, 1.0)", "Dark")
	var c2 := g.param("color", "light", "vec4(0.53, 0.75, 0.44, 1.0)", "Light")
	var c3 := g.param("color", "lightest", "vec4(0.88, 0.97, 0.82, 1.0)", "Lightest")

	var suv := g.n("input/screen_uv", 1)
	var scr := g.n("sampler/screen", 1)
	var px := g.n("uv/pixelate", 2)
	g.e(suv, "uv", px, "uv")
	g.e(w, "value", px, "width")
	g.e(h, "value", px, "height")
	var smp := g.n("texture/sample_lod", 3)
	g.e(scr, "tex", smp, "tex")
	g.e(px, "uv_out", smp, "uv")
	g.e(lod, "value", smp, "lod")
	var con := g.n("image/simple_contrast", 4)
	g.e(smp, "rgb", con, "color")
	g.e(contrast, "value", con, "contrast")
	var luma := g.n("image/grayscale", 4, {}, "Luminance")
	g.e(con, "result", luma, "color")
	var lb := g.n("math/multiply", 4, {}, "× Brightness")
	g.e(luma, "result", lb, "a")
	g.e(bright, "value", lb, "b")
	var dith := g.n("effects/bayer_dither", 5)
	g.e(px, "pixel", dith, "pixel")
	g.e(lb, "result", dith, "value")
	g.e(spread, "value", dith, "spread")
	var pal := g.n("image/palette_4", 6)
	g.e(dith, "result", pal, "value")
	g.e(c0, "value", pal, "c0")
	g.e(c1, "value", pal, "c1")
	g.e(c2, "value", pal, "c2")
	g.e(c3, "value", pal, "c3")
	var gm := g.n("effects/pixel_grid", 3, {"width": "0.12"})
	g.e(px, "cell", gm, "cell")
	var gs := g.n("math/multiply", 5, {}, "Grid × Strength")
	g.e(gm, "mask", gs, "a")
	g.e(grid, "value", gs, "b")
	var inv := g.n("math/one_minus", 6, {}, "Grid Shade")
	g.e(gs, "result", inv, "x")
	var fin := g.n("vector/scale", 7, {}, "Palette × Grid")
	g.e(pal, "rgb", fin, "v")
	g.e(inv, "result", fin, "s")
	var out := g.n("output/fullscreen", 8)
	g.e(fin, "result", out, "color")
	return g


# ---------------------------------------------------------------------------
# 3D
# ---------------------------------------------------------------------------

## Height-based material blend: wet sand at the waterline, dry sand, grass, rock on
## the peaks. The borders are broken up with world-space noise.
func _beach_terrain_3d() -> G:
	var g := G.new("Beach Height Blend 3D", "spatial")
	var wet := g.param("color", "wet_sand", "vec4(0.62, 0.52, 0.38, 1.0)", "Wet Sand")
	var sand := g.param("color", "sand", "vec4(0.93, 0.84, 0.62, 1.0)", "Sand")
	var grass := g.param("color", "grass", "vec4(0.36, 0.58, 0.28, 1.0)", "Grass")
	var rock := g.param("color", "rock", "vec4(0.55, 0.53, 0.52, 1.0)", "Rock")
	var water := _range(g, "water_level", "0.0", -5.0, 5.0, "Water Level")
	var wet_w := _range(g, "wet_width", "0.35", 0.0, 2.0, "Wet Band")
	var sand_top := _range(g, "sand_top", "1.1", -2.0, 10.0, "Sand → Grass Height")
	var rock_h := _range(g, "rock_height", "4.6", 0.0, 20.0, "Grass → Rock Height")
	var blend := _range(g, "blend", "0.2", 0.0, 2.0, "Blend")
	var edge_noise := _range(g, "edge_noise", "0.8", 0.0, 4.0, "Border Noise")
	var nscale := _range(g, "noise_scale", "0.6", 0.0, 4.0, "Noise Scale")

	var wp := g.n("input/world_position", 1)
	var split := g.n("swizzle/split_vec3", 2, {}, "World XYZ")
	g.e(wp, "pos", split, "v")
	var xz := g.n("swizzle/append_vec2", 2, {}, "World XZ")
	g.e(split, "x", xz, "x")
	g.e(split, "z", xz, "y")
	var nz := g.n("noise/fbm", 3, {"octaves": "4.0"})
	g.e(xz, "result", nz, "uv")
	g.e(nscale, "value", nz, "scale")
	var nc := g.n("math/subtract", 3, {"b": "0.5"}, "Noise - 0.5")
	g.e(nz, "result", nc, "a")
	var nw := g.n("math/multiply", 3, {}, "× Border Noise")
	g.e(nc, "result", nw, "a")
	g.e(edge_noise, "value", nw, "b")
	var hh := g.n("math/add", 4, {}, "Height + Noise")
	g.e(split, "y", hh, "a")
	g.e(nw, "result", hh, "b")

	var s0 := g.n("math/subtract", 4, {}, "Sand Top - Blend")
	g.e(sand_top, "value", s0, "a")
	g.e(blend, "value", s0, "b")
	var s1 := g.n("math/add", 4, {}, "Sand Top + Blend")
	g.e(sand_top, "value", s1, "a")
	g.e(blend, "value", s1, "b")
	var t_grass := g.n("float/smoothstep", 5, {}, "Grass Mask")
	g.e(s0, "result", t_grass, "edge0")
	g.e(s1, "result", t_grass, "edge1")
	g.e(hh, "result", t_grass, "x")
	var r0 := g.n("math/subtract", 4, {}, "Rock - Blend")
	g.e(rock_h, "value", r0, "a")
	g.e(blend, "value", r0, "b")
	var r1 := g.n("math/add", 4, {}, "Rock + Blend")
	g.e(rock_h, "value", r1, "a")
	g.e(blend, "value", r1, "b")
	var t_rock := g.n("float/smoothstep", 5, {}, "Rock Mask")
	g.e(r0, "result", t_rock, "edge0")
	g.e(r1, "result", t_rock, "edge1")
	g.e(hh, "result", t_rock, "x")
	var w1 := g.n("math/add", 4, {}, "Water + Wet Band")
	g.e(water, "value", w1, "a")
	g.e(wet_w, "value", w1, "b")
	var t_dry := g.n("float/smoothstep", 5, {}, "Dry Mask")
	g.e(water, "value", t_dry, "edge0")
	g.e(w1, "result", t_dry, "edge1")
	g.e(hh, "result", t_dry, "x")

	var m1 := g.n("color/mix", 6, {}, "Sand → Grass")
	g.e(sand, "value", m1, "a")
	g.e(grass, "value", m1, "b")
	g.e(t_grass, "result", m1, "t")
	var m2 := g.n("color/mix", 6, {}, "→ Rock")
	g.e(m1, "result", m2, "a")
	g.e(rock, "value", m2, "b")
	g.e(t_rock, "result", m2, "t")
	var m3 := g.n("color/mix", 6, {}, "Wet → Dry")
	g.e(wet, "value", m3, "a")
	g.e(m2, "result", m3, "b")
	g.e(t_dry, "result", m3, "t")

	var grain := g.n("stylize/paper_grain", 5, {"scale": "2.5"}, "Ground Grain")
	g.e(xz, "result", grain, "uv")
	var gv := g.n("math/scale_and_offset", 6, {"scale": "0.3", "offset": "0.85"}, "Grain Variation")
	g.e(grain, "grain", gv, "x")
	var detail := g.n("color/scale", 7, {}, "Albedo × Grain")
	g.e(m3, "result", detail, "v")
	g.e(gv, "result", detail, "s")
	var rgb := g.n("color/color_to_vec3", 7)
	g.e(detail, "result", rgb, "color")
	var rough := g.n("float/lerp", 7, {"a": "0.35", "b": "0.95"}, "Wet = Glossy")
	g.e(t_dry, "result", rough, "t")
	var out := g.n("output/spatial", 8)
	g.e(rgb, "rgb", out, "albedo")
	g.e(rough, "result", out, "roughness")
	return g


## Transparent water coloured by the depth of what is under it (scene depth minus
## surface depth), with noisy shore foam and vertex waves.
func _depth_water_3d() -> G:
	var g := G.new("Depth Water 3D", "spatial")
	var shallow := g.param("color", "shallow_color", "vec4(0.36, 0.86, 0.8, 1.0)", "Shallow")
	var deep := g.param("color", "deep_color", "vec4(0.04, 0.22, 0.42, 1.0)", "Deep")
	var foam_col := g.param("color", "foam_color", "vec4(1.0, 1.0, 1.0, 1.0)", "Foam")
	var depth_range := _range(g, "depth_range", "2.5", 0.01, 20.0, "Depth Range")
	var foam_dist := _range(g, "foam_distance", "0.7", 0.01, 4.0, "Foam Distance")
	var foam_scale := _range(g, "foam_noise_scale", "2.5", 0.0, 10.0, "Foam Noise Scale")
	var clarity := _range(g, "shallow_alpha", "0.45", 0.0, 1.0, "Shallow Opacity")
	var wave_h := _range(g, "wave_height", "0.06", 0.0, 1.0, "Wave Height")
	var wave_s := _range(g, "wave_speed", "1.2", 0.0, 5.0, "Wave Speed")
	var wave_f := _range(g, "wave_scale", "0.6", 0.0, 4.0, "Wave Frequency")

	# vertex: two crossing sine waves
	var vwp := g.n("input/world_position", 1, {}, "World Position (vertex)")
	var vs := g.n("swizzle/split_vec3", 2, {}, "World XYZ")
	g.e(vwp, "pos", vs, "v")
	var vt := g.n("input/time", 1, {}, "Time (vertex)")
	var tm := g.n("math/multiply", 2, {}, "Time × Speed")
	g.e(vt, "time", tm, "a")
	g.e(wave_s, "value", tm, "b")
	var ax := g.n("math/multiply", 3, {}, "X × Freq")
	g.e(vs, "x", ax, "a")
	g.e(wave_f, "value", ax, "b")
	var az := g.n("math/multiply", 3, {}, "Z × Freq")
	g.e(vs, "z", az, "a")
	g.e(wave_f, "value", az, "b")
	var p1 := g.n("math/add", 4)
	g.e(ax, "result", p1, "a")
	g.e(tm, "result", p1, "b")
	var p2 := g.n("math/subtract", 4)
	g.e(az, "result", p2, "a")
	g.e(tm, "result", p2, "b")
	var s1 := g.n("trig/sin", 5)
	g.e(p1, "result", s1, "x")
	var s2 := g.n("trig/sin", 5)
	g.e(p2, "result", s2, "x")
	var ss := g.n("math/add", 5, {}, "Wave Sum")
	g.e(s1, "result", ss, "a")
	g.e(s2, "result", ss, "b")
	var amp := g.n("math/multiply", 6, {}, "× Height")
	g.e(ss, "result", amp, "a")
	g.e(wave_h, "value", amp, "b")
	var off := g.n("swizzle/append_vec3", 6, {}, "Up Offset")
	g.e(amp, "result", off, "y")
	var vo := g.n("output/vertex_offset", 7)
	g.e(off, "result", vo, "offset")

	# fragment: depth colour + shore foam
	var df := g.n("camera/depth_fade", 2, {}, "Water Depth")
	g.e(depth_range, "value", df, "length")
	var col := g.n("color/mix", 3, {}, "Shallow → Deep")
	g.e(shallow, "value", col, "a")
	g.e(deep, "value", col, "b")
	g.e(df, "result", col, "t")
	var ff := g.n("camera/depth_fade", 2, {}, "Shore Distance")
	g.e(foam_dist, "value", ff, "length")
	var near := g.n("math/one_minus", 3, {}, "Near Shore")
	g.e(ff, "result", near, "x")
	var fwp := g.n("input/world_position", 1, {}, "World Position (fragment)")
	var fs := g.n("swizzle/split_vec3", 2, {}, "World XYZ")
	g.e(fwp, "pos", fs, "v")
	var fxz := g.n("swizzle/append_vec2", 3, {}, "World XZ")
	g.e(fs, "x", fxz, "x")
	g.e(fs, "z", fxz, "y")
	var ft := g.n("input/time", 1, {}, "Time (fragment)")
	var pan := g.n("uv/panner", 4, {"speed": "vec2(0.06, 0.04)"}, "Drift")
	g.e(fxz, "result", pan, "uv")
	g.e(ft, "time", pan, "time")
	var fn := g.n("noise/gradient", 5)
	g.e(pan, "result", fn, "uv")
	g.e(foam_scale, "value", fn, "scale")
	var fn01 := g.n("math/scale_and_offset", 5, {"scale": "0.6", "offset": "0.5"}, "Noise 0..1")
	g.e(fn, "result", fn01, "x")
	var foam := g.n("float/step", 6, {}, "Foam Mask")
	g.e(fn01, "result", foam, "edge")
	g.e(near, "result", foam, "x")
	var wc := g.n("color/mix", 6, {}, "Water + Foam")
	g.e(col, "result", wc, "a")
	g.e(foam_col, "value", wc, "b")
	g.e(foam, "result", wc, "t")
	var rgb := g.n("color/color_to_vec3", 7)
	g.e(wc, "result", rgb, "color")
	var a := g.n("float/lerp", 6, {"b": "0.95"}, "Opacity by Depth")
	g.e(clarity, "value", a, "a")
	g.e(df, "result", a, "t")
	var am := g.n("math/max", 7, {}, "Foam Is Opaque")
	g.e(a, "result", am, "a")
	g.e(foam, "result", am, "b")
	var out := g.n("output/spatial", 8, {"roughness": "0.06", "metallic": "0.0"})
	g.e(rgb, "rgb", out, "albedo")
	g.e(am, "result", out, "alpha")
	return g


## Noise dissolve with a glowing burn edge. Uses alpha scissor, so the object stays
## opaque (shadows, depth) while it disappears.
func _dissolve_3d() -> G:
	var g := G.new("Dissolve 3D", "spatial")
	var base := g.param("color", "base_color", "vec4(0.86, 0.47, 0.36, 1.0)", "Base Color")
	var edge_col := g.param("color", "edge_color", "vec4(1.0, 0.55, 0.15, 1.0)", "Edge Color")
	var threshold := _range(g, "threshold", "0.0", 0.0, 1.0, "Dissolve")
	var edge_w := _range(g, "edge_width", "0.08", 0.0, 0.5, "Edge Width")
	var glow := _range(g, "glow", "6.0", 0.0, 20.0, "Edge Glow")
	var nscale := _range(g, "noise_scale", "2.2", 0.0, 10.0, "Noise Scale")

	var lp := g.n("surface/vertex_position_local", 1)
	var n := g.n("noise/fbm_3d", 2)
	g.e(lp, "pos", n, "pos")
	g.e(nscale, "value", n, "scale")
	# Remap so 0 = fully visible and 1 = fully gone for the typical FBM range.
	var thr := g.n("float/remap", 2, {"out_min": "0.15", "out_max": "0.9"}, "Threshold → Noise Range")
	g.e(threshold, "value", thr, "x")
	var diff := g.n("math/subtract", 3, {}, "Noise - Threshold")
	g.e(n, "result", diff, "a")
	g.e(thr, "result", diff, "b")
	var band := g.n("float/smoothstep", 4, {"edge0": "0.0"}, "Edge Band")
	g.e(edge_w, "value", band, "edge1")
	g.e(diff, "result", band, "x")
	var burn := g.n("math/one_minus", 5, {}, "Burn")
	g.e(band, "result", burn, "x")
	var bg := g.n("math/multiply", 5, {}, "× Glow")
	g.e(burn, "result", bg, "a")
	g.e(glow, "value", bg, "b")
	var emi := g.n("color/scale", 6, {}, "Edge Emission")
	g.e(edge_col, "value", emi, "v")
	g.e(bg, "result", emi, "s")
	var emi3 := g.n("color/color_to_vec3", 7)
	g.e(emi, "result", emi3, "color")
	var alpha := g.n("math/add", 4, {"b": "0.5"}, "Alpha (cut at 0.5)")
	g.e(diff, "result", alpha, "a")
	var alb := g.n("color/color_to_vec3", 7)
	g.e(base, "value", alb, "color")
	var out := g.n("output/spatial", 8, {"roughness": "0.7", "alpha_scissor": "0.5"})
	g.e(alb, "rgb", out, "albedo")
	g.e(emi3, "rgb", out, "emission")
	g.e(alpha, "result", out, "alpha")
	return g


## Grass blades swaying in the wind and bending away from `player_position`.
## The offset is applied in object space, so keep instances unrotated (crossed
## quads look the same from every side).
func _wind_grass_3d() -> G:
	var g := G.new("Wind Grass 3D", "spatial")
	g.doc.set_render_modes(["cull_disabled"])
	var root := g.param("color", "root_color", "vec4(0.27, 0.47, 0.2, 1.0)", "Root Color")
	var tip := g.param("color", "tip_color", "vec4(0.6, 0.8, 0.38, 1.0)", "Tip Color")
	var strength := _range(g, "wind_strength", "0.18", 0.0, 1.0, "Wind Strength")
	var speed := _range(g, "wind_speed", "1.8", 0.0, 6.0, "Wind Speed")
	var wscale := _range(g, "wind_scale", "0.35", 0.0, 2.0, "Gust Size")
	var bh := _range(g, "blade_height", "0.6", 0.05, 3.0, "Blade Height")
	var player := g.param("vec3", "player_position", "vec3(0.0, -1000.0, 0.0)", "Player Position")
	var radius := _range(g, "push_radius", "1.2", 0.0, 5.0, "Push Radius")
	var push_s := _range(g, "push_strength", "0.7", 0.0, 2.0, "Push Strength")

	var lp := g.n("surface/vertex_position_local", 1)
	var hf := g.n("math/divide", 2, {}, "Height / Blade")
	g.e(lp, "y", hf, "a")
	g.e(bh, "value", hf, "b")
	var hs := g.n("float/saturate", 2)
	g.e(hf, "result", hs, "x")
	var bend_w := g.n("math/multiply", 3, {}, "Bend Weight (h²)")
	g.e(hs, "result", bend_w, "a")
	g.e(hs, "result", bend_w, "b")

	var wp := g.n("input/world_position", 1)
	var ws := g.n("swizzle/split_vec3", 2, {}, "World XYZ")
	g.e(wp, "pos", ws, "v")
	var t := g.n("input/time", 1)
	var tm := g.n("math/multiply", 2, {}, "Time × Speed")
	g.e(t, "time", tm, "a")
	g.e(speed, "value", tm, "b")
	var px := g.n("math/add", 3, {}, "X + Z")
	g.e(ws, "x", px, "a")
	g.e(ws, "z", px, "b")
	var ph := g.n("math/multiply", 3, {}, "× Gust Size")
	g.e(px, "result", ph, "a")
	g.e(wscale, "value", ph, "b")
	var arg := g.n("math/add", 4)
	g.e(ph, "result", arg, "a")
	g.e(tm, "result", arg, "b")
	var s := g.n("trig/sin", 4)
	g.e(arg, "result", s, "x")
	var sw := g.n("math/multiply", 5, {}, "Sway")
	g.e(s, "result", sw, "a")
	g.e(strength, "value", sw, "b")
	var swz := g.n("math/multiply", 5, {"b": "0.5"}, "Sway Z")
	g.e(sw, "result", swz, "a")
	var wind := g.n("swizzle/append_vec3", 6, {}, "Wind Offset")
	g.e(sw, "result", wind, "x")
	g.e(swz, "result", wind, "z")

	var away := g.n("vector/subtract", 3, {}, "Blade - Player")
	g.e(wp, "pos", away, "a")
	g.e(player, "value", away, "b")
	var as3 := g.n("swizzle/split_vec3", 3)
	g.e(away, "result", as3, "v")
	var flat := g.n("swizzle/append_vec3", 4, {}, "Flatten (XZ)")
	g.e(as3, "x", flat, "x")
	g.e(as3, "z", flat, "z")
	var dist := g.n("vector/length", 5)
	g.e(flat, "result", dist, "v")
	var fall := g.n("float/smoothstep", 5, {"edge0": "0.0"}, "Distance Falloff")
	g.e(radius, "value", fall, "edge1")
	g.e(dist, "result", fall, "x")
	var nearw := g.n("math/one_minus", 6, {}, "Near Player")
	g.e(fall, "result", nearw, "x")
	var pw := g.n("math/multiply", 6, {}, "× Push Strength")
	g.e(nearw, "result", pw, "a")
	g.e(push_s, "value", pw, "b")
	var dir := g.n("vector/normalize", 6)
	g.e(flat, "result", dir, "v")
	var push := g.n("vector/scale", 7, {}, "Push")
	g.e(dir, "result", push, "v")
	g.e(pw, "result", push, "s")
	var tot := g.n("vector/add", 7, {}, "Wind + Push")
	g.e(wind, "result", tot, "a")
	g.e(push, "result", tot, "b")
	var bend := g.n("vector/scale", 8, {}, "× Bend Weight")
	g.e(tot, "result", bend, "v")
	g.e(bend_w, "result", bend, "s")
	var vo := g.n("output/vertex_offset", 9)
	g.e(bend, "result", vo, "offset")

	# fragment: root → tip gradient (blade UV.y is 0 at the tip, 1 at the root)
	var uv := g.n("input/uv", 6)
	var uvs := g.n("swizzle/split_vec2", 7)
	g.e(uv, "uv", uvs, "v")
	var up := g.n("math/one_minus", 7, {}, "Tip Factor")
	g.e(uvs, "y", up, "x")
	var col := g.n("color/mix", 8, {}, "Root → Tip")
	g.e(root, "value", col, "a")
	g.e(tip, "value", col, "b")
	g.e(up, "result", col, "t")
	var rgb := g.n("color/color_to_vec3", 8)
	g.e(col, "result", rgb, "color")
	var out := g.n("output/spatial", 9, {"roughness": "0.9"})
	g.e(rgb, "rgb", out, "albedo")
	return g


## Additive hologram/shield: fresnel rim plus scrolling scan lines.
func _hologram_shield_3d() -> G:
	var g := G.new("Hologram Shield 3D", "spatial")
	g.doc.set_render_modes(["unshaded", "blend_add", "cull_disabled", "depth_draw_never", "shadows_disabled"])
	var col := g.param("color", "shield_color", "vec4(0.3, 0.8, 1.0, 1.0)", "Color")
	var rim := _range(g, "rim_power", "2.5", 0.1, 8.0, "Rim Power")
	var intensity := _range(g, "intensity", "1.4", 0.0, 5.0, "Intensity")
	var density := _range(g, "line_density", "14.0", 0.0, 60.0, "Scan Line Density")
	var speed := _range(g, "scroll_speed", "0.8", -5.0, 5.0, "Scroll Speed")

	var nrm := g.n("input/vertex_normal", 1)
	var view := g.n("input/view_direction", 1)
	var fres := g.n("effects/fresnel", 2)
	g.e(nrm, "normal", fres, "normal")
	g.e(view, "dir", fres, "view")
	g.e(rim, "value", fres, "power")
	var wp := g.n("input/world_position", 1)
	var ws := g.n("swizzle/split_vec3", 2)
	g.e(wp, "pos", ws, "v")
	var t := g.n("input/time", 1)
	var tm := g.n("math/multiply", 2, {}, "Time × Speed")
	g.e(t, "time", tm, "a")
	g.e(speed, "value", tm, "b")
	var yd := g.n("math/multiply", 3, {}, "Y × Density")
	g.e(ws, "y", yd, "a")
	g.e(density, "value", yd, "b")
	var sc := g.n("math/subtract", 3)
	g.e(yd, "result", sc, "a")
	g.e(tm, "result", sc, "b")
	var fr := g.n("math/fract", 4)
	g.e(sc, "result", fr, "x")
	var line := g.n("float/smoothstep", 4, {"edge0": "0.75", "edge1": "1.0"}, "Scan Line")
	g.e(fr, "result", line, "x")
	var lw := g.n("math/multiply", 5, {"b": "0.35"}, "Line Weight")
	g.e(line, "result", lw, "a")
	var glow := g.n("math/add", 5, {"b": "0.05"}, "Rim + Lines")
	g.e(fres, "result", glow, "a")
	var glow2 := g.n("math/add", 6)
	g.e(glow, "result", glow2, "a")
	g.e(lw, "result", glow2, "b")
	var gi := g.n("math/multiply", 6, {}, "× Intensity")
	g.e(glow2, "result", gi, "a")
	g.e(intensity, "value", gi, "b")
	var c := g.n("color/scale", 7)
	g.e(col, "value", c, "v")
	g.e(gi, "result", c, "s")
	var rgb := g.n("color/color_to_vec3", 8)
	g.e(c, "result", rgb, "color")
	var out := g.n("output/spatial", 9)
	g.e(rgb, "rgb", out, "albedo")
	return g


## FogVolume material: drifting 3D FBM wisps that part around `clear_center`
## (a script feeds the player's position every frame).
func _fog_interactive_3d() -> G:
	var g := G.new("Interactive Fog 3D", "fog")
	var col := g.param("color", "fog_color", "vec4(0.86, 0.89, 0.95, 1.0)", "Fog Color")
	var density := _range(g, "density", "1.4", 0.0, 10.0, "Density")
	var glow := _range(g, "glow", "0.25", 0.0, 2.0, "Glow")
	var nscale := _range(g, "noise_scale", "0.25", 0.0, 2.0, "Noise Scale")
	var fade := _range(g, "edge_fade", "2.0", 0.01, 10.0, "Edge Fade")
	var drift := g.param("vec3", "drift", "vec3(0.6, 0.05, 0.25)", "Drift")
	var center := g.param("vec3", "clear_center", "vec3(0.0, -1000.0, 0.0)", "Clear Center")
	var cr := _range(g, "clear_radius", "2.5", 0.0, 20.0, "Clear Radius")
	var cf := _range(g, "clear_falloff", "2.0", 0.01, 10.0, "Clear Falloff")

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
	g.e(nscale, "value", fbm, "scale")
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

	var dist := g.n("vector/distance", 3, {}, "Distance to Player")
	g.e(wp, "pos", dist, "a")
	g.e(center, "value", dist, "b")
	var c1 := g.n("math/add", 3, {}, "Radius + Falloff")
	g.e(cr, "value", c1, "a")
	g.e(cf, "value", c1, "b")
	var clear := g.n("float/smoothstep", 4, {}, "Cleared Hole")
	g.e(cr, "value", clear, "edge0")
	g.e(c1, "result", clear, "edge1")
	g.e(dist, "result", clear, "x")

	var d1 := g.n("math/multiply", 6)
	g.e(shape, "result", d1, "a")
	g.e(edge_c, "result", d1, "b")
	var d2 := g.n("math/multiply", 6)
	g.e(d1, "result", d2, "a")
	g.e(clear, "result", d2, "b")
	var d3 := g.n("math/multiply", 7)
	g.e(d2, "result", d3, "a")
	g.e(density, "value", d3, "b")
	var rgb := g.n("color/color_to_vec3", 6)
	g.e(col, "value", rgb, "color")
	var emit := g.n("vector/scale", 7, {}, "Self Light")
	g.e(rgb, "rgb", emit, "v")
	g.e(glow, "value", emit, "s")
	var out := g.n("output/fog", 8)
	g.e(d3, "result", out, "density")
	g.e(rgb, "rgb", out, "albedo")
	g.e(emit, "result", out, "emission")
	return g


# ---------------------------------------------------------------------------
# 2D
# ---------------------------------------------------------------------------

## Mirror of whatever is drawn above the rect, with ripples and a water tint.
## The mirror line is the rect's top edge, found from screen-space derivatives,
## so it follows the camera without any script.
func _water_reflection_2d() -> G:
	var g := G.new("Water Reflection 2D", "canvas_item")
	var water := g.param("color", "water_color", "vec4(0.16, 0.4, 0.58, 1.0)", "Water Color")
	var tint := _range(g, "tint", "0.4", 0.0, 1.0, "Tint")
	var amp := _range(g, "wave_amplitude", "0.0015", 0.0, 0.05, "Ripple Amount")
	var freq := _range(g, "wave_frequency", "160.0", 0.0, 400.0, "Ripple Frequency")
	var speed := _range(g, "wave_speed", "2.5", 0.0, 10.0, "Ripple Speed")

	var suv := g.n("input/screen_uv", 1)
	var ss := g.n("swizzle/split_vec2", 2, {}, "Screen UV")
	g.e(suv, "uv", ss, "v")
	var uv := g.n("input/uv", 1)
	var us := g.n("swizzle/split_vec2", 2, {}, "Rect UV")
	g.e(uv, "uv", us, "v")
	# screen-uv height of one rect-uv unit = ddy(SCREEN_UV.y) / ddy(UV.y)
	var dsy := g.n("math/ddy", 3, {}, "ddy Screen")
	g.e(ss, "y", dsy, "x")
	var duy := g.n("math/ddy", 3, {}, "ddy Rect")
	g.e(us, "y", duy, "x")
	var k := g.n("math/divide", 4, {}, "Rect Height (screen)")
	g.e(dsy, "result", k, "a")
	g.e(duy, "result", k, "b")
	var back := g.n("math/multiply", 4, {}, "Depth Below Edge")
	g.e(us, "y", back, "a")
	g.e(k, "result", back, "b")
	var back2 := g.n("math/multiply", 5, {"b": "2.0"}, "× 2")
	g.e(back, "result", back2, "a")
	var ry := g.n("math/subtract", 6, {}, "Mirrored Y")
	g.e(ss, "y", ry, "a")
	g.e(back2, "result", ry, "b")

	var t := g.n("input/time", 1)
	var ts := g.n("math/multiply", 3, {}, "Time × Speed")
	g.e(t, "time", ts, "a")
	g.e(speed, "value", ts, "b")
	var yf := g.n("math/multiply", 3, {}, "Y × Freq")
	g.e(ss, "y", yf, "a")
	g.e(freq, "value", yf, "b")
	var arg := g.n("math/add", 4)
	g.e(yf, "result", arg, "a")
	g.e(ts, "result", arg, "b")
	var s := g.n("trig/sin", 5)
	g.e(arg, "result", s, "x")
	var dx := g.n("math/multiply", 5, {}, "Ripple")
	g.e(s, "result", dx, "a")
	g.e(amp, "value", dx, "b")
	var rx := g.n("math/add", 6, {}, "Rippled X")
	g.e(ss, "x", rx, "a")
	g.e(dx, "result", rx, "b")
	var ruv := g.n("swizzle/append_vec2", 7, {}, "Reflection UV")
	g.e(rx, "result", ruv, "x")
	g.e(ry, "result", ruv, "y")

	var scr := g.n("sampler/screen", 6)
	var smp := g.n("texture/sample_2d", 8)
	g.e(scr, "tex", smp, "tex")
	g.e(ruv, "result", smp, "uv")
	var tt := g.n("float/lerp", 7, {"b": "1.0"}, "Tint Deepens")
	g.e(tint, "value", tt, "a")
	g.e(us, "y", tt, "t")
	var tt2 := g.n("math/multiply", 8, {"b": "0.85"}, "Keep Some Reflection")
	g.e(tt, "result", tt2, "a")
	var mixc := g.n("color/mix", 9, {}, "Reflection → Water")
	g.e(smp, "rgba", mixc, "a")
	g.e(water, "value", mixc, "b")
	g.e(tt2, "result", mixc, "t")
	var rgb := g.n("color/color_to_vec3", 10)
	g.e(mixc, "result", rgb, "color")
	var rgba := g.n("swizzle/vec3_append_w", 10)
	g.e(rgb, "rgb", rgba, "v")
	var out := g.n("output/canvas_item", 11)
	g.e(rgba, "result", out, "color")
	return g


## Sprite dissolve with a burning edge (alpha cut + edge colour).
func _dissolve_sprite_2d() -> G:
	var g := G.new("Dissolve Sprite 2D", "canvas_item")
	var edge_col := g.param("color", "edge_color", "vec4(1.0, 0.6, 0.2, 1.0)", "Edge Color")
	var threshold := _range(g, "threshold", "0.0", 0.0, 1.0, "Dissolve")
	var edge_w := _range(g, "edge_width", "0.08", 0.0, 0.5, "Edge Width")
	var nscale := _range(g, "noise_scale", "5.0", 0.0, 20.0, "Noise Scale")

	var tex := g.n("input/canvas_texture", 1)
	var uv := g.n("input/uv", 1)
	var n := g.n("noise/fbm", 2)
	g.e(uv, "uv", n, "uv")
	g.e(nscale, "value", n, "scale")
	var thr := g.n("float/remap", 2, {"out_min": "0.15", "out_max": "0.9"}, "Threshold → Noise Range")
	g.e(threshold, "value", thr, "x")
	var diff := g.n("math/subtract", 3, {}, "Noise - Threshold")
	g.e(n, "result", diff, "a")
	g.e(thr, "result", diff, "b")
	var vis := g.n("float/step", 4, {"edge": "0.0"}, "Visible")
	g.e(diff, "result", vis, "x")
	var band := g.n("float/smoothstep", 4, {"edge0": "0.0"}, "Edge Band")
	g.e(edge_w, "value", band, "edge1")
	g.e(diff, "result", band, "x")
	var burn := g.n("math/one_minus", 5, {}, "Burn")
	g.e(band, "result", burn, "x")
	var c := g.n("color/mix", 6, {}, "Sprite → Edge")
	g.e(tex, "rgba", c, "a")
	g.e(edge_col, "value", c, "b")
	g.e(burn, "result", c, "t")
	var rgb := g.n("color/color_to_vec3", 7)
	g.e(c, "result", rgb, "color")
	var a := g.n("math/multiply", 6, {}, "Alpha")
	g.e(tex, "a", a, "a")
	g.e(vis, "result", a, "b")
	var rgba := g.n("swizzle/vec3_append_w", 8)
	g.e(rgb, "rgb", rgba, "v")
	g.e(a, "result", rgba, "w")
	var out := g.n("output/canvas_item", 9)
	g.e(rgba, "result", out, "color")
	return g


# ---------------------------------------------------------------------------
# Color Ramp + Float Curve
# ---------------------------------------------------------------------------

## Flowing lava: FBM noise shaped by a Float Curve (dark crust, sharp hot veins)
## and coloured by a 4-stop Color Ramp. The same ramp drives emission, so the
## veins glow. Open it in the editor to drag the stops and curve points.
func _lava_ramp_3d() -> G:
	var g := G.new("Lava Ramp 3D", "spatial")
	var speed := _range(g, "flow_speed", "0.04", 0.0, 0.5, "Flow Speed")
	var nscale := _range(g, "noise_scale", "4.0", 0.5, 16.0, "Noise Scale")
	var glow := _range(g, "glow", "2.5", 0.0, 8.0, "Glow")

	var uv := g.n("input/uv", 1)
	var t := g.n("input/time", 1)
	var flow := g.n("uv/panner", 2, {"speed": "vec2(1.0, 0.35)"}, "Flow")
	g.e(uv, "uv", flow, "uv")
	var ts := g.n("math/multiply", 2, {}, "Time × Speed")
	g.e(t, "time", ts, "a")
	g.e(speed, "value", ts, "b")
	g.e(ts, "result", flow, "time")
	var n := g.n("noise/fbm", 3)
	g.e(flow, "result", n, "uv")
	g.e(nscale, "value", n, "scale")
	var shape := g.n("math/float_curve", 4, {
		"points": "0.0,0.0;0.5,0.03;0.64,0.5;0.74,1.0;1.0,1.0", "mode": "smooth"}, "Heat Curve")
	g.e(n, "result", shape, "x")
	var ramp := g.n("color/color_ramp", 5, {
		"stops": "0.0,0.02,0.01,0.01,1.0;0.35,0.3,0.04,0.02,1.0;0.7,0.95,0.35,0.05,1.0;1.0,1.0,0.9,0.45,1.0",
		"interpolation": "linear"}, "Lava Colors")
	g.e(shape, "result", ramp, "fac")
	var rgb := g.n("color/color_to_vec3", 6)
	g.e(ramp, "color", rgb, "color")
	var heat := g.n("math/multiply", 6, {}, "Heat × Glow")
	g.e(shape, "result", heat, "a")
	g.e(glow, "value", heat, "b")
	var em := g.n("vector/scale", 7, {}, "Emission")
	g.e(rgb, "rgb", em, "v")
	g.e(heat, "result", em, "s")
	var out := g.n("output/spatial", 8, {"roughness": "0.85"})
	g.e(rgb, "rgb", out, "albedo")
	g.e(em, "result", out, "emission")
	return g


# ---------------------------------------------------------------------------
# Scenes
# ---------------------------------------------------------------------------

func _mat(name: String, dir: String = SHADER_DIR) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("%s/%s.generated.gdshader" % [dir, name])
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


func _fullscreen_rect(name: String, mat: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.name = name
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	r.visible = false
	return r


func _hud(text: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	layer.layer = 10
	var label := Label.new()
	label.name = "Label"
	label.position = Vector2(16, 12)
	label.text = text
	label.add_theme_color_override("font_color", Color(1, 1, 1))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	return layer


func _build_scene_3d() -> Node:
	var root_node := Node3D.new()
	root_node.name = "Showcase3D"
	root_node.set_script(load(ROOT + "/scripts/showcase_3d.gd"))

	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var e := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.6, 0.86)
	sky_mat.sky_horizon_color = Color(0.78, 0.86, 0.93)
	sky_mat.ground_horizon_color = Color(0.78, 0.86, 0.93)
	sky_mat.ground_bottom_color = Color(0.3, 0.45, 0.6)
	sky.sky_material = sky_mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.004
	e.volumetric_fog_albedo = Color(0.9, 0.93, 1.0)
	e.volumetric_fog_ambient_inject = 0.6
	env.environment = e
	root_node.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-38, -40, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	root_node.add_child(sun)

	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.material_override = _mat("beach_terrain_3d")
	root_node.add_child(terrain)

	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	plane.subdivide_width = 300
	plane.subdivide_depth = 300
	water.mesh = plane
	water.material_override = _mat("depth_water_3d")
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(water)

	var grass := MultiMeshInstance3D.new()
	grass.name = "Grass"
	grass.material_override = _mat("wind_grass_3d")
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(grass)

	var fog := FogVolume.new()
	fog.name = "FogVolume"
	fog.size = Vector3(28, 6, 18)
	fog.position = Vector3(-2, 3.5, -8)
	fog.material = _mat("fog_interactive_3d")
	root_node.add_child(fog)

	var statues := Node3D.new()
	statues.name = "Statues"
	root_node.add_child(statues)
	var palette := [Color(0.86, 0.47, 0.36), Color(0.38, 0.6, 0.82), Color(0.93, 0.76, 0.38)]
	var meshes := [TorusMesh.new(), SphereMesh.new(), PrismMesh.new()]
	(meshes[0] as TorusMesh).inner_radius = 0.45
	(meshes[0] as TorusMesh).outer_radius = 0.9
	for i in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "Statue%d" % i
		mi.mesh = meshes[i]
		var m := _mat("dissolve_3d")
		m.set_shader_parameter("base_color", palette[i])
		mi.material_override = m
		mi.position = Vector3(-3.5 + i * 3.5, 0, 17.5 + (i % 2) * 1.5)
		mi.rotation_degrees = Vector3(70 if i == 0 else 0, 30 * i, 0)
		statues.add_child(mi)

	# Player: capsule with the toon + outline materials from the stylized pack.
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load(ROOT + "/scripts/player_3d.gd"))
	player.position = Vector3(0, 6, 12)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.4
	shape.shape = cap
	shape.position = Vector3(0, 0.7, 0)
	player.add_child(shape)
	var body := MeshInstance3D.new()
	body.name = "Body"
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.4
	body.mesh = cm
	body.position = Vector3(0, 0.7, 0)
	var toon := _mat("toon_watercolor_3d", STYLIZED_SHADERS)
	toon.set_shader_parameter("base_color", Color(0.95, 0.55, 0.3))
	toon.next_pass = _mat("inverted_hull_outline_3d", STYLIZED_SHADERS)
	body.material_override = toon
	player.add_child(body)
	var lantern := OmniLight3D.new()
	lantern.name = "Lantern"
	lantern.position = Vector3(0, 1.6, 0)
	lantern.light_color = Color(1.0, 0.72, 0.38)
	lantern.light_energy = 2.0
	lantern.omni_range = 7.0
	lantern.light_volumetric_fog_energy = 4.0
	player.add_child(lantern)
	var shield := MeshInstance3D.new()
	shield.name = "Shield"
	var sm := SphereMesh.new()
	sm.radius = 1.1
	sm.height = 2.2
	shield.mesh = sm
	shield.position = Vector3(0, 0.75, 0)
	shield.material_override = _mat("hologram_shield_3d")
	shield.visible = false
	player.add_child(shield)
	root_node.add_child(player)

	var rig := Node3D.new()
	rig.name = "CameraRig"
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 4.5, 8.5)
	cam.rotation_degrees = Vector3(-24, 0, 0)
	cam.fov = 55
	cam.far = 500
	rig.add_child(cam)
	var post := MeshInstance3D.new()
	post.name = "WatercolorPost"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	post.mesh = quad
	post.extra_cull_margin = 16384.0
	post.material_override = _mat("lineart_watercolor_post_3d", STYLIZED_SHADERS)
	post.visible = false
	cam.add_child(post)
	root_node.add_child(rig)

	var fx := CanvasLayer.new()
	fx.name = "PostFX"
	fx.add_child(_fullscreen_rect("GameBoy", _mat("gameboy_screen")))
	root_node.add_child(fx)
	root_node.add_child(_hud(""))
	return root_node


func _build_scene_2d() -> Node:
	var root_node := Node2D.new()
	root_node.name = "Showcase2D"
	root_node.set_script(load(ROOT + "/scripts/showcase_2d.gd"))

	var sky := Polygon2D.new()
	sky.name = "Sky"
	sky.polygon = PackedVector2Array([Vector2(-400, -200), Vector2(1680, -200), Vector2(1680, 720), Vector2(-400, 720)])
	sky.vertex_colors = PackedColorArray([Color(0.45, 0.62, 0.86), Color(0.45, 0.62, 0.86),
		Color(0.98, 0.82, 0.62), Color(0.98, 0.82, 0.62)])
	root_node.add_child(sky)

	var sun := Polygon2D.new()
	sun.name = "Sun"
	var pts := PackedVector2Array()
	for i in 32:
		pts.append(Vector2(980, 250) + Vector2.from_angle(TAU * i / 32.0) * 70.0)
	sun.polygon = pts
	sun.color = Color(1.0, 0.9, 0.6)
	root_node.add_child(sun)

	var mountains := Polygon2D.new()
	mountains.name = "Mountains"
	mountains.polygon = PackedVector2Array([Vector2(-400, 470), Vector2(-100, 300), Vector2(180, 250),
		Vector2(330, 380), Vector2(520, 190), Vector2(720, 400), Vector2(900, 230), Vector2(1100, 360),
		Vector2(1280, 280), Vector2(1680, 420), Vector2(1680, 470)])
	mountains.color = Color(0.36, 0.44, 0.6)
	root_node.add_child(mountains)

	var fog := ColorRect.new()
	fog.name = "Fog"
	fog.position = Vector2(-400, 300)
	fog.size = Vector2(2080, 180)
	fog.material = _mat("fog_layer_2d", STYLIZED_SHADERS)
	root_node.add_child(fog)

	var shore := Polygon2D.new()
	shore.name = "Shore"
	shore.polygon = PackedVector2Array([Vector2(-400, 470), Vector2(1680, 470), Vector2(1680, 500), Vector2(-400, 500)])
	shore.color = Color(0.86, 0.76, 0.54)
	root_node.add_child(shore)

	var disc := Stylized.new()._disc_texture(Color(0.95, 0.62, 0.35), Color(0.8, 0.35, 0.3))
	var crates := Node2D.new()
	crates.name = "Dissolvers"
	root_node.add_child(crates)
	var tints := [Color(1, 1, 1), Color(0.6, 0.85, 1.0), Color(0.8, 1.0, 0.6)]
	for i in 3:
		var s := Sprite2D.new()
		s.name = "Orb%d" % i
		s.texture = disc
		s.modulate = tints[i]
		s.position = Vector2(300 + i * 300, 400)
		s.material = _mat("dissolve_sprite_2d")
		crates.add_child(s)

	var player := Sprite2D.new()
	player.name = "Player"
	player.texture = disc
	player.scale = Vector2(0.6, 0.6)
	player.position = Vector2(160, 430)
	player.material = _mat("sprite_outline_2d", STYLIZED_SHADERS)
	root_node.add_child(player)

	var water := ColorRect.new()
	water.name = "Water"
	water.position = Vector2(-400, 500)
	water.size = Vector2(2080, 260)
	water.material = _mat("water_reflection_2d")
	root_node.add_child(water)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.position = Vector2(640, 360)
	root_node.add_child(cam)

	var fx := CanvasLayer.new()
	fx.name = "PostFX"
	fx.add_child(_fullscreen_rect("GameBoy", _mat("gameboy_screen")))
	fx.add_child(_fullscreen_rect("Watercolor", _mat("watercolor_post_2d", STYLIZED_SHADERS)))
	root_node.add_child(fx)
	root_node.add_child(_hud(""))
	return root_node
