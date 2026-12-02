## Transforms a validated ShaderGraphDocument into an IRGraph dictionary.
## IRGraph: {
##   "shader_domain": String,
##   "uniforms": Array,         # [{name, type, glsl_hint, default_value}]
##   "varyings": Array,         # [{name, type}]
##   "helper_functions": Array, # [String]
##   "vertex_nodes": Array,     # [IRNode]
##   "fragment_nodes": Array,   # [IRNode]
##   "light_nodes": Array,      # [IRNode] — emitted as light() when non-empty
## }
## IRNode: {
##   "node_id": String,
##   "definition_id": String,
##   "compiler_template": String,
##   "properties": Dictionary,
##   "stage": String,
##   "resolved_inputs": Dictionary,  # port_id -> IRValue
##   "output_vars": Dictionary,       # port_id -> IRValue
## }
## IRValue: {"var_name": String, "type": int}
class_name IRBuilder

const SubgraphContract = preload("res://addons/ss_godot_shader_studio/core/graph/subgraph_contract.gd")

## Counter for generated variable names (_t0, _t1, ...), reset by build().
static var _global_counter: int = 0

## Godot 4.5's shader compiler crashes (FATAL index out of bounds) when it
## constant-folds `mat4(1.0) * vec4(<constant>)`. Unconnected mat4 inputs use a
## helper call instead, which the folder leaves alone.
const MAT4_IDENTITY_CALL := "_sgs_mat4_identity()"
const MAT4_IDENTITY_HELPER := "mat4 _sgs_mat4_identity() {\n\treturn mat4(1.0);\n}"


static func _effective_inputs(
		doc: ShaderGraphDocument,
		node: ShaderGraphNodeInstance,
		registry: NodeRegistry) -> Array:
	return SubgraphContract.get_input_ports(doc, node, registry)


static func _effective_outputs(
		doc: ShaderGraphDocument,
		node: ShaderGraphNodeInstance,
		registry: NodeRegistry) -> Array:
	return SubgraphContract.get_output_ports(doc, node, registry)


static func _coerce_value_to_type(resolved_input: Dictionary, target_type: int) -> Dictionary:
	var resolved := resolved_input.duplicate()
	var cast := TypeSystem.get_cast_type(resolved["type"], target_type)
	if cast == SGSTypes.CastType.IMPLICIT_SPLAT:
		var glsl_type := TypeSystem.type_to_glsl(target_type)
		resolved["var_name"] = "%s(%s)" % [glsl_type, resolved["var_name"]]
		resolved["type"] = target_type
	elif cast == SGSTypes.CastType.IMPLICIT_TRUNCATE:
		var tc := TypeSystem.get_component_count(target_type)
		var swiz := [".x", ".xy", ".xyz", ".xyzw"]
		resolved["var_name"] = resolved["var_name"] + swiz[tc - 1]
		resolved["type"] = target_type
	elif cast == SGSTypes.CastType.IMPLICIT_VEC3_TO_COLOR:
		resolved["var_name"] = "vec4(%s, 1.0)" % resolved["var_name"]
		resolved["type"] = target_type
	elif cast == SGSTypes.CastType.IMPLICIT_INT_TO_FLOAT:
		var as_float := "float(%s)" % resolved["var_name"]
		var glsl_type := TypeSystem.type_to_glsl(target_type)
		resolved["var_name"] = as_float if glsl_type == "float" else "%s(%s)" % [glsl_type, as_float]
		resolved["type"] = target_type
	elif cast == SGSTypes.CastType.IMPLICIT_MAT_RESIZE:
		resolved["var_name"] = "%s(%s)" % [TypeSystem.type_to_glsl(target_type), resolved["var_name"]]
		resolved["type"] = target_type
	return resolved


static func _supports_stage_varyings(domain: String) -> bool:
	return domain == "spatial" or domain == "canvas_item" or domain == "fullscreen"


static func build(doc: ShaderGraphDocument, registry: NodeRegistry) -> Dictionary:
	_global_counter = 0
	# Reroutes are wiring only and subgraphs are inlined: the rest of the build sees
	# one flat graph (see SubgraphFlattener).
	doc = SubgraphFlattener.flatten(doc)
	var ir := {
		"shader_domain": doc.get_shader_domain(),
		"uniforms": [],
		"varyings": [],
		"helper_functions": [],
		"vertex_nodes": [],
		"fragment_nodes": [],
		"light_nodes": [],
	}

	# 1. Topological sort (Kahn's algorithm)
	var sorted := _topological_sort(doc)
	var node_stage_map: Dictionary = StageResolver.resolve(doc, registry)

	# 2. Assign output variable names: "node_id::port_id" → IRValue
	# Parameter nodes use their param_name as the var_name (IS the uniform).
	var var_map := {}  # "node_id::port_id" → {var_name, type}
	for node_id in sorted:
		var node := doc.get_node(node_id)
		if node == null:
			continue
		var def := registry.get_definition(node.definition_id)
		if def == null:
			continue
		if node.definition_id == "subgraph/input" or node.definition_id == "subgraph/output":
			continue
		for port in _effective_outputs(doc, node, registry):
			var key := "%s::%s" % [node_id, port["id"]]
			if not def.alias_expression.is_empty():
				var_map[key] = {"var_name": def.alias_expression, "type": port["type"]}
			elif node.definition_id.begins_with("parameter/"):
				# Output var_name IS the uniform name — downstream nodes reference it directly.
				var param_name: String = str(node.get_property("param_name")) \
						if node.get_property("param_name") != null else ("param_%d" % _global_counter)
				var_map[key] = {"var_name": param_name, "type": port["type"]}
			else:
				var_map[key] = {"var_name": "_t%d" % _global_counter, "type": port["type"]}
				_global_counter += 1

	# 3. Build edge lookup: "to_node_id::to_port_id" → IRValue
	var input_lookup := {}
	var varying_by_source: Dictionary = {}
	var varying_assignments: Dictionary = {}
	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		var from_key := "%s::%s" % [edge.from_node_id, edge.from_port_id]
		var to_key   := "%s::%s" % [edge.to_node_id, edge.to_port_id]
		if not var_map.has(from_key):
			continue
		var from_node := doc.get_node(edge.from_node_id)
		if from_node != null and StageResolver.is_stage_free(from_node.definition_id):
			input_lookup[to_key] = var_map[from_key].duplicate()
			continue
		var from_stage := String(node_stage_map.get(edge.from_node_id, "fragment"))
		var to_stage := String(node_stage_map.get(edge.to_node_id, "fragment"))
		if StageResolver.stage_rank(from_stage) < StageResolver.stage_rank(to_stage) \
				and _supports_stage_varyings(doc.get_shader_domain()):
			if not varying_by_source.has(from_key):
				var varying_name := "_v%d" % ir["varyings"].size()
				var varying_value := {
					"var_name": varying_name,
					"type": var_map[from_key]["type"],
				}
				varying_by_source[from_key] = varying_value
				ir["varyings"].append({
					"name": varying_name,
					"type": varying_value["type"],
				})
				if not varying_assignments.has(edge.from_node_id):
					varying_assignments[edge.from_node_id] = []
				varying_assignments[edge.from_node_id].append({
					"port_id": edge.from_port_id,
					"varying_name": varying_name,
				})
			input_lookup[to_key] = (varying_by_source[from_key] as Dictionary).duplicate()
			continue
		input_lookup[to_key] = var_map[from_key].duplicate()

	# 4. Collect uniforms from parameter/* nodes in the graph.
	var seen_uniforms: Dictionary = {}
	for node_id in sorted:
		var node := doc.get_node(node_id)
		if node == null or not node.definition_id.begins_with("parameter/"):
			continue
		var param_name: String = str(node.get_property("param_name")) \
				if node.get_property("param_name") != null else ""
		if param_name.is_empty() or seen_uniforms.has(param_name):
			continue
		seen_uniforms[param_name] = true
		var def := registry.get_definition(node.definition_id)
		if def == null or def.outputs.is_empty():
			continue
		var port_type: int = def.outputs[0]["type"]
		var glsl_hint := ""
		if node.definition_id == "parameter/color":
			glsl_hint = ": source_color"
		elif node.definition_id == "parameter/texture2d":
			var tex_hint = node.get_property("texture_hint")
			var tex_hint_str := str(tex_hint) if tex_hint != null else ""
			if not tex_hint_str.is_empty():
				glsl_hint = ": %s" % tex_hint_str
		elif node.definition_id == "parameter/float" or node.definition_id == "parameter/int":
			glsl_hint = _slider_hint(node, node.definition_id == "parameter/int")
		var dv: Variant = node.get_property("default_value")
		ir["uniforms"].append({
			"name":          param_name,
			"type":          port_type,
			"glsl_hint":     glsl_hint,
			"default_value": str(dv) if dv != null and str(dv) != "" else "",
		})

	# 4b. Collect auto_uniforms from node definitions (e.g. hint_screen_texture).
	for node_id in sorted:
		var node := doc.get_node(node_id)
		if node == null:
			continue
		var def := registry.get_definition(node.definition_id)
		if def == null or def.auto_uniform.is_empty():
			continue
		var uname: String = def.auto_uniform["name"]
		if seen_uniforms.has(uname):
			continue
		seen_uniforms[uname] = true
		ir["uniforms"].append(def.auto_uniform.duplicate())

	# 4c. Collect helper_functions from node definitions (deduped by full string).
	var seen_helpers: Dictionary = {}
	for node_id in sorted:
		var node := doc.get_node(node_id)
		if node == null:
			continue
		var def := registry.get_definition(node.definition_id)
		if def == null:
			continue
		for hf: String in def.helper_functions:
			if not seen_helpers.has(hf):
				seen_helpers[hf] = true
				ir["helper_functions"].append(hf)

	# 5. Build IR nodes.
	# Transparent: parameter/*, subgraph/input, subgraph/output → skip.
	# Special: utility/custom_function → dynamic template from 'body' property.
	for node_id in sorted:
		var node := doc.get_node(node_id)
		if node == null:
			continue
		var def := registry.get_definition(node.definition_id)
		if def == null:
			continue

		var transparent := (not def.alias_expression.is_empty()
				or node.definition_id.begins_with("parameter/")
				or node.definition_id == "subgraph/input"
				or node.definition_id == "subgraph/output")
		if transparent:
			continue

		var ir_node := {
			"node_id": node_id,
			"definition_id": node.definition_id,
			"compiler_template": def.compiler_template,
			"properties": node.get_properties(),
			"stage": node.stage_scope,
			"resolved_inputs": {},
			"output_vars": {},
			"post_lines": [],
		}

		# --- Custom Function: build template from 'body' property ---
		if node.definition_id == "utility/custom_function":
			var body_val = node.get_property("body")
			var body: String = str(body_val) if body_val != null and str(body_val) != "" else "0.0"
			var out_type := TypeSystem.type_to_glsl(SubgraphContract.type_name_to_enum(
					SubgraphContract.custom_function_type(node, false)))
			ir_node["compiler_template"] = "%s {result} = %s;" % [out_type, body]
		elif def.template_builder.is_valid():
			ir_node["compiler_template"] = def.template_builder.call(node.get_properties())

		# Resolve inputs
		var unset_optional: Array = []
		for port in _effective_inputs(doc, node, registry):
			var pid: String = port["id"]
			var to_key := "%s::%s" % [node_id, pid]
			if input_lookup.has(to_key):
				ir_node["resolved_inputs"][pid] = _coerce_value_to_type(input_lookup[to_key], port["type"])
			else:
				ir_node["resolved_inputs"][pid] = _resolve_default(node, port,
						doc.get_shader_domain(), String(node_stage_map.get(node_id, "fragment")))
				if port.get("optional", false) and not _has_inline_value(node, pid):
					unset_optional.append(pid)

		# Output nodes: drop built-in assignments for optional ports nobody set, so
		# Godot keeps its own default (writing ALPHA alone forces transparency).
		if node.definition_id.begins_with("output/") and not unset_optional.is_empty():
			ir_node["compiler_template"] = _strip_unset_lines(
					ir_node["compiler_template"], unset_optional)

		# Assign output vars
		for port in _effective_outputs(doc, node, registry):
			var pid: String = port["id"]
			var key := "%s::%s" % [node_id, pid]
			if var_map.has(key):
				ir_node["output_vars"][pid] = var_map[key]

		if varying_assignments.has(node_id):
			for entry in varying_assignments[node_id]:
				var port_id: String = entry["port_id"]
				if not ir_node["output_vars"].has(port_id):
					continue
				var source_var: String = ir_node["output_vars"][port_id]["var_name"]
				ir_node["post_lines"].append("%s = %s;" % [entry["varying_name"], source_var])

		# Stage routing
		match String(node_stage_map.get(node_id, "fragment")):
			"vertex":
				ir["vertex_nodes"].append(ir_node)
			"light":
				ir["light_nodes"].append(ir_node)
			_:
				ir["fragment_nodes"].append(ir_node)

	_add_identity_helper_if_used(ir)
	_keep_helpers_off_uniform_names(ir)
	return ir


## Godot rejects a shader where any identifier (a helper's parameter or local, for
## instance `tex` in _sgs_blur) has the name of a uniform. Helpers never read user
## uniforms, so every such identifier inside a helper is its own and is renamed.
static func _keep_helpers_off_uniform_names(ir: Dictionary) -> void:
	var helpers: Array = ir["helper_functions"]
	for u in ir["uniforms"]:
		var uname: String = u["name"]
		var re := RegEx.create_from_string("(?<![.\\w])%s(?!\\w)" % uname)
		for i in helpers.size():
			if re.search(helpers[i]) != null:
				helpers[i] = re.sub(helpers[i], "_sgsl_" + uname, true)


## ": hint_range(min, max, step)" for a float/int parameter shown as a slider, so the
## material inspector offers the same slider as the graph editor (range 0..1 and
## step 0.01, or 1 for ints, unless set). The range grows to include the default
## value so the inspector never clamps it. "" when the slider is off or the range
## is empty.
static func _slider_hint(node: ShaderGraphNodeInstance, is_int: bool) -> String:
	if str(node.get_property("use_slider")) == "false":
		return ""
	var lo := _float_prop(node, "param_min", 0.0)
	var hi := _float_prop(node, "param_max", 1.0)
	var step := _float_prop(node, "param_step", 1.0 if is_int else 0.01)
	var dv = node.get_property("default_value")
	if dv != null and str(dv).is_valid_float():
		lo = minf(lo, float(str(dv)))
		hi = maxf(hi, float(str(dv)))
	if hi <= lo or step <= 0.0:
		return ""
	if is_int:
		return ": hint_range(%d, %d, %d)" % [floori(lo), ceili(hi), maxi(int(step), 1)]
	return ": hint_range(%s, %s, %s)" % [_float_literal(lo), _float_literal(hi), _float_literal(step)]


static func _float_prop(node: ShaderGraphNodeInstance, key: String, fallback: float) -> float:
	var v = node.get_property(key)
	return float(str(v)) if v != null and str(v).is_valid_float() else fallback


static func _float_literal(v: float) -> String:
	return "%.1f" % v if v == int(v) else str(v)


static func _add_identity_helper_if_used(ir: Dictionary) -> void:
	if (ir["helper_functions"] as Array).has(MAT4_IDENTITY_HELPER):
		return
	for list_key in ["vertex_nodes", "fragment_nodes", "light_nodes"]:
		for ir_node in ir.get(list_key, []):
			for v in (ir_node["resolved_inputs"] as Dictionary).values():
				if str(v["var_name"]).contains(MAT4_IDENTITY_CALL):
					ir["helper_functions"].append(MAT4_IDENTITY_HELPER)
					return


# ---------------------------------------------------------------------------
# Subgraph inline expansion
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Topological sort (Kahn's)
# ---------------------------------------------------------------------------

static func _topological_sort(doc: ShaderGraphDocument) -> Array:
	var in_degree: Dictionary = {}
	var adj: Dictionary = {}

	for n in doc.get_all_nodes():
		var nid: String = (n as ShaderGraphNodeInstance).id
		in_degree[nid] = 0
		adj[nid] = []

	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		adj[edge.from_node_id].append(edge.to_node_id)
		in_degree[edge.to_node_id] = in_degree.get(edge.to_node_id, 0) + 1

	var queue: Array = []
	for nid in in_degree:
		if in_degree[nid] == 0:
			queue.append(nid)
	queue.sort()

	var sorted: Array = []
	while not queue.is_empty():
		var curr: String = queue.pop_front()
		sorted.append(curr)
		var neighbors: Array = adj.get(curr, []).duplicate()
		neighbors.sort()
		for neighbor in neighbors:
			in_degree[neighbor] -= 1
			if in_degree[neighbor] == 0:
				var inserted := false
				for i in range(queue.size()):
					if neighbor < queue[i]:
						queue.insert(i, neighbor)
						inserted = true
						break
				if not inserted:
					queue.append(neighbor)
	return sorted


# ---------------------------------------------------------------------------
# Default value resolution
# ---------------------------------------------------------------------------

## Value of an input nobody wired: the inline value typed on the node, else the
## port's constant default, else the Godot built-in it stands for when this
## domain/stage has it (see PortDefaults), else zero.
static func _resolve_default(node: ShaderGraphNodeInstance, port: Dictionary,
		domain: String, stage: String) -> Dictionary:
	var port_type: int = port["type"]
	var glsl_type := TypeSystem.type_to_glsl(port_type)

	var override = node.get_property(port["id"])
	if override != null and str(override) != "":
		return {"var_name": str(override), "type": port_type}

	var dv = port.get("default", null)
	if dv != null:
		var lit := PortDefaults.literal(dv, glsl_type)
		if not lit.is_empty():
			return {"var_name": lit, "type": port_type}

	var builtin := PortDefaults.builtin_expression(port, domain, stage)
	if not builtin.is_empty():
		return {"var_name": builtin, "type": port_type}

	var zero := "0.0"
	match glsl_type:
		"vec2":  zero = "vec2(0.0)"
		"vec3":  zero = "vec3(0.0)"
		"vec4":  zero = "vec4(0.0)"
		# Unconnected matrices default to identity so transforms stay neutral.
		"mat3":  zero = "mat3(1.0)"
		"mat4":  zero = MAT4_IDENTITY_CALL
	return {"var_name": zero, "type": port_type}


static func _has_inline_value(node: ShaderGraphNodeInstance, port_id: String) -> bool:
	var v = node.get_property(port_id)
	return v != null and str(v) != ""


## Removes every template line that references one of the given input placeholders.
static func _strip_unset_lines(tpl: String, port_ids: Array) -> String:
	var kept: PackedStringArray = []
	for line in tpl.split("\n"):
		var drop := false
		for pid in port_ids:
			if line.contains("{%s}" % pid):
				drop = true
				break
		if not drop:
			kept.append(line)
	return "\n".join(kept)


static func _param_type_from_string(s: String) -> int:
	match s:
		"float":             return SGSTypes.ShaderType.FLOAT
		"vec2":              return SGSTypes.ShaderType.VEC2
		"vec3":              return SGSTypes.ShaderType.VEC3
		"vec4", "color":     return SGSTypes.ShaderType.VEC4
		"sampler2D":         return SGSTypes.ShaderType.SAMPLER2D
		_:                   return SGSTypes.ShaderType.FLOAT
