class_name SeedStall
extends Node3D
## Play-test 4: one crop's section in the Seed Shed. A counter of seed
## packets against the back wall and a mat in front of it: standing on the mat
## buys packets one by one onto the stack (each one plants one cell).
## Play-test 7: a crop that is not unlocked yet has no counter at all, only its
## unlock pad (seeds_<crop>) where the mat will be; buying it puts the counter
## up with a puff of dust.

@export var crop_id: StringName
## The unlock that opens this section ("" = from the start).
@export var requires: StringName = &""

const MAT_SIZE := Vector2(1.5, 1.2)
## The counter stands this far behind the mat (local -z).
const COUNTER_Z := -1.15

var _area: Area3D
var _mat: Node3D
var _counter: Node3D
var _body: StaticBody3D
var _tap: Tappable
var _price_label: Label3D
var _open: bool = false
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
	var mat_tile := PadTile.make(PadTile.STANDARD, "seed")
	_mat = mat_tile
	add_child(mat_tile)
	border = PadBorder.make(PadTile.STANDARD)
	border.name = "Border"
	border.follow_rate = 60.0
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


func _refresh(animate: bool = false) -> void:
	var was := _open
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
	var col: Color = ModelsV2.SEED_COLOURS.get(String(crop_id), Color.WHITE)
	var p: Array = [K.box(Vector3(1.5, 0.9, 0.7), Vector3(0, 0.45, 0), Models.WOOD),
		K.box(Vector3(1.56, 0.08, 0.76), Vector3(0, 0.94, 0), Models.WOOD_D),
		# Play-test 16: the front painted in the crop's colour (no sign board on posts).
		K.box(Vector3(1.3, 0.5, 0.04), Vector3(0, 0.45, 0.36), col),
		K.box(Vector3(1.36, 0.06, 0.05), Vector3(0, 0.72, 0.37), Models.CREAM),
		K.box(Vector3(1.36, 0.06, 0.05), Vector3(0, 0.18, 0.37), Models.CREAM)]
	# Three open trays of packets.
	for k in 3:
		var x := -0.45 + k * 0.45
		p.append(K.box(Vector3(0.4, 0.08, 0.5), Vector3(x, 1.02, 0.0), Models.WOOD_L))
		for j in 3:
			p.append(K.box(Vector3(0.3, 0.2, 0.03), Vector3(x, 1.12 + j * 0.01, -0.15 + j * 0.13), col if j % 2 == 0 else Models.CREAM, Vector3(-20, 0, 0)))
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
