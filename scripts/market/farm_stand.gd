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

## v5 (4.4): the music follows the Busy level.
var mood: MarketMood

## v5 (2.5): arrivals are steered so that customers ask for a little less than
## reaches the shelves. (The spec asks for production at 70 to 90% of demand,
## but customers wait at an empty shelf, so any lasting excess of demand keeps
## that shelf empty all the time, which the shelf-fill rule of the same
## section forbids. The Busy level adds the pressure instead.)
const SUPPLY_SHARE := 1.1
const GOVERNOR_WARMUP_S := 90.0
const GOVERNOR_MIN_SUPPLY := 0.08          # items per second: a farm always has a few customers
const GOVERNOR_RANGE := Vector2(0.35, 3.0)
## Items per second customers ask for (averaged like Shelf.stock_rate).
var demand_rate: float = 0.0
var _asked: float = 0.0
## Items asked for since the session began, per product (pacing report).
var asked_total: Dictionary = {}
var _governor_t: float = 0.0
## Play-test 21: customers came like clockwork, one every spawn_interval()
## seconds, most from the same end of the road at the same pace, and the
## governor above jumped as soon as a basket was put on the shelves: they
## arrived in waves. Now the wait before each one is drawn afresh (GAP_*: some
## come on each other's heels, some after a lull; spawn_interval() is still
## the average), each walks at their own pace, and the governor is followed
## over GOVERNOR_FOLLOW_S instead of at once. (Seven in ten still come from
## the near end of the road: more from the far ends kept the stand's places
## taken by people still on their way, and the farm earned less.)
const GAP_MIN := 0.35
const GAP_MAX := 2.4
const GOVERNOR_FOLLOW_S := 30.0
const NEAREST_ENTRY_SHARE := 0.7
const SPEED_SPREAD := Vector2(0.88, 1.14)
var _gap: float = 1.0
var _governor: float = 1.0
@onready var _customers: Node3D = $Customers

var _spawn_timer: float = 0.0
var _points: Array[Vector3] = []
var _points_for: Rect2 = Rect2()
var _points_zoom: float = 1.0


func _ready() -> void:
	add_to_group("farm_stand")
	checkout.cash_pad = cash_pad
	mood = MarketMood.new()
	mood.name = "MarketMood"
	add_child(mood)
	# v5 (2.1): one customer is walking in when the session opens; the next
	# one follows after half the usual wait.
	_spawn_timer = spawn_interval() * 0.5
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


## v5 (8.3): the building stage limits which carriers customers bring.
func allowed_carriers() -> Array:
	var top := int(GameState.get_stat("carrier_tier_max"))
	return carriers().filter(func(c: CarrierData) -> bool: return c.tier <= top)


func stand_level() -> int:
	return int(GameState.get_stat("stand_level"))


## Seconds between customers (halved during rush hour).
func spawn_interval() -> float:
	var t: float = GameState.get_stat("spawn_interval")
	if GameState.rush_left > 0.0:
		t /= maxf(Config.engagement.rush_customer_mult, 1.0)
	# v5 (2.5): arrivals follow what the farm can stock, so that production
	# stays at about 80% of demand whatever the farm has grown into.
	t *= _governor
	# v5 (4.3): the Busy level changes how fast customers arrive.
	return t / maxf(Adaptive.lever("arrival"), 0.1)


## Stretches (over 1) or shortens (under 1) the wait between customers so that
## what they ask for is about 1 / SUPPLY_SHARE of what reaches the shelves.
func demand_governor() -> float:
	if _governor_t < GOVERNOR_WARMUP_S:
		return 1.0
	var supply := 0.0
	for s: Shelf in active_shelves():
		# Stock waiting on a shelf is supply too (a full shelf cannot be restocked).
		supply += s.stock_rate + 0.5 * float(s.total()) / Shelf.DEMAND_CLEAR_S
	var target := maxf(supply, GOVERNOR_MIN_SUPPLY) / SUPPLY_SHARE
	return clampf(demand_rate / target, GOVERNOR_RANGE.x, GOVERNOR_RANGE.y)


# ---------------------------------------------------------------- where they come from
func _camera_bounds() -> Rect2:
	var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
	return rig.bounds() if rig != null else Rect2(global_position.x - 10, global_position.z - 10, 20, 20)


## Hidden points on the road, recomputed when the farm (camera bounds) grows.
func spawn_points() -> Array[Vector3]:
	var b := _camera_bounds()
	# (play-test 24: and when the camera is set further away)
	var zoom := ProfileManager.camera_distance()
	if _points.is_empty() or b != _points_for or zoom != _points_zoom:
		_points_for = b
		_points_zoom = zoom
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
	return nearest_point() if randf() < NEAREST_ENTRY_SHARE else pts[randi() % pts.size()]


## Play-test 8: true once the first customer has been served.
static func tutorial_done() -> bool:
	return GameState.flags.has("coach_done")


func _anything_stocked() -> bool:
	for s: Shelf in active_shelves():
		if s.total() > 0:
			return true
	return false


## Play-test 9: the tutorial's first customer starts on the road a few steps
## from the market's south door, not at a hidden point at the edge of the map.
const FIRST_CUSTOMER_SPEED := 1.6
const FIRST_CUSTOMER_OFFSET := Vector3(5.0, 0, 0)


func first_customer_point() -> Vector3:
	var road_z := road_ends[0].z if not road_ends.is_empty() else global_position.z + 10.0
	return Vector3(global_position.x, 0, road_z) + FIRST_CUSTOMER_OFFSET


func exit_position() -> Vector3:
	return entry_position()


func _process(delta: float) -> void:
	_governor_t += delta
	demand_rate = lerpf(demand_rate, _asked / maxf(delta, 0.0001), clampf(delta / Shelf.DEMAND_TAU_S, 0.0, 1.0))
	_asked = 0.0
	_governor = lerpf(_governor, demand_governor(), clampf(delta / GOVERNOR_FOLLOW_S, 0.0, 1.0))
	_spawn_timer += delta
	# Play-test 8: during the tutorial nobody comes until the market has
	# something on a table; then the first customer comes at once, alone.
	if not tutorial_done():
		if customer_count() == 0 and _anything_stocked():
			_spawn_timer = 0.0
			# Play-test 9: from the road by the south door, and brisk, so the
			# tutorial does not wait on a long walk in from the edge of the map.
			var c := spawn(first_customer_point())
			if c != null:
				c.speed = Config.CUSTOMER_SPEED * FIRST_CUSTOMER_SPEED
				var body := c.get("model") as Node3D
				if body != null:
					body.scale = Vector3.ONE * 0.05
					c.create_tween().tween_property(body, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	if _spawn_timer < spawn_interval() * _gap:
		return
	_spawn_timer = 0.0
	_gap = gap_factor(randf())
	if customer_count() < int(GameState.get_stat("max_customers")):
		var c := spawn()
		if c != null:
			c.speed *= randf_range(SPEED_SPREAD.x, SPEED_SPREAD.y)


## The wait before the next customer, as a share of spawn_interval(), for a
## random `u` in 0..1: never under GAP_MIN nor over GAP_MAX, 1 on average
## (arrivals at random moments, like people, not like a clock).
static func gap_factor(u: float) -> float:
	var raw := clampf(GAP_MIN - (1.0 - GAP_MIN) * log(maxf(1.0 - u, 0.000001)), GAP_MIN, GAP_MAX)
	# (the mean of the line above, so that the average stays 1)
	var cap := (GAP_MAX - GAP_MIN) / (1.0 - GAP_MIN)
	return raw / (GAP_MIN + (1.0 - GAP_MIN) * (1.0 - exp(-cap)))


## What a new customer wants: the carrier decides how many items and how many
## different products. Only products that exist; stocked shelves first.
func make_order(carrier: CarrierData) -> Dictionary:
	var shelves := active_shelves()
	var wants := {}
	if shelves.is_empty() or carrier == null:
		return wants
	# v5 (2.5): demand follows supply. A product is asked for in proportion to
	# how much of it reaches its shelf, so a small field's shelf is not left
	# empty by customers who all want it, and a busy shelf is not left full.
	var total := randi_range(carrier.items_min, carrier.items_max)
	var types := clampi(randi_range(carrier.types_min, carrier.types_max), 1, mini(shelves.size(), total))
	var weight_sum := 0.0
	for s: Shelf in shelves:
		weight_sum += s.demand_weight()
	# Every item of the order is drawn on its own, so over many customers each
	# product is asked for exactly in proportion to its weight.
	var counts := {}
	for i in total:
		var pick := randf() * weight_sum
		var chosen: Shelf = shelves[shelves.size() - 1]
		for s: Shelf in shelves:
			pick -= s.demand_weight()
			if pick <= 0.0:
				chosen = s
				break
		counts[chosen] = int(counts.get(chosen, 0)) + 1
	# The carrier limits how many different products fit: the smallest lines
	# are dropped (the order is a little smaller instead).
	var picked: Array = counts.keys()
	picked.sort_custom(func(a: Shelf, b: Shelf) -> bool: return int(counts[a]) > int(counts[b]))
	for i in mini(types, picked.size()):
		var shelf: Shelf = picked[i]
		# One customer never asks for more than half of what a shelf holds, so
		# a single big order cannot wipe a shelf.
		wants[shelf.item.id] = mini(int(counts[shelf]), maxi(1, shelf.get_capacity() / 2))
	# What the dropped lines and the half-shelf limit took away goes to the
	# products that stayed, so the order keeps the carrier's size where it can.
	var have := 0
	for id in wants:
		have += int(wants[id])
	var grew := true
	while have < total and grew:
		grew = false
		for i in mini(types, picked.size()):
			var shelf: Shelf = picked[i]
			if have < total and int(wants[shelf.item.id]) < maxi(1, shelf.get_capacity() / 2):
				wants[shelf.item.id] = int(wants[shelf.item.id]) + 1
				have += 1
				grew = true
	return wants


func spawn(at: Variant = null, carrier: CarrierData = null) -> Customer:
	if carrier == null:
		# v5 (4.3): the Busy level shifts the carrier mix by one Stand Level tier.
		carrier = CarrierData.pick(allowed_carriers(), maxi(0, stand_level() + Adaptive.tier_offset()))
	var wants := make_order(carrier)
	if wants.is_empty():
		return null
	for id in wants:
		_asked += int(wants[id])
		asked_total[id] = int(asked_total.get(id, 0)) + int(wants[id])
	var c: Customer = CUSTOMER_SCENE.instantiate()
	c.setup(self, wants, carrier)
	var pos: Vector3 = at if at != null else entry_position()
	c.position = _customers.to_local(pos)
	_customers.add_child(c)
	return c


func _walk_in() -> void:
	if not is_inside_tree() or _customers.get_child_count() > 0 or not tutorial_done():
		return
	# Part of the way in, but still off the home screen at the start.
	var from := nearest_point()
	var p := from.lerp(Vector3(global_position.x, 0, from.z), 0.3)
	spawn(p)
