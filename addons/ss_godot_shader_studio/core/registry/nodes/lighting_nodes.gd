## Custom lighting: light() built-ins, light outputs, and lighting-model helpers.
##
## Nodes pinned to STAGE_LIGHT make the compiler emit a `light()` function. Godot
## runs light() once per light, and the presence of light() replaces the built-in
## lighting model, so a graph that uses these nodes owns its whole lighting.
class_name LightingNodes

## Quantizes [0, 1] into `steps` evenly spaced tones (at least two: shadow and
## light). `softness` widens the transition at the top of each band.
const _H_TOON_BAND := \
"""float _sgs_toon_band(float value, float steps, float softness) {
	float n = max(floor(steps), 2.0);
	float x = clamp(value, 0.0, 1.0) * n;
	float i = min(floor(x), n - 1.0);
	float w = clamp(softness, 0.0001, 1.0);
	float up = i < n - 1.0 ? smoothstep(1.0 - w, 1.0, x - i) : 0.0;
	return (i + up) / (n - 1.0);
}"""


static func register(r: NodeRegistry) -> void:
	_register_spatial_light(r)
	_register_canvas_light(r)
	_register_models(r)


static func _def(id: String, name: String, cat: String,
		keywords: Array, inputs: Array, outputs: Array,
		template: String, stage: int, domain: int,
		helpers: Array[String] = []) -> ShaderNodeDefinition:
	var d := ShaderNodeDefinition.new()
	d.id                = id
	d.display_name      = name
	d.category          = cat
	d.keywords          = keywords
	d.inputs            = inputs
	d.outputs           = outputs
	d.compiler_template = template
	d.stage_support     = stage
	d.domain_support    = domain
	d.helper_functions  = helpers
	return d


static func _p(id: String, name: String, type: int,
		default: Variant = null, optional: bool = false) -> Dictionary:
	return {"id": id, "name": name, "type": type, "default": default, "optional": optional}


# ---- Spatial light() ----

static func _register_spatial_light(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes
	var L := S.STAGE_LIGHT
	var D := S.DOMAIN_SPATIAL

	r.register_definition(_def("light/direction", "Light Direction", "Lighting",
		["light direction","light vector","L","sun direction"],
		[], [_p("dir","Direction",T.VEC3)],
		"vec3 {dir} = LIGHT;", L, D))

	r.register_definition(_def("light/color", "Light Color", "Lighting",
		["light color","light colour","light energy"],
		[], [_p("color","Color",T.VEC3)],
		"vec3 {color} = LIGHT_COLOR / PI;", L, D))

	r.register_definition(_def("light/attenuation", "Light Attenuation", "Lighting",
		["attenuation","shadow","falloff","light shadow"],
		[], [_p("value","Attenuation",T.FLOAT)],
		"float {value} = ATTENUATION;", L, D))

	r.register_definition(_def("light/is_directional", "Is Directional Light", "Lighting",
		["directional","sun","is directional"],
		[], [_p("value","Is Directional",T.FLOAT)],
		"float {value} = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;", L, D))

	r.register_definition(_def("light/specular_amount", "Specular Amount", "Lighting",
		["specular amount","light specular"],
		[], [_p("value","Amount",T.FLOAT)],
		"float {value} = SPECULAR_AMOUNT;", L, D))

	r.register_definition(_def("light/normal", "Light Normal", "Lighting",
		["normal","light normal","surface normal"],
		[], [_p("normal","Normal",T.VEC3)],
		"vec3 {normal} = NORMAL;", L, D))

	r.register_definition(_def("light/view", "Light View", "Lighting",
		["view","view direction","eye vector","V"],
		[], [_p("view","View",T.VEC3)],
		"vec3 {view} = VIEW;", L, D))

	r.register_definition(_def("light/surface", "Surface (Light)", "Lighting",
		["albedo","roughness","metallic","surface in light","backlight"],
		[], [_p("albedo","Albedo",T.VEC3), _p("roughness","Roughness",T.FLOAT),
			_p("metallic","Metallic",T.FLOAT), _p("backlight","Backlight",T.VEC3)],
		"vec3 {albedo} = ALBEDO;\nfloat {roughness} = ROUGHNESS;\nfloat {metallic} = METALLIC;\nvec3 {backlight} = BACKLIGHT;",
		L, D))

	r.register_definition(_def("output/light", "Light Output", "Output",
		["light output","custom lighting","diffuse light","specular light","toon"],
		[_p("diffuse","Diffuse",T.VEC3,null,true), _p("specular","Specular",T.VEC3,null,true),
			_p("alpha","Alpha",T.FLOAT,null,true)],
		[],
		"DIFFUSE_LIGHT += {diffuse};\nSPECULAR_LIGHT += {specular};\nALPHA = {alpha};", L, D))


# ---- Canvas item light() ----

static func _register_canvas_light(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes
	var L := S.STAGE_LIGHT
	var D := S.DOMAIN_CANVAS_ITEM

	# LIGHT_COLOR already includes the PointLight2D texture; its falloff usually lives
	# in alpha, so the "Color × Energy" output folds alpha in.
	r.register_definition(_def("light2d/color", "Light2D Color", "Lighting",
		["light color","light2d","2d light","falloff"],
		[], [_p("color","Color",T.COLOR), _p("energy","Energy",T.FLOAT), _p("light","Color × Energy",T.VEC3)],
		"vec4 {color} = LIGHT_COLOR;\nfloat {energy} = LIGHT_ENERGY;\nvec3 {light} = LIGHT_COLOR.rgb * LIGHT_COLOR.a * LIGHT_ENERGY;", L, D))

	r.register_definition(_def("light2d/direction", "Light2D Direction", "Lighting",
		["light direction","light2d direction","2d light vector"],
		[], [_p("dir","Direction",T.VEC3)],
		"vec3 {dir} = LIGHT_DIRECTION;", L, D))

	r.register_definition(_def("light2d/position", "Light2D Position", "Lighting",
		["light position","light2d position","point light"],
		[], [_p("pos","Position",T.VEC3), _p("is_directional","Is Directional",T.FLOAT)],
		"vec3 {pos} = LIGHT_POSITION;\nfloat {is_directional} = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;", L, D))

	# LIGHT is write-only in canvas light(); the surface colour comes from COLOR.
	r.register_definition(_def("light2d/surface", "Surface (Light2D)", "Lighting",
		["normal","color","light vertex","2d surface"],
		[], [_p("normal","Normal",T.VEC3), _p("color","Color",T.COLOR), _p("vertex","Light Vertex",T.VEC3)],
		"vec3 {normal} = NORMAL;\nvec4 {color} = COLOR;\nvec3 {vertex} = LIGHT_VERTEX;",
		L, D))

	r.register_definition(_def("output/canvas_light", "Light2D Output", "Output",
		["light output","2d light output","canvas light","toon 2d"],
		[_p("light","Light",T.COLOR,null,true), _p("shadow_modulate","Shadow Modulate",T.COLOR,null,true)],
		[],
		"LIGHT = {light};\nSHADOW_MODULATE = {shadow_modulate};", L, D))


# ---- Lighting models (any stage, any domain) ----

static func _register_models(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("lighting/lambert", "Lambert", "Lighting",
		["lambert","n dot l","ndotl","diffuse"],
		[_p("normal","Normal",T.VEC3), _p("light","Light Dir",T.VEC3)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = max(dot(normalize({normal}), normalize({light})), 0.0);",
		S.STAGE_ANY, S.DOMAIN_ALL))

	r.register_definition(_def("lighting/half_lambert", "Half Lambert", "Lighting",
		["half lambert","wrap lighting","soft diffuse","valve"],
		[_p("normal","Normal",T.VEC3), _p("light","Light Dir",T.VEC3)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = dot(normalize({normal}), normalize({light})) * 0.5 + 0.5;",
		S.STAGE_ANY, S.DOMAIN_ALL))

	r.register_definition(_def("lighting/toon_band", "Toon Band", "Lighting",
		["toon","cel","bands","stepped ramp","smooth steps","anime"],
		[_p("value","Value",T.FLOAT,0.5), _p("steps","Tones",T.FLOAT,2.0),
			_p("softness","Softness",T.FLOAT,0.05)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = _sgs_toon_band({value}, {steps}, {softness});",
		S.STAGE_ANY, S.DOMAIN_ALL, [_H_TOON_BAND]))

	r.register_definition(_def("lighting/blinn_phong", "Blinn-Phong Specular", "Lighting",
		["blinn","phong","specular","highlight","shininess"],
		[_p("normal","Normal",T.VEC3), _p("light","Light Dir",T.VEC3), _p("view","View",T.VEC3),
			_p("shininess","Shininess",T.FLOAT,32.0)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = pow(max(dot(normalize({normal}), normalize(normalize({light}) + normalize({view}))), 0.0), {shininess});",
		S.STAGE_ANY, S.DOMAIN_ALL))
