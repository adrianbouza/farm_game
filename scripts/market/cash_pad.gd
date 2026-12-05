class_name CashPad
extends Node3D
## Where payments land as bill bundles. Stores the full value; shows at most
## CASH_MAX_BUNDLES meshes. The player collects everything by walking onto it.

const HALF := Vector2(1.1, 0.9)

## Empty = the Farm Stand's pad. Any other key is a separate pad (loading bay...).
@export var pad_key: String = ""

var _mm: MultiMesh
var _shown: int = -1
var _collect_timer: float = 0.0
var _float_accum: int = 0
var _float_timer: float = 0.0


func _ready() -> void:
	add_child(MeshKit.model("cash_pad"))
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = MeshKit.build(Models.parts("item_cash"), "model_item_cash")
	_mm.instance_count = Config.CASH_MAX_BUNDLES
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.material_override = MeshKit.material("toon")
	add_child(mmi)
	_refresh()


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
	return Vector3((cx - 2) * 0.42, 0.06 + layer * 0.1, (cz - 1.5) * 0.4)


func bundle_count() -> int:
	var v := value()
	if v <= 0:
		return 0
	return clampi(int(ceil(float(v) / Config.CASH_BUNDLE_VALUE)), 1, Config.CASH_MAX_BUNDLES)


func _refresh() -> void:
	var n := bundle_count()
	if n == _shown:
		return
	_shown = n
	for i in Config.CASH_MAX_BUNDLES:
		var t := Transform3D(Basis(Vector3.UP, 0.12 * sin(i * 12.9898)), bundle_position(i))
		if i >= n:
			t = Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -1, 0))
		_mm.set_instance_transform(i, t)


func add_payment(amount: int, from: Vector3) -> void:
	if amount <= 0:
		return
	var before := bundle_count()
	set_value(value() + amount)
	var after := bundle_count()
	var flights := clampi(int(ceil(float(amount) / Config.CASH_BUNDLE_VALUE)), 1, 5)
	for i in flights:
		var slot := clampi(before + i, 0, maxi(after - 1, 0))
		Fx.fly_item(Pool.CASH, from, to_global(bundle_position(slot)), _refresh, 0.25 + i * 0.05)


func _player_in_reach(p: Node3D) -> bool:
	var local := to_local(p.global_position)
	var reach := Config.CASH_PICKUP_RADIUS * 0.5
	return absf(local.x) <= HALF.x + reach and absf(local.z) <= HALF.y + reach


func _physics_process(delta: float) -> void:
	var p := GameState.player()
	if p == null:
		return
	if _float_accum > 0:
		_float_timer -= delta
		if _float_timer <= 0.0 or value() == 0:
			Fx.float_text("+" + GameState.format_money(_float_accum), p.global_position + Vector3(0, 2.4, 0), Color("b6f29a"))
			_float_accum = 0
	if value() <= 0 or not _player_in_reach(p):
		_collect_timer = 0.0
		return
	_collect_timer += delta
	var guard := 0
	while _collect_timer >= Config.CASH_COLLECT_INTERVAL and value() > 0 and guard < 64:
		guard += 1
		_collect_timer -= Config.CASH_COLLECT_INTERVAL
		var n := bundle_count()
		var chunk := int(ceil(float(value()) / n))
		set_value(value() - chunk)
		GameState.add_money(chunk)
		if _float_accum == 0:
			_float_timer = 0.5
		_float_accum += chunk
		Fx.fly_item(Pool.CASH, to_global(bundle_position(n - 1)), p.global_position + Vector3(0, 1.0, 0))
		AudioManager.play("cash", randf_range(0.95, 1.2), -7.0)
		AudioManager.haptic()
	_refresh()
