class_name Field
extends Node3D
## Rectangle of crop tiles. Each tile grows on its own timer; crops are drawn
## with one MultiMesh per growth stage (sprout, growing, ripe).

enum { SPROUT, GROWING, RIPE, GOLDEN }

@export var crop: CropData
@export var cols: int = 4
@export var rows: int = 4

var crate: PileContainer
var last_harvest_position: Vector3 = Vector3.ZERO

var _timers: PackedFloat32Array = PackedFloat32Array()   # seconds left; 0 = ripe
var _totals: PackedFloat32Array = PackedFloat32Array()   # grow time used for the tile
var _stages: PackedByteArray = PackedByteArray()
var _yaws: PackedFloat32Array = PackedFloat32Array()
var _mm: Array[MultiMesh] = []
var _ripe_count: int = 0
var _badge: Badge
var _golden: PackedByteArray = PackedByteArray()


func _ready() -> void:
	add_to_group("fields")
	add_to_group("item_sources")
	add_to_group("producers")
	_build_soil()
	var n := cols * rows
	_timers.resize(n)
	_totals.resize(n)
	_stages.resize(n)
	_yaws.resize(n)
	_golden.resize(n)
	var ripe_mesh := _scene_mesh(crop.ripe_scene)
	var meshes: Array[Mesh] = [_scene_mesh(crop.sprout_scene), ripe_mesh, ripe_mesh, ripe_mesh]
	for stage in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[stage]
		mm.instance_count = n
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = MeshKit.material(["toon", "toon", "sway", "gold"][stage])
		add_child(mmi)
		_mm.append(mm)
	# On load every field starts fully ripe (growth timers are not saved).
	for i in n:
		_timers[i] = 0.0
		_totals[i] = 1.0
		_stages[i] = RIPE
		_yaws[i] = randf_range(-0.35, 0.35)
		_update_tile(i)
	_ripe_count = n
	_build_crate()
	Tappable.attach(self, Vector3(cols + 0.4, 1.0, rows + 0.4), _info)


func item_id() -> StringName:
	return crop.item.id


func _build_soil() -> void:
	var K := MeshKit
	var parts: Array = [K.box(Vector3(cols + 0.5, 0.06, rows + 0.5), Vector3(0, 0.03, 0), Config.COL_SOIL_BORDER)]
	for i in cols * rows:
		var p := tile_position(i)
		parts.append(K.box(Vector3(0.9, 0.08, 0.9), Vector3(p.x, 0.04, p.z), Config.COL_SOIL))
	add_child(K.instance(parts, "field_soil_%d_%d" % [cols, rows]))


func _build_crate() -> void:
	crate = PileContainer.new()
	crate.name = "Crate"
	crate.capacity = Config.FIELD_CRATE_CAPACITY
	crate.grid = Vector2i(2, 2)
	crate.spacing = Vector2(0.36, 0.36)
	crate.base_height = 0.1
	crate.set_item_type(item_id())
	crate.position = Vector3(cols * 0.5 + 0.9, 0, rows * 0.5 - 0.45)
	crate.access_offset = Vector3(0, 0, 1.05)
	add_child(crate)
	crate.add_child(MeshKit.model("field_crate"))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.0, 0.9)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	crate.add_child(body)
	var zone := TransferZone.create(crate, TransferZone.Mode.TAKE, Vector3(2.0, 2.0, 2.0))
	zone.position = Vector3(0.25, 0, 0.25)
	crate.add_child(zone)
	_badge = Badge.new()
	_badge.set_icon(crop.item.icon)
	_badge.position.y = 1.55
	crate.add_child(_badge)
	crate.changed.connect(_refresh_badge)
	_refresh_badge()


func _refresh_badge() -> void:
	_badge.set_count(crate.total(), crate.get_capacity())


static func _scene_mesh(scene: PackedScene) -> Mesh:
	if scene == null:
		return null
	var inst := scene.instantiate()
	if inst.has_method("build"):
		inst.call("build")
	var mesh: Mesh = null
	if inst is MeshInstance3D:
		mesh = (inst as MeshInstance3D).mesh
	else:
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			mesh = (found[0] as MeshInstance3D).mesh
	inst.free()
	return mesh


func tile_position(i: int) -> Vector3:
	var c := i % cols
	@warning_ignore("integer_division")
	var r := i / cols
	return Vector3(c - (cols - 1) * 0.5, 0.08, r - (rows - 1) * 0.5)


func _update_tile(i: int) -> void:
	var stage := _stages[i]
	if stage == RIPE and _golden[i] == 1:
		stage = GOLDEN
	var pos := tile_position(i)
	var hidden := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), pos + Vector3(0, -1, 0))
	var basis := Basis(Vector3.UP, _yaws[i])
	for s in 4:
		if s != stage:
			_mm[s].set_instance_transform(i, hidden)
	if stage == GROWING:
		var t := 1.0 - _timers[i] / maxf(_totals[i], 0.01)
		var k := clampf((t - Config.SPROUT_PHASE) / (1.0 - Config.SPROUT_PHASE), 0.0, 1.0)
		basis = basis.scaled(Vector3.ONE * lerpf(0.3, 1.0, k))
	_mm[stage].set_instance_transform(i, Transform3D(basis, pos))


func _process(delta: float) -> void:
	for i in _timers.size():
		if _timers[i] <= 0.0:
			continue
		_timers[i] -= delta
		var stage := SPROUT
		if _timers[i] <= 0.0:
			_timers[i] = 0.0
			stage = RIPE
		elif 1.0 - _timers[i] / maxf(_totals[i], 0.01) >= Config.SPROUT_PHASE:
			stage = GROWING
		if stage != _stages[i] or stage == GROWING:
			var ripened := stage == RIPE and _stages[i] != RIPE
			if ripened:
				_golden[i] = 1 if randf() < GameState.get_stat("golden_chance") else 0
			_stages[i] = stage
			_update_tile(i)
			if ripened:
				_ripe_count += 1
				_sparkle(i)


func _sparkle(i: int) -> void:
	var p := GameState.player()
	var pos := to_global(tile_position(i) + Vector3(0, 0.5, 0))
	if p != null and p.global_position.distance_to(pos) < 14.0:
		Fx.sparkle(pos)


func has_ripe() -> bool:
	return _ripe_count > 0


func _nearest_ripe_index(world_pos: Vector3, radius: float) -> int:
	var local := to_local(world_pos)
	var best := -1
	var best_d := radius * radius
	for i in _stages.size():
		if _stages[i] != RIPE:
			continue
		var tp := tile_position(i)
		var d := Vector2(tp.x - local.x, tp.z - local.z).length_squared()
		if d <= best_d:
			best_d = d
			best = i
	return best


## World position of the closest ripe tile (the field centre if none).
func nearest_ripe(world_pos: Vector3) -> Vector3:
	var i := _nearest_ripe_index(world_pos, 9999.0)
	if i == -1:
		return global_position
	var p := to_global(tile_position(i))
	p.y = 0.0
	return p


## Harvests one ripe tile within `radius` of `world_pos`. The caller then pushes
## item_id() into a stack, flying in from last_harvest_position.
func harvest_near(world_pos: Vector3, radius: float) -> bool:
	if _ripe_count <= 0:
		return false
	var i := _nearest_ripe_index(world_pos, radius)
	if i == -1:
		return false
	var grow := crop.grow_time_s * GameState.get_stat("grow_time_mult")
	_timers[i] = grow
	_totals[i] = grow
	_stages[i] = SPROUT
	_ripe_count -= 1
	last_harvest_position = to_global(tile_position(i) + Vector3(0, 0.3, 0))
	if _golden[i] == 1:
		# A golden crop is worth 10x: the item plus the difference in cash.
		_golden[i] = 0
		var bonus := GameState.price_of(item_id()) * (Config.GOLDEN_VALUE_MULT - 1)
		GameState.add_money(bonus)
		Fx.float_text("Golden! +" + GameState.format_money(bonus), last_harvest_position + Vector3(0, 1.4, 0), Color("ffe066"))
		Fx.sparkle(last_harvest_position)
		AudioManager.play("kaching", 1.4, -8.0)
	_update_tile(i)
	GameState.record_production(item_id())
	return true


func ripe_count() -> int:
	return _ripe_count


func produced_items() -> Array:
	return [item_id()]


func _info() -> Dictionary:
	return {
		"title": "%s Field" % crop.item.display_name, "icon": crop.item.icon, "description": crop.description,
		"rows": [
			Tappable.row("Grow time", Tappable.seconds(crop.grow_time_s * GameState.get_stat("grow_time_mult")) + " per tile"),
			Tappable.row("Sells for", GameState.format_money(GameState.price_of(item_id()))),
			Tappable.row("Ripe now", "%d / %d" % [_ripe_count, cols * rows]),
			Tappable.row("Helpers", Tappable.helpers_for(self)),
			Tappable.bar("Field crate", crate.total(), crate.get_capacity(), crop.item.icon),
		]}


func get_source_container(_id: StringName) -> ItemContainer:
	return crate


func get_dest_container(_id: StringName) -> ItemContainer:
	return crate
