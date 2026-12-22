class_name Farmhand
extends Npc
## v5 (6.2): a villager in plain overalls who keeps a held need moving: tops up
## an input or clears an output, 1 item every 6 s. Farmhands never make
## anything: every item comes from, and goes to, a real place on the farm.

var need: FarmDirector.Need = null
var moved_total: int = 0

var _home: Vector3 = Vector3.ZERO
var _timer: float = 0.0
var _at_work: bool = false
var _leaving: bool = false


func _ready() -> void:
	add_to_group("farmhands")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(name))
	var look := AppearanceData.random(rng)
	build_body(look, null)
	speed = 2.6
	visible = false


func assign(n: FarmDirector.Need, home: Vector3) -> void:
	need = n
	_home = home
	_at_work = false
	_leaving = false
	_timer = FarmDirector.FARMHAND_INTERVAL_S
	if not visible:
		global_position = home
		visible = true
	go_to(_work_spot())


func release() -> void:
	if need == null:
		return
	need = null
	_at_work = false
	_leaving = true
	go_to(_home)


func is_working() -> bool:
	return need != null and _at_work


func _work_spot() -> Vector3:
	var c := _container()
	if c != null:
		return c.access_position()
	return need.node.global_position


## The tray, trough or output pad this need is about.
func _container() -> ItemContainer:
	return _container_of(need)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if need == null:
		if _leaving and walk(delta):
			_leaving = false
			visible = false
		model.animate(delta, velocity.length() / speed)
		return
	if not is_instance_valid(need.node):
		release()
		return
	if not _at_work:
		if walk(delta):
			_at_work = true
			face(need.node.global_position)
		model.animate(delta, velocity.length() / speed)
		return
	velocity = Vector3.ZERO
	model.animate(delta, 0.0)
	_timer -= delta
	if _timer <= 0.0:
		_timer = FarmDirector.FARMHAND_INTERVAL_S
		if move_one():
			moved_total += 1
			model.play(&"celebrate")


## Moves one item for the held need. False when there is nothing to move.
func move_one() -> bool:
	return _move(need, true)


## Could a farmhand move anything for this need right now?
func can_help(n: FarmDirector.Need) -> bool:
	return _move(n, false)


func _container_of(n: FarmDirector.Need) -> ItemContainer:
	if n == null or not is_instance_valid(n.node):
		return null
	if n.kind == FarmDirector.Kind.FULL_OUTPUT:
		return n.node.call("get_source_container", n.item) if n.node.has_method("get_source_container") else null
	return n.node.call("get_dest_container", n.item) if n.node.has_method("get_dest_container") else null


func _move(n: FarmDirector.Need, really: bool) -> bool:
	var c := _container_of(n)
	if c == null:
		return false
	var id := n.item
	if n.kind == FarmDirector.Kind.FULL_OUTPUT:
		if c.count(id) <= 0:
			return false
		var to := _delivery(id, c)
		if to == null:
			return false
		if really:
			c.pop_id(id)
			to.push(id, c.last_pop_position, true)
		return true
	if not c.has_space_for(id):
		return false
	var src := GameState.find_source(id, global_position, c)
	if src != null:
		if really:
			# (play-test 22: a bucket is drawn from the Well there and then)
			var from := src.global_position + Vector3(0, 0.6, 0)
			if src.count(id) > 0:
				src.pop_id(id)
				from = src.last_pop_position
			c.push(id, from, true)
		return true
	# Straight from a farm block when a cell of it is ripe.
	var field := Field.nearest_with_ripe(get_tree(), id, global_position)
	if field != null:
		if not really:
			return true
		if field.take_ripe(id) != &"":
			for k in Field.YIELD:          # (play-test 14: a big cell gives two)
				if k == 0 or c.has_space_for(id):
					c.push(id, field.last_harvest_position, true)
			return true
	return false


## Where a cleared item goes: its shelf, a workshop that uses it, or storage.
func _delivery(id: StringName, from: ItemContainer) -> ItemContainer:
	for s in get_tree().get_nodes_in_group("shelves"):
		var shelf := s as Shelf
		if shelf != null and shelf.item.id == id and shelf.is_visible_in_tree() and shelf.has_space_for(id):
			return shelf
	for b in get_tree().get_nodes_in_group("buildings"):
		var pb := b as ProcessingBuilding
		if pb != null and pb.is_visible_in_tree() and pb.trays.has(id) and pb.trays[id] != from and (pb.trays[id] as ItemContainer).is_visible_in_tree() and (pb.trays[id] as ItemContainer).has_space_for(id):
			return pb.trays[id]
	return Horreo.best_for(get_tree(), id, global_position)
