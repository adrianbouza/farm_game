class_name UnlockPad
extends Node3D
## Glowing pad on the ground. Standing on it drains money (and/or pulls the
## listed materials from the stack). Partial payment is kept. When fully paid
## it calls GameState.unlock(id), which reveals the target node.

@export var unlock_id: StringName
@export var footprint: Vector2 = Vector2(3, 3)
## Build-site look (soil mound) for unlocks that cost materials.
@export var site_style: bool = false

var data: UnlockData

var _root: Node3D
var _area: Area3D
var _price: Label3D
var _tag: Node3D
var _badges: Dictionary = {}     # item_id -> Badge
var _heart_badge: Badge
var _heart_timer: float = 0.0
var _shown: bool = false
var _done: bool = false
var _stand_time: float = 0.0
var _pay_accum: float = 0.0
var _bill_timer: float = 0.0
var _mat_timer: float = 0.0
var _tween: Tween
var _tap: Tappable


func _ready() -> void:
	add_to_group("unlock_pads")
	data = GameState.unlocks.get(unlock_id)
	if data == null or GameState.is_unlocked(unlock_id):
		queue_free()
		return
	_build()
	EventBus.pads_changed.connect(_refresh_visibility)
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_labels())
	_root.visible = false
	_root.scale = Vector3.ONE * 0.01
	_refresh_visibility()


func _build() -> void:
	_root = Node3D.new()
	add_child(_root)
	# Footprint: translucent fill + white dashed outline.
	# Build sites (anything that costs materials) use the dashed orange v2 look.
	var orange := site_style or not data.material_costs.is_empty()
	_root.add_child(MeshKit.ground_quad(footprint, Color(1.0, 0.75, 0.4, 0.26) if orange else Color(1, 1, 1, 0.2), 0.02))
	_root.add_child(dashed_outline(footprint, Config.COL_SITE if orange else Color.WHITE))
	if site_style:
		var mound := MeshKit.model("build_site")
		mound.position = Vector3(0, 0, -0.9)
		_root.add_child(mound)
	_root.add_child(MeshKit.model("pad_button"))

	# "unlock" hint lying on the ground.
	var hint := Label3D.new()
	hint.text = "unlock"
	hint.font = UiKit.font()
	hint.font_size = 56
	hint.pixel_size = 0.006
	hint.outline_size = 0
	hint.modulate = Color(1, 1, 1, 0.85)
	hint.rotation_degrees = Vector3(-90, Config.CAMERA_YAW_DEG, 0)
	hint.position = Vector3(0.75, 0.04, 0.75)
	hint.shaded = false
	_root.add_child(hint)

	# Name + price tag above the button. Everything shares one anchor and is
	# laid out with screen-space pixel offsets so it stacks cleanly at any angle.
	_tag = Node3D.new()
	_tag.position.y = 1.7
	_root.add_child(_tag)
	var rows := 0.0     # height used so far, in label pixels
	if data.money_cost > 0:
		_tag.add_child(UiKit.sprite3d(UiKit.rounded_texture(330, 170, 44, Color(1, 1, 1, 0.97)), 0.95, 2))
		var caption := UiKit.label3d("Price", 40)
		caption.modulate = UiKit.TEXT_DARK
		caption.outline_size = 0
		caption.offset = Vector2(0, 40)
		_tag.add_child(caption)
		var icon := UiKit.sprite3d(UiKit.item_icon(&"cash"), 0.42, 3)
		if icon.texture != null:
			icon.offset = Vector2(-0.52 / icon.pixel_size, -0.17 / icon.pixel_size)
		_tag.add_child(icon)
		_price = UiKit.label3d("", 62)
		_price.modulate = UiKit.TEXT_DARK
		_price.outline_size = 0
		_price.offset = Vector2(30, -28)
		_tag.add_child(_price)
		rows = 125.0
	if data.heart_cost > 0:
		_heart_badge = Badge.new()
		_heart_badge.set_icon(UiKit.item_icon(&"heart"))
		_heart_badge.set_pixel_offset(Vector2(0, rows + 12.0))
		_tag.add_child(_heart_badge)
		rows += 104.0
	# One badge per required material.
	var ids: Array = data.material_costs.keys()
	for i in ids.size():
		var badge := Badge.new()
		badge.set_icon(UiKit.item_icon(StringName(ids[i])))
		badge.set_pixel_offset(Vector2(0, rows + 12.0))
		_tag.add_child(badge)
		_badges[StringName(ids[i])] = badge
		rows += 104.0
	var title := UiKit.label3d(data.display_name, 46)
	title.offset = Vector2(0, rows + 6.0)
	_tag.add_child(title)

	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.0
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	_area.add_child(shape)
	add_child(_area)
	_tap = Tappable.attach(self, Vector3(maxf(footprint.x, 1.6), 1.2, maxf(footprint.y, 1.6)), _info)
	_refresh_labels()


## Dashed rectangle lying on the ground (shared by pads, sites and order slots).
static func dashed_outline(size: Vector2, color: Color) -> MeshInstance3D:
	var dashes: Array = []
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var nx := maxi(2, int(size.x / 0.8))
	var nz := maxi(2, int(size.y / 0.8))
	for i in nx:
		var x := -hx + (i + 0.5) * size.x / nx
		dashes.append(MeshKit.box(Vector3(size.x / nx * 0.6, 0.03, 0.09), Vector3(x, 0.035, -hz), color))
		dashes.append(MeshKit.box(Vector3(size.x / nx * 0.6, 0.03, 0.09), Vector3(x, 0.035, hz), color))
	for i in nz:
		var z := -hz + (i + 0.5) * size.y / nz
		dashes.append(MeshKit.box(Vector3(0.09, 0.03, size.y / nz * 0.6), Vector3(-hx, 0.035, z), color))
		dashes.append(MeshKit.box(Vector3(0.09, 0.03, size.y / nz * 0.6), Vector3(hx, 0.035, z), color))
	var outline := MeshInstance3D.new()
	outline.mesh = MeshKit.build(dashes)
	outline.material_override = MeshKit.flat_color(Color(color.r, color.g, color.b, 0.95))
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return outline


func _refresh_labels() -> void:
	if data == null or _done:
		return
	if _price != null:
		var remaining := GameState.remaining_cost(data)
		_price.text = GameState.format_money(remaining)
		_price.modulate = UiKit.TEXT_DARK if GameState.money > 0 or remaining == 0 else Color("b0554f")
	if _heart_badge != null:
		_heart_badge.set_text("%d/%d" % [data.heart_cost - GameState.remaining_hearts(data), data.heart_cost])
	for id in _badges:
		var need := int(data.material_costs[String(id)])
		var have := GameState.material_delivered(data, id)
		(_badges[id] as Badge).set_text("%d/%d" % [mini(have, need), need])


func is_shown() -> bool:
	return _shown and not _done


func _refresh_visibility() -> void:
	if _done:
		return
	if GameState.is_unlocked(unlock_id):   # unlocked from elsewhere (debug overlay)
		_done = true
		queue_free()
		return
	var should := GameState.visible_pad_ids().has(unlock_id)
	if should == _shown:
		return
	_shown = should
	_area.monitoring = should
	_tap.collision_layer = Tappable.LAYER if should else 0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if should:
		_root.visible = true
		_tween.tween_property(_root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_root, "scale", Vector3.ONE * 0.01, 0.2)
		_tween.tween_callback(func() -> void: _root.visible = false)


func _physics_process(delta: float) -> void:
	if not _shown or _done:
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand_time = 0.0
		_pay_accum = 0.0
		return
	# Walking across the pad does not count as standing on it.
	if _stand_time < Config.UNLOCK_STAND_DELAY:
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand_time += delta
		return
	_drain_money(delta, player)
	_drain_hearts(delta)
	_pull_materials(delta, player)
	if GameState.is_paid_up(data):
		_complete()


func _drain_money(delta: float, player: Player) -> void:
	if GameState.remaining_cost(data) <= 0 or GameState.money <= 0:
		return
	var rate := maxf(data.money_cost / Config.UNLOCK_DRAIN_SECONDS, Config.UNLOCK_MIN_DRAIN_RATE)
	_pay_accum += rate * delta
	var amount := int(_pay_accum)
	if amount <= 0:
		return
	_pay_accum -= amount
	var paid := GameState.pay_into(data, amount)
	if paid <= 0:
		return
	_bill_timer -= delta
	if _bill_timer <= 0.0:
		_bill_timer = 0.07
		Fx.fly_item(Pool.CASH, player.global_position + Vector3(0, 1.1, 0), global_position + Vector3(0, 0.25, 0))
		AudioManager.play("cash", 1.3, -10.0)
	_refresh_labels()


func _drain_hearts(delta: float) -> void:
	if GameState.remaining_hearts(data) <= 0 or GameState.hearts <= 0:
		return
	_heart_timer += delta
	if _heart_timer >= 0.15:
		_heart_timer = 0.0
		if GameState.pay_hearts_into(data, 1) > 0:
			AudioManager.play("pop", 1.5, -6.0)
			_refresh_labels()


func _info() -> Dictionary:
	var rows: Array = []
	if data.money_cost > 0:
		rows.append(Tappable.bar("Price", data.money_cost - GameState.remaining_cost(data), data.money_cost, UiKit.item_icon(&"cash")))
	if data.heart_cost > 0:
		rows.append(Tappable.bar("Hearts", data.heart_cost - GameState.remaining_hearts(data), data.heart_cost, UiKit.item_icon(&"heart")))
	for key in data.material_costs:
		var id := StringName(key)
		rows.append(Tappable.bar(Tappable.item_name(id), GameState.material_delivered(data, id), int(data.material_costs[key]), UiKit.item_icon(id)))
	rows.append(Tappable.row("How", "Stand on the pad to pay" + (" (God mode supplies everything)" if GameState.is_god_mode() else "")))
	return {"title": data.display_name, "description": data.description if data.description != "" else "Unlocks: %s." % data.display_name, "rows": rows}


func _pull_materials(delta: float, player: Player) -> void:
	if data.material_costs.is_empty():
		return
	var god := GameState.is_god_mode()
	var interval := Config.GOD_MODE_DROP_INTERVAL if god else Config.DROP_INTERVAL
	_mat_timer += delta
	var guard := 0
	while _mat_timer >= interval and guard < 32:
		guard += 1
		var id := player.stack.pop_matching(func(x: StringName) -> bool: return GameState.material_needed(data, x) > 0)
		var from := player.stack.last_pop_position
		if id == &"" and god:
			# God mode: whatever is still missing comes out of thin air.
			for key in data.material_costs:
				if GameState.material_needed(data, StringName(key)) > 0:
					id = StringName(key)
					from = player.global_position + Vector3(0, 1.4, 0)
					break
		if id == &"":
			break
		_mat_timer -= interval
		GameState.deliver_material(data, id)
		Fx.fly_item(id, from, global_position + Vector3(0, 0.3, 0))
		AudioManager.play("thud", 1.1, -6.0)
		_refresh_labels()
	_mat_timer = minf(_mat_timer, interval)


func _complete() -> void:
	_done = true
	_area.monitoring = false
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "scale", Vector3.ONE * 0.01, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_callback(queue_free)
	GameState.unlock(unlock_id)
