## Inlines every Subgraph node into its parent graph before compilation.
##
## A subgraph is replaced by copies of its inner nodes (ids prefixed with
## "<subgraph node id>_sg_"), so stage placement, varyings, casts and validation
## treat them like nodes the user placed directly. Nested subgraphs are inlined
## recursively; reroutes are removed first (see ShaderGraphDocument.without_reroutes).
##
## Each value port of the subgraph becomes a hidden typed "port" node
## (subgraph/port_<type>): the parent's wire feeds it, so the value is first cast to
## the type the subgraph declares, exactly as the contract says, and an unconnected
## input falls back to the inline value set on the Subgraph node, then to the
## input's default_value, then zero.
## Texture ports cannot be stored in a local variable, so they are rewired straight
## through instead.
class_name SubgraphFlattener

const SUBGRAPH_ID := "utility/subgraph"
const PORT_PREFIX := "subgraph/port_"
const ID_SEPARATOR := "_sg_"
const MAX_DEPTH := 8

const _PORT_TYPES := {
	"float": SGSTypes.ShaderType.FLOAT,
	"vec2": SGSTypes.ShaderType.VEC2,
	"vec3": SGSTypes.ShaderType.VEC3,
	"vec4": SGSTypes.ShaderType.VEC4,
	"color": SGSTypes.ShaderType.COLOR,
}


## Registers the hidden port nodes the flattener inserts.
static func register(registry: NodeRegistry) -> void:
	for type_name in _PORT_TYPES:
		var t: int = _PORT_TYPES[type_name]
		var def := ShaderNodeDefinition.new()
		def.id = PORT_PREFIX + type_name
		def.display_name = "Subgraph Port (%s)" % type_name
		def.category = "Subgraph"
		def.hidden = true
		def.inputs = [{"id": "in", "name": "In", "type": t, "default": null, "optional": false}]
		def.outputs = [{"id": "value", "name": "Value", "type": t, "default": null, "optional": false}]
		def.compiler_template = "%s {value} = {in};" % TypeSystem.type_to_glsl(t)
		registry.register_definition(def)


## The node id a flattened node came from in `doc` (itself when it was not inlined).
static func outer_node_id(node_id: String) -> String:
	var i := node_id.find(ID_SEPARATOR)
	return node_id if i < 0 else node_id.substr(0, i)


static func has_subgraphs(doc: ShaderGraphDocument) -> bool:
	for n in doc.get_all_nodes():
		if (n as ShaderGraphNodeInstance).definition_id == SUBGRAPH_ID:
			return true
	return false


## `doc` without reroutes and with every subgraph inlined. Returns the reroute-free
## document itself when there is nothing to inline.
static func flatten(doc: ShaderGraphDocument) -> ShaderGraphDocument:
	return _flatten(doc.without_reroutes(), 0, [])


static func _flatten(doc: ShaderGraphDocument, depth: int, stack: Array) -> ShaderGraphDocument:
	if not has_subgraphs(doc):
		return doc
	var out := doc.empty_copy()
	var nodes: Array = []
	var edges: Array = []
	var subgraph_nodes: Dictionary = {}
	for n in doc.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		if node.definition_id == SUBGRAPH_ID:
			subgraph_nodes[node.id] = node
		else:
			nodes.append(node)
	# Edges between regular nodes are kept; edges touching a subgraph are rebuilt.
	var into_subgraph: Dictionary = {}   # "sg::port" -> [from_node, from_port]
	var out_of_subgraph: Array = []      # edges leaving a subgraph
	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		var from_sg := subgraph_nodes.has(edge.from_node_id)
		var to_sg := subgraph_nodes.has(edge.to_node_id)
		if not from_sg and not to_sg:
			edges.append(edge)
			continue
		if to_sg:
			into_subgraph["%s::%s" % [edge.to_node_id, edge.to_port_id]] = [edge.from_node_id, edge.from_port_id]
		if from_sg:
			out_of_subgraph.append(edge)

	# Where each subgraph output port reads from once inlined: "sg::port" -> [node, port].
	# Subgraphs are inlined upstream first, so one feeding another resolves.
	var output_source: Dictionary = {}
	for sg_id in _upstream_first(subgraph_nodes, into_subgraph):
		_inline(subgraph_nodes[sg_id], depth, stack, into_subgraph, output_source, nodes, edges)
	for e in out_of_subgraph:
		var edge := e as ShaderGraphEdge
		if subgraph_nodes.has(edge.to_node_id):
			continue  # wired when the downstream subgraph was inlined
		var src: Array = output_source.get("%s::%s" % [edge.from_node_id, edge.from_port_id], [])
		if src.is_empty():
			continue  # unknown port or unloadable subgraph: the consumer keeps its default
		edges.append(_edge(edge.id, src[0], src[1], edge.to_node_id, edge.to_port_id))
	out.set_nodes(nodes)
	out.set_edges(edges)
	return out


## Subgraph node ids ordered so a subgraph comes after every subgraph feeding it
## (any cycle is left to validation and appended as is).
static func _upstream_first(subgraph_nodes: Dictionary, into_subgraph: Dictionary) -> Array:
	var deps: Dictionary = {}
	for sg_id in subgraph_nodes:
		deps[sg_id] = []
	for key in into_subgraph:
		var to_id: String = String(key).get_slice("::", 0)
		var from_id: String = into_subgraph[key][0]
		if subgraph_nodes.has(from_id) and deps.has(to_id):
			deps[to_id].append(from_id)
	var ordered: Array = []
	var ids: Array = subgraph_nodes.keys()
	ids.sort()
	var progress := true
	while ordered.size() < ids.size() and progress:
		progress = false
		for sg_id in ids:
			if ordered.has(sg_id):
				continue
			var ready := true
			for d in deps[sg_id]:
				if not ordered.has(d):
					ready = false
			if ready:
				ordered.append(sg_id)
				progress = true
	for sg_id in ids:
		if not ordered.has(sg_id):
			ordered.append(sg_id)
	return ordered


static func _inline(sg: ShaderGraphNodeInstance, depth: int, stack: Array,
		into_subgraph: Dictionary, output_source: Dictionary,
		nodes: Array, edges: Array) -> void:
	var path := SubgraphContract.resolve_subgraph_path(str(sg.get_property("subgraph_path")) \
			if sg.get_property("subgraph_path") != null else "")
	if path.is_empty() or depth >= MAX_DEPTH or stack.has(path):
		return
	var inner_doc := GraphSerializer.new().load(path)
	if inner_doc == null or inner_doc.get_shader_domain() != "subgraph":
		return
	var inner := _flatten(inner_doc.without_reroutes(), depth + 1, stack + [path])
	var prefix := sg.id + ID_SEPARATOR
	var pinned := sg.stage_scope in ["vertex", "fragment", "light"]

	# Parent-side source of each subgraph input, resolving subgraph → subgraph chains
	# through output_source when the upstream subgraph is already inlined.
	var input_src: Dictionary = {}   # inner subgraph/input node id -> [node, port] or []
	var redirect: Dictionary = {}    # "inner_node::port" -> [node, port] in the parent
	for n in inner.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		match node.definition_id:
			"subgraph/input":
				var cid := SubgraphContract.contract_id_for_node(node, true)
				var src: Array = into_subgraph.get("%s::%s" % [sg.id, cid], [])
				if not src.is_empty() and output_source.has("%s::%s" % [src[0], src[1]]):
					src = output_source["%s::%s" % [src[0], src[1]]]
				var type_name := SubgraphContract.normalize_type_name(SubgraphContract.input_port_type_name(node))
				if _PORT_TYPES.has(type_name):
					var port := _port_node(prefix + node.id, type_name, node.position, sg, pinned)
					# Unwired: the value typed on the Subgraph node, else the input's own
					# default_value (a literal or a built-in such as UV or TIME).
					var inline_value = sg.get_property(cid)
					if inline_value == null or str(inline_value) == "":
						inline_value = node.get_property("default_value")
					if inline_value != null and str(inline_value) != "":
						port.set_property("in", inline_value)
					nodes.append(port)
					if not src.is_empty():
						edges.append(_edge("%s%s_in" % [prefix, node.id], src[0], src[1], port.id, "in"))
					redirect["%s::value" % node.id] = [port.id, "value"]
				else:
					redirect["%s::value" % node.id] = src
			"subgraph/output":
				pass
			_:
				var copy := ShaderGraphNodeInstance.new()
				copy.id = prefix + node.id
				copy.definition_id = node.definition_id
				copy.title = node.title
				copy.position = node.position
				copy.properties = node.properties
				copy.stage_scope = node.stage_scope
				if pinned and not (copy.stage_scope in ["vertex", "fragment", "light"]):
					copy.stage_scope = sg.stage_scope
				nodes.append(copy)

	for e in inner.get_all_edges():
		var edge := e as ShaderGraphEdge
		var to_node := inner.get_node(edge.to_node_id)
		if to_node == null:
			continue
		var from_key := "%s::%s" % [edge.from_node_id, edge.from_port_id]
		var src: Array = redirect.get(from_key, [prefix + edge.from_node_id, edge.from_port_id])
		if src.is_empty():
			continue  # texture input left unconnected by the parent
		if to_node.definition_id == "subgraph/output":
			var cid := SubgraphContract.contract_id_for_node(to_node, false)
			var type_name := SubgraphContract.normalize_type_name(SubgraphContract.output_port_type_name(to_node))
			if _PORT_TYPES.has(type_name):
				var port := _port_node(prefix + to_node.id, type_name, to_node.position, sg, pinned)
				nodes.append(port)
				edges.append(_edge(prefix + edge.id, src[0], src[1], port.id, "in"))
				output_source["%s::%s" % [sg.id, cid]] = [port.id, "value"]
			else:
				output_source["%s::%s" % [sg.id, cid]] = src
			continue
		edges.append(_edge(prefix + edge.id, src[0], src[1], prefix + edge.to_node_id, edge.to_port_id))

	# Outputs with nothing wired inside still exist: give them a zero port node.
	for n in inner.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		if node.definition_id != "subgraph/output":
			continue
		var cid := SubgraphContract.contract_id_for_node(node, false)
		if output_source.has("%s::%s" % [sg.id, cid]):
			continue
		var type_name := SubgraphContract.normalize_type_name(SubgraphContract.output_port_type_name(node))
		if _PORT_TYPES.has(type_name):
			var port := _port_node(prefix + node.id, type_name, node.position, sg, pinned)
			nodes.append(port)
			output_source["%s::%s" % [sg.id, cid]] = [port.id, "value"]


static func _port_node(id: String, type_name: String, pos: Vector2,
		sg: ShaderGraphNodeInstance, pinned: bool) -> ShaderGraphNodeInstance:
	var port := ShaderGraphNodeInstance.new()
	port.id = id
	port.definition_id = PORT_PREFIX + type_name
	port.title = port.definition_id
	port.position = sg.position + pos * 0.01
	port.properties = {}
	if pinned:
		port.stage_scope = sg.stage_scope
	return port


static func _edge(id: String, from_node: String, from_port: String,
		to_node: String, to_port: String) -> ShaderGraphEdge:
	var e := ShaderGraphEdge.new()
	e.id = id
	e.from_node_id = from_node
	e.from_port_id = from_port
	e.to_node_id = to_node
	e.to_port_id = to_port
	return e
