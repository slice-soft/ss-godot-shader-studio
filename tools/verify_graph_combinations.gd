## Connects nodes to each other in every legal (and illegal) way and checks that
## Shader Studio and Godot agree on the result.
##
##   godot --headless --path . --script tools/verify_graph_combinations.gd
##
## Three sweeps:
##   casts   every input of every node fed by a source of every port type, directly
##           and through a reroute. Compatible types must compile to code Godot
##           accepts; incompatible ones must be rejected with E010.
##   stages  every source type produced in the vertex stage and read in fragment
##           and light (varyings), per domain.
##   custom  Custom Function with every input and output type, fed and consumed
##           by real nodes.
##   presets every preset of the library, dropped unwired into each domain it is
##           offered in, every output consumed.
##   shadow  a parameter named after every identifier a node's helper functions
##           declare (Godot rejects any name clash with a uniform).
##   subgraphs  subgraphs (with inner reroutes, nesting and helper nodes) consumed
##           in every domain and stage, used twice, and feeding several stages.
##   fuzz    seeded random graphs (SGS_FUZZ=<count>, default 400) mixing every node,
##           reroutes, stage pins and duplicate nodes.
##
## Output (stderr): "@@CASE <what>" right before each shader is handed to Godot's
## parser, so a following "SHADER ERROR" belongs to that case; "@@BUG <what>" when
## Shader Studio itself misbehaves; "@@DONE cases=<n> bugs=<n>" at the end.
extends SceneTree

const _SKIP_IDS := ["utility/subgraph", "subgraph/input", "subgraph/output", "utility/custom_function",
		"utility/reroute"]
const _DOMAINS := ["spatial", "canvas_item", "fullscreen", "particles", "sky", "fog"]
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
## Issue codes that mean "this combination is legitimately impossible here".
const _STAGE_CODES := ["E011", "E012", "E013", "E014", "E015", "E016", "E017"]

var _registry: NodeRegistry
var _ids: Array = []
var _cases := 0
var _bugs := 0
var _material := ShaderMaterial.new()


func _initialize() -> void:
	if Engine.has_singleton("NodeRegistry"):
		_registry = Engine.get_singleton("NodeRegistry")
	else:
		_registry = NodeRegistry.new()
		StdlibRegistration.register_all(_registry)
		Engine.register_singleton("NodeRegistry", _registry)
	for d in _registry.get_all_definitions():
		var id: String = (d as ShaderNodeDefinition).id
		if not _SKIP_IDS.has(id):
			_ids.append(id)
	_ids.sort()
	# The rendering server only reports shader errors once it has run a frame.
	await process_frame
	# Canary: proves the parser is live. Exactly this case must report an error.
	printerr("@@CASE selftest-canary")
	_parse("shader_type spatial;\nvoid fragment() { vec3 a = 1.0; ALBEDO = a; }")

	var only := OS.get_environment("SGS_SWEEP")
	if only.is_empty() or only == "casts":
		_sweep_casts()
	if only.is_empty() or only == "stages":
		_sweep_stages()
	if only.is_empty() or only == "subgraphs":
		_sweep_subgraphs()
	if only.is_empty() or only == "shadow":
		_sweep_shadowing()
	if only.is_empty() or only == "custom":
		_sweep_custom_function()
	if only.is_empty() or only == "presets":
		_sweep_presets()
	if only.is_empty() or only == "fuzz":
		_write_subgraphs()
		var count := int(OS.get_environment("SGS_FUZZ")) if OS.get_environment("SGS_FUZZ").is_valid_int() else 400
		_sweep_fuzz(count)
	printerr("@@DONE cases=%d bugs=%d" % [_cases, _bugs])
	quit()


# ---------------------------------------------------------------------------
# Sweep 1: casts
# ---------------------------------------------------------------------------

func _sweep_casts() -> void:
	for id in _ids:
		var def := _registry.get_definition(id)
		var domain := _first_domain(def)
		if domain.is_empty():
			continue
		for port in def.inputs:
			var to_type: int = port["type"]
			for src_type in SGSTypes.ShaderType.values():
				var src := _producer(src_type, domain)
				if src.is_empty():
					continue
				for via_reroute in [false, true]:
					_cast_case(def, domain, port, src, src_type, to_type, via_reroute)


func _cast_case(def: ShaderNodeDefinition, domain: String, port: Dictionary,
		src: String, src_type: int, to_type: int, via_reroute: bool) -> void:
	var doc := _new_doc(domain)
	var nid := _node_under_test(doc, def, domain, port["id"])
	var sid := _add_source(doc, src, 0)
	var src_port: String = _registry.get_definition(src).outputs[0]["id"]
	if via_reroute:
		var r := doc.add_node("utility/reroute", Vector2(100, 0))
		doc.add_edge(sid, src_port, r, "in")
		doc.add_edge(r, "out", nid, port["id"])
	else:
		doc.add_edge(sid, src_port, nid, port["id"])
	var what := "cast %s.%s <- %s(%s)%s [%s]" % [def.id, port["id"],
			src, TypeSystem.type_to_display_name(src_type), " via reroute" if via_reroute else "", domain]
	var compatible := TypeSystem.are_compatible(src_type, to_type)
	var result := ShaderGraphCompiler.new().compile_gd(doc)
	var codes := _codes(result)
	if result["success"]:
		if not compatible:
			_bug("incompatible-accepted", what)
			return
		_submit(what, result["shader_code"])
	elif compatible:
		if not _only_stage_codes(codes):
			_bug("compatible-rejected", what, codes)
	elif not codes.has("E010"):
		_bug("incompatible-without-E010", what, codes)


# ---------------------------------------------------------------------------
# Sweep 2: values crossing stages (varyings)
# ---------------------------------------------------------------------------

func _sweep_stages() -> void:
	for domain in _DOMAINS:
		var stages: Array = _DOMAIN_STAGES[domain]
		for from_stage in stages:
			for to_stage in stages:
				for src_type in [SGSTypes.ShaderType.FLOAT, SGSTypes.ShaderType.VEC2,
						SGSTypes.ShaderType.VEC3, SGSTypes.ShaderType.VEC4,
						SGSTypes.ShaderType.COLOR, SGSTypes.ShaderType.MAT4]:
					for via_reroute in [false, true]:
						_stage_case(domain, from_stage, to_stage, src_type, via_reroute)


## A computed (non-uniform) value of `src_type` made in `from_stage` and consumed
## by a pass-through node in `to_stage`.
func _stage_case(domain: String, from_stage: String, to_stage: String,
		src_type: int, via_reroute: bool) -> void:
	var pass_id := _pass_through(src_type)
	if pass_id.is_empty():
		return
	var pdef := _registry.get_definition(pass_id)
	if not pdef.supports_domain(_DOMAIN_FLAGS[domain]):
		return
	if not pdef.supports_stage(_STAGE_FLAGS[from_stage]) or not pdef.supports_stage(_STAGE_FLAGS[to_stage]):
		return
	var doc := _new_doc(domain)
	var producer := _producer(src_type, domain)
	var p := _add_source(doc, producer, 0)
	var a := doc.add_node(pass_id, Vector2(100, 0))
	doc.get_node(a).set_stage_scope(from_stage)
	doc.add_edge(p, _registry.get_definition(producer).outputs[0]["id"], a, pdef.inputs[0]["id"])
	var b := doc.add_node(pass_id, Vector2(300, 0))
	doc.get_node(b).set_stage_scope(to_stage)
	var out_port: String = pdef.outputs[0]["id"]
	if via_reroute:
		var r := doc.add_node("utility/reroute", Vector2(200, 0))
		doc.add_edge(a, out_port, r, "in")
		doc.add_edge(r, "out", b, pdef.inputs[0]["id"])
	else:
		doc.add_edge(a, out_port, b, pdef.inputs[0]["id"])
	var what := "stage %s %s->%s %s%s" % [domain, from_stage, to_stage,
			TypeSystem.type_to_display_name(src_type), " via reroute" if via_reroute else ""]
	var result := ShaderGraphCompiler.new().compile_gd(doc)
	var legal := StageResolver.stage_rank(from_stage) <= StageResolver.stage_rank(to_stage) \
			and not (from_stage == "light" and to_stage != "light") \
			and (from_stage == to_stage or ["spatial", "canvas_item", "fullscreen"].has(domain))
	if result["success"]:
		if not legal:
			_bug("illegal-stage-accepted", what)
			return
		_submit(what, result["shader_code"])
	elif legal:
		_bug("legal-stage-rejected", what, _codes(result))


## A node that takes and returns `type` unchanged in spirit (only used to place a
## computed value in a chosen stage).
func _pass_through(type: int) -> String:
	match type:
		SGSTypes.ShaderType.FLOAT: return "math/one_minus"
		SGSTypes.ShaderType.VEC2: return "vector2/one_minus"
		SGSTypes.ShaderType.VEC3: return "vector/one_minus"
		SGSTypes.ShaderType.VEC4, SGSTypes.ShaderType.COLOR: return "color/one_minus"
		SGSTypes.ShaderType.MAT4: return "matrix/transpose"
	return ""


# ---------------------------------------------------------------------------
# Sweep 3: random graphs
# ---------------------------------------------------------------------------

func _sweep_fuzz(count: int) -> void:
	for seed_i in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + seed_i
		var domain: String = _DOMAINS[rng.randi() % _DOMAINS.size()]
		var doc := _random_graph(rng, domain)
		var what := "fuzz seed=%d %s nodes=%d edges=%d" % [rng.seed, domain,
				doc.get_all_nodes().size(), doc.get_all_edges().size()]
		var result := ShaderGraphCompiler.new().compile_gd(doc)
		if result["success"]:
			_submit(what, result["shader_code"])
		elif not _only_stage_codes(_codes(result)):
			_bug("fuzz-rejected", what, _codes(result))


func _random_graph(rng: RandomNumberGenerator, domain: String) -> ShaderGraphDocument:
	var doc := _new_doc(domain)
	var flag: int = _DOMAIN_FLAGS[domain]
	var pool: Array = []
	for id in _ids:
		var def := _registry.get_definition(id)
		if def.supports_domain(flag) and not id.begins_with("output/") and not id.begins_with("parameter/"):
			pool.append(id)
	# Domain outputs other than the main one (e.g. vertex offset).
	for id in _ids:
		if id.begins_with("output/") and id != _MAIN_OUTPUT[domain] \
				and _registry.get_definition(id).supports_domain(flag) and rng.randf() < 0.5:
			pool.append(id)
	var created: Array = []   # [node_id, def]
	var n := rng.randi_range(3, 14)
	for i in n:
		var id: String = pool[rng.randi() % pool.size()]
		# Repeat an earlier node now and then: duplicates must not collide.
		if not created.is_empty() and rng.randf() < 0.15:
			id = (created[rng.randi() % created.size()][1] as ShaderNodeDefinition).id
		if id.begins_with("output/") and not _find(doc, id).is_empty():
			continue  # one of each output node per graph (E031)
		var def := _registry.get_definition(id)
		var nid := doc.add_node(id, Vector2(i * 150, 0))
		if rng.randf() < 0.25:
			var stages: Array = []
			for s in _DOMAIN_STAGES[domain]:
				if def.supports_stage(_STAGE_FLAGS[s]):
					stages.append(s)
			if not stages.is_empty():
				doc.get_node(nid).set_stage_scope(stages[rng.randi() % stages.size()])
		for port in def.inputs:
			var t: int = port["type"]
			if t == SGSTypes.ShaderType.SAMPLER2D or t == SGSTypes.ShaderType.SAMPLER_CUBE:
				var src := _add_source(doc, _producer(t, domain), i)
				doc.add_edge(src, "value", nid, port["id"])
				continue
			if created.is_empty() or rng.randf() > 0.7:
				continue
			_connect_random(rng, doc, created, nid, port)
		if not def.outputs.is_empty():
			created.append([nid, def])
	# Subgraph instances, wired like any other node.
	if not _subgraphs.is_empty() and rng.randf() < 0.3:
		var path: String = _subgraphs[rng.randi() % _subgraphs.size()]
		var sg := doc.add_node("utility/subgraph", Vector2(0, 400))
		doc.get_node(sg).set_property("subgraph_path", path)
		if rng.randf() < 0.25:
			doc.get_node(sg).set_stage_scope(_DOMAIN_STAGES[domain][rng.randi() % _DOMAIN_STAGES[domain].size()])
		var contract := SubgraphContract.load_contract_from_path(path)
		for port in contract.get("inputs", []):
			if not created.is_empty() and rng.randf() < 0.8:
				_connect_random(rng, doc, created, sg, port)
		var outs := []
		for port in contract.get("outputs", []):
			outs.append({"id": port["id"], "type": port["type"]})
		var sg_def := ShaderNodeDefinition.new()
		sg_def.id = "utility/subgraph"
		sg_def.outputs = outs
		created.append([sg, sg_def])
	# Feed the main output from random compatible outputs.
	var out_def := _registry.get_definition(_MAIN_OUTPUT[domain])
	var out_id := _find(doc, _MAIN_OUTPUT[domain])
	for port in out_def.inputs:
		if rng.randf() < 0.6 and not created.is_empty():
			_connect_random(rng, doc, created, out_id, port)
	return doc


func _connect_random(rng: RandomNumberGenerator, doc: ShaderGraphDocument,
		created: Array, to_id: String, port: Dictionary) -> void:
	var options: Array = []
	for entry in created:
		var def: ShaderNodeDefinition = entry[1]
		for o in def.outputs:
			if TypeSystem.are_compatible(o["type"], port["type"]):
				options.append([entry[0], o["id"]])
	if options.is_empty():
		return
	var pick: Array = options[rng.randi() % options.size()]
	if rng.randf() < 0.2:
		var r := doc.add_node("utility/reroute", Vector2.ZERO)
		doc.add_edge(pick[0], pick[1], r, "in")
		doc.add_edge(r, "out", to_id, port["id"])
	else:
		doc.add_edge(pick[0], pick[1], to_id, port["id"])


# ---------------------------------------------------------------------------
# Sweep: Custom Function with every input/output type
# ---------------------------------------------------------------------------

func _sweep_custom_function() -> void:
	for in_t in SubgraphContract.CUSTOM_FUNCTION_TYPES:
		for out_t in SubgraphContract.CUSTOM_FUNCTION_TYPES:
			for domain in ["spatial", "canvas_item"]:
				var doc := _new_doc(domain)
				var cf := doc.add_node("utility/custom_function", Vector2(300, 0))
				var n := doc.get_node(cf)
				n.set_property("input_type", in_t)
				n.set_property("output_type", out_t)
				# A body of the output type built from inputs of the input type.
				var glsl_out := TypeSystem.type_to_glsl(SubgraphContract.type_name_to_enum(out_t))
				var arg := "({a} + {b}) * 0.5"
				var body := ("%s(%s)" % [glsl_out, arg]) if in_t == out_t or TypeSystem.type_to_glsl(SubgraphContract.type_name_to_enum(in_t)) == "float" \
						else "%s(length(%s))" % [glsl_out, arg]
				n.set_property("body", body)
				var src := _add_source(doc, _producer(SubgraphContract.type_name_to_enum(in_t), domain), 0)
				doc.add_edge(src, "value", cf, "a")
				# Consume the result with a node of exactly that type.
				var sink := _pass_through(SubgraphContract.type_name_to_enum(out_t))
				var k := doc.add_node(sink, Vector2(500, 0))
				doc.add_edge(cf, "result", k, _registry.get_definition(sink).inputs[0]["id"])
				var what := "custom in=%s out=%s [%s]" % [in_t, out_t, domain]
				var result := ShaderGraphCompiler.new().compile_gd(doc)
				if result["success"]:
					_submit(what, result["shader_code"])
				else:
					_bug("custom-rejected", what, _codes(result))
# Sweep: preset library
# ---------------------------------------------------------------------------

func _sweep_presets() -> void:
	var presets := PresetLibrary.list(true)
	if presets.is_empty():
		_bug("no-presets", "PresetLibrary found nothing in %s" % PresetLibrary.PRESET_DIR)
	for p in presets:
		for domain in _DOMAINS:
			if (int(p["domains"]) & int(_DOMAIN_FLAGS[domain])) == 0:
				continue
			var doc := _new_doc(domain)
			var sg := doc.add_node("utility/subgraph", Vector2(300, 0))
			doc.get_node(sg).set_property("subgraph_path", p["path"])
			var contract := SubgraphContract.load_contract_from_path(p["path"])
			var y := 0
			for port in contract.get("outputs", []):
				var sink := _pass_through(int(port["type"]))
				var k := doc.add_node(sink, Vector2(600, y * 100))
				doc.add_edge(sg, port["id"], k, _registry.get_definition(sink).inputs[0]["id"])
				y += 1
			var what := "preset %s [%s]" % [p["name"], domain]
			var result := ShaderGraphCompiler.new().compile_gd(doc)
			if result["success"]:
				_submit(what, result["shader_code"])
			else:
				_bug("preset-rejected", what, _codes(result))


# ---------------------------------------------------------------------------
# Sweep: parameters named like helper internals
# ---------------------------------------------------------------------------

func _sweep_shadowing() -> void:
	var word := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	for id in _ids:
		var def := _registry.get_definition(id)
		if def.helper_functions.is_empty() or id.begins_with("output/"):
			continue
		var domain := _first_domain(def)
		if domain.is_empty():
			continue
		var names: Dictionary = {}
		for hf in def.helper_functions:
			for m in word.search_all(hf):
				var w := m.get_string()
				if ValidationEngine.is_valid_parameter_name(w):
					names[w] = true
		for w in names:
			var doc := _new_doc(domain)
			_node_under_test(doc, def, domain, "")
			var p := doc.add_node("parameter/float", Vector2.ZERO)
			doc.get_node(p).set_property("param_name", w)
			var sink := doc.add_node("math/one_minus", Vector2(300, 300))
			doc.add_edge(p, "value", sink, "x")
			var what := "shadow %s param=%s [%s]" % [id, w, domain]
			var result := ShaderGraphCompiler.new().compile_gd(doc)
			if result["success"]:
				_submit(what, result["shader_code"])
			elif not _only_stage_codes(_codes(result)):
				_bug("shadow-rejected", what, _codes(result))


# ---------------------------------------------------------------------------
# Sweep 4: subgraphs
# ---------------------------------------------------------------------------

const _SG_DIR := "user://sgs_combinations"
var _subgraphs: Array = []


## Writes the subgraph fixtures (also used by the fuzz sweep).
func _write_subgraphs() -> void:
	if not _subgraphs.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_SG_DIR)
	# A: vec3 in → (reroute) → one_minus → vec3 out; float in → sin → float out.
	var a := ShaderGraphDocument.new()
	a.set_shader_domain("subgraph")
	a.set_name("A")
	var av := _sg_port(a, "subgraph/input", "v", "vec3", Vector2(0, 0))
	var af := _sg_port(a, "subgraph/input", "f", "float", Vector2(0, 100))
	var r := a.add_node("utility/reroute", Vector2(100, 0))
	var om := a.add_node("vector/one_minus", Vector2(200, 0))
	var sn := a.add_node("trig/sin", Vector2(200, 100))
	var ao := _sg_port(a, "subgraph/output", "rgb", "vec3", Vector2(400, 0))
	var ao2 := _sg_port(a, "subgraph/output", "wave", "float", Vector2(400, 100))
	a.add_edge(av, "value", r, "in")
	a.add_edge(r, "out", om, "v")
	a.add_edge(af, "value", sn, _first_input("trig/sin"))
	a.add_edge(om, "result", ao, "value")
	a.add_edge(sn, _first_output("trig/sin"), ao2, "value")
	var path_a := _SG_DIR.path_join("a.gssubgraph")
	GraphSerializer.new().save(a, path_a)
	# B: nests A and adds a noise node (helper functions inside a subgraph).
	var b := ShaderGraphDocument.new()
	b.set_shader_domain("subgraph")
	b.set_name("B")
	var bf := _sg_port(b, "subgraph/input", "f", "float", Vector2(0, 0))
	var inner := b.add_node("utility/subgraph", Vector2(150, 0))
	b.get_node(inner).set_property("subgraph_path", path_a)
	var contract := SubgraphContract.load_contract_from_path(path_a)
	var noise := b.add_node("noise/gradient", Vector2(150, 150))
	var add := b.add_node("math/add", Vector2(300, 0))
	var bo := _sg_port(b, "subgraph/output", "out", "float", Vector2(450, 0))
	for port in contract["inputs"]:
		b.add_edge(bf, "value", inner, port["id"])
	for port in contract["outputs"]:
		if int(port["type"]) == SGSTypes.ShaderType.FLOAT:
			b.add_edge(inner, port["id"], add, "a")
	b.add_edge(noise, "result", add, "b")
	b.add_edge(add, "result", bo, "value")
	var path_b := _SG_DIR.path_join("b.gssubgraph")
	GraphSerializer.new().save(b, path_b)
	_subgraphs = [path_a, path_b]


func _sg_port(doc: ShaderGraphDocument, def_id: String, port_name: String,
		type_name: String, pos: Vector2) -> String:
	var nid := doc.add_node(def_id, pos)
	var is_input := def_id == "subgraph/input"
	doc.get_node(nid).set_property("input_name" if is_input else "output_name", port_name)
	doc.get_node(nid).set_property("input_type" if is_input else "output_type", type_name)
	doc.get_node(nid).set_property("port_id", port_name)
	return nid


func _first_input(def_id: String) -> String:
	return _registry.get_definition(def_id).inputs[0]["id"]


func _first_output(def_id: String) -> String:
	return _registry.get_definition(def_id).outputs[0]["id"]


func _sweep_subgraphs() -> void:
	_write_subgraphs()
	for path in _subgraphs:
		var contract := SubgraphContract.load_contract_from_path(path)
		for domain in _DOMAINS:
			var stages: Array = _DOMAIN_STAGES[domain]
			for sg_stage in [""] + stages:
				for consumer_stage in stages:
					for twice in [false, true]:
						_subgraph_case(path, contract, domain, sg_stage, consumer_stage, twice)


## param → subgraph (optionally pinned) → each float output read by a one_minus
## pinned to `consumer_stage`; a second consumer in fragment when there is one.
func _subgraph_case(path: String, contract: Dictionary, domain: String,
		sg_stage: String, consumer_stage: String, twice: bool) -> void:
	var doc := _new_doc(domain)
	var copies := 2 if twice else 1
	for c in copies:
		var sg := doc.add_node("utility/subgraph", Vector2(200, c * 200))
		doc.get_node(sg).set_property("subgraph_path", path)
		if not sg_stage.is_empty():
			doc.get_node(sg).set_stage_scope(sg_stage)
		for port in contract["inputs"]:
			var producer := _producer(int(port["type"]), domain)
			var src := _add_source(doc, producer, c)
			doc.add_edge(src, "value", sg, port["id"])
		for port in contract["outputs"]:
			var pass_id := _pass_through(int(port["type"]))
			var consumer := doc.add_node(pass_id, Vector2(400, c * 200))
			doc.get_node(consumer).set_stage_scope(consumer_stage)
			doc.add_edge(sg, port["id"], consumer, _first_input(pass_id))
			if consumer_stage != "fragment" and _DOMAIN_STAGES[domain].has("fragment"):
				var other := doc.add_node(pass_id, Vector2(400, c * 200 + 100))
				doc.get_node(other).set_stage_scope("fragment")
				doc.add_edge(sg, port["id"], other, _first_input(pass_id))
	var what := "subgraph %s %s sg=%s consumer=%s%s" % [path.get_file(), domain,
			sg_stage if not sg_stage.is_empty() else "auto", consumer_stage, " x2" if twice else ""]
	var result := ShaderGraphCompiler.new().compile_gd(doc)
	if result["success"]:
		_submit(what, result["shader_code"])
	elif not _only_stage_codes(_codes(result)):
		_bug("subgraph-rejected", what, _codes(result))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _new_doc(domain: String) -> ShaderGraphDocument:
	var doc := ShaderGraphDocument.new()
	doc.set_name("combo")
	doc.set_shader_domain(domain)
	doc.add_node(_MAIN_OUTPUT[domain], Vector2(900, 0))
	return doc


## Adds the node under test; output nodes reuse the document's main output.
func _node_under_test(doc: ShaderGraphDocument, def: ShaderNodeDefinition, domain: String,
		tested_port: String) -> String:
	if def.id == _MAIN_OUTPUT[domain]:
		return _find(doc, def.id)
	var nid := doc.add_node(def.id, Vector2(500, 0))
	var i := 1
	for port in def.inputs:
		var t: int = port["type"]
		if port["id"] != tested_port and \
				(t == SGSTypes.ShaderType.SAMPLER2D or t == SGSTypes.ShaderType.SAMPLER_CUBE):
			var src := _add_source(doc, _producer(t, domain), i)
			doc.add_edge(src, "value", nid, port["id"])
		i += 1
	return nid


func _add_source(doc: ShaderGraphDocument, id: String, index: int) -> String:
	var nid := doc.add_node(id, Vector2(0, index * 80))
	if id.begins_with("parameter/"):
		doc.get_node(nid).set_property("param_name", "p_%s_%d" % [id.get_file(), doc.get_all_nodes().size()])
	return nid


## A source node whose first output has exactly `type` and that works in `domain`.
func _producer(type: int, domain: String) -> String:
	match type:
		SGSTypes.ShaderType.FLOAT: return "parameter/float"
		SGSTypes.ShaderType.INT: return "parameter/int"
		SGSTypes.ShaderType.VEC2: return "parameter/vec2"
		SGSTypes.ShaderType.VEC3: return "parameter/vec3"
		SGSTypes.ShaderType.VEC4: return "parameter/vec4"
		SGSTypes.ShaderType.COLOR: return "parameter/color"
		SGSTypes.ShaderType.SAMPLER2D: return "parameter/texture2d"
		SGSTypes.ShaderType.SAMPLER_CUBE: return "parameter/sampler_cube"
	var flag: int = _DOMAIN_FLAGS[domain]
	for id in _ids:
		var def := _registry.get_definition(id)
		if id.begins_with("output/") or def.outputs.is_empty() or not def.supports_domain(flag):
			continue
		if int(def.outputs[0]["type"]) != type:
			continue
		var needs_input := false
		for p in def.inputs:
			if int(p["type"]) in [SGSTypes.ShaderType.SAMPLER2D, SGSTypes.ShaderType.SAMPLER_CUBE]:
				needs_input = true
		if not needs_input:
			return id
	return ""


func _first_domain(def: ShaderNodeDefinition) -> String:
	for domain in _DOMAINS:
		if def.supports_domain(_DOMAIN_FLAGS[domain]):
			if def.id.begins_with("output/") and def.id != _MAIN_OUTPUT[domain] \
					and _MAIN_OUTPUT.values().has(def.id):
				continue
			return domain
	return ""


func _find(doc: ShaderGraphDocument, def_id: String) -> String:
	for n in doc.get_all_nodes():
		if (n as ShaderGraphNodeInstance).definition_id == def_id:
			return (n as ShaderGraphNodeInstance).id
	return ""


func _codes(result: Dictionary) -> Array:
	var codes: Array = []
	for issue in result.get("issues", []):
		if int(issue.get("severity", 0)) >= 2:
			codes.append(str(issue.get("code", "?")))
	return codes


func _only_stage_codes(codes: Array) -> bool:
	if codes.is_empty():
		return false
	for c in codes:
		if not _STAGE_CODES.has(c):
			return false
	return true


func _submit(what: String, code: String) -> void:
	_cases += 1
	printerr("@@CASE " + what)
	_parse(code)


## Godot parses lazily: assigning the shader to a material is what compiles it
## (after the first frame), and errors go to stderr.
func _parse(code: String) -> void:
	var sh := Shader.new()
	sh.code = code
	_material.shader = sh


func _bug(kind: String, what: String, codes: Array = []) -> void:
	_bugs += 1
	printerr("@@BUG %s :: %s %s" % [kind, what, str(codes) if not codes.is_empty() else ""])
