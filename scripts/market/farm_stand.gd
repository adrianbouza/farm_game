class_name FarmStand
extends Node3D
## The market: shelves (children of this node in the map), a checkout, a cash
## pad and the customer spawner.
##
## v4: customers come with a carrier (hands, basket, trolley, hand cart, cargo
## bike) that sets how much they buy; bigger carriers arrive as the Stand
## Level upgrade grows. They appear and leave where no camera can see them
## (SpawnPlanner).

const CUSTOMER_SCENE := preload("res://scenes/customers/customer.tscn")

## The two far ends of the road (world space). Customers appear somewhere
## between the farm and these points, out of sight.
@export var road_ends: Array[Vector3] = [Vector3(-120, 0, 20.2), Vector3(120, 0, 20.2)]

@onready var checkout: Checkout = $Checkout
@onready var cash_pad: CashPad = $CashPad
@onready var _customers: Node3D = $Customers

var _spawn_timer: float = 0.0
var _points: Array[Vector3] = []
var _points_for: Rect2 = Rect2()


func _ready() -> void:
	add_to_group("farm_stand")
	checkout.cash_pad = cash_pad
	_spawn_timer = spawn_interval() - Config.FIRST_CUSTOMER_DELAY   # first customer arrives quickly
	# A session opens with one customer already walking in (placed while the
	# screen is still covered, so nobody sees them appear).
	_walk_in.call_deferred()


func active_shelves() -> Array:
	var out := []
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.is_visible_in_tree():
			out.append(s)
	return out


func shelf_for(id: StringName) -> Shelf:
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.item.id == id and s.is_visible_in_tree():
			return s
	return null


## Customers on the farm (those already walking away do not count).
func customer_count() -> int:
	var n := 0
	for c: Customer in _customers.get_children():
		if c.state != Customer.State.LEAVING:
			n += 1
	return n


func carriers() -> Array:
	return GameState.world_data.carriers if GameState.world_data != null else []


func stand_level() -> int:
	return int(GameState.get_stat("stand_level"))


## Seconds between customers (halved during rush hour).
func spawn_interval() -> float:
	var t: float = GameState.get_stat("spawn_interval")
	if GameState.rush_left > 0.0:
		t /= maxf(Config.engagement.rush_customer_mult, 1.0)
	return t


# ---------------------------------------------------------------- where they come from
func _camera_bounds() -> Rect2:
	var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
	return rig.bounds() if rig != null else Rect2(global_position.x - 10, global_position.z - 10, 20, 20)


## Hidden points on the road, recomputed when the farm (camera bounds) grows.
func spawn_points() -> Array[Vector3]:
	var b := _camera_bounds()
	if _points.is_empty() or b != _points_for:
		_points_for = b
		var from := minf(road_ends[0].x, road_ends[1].x)
		var to := maxf(road_ends[0].x, road_ends[1].x)
		_points = SpawnPlanner.road_points(b, road_ends[0].z, from, to)
		if _points.is_empty():
			# No hidden point on the road: fall back to its far ends.
			_points.assign(road_ends)
	return _points


## The hidden point closest to the stand (customers arrive from there most of
## the time, so they do not spend long on the road).
func nearest_point() -> Vector3:
	var pts := spawn_points()
	var best := pts[0]
	for p in pts:
		if p.distance_to(global_position) < best.distance_to(global_position):
			best = p
	return best


func entry_position() -> Vector3:
	var pts := spawn_points()
	return nearest_point() if randf() < 0.7 else pts[randi() % pts.size()]


func exit_position() -> Vector3:
	return entry_position()


func _process(delta: float) -> void:
	_spawn_timer += delta
	if _spawn_timer < spawn_interval():
		return
	_spawn_timer = 0.0
	if customer_count() < int(GameState.get_stat("max_customers")):
		spawn()


## What a new customer wants: the carrier decides how many items and how many
## different products. Only products that exist; stocked shelves first.
func make_order(carrier: CarrierData) -> Dictionary:
	var shelves := active_shelves()
	var wants := {}
	if shelves.is_empty() or carrier == null:
		return wants
	shelves.shuffle()
	var stocked := shelves.filter(func(s: Shelf) -> bool: return s.total() > 0)
	var empty := shelves.filter(func(s: Shelf) -> bool: return s.total() == 0)
	var options: Array = stocked + empty
	var total := randi_range(carrier.items_min, carrier.items_max)
	var types := clampi(randi_range(carrier.types_min, carrier.types_max), 1, mini(options.size(), total))
	for i in types:
		@warning_ignore("integer_division")
		var share := total / types + (1 if i < total % types else 0)
		wants[(options[i] as Shelf).item.id] = share
	return wants


func spawn(at: Variant = null, carrier: CarrierData = null) -> Customer:
	if carrier == null:
		carrier = CarrierData.pick(carriers(), stand_level())
	var wants := make_order(carrier)
	if wants.is_empty():
		return null
	var c: Customer = CUSTOMER_SCENE.instantiate()
	c.setup(self, wants, carrier)
	var pos: Vector3 = at if at != null else entry_position()
	c.position = _customers.to_local(pos)
	_customers.add_child(c)
	return c


func _walk_in() -> void:
	if not is_inside_tree() or _customers.get_child_count() > 0:
		return
	# Part of the way in, but still off the home screen at the start.
	var from := nearest_point()
	var p := from.lerp(Vector3(global_position.x, 0, from.z), 0.3)
	spawn(p)
