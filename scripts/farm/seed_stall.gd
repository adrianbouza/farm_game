class_name SeedStall
extends Node3D
## Play-test 4: one crop's section in the Seed Shed. A counter of seed
## packets against the back wall and a mat in front of it: standing on the mat
## buys packets one by one onto the stack (each one plants one cell).
## Play-test 22: the seed is in sacks: three open ones on a low bench, and a
## tied sack is what the farmer carries off (one sows a block).
## Play-test 7: a crop that is not unlocked yet has no counter at all, only its
## unlock pad (seeds_<crop>) where the mat will be; buying it puts the counter
## up with a puff of dust.

@export var crop_id: StringName
## The unlock that opens this section ("" = from the start).
@export var requires: StringName = &""

## Play-test 23: where this counter stands (in the world, facing south) until
## `away_until` is unlocked: the carrot seed is sold at the back of the stand
## while the Warehouse's field is still the neighbour's.
@export var away: Vector3 = Vector3.ZERO
@export var away_until: StringName = &""

const MAT_SIZE := Vector2(1.5, 1.2)
## The mat's tile, as a share of the common tile's side (1.9 m): 1.6 m.
const TILE_SCALE := 0.845
## The counter stands this far behind the mat (local -z).
const COUNTER_Z := -1.15

var _area: Area3D
var _mat: Node3D
var _counter: Node3D
var _body: StaticBody3D
var _tap: Tappable
var _price_label: Label3D
var _open: bool = false
var _home: Transform3D
## Play-test 10: the border lights up (and fills with the farmer's basket) while
## the farmer stands on the mat; red when the farm cannot pay for a packet.
var border: PadBorder
var loader := PadLoader.new()
## Play-test 16: one packet a visit. Standing on the mat fills its tile and
## hands over one packet; then it waits, full, until the farmer steps off
## (the packets came ever faster and filled the basket before they could
## step away: a seed is planted cell by cell, bought one at a time).
var _served: bool = false


func _ready() -> void:
	add_to_group("seed_stalls")
	_home = transform
	_counter = Node3D.new()
	_counter.name = "Counter"
	add_child(_counter)
	var counter := MeshKit.instance(_counter_parts(), "seed_counter_" + String(crop_id))
	counter.position.z = COUNTER_Z
	_counter.add_child(counter)
	var body := StaticBody3D.new()
	_body = body
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.0, 0.7)
	shape.shape = box
	shape.position = Vector3(0, 0.5, COUNTER_Z)
	body.add_child(shape)
	add_child(body)
	# Play-test 16: no sign board on posts and no floating price: the crop and
	# the price are on the mat's tile, like every pad. (The label keeps the
	# text for the tests, hidden.)
	_price_label = UiKit.label3d("", 72)
	_price_label.visible = false
	_counter.add_child(_price_label)
	# Play-test 15: the mat is a tile with its packet on it (play-test 16: the common tile).
	# Play-test 22: a little smaller than the common tile, so that five mats
	# fit in the hut side by side (they lay across each other).
	var mat_tile := PadTile.make(PadTile.STANDARD, "seed")
	_mat = mat_tile
	mat_tile.scale = Vector3(TILE_SCALE, 1.0, TILE_SCALE)
	add_child(mat_tile)
	border = PadBorder.make(PadTile.STANDARD)
	border.name = "Border"
	border.follow_rate = 60.0
	border.scale = Vector3(TILE_SCALE, 1.0, TILE_SCALE)
	add_child(border)
	mat_tile.border = border
	mat_tile.set_icon(UiKit.item_icon(crop_id))
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var ashape := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(MAT_SIZE.x, 2.0, MAT_SIZE.y)
	ashape.shape = abox
	ashape.position.y = 1.0
	_area.add_child(ashape)
	add_child(_area)
	_tap = Tappable.attach(self, Vector3(1.6, 1.8, 2.4), _info)
	_tap.position.z = COUNTER_Z * 0.5
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh(true))
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_price())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_price())
	_refresh()


func seed_id() -> StringName:
	return Field.seed_of(crop_id)


func is_open() -> bool:
	return requires == &"" or GameState.is_unlocked(requires)


## Price of one packet (the Seed Shed's discount upgrade makes it cheaper).
func price() -> int:
	return seed_price(crop_id)


static func seed_price(crop: StringName) -> int:
	var item: ItemData = GameState.items.get(Field.seed_of(crop))
	var base := item.base_price if item != null else 1
	return maxi(1, int(round(base * GameState.get_stat("seed_price_mult"))))


## Carrot seeds are handed out free when the farm cannot pay for them, so a
## farm with an empty wallet and bare fields can always start again.
static func free_when_broke(crop: StringName) -> bool:
	# (Play-test 8: also before the first block is bought, so the money the farm
	# starts with goes on the block.)
	return crop == &"carrot" and (GameState.money < seed_price(crop) or not GameState.is_unlocked(&"block_1"))


## True once the Seed Shed sells this crop's seeds (carrots from the start).
static func crop_open(crop: StringName) -> bool:
	if crop == &"":
		return false
	var u := StringName("seeds_" + String(crop))
	return not GameState.unlocks.has(u) or GameState.is_unlocked(u)


## True while the counter stands away from the Warehouse (see `away`).
func is_away() -> bool:
	return away_until != &"" and GameState.unlocks.has(away_until) and not GameState.is_unlocked(away_until)


func _place() -> void:
	if not is_inside_tree():
		return
	if is_away():
		global_transform = Transform3D(Basis.IDENTITY, away)
	elif not transform.is_equal_approx(_home):
		transform = _home


func _refresh(animate: bool = false) -> void:
	var was := _open
	_place()
	_open = is_open()
	_mat.visible = _open
	_counter.visible = _open
	_body.collision_layer = 1 if _open else 0
	_tap.input_ray_pickable = _open
	_tap.collision_layer = Tappable.LAYER if _open else 0
	_area.monitoring = _open
	_refresh_price()
	if animate and _open and not was and is_inside_tree():
		_counter.scale = Vector3(1.0, 0.05, 1.0)
		create_tween().tween_property(_counter, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Fx.dust(to_global(Vector3(0, 0.3, COUNTER_Z)))


func _refresh_price() -> void:
	if not _open:
		_price_label.text = ""
	elif free_when_broke(crop_id):
		_price_label.text = "Free"
	else:
		_price_label.text = GameState.format_money(price())
	var tile := _mat as PadTile
	if tile != null:
		if _price_label.text == "Free":
			tile.set_caption(tr("Free"), Color("3f7d3a"))
		elif _price_label.text != "":
			tile.set_caption(_price_label.text, UiKit.TEXT_DARK, UiKit.item_icon(&"cash"))
		else:
			tile.set_caption("")


func _physics_process(delta: float) -> void:
	if not _open:
		border.show_state(false, false, 0.0)
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		loader.reset()
		_served = false
		border.show_state(false, false, 0.0)
		return
	if _served:
		border.show_state(true, true, 1.0)
		return
	# Play-test 11: the bar runs round the mat for the packet (see PadLoader);
	# play-test 16: one packet a visit (see _served). It waits (red when it is
	# the money) while no packet can be bought.
	var broke := not free_when_broke(crop_id) and GameState.money < price()
	var room := player.stack.has_space_for(seed_id())
	if broke or not room:
		loader.elapsed = 0.0
		border.show_state(true, true, 0.0, broke and room)
		return
	var n := loader.step(delta, PadLoader.is_still(player))
	border.show_state(true, true, loader.progress())
	if n > 0 and buy_into(player.stack):
		_served = true
		border.show_state(true, true, 1.0)


## Buys one packet into `stack` if it has room and the farm has the money.
func buy_into(stack: ItemContainer) -> bool:
	var id := seed_id()
	if not stack.has_space_for(id):
		return false
	if free_when_broke(crop_id):
		GameState.bump("seeds_free")
	elif not GameState.spend(price()):
		return false
	stack.push(id, to_global(Vector3(0, 1.1, COUNTER_Z)))
	GameState.bump("seeds_bought")
	AudioManager.play("pop", 1.2, -6.0)
	return true


func _counter_parts() -> Array:
	var K := MeshKit
	var M := ModelsV2
	var col: Color = M.SEED_COLOURS.get(String(crop_id), Color.WHITE)
	# A low bench of planks.
	# Play-test 16: the front painted in the crop's colour (no sign board on posts).
	var p: Array = [K.box(Vector3(1.5, 0.34, 0.7), Vector3(0, 0.17, 0), Models.WOOD),
		K.box(Vector3(1.56, 0.06, 0.76), Vector3(0, 0.37, 0), Models.WOOD_D),
		K.box(Vector3(1.3, 0.2, 0.04), Vector3(0, 0.17, 0.36), col),
		K.box(Vector3(1.36, 0.04, 0.05), Vector3(0, 0.29, 0.37), Models.CREAM),
		K.box(Vector3(1.36, 0.04, 0.05), Vector3(0, 0.05, 0.37), Models.CREAM)]
	# Play-test 22: three open sacks of seed on it, their tops rolled down (it
	# was a tall counter with trays of paper packets).
	var seed := Color("e6d6a6").lerp(col, 0.3)
	for k in 3:
		var x := -0.49 + k * 0.49
		var h := 0.58 if k == 1 else 0.5
		var y := 0.4
		p.append(K.cyl(0.2, 0.22, h, Vector3(x, y + h * 0.5, 0), M.BURLAP, Vector3.ZERO, 10))
		p.append(K.sph(0.232, Vector3(x, y + 0.17, 0), M.BURLAP, Vector3(1.0, 0.72, 1.0)))              # the belly
		p.append(K.cyl(0.238, 0.238, 0.08, Vector3(x, y + h, 0), M.BURLAP_L, Vector3.ZERO, 10))       # the rolled top
		p.append(K.sph(0.19, Vector3(x, y + h + 0.03, 0), seed, Vector3(1.0, 0.42, 1.0)))               # the seed, heaped
		p.append(K.box(Vector3(0.24, 0.2, 0.02), Vector3(x, y + 0.24, 0.226), col))                    # its label
		p.append(K.box(Vector3(0.19, 0.15, 0.02), Vector3(x, y + 0.24, 0.234), Models.CREAM))
		p.append_array(M.seed_emblem(String(crop_id), Vector3(x, y + 0.24, 0.246), 1.15))
	# A scoop stuck in the middle sack.
	p.append(K.box(Vector3(0.035, 0.2, 0.035), Vector3(0.07, 1.14, 0.02), Models.WOOD_D, Vector3(0, 0, -24)))
	p.append(K.box(Vector3(0.1, 0.1, 0.08), Vector3(0.02, 1.03, 0.02), Models.GREY_L, Vector3(0, 0, -24)))
	return p


func _info() -> Dictionary:
	var crop: CropData = GameState.crops.get(crop_id)
	var item_name := crop.item.display_name if crop != null else String(crop_id)
	if not _open:
		return {"title": "%s Seeds" % item_name, "icon": UiKit.item_icon(seed_id()),
			"description": "Not for sale yet: buy the %s seeds on the pad in front of this counter." % item_name.to_lower(), "rows": []}
	return {"title": "%s Seeds" % item_name, "icon": UiKit.item_icon(seed_id()),
		"description": "Stand on the mat to buy a bag of seed. One bag sows a whole block of four cells.",
		"rows": [Tappable.row("Bag", GameState.format_money(price())),
			Tappable.row("Harvests per planting", "%d" % Field.harvests_per_planting())]}
