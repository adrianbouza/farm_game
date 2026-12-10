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
	# Play-test 8: the crop's picture and the price are bigger (hard to read).
	var sign := UiKit.sprite3d(UiKit.item_icon(crop_id), 0.85, 3)
	sign.position = Vector3(0, 2.0, COUNTER_Z - 0.2)
	_counter.add_child(sign)
	_price_label = UiKit.label3d("", 72)
	# (play-test 10: in front of the packet display, which hid half of it)
	_price_label.position = Vector3(0, 1.3, COUNTER_Z + 0.5)
	_counter.add_child(_price_label)
	# Inside a building: the roof hides the sign and the price from outside.
	sign.no_depth_test = false
	_price_label.no_depth_test = false
	_mat = MeshKit.instance([MeshKit.box(Vector3(MAT_SIZE.x, 0.04, MAT_SIZE.y), Vector3(0, 0.02, 0), Color("9c7b52")),
		MeshKit.box(Vector3(MAT_SIZE.x - 0.2, 0.045, MAT_SIZE.y - 0.2), Vector3(0, 0.025, 0), ModelsV2.SEED_COLOURS.get(String(crop_id), Color.WHITE))],
		"seed_mat_" + String(crop_id))
	add_child(_mat)
	border = PadBorder.make(MAT_SIZE + Vector2(0.1, 0.1))
	border.name = "Border"
	border.follow_rate = 60.0
	add_child(border)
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
		border.show_state(false, false, 0.0)
		return
	# Play-test 11: one packet at a time, the bar running round the mat for
	# each (see PadLoader). It waits (red when it is the money) while no
	# packet can be bought.
	var broke := not free_when_broke(crop_id) and GameState.money < price()
	var room := player.stack.has_space_for(seed_id())
	if broke or not room:
		loader.elapsed = 0.0
		border.show_state(true, true, 0.0, broke and room)
		return
	var n := loader.step(delta, PadLoader.is_still(player))
	border.show_state(true, true, loader.progress())
	for k in n:
		if not buy_into(player.stack):
			break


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
		K.box(Vector3(1.3, 0.5, 0.04), Vector3(0, 0.45, 0.36), Models.WOOD_D),
		# A sign board on two posts above the counter.
		K.box(Vector3(0.08, 1.0, 0.08), Vector3(-0.6, 1.4, -0.25), Models.WOOD_D),
		K.box(Vector3(0.08, 1.0, 0.08), Vector3(0.6, 1.4, -0.25), Models.WOOD_D),
		K.box(Vector3(1.3, 0.6, 0.06), Vector3(0, 1.62, -0.25), Models.CREAM),
		K.box(Vector3(1.34, 0.08, 0.08), Vector3(0, 1.95, -0.25), col)]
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
		"description": "Stand on the mat to buy packets. Each packet plants one composted cell.",
		"rows": [Tappable.row("Packet", GameState.format_money(price())),
			Tappable.row("Harvests per packet", "%d" % Field.harvests_per_planting())]}
