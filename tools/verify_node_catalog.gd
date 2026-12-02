## Compiles every node of the registry, in every domain and stage it claims to
## support, plus every .gshadergraph in the project, through Shader Studio AND
## Godot's own shader parser.
##
##   godot --headless --path . --script tools/verify_node_catalog.gd   # parser only, < 1 s
##   godot --path . --script tools/verify_node_catalog.gd              # also renders each case
##
## Godot parses shader code synchronously when `Shader.code` is assigned, even with
## the headless dummy renderer, so headless runs catch every language error. A real
## renderer additionally exercises the backend compile (slower: one frame per case).
## Optional: SGS_FILTER=<substring> limits the sweep to matching node ids;
## SGS_SKIP_GRAPHS=1 skips the project graphs.
##
## Each case prints "@@CASE <what> <domain> <stage>" on stderr right before the
## shader code is set; Godot prints shader errors on the same stream, so a
## "SHADER ERROR" line belongs to the closest preceding marker. The summary line
## "@@SGS_FAIL" lists cases Shader Studio itself rejected.
extends SceneTree

const _SKIP_PREFIXES := ["output/", "parameter/", "subgraph/"]
const _SKIP_IDS := ["utility/subgraph", "utility/reroute", "utility/custom_function"]

const _DOMAIN_FLAGS := {
	"spatial": SGSTypes.DOMAIN_SPATIAL,
	"canvas_item": SGSTypes.DOMAIN_CANVAS_ITEM,
	"fullscreen": SGSTypes.DOMAIN_FULLSCREEN,
	"particles": SGSTypes.DOMAIN_PARTICLES,
	"sky": SGSTypes.DOMAIN_SKY,
	"fog": SGSTypes.DOMAIN_FOG,
}
const _MAIN_OUTPUT := {
	"spatial": "output/spatial",
	"canvas_item": "output/canvas_item",
	"fullscreen": "output/fullscreen",
	"particles": "output/particles",
	"sky": "output/sky",
	"fog": "output/fog",
}
## Stages that exist as separate functions per domain.
const _DOMAIN_STAGES := {
	"spatial": ["vertex", "fragment", "light"],
	"canvas_item": ["vertex", "fragment", "light"],
	"fullscreen": ["vertex", "fragment"],
	"particles": ["vertex", "fragment"],
	"sky": ["fragment"],
	"fog": ["fragment"],
}
const _STAGE_FLAGS := {
	"vertex": SGSTypes.STAGE_VERTEX,
	"fragment": SGSTypes.STAGE_FRAGMENT,
	"light": SGSTypes.STAGE_LIGHT,
}

const _PREVIEW := preload("res://addons/ss_godot_shader_studio/preview/shader_preview.gd")

var _registry: NodeRegistry
var _holders: Dictionary = {}
var _materials: Dictionary = {}


func _initialize() -> void:
	if Engine.has_singleton("NodeRegistry"):
		_registry = Engine.get_singleton("NodeRegistry")
	else:
		_registry = NodeRegistry.new()
		StdlibRegistration.register_all(_registry)
		Engine.register_singleton("NodeRegistry", _registry)
	_build_holders()
	await process_frame

	var filter := OS.get_environment("SGS_FILTER")
	var cases := 0
	var sgs_fail: Array = []
	var ids: Array = []
	for d in _registry.get_all_definitions():
		ids.append((d as ShaderNodeDefinition).id)
	ids.sort()
	for id in ids:
		if not filter.is_empty() and not String(id).contains(filter):
			continue
		if _skip(id):
			continue
		var def := _registry.get_definition(id)
		for domain in _DOMAIN_FLAGS:
			if not def.supports_domain(_DOMAIN_FLAGS[domain]):
				continue
			for stage in _DOMAIN_STAGES[domain]:
				if not def.supports_stage(_STAGE_FLAGS[stage]):
					continue
				var code := _compile(def, domain, stage)
				cases += 1
				if code.is_empty():
					sgs_fail.append("%s %s %s" % [id, domain, stage])
					continue
				printerr("@@CASE %s %s %s" % [id, domain, stage])
				await _submit(domain, code)
	if OS.get_environment("SGS_SKIP_GRAPHS").is_empty():
		cases += await _verify_project_graphs(sgs_fail)
	printerr("@@SGS_FAIL %d %s" % [sgs_fail.size(), ", ".join(sgs_fail)])
	printerr("@@DONE cases=%d" % cases)
	quit()


func _submit(domain: String, code: String) -> void:
	var sh := Shader.new()
	sh.code = code
	(_materials[domain] as ShaderMaterial).shader = sh
	if DisplayServer.get_name() != "headless":
		await process_frame


## Compiles every non-subgraph .gshadergraph under res:// (skipping .godot and
## hidden folders) so examples and demos are checked by the same parser.
func _verify_project_graphs(sgs_fail: Array) -> int:
	var paths: Array = []
	_collect_graphs("res://", paths)
	paths.sort()
	var count := 0
	for path in paths:
		var doc := GraphSerializer.new().load(path)
		if doc == null or doc.get_shader_domain() == "subgraph":
			continue
		var result := ShaderGraphCompiler.new().compile_gd(doc, path)
		count += 1
		if not result["success"]:
			sgs_fail.append(path)
			printerr("@@SGS_ISSUES %s %s" % [path, str(result["issues"])])
			continue
		var domain := doc.get_shader_domain()
		printerr("@@CASE %s %s graph" % [path, domain])
		await _submit(domain if _materials.has(domain) else "spatial", result["shader_code"])
		# The main preview's R/G/B/Alpha/UV views rewrite the shader: check them too.
		for mode in range(1, _PREVIEW.MODE_LABELS.size()):
			var wrapped: String = _PREVIEW.wrap_with_mode(result["shader_code"], mode)
			if wrapped == result["shader_code"]:
				continue
			count += 1
			printerr("@@CASE %s %s preview-mode %s" % [path, domain, _PREVIEW.MODE_LABELS[mode]])
			await _submit(domain if _materials.has(domain) else "spatial", wrapped)
		# The editor's per-node previews: one shader per node, same parser.
		var previews := ShaderGraphCompiler.new().compile_node_previews(doc)
		var preview_domain := "spatial" if domain == "spatial" else "canvas_item"
		for node_id in previews:
			printerr("@@CASE %s#%s %s preview" % [path, node_id, preview_domain])
			await _submit(preview_domain, previews[node_id])
			count += 1
	return count


func _collect_graphs(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		if sub.begins_with("."):
			continue
		_collect_graphs(dir.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gshadergraph"):
			out.append(dir.path_join(f))


func _skip(id: String) -> bool:
	if _SKIP_IDS.has(id):
		return true
	for p in _SKIP_PREFIXES:
		if id.begins_with(p):
			return true
	return false


## Builds a minimal graph: the node under test pinned to `stage`, sampler inputs fed
## by parameters, every output consumed so nothing is optimised away, and a light
## output when testing the light stage.
func _compile(def: ShaderNodeDefinition, domain: String, stage: String) -> String:
	var doc := ShaderGraphDocument.new()
	doc.set_name("sweep")
	doc.set_shader_domain(domain)
	doc.add_node(_MAIN_OUTPUT[domain], Vector2(600, 0))
	var nid := doc.add_node(def.id, Vector2(200, 0))
	doc.get_node(nid).set_stage_scope(stage)
	var i := 0
	for port in def.inputs:
		match int(port["type"]):
			SGSTypes.ShaderType.SAMPLER2D:
				var t := doc.add_node("parameter/texture2d", Vector2(0, i * 80))
				doc.get_node(t).set_property("param_name", "tex_%d" % i)
				doc.add_edge(t, "value", nid, port["id"])
			SGSTypes.ShaderType.SAMPLER_CUBE:
				var c := doc.add_node("parameter/sampler_cube", Vector2(0, i * 80))
				doc.get_node(c).set_property("param_name", "cube_%d" % i)
				doc.add_edge(c, "value", nid, port["id"])
		i += 1
	var result := ShaderGraphCompiler.new().compile_gd(doc)
	if not result["success"]:
		printerr("@@SGS_ISSUES %s %s %s %s" % [def.id, domain, stage, str(result["issues"])])
		return ""
	return result["shader_code"]


func _build_holders() -> void:
	for domain in _DOMAIN_FLAGS:
		var mat := ShaderMaterial.new()
		_materials[domain] = mat
		var holder := Node.new()
		root.add_child(holder)
		match domain:
			"spatial":
				var mi := MeshInstance3D.new()
				mi.mesh = BoxMesh.new()
				mi.material_override = mat
				holder.add_child(mi)
				var light := DirectionalLight3D.new()
				holder.add_child(light)
				var cam := Camera3D.new()
				cam.position = Vector3(0, 0, 3)
				holder.add_child(cam)
			"canvas_item", "fullscreen":
				var cr := ColorRect.new()
				cr.size = Vector2(32, 32)
				cr.material = mat
				holder.add_child(cr)
			"particles":
				var p := GPUParticles3D.new()
				p.process_material = mat
				p.draw_pass_1 = QuadMesh.new()
				holder.add_child(p)
			"sky":
				var we := WorldEnvironment.new()
				var env := Environment.new()
				env.background_mode = Environment.BG_SKY
				env.volumetric_fog_enabled = true
				var sky := Sky.new()
				sky.sky_material = mat
				env.sky = sky
				we.environment = env
				holder.add_child(we)
			"fog":
				var fv := FogVolume.new()
				fv.material = mat
				holder.add_child(fv)
