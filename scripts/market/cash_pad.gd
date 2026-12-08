class_name CashPad
extends Node3D
## Where payments land as bill bundles. Stores the full value; shows at most
## CASH_MAX_BUNDLES meshes.
##
## v4: a sale drops one bundle per item sold, up to CASH_PLAIN_ITEMS; a larger
## sale drops gold bundles worth CASH_GOLD_ITEMS items each. The cash flies to
## the player from CASH_PICKUP_RADIUS metres away (further with the Piggy Bank
## upgrade), so collecting it is never a detour.

const HALF := Vector2(1.1, 0.9)
const COL_GOLD := Color("ffd24a")

## Empty = the Farm Stand's pad. Any other key is a separate pad (loading bay...).
@export var pad_key: String = ""

var _mm: MultiMesh
var _mm_gold: MultiMesh
var _plain: int = 0
var _gold: int = 0
var _dirty: bool = true
var _collect_timer: float = 0.0
var _float_accum: int = 0
var _float_timer: float = 0.0


func _ready() -> void:
	add_to_group("cash_pads")
	# Play-test 3: the bills pile up on a small till table, not on the floor.
	set_meta("furniture", "cash_table")
	add_child(MeshKit.instance(Furniture.parts("cash_table"), "furniture_cash_table"))
	_mm = _layer(MeshKit.build(Models.parts("item_cash"), "model_item_cash"))
	_mm_gold = _layer(MeshKit.build([
		MeshKit.box(Vector3(0.38, 0.14, 0.22), Vector3(0, 0.07, 0), COL_GOLD),
		MeshKit.box(Vector3(0.1, 0.15, 0.23), Vector3(0, 0.07, 0), Color("fff0a8")),
	], "model_item_cash_gold"))
	_refresh()


func _layer(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = Config.CASH_MAX_BUNDLES
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshKit.material("toon")
	add_child(mmi)
	return mm


func value() -> int:
	return GameState.cash_pad_value if pad_key == "" else int(GameState.bay_cash.get(pad_key, 0))


func set_value(v: int) -> void:
	if pad_key == "":
		GameState.cash_pad_value = v
	else:
		GameState.bay_cash[pad_key] = v


func bundle_position(i: int) -> Vector3:
	var per_layer := 20
	@warning_ignore("integer_division")
	var layer := i / per_layer
	var r := i % per_layer
	var cx := r % 5
	@warning_ignore("integer_division")
	var cz := r / 5
	return Vector3((cx - 2) * 0.34, Furniture.top("cash_table") + 0.06 + layer * 0.1, (cz - 1.5) * 0.26)


## [plain, gold] bundles a sale of `items` items drops.
static func bundles_for(items: int) -> Array[int]:
	if items <= Config.CASH_PLAIN_ITEMS:
		return [maxi(items, 1), 0]
	@warning_ignore("integer_division")
	return [items % Config.CASH_GOLD_ITEMS, items / Config.CASH_GOLD_ITEMS]


func plain_bundles() -> int:
	_sync()
	return _plain


func gold_bundles() -> int:
	_sync()
	return _gold


func bundle_count() -> int:
	_sync()
	return mini(_plain + _gold, Config.CASH_MAX_BUNDLES)


## Keeps the bundle counts honest with the stored value (a loaded save has
## money on the pad but no record of the sales behind it).
func _sync() -> void:
	var v := value()
	if v <= 0:
		if _plain + _gold > 0:
			_plain = 0
			_gold = 0
			_dirty = true
	elif _plain + _gold == 0:
		_plain = clampi(int(ceil(v / 5.0)), 1, Config.CASH_PLAIN_ITEMS)
		_dirty = true


func _refresh() -> void:
	_sync()
	if not _dirty:
		return
	_dirty = false
	var hidden := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -1, 0))
	# Gold at the bottom of the pile, plain bills on top.
	var gold := mini(_gold, Config.CASH_MAX_BUNDLES)
	var plain := mini(_plain, Config.CASH_MAX_BUNDLES - gold)
	for i in Config.CASH_MAX_BUNDLES:
		var t := Transform3D(Basis(Vector3.UP, 0.12 * sin(i * 12.9898)), bundle_position(i))
		_mm_gold.set_instance_transform(i, t if i < gold else hidden)
		_mm.set_instance_transform(i, t if i >= gold and i < gold + plain else hidden)


## `items` = how many items the sale was for (decides the bundles).
func add_payment(amount: int, from: Vector3, items: int = 1) -> void:
	if amount <= 0:
		return
	_sync()
	var before := bundle_count()
	set_value(value() + amount)
	var b := bundles_for(items)
	_plain += b[0]
	_gold += b[1]
	_dirty = true
	var flights := clampi(b[0] + b[1], 1, 6)
	for i in flights:
		var slot := clampi(before + i, 0, Config.CASH_MAX_BUNDLES - 1)
		Fx.fly_item(Pool.CASH, from, to_global(bundle_position(slot)), _refresh, 0.25 + i * 0.05)


## Metres from which this pad's cash flies to the player (INF = anywhere).
static func pickup_radius() -> float:
	var level := int(GameState.get_stat("piggy_level"))
	if level >= Config.PIGGY_RADIUS.size():
		return INF
	return float(Config.PIGGY_RADIUS[maxi(level, 0)])


func _player_in_reach(p: Node3D) -> bool:
	var reach := pickup_radius()
	if is_inf(reach):
		return true
	var local := to_local(p.global_position)
	var dx := maxf(absf(local.x) - HALF.x, 0.0)
	var dz := maxf(absf(local.z) - HALF.y, 0.0)
	return Vector2(dx, dz).length() <= reach


func _physics_process(delta: float) -> void:
	var p := GameState.player()
	if p == null or not is_visible_in_tree():
		return
	if _float_accum > 0:
		_float_timer -= delta
		if _float_timer <= 0.0 or value() == 0:
			Fx.float_text("+" + GameState.format_money(_float_accum), p.global_position + Vector3(0, 2.4, 0), Color("b6f29a"))
			_float_accum = 0
	if value() <= 0 or not _player_in_reach(p):
		_collect_timer = 0.0
		_refresh()
		return
	_collect_timer += delta
	var guard := 0
	while _collect_timer >= Config.CASH_COLLECT_INTERVAL and value() > 0 and guard < 64:
		guard += 1
		_collect_timer -= Config.CASH_COLLECT_INTERVAL
		_sync()
		var n := maxi(_plain + _gold, 1)
		var chunk := int(ceil(float(value()) / n))
		set_value(value() - chunk)
		GameState.add_money(chunk)
		if _plain > 0:
			_plain -= 1
		elif _gold > 0:
			_gold -= 1
		_dirty = true
		if _float_accum == 0:
			_float_timer = 0.5
		_float_accum += chunk
		Fx.fly_item(Pool.CASH, to_global(bundle_position(mini(n, Config.CASH_MAX_BUNDLES) - 1)), p.global_position + Vector3(0, 1.0, 0))
		AudioManager.play("cash", randf_range(0.95, 1.2), -7.0)
		AudioManager.haptic()
	_refresh()
