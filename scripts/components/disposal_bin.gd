class_name DisposalBin
extends ItemContainer
## Compost Bin: standing on its pad for a moment dumps the stack from the top,
## one item at a time, paying back a share of each item's price. Once pigs are
## owned it also turns the dumped items into Scraps (pig feed).

const PIG_UNLOCK := &"pig_pen"

var scraps: PileContainer
var dumped_total: int = 0

var _lid: Node3D
var _area: Area3D
var _stand: float = 0.0
var _timer: float = 0.0
var _refund: float = 0.0
var _half: int = 0
var _float_accum: int = 0
var _float_timer: float = 0.0
var _lid_open: float = 0.0


func _init() -> void:
	persistent = false
	show_items = false


func _ready() -> void:
	add_to_group("bins")
	add_to_group("item_sources")
	add_child(MeshKit.model("compost_bin"))
	_lid = Node3D.new()
	_lid.position = Vector3(0, 1.0, -0.55)
	var lid_mesh := MeshKit.model("compost_lid")
	lid_mesh.position = Vector3(0, 0, 0.55)
	_lid.add_child(lid_mesh)
	add_child(_lid)
	# The trash mark is part of the bin: a dustbin glyph on the cream plate of
	# every side (two always face the camera) and on the lid.
	var mark := Node3D.new()
	mark.name = "TrashIcon"
	for side: Array in [[Vector3(0, 0.44, 0.535), 0.0], [Vector3(0, 0.44, -0.535), 180.0], [Vector3(0.585, 0.44, 0), 90.0], [Vector3(-0.585, 0.44, 0), -90.0]]:
		var decal := _decal(0.54)
		decal.position = side[0]
		decal.rotation_degrees.y = side[1]
		mark.add_child(decal)
	add_child(mark)
	# Flat on the lid, turned so it stands upright for the fixed camera.
	var lid_mark := _decal(0.72)
	lid_mark.name = "LidIcon"
	lid_mark.position = Vector3(0, 0.125, 0)
	lid_mark.rotation_degrees = Vector3(-90.0, Config.CAMERA_YAW_DEG - global_rotation_degrees.y, 0.0)
	lid_mesh.add_child(lid_mark)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 1.1, 1.2)
	shape.shape = box
	shape.position.y = 0.55
	body.add_child(shape)
	add_child(body)
	# Drop pad in front of the bin.
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	_area.position = Vector3(0, 0, 1.45)
	var a_shape := CollisionShape3D.new()
	var a_box := BoxShape3D.new()
	a_box.size = Vector3(1.9, 2.0, 1.6)
	a_shape.shape = a_box
	a_shape.position.y = 1.0
	_area.add_child(a_shape)
	_area.add_child(MeshKit.ground_quad(Vector2(1.9, 1.6), Color(0.45, 0.3, 0.15, 0.4), 0.025))
	add_child(_area)
	# Scraps output (appears with the pigs).
	scraps = PileContainer.new()
	scraps.name = "Scraps"
	scraps.capacity = Config.BIN_SCRAP_CAP
	scraps.grid = Vector2i(3, 2)
	scraps.spacing = Vector2(0.5, 0.48)
	scraps.base_height = 0.06
	scraps.set_item_type(&"scraps")
	scraps.position = Vector3(2.0, 0, 0)
	scraps.access_offset = Vector3(1.35, 0, 0)
	add_child(scraps)
	scraps.add_child(MeshKit.model("output_pad"))
	scraps.add_child(TransferZone.create(scraps, TransferZone.Mode.TAKE, Vector3(1.9, 2.0, 1.8)))
	var badge := Badge.new()
	badge.set_icon(UiKit.item_icon(&"scraps"))
	badge.position.y = 1.4
	scraps.add_child(badge)
	scraps.changed.connect(func() -> void: badge.set_count(scraps.total(), scraps.get_capacity()))
	badge.set_count(scraps.total(), scraps.get_capacity())
	Tappable.attach(self, Vector3(1.5, 1.6, 1.4), _info)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh_scraps())
	_refresh_scraps()
	super._ready()


## A flat trash glyph fixed on a face of the model (a sticker, not a billboard).
func _decal(height: float) -> Sprite3D:
	var tex := load("res://art/icons/trash.png") as Texture2D
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = height / tex.get_height()
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.double_sided = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


func makes_scraps() -> bool:
	return GameState.is_unlocked(PIG_UNLOCK)


func _refresh_scraps() -> void:
	var on := makes_scraps()
	scraps.visible = on
	scraps.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func get_capacity() -> int:
	return 1 << 30


func get_source_container(id: StringName) -> ItemContainer:
	return scraps if id == &"scraps" and makes_scraps() else null


## Dumping one item: pays the refund and feeds the scraps counter.
func push(id: StringName, from: Variant = null, _meta: Variant = null) -> void:
	if from != null and is_inside_tree():
		Fx.fly_item(id, from, global_position + Vector3(0, 0.9, 0))
	dumped_total += 1
	GameState.bump("binned")
	_refund += GameState.price_of(id) * Config.BIN_REFUND_RATE
	var whole := int(_refund)
	if whole > 0:
		_refund -= whole
		GameState.add_money(whole)
		if _float_accum == 0:
			_float_timer = 0.45
		_float_accum += whole
	if makes_scraps() and id != &"scraps":
		_half += 1
		if _half >= Config.BIN_ITEMS_PER_SCRAP:
			_half = 0
			if scraps.has_space_for(&"scraps"):
				scraps.push(&"scraps", global_position + Vector3(0, 0.9, 0))
	_lid_open = 0.35
	changed.emit()


func _physics_process(delta: float) -> void:
	_lid_open -= delta
	_lid.rotation.x = lerp_angle(_lid.rotation.x, -1.1 if _lid_open > 0.0 else 0.0, minf(1.0, delta * 14.0))
	if _float_accum > 0:
		_float_timer -= delta
		if _float_timer <= 0.0:
			Fx.float_text("+" + GameState.format_money(_float_accum), global_position + Vector3(0, 2.0, 0), Color("b6f29a"))
			_float_accum = 0
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null or player.stack.total() == 0:
		if player == null:
			_stand = 0.0
		_timer = 0.0
		return
	_stand += delta
	if _stand < Config.BIN_STAND_DELAY:
		return
	_timer += delta
	var guard := 0
	while _timer >= Config.BIN_DUMP_INTERVAL and guard < 32:
		guard += 1
		_timer -= Config.BIN_DUMP_INTERVAL
		var id := player.stack.pop_matching(func(_x: StringName) -> bool: return true)
		if id == &"":
			break
		push(id, player.stack.last_pop_position)
		AudioManager.play("squelch", randf_range(0.85, 1.2), -7.0)
		AudioManager.haptic()


func _info() -> Dictionary:
	var rows: Array = [
		Tappable.row("Accepts", "everything"),
		Tappable.row("Pays back", "%d%% of the price" % int(Config.BIN_REFUND_RATE * 100.0)),
		Tappable.row("Dumped so far", dumped_total),
	]
	if makes_scraps():
		rows.append(Tappable.bar("Scraps", scraps.total(), scraps.get_capacity(), UiKit.item_icon(&"scraps")))
	else:
		rows.append(Tappable.row("Scraps", "once you own pigs"))
	return {"title": "Compost Bin",
		"description": "Stand on the pad to dump your stack from the top. Step off to stop. Every %d dumped items become 1 Scraps for the pigs." % Config.BIN_ITEMS_PER_SCRAP,
		"rows": rows}
