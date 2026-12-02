## Writes the preset library: ready-made effects shipped as subgraphs in
## addons/ss_godot_shader_studio/presets/, offered under "Presets" in the node
## search (see PresetLibrary).
##
##   godot --headless --path . --script tools/generate_presets.gd
##
## Every input has a default_value, so a preset works as soon as it is dropped:
## UV and TIME come from Godot, colours and numbers are sensible starting points.
extends SceneTree

const DIR := "res://addons/ss_godot_shader_studio/presets"
const SURFACE := ["spatial", "canvas_item", "fullscreen"]


class P:
	var doc := ShaderGraphDocument.new()
	var x := 0.0

	func _init(title: String, description: String, keywords: Array, domains: Array) -> void:
		doc.set_shader_domain("subgraph")
		doc.set_name(title)  # typed call: Resource.set_name, what the serializer saves
		doc.set_editor_state({
			"preset_description": description,
			"preset_keywords": keywords,
			"preset_domains": domains,
		})

	## A named input with a default (GLSL literal or built-in).
	func input(port: String, type: String, default_value: String) -> String:
		var n := doc.add_node("subgraph/input", Vector2(0, doc.get_all_nodes().size() * 70))
		doc.get_node(n).set_properties({"input_name": port, "input_type": type,
				"port_id": port, "default_value": default_value})
		return n

	func output(port: String, type: String, from: String, from_port: String) -> void:
		var n := doc.add_node("subgraph/output", Vector2(1400, doc.get_all_nodes().size() * 70))
		doc.get_node(n).set_properties({"output_name": port, "output_type": type, "port_id": port})
		doc.add_edge(from, from_port, n, "value")

	## A node with inline values, then wires: {port: [node, out_port]}.
	func node(def_id: String, values: Dictionary = {}, wires: Dictionary = {}) -> String:
		x += 160.0
		var n := doc.add_node(def_id, Vector2(x, 0))
		for k in values:
			doc.get_node(n).set_property(k, values[k])
		for port in wires:
			doc.add_edge(wires[port][0], wires[port][1], n, port)
		return n


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for p in [_water(), _flame(), _dissolve_edge(), _hologram(), _fresnel_rim(), _toon_light()]:
		var doc: ShaderGraphDocument = p.doc
		var path := DIR.path_join(_file_name(doc.get_name()))
		GraphSerializer.new().save(doc, path)
		print("preset: ", path)
	quit()


func _file_name(title: String) -> String:
	return title.to_snake_case().replace(" ", "_") + ".gssubgraph"


## Two gradient-noise layers drifting in different directions, mixed between a
## deep and a shallow colour, with foam on the crests.
func _water() -> P:
	var p := P.new("Water Ripples", "Animated water colour with foam on the crests.",
			["water", "ocean", "lake", "ripples", "waves", "foam"], SURFACE)
	var uv := p.input("uv", "vec2", "UV")
	var time := p.input("time", "float", "TIME")
	var scale := p.input("scale", "float", "6.0")
	var speed := p.input("speed", "float", "0.05")
	var shallow := p.input("shallow", "color", "vec4(0.25, 0.75, 0.8, 1.0)")
	var deep := p.input("deep", "color", "vec4(0.02, 0.18, 0.35, 1.0)")
	var dir_a := p.node("swizzle/append_vec2", {"y": "0.0"}, {"x": [speed, "value"]})
	var neg := p.node("math/multiply", {"b": "-0.7"}, {"a": [speed, "value"]})
	var dir_b := p.node("swizzle/append_vec2", {}, {"x": [neg, "result"], "y": [speed, "value"]})
	var pan_a := p.node("uv/panner", {}, {"uv": [uv, "value"], "speed": [dir_a, "result"], "time": [time, "value"]})
	var pan_b := p.node("uv/panner", {}, {"uv": [uv, "value"], "speed": [dir_b, "result"], "time": [time, "value"]})
	var scale_b := p.node("math/multiply", {"b": "1.7"}, {"a": [scale, "value"]})
	var n_a := p.node("noise/gradient", {}, {"uv": [pan_a, "result"], "scale": [scale, "value"]})
	var n_b := p.node("noise/gradient", {}, {"uv": [pan_b, "result"], "scale": [scale_b, "result"]})
	var sum := p.node("math/add", {}, {"a": [n_a, "result"], "b": [n_b, "result"]})
	var waves := p.node("math/multiply", {"b": "0.5"}, {"a": [sum, "result"]})
	var col := p.node("vector/mix", {}, {"a": [deep, "value"], "b": [shallow, "value"], "t": [waves, "result"]})
	var foam := p.node("float/smoothstep", {"edge0": "0.68", "edge1": "0.85"}, {"x": [waves, "result"]})
	p.output("color", "vec3", col, "result")
	p.output("foam", "float", foam, "result")
	return p


## FBM rising over time, strongest at the bottom of the UV square.
func _flame() -> P:
	var p := P.new("Flame", "Rising flame: colour from cool to hot and a soft alpha.",
			["fire", "flame", "torch", "burn", "campfire"], SURFACE)
	var uv := p.input("uv", "vec2", "UV")
	var time := p.input("time", "float", "TIME")
	var speed := p.input("speed", "float", "0.6")
	var hot := p.input("hot", "color", "vec4(1.0, 0.85, 0.35, 1.0)")
	var cool := p.input("cool", "color", "vec4(0.85, 0.15, 0.03, 1.0)")
	var up := p.node("math/multiply", {"b": "-1.0"}, {"a": [speed, "value"]})
	var dir := p.node("swizzle/append_vec2", {"x": "0.0"}, {"y": [up, "result"]})
	var pan := p.node("uv/panner", {}, {"uv": [uv, "value"], "speed": [dir, "result"], "time": [time, "value"]})
	var n := p.node("noise/fbm", {"scale": "4.0", "octaves": "4.0"}, {"uv": [pan, "result"]})
	var split := p.node("swizzle/split_vec2", {}, {"v": [uv, "value"]})
	var shape := p.node("math/multiply", {}, {"a": [n, "result"], "b": [split, "y"]})
	var heat := p.node("math/scale_and_offset", {"scale": "1.8", "offset": "-0.15"}, {"x": [shape, "result"]})
	var sat := p.node("float/saturate", {}, {"x": [heat, "result"]})
	var col := p.node("vector/mix", {}, {"a": [cool, "value"], "b": [hot, "value"], "t": [sat, "result"]})
	var alpha := p.node("float/smoothstep", {"edge0": "0.15", "edge1": "0.55"}, {"x": [sat, "result"]})
	p.output("color", "vec3", col, "result")
	p.output("alpha", "float", alpha, "result")
	return p


## Noise threshold for alpha, plus a glowing band just past the threshold.
func _dissolve_edge() -> P:
	var p := P.new("Dissolve Edge", "Noise dissolve: alpha mask and a glowing burn edge.",
			["dissolve", "burn", "disintegrate", "fade", "cutout"], SURFACE)
	var uv := p.input("uv", "vec2", "UV")
	var amount := p.input("amount", "float", "0.5")
	var width := p.input("edge_width", "float", "0.05")
	var edge_color := p.input("edge_color", "color", "vec4(1.0, 0.5, 0.1, 1.0)")
	var scale := p.input("scale", "float", "8.0")
	var n := p.node("effects/value_noise", {}, {"uv": [uv, "value"], "scale": [scale, "value"]})
	var alpha := p.node("float/step", {}, {"edge": [amount, "value"], "x": [n, "result"]})
	var outer := p.node("math/add", {}, {"a": [amount, "value"], "b": [width, "value"]})
	var past := p.node("float/step", {}, {"edge": [outer, "result"], "x": [n, "result"]})
	var band := p.node("math/subtract", {}, {"a": [alpha, "result"], "b": [past, "result"]})
	var glow := p.node("vector/scale", {}, {"v": [edge_color, "value"], "s": [band, "result"]})
	p.output("alpha", "float", alpha, "result")
	p.output("emission", "vec3", glow, "result")
	return p


## Moving scanlines over a tint, with a light flicker.
func _hologram() -> P:
	var p := P.new("Hologram", "Scanline hologram tint with flicker and alpha.",
			["hologram", "scanlines", "sci-fi", "glitch", "projection"], SURFACE)
	var uv := p.input("uv", "vec2", "UV")
	var time := p.input("time", "float", "TIME")
	var tint := p.input("color", "color", "vec4(0.3, 0.9, 1.0, 1.0)")
	var lines := p.input("lines", "float", "80.0")
	var speed := p.input("speed", "float", "2.0")
	var split := p.node("swizzle/split_vec2", {}, {"v": [uv, "value"]})
	var phase := p.node("math/multiply", {}, {"a": [split, "y"], "b": [lines, "value"]})
	var drift := p.node("math/multiply", {}, {"a": [time, "value"], "b": [speed, "value"]})
	var arg := p.node("math/add", {}, {"a": [phase, "result"], "b": [drift, "result"]})
	var wave := p.node("trig/sin", {}, {"x": [arg, "result"]})
	var stripes := p.node("math/scale_and_offset", {"scale": "0.35", "offset": "0.65"}, {"x": [wave, "result"]})
	var fast := p.node("math/multiply", {"b": "13.0"}, {"a": [time, "value"]})
	var flick_w := p.node("trig/sin", {}, {"x": [fast, "result"]})
	var flicker := p.node("math/scale_and_offset", {"scale": "0.08", "offset": "0.92"}, {"x": [flick_w, "result"]})
	var level := p.node("math/multiply", {}, {"a": [stripes, "result"], "b": [flicker, "result"]})
	var col := p.node("vector/scale", {}, {"v": [tint, "value"], "s": [level, "result"]})
	var alpha := p.node("math/multiply", {"b": "0.8"}, {"a": [level, "result"]})
	p.output("color", "vec3", col, "result")
	p.output("alpha", "float", alpha, "result")
	return p


func _fresnel_rim() -> P:
	var p := P.new("Fresnel Rim", "Glowing rim light around the silhouette (3D).",
			["fresnel", "rim", "rim light", "glow", "outline glow", "shield"], ["spatial"])
	var normal := p.input("normal", "vec3", "NORMAL")
	var view := p.input("view", "vec3", "VIEW")
	var power := p.input("power", "float", "3.0")
	var tint := p.input("color", "color", "vec4(0.4, 0.8, 1.0, 1.0)")
	var rim := p.node("effects/fresnel", {}, {"normal": [normal, "value"], "view": [view, "value"], "power": [power, "value"]})
	var glow := p.node("vector/scale", {}, {"v": [tint, "value"], "s": [rim, "result"]})
	p.output("emission", "vec3", glow, "result")
	p.output("rim", "float", rim, "result")
	return p


## Lambert against a fixed direction, quantised into bands (3D, unshaded look).
func _toon_light() -> P:
	var p := P.new("Toon Light", "Banded cel shading between a shadow and a lit colour (3D).",
			["toon", "cel", "cel shading", "anime", "bands", "npr"], ["spatial"])
	var normal := p.input("normal", "vec3", "NORMAL")
	var light := p.input("light_dir", "vec3", "vec3(0.5, 0.8, 0.3)")
	var steps := p.input("steps", "float", "3.0")
	var lit := p.input("lit", "color", "vec4(0.95, 0.85, 0.7, 1.0)")
	var shadow := p.input("shadow", "color", "vec4(0.3, 0.25, 0.4, 1.0)")
	var lambert := p.node("lighting/lambert", {}, {"normal": [normal, "value"], "light": [light, "value"]})
	var bands := p.node("effects/toon_ramp", {}, {"value": [lambert, "result"], "steps": [steps, "value"]})
	var col := p.node("vector/mix", {}, {"a": [shadow, "value"], "b": [lit, "value"], "t": [bands, "result"]})
	p.output("color", "vec3", col, "result")
	p.output("light", "float", bands, "result")
	return p
