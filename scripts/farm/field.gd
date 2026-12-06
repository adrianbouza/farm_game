class_name Field
extends Node3D
## One crop's field, bought tile by tile (v4). A new field starts with a few
## tilled tiles next to the path; the rest is drawn as pale untilled outlines.
## The next tiles show a price peg: standing on one pays for it, the soil flips
## and the tile is ripe at once. Every 4th tile is a milestone that also needs
## materials. Each tile grows on its own timer; crops are drawn with one
## MultiMesh per growth stage (sprout, growing, ripe).

enum { SPROUT, GROWING, RIPE, GOLDEN }

const COL_UNTILLED := Color("d8c693")
const COL_UNTILLED_TILE := Color("e6d8ac")
const COL_GOLD := Color("ffd24a")

@export var crop: CropData
@export var cols: int = 4
@export var rows: int = 4
## Corner of the field nearest the path (sign of local X, sign of local Z).
## Tiles are bought outwards from it.
@export var path_corner: Vector2i = Vector2i(1, 1)

## The harvest basket. It only exists in the world once a Harvester works this
## field (it arrives with them); carriers and the player take from it.
var crate: PileContainer
var last_harvest_position: Vector3 = Vector3.ZERO

var _timers: PackedFloat32Array = PackedFloat32Array()   # seconds left; 0 = ripe
var _totals: PackedFloat32Array = PackedFloat32Array()   # grow time used for the tile
var _stages: PackedByteArray = PackedByteArray()
var _yaws: PackedFloat32Array = PackedFloat32Array()
var _owned: PackedByteArray = PackedByteArray()          # 1 = tilled
var _order: Array[int] = []                              # every tile, in buying order
var _mm: Array[MultiMesh] = []
var _soil: MultiMesh
var _outline: MultiMesh
var _ripe_count: int = 0
var _badge: Badge
var _golden: PackedByteArray = PackedByteArray()
var _pegs: Dictionary = {}          # tile index -> Node3D
var _stand_tile: int = -1
var _stand_time: float = 0.0
var _pay_accum: float = 0.0
var _mat_timer: float = 0.0
var _bill_timer: float = 0.0
var _basket_on: bool = false
var _gold_frame: MeshInstance3D
var _pulse: float = 0.0


func _ready() -> void:
	add_to_group("fields")
	add_to_group("item_sources")
	add_to_group("producers")
	var n := cols * rows
	_timers.resize(n)
	_totals.resize(n)
	_stages.resize(n)
	_yaws.resize(n)
	_golden.resize(n)
	_owned.resize(n)
	_build_order()
	_load_state()
	_build_soil()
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
	# On load every owned tile starts ripe (growth timers are not saved).
	for i in n:
		_timers[i] = 0.0
		_totals[i] = 1.0
		_stages[i] = RIPE
		_yaws[i] = randf_range(-0.35, 0.35)
		_update_tile(i)
	_ripe_count = tiles_owned()
	_build_crate()
	_refresh_pegs()
	_refresh_gold()
	Tappable.attach(self, Vector3(cols + 0.4, 1.0, rows + 0.4), _info)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh_basket.call_deferred(true))
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_peg_labels())
	_refresh_basket.call_deferred(false)


func item_id() -> StringName:
	return crop.item.id


# ---------------------------------------------------------------- tiles
func max_tiles() -> int:
	return mini(crop.max_tiles, cols * rows)


func start_tiles() -> int:
	return mini(crop.start_tiles, max_tiles())


func tiles_owned() -> int:
	var n := 0
	for v in _owned:
		n += v
	return n


func is_full() -> bool:
	return tiles_owned() >= max_tiles()


func owns(i: int) -> bool:
	return _owned[i] == 1


func state() -> Dictionary:
	return GameState.field_state(String(name))


## Every tile sorted outwards from the path corner (rings, so the start block
## is a square in that corner).
func _build_order() -> void:
	var cx := cols - 1 if path_corner.x > 0 else 0
	var cz := rows - 1 if path_corner.y > 0 else 0
	var all: Array = []
	for i in cols * rows:
		var c := i % cols
		@warning_ignore("integer_division")
		var r := i / cols
		var ring := maxi(absi(c - cx), absi(r - cz))
		all.append([ring * 1000 + (absi(c - cx) + absi(r - cz)) * 10 + (1 if absi(c - cx) > absi(r - cz) else 0), i])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	_order.clear()
	for e: Array in all:
		_order.append(int(e[1]))
	_order.resize(max_tiles())


func _load_state() -> void:
	var st := state()
	var tiles: Array = st.get("tiles", [])
	if bool(st.get("full", false)):
		# A field owned before v4 counts as fully bought.
		tiles = _order.duplicate()
		st.erase("full")
		st["rewarded"] = true
	if tiles.is_empty():
		tiles = _order.slice(0, start_tiles())
	_owned.fill(0)
	var clean: Array = []
	for t in tiles:
		var i := int(t)
		if i >= 0 and i < _owned.size() and _order.has(i) and _owned[i] == 0:
			_owned[i] = 1
			clean.append(i)
	st["tiles"] = clean


## The tiles that can be bought now (they carry a price peg).
func peg_tiles() -> Array[int]:
	var out: Array[int] = []
	for i in _order:
		if _owned[i] == 0:
			out.append(i)
			if out.size() >= Config.TILE_PEGS_SHOWN:
				break
	return out


## Where to stand to buy a tile (world space).
func peg_position(i: int) -> Vector3:
	var p := to_global(tile_position(i))
	p.y = 0.0
	return p


static func tile_price(first_cost: int, growth: float, bought: int) -> int:
	var v := first_cost * pow(growth, bought)
	return GameState.round_sig(v, 2) if v >= 100.0 else int(round(v))


## Money price of the next tile.
func next_tile_cost() -> int:
	return tile_price(crop.first_tile_cost, crop.tile_growth, tiles_owned() - start_tiles())


## Materials the next tile needs (milestones only): item id (String) -> count.
func next_tile_materials() -> Dictionary:
	var d: Variant = crop.milestone_costs.get(tiles_owned() + 1, {})
	return d if typeof(d) == TYPE_DICTIONARY else {}


func tile_money_left() -> int:
	return maxi(0, next_tile_cost() - int(state().get("paid", 0)))


func tile_material_left(id: StringName) -> int:
	var mats: Dictionary = state().get("mats", {})
	return maxi(0, int(next_tile_materials().get(String(id), 0)) - int(mats.get(String(id), 0)))


func tile_paid_up() -> bool:
	if tile_money_left() > 0:
		return false
	for key in next_tile_materials():
		if tile_material_left(StringName(key)) > 0:
			return false
	return true


## 0..1: how much of the next tile the player could pay right now.
func tile_progress() -> float:
	var cost := next_tile_cost()
	if cost <= 0:
		return 1.0
	return clampf(float(int(state().get("paid", 0)) + GameState.money) / cost, 0.0, 1.0)


## True when the wallet covers the next tile (materials aside).
func can_afford_tile() -> bool:
	return not is_full() and GameState.money >= tile_money_left()


## Tills tile `i` (it must carry a peg). Used by the peg and by tests.
func buy_tile(i: int) -> bool:
	if is_full() or _owned[i] == 1 or not peg_tiles().has(i):
		return false
	_owned[i] = 1
	var st := state()
	(st["tiles"] as Array).append(i)
	st["paid"] = 0
	st["mats"] = {}
	# The new tile is ripe straight away, the first time.
	_timers[i] = 0.0
	_stages[i] = RIPE
	_golden[i] = 0
	_ripe_count += 1
	_update_soil(i)
	_update_tile(i)
	var pos := to_global(tile_position(i))
	Fx.dust(pos + Vector3(0, 0.2, 0))
	Fx.sparkle(pos + Vector3(0, 0.5, 0))
	AudioManager.play("pop", 0.8, -2.0)
	AudioManager.haptic(20)
	EventBus.tile_bought.emit(self, tiles_owned())
	_refresh_pegs()
	if is_full():
		_complete()
	SaveManager.save_game()
	return true


## The last tile: a one-time cash reward and a gold border.
func _complete() -> void:
	var st := state()
	_refresh_gold()
	if bool(st.get("rewarded", false)):
		return
	st["rewarded"] = true
	var reward := Config.FULL_FIELD_HARVESTS * max_tiles() * GameState.price_of(item_id())
	GameState.add_money(reward)
	Fx.float_text("Field complete! +" + GameState.format_money(reward), global_position + Vector3(0, 2.2, 0), COL_GOLD)
	EventBus.field_completed.emit(self)
	EventBus.level_up.emit(global_position, "%s field complete!" % crop.item.display_name)


func full_field_reward() -> int:
	return Config.FULL_FIELD_HARVESTS * max_tiles() * GameState.price_of(item_id())


# ---------------------------------------------------------------- visuals
func _build_soil() -> void:
	var K := MeshKit
	add_child(K.instance([K.box(Vector3(cols + 0.5, 0.06, rows + 0.5), Vector3(0, 0.03, 0), COL_UNTILLED)], "field_base_%d_%d" % [cols, rows]))
	_soil = MultiMesh.new()
	_soil.transform_format = MultiMesh.TRANSFORM_3D
	_soil.mesh = K.build([K.box(Vector3(0.9, 0.08, 0.9), Vector3(0, 0.04, 0), Config.COL_SOIL)], "field_tile_soil")
	_soil.instance_count = cols * rows
	_outline = MultiMesh.new()
	_outline.transform_format = MultiMesh.TRANSFORM_3D
	_outline.mesh = K.build([K.box(Vector3(0.9, 0.02, 0.9), Vector3(0, 0.065, 0), COL_UNTILLED_TILE),
		K.box(Vector3(0.74, 0.022, 0.74), Vector3(0, 0.067, 0), COL_UNTILLED)], "field_tile_outline")
	_outline.instance_count = cols * rows
	for mm: MultiMesh in [_soil, _outline]:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = K.material("toon")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	for i in cols * rows:
		_update_soil(i)


func _update_soil(i: int) -> void:
	var p := tile_position(i)
	var here := Transform3D(Basis(), Vector3(p.x, 0.0, p.z))
	var hidden := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(p.x, -1.0, p.z))
	_soil.set_instance_transform(i, here if _owned[i] == 1 else hidden)
	_outline.set_instance_transform(i, here if _owned[i] == 0 and _order.has(i) else hidden)


func _refresh_gold() -> void:
	if not is_full():
		return
	if _gold_frame == null:
		var K := MeshKit
		var w := cols + 0.62
		var d := rows + 0.62
		_gold_frame = K.instance([
			K.box(Vector3(w, 0.1, 0.12), Vector3(0, 0.07, -d * 0.5), COL_GOLD), K.box(Vector3(w, 0.1, 0.12), Vector3(0, 0.07, d * 0.5), COL_GOLD),
			K.box(Vector3(0.12, 0.1, d), Vector3(-w * 0.5, 0.07, 0), COL_GOLD), K.box(Vector3(0.12, 0.1, d), Vector3(w * 0.5, 0.07, 0), COL_GOLD),
		], "field_gold_%d_%d" % [cols, rows])
		_gold_frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_gold_frame)


func has_gold_border() -> bool:
	return _gold_frame != null


# ---------------------------------------------------------------- pegs
func _refresh_pegs() -> void:
	var wanted := peg_tiles()
	for i in _pegs.keys():
		if not wanted.has(i):
			(_pegs[i] as Node3D).queue_free()
			_pegs.erase(i)
	for i in wanted:
		if not _pegs.has(i):
			_pegs[i] = _make_peg(i)
	_refresh_peg_labels()


func _make_peg(i: int) -> Node3D:
	var peg := Node3D.new()
	peg.position = tile_position(i)
	var K := MeshKit
	peg.add_child(K.instance([
		K.cyl(0.05, 0.07, 0.5, Vector3(0.3, 0.25, -0.3), Config.COL_WOOD_DARK, Vector3.ZERO, 8),
		K.box(Vector3(0.5, 0.3, 0.05), Vector3(0.3, 0.55, -0.3), Config.COL_WOOD, Vector3(0, -Config.CAMERA_YAW_DEG, 0)),
	], "tile_peg"))
	var ring := ProgressRing.new()
	ring.radius = 0.5
	ring.name = "Ring"
	peg.add_child(ring)
	var price := UiKit.label3d("", 40)
	price.name = "Price"
	price.position = Vector3(0.3, 1.0, -0.3)
	peg.add_child(price)
	var badge := Badge.new()
	badge.name = "Mats"
	badge.position = Vector3(0.3, 1.55, -0.3)
	badge.visible = false
	peg.add_child(badge)
	add_child(peg)
	return peg


func _refresh_peg_labels() -> void:
	if _pegs.is_empty():
		return
	var left := tile_money_left()
	var mats := next_tile_materials()
	var progress := tile_progress()
	for i in _pegs:
		var peg: Node3D = _pegs[i]
		var price: Label3D = peg.get_node("Price")
		price.text = GameState.format_money(left) if left > 0 else "OK"
		price.modulate = Color.WHITE if progress >= 1.0 else Color("ffd0c0")
		(peg.get_node("Ring") as ProgressRing).set_progress(progress if Config.engagement.progress_rings else -1.0)
		var badge: Badge = peg.get_node("Mats")
		badge.visible = not mats.is_empty()
		if not mats.is_empty():
			var key: String = mats.keys()[0]
			var need := int(mats[key])
			badge.set_icon(UiKit.item_icon(StringName(key)))
			badge.set_text("%d/%d" % [need - tile_material_left(StringName(key)), need])


func _tick_pegs(delta: float) -> void:
	if _pegs.is_empty():
		return
	var player := GameState.player() as Player
	if player == null:
		return
	var local := to_local(player.global_position)
	var on := -1
	for i in _pegs:
		var tp := tile_position(i)
		if Vector2(tp.x - local.x, tp.z - local.z).length() <= Config.TILE_PEG_RADIUS:
			on = i
			break
	if on != _stand_tile:
		_stand_tile = on
		_stand_time = 0.0
		_pay_accum = 0.0
	if on == -1:
		return
	# Walking across a peg does not count as standing on it.
	if _stand_time < Config.TILE_STAND_DELAY:
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand_time += delta
		return
	var changed := false
	var left := tile_money_left()
	if left > 0 and GameState.money > 0:
		_pay_accum += maxf(next_tile_cost() / 0.4, Config.UNLOCK_MIN_DRAIN_RATE) * delta
		var amount := mini(int(_pay_accum), mini(left, GameState.money))
		if amount > 0:
			_pay_accum -= amount
			var st := state()
			st["paid"] = int(st.get("paid", 0)) + amount
			GameState.add_money(-amount)
			changed = true
			_bill_timer -= delta
			if _bill_timer <= 0.0:
				_bill_timer = 0.07
				Fx.fly_item(Pool.CASH, player.global_position + Vector3(0, 1.1, 0), to_global(tile_position(on)) + Vector3(0, 0.2, 0))
				AudioManager.play("cash", 1.3, -10.0)
	var mats := next_tile_materials()
	if not mats.is_empty():
		var god := GameState.is_god_mode()
		_mat_timer += delta
		var guard := 0
		while _mat_timer >= Config.DROP_INTERVAL and guard < 32:
			guard += 1
			var id := player.stack.pop_matching(func(x: StringName) -> bool: return tile_material_left(x) > 0)
			if id == &"" and god:
				for key in mats:
					if tile_material_left(StringName(key)) > 0:
						id = StringName(key)
						break
			if id == &"":
				break
			_mat_timer -= Config.DROP_INTERVAL
			var st := state()
			var got: Dictionary = st.get("mats", {})
			got[String(id)] = int(got.get(String(id), 0)) + 1
			st["mats"] = got
			Fx.fly_item(id, player.global_position + Vector3(0, 1.2, 0), to_global(tile_position(on)) + Vector3(0, 0.2, 0))
			AudioManager.play("thud", 1.1, -6.0)
			changed = true
		_mat_timer = minf(_mat_timer, Config.DROP_INTERVAL)
	if tile_paid_up():
		buy_tile(on)
	elif changed:
		_refresh_peg_labels()


# ---------------------------------------------------------------- harvest basket
func _build_crate() -> void:
	crate = PileContainer.new()
	crate.name = "Crate"
	crate.capacity = Config.FIELD_CRATE_CAPACITY
	crate.grid = Vector2i(2, 2)
	crate.spacing = Vector2(0.36, 0.36)
	crate.base_height = 0.1
	crate.set_item_type(item_id())
	# Beside the field, on the side away from the path corner's X.
	crate.position = Vector3(-path_corner.x * (cols * 0.5 + 0.9), 0, path_corner.y * (rows * 0.5 - 0.45))
	crate.access_offset = Vector3(0, 0, path_corner.y * 1.05)
	add_child(crate)
	crate.add_child(MeshKit.model("field_crate"))
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.0, 0.9)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	crate.add_child(body)
	var zone := TransferZone.create(crate, TransferZone.Mode.TAKE, Vector3(2.0, 2.0, 2.0))
	zone.position = Vector3(-path_corner.x * 0.25, 0, path_corner.y * 0.25)
	crate.add_child(zone)
	_badge = Badge.new()
	_badge.set_icon(crop.item.icon)
	_badge.position.y = 1.55
	crate.add_child(_badge)
	# The sign that says whose basket this is.
	var sign_label := UiKit.label3d("Harvest basket", 30)
	sign_label.position.y = 2.15
	crate.add_child(sign_label)
	var outfit := Helper.outfit_for(&"harvester")
	if outfit != null and outfit.badge_icon != null:
		var icon := UiKit.sprite3d(outfit.badge_icon, 0.34, 4)
		icon.position = Vector3(-0.55, 1.55, 0)
		crate.add_child(icon)
	crate.changed.connect(_refresh_badge)
	_refresh_badge()
	_set_basket(false)


func _refresh_badge() -> void:
	_badge.set_count(crate.total(), crate.get_capacity())


## True once a hired Harvester works this field.
func has_harvester() -> bool:
	for h: Helper in get_tree().get_nodes_in_group("helpers"):
		if h.job == Helper.Job.HARVESTER and h.visible and h.get_node_or_null(h.source_path) == self:
			return true
	return false


func has_basket() -> bool:
	return _basket_on


func _set_basket(on: bool) -> void:
	_basket_on = on
	crate.visible = on
	crate.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	(crate.get_node("Body") as StaticBody3D).collision_layer = 1 if on else 0


func _refresh_basket(announce: bool) -> void:
	if not is_inside_tree():
		return
	var on := has_harvester()
	if on == _basket_on:
		return
	_set_basket(on)
	if on and announce and is_visible_in_tree():
		crate.scale = Vector3.ONE * 0.01
		var tw := crate.create_tween()
		tw.tween_property(crate, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Fx.dust(crate.global_position + Vector3(0, 0.3, 0))
		if not GameState.flags.get("tip_basket", false):
			GameState.flags["tip_basket"] = true
			EventBus.banner.emit("Your harvester fills this basket. Take from it or hire a carrier.")
		var main := GameState.world()
		if main != null and main.has_method("rebake_navigation"):
			main.call("rebake_navigation")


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
	var pos := tile_position(i)
	var hidden := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), pos + Vector3(0, -1, 0))
	if _owned[i] == 0:
		for s in 4:
			_mm[s].set_instance_transform(i, hidden)
		return
	var stage := _stages[i]
	if stage == RIPE and _golden[i] == 1:
		stage = GOLDEN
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
		if _timers[i] <= 0.0 or _owned[i] == 0:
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


func _physics_process(delta: float) -> void:
	_tick_pegs(delta)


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
		if _stages[i] != RIPE or _owned[i] == 0:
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
	var rows_out: Array = [
		Tappable.row("Tiles", "%d / %d" % [tiles_owned(), max_tiles()]),
		Tappable.row("Grow time", Tappable.seconds(crop.grow_time_s * GameState.get_stat("grow_time_mult")) + " per tile"),
		Tappable.row("Sells for", GameState.format_money(GameState.price_of(item_id()))),
		Tappable.row("Ripe now", "%d / %d" % [_ripe_count, tiles_owned()]),
	]
	if is_full():
		rows_out.append(Tappable.row("Field", "complete"))
	else:
		rows_out.append(Tappable.bar("Next tile", next_tile_cost() - tile_money_left(), next_tile_cost(), UiKit.item_icon(&"cash")))
		var mats := next_tile_materials()
		for key in mats:
			rows_out.append(Tappable.bar("Also needs " + Tappable.item_name(StringName(key)).to_lower(),
				int(mats[key]) - tile_material_left(StringName(key)), int(mats[key]), UiKit.item_icon(StringName(key))))
		rows_out.append(Tappable.row("Full field pays", GameState.format_money(full_field_reward()) + " once"))
	rows_out.append(Tappable.row("Helpers", Tappable.helpers_for(self)))
	if _basket_on:
		rows_out.append(Tappable.bar("Harvest basket", crate.total(), crate.get_capacity(), crop.item.icon))
	else:
		rows_out.append(Tappable.row("Harvest basket", "comes with a Harvester"))
	return {"title": "%s Field" % crop.item.display_name, "icon": crop.item.icon,
		"description": crop.description + " Stand on a price peg to till another tile.", "rows": rows_out}


func get_source_container(_id: StringName) -> ItemContainer:
	return crate


func get_dest_container(_id: StringName) -> ItemContainer:
	return crate
