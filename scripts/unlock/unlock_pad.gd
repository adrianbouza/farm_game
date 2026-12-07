class_name UnlockPad
extends Node3D
## Glowing pad on the ground. Standing on it drains money (and/or pulls the
## listed materials from the stack). Partial payment is kept. When fully paid
## it calls GameState.unlock(id), which reveals the target node.

@export var unlock_id: StringName
@export var footprint: Vector2 = Vector2(3, 3)
## Build-site look (soil mound) for unlocks that cost materials.
@export var site_style: bool = false

const ROPE := Color("e6c98f")
## Where the signpost stands, behind the spot the player stands on.
const SIGNPOST := Vector3(0.0, 0.0, -1.05)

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
var ring: ProgressRing
var _mat_streak: int = 0
## Shown, but waiting for an upgrade level (GameState.waiting_for): it takes nothing yet.
var _locked: bool = false
var _caption: Label3D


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
	_root.add_child(rope_outline(footprint, Config.COL_SITE if orange else ROPE))
	if site_style:
		var mound := MeshKit.model("build_site")
		mound.position = Vector3(-1.0, 0, -0.9)
		_root.add_child(mound)
	# Where to stand, and the wooden signpost that carries the price tag.
	_root.add_child(MeshKit.model("pad_mat"))
	ring = ProgressRing.new()
	ring.radius = 0.95
	ring.progress = -1.0
	_root.add_child(ring)
	var post := MeshKit.model("pad_signpost")
	post.position = SIGNPOST
	_root.add_child(post)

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
	_tag.position = SIGNPOST + Vector3(0, 1.62, 0)
	_root.add_child(_tag)
	var rows := 0.0     # height used so far, in label pixels
	if data.money_cost > 0:
		# Paper price tag hanging from the signpost by a string.
		var paper := UiKit.sprite3d(UiKit.tex("price_tag"), 1.15, 2)
		if paper.texture != null:
			paper.offset = Vector2(0, 8)
		_tag.add_child(paper)
		var caption := UiKit.ink_label3d("Price", 34)
		caption.modulate = UiKit.MUTED
		caption.offset = Vector2(0, 28)
		_tag.add_child(caption)
		_caption = caption
		var icon := UiKit.sprite3d(UiKit.item_icon(&"cash"), 0.38, 3)
		if icon.texture != null:
			icon.offset = Vector2(-0.5 / icon.pixel_size, -0.2 / icon.pixel_size)
		_tag.add_child(icon)
		_price = UiKit.ink_label3d("", 56)
		_price.offset = Vector2(28, -32)
		_tag.add_child(_price)
		rows = 128.0
	if data.heart_cost > 0:
		_heart_badge = Badge.new()
		_heart_badge.set_icon(UiKit.item_icon(&"heart"))
		_heart_badge.set_pixel_offset(Vector2(0, rows + 34.0))
		_tag.add_child(_heart_badge)
		rows += 112.0
	# One badge per required material.
	var ids: Array = data.material_costs.keys()
	for i in ids.size():
		var badge := Badge.new()
		badge.set_icon(UiKit.item_icon(StringName(ids[i])))
		badge.set_pixel_offset(Vector2(0, rows + 34.0))
		_tag.add_child(badge)
		_badges[StringName(ids[i])] = badge
		rows += 112.0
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


## Rope laid around a rectangle on the ground, with small wooden pegs at the
## corners (shared by pads, restoration sites and order slots).
static func rope_outline(size: Vector2, color: Color = ROPE) -> MeshInstance3D:
	var K := MeshKit
	var parts: Array = []
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var dark := color.darkened(0.22)
	for edge: Array in [[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)],
			[Vector3(hx, 0, hz), Vector3(-hx, 0, hz)], [Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]]:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var length := a.distance_to(b)
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var twists := maxi(2, int(round(length / 0.34)))
		for i in twists:
			var mid := a.lerp(b, (i + 0.5) / twists) + Vector3(0, 0.07, 0)
			var seg := length / twists + 0.01
			parts.append(K.box(Vector3(seg, 0.07, 0.08) if along_x else Vector3(0.08, 0.07, seg), mid, color if i % 2 == 0 else dark))
	for corner: Vector3 in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]:
		parts.append(K.cyl(0.06, 0.08, 0.3, corner + Vector3(0, 0.15, 0), Config.COL_WOOD_DARK, Vector3.ZERO, 8))
		parts.append(K.cyl(0.09, 0.09, 0.05, corner + Vector3(0, 0.3, 0), Config.COL_WOOD, Vector3.ZERO, 8))
	var outline := K.instance(parts, "rope_%s_%s" % [size, color.to_html(false)])
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return outline


## 0..1: how much of the money price the player could pay right now.
func affordability() -> float:
	if data == null or data.money_cost <= 0:
		return 1.0
	return clampf(float(data.money_cost - GameState.remaining_cost(data) + GameState.money) / data.money_cost, 0.0, 1.0)


func _refresh_labels() -> void:
	if data == null or _done:
		return
	if ring != null:
		ring.set_progress(affordability() if Config.engagement.progress_rings and data.money_cost > 0 else -1.0)
	if _price != null:
		var remaining := GameState.remaining_cost(data)
		var wait := GameState.waiting_for(data)
		if wait != "":
			# Locked: say what it waits for instead of the price.
			if _caption != null:
				_caption.text = "Needs"
			_price.text = wait
			_price.font_size = 36
			_price.modulate = Color("b0554f")
		else:
			if _caption != null:
				_caption.text = "Price"
			_price.text = GameState.format_money(remaining)
			_price.font_size = 56
			_price.modulate = UiKit.TEXT_DARK if GameState.money > 0 or remaining == 0 else Color("b0554f")
	if _heart_badge != null:
		_heart_badge.set_text("%d/%d" % [data.heart_cost - GameState.remaining_hearts(data), data.heart_cost])
	for id in _badges:
		var need := int(data.material_costs[String(id)])
		var have := GameState.material_delivered(data, id)
		(_badges[id] as Badge).set_text("%d/%d" % [mini(have, need), need])


func is_shown() -> bool:
	return _shown and not _done


## Shown but waiting for an upgrade level: it takes no money yet.
func is_locked() -> bool:
	return _locked


func _refresh_visibility() -> void:
	if _done:
		return
	if GameState.is_unlocked(unlock_id):   # unlocked from elsewhere (debug overlay)
		_done = true
		queue_free()
		return
	var buyable := GameState.visible_pad_ids().has(unlock_id)
	var waiting := not buyable and GameState.waiting_for(data) != ""
	_locked = waiting
	_area.monitoring = buyable
	_refresh_labels()
	var should := buyable or waiting
	if should == _shown:
		return
	_shown = should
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
	if not _shown or _done or _locked:
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand_time = 0.0
		_pay_accum = 0.0
		_mat_streak = 0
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
	var wait := GameState.waiting_for(data)
	if wait != "":
		rows.append(Tappable.row("Needs", wait))
	rows.append(Tappable.row("How", "Stand on the pad to pay" + (" (God mode supplies everything)" if GameState.is_god_mode() else "")))
	return {"title": data.display_name, "description": data.description if data.description != "" else "Unlocks: %s." % data.display_name, "rows": rows}


func _pull_materials(delta: float, player: Player) -> void:
	if data.material_costs.is_empty():
		return
	var god := GameState.is_god_mode()
	var interval := Config.GOD_MODE_DROP_INTERVAL if god else Config.DROP_INTERVAL * TransferZone.speed_up(_mat_streak)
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
		_mat_streak += 1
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
