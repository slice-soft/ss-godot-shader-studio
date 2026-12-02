## Catalog of Godot 4 `render_mode` flags per shader-graph domain.
##
## Modes are grouped; a group marked exclusive allows at most one of its modes
## (Godot rejects e.g. `cull_back, cull_front` together).
class_name SGSRenderModes

const _SPATIAL := [
	{"group": "Blend", "exclusive": true,
		"modes": ["blend_mix", "blend_add", "blend_sub", "blend_mul", "blend_premul_alpha"]},
	{"group": "Depth Draw", "exclusive": true,
		"modes": ["depth_draw_opaque", "depth_draw_always", "depth_draw_never"]},
	{"group": "Cull", "exclusive": true,
		"modes": ["cull_back", "cull_front", "cull_disabled"]},
	{"group": "Diffuse", "exclusive": true,
		"modes": ["diffuse_burley", "diffuse_lambert", "diffuse_lambert_wrap", "diffuse_toon"]},
	{"group": "Specular", "exclusive": true,
		"modes": ["specular_schlick_ggx", "specular_toon", "specular_disabled"]},
	{"group": "Alpha", "exclusive": true,
		"modes": ["alpha_to_coverage", "alpha_to_coverage_and_one"]},
	{"group": "Lighting", "exclusive": false,
		"modes": ["unshaded", "vertex_lighting", "shadows_disabled", "ambient_light_disabled",
			"shadow_to_opacity", "fog_disabled", "sss_mode_skin"]},
	{"group": "Depth", "exclusive": false,
		"modes": ["depth_prepass_alpha", "depth_test_disabled"]},
	{"group": "Vertex", "exclusive": false,
		"modes": ["skip_vertex_transform", "world_vertex_coords", "ensure_correct_normals",
			"particle_trails"]},
	{"group": "Debug", "exclusive": false,
		"modes": ["wireframe", "debug_shadow_splits"]},
]

const _CANVAS_ITEM := [
	{"group": "Blend", "exclusive": true,
		"modes": ["blend_mix", "blend_add", "blend_sub", "blend_mul", "blend_premul_alpha",
			"blend_disabled"]},
	{"group": "Lighting", "exclusive": true,
		"modes": ["unshaded", "light_only"]},
	{"group": "Vertex", "exclusive": false,
		"modes": ["skip_vertex_transform", "world_vertex_coords"]},
]

const _PARTICLES := [
	{"group": "Particles", "exclusive": false,
		"modes": ["keep_data", "disable_force", "disable_velocity", "collision_use_scale"]},
]

const _SKY := [
	{"group": "Sky", "exclusive": false,
		"modes": ["use_half_res_pass", "use_quarter_res_pass", "disable_fog"]},
]


## Groups available for a domain: [{group, exclusive, modes}]. Empty for fog/subgraph.
static func groups_for_domain(domain: String) -> Array:
	match domain:
		"spatial":
			return _SPATIAL
		"canvas_item", "fullscreen":
			return _CANVAS_ITEM
		"particles":
			return _PARTICLES
		"sky":
			return _SKY
	return []


static func modes_for_domain(domain: String) -> Array:
	var out: Array = []
	for g in groups_for_domain(domain):
		out.append_array(g["modes"])
	return out


static func group_of(domain: String, mode: String) -> Dictionary:
	for g in groups_for_domain(domain):
		if (g["modes"] as Array).has(mode):
			return g
	return {}


## Returns `modes` with `mode` added; other members of an exclusive group are removed.
static func with_mode(domain: String, modes: Array, mode: String) -> Array:
	var out: Array = modes.duplicate()
	var g := group_of(domain, mode)
	if g.get("exclusive", false):
		for other in g["modes"]:
			out.erase(other)
	if not out.has(mode):
		out.append(mode)
	return out


## Keeps only modes valid for `domain`, without duplicates, in their original order.
static func filter_for_domain(domain: String, modes: Array) -> Array:
	var valid := modes_for_domain(domain)
	var out: Array = []
	for m in modes:
		if valid.has(m) and not out.has(m):
			out.append(m)
	return out


## Validation issues as {severity, message, code}: unknown mode (E050), two modes of
## one exclusive group (E051).
static func validate(domain: String, modes: Array) -> Array:
	var issues: Array = []
	if domain == "subgraph":
		if not modes.is_empty():
			issues.append({"severity": 2, "code": "E050",
				"message": "Subgraphs cannot declare render modes."})
		return issues
	var valid := modes_for_domain(domain)
	var seen_group: Dictionary = {}
	for m in modes:
		var mode := str(m)
		if not valid.has(mode):
			issues.append({"severity": 2, "code": "E050",
				"message": "Render mode '%s' is not available in '%s' shaders." % [mode, domain]})
			continue
		var g := group_of(domain, mode)
		if g.get("exclusive", false):
			var gname: String = g["group"]
			if seen_group.has(gname) and seen_group[gname] != mode:
				issues.append({"severity": 2, "code": "E051",
					"message": "Render modes '%s' and '%s' conflict (%s)." % [seen_group[gname], mode, gname]})
			else:
				seen_group[gname] = mode
	return issues
