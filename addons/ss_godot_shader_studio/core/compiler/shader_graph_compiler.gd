## Drives the full pipeline: validation → IR → emit → .gdshader source.
## compile_gd() returns a Dictionary compatible with the existing editor panel code.
class_name ShaderGraphCompiler


func compile_gd(doc: ShaderGraphDocument, source_path: String = "") -> Dictionary:
	if not Engine.has_singleton("NodeRegistry"):
		return {"success": false, "shader_code": "", "issues": []}
	var registry := Engine.get_singleton("NodeRegistry") as NodeRegistry

	# ---- Validation ----
	var validator := ValidationEngine.new()
	var val_result: Dictionary = validator.validate(doc, registry)
	if not val_result["success"]:
		return {"success": false, "shader_code": "", "issues": val_result["issues"]}

	# ---- IR ----
	var ir := IRBuilder.build(doc, registry)

	# ---- Emit ----
	var domain := doc.get_shader_domain()
	var shader_type_line: String
	var body: String

	match domain:
		"spatial":
			shader_type_line = "shader_type spatial;\n\n"
			body = _emit_spatial(ir)
		"canvas_item":
			shader_type_line = "shader_type canvas_item;\n\n"
			body = _emit_canvas_item(ir)
		"particles":
			shader_type_line = "shader_type particles;\n\n"
			body = _emit_particles(ir)
		"sky":
			shader_type_line = "shader_type sky;\n\n"
			body = _emit_sky(ir)
		"fog":
			shader_type_line = "shader_type fog;\n\n"
			body = _emit_fog(ir)
		"fullscreen":
			shader_type_line = "shader_type canvas_item;\n\n"
			body = _emit_canvas_item(ir)
		"subgraph":
			return {
				"success": false, "shader_code": "",
				"issues": [{"severity": 2, "node_id": "", "port_id": "",
					"message": "Subgraph files cannot be compiled directly.",
					"code": "E101"}]
			}
		_:
			return {
				"success": false, "shader_code": "",
				"issues": [{"severity": 2, "node_id": "", "port_id": "",
					"message": "Unsupported shader domain: '%s'." % domain,
					"code": "E100"}]
			}

	var header := _make_banner(source_path if not source_path.is_empty() else doc.get_name())
	var shader_code := header + shader_type_line + _emit_render_modes(doc) + body
	return {"success": true, "shader_code": shader_code, "issues": val_result["issues"]}


# ---- Per-node previews ----

## Domains whose nodes get an inline preview in the editor.
const PREVIEW_DOMAINS := ["spatial", "canvas_item", "fullscreen"]
const PREVIEW_VARYING := "_sgs_preview"


## Builds one small shader per previewable node: {node_id: shader_code}.
## Each shader runs the graph up to that node and paints the node's first
## previewable output, unlit (ALBEDO for spatial, COLOR for canvas_item).
## Output nodes and the light() stage are left out. Returns {} when the graph
## does not validate or its domain has no previews.
func compile_node_previews(doc: ShaderGraphDocument) -> Dictionary:
	var previews := {}
	if doc == null or not Engine.has_singleton("NodeRegistry"):
		return previews
	var domain := doc.get_shader_domain()
	if not PREVIEW_DOMAINS.has(domain):
		return previews
	var registry := Engine.get_singleton("NodeRegistry") as NodeRegistry
	if not ValidationEngine.new().validate(doc, registry)["success"]:
		return previews

	var ir := IRBuilder.build(doc, registry)
	var vertex_nodes := _without_output_nodes(ir["vertex_nodes"])
	var fragment_nodes := _without_output_nodes(ir["fragment_nodes"])
	var stage_of := {}
	var fragment_index := {}
	for n in vertex_nodes:
		stage_of[n["node_id"]] = {"ir": n, "stage": "vertex"}
	for i in fragment_nodes.size():
		stage_of[fragment_nodes[i]["node_id"]] = {"ir": fragment_nodes[i], "stage": "fragment"}
		fragment_index[fragment_nodes[i]["node_id"]] = i

	var spatial := domain == "spatial"
	var head := ("shader_type spatial;\nrender_mode unshaded;\n\n" if spatial
			else "shader_type canvas_item;\n\n")
	head += _emit_uniforms(ir) + _emit_varyings(ir) + _emit_helpers(ir)
	var vertex_body := _emit_nodes(vertex_nodes)

	for entry in doc.get_all_nodes():
		var node := entry as ShaderGraphNodeInstance
		if node == null:
			continue
		var target := _preview_target(doc, node, registry, stage_of)
		if target.is_empty():
			continue
		var expr: String = target["expr"]
		var in_vertex: bool = target["stage"] == "vertex"
		var code := head
		if in_vertex:
			code += "varying vec4 %s;\n\n" % PREVIEW_VARYING
		if not vertex_body.is_empty() or in_vertex:
			code += "void vertex() {\n" + vertex_body
			if in_vertex:
				code += "\t%s = %s;\n" % [PREVIEW_VARYING, expr]
			code += "}\n\n"
		code += "void fragment() {\n"
		if target["stage"] == "fragment":
			code += _emit_nodes(fragment_nodes.slice(0, int(fragment_index[node.id]) + 1))
		var shown := PREVIEW_VARYING if in_vertex else "(%s)" % expr
		if spatial:
			code += "\tALBEDO = %s.rgb;\n" % shown
		else:
			code += "\tCOLOR = vec4(%s.rgb, 1.0);\n" % shown
		code += "}\n"
		previews[node.id] = code
	return previews


static func _without_output_nodes(nodes: Array) -> Array:
	return nodes.filter(func(n): return not String(n["definition_id"]).begins_with("output/"))


## {expr: vec4 GLSL expression, stage: "vertex"|"fragment"|"free"}, or {} when
## the node has nothing to show (outputs, reroutes, subgraphs, matrices,
## non-texture parameters...).
func _preview_target(doc: ShaderGraphDocument, node: ShaderGraphNodeInstance,
		registry: NodeRegistry, stage_of: Dictionary) -> Dictionary:
	var def_id := node.definition_id
	if def_id.begins_with("output/") or def_id.begins_with("subgraph/") \
			or def_id == "utility/reroute" or def_id == "utility/subgraph":
		return {}
	var def := registry.get_definition(def_id)
	if def == null:
		return {}

	# Scalar/colour parameters already show their value inline; only textures
	# gain from a thumbnail.
	if def_id.begins_with("parameter/") and def_id != "parameter/texture2d":
		return {}
	# Uniforms and built-in aliases emit no code: preview the value directly.
	if def_id.begins_with("parameter/") or not def.alias_expression.is_empty():
		if def.outputs.is_empty():
			return {}
		if not def.alias_expression.is_empty() and not def.supports_stage(SGSTypes.STAGE_FRAGMENT):
			return {}
		var name: String = def.alias_expression
		if name.is_empty():
			var pn = node.get_property("param_name")
			name = str(pn) if pn != null else ""
		var free_expr := preview_expression(name, def.outputs[0]["type"])
		return {} if name.is_empty() or free_expr.is_empty() else {"expr": free_expr, "stage": "free"}

	if not stage_of.has(node.id):
		return {}
	var ir_node: Dictionary = stage_of[node.id]["ir"]
	for port in IRBuilder._effective_outputs(doc, node, registry):
		var value = ir_node["output_vars"].get(port["id"])
		if value == null:
			continue
		var expr := preview_expression(value["var_name"], value["type"])
		if not expr.is_empty():
			return {"expr": expr, "stage": stage_of[node.id]["stage"]}
	return {}


## Wraps a value of `type` into a displayable vec4 expression ("" when it can't be shown).
static func preview_expression(value: String, type: int) -> String:
	match TypeSystem.type_to_glsl(type):
		"float", "int", "uint", "bool":
			return "vec4(vec3(float(%s)), 1.0)" % value
		"vec2":
			return "vec4(%s, 0.0, 1.0)" % value
		"vec3":
			return "vec4(%s, 1.0)" % value
		"vec4":
			return value
		"sampler2D":
			return "texture(%s, UV)" % value
	return ""


# ---- Shared helpers ----

func _emit_render_modes(doc: ShaderGraphDocument) -> String:
	var modes: Array = doc.get_render_modes()
	if modes.is_empty():
		return ""
	var names := PackedStringArray()
	for m in modes:
		if not names.has(str(m)):
			names.append(str(m))
	return "render_mode %s;\n\n" % ", ".join(names)


func _emit_uniforms(ir: Dictionary) -> String:
	var code := ""
	var uniforms: Array = ir["uniforms"].duplicate()
	uniforms.sort_custom(func(a, b): return a["name"] < b["name"])
	for u in uniforms:
		var type_str := TypeSystem.type_to_glsl(u["type"])
		code += "uniform %s %s%s" % [type_str, u["name"], u.get("glsl_hint", "")]
		var dv: String = u.get("default_value", "")
		if not dv.is_empty():
			code += " = %s" % dv
		code += ";\n"
	if not uniforms.is_empty():
		code += "\n"
	return code


func _emit_helpers(ir: Dictionary) -> String:
	var code := ""
	for hf: String in ir["helper_functions"]:
		code += hf + "\n\n"
	return code


func _emit_varyings(ir: Dictionary) -> String:
	var code := ""
	var varyings: Array = ir["varyings"].duplicate()
	varyings.sort_custom(func(a, b): return a["name"] < b["name"])
	for v in varyings:
		var type_str := TypeSystem.type_to_glsl(v["type"])
		code += "varying %s %s;\n" % [type_str, v["name"]]
	if not varyings.is_empty():
		code += "\n"
	return code


func _emit_nodes(nodes: Array) -> String:
	var out := ""
	for ir_node in nodes:
		var line: String = _substitute(
			ir_node["compiler_template"],
			ir_node["resolved_inputs"],
			ir_node["output_vars"],
			ir_node["properties"])
		if not line.strip_edges().is_empty():
			out += "\t" + line.replace("\n", "\n\t") + "\n"
		for post_line in ir_node.get("post_lines", []):
			out += "\t" + str(post_line) + "\n"
	return out


func _substitute(tpl: String, inputs: Dictionary,
		outputs: Dictionary, props: Dictionary) -> String:
	var result := tpl
	for port_id in outputs:
		result = result.replace("{%s}" % port_id, outputs[port_id]["var_name"])
	for port_id in inputs:
		result = result.replace("{%s}" % port_id, inputs[port_id]["var_name"])
	for key in props:
		result = result.replace("{prop:%s}" % key, str(props[key]))
	return result


func _make_banner(source_name: String) -> String:
	return (
		"// ============================================================\n"
		+ "// GENERATED FILE — DO NOT EDIT MANUALLY\n"
		+ "// Source: %s\n" % source_name
		# No version here: it would rewrite every committed shader on each release.
		+ "// Compiled by: Godot Shader Studio\n"
		+ "// ============================================================\n"
	)


## light() is only emitted when the graph has light-stage nodes: its mere presence
## replaces Godot's built-in lighting model.
func _emit_light(ir: Dictionary) -> String:
	var light_nodes: Array = ir.get("light_nodes", [])
	if light_nodes.is_empty():
		return ""
	return "\nvoid light() {\n" + _emit_nodes(light_nodes) + "}\n"


# ---- Spatial emit ----

func _emit_spatial(ir: Dictionary) -> String:
	var code := ""
	code += _emit_uniforms(ir)
	code += _emit_varyings(ir)
	code += _emit_helpers(ir)

	var vertex_nodes: Array = ir["vertex_nodes"]
	if not vertex_nodes.is_empty():
		code += "void vertex() {\n"
		code += _emit_nodes(vertex_nodes)
		code += "}\n\n"

	code += "void fragment() {\n"
	code += _emit_nodes(ir["fragment_nodes"])
	code += "}\n"
	code += _emit_light(ir)

	return code


# ---- Canvas Item emit ----

func _emit_canvas_item(ir: Dictionary) -> String:
	var code := ""
	code += _emit_uniforms(ir)
	code += _emit_varyings(ir)
	code += _emit_helpers(ir)

	var vertex_nodes: Array = ir["vertex_nodes"]
	if not vertex_nodes.is_empty():
		code += "void vertex() {\n"
		code += _emit_nodes(vertex_nodes)
		code += "}\n\n"

	code += "void fragment() {\n"
	code += _emit_nodes(ir["fragment_nodes"])
	code += "}\n"
	code += _emit_light(ir)

	return code


# ---- Particles emit ----
# vertex_nodes → start() (initialization), fragment_nodes → process() (per-frame)

func _emit_particles(ir: Dictionary) -> String:
	var code := ""
	code += _emit_uniforms(ir)
	code += _emit_varyings(ir)
	code += _emit_helpers(ir)

	var vertex_nodes: Array = ir["vertex_nodes"]
	if not vertex_nodes.is_empty():
		code += "void start() {\n"
		code += _emit_nodes(vertex_nodes)
		code += "}\n\n"

	code += "void process() {\n"
	code += _emit_nodes(ir["fragment_nodes"])
	code += "}\n"

	return code


# ---- Sky emit ----
# All nodes go into sky() function

func _emit_sky(ir: Dictionary) -> String:
	var code := ""
	code += _emit_uniforms(ir)
	code += _emit_varyings(ir)
	code += _emit_helpers(ir)

	code += "void sky() {\n"
	code += _emit_nodes(ir["vertex_nodes"])
	code += _emit_nodes(ir["fragment_nodes"])
	code += "}\n"

	return code


# ---- Fog emit ----
# All nodes go into fog() function

func _emit_fog(ir: Dictionary) -> String:
	var code := ""
	code += _emit_uniforms(ir)
	code += _emit_varyings(ir)
	code += _emit_helpers(ir)

	code += "void fog() {\n"
	code += _emit_nodes(ir["vertex_nodes"])
	code += _emit_nodes(ir["fragment_nodes"])
	code += "}\n"

	return code
