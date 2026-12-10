class_name DisposalBin
extends ItemContainer
## Compost Bin: standing on its pad for a moment dumps the stack from the top,
## one item at a time, paying back a share of each item's price, and turns the
## dumped items into Scraps. Play-test 4: scraps are the farmland's compost.
## Play-test 5: a bin makes nothing on its own. Cut grass from the tall grass
## becomes scraps one for one (other items two for one). Play-test 7: a bin
## takes everything, whatever its scraps pile holds (cut grass first).

const PIG_UNLOCK := &"pig_pen"

## Play-test 7: the scraps pile in front of the drop pad instead of beside the
## bin, so the bin, its pad and its pile fit a narrow strip in a corner.
@export var scraps_ahead: bool = false
## Play-test 11: the bin in the middle, its pad on one side (local -x) and its
## scraps pile on the other (local +x), all in one row along a narrow strip,
## with room to walk past on the `walk_side` (local +z = 1, -z = -1).
@export var side_pad: bool = false
@export var walk_side: float = 1.0

const SIDE_PAD := Vector3(-1.55, 0, 0)
const SIDE_PAD_SIZE := Vector2(1.6, 1.5)      # (local x along the row, z across it)
const SIDE_SCRAPS := Vector3(1.95, 0, 0)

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
## Play-test 11: one item at a time, with a bar round the pad.
var loader := PadLoader.new()
var border: PadBorder


func _init() -> void:
	persistent = false
	show_items = false


func _ready() -> void:
	add_to_group("bins")
	add_to_group("item_sources")
	var pad_at := SIDE_PAD if side_pad else Vector3(0, 0, 1.45)
	var pad_size := SIDE_PAD_SIZE if side_pad else Vector2(1.9, 1.6)
	access_offset = pad_at      # helpers stand on the drop pad
	add_child(MeshKit.model("compost_bin"))
	_lid = Node3D.new()
	_lid.position = Vector3(0, 1.0, -0.55)
	var lid_mesh := MeshKit.model("compost_lid")
	lid_mesh.position = Vector3(0, 0, 0.55)
	_lid.add_child(lid_mesh)
	add_child(_lid)
	# The trash mark is part of the bin: one dustbin glyph flat on the lid
	# (play-test 3: only on top, the sides stay plain green).
	var lid_mark := _decal(0.72)
	lid_mark.name = "LidIcon"
	lid_mark.position = Vector3(0, 0.125, 0)
	# Turned so it stands upright for the fixed camera.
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
	_area.position = pad_at
	var a_shape := CollisionShape3D.new()
	var a_box := BoxShape3D.new()
	a_box.size = Vector3(pad_size.x, 2.0, pad_size.y)
	a_shape.shape = a_box
	a_shape.position.y = 1.0
	_area.add_child(a_shape)
	_area.add_child(MeshKit.ground_quad(pad_size, Color(0.45, 0.3, 0.15, 0.4), 0.025))
	border = PadBorder.make(pad_size)
	border.name = "Border"
	border.follow_rate = 60.0
	_area.add_child(border)
	add_child(_area)
	# Scraps output.
	scraps = PileContainer.new()
	scraps.name = "Scraps"
	scraps.capacity = Config.BIN_SCRAP_CAP
	scraps.grid = Vector2i(3, 2)
	scraps.spacing = Vector2(0.5, 0.48)
	scraps.set_item_type(&"scraps")
	scraps.position = Vector3(0, 0, 3.3) if scraps_ahead else Vector3(2.0, 0, 0)
	scraps.access_offset = Vector3(0, 0, 1.2) if scraps_ahead else Vector3(1.35, 0, 0)
	if side_pad:
		scraps.position = SIDE_SCRAPS
		scraps.access_offset = Vector3(0, 0, 1.0 * walk_side)
	add_child(scraps)
	Furniture.dress_output(scraps, &"scraps")
	var take := TransferZone.create(scraps, TransferZone.Mode.TAKE, Vector3(1.9, 2.0, 1.8))
	# The farmer picks up only the scraps the fields can use.
	take.take_limit = func(_stack: ItemStack) -> int: return Field.scraps_needed(get_tree())
	scraps.add_child(take)
	var badge := Badge.new()
	badge.set_icon(UiKit.item_icon(&"scraps"))
	badge.position.y = 1.4
	scraps.add_child(badge)
	# Play-test 7: the count only, never a FULL stamp: it read as "the bin
	# takes nothing", and a bin takes trash whatever its scraps pile holds.
	var show := func() -> void: badge.set_text("%d/%d" % [scraps.total(), scraps.get_capacity()])
	scraps.changed.connect(show)
	show.call()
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
	return true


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
		_half += Config.BIN_ITEMS_PER_SCRAP if id == &"cut_grass" else 1
		if _half >= Config.BIN_ITEMS_PER_SCRAP:
			_half -= Config.BIN_ITEMS_PER_SCRAP
			if scraps.has_space_for(&"scraps"):
				scraps.push(&"scraps", global_position + Vector3(0, 0.9, 0))
				GameState.record_production(&"scraps")
	_lid_open = 0.35
	changed.emit()


## True while the bin has room for the scraps more cut grass would make.
var _grass_visit: bool = false


func wants_grass() -> bool:
	return makes_scraps() and scraps.has_space_for(&"scraps")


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
			_grass_visit = false
			loader.reset()
		_timer = 0.0
		border.show_state(player != null, false, 0.0)
		return
	# Play-test 7: a bin takes everything, always (full scraps or not). Cut
	# grass goes in first, then the rest of the stack.
	if player.stack.count(&"cut_grass") > 0:
		_grass_visit = true
	# Play-test 11: the bar runs round the pad for every item (see PadLoader).
	var n := loader.step(delta, PadLoader.is_still(player))
	border.show_state(true, true, loader.progress())
	var guard := 0
	while n > 0 and guard < 32:
		guard += 1
		n -= 1
		var grass_first := player.stack.count(&"cut_grass") > 0
		var id := player.stack.pop_matching(func(x: StringName) -> bool: return not grass_first or x == &"cut_grass")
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
		"description": "Stand on the pad to dump your stack from the top. Step off to stop. Cut grass becomes scraps one for one, and only the grass is taken while you carry any; every %d other items become 1 Scraps." % Config.BIN_ITEMS_PER_SCRAP,
		"rows": rows}
