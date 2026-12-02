## Renders nodes on the GPU with known inputs and checks the values they produce.
##
##   godot --path . --script tools/verify_node_values.gd        # needs a GPU (not --headless)
##
## Every case is a tiny graph (inputs typed inline, the way the editor stores them)
## compiled by Shader Studio and drawn into a cell of an HDR (float) viewport; the
## pixel read back is compared with the value the node is meant to compute,
## worked out here independently. Chains, casts, reroutes and subgraphs are
## checked the same way, plus statistical checks for the dither nodes.
##
## Output: "@@FAIL <case> got <value> expected <value>" per mismatch,
## "@@DONE checked=<n> failed=<n>" at the end. Exit code 1 on failures.
extends SceneTree

const CELL := 2
const GRID := 32
const TOL := 0.003

var _registry: NodeRegistry
var _cases: Array = []   # {name, doc, expect}
var _failed := 0
var _checked := 0


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("@@SKIP verify_node_values needs a GPU: run without --headless")
		quit()
		return
	if Engine.has_singleton("NodeRegistry"):
		_registry = Engine.get_singleton("NodeRegistry")
	else:
		_registry = NodeRegistry.new()
		StdlibRegistration.register_all(_registry)
		Engine.register_singleton("NodeRegistry", _registry)

	_math_cases()
	_vector_cases()
	_color_cases()
	_uv_cases()
	_logic_cases()
	_wiring_cases()
	_texture_cases()
	for i in range(0, _cases.size(), GRID * GRID):
		await _render_batch(_cases.slice(i, i + GRID * GRID))
	await _spatial_cases()
	await _statistical_cases()
	printerr("@@DONE checked=%d failed=%d" % [_checked, _failed])
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------------------
# Cases
# ---------------------------------------------------------------------------

func _math_cases() -> void:
	_c("math/add", {"a": 1.25, "b": -0.5}, "result", 0.75)
	_c("math/subtract", {"a": 1.0, "b": 0.25}, "result", 0.75)
	_c("math/multiply", {"a": 1.5, "b": -2.0}, "result", -3.0)
	_c("math/divide", {"a": 1.0, "b": 4.0}, "result", 0.25)
	_c("math/power", {"base": 2.0, "exp": 3.0}, "result", 8.0)
	_c("math/power", {}, "result", 1.0)
	_c("math/sqrt", {"x": 6.25}, "result", 2.5)
	_c("math/rsqrt", {"x": 4.0}, "result", 0.5)
	_c("math/abs", {"x": -0.75}, "result", 0.75)
	_c("math/negate", {"x": 0.3}, "result", -0.3)
	_c("math/floor", {"x": -1.25}, "result", -2.0)
	_c("math/ceil", {"x": 1.25}, "result", 2.0)
	_c("math/round", {"x": 2.6}, "result", 3.0)
	_c("math/trunc", {"x": -1.75}, "result", -1.0)
	_c("math/fract", {"x": 2.75}, "result", 0.75)
	_c("math/mod", {"x": 5.5, "y": 2.0}, "result", 1.5)
	_c("math/min", {"a": 0.2, "b": 0.7}, "result", 0.2)
	_c("math/max", {"a": 0.2, "b": 0.7}, "result", 0.7)
	_c("math/sign", {"x": -3.0}, "result", -1.0)
	_c("math/one_minus", {"x": 0.25}, "result", 0.75)
	_c("math/exp", {"x": 1.0}, "result", exp(1.0))
	_c("math/exp2", {"x": 3.0}, "result", 8.0)
	_c("math/log", {"x": exp(2.0)}, "result", 2.0)
	_c("math/log2", {"x": 8.0}, "result", 3.0)
	_c("math/lerp_unclamped", {"a": 1.0, "b": 3.0, "t": 1.5}, "result", 4.0)
	_c("math/ping_pong", {"x": 1.25, "length": 1.0}, "result", 0.75)
	_c("math/ping_pong", {"x": 0.25, "length": 1.0}, "result", 0.25)
	_c("math/remap_clamp", {"x": 15.0, "in_min": 0.0, "in_max": 10.0, "out_min": 0.0, "out_max": 1.0}, "result", 1.0)
	_c("math/remap_clamp", {"x": 2.5, "in_min": 0.0, "in_max": 10.0, "out_min": 1.0, "out_max": 3.0}, "result", 1.5)
	_c("math/scale_and_offset", {"x": 2.0, "scale": 3.0, "offset": -1.0}, "result", 5.0)
	_c("float/clamp", {"x": 1.7}, "result", 1.0)
	_c("float/lerp", {"a": 2.0, "b": 4.0, "t": 0.25}, "result", 2.5)
	_c("float/remap", {"x": 5.0, "in_min": 0.0, "in_max": 10.0, "out_min": -1.0, "out_max": 1.0}, "result", 0.0)
	_c("float/saturate", {"x": -0.5}, "result", 0.0)
	_c("float/smoothstep", {"edge0": 0.0, "edge1": 1.0, "x": 0.25}, "result", 0.15625)
	_c("float/step", {"edge": 0.5, "x": 0.5}, "result", 1.0)
	_c("float/step", {"edge": 0.5, "x": 0.49}, "result", 0.0)
	_c("const/pi", {}, "value", PI)
	_c("const/tau", {}, "value", TAU)
	_c("const/half_pi", {}, "value", PI / 2.0)
	_c("const/euler_e", {}, "value", exp(1.0))
	_c("const/golden_ratio", {}, "value", (1.0 + sqrt(5.0)) / 2.0)
	_c("const/sqrt2", {}, "value", sqrt(2.0))
	_c("trig/sin", {"x": 0.7}, "result", sin(0.7))
	_c("trig/cos", {"x": 0.7}, "result", cos(0.7))
	_c("trig/tan", {"x": 0.7}, "result", tan(0.7))
	_c("trig/asin", {"x": 0.5}, "result", asin(0.5))
	_c("trig/asin", {"x": 2.0}, "result", PI / 2.0)
	_c("trig/acos", {"x": 0.5}, "result", acos(0.5))
	_c("trig/atan", {"x": 1.0}, "result", PI / 4.0)
	_c("trig/atan2", {"y": 1.0, "x": -1.0}, "result", 3.0 * PI / 4.0)
	_c("trig/sinh", {"x": 0.5}, "result", sinh(0.5))
	_c("trig/cosh", {"x": 0.5}, "result", cosh(0.5))
	_c("trig/tanh", {"x": 0.5}, "result", tanh(0.5))
	_c("trig/deg2rad", {"x": 180.0}, "result", PI)
	_c("trig/rad2deg", {"x": PI / 2.0}, "result", 90.0)
	_c("effects/toon_ramp", {"value": 0.7, "steps": 3.0}, "result", 2.0 / 3.0)
	_c("utility/custom_function", {"body": "{a} * {b} + 0.25", "a": 0.5, "b": 2.0}, "result", 1.25)
	_c("utility/custom_function", {"input_type": "vec3", "output_type": "vec3",
			"body": "{a} * 2.0 + {b}", "a": Vector3(0.1, 0.2, 0.3), "b": Vector3(0.05, 0.05, 0.05)},
			"result", Vector3(0.25, 0.45, 0.65))
	_c("utility/custom_function", {"input_type": "vec3", "output_type": "float",
			"body": "length({a})", "a": Vector3(3, 0, 4)}, "result", 5.0)
	_c("utility/custom_function", {"input_type": "vec2", "output_type": "vec4",
			"body": "vec4({a}, {b})", "a": Vector2(0.1, 0.2), "b": Vector2(0.3, 0.4)},
			"result", Vector4(0.1, 0.2, 0.3, 0.4))
	# Voronoi with randomness 0 puts every point on a lattice corner: from a cell
	# centre the nearest one is sqrt(0.5) away in 2D, sqrt(0.75) in 3D.
	_c("noise/voronoi", {"uv": Vector2(2.5, 3.5), "scale": 1.0, "randomness": 0.0}, "distance", sqrt(0.5))
	_c("noise/voronoi_3d", {"pos": Vector3(2.5, 3.5, 1.5), "scale": 1.0, "randomness": 0.0}, "distance", sqrt(0.75))
	_c("noise/domain_warp", {"uv": Vector2(0.3, 0.7), "strength": 0.0}, "uv_out", Vector2(0.3, 0.7))
	# Color Ramp / Float Curve: the GPU must agree with RampCurve's CPU sampling,
	# which the inline editors draw.
	var stops := "0.0,1,0,0,1;0.5,0,1,0,1;1.0,0,0,1,0.5"
	for mode in RampCurve.RAMP_MODES:
		for fac in [0.0, 0.3, 0.5, 0.8, 1.0]:
			_c("color/color_ramp", {"fac": fac, "stops": stops, "interpolation": mode}, "color",
					RampCurve.sample_ramp(RampCurve.parse_stops(stops), mode, fac))
	var points := "0.0,0.0;0.3,0.9;0.6,0.2;1.0,1.0"
	for mode in RampCurve.CURVE_MODES:
		for x in [0.0, 0.15, 0.3, 0.45, 0.75, 1.0]:
			_c("math/float_curve", {"x": x, "points": points, "mode": mode}, "result",
					RampCurve.sample_curve(RampCurve.parse_points(points), mode, x))
	_c("lighting/toon_band", {"value": 0.9, "steps": 2.0, "softness": 0.0}, "result", null)


func _vector_cases() -> void:
	var a := Vector3(1.0, 2.0, 3.0)
	var b := Vector3(-0.5, 0.25, 2.0)
	_c("vector/add", {"a": a, "b": b}, "result", a + b)
	_c("vector/subtract", {"a": a, "b": b}, "result", a - b)
	_c("vector/multiply", {"a": a, "b": b}, "result", a * b)
	_c("vector/divide", {"a": a, "b": Vector3(2.0, 4.0, 0.5)}, "result", Vector3(0.5, 0.5, 6.0))
	_c("vector/min", {"a": a, "b": b}, "result", Vector3(-0.5, 0.25, 2.0))
	_c("vector/max", {"a": a, "b": b}, "result", Vector3(1.0, 2.0, 3.0))
	_c("vector/scale", {"v": a, "s": 0.5}, "result", a * 0.5)
	_c("vector/mix", {"a": a, "b": b, "t": 0.5}, "result", (a + b) * 0.5)
	_c("vector/lerp", {"a": a, "b": b, "t": 0.25}, "result", a.lerp(b, 0.25))
	_c("vector/clamp", {"v": Vector3(-1.0, 0.5, 2.0)}, "result", Vector3(0.0, 0.5, 1.0))
	_c("vector/one_minus", {"v": Vector3(0.25, 0.5, 1.0)}, "result", Vector3(0.75, 0.5, 0.0))
	_c("vector/negate", {"v": a}, "result", -a)
	_c("vector/normalize", {"v": Vector3(3.0, 0.0, 4.0)}, "result", Vector3(0.6, 0.0, 0.8))
	_c("vector/length", {"v": Vector3(3.0, 0.0, 4.0)}, "result", 5.0)
	_c("vector/length_sq", {"v": Vector3(3.0, 0.0, 4.0)}, "result", 25.0)
	_c("vector/distance", {"a": a, "b": Vector3(1.0, 2.0, 1.0)}, "result", 2.0)
	_c("vector/dot", {"a": a, "b": b}, "result", a.dot(b))
	_c("vector/cross", {"a": Vector3(1, 0, 0), "b": Vector3(0, 1, 0)}, "result", Vector3(0, 0, 1))
	_c("vector/project", {"a": Vector3(2, 3, 0), "b": Vector3(1, 0, 0)}, "result", Vector3(2, 0, 0))
	_c("vector/reflect", {"incident": Vector3(1, -1, 0), "normal": Vector3(0, 1, 0)}, "result", Vector3(1, 1, 0))
	_c("vector/refract", {"incident": Vector3(0, -1, 0), "normal": Vector3(0, 1, 0), "ior": 1.0}, "result", Vector3(0, -1, 0))
	_c("vector/face_forward", {"n": Vector3(0, 1, 0), "incident": Vector3(0, 1, 0), "nref": Vector3(0, 1, 0)}, "result", Vector3(0, -1, 0))
	_c("vector2/add", {"a": Vector2(1, 2), "b": Vector2(0.5, -1)}, "result", Vector2(1.5, 1))
	_c("vector2/subtract", {"a": Vector2(1, 2), "b": Vector2(0.5, -1)}, "result", Vector2(0.5, 3))
	_c("vector2/multiply", {"a": Vector2(1, 2), "b": Vector2(0.5, -1)}, "result", Vector2(0.5, -2))
	_c("vector2/divide", {"a": Vector2(1, 2), "b": Vector2(4, 8)}, "result", Vector2(0.25, 0.25))
	_c("vector2/min", {"a": Vector2(1, -2), "b": Vector2(0.5, 3)}, "result", Vector2(0.5, -2))
	_c("vector2/max", {"a": Vector2(1, -2), "b": Vector2(0.5, 3)}, "result", Vector2(1, 3))
	_c("vector2/scale", {"v": Vector2(1, 2), "s": 3.0}, "result", Vector2(3, 6))
	_c("vector2/mix", {"a": Vector2(0, 0), "b": Vector2(2, 4), "t": 0.5}, "result", Vector2(1, 2))
	_c("vector2/clamp", {"v": Vector2(-1, 0.5)}, "result", Vector2(0, 0.5))
	_c("vector2/one_minus", {"v": Vector2(0.25, 1)}, "result", Vector2(0.75, 0))
	_c("swizzle/append_vec2", {"x": 0.1, "y": 0.2}, "result", Vector2(0.1, 0.2))
	_c("swizzle/append_vec3", {"x": 0.1, "y": 0.2, "z": 0.3}, "result", Vector3(0.1, 0.2, 0.3))
	_c("swizzle/append_vec4", {"x": 0.1, "y": 0.2, "z": 0.3, "w": 0.4}, "result", Vector4(0.1, 0.2, 0.3, 0.4))
	_c("swizzle/vec2_append_z", {"v": Vector2(0.1, 0.2), "z": 0.3}, "result", Vector3(0.1, 0.2, 0.3))
	_c("swizzle/vec3_append_w", {"v": Vector3(0.1, 0.2, 0.3), "w": 0.4}, "result", Vector4(0.1, 0.2, 0.3, 0.4))
	_c("swizzle/split_vec2", {"v": Vector2(0.1, 0.2)}, "y", 0.2)
	_c("swizzle/split_vec3", {"v": Vector3(0.1, 0.2, 0.3)}, "z", 0.3)
	_c("swizzle/split_vec4", {"v": Vector4(0.1, 0.2, 0.3, 0.4)}, "w", 0.4)
	_c("effects/normal_blend", {"a": Vector3(0.1, 0.0, 1.0), "b": Vector3(0.0, 0.2, 1.0)}, "result",
			Vector3(0.1, 0.2, 1.0).normalized())


func _color_cases() -> void:
	_c("color/add", {"a": Color(0.25, 0.5, 0, 1), "b": Color(0.25, 0, 0.5, 0)}, "result", Color(0.5, 0.5, 0.5, 1))
	_c("color/multiply", {"a": Color(0.5, 1, 0.5, 1), "b": Color(0.5, 0.5, 2, 1)}, "result", Color(0.25, 0.5, 1, 1))
	_c("color/one_minus", {"v": Color(0.25, 0.5, 0.75, 1)}, "result", Color(0.75, 0.5, 0.25, 0))
	_c("color/blend", {}, "result", Color(1, 1, 1, 1))
	_c("color/vec3_to_color", {"rgb": Vector3(0.1, 0.2, 0.3), "a": 0.5}, "color", Color(0.1, 0.2, 0.3, 0.5))
	_c("color/color_to_vec3", {"color": Color(0.1, 0.2, 0.3, 0.5)}, "rgb", Vector3(0.1, 0.2, 0.3))
	_c("color/hsv_to_rgb", {"hsv": Vector3(0.0, 1.0, 1.0)}, "rgb", Vector3(1, 0, 0))
	_c("color/hsv_to_rgb", {"hsv": Vector3(1.0 / 3.0, 1.0, 0.5)}, "rgb", Vector3(0, 0.5, 0))
	_c("color/hsv_to_rgb", {"hsv": Vector3(0.5, 0.5, 1.0)}, "rgb", Vector3(0.5, 1, 1))
	_c("color/rgb_to_hsv", {"rgb": Vector3(1, 0, 0)}, "hsv", Vector3(0, 1, 1))
	_c("color/rgb_to_hsv", {"rgb": Vector3(0.5, 1, 1)}, "hsv", Vector3(0.5, 0.5, 1))
	_c("image/grayscale", {"color": Vector3(1, 1, 1)}, "result", 1.0)
	_c("image/grayscale", {"color": Vector3(0, 1, 0)}, "result", 0.7152)
	_c("image/desaturate", {"color": Vector3(0, 1, 0), "amount": 1.0}, "result", Vector3(0.7152, 0.7152, 0.7152))
	_c("image/desaturate", {"color": Vector3(0, 1, 0), "amount": 0.0}, "result", Vector3(0, 1, 0))
	_c("image/hue_shift", {"color": Vector3(1, 0, 0), "shift": 1.0 / 3.0}, "result", Vector3(0, 1, 0))
	_c("image/posterize", {"color": Vector3(0.3, 0.6, 0.99), "steps": 4.0}, "result", Vector3(0.25, 0.5, 0.75))
	_c("image/simple_contrast", {"color": Vector3(0.25, 0.5, 0.75), "contrast": 2.0}, "result", Vector3(0, 0.5, 1))
	_c("image/gamma_to_linear", {"color": Vector3(0.5, 0.5, 0.5)}, "result", Vector3.ONE * pow(0.5, 2.2))
	_c("image/linear_to_gamma", {"color": Vector3(0.25, 0.25, 0.25)}, "result", Vector3.ONE * pow(0.25, 1.0 / 2.2))
	_c("image/channel_mixer", {"color": Vector3(0.2, 0.4, 0.6)}, "result", Vector3(0.2, 0.4, 0.6))
	_c("image/channel_mixer", {"color": Vector3(0.2, 0.4, 0.6), "r_weights": Vector3(0, 0, 1)}, "result", Vector3(0.6, 0.4, 0.6))
	_c("image/color_mask", {"color": Vector3(1, 0, 0), "target": Vector3(1, 0, 0)}, "result", 1.0)
	_c("image/color_mask", {"color": Vector3(0, 1, 0), "target": Vector3(1, 0, 0)}, "result", 0.0)
	_c("image/palette_4", {"value": 0.0}, "rgb", Vector3(0, 0, 0))
	_c("image/palette_4", {"value": 0.4}, "rgb", Vector3(0.333, 0.333, 0.333))
	_c("image/palette_4", {"value": 1.0}, "rgb", Vector3(1, 1, 1))
	var a := Vector3(0.25, 0.5, 0.75)
	var b := Vector3(0.5, 0.5, 0.5)
	_c("image/blend_multiply", {"a": a, "b": b}, "result", a * b)
	_c("image/blend_multiply", {"a": a, "b": b, "opacity": 0.0}, "result", a)
	_c("image/blend_screen", {"a": a, "b": b}, "result", Vector3.ONE - (Vector3.ONE - a) * (Vector3.ONE - b))
	_c("image/blend_add", {"a": a, "b": b}, "result", Vector3(0.75, 1.0, 1.0))
	_c("image/blend_subtract", {"a": a, "b": b}, "result", Vector3(0.0, 0.0, 0.25))
	_c("image/blend_difference", {"a": a, "b": b}, "result", Vector3(0.25, 0.0, 0.25))
	_c("image/blend_overlay", {"a": Vector3(0.25, 0.25, 0.75), "b": b}, "result", Vector3(0.25, 0.25, 0.75))
	_c("image/blend_overlay", {"a": Vector3(0.25, 0.25, 0.25), "b": Vector3(1, 1, 1)}, "result", Vector3(0.5, 0.5, 0.5))
	_c("image/blend_hardlight", {"a": Vector3(1, 1, 1) * 0.25, "b": Vector3(1, 1, 1)}, "result", Vector3.ONE)
	_c("image/blend_softlight", {"a": a, "b": b}, "result", a)
	_c("stylize/pigment_density", {"color": Vector3(0.5, 0.5, 0.5), "density": 2.0}, "result", Vector3(0.25, 0.25, 0.25))
	_c("stylize/pigment_density", {"color": Vector3(0.5, 0.5, 0.5), "density": 1.0}, "result", Vector3(0.5, 0.5, 0.5))
	_c("lighting/lambert", {"normal": Vector3(0, 1, 0), "light": Vector3(0, 1, 0)}, "result", 1.0)
	_c("lighting/lambert", {"normal": Vector3(0, 1, 0), "light": Vector3(0, -1, 0)}, "result", 0.0)
	_c("lighting/half_lambert", {"normal": Vector3(0, 1, 0), "light": Vector3(1, 0, 0)}, "result", 0.5)


func _uv_cases() -> void:
	var uv := Vector2(0.25, 0.75)
	_c("uv/flip_u", {"uv": uv}, "result", Vector2(0.75, 0.75))
	_c("uv/flip_v", {"uv": uv}, "result", Vector2(0.25, 0.25))
	_c("uv/tiling_offset", {"uv": uv}, "result", uv)
	_c("uv/tiling_offset", {"uv": uv, "tiling": Vector2(2, 4), "offset": Vector2(0.5, 0)}, "result", Vector2(1.0, 3.0))
	_c("uv/panner", {"uv": uv, "speed": Vector2(1, -1), "time": 0.5}, "result", Vector2(0.75, 0.25))
	_c("uv/rotator", {"uv": Vector2(1.0, 0.5), "angle": PI / 2.0}, "result", Vector2(0.5, 1.0))
	_c("uv/polar_coordinates", {"uv": Vector2(1.0, 0.5)}, "result", Vector2(0.5, 0.5))
	_c("uv/radial_shear", {"uv": Vector2(0.5, 0.5), "strength": 3.0}, "result", Vector2(0.5, 0.5))
	_c("uv/dither_uv", {"uv": Vector2(0.3, 0.7), "steps": 4.0}, "result", Vector2(0.25, 0.5))
	_c("uv/pixelate", {"uv": Vector2(0.32, 0.72), "width": 10.0, "height": 10.0}, "uv_out", Vector2(0.35, 0.75))
	_c("uv/pixelate", {"uv": Vector2(0.33, 0.71), "width": 10.0, "height": 10.0}, "cell", Vector2(0.3, 0.1))
	_c("effects/pixel_grid", {"cell": Vector2(0.95, 0.1), "width": 0.12}, "mask", 1.0)
	_c("effects/pixel_grid", {"cell": Vector2(0.5, 0.5), "width": 0.12}, "mask", 0.0)


func _logic_cases() -> void:
	_c("logical/and", {"a": 1.0, "b": 1.0}, "result", 1.0)
	_c("logical/and", {"a": 1.0, "b": 0.0}, "result", 0.0)
	_c("logical/or", {"a": 0.0, "b": 1.0}, "result", 1.0)
	_c("logical/or", {"a": 0.0, "b": 0.0}, "result", 0.0)
	_c("logical/not", {"a": 0.0}, "result", 1.0)
	_c("logical/compare", {"a": 0.5, "b": 0.25, "true_val": 7.0, "false_val": 3.0}, "result", 7.0)
	_c("logical/compare", {"a": 0.1, "b": 0.25, "true_val": 7.0, "false_val": 3.0}, "result", 3.0)
	_c("logical/compare_range", {"x": 0.5, "min_val": 0.0, "max_val": 1.0}, "result", 1.0)
	_c("logical/compare_range", {"x": 1.5, "min_val": 0.0, "max_val": 1.0}, "result", 0.0)
	_c("logical/select", {"a": 2.0, "b": 5.0, "condition": 1.0}, "result", 5.0)
	_c("logical/select", {"a": 2.0, "b": 5.0, "condition": 0.0}, "result", 2.0)
	_c("logical/if", {"a": 2.0, "b": 1.0, "gt": 10.0, "eq": 20.0, "lt": 30.0}, "result", 10.0)
	_c("logical/if", {"a": 1.0, "b": 1.0, "gt": 10.0, "eq": 20.0, "lt": 30.0}, "result", 20.0)
	_c("logical/if", {"a": 0.0, "b": 1.0, "gt": 10.0, "eq": 20.0, "lt": 30.0}, "result", 30.0)


## Texture nodes read real textures: a 2x2 with one colour per quadrant, a flat
## colour (filters must leave it unchanged, edge detectors must find nothing),
## a flat normal map and a cubemap with one colour per face.
func _texture_cases() -> void:
	var quad := _image_texture(2, 2, [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 1)])
	var flat := _image_texture(8, 8, [Color(0.2, 0.4, 0.6, 1.0)])
	_tex("texture/sample_2d", quad, {"uv": Vector2(0.25, 0.25)}, "rgba", Color(1, 0, 0, 1))
	_tex("texture/sample_2d", quad, {"uv": Vector2(0.75, 0.25)}, "g", 1.0)
	_tex("texture/sample_2d", quad, {"uv": Vector2(0.25, 0.75)}, "rgb", Vector3(0, 0, 1))
	_tex("texture/sample_lod", quad, {"uv": Vector2(0.75, 0.75), "lod": 0.0}, "rgb", Vector3(1, 1, 1))
	_tex("texture/texture_size", quad, {}, "width", 2.0)
	_tex("texture/texel_size", quad, {}, "size", Vector2(0.5, 0.5))
	_tex("filter/blur", flat, {"uv": Vector2(0.5, 0.5)}, "rgb", Vector3(0.2, 0.4, 0.6))
	_tex("filter/kuwahara", flat, {"uv": Vector2(0.5, 0.5)}, "rgb", Vector3(0.2, 0.4, 0.6))
	_tex("edge/sobel", flat, {"uv": Vector2(0.5, 0.5)}, "edge", 0.0)
	_tex("edge/sprite_outline", flat, {"uv": Vector2(0.5, 0.5)}, "mask", 0.0)
	var faces: Array[Image] = []
	for c in [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0), Color(0, 1, 1), Color(1, 0, 1)]:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(c)
		faces.append(img)
	var cube := Cubemap.new()
	cube.create_from_images(faces)
	_tex("texture/sample_cube", cube, {"dir": Vector3(1, 0, 0)}, "rgb", Vector3(1, 0, 0))
	_tex("texture/sample_cube", cube, {"dir": Vector3(0, -1, 0)}, "rgb", Vector3(1, 1, 0))
	_tex("texture/sample_cube_lod", cube, {"dir": Vector3(0, 0, -1), "lod": 0.0}, "rgb", Vector3(1, 0, 1))


func _tex(id: String, texture: Texture, inputs: Dictionary, out: String, expect: Variant) -> void:
	var doc := _doc()
	var nid := _node(doc, id, inputs)
	var is_cube := texture is Cubemap
	var p := doc.add_node("parameter/sampler_cube" if is_cube else "parameter/texture2d", Vector2.ZERO)
	doc.get_node(p).set_property("param_name", "tex")
	doc.add_edge(p, "value", nid, "tex")
	_cases.append({"name": "%s.%s %s" % [id, out, _short(inputs)], "doc": _finish(doc, nid, out),
			"expect": expect, "textures": {"tex": texture}})


func _image_texture(w: int, h: int, colors: Array, format := Image.FORMAT_RGBA8) -> ImageTexture:
	var img := Image.create(w, h, false, format)
	if colors.size() == 1:
		img.fill(colors[0])
	else:
		for y in h:
			for x in w:
				img.set_pixel(x, y, colors[y * w + x])
	return ImageTexture.create_from_image(img)


## Values flowing through wires: chains, implicit casts, reroutes and subgraphs.
func _wiring_cases() -> void:
	# (2 + 3) * 4 through a reroute = 20
	var doc := _doc()
	var add := _node(doc, "math/add", {"a": 2.0, "b": 3.0})
	var r := doc.add_node("utility/reroute", Vector2.ZERO)
	var mul := _node(doc, "math/multiply", {"b": 4.0})
	doc.add_edge(add, "result", r, "in")
	doc.add_edge(r, "out", mul, "a")
	_case("chain add→reroute→multiply", _finish(doc, mul, "result"), 20.0)

	# float splat into a vec3 input: one_minus(0.25) per component
	doc = _doc()
	var f := _node(doc, "math/add", {"a": 0.25})
	var om := doc.add_node("vector/one_minus", Vector2.ZERO)
	doc.add_edge(f, "result", om, "v")
	_case("cast float→vec3 splat", _finish(doc, om, "result"), Vector3(0.75, 0.75, 0.75))

	# vec4 truncated into a vec3 input keeps xyz
	doc = _doc()
	var v4 := _node(doc, "swizzle/append_vec4", {"x": 0.1, "y": 0.2, "z": 0.3, "w": 0.9})
	var neg := doc.add_node("vector/negate", Vector2.ZERO)
	doc.add_edge(v4, "result", neg, "v")
	_case("cast vec4→vec3 truncate", _finish(doc, neg, "result"), Vector3(-0.1, -0.2, -0.3))

	# vec3 into a colour input gets alpha 1
	doc = _doc()
	var v3 := _node(doc, "swizzle/append_vec3", {"x": 0.1, "y": 0.2, "z": 0.3})
	var col := doc.add_node("color/scale", Vector2.ZERO)
	doc.add_edge(v3, "result", col, "v")
	_case("cast vec3→color alpha 1", _finish(doc, col, "result"), Color(0.1, 0.2, 0.3, 1.0))

	# int parameter (default value 3) into a float input
	doc = _doc()
	var ip := doc.add_node("parameter/int", Vector2.ZERO)
	doc.get_node(ip).set_property("param_name", "count")
	doc.get_node(ip).set_property("default_value", "3")
	var half := _node(doc, "math/multiply", {"b": 0.5})
	doc.add_edge(ip, "value", half, "a")
	_case("cast int→float", _finish(doc, half, "result"), 1.5)

	# the same value through a subgraph (x → one_minus → y) twice: 1-(1-0.2) = 0.2
	var path := _inverter_subgraph()
	doc = _doc()
	var src := _node(doc, "math/add", {"a": 0.2})
	var sg1 := doc.add_node("utility/subgraph", Vector2.ZERO)
	doc.get_node(sg1).set_property("subgraph_path", path)
	var sg2 := doc.add_node("utility/subgraph", Vector2.ZERO)
	doc.get_node(sg2).set_property("subgraph_path", path)
	doc.add_edge(src, "result", sg1, "x")
	doc.add_edge(sg1, "y", sg2, "x")
	var sum := doc.add_node("math/add", Vector2.ZERO)
	doc.add_edge(sg2, "y", sum, "a")
	_case("subgraph chained twice", _finish(doc, sum, "result"), 0.2)

	# unconnected subgraph input uses the value typed on the Subgraph node
	doc = _doc()
	var sg3 := doc.add_node("utility/subgraph", Vector2.ZERO)
	doc.get_node(sg3).set_property("subgraph_path", path)
	doc.get_node(sg3).set_property("x", "0.4")
	var keep := doc.add_node("math/add", Vector2.ZERO)
	doc.add_edge(sg3, "y", keep, "a")
	_case("subgraph inline input", _finish(doc, keep, "result"), 0.6)

	# a vertex-stage value read in fragment through a varying
	doc = _doc()
	var vx := _node(doc, "math/add", {"a": 0.125, "b": 0.5})
	doc.get_node(vx).set_stage_scope("vertex")
	var fr := doc.add_node("math/one_minus", Vector2.ZERO)
	doc.get_node(fr).set_stage_scope("fragment")
	doc.add_edge(vx, "result", fr, "x")
	_case("vertex→fragment varying", _finish(doc, fr, "result"), 0.375)


## Presets dropped as they come (defaults only), over a 64x64 canvas.
func _preset_cases() -> void:
	var dir := PresetLibrary.PRESET_DIR
	# Dissolve: nothing dissolved at amount 0, everything at amount above 1.
	for amount in [["0.0", 1.0], ["1.5", 0.0]]:
		var d := _doc()
		var sg := d.add_node("utility/subgraph", Vector2.ZERO)
		d.get_node(sg).set_properties({"subgraph_path": dir.path_join("dissolve_edge.gssubgraph"), "amount": amount[0]})
		var st := await _stats_of(_finish(d, sg, "alpha"))
		_check("preset Dissolve Edge alpha mean amount=%s" % amount[0], st["mean"], amount[1])
	# [preset, output, min, max, channel]: water is judged on green, its main hue.
	for spec in [["water_ripples", "color", 0.0, 1.0, 1], ["flame", "alpha", 0.0, 1.0, 0],
			["hologram", "alpha", 0.0, 0.8, 0], ["flame", "color", 0.0, 1.0, 0]]:
		var d := _doc()
		var sg := d.add_node("utility/subgraph", Vector2.ZERO)
		d.get_node(sg).set_property("subgraph_path", dir.path_join(spec[0] + ".gssubgraph"))
		_expect_range("preset %s.%s" % spec.slice(0, 2), await _stats_of(_finish(d, sg, spec[1]), spec[4]), spec[2], spec[3])


## Nodes that only exist in 3D shaders, rendered unshaded (ALBEDO, three channels).
func _spatial_cases() -> void:
	await _spatial("effects/fresnel", {"normal": Vector3(0, 0, 1), "view": Vector3(0, 0, 1), "power": 5.0}, "result", 0.0)
	await _spatial("effects/fresnel", {"normal": Vector3(0, 0, 1), "view": Vector3(1, 0, 0), "power": 5.0}, "result", 1.0)
	var flat_normal := _image_texture(4, 4, [Color(0.5, 0.5, 1.0)], Image.FORMAT_RGBAF)
	await _spatial("texture/sample_normal", {"uv": Vector2(0.5, 0.5)}, "normal", Vector3(0, 0, 1), flat_normal)
	await _spatial("edge/normal", {"uv": Vector2(0.5, 0.5)}, "edge", 0.0, flat_normal)
	await _spatial("uv/parallax_offset", {"uv": Vector2(0.25, 0.75), "height": 1.0, "amplitude": 0.1,
			"view": Vector3(1, 0, 1)}, "result", Vector2(0.35, 0.75))


## Dither nodes are judged over many pixels: their mean must follow the input.
## Noises must stay in 0..1 and actually vary when left on their default UV.
func _statistical_cases() -> void:
	for id in ["noise/gradient", "noise/fbm", "effects/value_noise", "stylize/paper_grain"]:
		var doc := _doc()
		var n := doc.add_node(id, Vector2.ZERO)
		var out_port: String = _registry.get_definition(id).outputs[0]["id"]
		var st := await _stats_of(_finish(doc, n, out_port))
		_expect_range(id, st, 0.0, 1.0)
	var vdoc := _doc()
	var vor := vdoc.add_node("noise/voronoi", Vector2.ZERO)
	var vst := await _stats_of(_finish(vdoc, vor, "distance"))
	_expect_range("noise/voronoi.distance", vst, 0.0, 1.5)
	for id in ["noise/ridged", "noise/domain_warp"]:
		var d := _doc()
		var n := d.add_node(id, Vector2.ZERO)
		var port := "noise" if id == "noise/domain_warp" else "result"
		_expect_range(id, await _stats_of(_finish(d, n, port)), 0.0, 1.0)
	# 3D noise over the canvas: position built from UV (no world position in 2D).
	var d3 := _doc()
	var uv := d3.add_node("input/uv", Vector2.ZERO)
	var pos := d3.add_node("swizzle/vec2_append_z", Vector2.ZERO)
	d3.get_node(pos).set_property("z", "0.37")
	d3.add_edge(uv, "uv", pos, "v")
	var v3 := _node(d3, "noise/voronoi_3d", {"scale": 6.0})
	d3.add_edge(pos, "result", v3, "pos")
	_expect_range("noise/voronoi_3d.distance", await _stats_of(_finish(d3, v3, "distance")), 0.0, 1.5)
	await _preset_cases()
	for value in [0.25, 0.5, 0.75]:
		var doc := _doc()
		var d := _node(doc, "effects/dither", {"value": value})
		# Far from the origin, where float precision used to break the hash.
		var px := doc.add_node("input/frag_coord", Vector2.ZERO)
		var off := _node(doc, "vector2/add", {"b": Vector2(1000.0, 500.0)})
		doc.add_edge(px, "pos", off, "a")
		doc.add_edge(off, "result", d, "screen_pos")
		var st := await _stats_of(_finish(doc, d, "result"))
		_check("dither mean value=%s" % value, st["mean"], value, 0.05)
	for value in [0.25, 0.5, 0.75]:
		var doc := _doc()
		var d := _node(doc, "effects/bayer_dither", {"value": value, "spread": 1.0})
		var px := doc.add_node("input/frag_coord", Vector2.ZERO)
		doc.add_edge(px, "pos", d, "pixel")
		var st := await _stats_of(_finish(doc, d, "result"))
		_check("bayer dither mean value=%s" % value, st["mean"], value - 0.03125, 0.01)


# ---------------------------------------------------------------------------
# Graph building
# ---------------------------------------------------------------------------

## A case: node `id` with `inputs` typed inline, output `out` read back.
## `expect` null only checks that the node renders a finite value.
func _c(id: String, inputs: Dictionary, out: String, expect: Variant) -> void:
	var doc := _doc()
	var nid := _node(doc, id, inputs)
	_case("%s.%s %s" % [id, out, _short(inputs)], _finish(doc, nid, out), expect)


func _case(name: String, doc: ShaderGraphDocument, expect: Variant) -> void:
	_cases.append({"name": name, "doc": doc, "expect": expect})


func _doc() -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	doc.set_render_modes(["blend_disabled"])
	return doc


func _node(doc: ShaderGraphDocument, id: String, inputs: Dictionary) -> String:
	var nid := doc.add_node(id, Vector2.ZERO)
	for k in inputs:
		doc.get_node(nid).set_property(k, _glsl(inputs[k]))
	return nid


## Routes output `port` of `nid` to the canvas COLOR so all its components land in
## the pixel: floats in .r, vec2 in .rg, vec3 in .rgb, vec4/colour in .rgba.
func _finish(doc: ShaderGraphDocument, nid: String, port: String) -> ShaderGraphDocument:
	# Effective ports: a Custom Function's result type comes from its properties.
	var type := SGSTypes.ShaderType.FLOAT
	for p in SubgraphContract.get_output_ports(doc, doc.get_node(nid), _registry):
		if p["id"] == port:
			type = TypeSystem.get_base_type(p["type"])
	var out := doc.add_node("output/canvas_item", Vector2.ZERO)
	match type:
		SGSTypes.ShaderType.FLOAT:
			var v := doc.add_node("swizzle/append_vec4", Vector2.ZERO)
			doc.add_edge(nid, port, v, "x")
			doc.add_edge(v, "result", out, "color")
		SGSTypes.ShaderType.VEC2:
			var v := doc.add_node("swizzle/vec2_append_z", Vector2.ZERO)
			doc.add_edge(nid, port, v, "v")
			var c := doc.add_node("swizzle/vec3_append_w", Vector2.ZERO)
			doc.add_edge(v, "result", c, "v")
			doc.add_edge(c, "result", out, "color")
		SGSTypes.ShaderType.VEC3:
			var c := doc.add_node("swizzle/vec3_append_w", Vector2.ZERO)
			doc.add_edge(nid, port, c, "v")
			doc.add_edge(c, "result", out, "color")
		_:
			doc.add_edge(nid, port, out, "color")
	return doc


func _inverter_subgraph() -> String:
	var path := "user://sgs_values_inverter.gssubgraph"
	var sub := ShaderGraphDocument.new()
	sub.set_shader_domain("subgraph")
	var i := sub.add_node("subgraph/input", Vector2.ZERO)
	sub.get_node(i).set_properties({"input_name": "x", "input_type": "float", "port_id": "x"})
	var om := sub.add_node("math/one_minus", Vector2(200, 0))
	var o := sub.add_node("subgraph/output", Vector2(400, 0))
	sub.get_node(o).set_properties({"output_name": "y", "output_type": "float", "port_id": "y"})
	sub.add_edge(i, "value", om, "x")
	sub.add_edge(om, "result", o, "value")
	GraphSerializer.new().save(sub, path)
	return path


# ---------------------------------------------------------------------------
# Rendering and checking
# ---------------------------------------------------------------------------

func _render_batch(batch: Array) -> void:
	var vp := _viewport(Vector2i(GRID * CELL, GRID * CELL))
	var compiled: Array = []
	for i in batch.size():
		var result := ShaderGraphCompiler.new().compile_gd(batch[i]["doc"])
		if not result["success"]:
			_fail(batch[i]["name"], "compile error %s" % str(result["issues"]), batch[i]["expect"])
			compiled.append(false)
			continue
		compiled.append(true)
		var rect := _rect(result["shader_code"], Vector2(CELL, CELL))
		var textures: Dictionary = batch[i].get("textures", {})
		for k in textures:
			(rect.material as ShaderMaterial).set_shader_parameter(k, textures[k])
		rect.position = Vector2((i % GRID) * CELL, (i / GRID) * CELL)
		vp.add_child(rect)
	var img := await _capture(vp)
	for i in batch.size():
		if not compiled[i]:
			continue
		var px := img.get_pixel((i % GRID) * CELL, (i / GRID) * CELL)
		_check(batch[i]["name"], px, batch[i]["expect"])
	vp.queue_free()


## min / max / mean / standard deviation of one channel (red by default) over 64x64 pixels.
func _stats_of(doc: ShaderGraphDocument, channel := 0) -> Dictionary:
	var result := ShaderGraphCompiler.new().compile_gd(doc)
	if not result["success"]:
		_fail("statistical", "compile error %s" % str(result["issues"]), null)
		return {"min": NAN, "max": NAN, "mean": NAN, "std": 0.0}
	var vp := _viewport(Vector2i(64, 64))
	vp.add_child(_rect(result["shader_code"], Vector2(64, 64)))
	var img := await _capture(vp)
	var total := 0.0
	var total_sq := 0.0
	var lo := INF
	var hi := -INF
	for y in 64:
		for x in 64:
			var v: float = img.get_pixel(x, y)[channel]
			total += v
			total_sq += v * v
			lo = minf(lo, v)
			hi = maxf(hi, v)
	vp.queue_free()
	var mean := total / 4096.0
	return {"min": lo, "max": hi, "mean": mean, "std": sqrt(maxf(total_sq / 4096.0 - mean * mean, 0.0))}


func _expect_range(name: String, st: Dictionary, lo: float, hi: float) -> void:
	_checked += 1
	if is_nan(st["mean"]) or st["min"] < lo - TOL or st["max"] > hi + TOL:
		_fail(name + " range", "[%s, %s]" % [st["min"], st["max"]], "[%s, %s]" % [lo, hi])
	elif st["std"] < 0.02:
		_fail(name + " varies over UV", "std %s" % st["std"], "a pattern, not a constant")


## Renders one case in a spatial (unshaded) shader and checks ALBEDO.
func _spatial(id: String, inputs: Dictionary, out: String, expect: Variant,
		texture: Texture2D = null) -> void:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("spatial")
	doc.set_render_modes(["unshaded"])
	var nid := _node(doc, id, inputs)
	if texture != null:
		var tp := doc.add_node("parameter/texture2d", Vector2.ZERO)
		doc.get_node(tp).set_property("param_name", "tex")
		doc.add_edge(tp, "value", nid, "tex")
	var o := doc.add_node("output/spatial", Vector2.ZERO)
	var def := _registry.get_definition(id)
	if TypeSystem.get_base_type(def.get_output_type(out)) == SGSTypes.ShaderType.VEC2:
		var v := doc.add_node("swizzle/vec2_append_z", Vector2.ZERO)
		doc.add_edge(nid, out, v, "v")
		doc.add_edge(v, "result", o, "albedo")
	else:
		doc.add_edge(nid, out, o, "albedo")
	var name := "%s.%s %s [spatial]" % [id, out, _short(inputs)]
	var result := ShaderGraphCompiler.new().compile_gd(doc)
	if not result["success"]:
		_fail(name, "compile error %s" % str(result["issues"]), expect)
		return
	var vp := _viewport(Vector2i(4, 4))
	vp.own_world_3d = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.position = Vector3(0, 0, 2)
	vp.add_child(cam)
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4, 4)
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = result["shader_code"]
	mat.shader = sh
	if texture != null:
		mat.set_shader_parameter("tex", texture)
	mi.material_override = mat
	vp.add_child(mi)
	var img := await _capture(vp)
	var px := img.get_pixel(2, 2)
	var n := _components(expect).size()
	_check(name, px, expect if n < 4 else expect)
	vp.queue_free()


func _viewport(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.use_hdr_2d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	return vp


func _rect(code: String, size: Vector2) -> ColorRect:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var rect := ColorRect.new()
	rect.size = size
	rect.material = mat
	return rect


func _capture(vp: SubViewport) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _check(name: String, got: Variant, expect: Variant, tol := TOL) -> void:
	_checked += 1
	if expect == null:
		var c := got as Color
		if is_nan(c.r) or is_inf(c.r):
			_fail(name, got, "a finite value")
		return
	var g: Array = _components(got)
	var e: Array = _components(expect)
	for k in e.size():
		if is_nan(g[k]) or absf(g[k] - e[k]) > tol + tol * absf(e[k]):
			_fail(name, _fmt(got, e.size()), expect)
			return


func _components(v: Variant) -> Array:
	match typeof(v):
		TYPE_FLOAT, TYPE_INT: return [float(v)]
		TYPE_VECTOR2: return [v.x, v.y]
		TYPE_VECTOR3: return [v.x, v.y, v.z]
		TYPE_VECTOR4: return [v.x, v.y, v.z, v.w]
		TYPE_COLOR: return [v.r, v.g, v.b, v.a]
	return []


func _fmt(c: Variant, n: int) -> String:
	if typeof(c) != TYPE_COLOR:
		return str(c)
	return str([c.r, c.g, c.b, c.a].slice(0, n))


func _fail(name: String, got: Variant, expect: Variant) -> void:
	_failed += 1
	printerr("@@FAIL %s got %s expected %s" % [name, str(got), str(expect)])


func _glsl(v: Variant) -> String:
	match typeof(v):
		TYPE_FLOAT, TYPE_INT: return "%.6f" % float(v)
		TYPE_VECTOR2: return "vec2(%.6f, %.6f)" % [v.x, v.y]
		TYPE_VECTOR3: return "vec3(%.6f, %.6f, %.6f)" % [v.x, v.y, v.z]
		TYPE_VECTOR4: return "vec4(%.6f, %.6f, %.6f, %.6f)" % [v.x, v.y, v.z, v.w]
		TYPE_COLOR: return "vec4(%.6f, %.6f, %.6f, %.6f)" % [v.r, v.g, v.b, v.a]
	return str(v)


func _short(inputs: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in inputs:
		parts.append("%s=%s" % [k, str(inputs[k])])
	return "(" + ", ".join(parts) + ")"
