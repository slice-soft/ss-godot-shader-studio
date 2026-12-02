## Validates a ShaderGraphDocument against the registry.
## Returns a Dictionary: {"success": bool, "issues": Array[Dictionary]}
## Each issue: {"severity": int, "node_id": String, "port_id": String, "message": String, "code": String}
class_name ValidationEngine

const SubgraphContract = preload("res://addons/ss_godot_shader_studio/core/graph/subgraph_contract.gd")


func validate(doc: ShaderGraphDocument, registry: NodeRegistry) -> Dictionary:
	# Reroutes are wiring only: check the edges they stand for (source → consumer).
	doc = doc.without_reroutes()
	var issues: Array = []
	_pass_structural(doc, registry, issues)
	if _has_errors(issues):
		return {"success": false, "issues": issues}
	_pass_subgraphs(doc, issues)
	if _has_errors(issues):
		return {"success": false, "issues": issues}
	_pass_typing(doc, registry, issues)
	if _has_errors(issues):
		return {"success": false, "issues": issues}
	_pass_cycles(doc, issues)
	# Stage placement, wiring inside subgraphs and texture inputs are checked on the
	# graph the compiler really builds, with subgraphs inlined. Issues found on an
	# inlined node are reported on the Subgraph node that holds it.
	var flat := SubgraphFlattener.flatten(doc) if SubgraphFlattener.has_subgraphs(doc) else doc
	var flat_issues: Array = []
	if flat != doc:
		_pass_typing(flat, registry, flat_issues)
	_pass_stage(flat, registry, flat_issues)
	_pass_required_samplers(flat, registry, flat_issues)
	_pass_parameters(flat, flat_issues)
	_merge_flat_issues(issues, flat_issues)
	_pass_outputs(doc, registry, issues)
	_pass_render_modes(doc, issues)
	return {"success": not _has_errors(issues), "issues": issues}


func _merge_flat_issues(issues: Array, flat_issues: Array) -> void:
	for issue in flat_issues:
		var node_id: String = issue["node_id"]
		var outer := SubgraphFlattener.outer_node_id(node_id)
		if outer != node_id:
			issue = issue.duplicate()
			issue["node_id"] = outer
			issue["port_id"] = ""
			issue["message"] = "Inside subgraph: " + str(issue["message"])
		if not issues.has(issue):
			issues.append(issue)


func _has_errors(issues: Array) -> bool:
	for i in issues:
		if i["severity"] == 2:  # ERROR
			return true
	return false


func _issue(severity: int, node_id: String, port_id: String,
		message: String, code: String) -> Dictionary:
	return {"severity": severity, "node_id": node_id, "port_id": port_id,
			"message": message, "code": code}


func _effective_inputs(
		doc: ShaderGraphDocument,
		node: ShaderGraphNodeInstance,
		registry: NodeRegistry) -> Array:
	return SubgraphContract.get_input_ports(doc, node, registry)


func _effective_outputs(
		doc: ShaderGraphDocument,
		node: ShaderGraphNodeInstance,
		registry: NodeRegistry) -> Array:
	return SubgraphContract.get_output_ports(doc, node, registry)


func _port_ids(ports: Array) -> Array:
	var ids := []
	for port in ports:
		ids.append(port["id"])
	return ids


func _port_type(ports: Array, port_id: String) -> int:
	for port in ports:
		if port["id"] == port_id:
			return port["type"]
	return SGSTypes.ShaderType.VOID


func _domain_flag(domain: String) -> int:
	match domain:
		"spatial":
			return SGSTypes.DOMAIN_SPATIAL
		"canvas_item":
			return SGSTypes.DOMAIN_CANVAS_ITEM
		"particles":
			return SGSTypes.DOMAIN_PARTICLES
		"sky":
			return SGSTypes.DOMAIN_SKY
		"fog":
			return SGSTypes.DOMAIN_FOG
		"fullscreen":
			return SGSTypes.DOMAIN_FULLSCREEN
		"subgraph":
			return SGSTypes.DOMAIN_ALL
		_:
			return 0


func _supports_stage_varyings(domain: String) -> bool:
	return domain == "spatial" or domain == "canvas_item" or domain == "fullscreen"


# ---- Pass 1: Structural ----

func _pass_structural(doc: ShaderGraphDocument, registry: NodeRegistry, issues: Array) -> void:
	var nodes := doc.get_all_nodes()
	var edges := doc.get_all_edges()
	var node_ids := {}

	for n in nodes:
		var node := n as ShaderGraphNodeInstance
		if node == null:
			issues.append(_issue(2, "", "", "Null node in document", "E001"))
			continue
		if node_ids.has(node.id):
			issues.append(_issue(2, node.id, "", "Duplicate node id: %s" % node.id, "E002"))
		node_ids[node.id] = true
		if registry.get_definition(node.definition_id) == null:
			issues.append(_issue(2, node.id, "", "Unknown definition_id: '%s'" % node.definition_id, "E003"))

	var edge_ids := {}
	for e in edges:
		var edge := e as ShaderGraphEdge
		if edge == null:
			issues.append(_issue(2, "", "", "Null edge in document", "E004"))
			continue
		if edge_ids.has(edge.id):
			issues.append(_issue(2, "", "", "Duplicate edge id: %s" % edge.id, "E005"))
		edge_ids[edge.id] = true
		if not node_ids.has(edge.from_node_id):
			issues.append(_issue(2, "", "", "Edge from_node_id references unknown node: %s" % edge.from_node_id, "E006"))
		if not node_ids.has(edge.to_node_id):
			issues.append(_issue(2, "", "", "Edge to_node_id references unknown node: %s" % edge.to_node_id, "E007"))

		if _has_errors(issues):
			continue
		var from_node := doc.get_node(edge.from_node_id)
		var to_node := doc.get_node(edge.to_node_id)
		var from_ports := _effective_outputs(doc, from_node, registry)
		var to_ports := _effective_inputs(doc, to_node, registry)
		if edge.from_port_id not in _port_ids(from_ports):
			issues.append(_issue(2, edge.from_node_id, edge.from_port_id,
				"Edge references unknown output port '%s'" % edge.from_port_id, "E008"))
		if edge.to_port_id not in _port_ids(to_ports):
			issues.append(_issue(2, edge.to_node_id, edge.to_port_id,
				"Edge references unknown input port '%s'" % edge.to_port_id, "E009"))


func _pass_subgraphs(doc: ShaderGraphDocument, issues: Array) -> void:
	var seen_inputs: Dictionary = {}
	var seen_outputs: Dictionary = {}

	for entry in doc.get_all_nodes():
		var node := entry as ShaderGraphNodeInstance
		if node == null:
			continue

		if node.definition_id == "utility/subgraph":
			var sg_path := str(node.get_property("subgraph_path")) \
					if node.get_property("subgraph_path") != null else ""
			if sg_path.is_empty():
				issues.append(_issue(2, node.id, "subgraph_path",
					"Subgraph node requires a .gssubgraph source path.", "E040"))
				continue
			var contract := SubgraphContract.load_contract_from_path(sg_path)
			if contract.get("valid", false):
				continue
			match contract.get("error", ""):
				"missing_file":
					issues.append(_issue(2, node.id, "subgraph_path",
						"Subgraph file was not found: %s" % sg_path, "E041"))
				"wrong_domain":
					issues.append(_issue(2, node.id, "subgraph_path",
						"Referenced file is not a subgraph: %s" % contract.get("resolved_path", sg_path), "E042"))
				_:
					issues.append(_issue(2, node.id, "subgraph_path",
						"Subgraph file could not be loaded: %s" % sg_path, "E043"))

		if doc.get_shader_domain() != "subgraph":
			continue

		if node.definition_id == "subgraph/input":
			var input_name := str(node.get_property("input_name")) if node.get_property("input_name") != null else ""
			input_name = input_name.strip_edges()
			if input_name.is_empty():
				issues.append(_issue(2, node.id, "input_name",
					"Subgraph input nodes need a visible input_name.", "E044"))
			elif seen_inputs.has(input_name):
				issues.append(_issue(2, node.id, "input_name",
					"Duplicate subgraph input name '%s'." % input_name, "E045"))
			else:
				seen_inputs[input_name] = true

			var raw_input_type := str(node.get_property("input_type")) if node.get_property("input_type") != null else ""
			if not SubgraphContract.raw_type_name_is_supported(raw_input_type):
				issues.append(_issue(2, node.id, "input_type",
					"Unsupported subgraph input type '%s'." % raw_input_type, "E046"))

		elif node.definition_id == "subgraph/output":
			var output_name := str(node.get_property("output_name")) if node.get_property("output_name") != null else ""
			output_name = output_name.strip_edges()
			if output_name.is_empty():
				issues.append(_issue(2, node.id, "output_name",
					"Subgraph output nodes need a visible output_name.", "E047"))
			elif seen_outputs.has(output_name):
				issues.append(_issue(2, node.id, "output_name",
					"Duplicate subgraph output name '%s'." % output_name, "E048"))
			else:
				seen_outputs[output_name] = true

			var raw_output_type := str(node.get_property("output_type")) if node.get_property("output_type") != null else ""
			if not SubgraphContract.raw_type_name_is_supported(raw_output_type):
				issues.append(_issue(2, node.id, "output_type",
					"Unsupported subgraph output type '%s'." % raw_output_type, "E049"))


# ---- Pass 2: Typing ----

func _pass_typing(doc: ShaderGraphDocument, registry: NodeRegistry, issues: Array) -> void:
	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		var from_node := doc.get_node(edge.from_node_id)
		var to_node   := doc.get_node(edge.to_node_id)
		if from_node == null or to_node == null:
			continue
		var from_ports := _effective_outputs(doc, from_node, registry)
		var to_ports := _effective_inputs(doc, to_node, registry)
		var from_type := _port_type(from_ports, edge.from_port_id)
		var to_type   := _port_type(to_ports, edge.to_port_id)
		if from_type == SGSTypes.ShaderType.VOID or to_type == SGSTypes.ShaderType.VOID:
			continue
		var cast := TypeSystem.get_cast_type(from_type, to_type)
		if cast == SGSTypes.CastType.INCOMPATIBLE:
			issues.append(_issue(2, edge.to_node_id, edge.to_port_id,
				"Incompatible types: %s -> %s" % [
					TypeSystem.type_to_display_name(from_type),
					TypeSystem.type_to_display_name(to_type)], "E010"))
		elif cast == SGSTypes.CastType.IMPLICIT_TRUNCATE:
			issues.append(_issue(1, edge.to_node_id, edge.to_port_id,
				"Lossy cast: %s -> %s (truncation)" % [
					TypeSystem.type_to_display_name(from_type),
					TypeSystem.type_to_display_name(to_type)], "W001"))


# ---- Pass 3: Stage ----

func _pass_stage(doc: ShaderGraphDocument, registry: NodeRegistry, issues: Array) -> void:
	var domain := doc.get_shader_domain()
	var domain_flag := _domain_flag(domain)
	var stage_by_node: Dictionary = StageResolver.resolve(doc, registry)

	for n in doc.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		var def := registry.get_definition(node.definition_id)
		if def == null:
			continue
		if domain != "subgraph" and domain_flag != 0 and not def.supports_domain(domain_flag):
			issues.append(_issue(2, node.id, "",
				"Node '%s' is not available in '%s' shaders" % [node.definition_id, domain], "E013"))
		if node.stage_scope == "vertex" and not def.supports_stage(SGSTypes.STAGE_VERTEX):
			issues.append(_issue(2, node.id, "",
				"Node '%s' does not support vertex stage" % node.definition_id, "E011"))
		elif node.stage_scope == "fragment" and not def.supports_stage(SGSTypes.STAGE_FRAGMENT):
			issues.append(_issue(2, node.id, "",
				"Node '%s' does not support fragment stage" % node.definition_id, "E012"))
		elif node.stage_scope == "light" and not def.supports_stage(SGSTypes.STAGE_LIGHT):
			issues.append(_issue(2, node.id, "",
				"Node '%s' does not support light stage" % node.definition_id, "E017"))

	for entry in doc.get_all_edges():
		var edge := entry as ShaderGraphEdge
		if edge == null:
			continue
		var from_node := doc.get_node(edge.from_node_id)
		var to_node := doc.get_node(edge.to_node_id)
		if from_node == null or to_node == null:
			continue
		if StageResolver.is_stage_free(from_node.definition_id):
			continue
		var from_def := registry.get_definition(from_node.definition_id)
		var to_def := registry.get_definition(to_node.definition_id)
		if from_def == null or to_def == null:
			continue
		var from_stage: String = stage_by_node.get(from_node.id, StageResolver.FRAGMENT)
		var to_stage: String = stage_by_node.get(to_node.id, StageResolver.FRAGMENT)
		if from_stage == to_stage:
			continue
		var from_rank := StageResolver.stage_rank(from_stage)
		var to_rank := StageResolver.stage_rank(to_stage)
		if from_stage == "fragment" and to_stage == "vertex":
			issues.append(_issue(2, to_node.id, edge.to_port_id,
				"Fragment-stage data cannot feed vertex-stage input '%s'." % edge.to_port_id, "E014"))
		elif from_stage == "light":
			issues.append(_issue(2, to_node.id, edge.to_port_id,
				"Light-stage data cannot feed %s-stage input '%s'." % [to_stage, edge.to_port_id], "E016"))
		elif from_rank < to_rank and not _supports_stage_varyings(domain):
			issues.append(_issue(2, to_node.id, edge.to_port_id,
				"Domain '%s' does not support automatic %s-to-%s varying transfer." % [domain, from_stage, to_stage], "E015"))


# ---- Pass: unconnected sampler inputs ----
# A sampler has no literal default in Godot's shading language, so an unconnected
# texture input would always produce invalid code.

func _pass_required_samplers(doc: ShaderGraphDocument, registry: NodeRegistry, issues: Array) -> void:
	var connected: Dictionary = {}
	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		connected["%s::%s" % [edge.to_node_id, edge.to_port_id]] = true
	for n in doc.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		var def := registry.get_definition(node.definition_id)
		if def == null or node.definition_id == "utility/subgraph":
			continue
		for port in def.inputs:
			var t: int = port["type"]
			if t != SGSTypes.ShaderType.SAMPLER2D and t != SGSTypes.ShaderType.SAMPLER_CUBE:
				continue
			if port.get("optional", false) or connected.has("%s::%s" % [node.id, port["id"]]):
				continue
			issues.append(_issue(2, node.id, port["id"],
				"Texture input '%s' must be connected (e.g. a Texture2D Parameter or a Sampler node)." % port["name"], "E018"))


# ---- Pass: Parameter names ----
# A parameter's name becomes a uniform in the generated shader, so it must be a
# valid identifier that no keyword, Godot built-in or generated name already
# uses. Several nodes may share a name (one uniform), but only with one type.

const _GLSL_RESERVED := [
	"void", "bool", "int", "uint", "float", "double",
	"vec2", "vec3", "vec4", "bvec2", "bvec3", "bvec4", "ivec2", "ivec3", "ivec4",
	"uvec2", "uvec3", "uvec4", "mat2", "mat3", "mat4",
	"sampler2D", "isampler2D", "usampler2D", "sampler2DArray", "isampler2DArray",
	"usampler2DArray", "sampler3D", "isampler3D", "usampler3D", "samplerCube",
	"samplerCubeArray", "samplerExternalOES",
	"if", "else", "for", "while", "do", "switch", "case", "default", "break",
	"continue", "return", "discard", "const", "uniform", "varying", "in", "out",
	"inout", "flat", "smooth", "lowp", "mediump", "highp", "true", "false",
	"struct", "shader_type", "render_mode", "instance", "global", "group_uniforms",
	"precision", "stencil_mode",
	# built-in functions
	"radians", "degrees", "sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh",
	"tanh", "asinh", "acosh", "atanh", "pow", "exp", "log", "exp2", "log2", "sqrt",
	"inversesqrt", "abs", "sign", "floor", "trunc", "round", "roundEven", "ceil",
	"fract", "mod", "modf", "min", "max", "clamp", "mix", "fma", "step", "smoothstep",
	"isnan", "isinf", "floatBitsToInt", "floatBitsToUint", "intBitsToFloat",
	"uintBitsToFloat", "frexp", "ldexp", "packHalf2x16", "unpackHalf2x16",
	"packUnorm2x16", "unpackUnorm2x16", "packSnorm2x16", "unpackSnorm2x16",
	"packUnorm4x8", "unpackUnorm4x8", "packSnorm4x8", "unpackSnorm4x8",
	"length", "distance", "dot", "cross", "normalize", "reflect", "refract",
	"faceforward", "matrixCompMult", "outerProduct", "transpose", "determinant",
	"inverse", "lessThan", "greaterThan", "lessThanEqual", "greaterThanEqual", "equal",
	"notEqual", "any", "all", "not", "textureSize", "textureQueryLod",
	"textureQueryLevels", "texture", "textureProj", "textureLod", "textureProjLod",
	"textureGrad", "textureProjGrad", "textureGather", "texelFetch", "dFdx", "dFdy",
	"dFdxCoarse", "dFdyCoarse", "dFdxFine", "dFdyFine", "fwidth", "fwidthCoarse",
	"fwidthFine", "bitfieldExtract", "bitfieldInsert", "bitfieldReverse", "bitCount",
	"findLSB", "findMSB", "umulExtended", "imulExtended", "uaddCarry", "usubBorrow",
]
const _GODOT_BUILTINS := [
	"TIME", "PI", "TAU", "E", "VERTEX", "VERTEX_ID", "NORMAL", "TANGENT", "BINORMAL",
	"UV", "UV2", "COLOR", "POINT_SIZE", "MODEL_MATRIX", "MODEL_NORMAL_MATRIX",
	"VIEW_MATRIX", "INV_VIEW_MATRIX", "PROJECTION_MATRIX", "INV_PROJECTION_MATRIX",
	"MODELVIEW_MATRIX", "MODELVIEW_NORMAL_MATRIX", "VIEWPORT_SIZE", "FRAGCOORD",
	"SCREEN_UV", "FRONT_FACING", "VIEW", "LIGHT", "LIGHT_COLOR", "LIGHT_IS_DIRECTIONAL",
	"ATTENUATION", "DIFFUSE_LIGHT", "SPECULAR_LIGHT", "SPECULAR_AMOUNT", "ALBEDO",
	"ALPHA", "ALPHA_SCISSOR_THRESHOLD", "METALLIC", "ROUGHNESS", "SPECULAR",
	"EMISSION", "AO", "AO_LIGHT_AFFECT", "NORMAL_MAP", "NORMAL_MAP_DEPTH", "RIM",
	"RIM_TINT", "CLEARCOAT", "CLEARCOAT_ROUGHNESS", "ANISOTROPY", "ANISOTROPY_FLOW",
	"SSS_STRENGTH", "BACKLIGHT", "DEPTH", "TEXTURE", "TEXTURE_PIXEL_SIZE",
	"SCREEN_PIXEL_SIZE", "POINT_COORD", "AT_LIGHT_PASS", "LIGHT_POSITION",
	"LIGHT_DIRECTION", "LIGHT_ENERGY", "SHADOW_MODULATE", "SDF", "VELOCITY", "CUSTOM",
	"INDEX", "LIFETIME", "DELTA", "NUMBER", "RANDOM_SEED", "RESTART", "ACTIVE",
	"TRANSFORM", "EMISSION_TRANSFORM", "EYEDIR", "POSITION", "SKY_COORDS",
	"HALF_RES_COLOR", "QUARTER_RES_COLOR", "RADIANCE", "AT_CUBEMAP_PASS",
	"AT_HALF_RES_PASS", "AT_QUARTER_RES_PASS", "WORLD_POSITION", "OBJECT_POSITION",
	"UVW", "SIZE", "DENSITY", "INSTANCE_ID", "INSTANCE_CUSTOM", "OUTPUT_IS_SRGB",
	"CAMERA_POSITION_WORLD", "CAMERA_DIRECTION_WORLD", "NODE_POSITION_WORLD",
	"LIGHT0_DIRECTION", "LIGHT0_COLOR", "LIGHT0_ENERGY", "LIGHT0_ENABLED",
]


static func is_valid_parameter_name(param_name: String) -> bool:
	var re := RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_]*$")
	if re.search(param_name) == null:
		return false
	if param_name in _GLSL_RESERVED or param_name in _GODOT_BUILTINS:
		return false
	if param_name.begins_with("gl_") or param_name.begins_with("_sgs"):
		return false
	# Names the compiler generates for node outputs and varyings.
	return RegEx.create_from_string("^_[tv][0-9]+$").search(param_name) == null


func _pass_parameters(doc: ShaderGraphDocument, issues: Array) -> void:
	var type_by_name: Dictionary = {}
	for n in doc.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		if not node.definition_id.begins_with("parameter/"):
			continue
		var raw = node.get_property("param_name")
		var param_name := str(raw) if raw != null else ""
		if param_name.is_empty():
			continue
		if not is_valid_parameter_name(param_name):
			issues.append(_issue(2, node.id, "param_name",
				"'%s' cannot be a parameter name: use letters, digits and _, not a GLSL keyword or Godot built-in." % param_name, "E060"))
			continue
		if type_by_name.has(param_name) and type_by_name[param_name] != node.definition_id:
			issues.append(_issue(2, node.id, "param_name",
				"Parameter name '%s' is already used by a %s parameter." % [param_name, String(type_by_name[param_name]).get_file()], "E061"))
		elif not type_by_name.has(param_name):
			type_by_name[param_name] = node.definition_id


# ---- Pass: Render modes ----

func _pass_render_modes(doc: ShaderGraphDocument, issues: Array) -> void:
	for issue in SGSRenderModes.validate(doc.get_shader_domain(), doc.get_render_modes()):
		issues.append(_issue(issue["severity"], "", "", issue["message"], issue["code"]))


# ---- Pass 4: Cycle detection (DFS) ----

func _pass_cycles(doc: ShaderGraphDocument, issues: Array) -> void:
	var adj: Dictionary = {}
	for n in doc.get_all_nodes():
		adj[(n as ShaderGraphNodeInstance).id] = []
	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		if adj.has(edge.from_node_id):
			adj[edge.from_node_id].append(edge.to_node_id)

	# 0=white, 1=gray, 2=black
	var color: Dictionary = {}
	for nid in adj:
		color[nid] = 0

	for start in adj:
		if color[start] == 0:
			if _dfs_has_cycle(start, adj, color):
				issues.append(_issue(2, "", "",
					"Graph contains a cycle — shader graphs must be acyclic", "E020"))
				return


func _dfs_has_cycle(node: String, adj: Dictionary, color: Dictionary) -> bool:
	color[node] = 1
	for neighbor in adj.get(node, []):
		if color.get(neighbor, 0) == 1:
			return true
		if color.get(neighbor, 0) == 0 and _dfs_has_cycle(neighbor, adj, color):
			return true
	color[node] = 2
	return false


# ---- Pass 5: Output nodes ----

func _pass_outputs(doc: ShaderGraphDocument, registry: NodeRegistry, issues: Array) -> void:
	var domain := doc.get_shader_domain()
	# Subgraph files use domain "subgraph" — they don't need an output node.
	if domain == "subgraph":
		return
	var required_map := {
		"spatial":     "output/spatial",
		"canvas_item": "output/canvas_item",
		"particles":   "output/particles",
		"sky":         "output/sky",
		"fog":         "output/fog",
		"fullscreen":  "output/fullscreen",
	}
	# Each output node writes the same built-ins (ALBEDO, COLOR, VERTEX...): two
	# copies would make the result depend on node order. The first one placed is
	# kept; every extra copy is an error.
	var seen: Dictionary = {}
	for n in doc.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		if not node.definition_id.begins_with("output/"):
			continue
		if seen.has(node.definition_id):
			var def := registry.get_definition(node.definition_id)
			var label := def.display_name if def != null else node.definition_id
			issues.append(_issue(2, node.id, "",
				"Only one '%s' node is allowed per graph; remove this copy." % label, "E031"))
		else:
			seen[node.definition_id] = node.id
	var required: String = required_map.get(domain, "")
	if required.is_empty() or seen.has(required):
		return
	issues.append(_issue(2, "", "",
		"Document has no output node for domain '%s'. Add a '%s' node." % [domain, required], "E030"))
