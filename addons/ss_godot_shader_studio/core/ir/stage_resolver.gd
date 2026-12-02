## Decides which shader stage ("vertex", "fragment" or "light") each node is emitted in.
##
## Rules, in priority order:
##   1. An explicit `stage_scope` ("vertex" / "fragment" / "light") always wins.
##   2. A definition that supports exactly one stage is pinned to it.
##   3. Stage-agnostic nodes follow their consumers: when every consumer lives in an
##      earlier stage than fragment (vertex) or every consumer lives in light, the node
##      moves there too. Otherwise it stays in fragment, the historical default.
##   4. A node never moves before the stage its own inputs come from; in that case it
##      keeps the later stage and validation reports the cross-stage edge.
##
## Stage-agnostic nodes with no consumers stay in fragment.
class_name StageResolver

const VERTEX := "vertex"
const FRAGMENT := "fragment"
const LIGHT := "light"

const _ORDER := {VERTEX: 0, FRAGMENT: 1, LIGHT: 2}


## Uniforms (parameter nodes) are readable from every stage and never need a varying.
static func is_stage_free(definition_id: String) -> bool:
	return definition_id.begins_with("parameter/")


static func stage_rank(stage: String) -> int:
	return _ORDER.get(stage, 1)


## Returns {node_id: stage} for every node whose definition is known.
static func resolve(doc: ShaderGraphDocument, registry: NodeRegistry) -> Dictionary:
	var defs: Dictionary = {}
	var consumers: Dictionary = {}
	var producers: Dictionary = {}
	for n in doc.get_all_nodes():
		var node := n as ShaderGraphNodeInstance
		if node == null:
			continue
		var def := registry.get_definition(node.definition_id)
		if def == null:
			continue
		defs[node.id] = def
		consumers[node.id] = []
		producers[node.id] = []
	for e in doc.get_all_edges():
		var edge := e as ShaderGraphEdge
		if edge == null or not defs.has(edge.from_node_id) or not defs.has(edge.to_node_id):
			continue
		consumers[edge.from_node_id].append(edge.to_node_id)
		producers[edge.to_node_id].append(edge.from_node_id)

	var order := _topological_order(defs.keys(), consumers, producers)

	# Forward pass: the earliest stage each node can run in, given its producers.
	var earliest: Dictionary = {}
	for node_id in order:
		var fixed := fixed_stage(doc.get_node(node_id), defs[node_id])
		if not fixed.is_empty():
			earliest[node_id] = fixed
			continue
		var rank := 0
		for p in producers[node_id]:
			rank = maxi(rank, stage_rank(earliest.get(p, FRAGMENT)))
		earliest[node_id] = _stage_for_rank(rank)

	# Backward pass: flexible nodes follow their consumers.
	var stages: Dictionary = {}
	for i in range(order.size() - 1, -1, -1):
		var node_id: String = order[i]
		var node := doc.get_node(node_id)
		var def: ShaderNodeDefinition = defs[node_id]
		var fixed := fixed_stage(node, def)
		if not fixed.is_empty():
			stages[node_id] = fixed
			continue
		var chosen := FRAGMENT
		var cons: Array = consumers[node_id]
		if not cons.is_empty():
			var all_same := true
			var first: String = stages.get(cons[0], FRAGMENT)
			for c in cons:
				if stages.get(c, FRAGMENT) != first:
					all_same = false
					break
			if all_same:
				chosen = first
			else:
				# Mixed consumers: run as early as any consumer needs it.
				var min_rank := 2
				for c in cons:
					min_rank = mini(min_rank, stage_rank(stages.get(c, FRAGMENT)))
				chosen = _stage_for_rank(min_rank)
				if chosen == LIGHT:
					chosen = FRAGMENT
		if stage_rank(chosen) < stage_rank(earliest[node_id]):
			chosen = earliest[node_id]
		if not def.supports_stage(_flag(chosen)):
			chosen = FRAGMENT if def.supports_stage(SGSTypes.STAGE_FRAGMENT) else _first_supported(def)
		stages[node_id] = chosen

	# Nodes dropped by the topological sort (cycles) still need an answer.
	for node_id in defs:
		if not stages.has(node_id):
			var fixed := fixed_stage(doc.get_node(node_id), defs[node_id])
			stages[node_id] = fixed if not fixed.is_empty() else FRAGMENT
	return stages


## The stage a node is pinned to regardless of the graph, or "" when it is flexible.
static func fixed_stage(node: ShaderGraphNodeInstance, def: ShaderNodeDefinition) -> String:
	if node != null and _ORDER.has(node.stage_scope):
		return node.stage_scope
	match def.stage_support:
		SGSTypes.STAGE_VERTEX:
			return VERTEX
		SGSTypes.STAGE_FRAGMENT:
			return FRAGMENT
		SGSTypes.STAGE_LIGHT:
			return LIGHT
	return ""


static func _flag(stage: String) -> int:
	match stage:
		VERTEX:
			return SGSTypes.STAGE_VERTEX
		LIGHT:
			return SGSTypes.STAGE_LIGHT
	return SGSTypes.STAGE_FRAGMENT


static func _stage_for_rank(rank: int) -> String:
	match rank:
		0:
			return VERTEX
		2:
			return LIGHT
	return FRAGMENT


static func _first_supported(def: ShaderNodeDefinition) -> String:
	if def.supports_stage(SGSTypes.STAGE_VERTEX):
		return VERTEX
	if def.supports_stage(SGSTypes.STAGE_LIGHT):
		return LIGHT
	return FRAGMENT


static func _topological_order(ids: Array, consumers: Dictionary, producers: Dictionary) -> Array:
	var in_degree: Dictionary = {}
	for id in ids:
		in_degree[id] = producers[id].size()
	var queue: Array = []
	for id in ids:
		if in_degree[id] == 0:
			queue.append(id)
	queue.sort()
	var out: Array = []
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		out.append(cur)
		for c in consumers[cur]:
			in_degree[c] -= 1
			if in_degree[c] == 0:
				queue.append(c)
	return out
