class_name Checkout
extends Node3D
## Counter with a register. Customers are only served while the player (or a
## hired cashier) stands in the checkout zone.

## The spot behind the counter where the player serves (local X, Z size).
## v4: wide, so the whole middle of the stand's corridor serves.
const ZONE := Vector2(4.2, 1.5)

var cashier_present: bool = false
var served_total: int = 0
var tips_total: int = 0
var cash_pad: CashPad
var queue: Array[Customer] = []

var _zone: Area3D
var _marker: MeshInstance3D
var _serve_timer: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	add_child(MeshKit.model("checkout"))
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
	zshape.position = Vector3(0, 1.0, -1.25)
	_zone.add_child(zshape)
	add_child(_zone)
	_marker = MeshKit.ground_quad(ZONE, Color(1, 1, 1, 1), 0.025)
	_marker.material_override = (_marker.material_override as StandardMaterial3D).duplicate()
	(_marker.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.position.z = -1.25
	add_child(_marker)


func player_present() -> bool:
	return _zone.has_overlapping_bodies()


func is_attended() -> bool:
	return cashier_present or player_present()


func try_join(c: Customer) -> bool:
	if queue.size() >= Config.QUEUE_MAX:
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


## Seconds to serve a customer with `items` in the basket.
static func serve_time(items: int) -> float:
	return Config.SERVE_TIME + Config.SERVE_TIME_PER_ITEM * items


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
	var a := 0.22
	if waiting and not attended:
		a = 0.4 + 0.25 * sin(_pulse)
	(_marker.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, a)
	if not (waiting and attended):
		_serve_timer = 0.0
		return
	_serve_timer += delta
	if _serve_timer >= serve_time(queue[0].basket_size()):
		_serve_timer = 0.0
		var customer: Customer = queue.pop_front()
		var items := customer.basket_size()
		var filled := customer.order_filled()
		var rush := 1.0 + (Config.engagement.rush_pay_bonus if GameState.rush_left > 0.0 else 0.0)
		var paid := customer.complete_purchase(rush)
		served_total += 1
		if cash_pad != null:
			cash_pad.add_payment(paid, register_position(), items)
		# A fully filled order tips 10%, as a coin pop of its own.
		if filled and Config.engagement.tips_enabled and paid > 0:
			var tip := maxi(1, int(round(paid * Config.TIP_RATE)))
			tips_total += tip
			if cash_pad != null:
				cash_pad.add_payment(tip, register_position() + Vector3(0, 0.4, 0), 1)
			Fx.float_text("Tip +" + GameState.format_money(tip), register_position() + Vector3(0, 0.9, 0), Color("b8860b"))
			AudioManager.play("pop", 1.5, -6.0)
		AudioManager.play("kaching", 1.0, -3.0)
