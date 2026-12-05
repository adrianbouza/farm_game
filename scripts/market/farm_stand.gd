class_name FarmStand
extends Node3D
## The market: shelves (children of this node in main.tscn), a checkout, a cash
## pad and the customer spawner.

const CUSTOMER_SCENE := preload("res://scenes/customers/customer.tscn")

## World positions on the road where customers appear and leave.
@export var road_ends: Array[Vector3] = [Vector3(-30, 0, 21), Vector3(30, 0, 21)]

@onready var checkout: Checkout = $Checkout
@onready var cash_pad: CashPad = $CashPad
@onready var _customers: Node3D = $Customers

var _spawn_timer: float = 0.0


func _ready() -> void:
	checkout.cash_pad = cash_pad
	_spawn_timer = GameState.get_stat("spawn_interval") - Config.FIRST_CUSTOMER_DELAY   # first customer arrives quickly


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


func customer_count() -> int:
	return _customers.get_child_count()


func exit_position() -> Vector3:
	return road_ends[randi() % road_ends.size()]


func _process(delta: float) -> void:
	_spawn_timer += delta
	if _spawn_timer < GameState.get_stat("spawn_interval"):
		return
	_spawn_timer = 0.0
	if customer_count() < int(GameState.get_stat("max_customers")):
		_spawn()


func _spawn() -> void:
	var shelves := active_shelves()
	if shelves.is_empty():
		return
	# Customers only want products that exist; stocked shelves are preferred.
	var stocked := shelves.filter(func(s: Shelf) -> bool: return s.total() > 0)
	var options: Array = stocked if not stocked.is_empty() else shelves
	options.shuffle()
	var total := randi_range(Config.CUSTOMER_MIN_ITEMS, Config.CUSTOMER_MAX_ITEMS)
	var types := mini(mini(options.size(), randi_range(1, 2)), total)
	var wants := {}
	for i in types:
		@warning_ignore("integer_division")
		var share := total / types + (1 if i < total % types else 0)
		wants[(options[i] as Shelf).item.id] = share
	var c: Customer = CUSTOMER_SCENE.instantiate()
	c.setup(self, wants)
	c.position = _customers.to_local(road_ends[randi() % road_ends.size()])
	_customers.add_child(c)
