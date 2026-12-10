class_name UpgradePad
extends Node3D
## Play-test 10: a pad by the Farm Stand that buys the next level of one of
## its upgrades (Stand Level, Wide Shelves...). It shows while the upgrade is
## on offer and not at its top level. Standing on it for a moment pays the
## next level (it waits until the farm has the whole price: upgrades are not
## paid in parts). The border fills while it pays, so the player sees which
## pad is working. The Upgrades menu and the stand's tap card still sell the
## same levels.

@export var upgrade_id: StringName
@export var footprint: Vector2 = Vector2(2.0, 2.0)

const GROUP := "upgrade_pads"
## How long a level takes to pay once the farmer stands on the pad.
const PAY_SECONDS := 0.9
const PANEL := preload("res://scripts/ui/upgrade_panel.gd")

var data: UpgradeData
var border: PadBorder
var ring: ProgressRing

var _root: Node3D
var _area: Area3D
var _tap: Tappable
var _price: Badge
var _level: Badge
var _title: Label3D
var _shown: bool = false
var _tween: Tween
var _stand: float = 0.0
var _paying: float = 0.0
var _bill: float = 0.0
var _poll: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	data = GameState.upgrade_defs.get(upgrade_id)
	if data == null:
		queue_free()
		return
	_build()
	_root.visible = false
	_root.scale = Vector3.ONE * 0.01
	EventBus.pads_changed.connect(_refresh)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh())
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_labels())
	_refresh()


func _build() -> void:
	_root = Node3D.new()
	add_child(_root)
	_root.add_child(MeshKit.ground_quad(footprint, Color(1, 1, 1, 0.2), 0.02))
	_root.add_child(UnlockPad.rope_outline(footprint))
	border = PadBorder.make(footprint)
	border.name = "Border"
	_root.add_child(border)
	_root.add_child(MeshKit.model("pad_mat"))
	ring = ProgressRing.new()
	ring.radius = 0.8
	ring.progress = -1.0
	_root.add_child(ring)
	var tag := Node3D.new()
	tag.position = UnlockPad.SIGNPOST * (footprint.y / 3.0) + Vector3(0, 1.3, 0)
	_root.add_child(tag)
	_price = Badge.new()
	_price.name = "Price"
	_price.set_icon(UiKit.item_icon(&"cash"))
	tag.add_child(_price)
	_level = Badge.new()
	_level.name = "Level"
	_level.set_icon(data.icon)
	_level.set_pixel_offset(Vector2(0, 58))
	tag.add_child(_level)
	_title = UiKit.label3d(data.display_name, 34)
	_title.name = "Title"
	_title.offset = Vector2(0, 58.0 + 25.0 + Badge.LIFT / 0.006 + 23.0)
	tag.add_child(_title)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(footprint.x - 0.3, 2.0, footprint.y - 0.3)
	shape.shape = box
	shape.position.y = 1.0
	_area.add_child(shape)
	add_child(_area)
	_tap = Tappable.attach(self, Vector3(footprint.x, 1.2, footprint.y), _info)


func level() -> int:
	return GameState.get_upgrade_level(upgrade_id)


func cost() -> int:
	return GameState.upgrade_cost(data, level())


## On offer and not at the top level, once the first steps are done (the
## farm's first $10 is for Farm Block 1, not for the Stand Level).
func wanted() -> bool:
	return data != null and FarmStand.tutorial_done() and GameState.upgrade_available(data) and level() < data.max_level


func is_shown() -> bool:
	return _shown


func _refresh() -> void:
	if data == null:
		return
	var should := wanted()
	_refresh_labels()
	_area.monitoring = should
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


func _refresh_labels() -> void:
	if data == null or _price == null:
		return
	var price := cost()
	_price.set_text(GameState.format_money(price))
	_price.set_ink(UiKit.TEXT_DARK if GameState.money >= price else Color("b0554f"))
	_level.set_text("%d/%d" % [level(), data.max_level])
	ring.set_progress(clampf(float(GameState.money) / maxf(1.0, price), 0.0, 1.0) if Config.engagement.progress_rings else -1.0)


func _process(delta: float) -> void:
	if _shown and _title != null:
		_title.visible = Badge.label_shown(global_position)
	# (the first steps end without a signal of their own)
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		if wanted() != _shown:
			_refresh()


func _physics_process(delta: float) -> void:
	if not _shown:
		border.show_state(false, false, 0.0)
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand = 0.0
		_paying = 0.0
		border.show_state(false, false, 0.0)
		return
	var armed := _stand >= Config.UNLOCK_STAND_DELAY
	var can := GameState.can_buy_upgrade(data)
	if not armed:
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand += delta
		border.show_state(true, false, 0.0)
		return
	if not can:
		# Not enough money yet: the bar shows how much of the price the farm has.
		_paying = 0.0
		border.show_state(true, true, float(GameState.money) / maxf(1.0, cost()), true)
		return
	_paying += delta
	border.show_state(true, true, _paying / PAY_SECONDS)
	_bill -= delta
	if _bill <= 0.0:
		_bill = 0.08
		Fx.fly_item(Pool.CASH, player.global_position + Vector3(0, 1.1, 0), global_position + Vector3(0, 0.25, 0))
		AudioManager.play("cash", 1.3, -10.0)
	if _paying >= PAY_SECONDS:
		_paying = 0.0
		# (the farmer stays on the pad: the next level starts after the stand delay again)
		_stand = 0.0
		if GameState.buy_upgrade(upgrade_id):
			AudioManager.play("kaching", 1.0, -4.0)


func _info() -> Dictionary:
	var rows: Array = []
	var lvl := level()
	rows.append(Tappable.row("Level", "%d/%d" % [lvl, data.max_level]))
	if lvl < data.max_level:
		rows.append(Tappable.bar("Price", mini(GameState.money, cost()), cost(), UiKit.item_icon(&"cash")))
		rows.append(Tappable.row("Next", PANEL.effect_text(data, lvl)))
	rows.append(Tappable.row("How", "Stand on the pad to buy the next level"))
	return {"title": data.display_name, "description": data.description, "rows": rows}
