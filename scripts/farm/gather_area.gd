class_name GatherArea
extends Node3D
## A Woodlot or Quarry: a set of resource nodes (trees, rocks).
## Standing within reach of a node makes it drop items onto the stack at an
## interval; a depleted node regrows after a while.

@export var node_data: ResourceNodeData
@export var area_name: String = "Woodlot"
## Node positions in local X/Z.
@export var points: PackedVector2Array = PackedVector2Array()
## Where the area's signpost stands (local).
## v5: the unlock that opens this area ("" = always open).
@export var gate_id: StringName = &""
## False: too small to feed vehicle orders (play-test 20: the copse and the
## field stones give the first logs and stones for building; a pickup does
## not ask for them).
@export var feeds_orders: bool = true
@export var sign_position: Vector3 = Vector3.ZERO


var _nodes: Array = []      # {pos, left, regrow, timer, full, stump, shake}


func _ready() -> void:
	add_to_group("gather_areas")
	add_to_group("item_sources")
	add_to_group("producers")
	for i in points.size():
		var pos := Vector3(points[i].x, 0, points[i].y)
		var full := MeshKit.model(node_data.model)
		full.position = pos
		full.rotation.y = fmod(i * 2.399, TAU)
		# Play-test 9: a woodland, not a row of copies: the trees differ in height.
		if node_data.model == "wood_tree":
			full.scale = Vector3.ONE * (0.88 + 0.24 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0))
		add_child(full)
		var stump := MeshKit.model(node_data.depleted_model)
		stump.position = pos
		stump.visible = false
		add_child(stump)
		if node_data.solid:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.45
			cyl.height = 1.6
			shape.shape = cyl
			shape.position = pos + Vector3(0, 0.8, 0)
			body.add_child(shape)
			add_child(body)
		else:
			# Soft nodes (tall grass) stand a little out of line and throw no shadow.
			full.position += Vector3(sin(i * 12.9898) * 0.16, 0, cos(i * 78.233) * 0.16)
			stump.position = full.position
			for m: Node3D in [full, stump]:
				if m is GeometryInstance3D:
					(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nodes.append({"pos": pos, "left": node_data.yield_count, "regrow": 0.0, "timer": 0.0, "full": full, "stump": stump, "shake": 0.0})
	_build_sign()


func has_worker() -> bool:
	for h: Helper in get_tree().get_nodes_in_group("helpers"):
		if h.job == Helper.Job.GATHERER and h.visible and h.get_node_or_null(h.source_path) == self:
			return true
	return false


## v5: no crate. A signpost names the area and opens its info card.
func _build_sign() -> void:
	var post := MeshKit.model("sign")
	post.position = sign_position
	add_child(post)
	var holder := Node3D.new()
	holder.position = sign_position
	add_child(holder)
	Tappable.attach(holder, Vector3(1.4, 1.6, 1.4), _info)


func item_id() -> StringName:
	return node_data.item.id


func produced_items() -> Array:
	# Trees and rocks can be seen over the fence before their zone is open.
	if gate_id != &"" and not GameState.is_unlocked(gate_id):
		return []
	return [item_id()]


func get_source_container(_id: StringName) -> ItemContainer:
	return null


func get_dest_container(_id: StringName) -> ItemContainer:
	return null


func ready_count() -> int:
	var n := 0
	for node: Dictionary in _nodes:
		if int(node["left"]) > 0:
			n += 1
	return n


## The middle of its trees or rocks (the node itself may stand anywhere).
func centre() -> Vector3:
	if points.is_empty():
		return global_position
	var sum := Vector2.ZERO
	for p in points:
		sum += p
	sum /= points.size()
	return global_position + Vector3(sum.x, 0, sum.y)


func has_ready() -> bool:
	return ready_count() > 0


## Where to stand to work the closest ready node (the area centre if none).
func nearest_ready(world_pos: Vector3) -> Vector3:
	var best := global_position
	var best_d := INF
	for node: Dictionary in _nodes:
		if int(node["left"]) <= 0:
			continue
		var p := to_global(node["pos"])
		var d := p.distance_to(world_pos)
		if d < best_d:
			best_d = d
			var away := world_pos - p
			away.y = 0.0
			if away.length() < 0.1:
				away = Vector3(0, 0, 1)
			best = p + away.normalized() * (1.0 if node_data.solid else 0.4)
	best.y = 0.0
	return best


## True if a ready node is within reach of `world_pos`.
func ready_near(world_pos: Vector3) -> bool:
	for node: Dictionary in _nodes:
		if int(node["left"]) > 0 and to_global(node["pos"]).distance_to(world_pos) <= reach():
			return true
	return false


## How close a gatherer stands to a node: next to a tree or a rock, in the
## middle of the tall grass.
func reach() -> float:
	return Config.GATHER_RADIUS if node_data.solid else Config.GRASS_RADIUS


func _gatherers() -> Array:
	var out: Array = []
	var p := GameState.player()
	if p != null:
		out.append(p)
	for h in get_tree().get_nodes_in_group("gatherers"):
		if (h as Node3D).is_visible_in_tree():
			out.append(h)
	return out


func _physics_process(delta: float) -> void:
	var who := _gatherers()
	var speed: float = GameState.get_stat("gather_speed_mult")
	var id := item_id()
	for node: Dictionary in _nodes:
		if float(node["shake"]) > 0.0:
			node["shake"] = float(node["shake"]) - delta
			var k := maxf(float(node["shake"]), 0.0)
			(node["full"] as Node3D).rotation.z = sin(k * 60.0) * 0.12 * k * 4.0
		if int(node["left"]) <= 0:
			node["regrow"] = float(node["regrow"]) - delta
			if float(node["regrow"]) <= 0.0:
				_regrow(node)
			continue
		var world: Vector3 = to_global(node["pos"])
		var user: Node3D = null
		for g: Node3D in who:
			# A helper works its own area only (a lumberjack does not mow on the way).
			if g is Helper and not (g as Helper).gathers_at(self):
				continue
			if g.global_position.distance_to(world) <= reach() and (g.get("stack") as ItemStack).has_space_for(id):
				user = g
				break
		if user == null:
			node["timer"] = 0.0
			continue
		node["timer"] = float(node["timer"]) + delta * speed
		if user.has_method("on_gathering"):
			user.call("on_gathering", id, world)
		var guard := 0
		while float(node["timer"]) >= node_data.interval_s and int(node["left"]) > 0 and guard < 8:
			guard += 1
			node["timer"] = float(node["timer"]) - node_data.interval_s
			var stack: ItemStack = user.get("stack")
			if not stack.has_space_for(id):
				break
			stack.push(id, world + Vector3(0, 1.2, 0))
			node["left"] = int(node["left"]) - 1
			node["shake"] = 0.25
			GameState.record_production(id)
			if user is Player:
				(user as Player).on_item_picked()
				AudioManager.play(node_data.sound, randf_range(0.9, 1.1), -6.0)
			if int(node["left"]) <= 0:
				_deplete(node)


func _deplete(node: Dictionary) -> void:
	node["regrow"] = node_data.regrow_s
	node["timer"] = 0.0
	(node["full"] as Node3D).visible = false
	(node["stump"] as Node3D).visible = true
	Fx.dust(to_global(node["pos"]) + Vector3(0, 0.4, 0))


func _regrow(node: Dictionary) -> void:
	node["left"] = node_data.yield_count
	var full: Node3D = node["full"]
	full.visible = true
	full.rotation.z = 0.0
	(node["stump"] as Node3D).visible = false
	full.scale = Vector3.ONE * 0.2
	var tw := full.create_tween()
	tw.tween_property(full, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _info() -> Dictionary:
	return {
		"title": area_name, "icon": node_data.item.icon, "description": node_data.description,
		"rows": [
			Tappable.row("Gives", "%d %s each" % [node_data.yield_count, node_data.item.display_name.to_lower()]),
			Tappable.row("One every", Tappable.seconds(node_data.interval_s / GameState.get_stat("gather_speed_mult"))),
			Tappable.row("Regrows in", Tappable.seconds(node_data.regrow_s)),
			Tappable.row("Ready now", "%d / %d" % [ready_count(), _nodes.size()]),
			Tappable.row("Helpers", Tappable.helpers_for(self)),
		]}
