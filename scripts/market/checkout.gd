class_name Checkout
extends Node3D
## Counter with a register. Customers are only served while the player (or a
## hired cashier) stands in the checkout zone.
## Play-test 3: serving is visible packing. The customer's items hop one by
## one from their carrier onto the counter into a paper bag (small baskets) or
## a cardboard box (big ones); it is closed, paid for and handed over, and the
## customer leaves carrying it. Walking away pauses the packing (nothing is
## lost); it goes on when someone serves again.

## The spot behind the counter where the player serves (local X, Z size).
## v4: wide, so the whole middle of the stand's corridor serves.
## Play-test 22: 1.2 m deep, from the counter's back to the farm side (it was
## 1.5 m and lay across the drop pads of the tables either side of the till).
const ZONE := Vector2(4.2, 1.2)
const ZONE_Z := -1.4

var cashier_present: bool = false
var cashier_mult: float = 1.0      # play-test 2: the cashier serves at its own level
var served_total: int = 0
var tips_total: int = 0
var cash_pad: CashPad
var queue: Array[Customer] = []

var _zone: Area3D
var _marker: PadTile
var _serve_timer: float = 0.0     # seconds of serving done for the front customer (at rate 1)
var _pulse: float = 0.0
var _packing: Customer             # whose purchase is on the counter
var _pack: PackBox
var _moved: int = 0                # items already taken from the customer's carrier


func _ready() -> void:
	add_child(MeshKit.model("checkout"))
	# v5 (4.4): the Farm Stand's card names the market mood, never a number.
	Tappable.attach(self, Vector3(1.95, 1.4, 0.95), func() -> Dictionary:
		return {"title": "Farm Stand", "description": "Customers pay here. Stand behind the counter to serve them, or hire a Cashier on its pad.",
			"rows": [
				Tappable.row("Building", _stage_text()),
				Tappable.row("Market mood", Adaptive.mood()),
				Tappable.row("Customers served", served_total),
				Tappable.row("Tips", GameState.format_money(tips_total)),
				Tappable.row("Helpers", Tappable.helpers_for(self)),
			], "buttons": _stand_buttons()})
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.95, 1.0, 0.95)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)
	_zone = Area3D.new()
	_zone.collision_layer = 0
	_zone.collision_mask = 2
	_zone.monitorable = false
	var zshape := CollisionShape3D.new()
	var zbox := BoxShape3D.new()
	zbox.size = Vector3(ZONE.x, 2.0, ZONE.y)
	zshape.shape = zbox
	zshape.position = Vector3(0, 1.0, ZONE_Z)
	_zone.add_child(zshape)
	add_child(_zone)
	# Play-test 18: the same painted outline as every drop zone (it was a
	# flat milky band across the stand's floor).
	_marker = PadTile.make(ZONE, "drop")
	_marker.name = "ServeZone"
	_marker.position.z = ZONE_Z
	add_child(_marker)


## v5 (8.3): the stand's stage, and what the next one waits for.
func _stage_text() -> String:
	var lv := GameState.stage_level(&"stand")
	var text: String = StageBuilding.STAND_NAMES[clampi(lv, 0, 3)]
	for u: UnlockData in GameState.stages_of(&"stand"):
		if GameState.is_unlocked(u.id):
			continue
		for up in u.requires_upgrade:
			if GameState.get_upgrade_level(StringName(up)) < int(u.requires_upgrade[up]):
				text += " (%s at Stand level %d)" % [u.display_name, int(u.requires_upgrade[up])]
		break
	return text


## v5 (8.5): the Country Store achievement lets the player pick the awning colour.
func _stand_buttons() -> Array:
	if not GameState.flags.has("cosmetic_awning_colour"):
		return []
	return [{"text": "Awning colour", "action": func() -> void:
		var look := get_tree().get_first_node_in_group("stage_buildings") as StageBuilding
		for n: StageBuilding in get_tree().get_nodes_in_group("stage_buildings"):
			if n.group == &"stand":
				look = n
		if look != null:
			look.next_awning()}]


func player_present() -> bool:
	# (play-test 26: serving is standing behind the counter, not running past it)
	for b in _zone.get_overlapping_bodies():
		if b is Player and not (b as Player).is_still():
			return false
	return _zone.has_overlapping_bodies()


func is_attended() -> bool:
	return cashier_present or player_present()


func try_join(c: Customer) -> bool:
	if queue.size() >= int(GameState.get_stat("queue_max")):
		return false
	queue.append(c)
	return true


func index_of(c: Customer) -> int:
	return queue.find(c)


func slot_position(i: int) -> Vector3:
	return to_global(Vector3(0.25 + i * 0.12, 0, 1.3 + i * 0.95))


## Where the player stands to serve (centre of the zone, world space).
func serve_position() -> Vector3:
	return to_global(Vector3(0, 0, -1.25))


## Seconds to serve a customer with `items` in the basket: one hop per item,
## then the packing beat (closing the bag or box and handing it over).
static func serve_time(items: int) -> float:
	return Config.SERVE_TIME + Config.SERVE_TIME_PER_ITEM * items


## Where the bag or box stands on the counter (world space).
func pack_position() -> Vector3:
	return to_global(Vector3(0.3, 1.0, 0.05))


## The bag or box being packed (null between customers).
func current_pack() -> PackBox:
	return _pack


func cashier_position() -> Vector3:
	return to_global(Vector3(0.5, 0, -1.05))


func register_position() -> Vector3:
	return to_global(Vector3(-0.5, 1.3, 0))


func _physics_process(delta: float) -> void:
	for i in range(queue.size() - 1, -1, -1):
		if not is_instance_valid(queue[i]):
			queue.remove_at(i)
	var waiting := not queue.is_empty() and queue[0].at_slot
	var attended := is_attended()
	# The standing spot pulses when a customer is waiting and nobody serves.
	_pulse += delta * 6.0
	var glow := 0.45 if player_present() else 0.0
	if waiting and not attended:
		glow = 0.6 + 0.4 * sin(_pulse)
	_marker.set_glow(glow)
	if _packing != null and (not is_instance_valid(_packing) or queue.is_empty() or queue[0] != _packing):
		_drop_pack()
	if not (waiting and attended):
		return
	if _packing == null:
		_start_packing(queue[0])
	# v5 (8.3): the Farm Shop and Country Store add tills, so the queue moves faster.
	var rate := maxf(GameState.get_stat("tills"), 1.0) * (1.0 if player_present() else cashier_mult)
	_serve_timer += delta * rate
	var front: Customer = queue[0]
	var items_total := front.basket_size()
	var due := mini(items_total, int(_serve_timer / Config.SERVE_TIME_PER_ITEM))
	while _moved < due:
		_hop_item(front)
	if _moved >= items_total and not _pack.closed:
		_pack.close(Config.SERVE_TIME * 0.6 / rate)
	if _serve_timer >= serve_time(items_total):
		var customer: Customer = queue.pop_front()
		var items := customer.basket_size()
		var filled := customer.order_filled()
		var rush := 1.0 + (Config.engagement.rush_pay_bonus if GameState.rush_left > 0.0 else 0.0)
		var paid := customer.complete_purchase(rush)
		_hand_over(customer)
		served_total += 1
		GameState.bump("served")
		# Play-test 8: the first customer served ends the tutorial; from now on
		# customers come by themselves (see FarmStand._process).
		GameState.flags["coach_done"] = true
		if items >= 25:
			GameState.bump("big_basket")
		if cash_pad != null:
			cash_pad.add_payment(paid, register_position(), items)
		# A fully filled order tips 10%, as a coin pop of its own.
		if filled and Config.engagement.tips_enabled and paid > 0:
			var tip := maxi(1, int(round(paid * Config.TIP_RATE)))
			tips_total += tip
			GameState.bump("tips")
			if cash_pad != null:
				cash_pad.add_payment(tip, register_position() + Vector3(0, 0.4, 0), 1)
			Fx.float_text("Tip +%s" % GameState.format_money(tip), register_position() + Vector3(0, 0.9, 0), Color("b8860b"))
			AudioManager.play("pop", 1.5, -6.0)
		AudioManager.play("kaching", 1.0, -3.0)


# ---------------------------------------------------------------- packing
func _start_packing(c: Customer) -> void:
	_packing = c
	_moved = 0
	_serve_timer = 0.0
	_pack = PackBox.for_items(c.basket_size())
	add_child(_pack)
	_pack.global_position = pack_position()
	_pack.rotation.y = deg_to_rad(Config.CAMERA_YAW_DEG) - global_rotation.y
	_pack.scale = Vector3.ONE * 0.2
	create_tween().tween_property(_pack, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One item hops from the customer's carrier into the bag. The basket itself
## (what is paid for) stays with the customer until the purchase completes.
func _hop_item(c: Customer) -> void:
	_moved += 1
	var from := c.global_position + Vector3(0, 1.0, 0)
	var id: StringName = c.basket[mini(_moved - 1, c.basket.size() - 1)][0] if not c.basket.is_empty() else &"carrot"
	if c.hands.total() > 0:
		id = c.hands.pop_matching(func(_x: StringName) -> bool: return true)
		from = c.hands.last_pop_position
	var pack := _pack
	Fx.fly_item(id, from, pack.drop_position(), func() -> void:
		if is_instance_valid(pack):
			pack.add_item(), Config.ITEM_FLY_TIME * 0.8)
	AudioManager.play("pop", 1.1 + 0.03 * mini(_moved, 12), -12.0)


## The closed bag or box goes to the customer, who leaves carrying it.
func _hand_over(c: Customer) -> void:
	var pack := _pack
	_pack = null
	_packing = null
	_moved = 0
	_serve_timer = 0.0
	if pack == null or not is_instance_valid(pack):
		return
	pack.close(0.0)
	var at := pack.global_transform
	remove_child(pack)
	c.carry_parcel(pack)
	pack.global_transform = at
	var tw := pack.create_tween()
	tw.tween_property(pack, "position", c.parcel_offset(pack.is_box), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pack, "rotation", Vector3.ZERO, 0.22)


func _drop_pack() -> void:
	if _pack != null and is_instance_valid(_pack):
		_pack.queue_free()
	_pack = null
	_packing = null
	_moved = 0
	_serve_timer = 0.0
