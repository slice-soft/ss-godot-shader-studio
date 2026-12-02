## What an unconnected input means when the user typed no value for it.
##
## Two kinds of defaults, applied to the registered definitions by
## StdlibRegistration:
##
##   value    a constant (vectors included): tiling (1, 1), rotation centre (0.5, 0.5),
##            identity channel-mixer rows...
##   builtin  a Godot built-in read in place of the wire, like Godot's visual shaders
##            and Unity's graphs do: a texture's UV input samples with the mesh UV,
##            a fresnel uses the surface normal and view direction.
##
## A builtin is only used where Godot provides it (see BUILTINS); elsewhere the port
## falls back to zero, as before. Ports whose type is itself semantic (UV, Normal,
## View Direction, World Position, Time) get the matching builtin automatically.
class_name PortDefaults

## builtin name -> {domain: {stage: GLSL expression}}
const BUILTINS := {
	"UV": {
		"spatial": {"vertex": "UV", "fragment": "UV"},
		"canvas_item": {"vertex": "UV", "fragment": "UV"},
		"fullscreen": {"vertex": "UV", "fragment": "UV"},
	},
	"SCREEN_UV": {
		"spatial": {"fragment": "SCREEN_UV"},
		"canvas_item": {"fragment": "SCREEN_UV"},
		"fullscreen": {"fragment": "SCREEN_UV"},
	},
	"FRAGCOORD": {
		"spatial": {"fragment": "FRAGCOORD.xy"},
		"canvas_item": {"fragment": "FRAGCOORD.xy"},
		"fullscreen": {"fragment": "FRAGCOORD.xy"},
	},
	"NORMAL": {
		"spatial": {"vertex": "NORMAL", "fragment": "NORMAL", "light": "NORMAL"},
	},
	"VIEW": {
		"spatial": {"fragment": "VIEW", "light": "VIEW"},
	},
	"LIGHT": {
		"spatial": {"light": "LIGHT"},
	},
	"WORLD_POSITION": {
		"spatial": {
			"vertex": "(MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz",
			"fragment": "(INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz",
		},
	},
	"TIME": {
		"spatial": {"vertex": "TIME", "fragment": "TIME", "light": "TIME"},
		"canvas_item": {"vertex": "TIME", "fragment": "TIME", "light": "TIME"},
		"fullscreen": {"vertex": "TIME", "fragment": "TIME"},
		"particles": {"vertex": "TIME", "fragment": "TIME"},
		"sky": {"fragment": "TIME"},
		"fog": {"fragment": "TIME"},
	},
}

## Semantic port types and the builtin they stand for.
const TYPE_BUILTINS := {
	SGSTypes.ShaderType.UV: "UV",
	SGSTypes.ShaderType.SCREEN_UV: "SCREEN_UV",
	SGSTypes.ShaderType.NORMAL: "NORMAL",
	SGSTypes.ShaderType.VIEW_DIRECTION: "VIEW",
	SGSTypes.ShaderType.LIGHT_DIRECTION: "LIGHT",
	SGSTypes.ShaderType.WORLD_POSITION: "WORLD_POSITION",
	SGSTypes.ShaderType.TIME: "TIME",
}

## node id -> {port id: builtin name}, for plain vec2/vec3 ports.
const PORT_BUILTINS := {
	"noise/gradient": {"uv": "UV"},
	"noise/fbm": {"uv": "UV"},
	"noise/voronoi": {"uv": "UV"},
	"noise/gradient_3d": {"pos": "WORLD_POSITION"},
	"noise/fbm_3d": {"pos": "WORLD_POSITION"},
	"noise/voronoi_3d": {"pos": "WORLD_POSITION"},
	"noise/ridged": {"uv": "UV"},
	"noise/domain_warp": {"uv": "UV"},
	"stylize/paper_grain": {"uv": "UV"},
	"stylize/uv_wobble": {"uv": "UV"},
	"uv/pixelate": {"uv": "UV"},
	"edge/depth": {"uv": "SCREEN_UV"},
	"edge/normal": {"uv": "SCREEN_UV"},
	"edge/sobel": {"uv": "SCREEN_UV"},
	"edge/sprite_outline": {"uv": "UV"},
	"filter/blur": {"uv": "SCREEN_UV"},
	"filter/kuwahara": {"uv": "SCREEN_UV"},
	"screen/linear_depth": {"uv": "SCREEN_UV"},
	"effects/dither": {"screen_pos": "FRAGCOORD"},
	"effects/bayer_dither": {"pixel": "FRAGCOORD"},
	"effects/fresnel": {"normal": "NORMAL", "view": "VIEW"},
	"effects/triplanar": {"world_pos": "WORLD_POSITION", "normal": "NORMAL"},
	"uv/spherical": {"normal": "NORMAL", "view": "VIEW"},
	"uv/parallax_offset": {"view": "VIEW"},
	"lighting/lambert": {"normal": "NORMAL", "light": "LIGHT"},
	"lighting/half_lambert": {"normal": "NORMAL", "light": "LIGHT"},
	"lighting/blinn_phong": {"normal": "NORMAL", "light": "LIGHT", "view": "VIEW"},
}

## node id -> {port id: constant}, for ports whose zero default is useless.
const PORT_VALUES := {
	"uv/tiling_offset": {"tiling": Vector2(1.0, 1.0)},
	"uv/rotator": {"center": Vector2(0.5, 0.5)},
	"uv/polar_coordinates": {"center": Vector2(0.5, 0.5)},
	"uv/radial_shear": {"center": Vector2(0.5, 0.5)},
	"image/channel_mixer": {
		"r_weights": Vector3(1.0, 0.0, 0.0),
		"g_weights": Vector3(0.0, 1.0, 0.0),
		"b_weights": Vector3(0.0, 0.0, 1.0),
	},
	"color/blend": {"a": Color(1.0, 1.0, 1.0, 1.0), "b": Color(1.0, 1.0, 1.0, 1.0)},
	"image/palette_4": {
		"c0": Color(0.0, 0.0, 0.0, 1.0),
		"c1": Color(0.333, 0.333, 0.333, 1.0),
		"c2": Color(0.667, 0.667, 0.667, 1.0),
		"c3": Color(1.0, 1.0, 1.0, 1.0),
	},
}


static func apply(registry: NodeRegistry) -> void:
	for id in PORT_BUILTINS:
		var def := registry.get_definition(id)
		if def == null:
			continue
		for port in def.inputs:
			if (PORT_BUILTINS[id] as Dictionary).has(port["id"]):
				port["builtin"] = PORT_BUILTINS[id][port["id"]]
	for id in PORT_VALUES:
		var def := registry.get_definition(id)
		if def == null:
			continue
		for port in def.inputs:
			if (PORT_VALUES[id] as Dictionary).has(port["id"]):
				port["default"] = PORT_VALUES[id][port["id"]]


## The builtin an unconnected `port` reads in `domain`/`stage`, or "" if none.
static func builtin_expression(port: Dictionary, domain: String, stage: String) -> String:
	var name: String = port.get("builtin", TYPE_BUILTINS.get(int(port["type"]), ""))
	if name.is_empty():
		return ""
	return str(BUILTINS.get(name, {}).get(domain, {}).get(stage, ""))


## GLSL literal for a constant default of a port of GLSL type `glsl_type`
## ("" when the value has no literal form).
static func literal(value: Variant, glsl_type: String) -> String:
	match typeof(value):
		TYPE_FLOAT, TYPE_INT:
			# A bare scalar: vector templates wrap their inputs (vec3({a})).
			return _num(float(value))
		TYPE_VECTOR2:
			return "vec2(%s, %s)" % [_num(value.x), _num(value.y)]
		TYPE_VECTOR3:
			return "vec3(%s, %s, %s)" % [_num(value.x), _num(value.y), _num(value.z)]
		TYPE_VECTOR4:
			return "vec4(%s, %s, %s, %s)" % [_num(value.x), _num(value.y), _num(value.z), _num(value.w)]
		TYPE_COLOR:
			var c: Color = value
			if glsl_type == "vec3":
				return "vec3(%s, %s, %s)" % [_num(c.r), _num(c.g), _num(c.b)]
			return "vec4(%s, %s, %s, %s)" % [_num(c.r), _num(c.g), _num(c.b), _num(c.a)]
	return ""


static func _num(v: float) -> String:
	return "%.1f" % v if v == int(v) else str(v)
