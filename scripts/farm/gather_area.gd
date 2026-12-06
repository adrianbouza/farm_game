class_name GatherArea
extends Node3D
## A Woodlot or Quarry: a set of resource nodes (trees, rocks) plus a crate.
## Standing within reach of a node makes it drop items onto the stack at an
## interval; a depleted node regrows after a while.

@export var node_data: ResourceNodeData
@export var area_name: String = "Woodlot"
## Node positions in local X/Z.
@export var points: PackedVector2Array = PackedVector2Array()
@export var crate_position: Vector3 = Vector3.ZERO

## The harvest basket: it only stands in the world once a Lumberjack or
## Quarry Worker works here (v4, 5.3).
var crate: PileContainer
var _basket_on: bool = false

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
		add_child(full)
		var stump := MeshKit.model(node_data.depleted_model)
		stump.position = pos
		stump.visible = false
		add_child(stump)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 1.6
		shape.shape = cyl
		shape.position = pos + Vector3(0, 0.8, 0)
		body.add_child(shape)
		add_child(body)
		_nodes.append({"pos": pos, "left": node_data.yield_count, "regrow": 0.0, "timer": 0.0, "full": full, "stump": stump, "shake": 0.0})
	_build_crate()
	_set_basket(false)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh_basket.call_deferred(true))
	_refresh_basket.call_deferred(false)


func has_worker() -> bool:
	for h: Helper in get_tree().get_nodes_in_group("helpers"):
		if h.job == Helper.Job.GATHERER and h.visible and h.get_node_or_null(h.source_path) == self:
			return true
	return false


func has_basket() -> bool:
	return _basket_on


func _set_basket(on: bool) -> void:
	_basket_on = on
	crate.visible = on
	crate.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	(crate.get_node("Body") as StaticBody3D).collision_layer = 1 if on else 0


func _refresh_basket(announce: bool) -> void:
	if not is_inside_tree():
		return
	var on := has_worker()
	if on == _basket_on:
		return
	_set_basket(on)
	if on and announce and is_visible_in_tree():
		crate.scale = Vector3.ONE * 0.01
		crate.create_tween().tween_property(crate, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Fx.dust(crate.global_position + Vector3(0, 0.3, 0))
		var main := GameState.world()
		if main != null and main.has_method("rebake_navigation"):
			main.call("rebake_navigation")


func _build_crate() -> void:
	crate = PileContainer.new()
	crate.name = "Crate"
	crate.capacity = Config.GATHER_CRATE_CAPACITY
	crate.grid = Vector2i(2, 2)
	crate.spacing = Vector2(0.4, 0.4)
	crate.base_height = 0.1
	crate.set_item_type(node_data.item.id)
	crate.position = crate_position
	crate.access_offset = Vector3(0, 0, 1.05)
	add_child(crate)
	crate.add_child(MeshKit.model("field_crate"))
	var sign_label := UiKit.label3d("Harvest basket", 30)
	sign_label.position.y = 2.15
	crate.add_child(sign_label)
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.0, 0.9)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	crate.add_child(body)
	var zone := TransferZone.create(crate, TransferZone.Mode.TAKE, Vector3(2.0, 2.0, 2.0))
	zone.position = Vector3(0.25, 0, 0.25)
	crate.add_child(zone)
	var badge := Badge.new()
	badge.set_icon(node_data.item.icon)
	badge.position.y = 1.55
	crate.add_child(badge)
	crate.changed.connect(func() -> void: badge.set_count(crate.total(), crate.get_capacity()))
	badge.set_count(crate.total(), crate.get_capacity())
	Tappable.attach(crate, Vector3(1.4, 1.4, 1.4), _info)


func item_id() -> StringName:
	return node_data.item.id


func produced_items() -> Array:
	return [item_id()]


func get_source_container(id: StringName) -> ItemContainer:
	return crate if id == item_id() else null


func get_dest_container(_id: StringName) -> ItemContainer:
	return crate


func ready_count() -> int:
	var n := 0
	for node: Dictionary in _nodes:
		if int(node["left"]) > 0:
			n += 1
	return n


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
			best = p + away.normalized() * 1.0
	best.y = 0.0
	return best


## True if a ready node is within reach of `world_pos`.
func ready_near(world_pos: Vector3) -> bool:
	for node: Dictionary in _nodes:
		if int(node["left"]) > 0 and to_global(node["pos"]).distance_to(world_pos) <= Config.GATHER_RADIUS:
			return true
	return false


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
			if g.global_position.distance_to(world) <= Config.GATHER_RADIUS and (g.get("stack") as ItemStack).has_space_for(id):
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
			Tappable.row("Sells for", GameState.format_money(GameState.price_of(item_id()))),
			Tappable.row("Helpers", Tappable.helpers_for(self)),
			Tappable.bar("Crate", crate.total(), crate.get_capacity(), node_data.item.icon),
		]}
