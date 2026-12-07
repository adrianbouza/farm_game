class_name StageBuilding
extends Node3D
## v5 (8.3, 8.4): the look of a building that grows in stages. The Farm Stand
## swaps its look for the next one; the Farmhouse adds a part per stage.
## Stages are ordinary unlock pads (UnlockData.stage_group); this node only
## draws them: scaffolding while one is being paid, the pieces dropping in one
## by one when it is done, and a short celebration.
##
## The stand keeps every look open: thin posts and rafters, floors and signs,
## so no roof ever hides a shelf from the camera.

@export var group: StringName = &"stand"

const PIECES := 12
const STAND_NAMES := ["Roadside Stand", "Farm Stall", "Farm Shop", "Country Store"]

var _holder: Node3D
var _scaffold: Node3D
var _bodies: Node3D
var _shown_level: int = -1
var _slow: float = 0.0


func _ready() -> void:
	add_to_group("stage_buildings")
	_holder = Node3D.new()
	_holder.name = "Look"
	add_child(_holder)
	_bodies = Node3D.new()
	_bodies.name = "Bodies"
	add_child(_bodies)
	_scaffold = MeshKit.instance(_scaffold_parts())
	_scaffold.name = "Scaffold"
	_scaffold.visible = false
	add_child(_scaffold)
	if group == &"farmhouse":
		Tappable.attach(self, Vector3(4.6, 1.2, 1.4), _info, Vector3(0, 0, 2.5))
	EventBus.unlocked.connect(_on_unlocked)
	EventBus.appearance_changed.connect(_refresh_cosmetics)
	_show(level(), false)
	_refresh_cosmetics()


func stages() -> Array:
	return GameState.stages_of(group)


func level() -> int:
	return GameState.stage_level(group)


## The name of the look that stands now.
func stage_name() -> String:
	if group == &"stand":
		return STAND_NAMES[clampi(level(), 0, 3)]
	var lv := level()
	if lv > 0:
		return (stages()[lv - 1] as UnlockData).display_name
	return "Farmhouse" if GameState.restoration_done(&"farmhouse") else "Ruined cottage"


## The stage that comes next (null when everything is built).
func next_stage() -> UnlockData:
	for u: UnlockData in stages():
		if not GameState.is_unlocked(u.id):
			return u
	return null


## True while the next stage has been started but not finished: the old
## building stays open with scaffolding around it (no downtime).
func is_building() -> bool:
	var u := next_stage()
	if u == null or not GameState.prerequisites_met(u):
		return false
	var key := String(u.id)
	return int(GameState.partial_payments.get(key, 0)) > 0 or GameState.material_progress.has(key) or int(GameState.partial_hearts.get(key, 0)) > 0


func _process(delta: float) -> void:
	_slow += delta
	if _slow < 0.5:
		return
	_slow = 0.0
	_scaffold.visible = is_building()


func _on_unlocked(id: StringName) -> void:
	var u: UnlockData = GameState.unlocks.get(id)
	if u == null or u.stage_group != group:
		return
	_show(level(), is_inside_tree())
	if not is_inside_tree():
		return
	_scaffold.visible = false
	Fx.confetti(global_position + Vector3(0, 2.0, 0))
	AudioManager.play("fanfare", 1.0, -2.0)
	AudioManager.haptic(40)
	EventBus.banner.emit("%s built!" % u.display_name)
	EventBus.camera_focus.emit(global_position, true)
	if group == &"farmhouse":
		_wave()
		if level() >= 3 and not bool(ProfileManager.notices.get("grand_farmhouse", false)):
			# 8.4: the home screen showcase uses this farmhouse from now on.
			ProfileManager.notices["grand_farmhouse"] = true
			ProfileManager.save_profile()


## The farmer waves from the door.
func _wave() -> void:
	var door := global_position + Vector3(-0.9, 2.6, 2.4)
	Fx.float_text("Home sweet home!", door, Color("fff3b0"))
	var player := GameState.player()
	if player != null and player.has_method("cheer"):
		player.call("cheer")


func _show(lv: int, animate: bool) -> void:
	if lv == _shown_level:
		return
	_shown_level = lv
	for c in _holder.get_children():
		c.queue_free()
	for c in _bodies.get_children():
		c.queue_free()
	var old: Array = []
	var fresh: Array = []
	if group == &"stand":
		fresh = stand_parts(lv)
	else:
		for i in range(1, lv):
			old.append_array(house_parts(i))
		fresh = house_parts(lv)
		_add_bodies(lv)
	if not old.is_empty():
		_holder.add_child(MeshKit.instance(old))
	if fresh.is_empty():
		return
	if not animate:
		_holder.add_child(MeshKit.instance(fresh))
		return
	# Piece by piece, lowest first (the v2 build animation).
	fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["p"] as Vector3).y < (b["p"] as Vector3).y)
	var per := maxi(1, int(ceil(fresh.size() / float(PIECES))))
	var i := 0
	var n := 0
	while i < fresh.size():
		var mi := MeshKit.instance(fresh.slice(i, i + per))
		mi.visible = false
		mi.position.y = 1.4
		_holder.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_interval(0.09 * n)
		tw.tween_callback(func() -> void:
			mi.visible = true
			AudioManager.play("thud", randf_range(0.8, 1.0), -7.0))
		tw.tween_property(mi, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		i += per
		n += 1


# ---------------------------------------------------------------- cosmetic rewards (8.5)
const AWNINGS := [Color("c94f43"), Color("4f7fc9"), Color("4fae3c"), Color("d9a62e")]


## The colour of the store's ridge and pennants (a choice once Country Store is earned).
static func awning_colour() -> Color:
	return AWNINGS[clampi(int(GameState.settings.get("awning", 0)), 0, AWNINGS.size() - 1)]


## Country Store reward: the next awning colour.
func next_awning() -> void:
	GameState.settings["awning"] = (int(GameState.settings.get("awning", 0)) + 1) % AWNINGS.size()
	_shown_level = -1
	_show(level(), false)
	SaveManager.save_game()


## Decorations earned as achievement rewards, and the gold sign of a 100% farm.
func _refresh_cosmetics() -> void:
	var old := get_node_or_null("Cosmetics")
	if old != null:
		old.name = "CosmeticsOld"
		old.queue_free()
	var parts := cosmetic_parts(group)
	if parts.is_empty():
		return
	var node := MeshKit.instance(parts)
	node.name = "Cosmetics"
	add_child(node)


static func cosmetic_parts(g: StringName) -> Array:
	var K := MeshKit
	var p: Array = []
	var has := func(id: String) -> bool: return GameState.flags.has("cosmetic_" + id)
	if g == &"farmhouse":
		if has.call("welcome_mat"):
			p.append(K.box(Vector3(0.9, 0.04, 0.5), Vector3(-0.9, 0.3, 2.75), Color("b5523b")))
			p.append(K.box(Vector3(0.7, 0.045, 0.3), Vector3(-0.9, 0.3, 2.75), Color("e8c9a0")))
		if has.call("weather_vane"):
			p.append(K.cyl(0.03, 0.03, 0.9, Vector3(-1.2, 4.5, 0.0), ModelsV2.STEEL, Vector3.ZERO, 6))
			p.append(K.box(Vector3(0.7, 0.05, 0.05), Vector3(-1.2, 4.85, 0.0), Models.DARK))
			p.append(K.box(Vector3(0.22, 0.2, 0.04), Vector3(-0.92, 4.85, 0.0), Models.DARK, Vector3(0, 0, 45)))
			p.append(K.sph(0.1, Vector3(-1.2, 5.0, 0.0), Models.GOLD))
		if has.call("golden_can"):
			p.append(K.cyl(0.16, 0.2, 0.3, Vector3(2.3, 0.2, 3.1), Models.GOLD, Vector3.ZERO, 10))
			p.append(K.cyl(0.03, 0.05, 0.36, Vector3(2.56, 0.3, 3.1), Models.GOLD_D, Vector3(0, 0, -55), 6))
			p.append(K.box(Vector3(0.04, 0.2, 0.16), Vector3(2.1, 0.27, 3.1), Models.GOLD_D))
	elif g == &"stand" and GameState.flags.has("completion_100"):
		# 100%: the farm sign turns gold.
		p.append(K.box(Vector3(2.4, 0.5, 0.14), Vector3(0, 4.9, -1.7), Models.GOLD))
		p.append(K.box(Vector3(1.6, 0.1, 0.16), Vector3(0, 4.9, -1.7), Color("fff3a0")))
		p.append(K.cyl(0.05, 0.05, 1.0, Vector3(0, 4.3, -1.7), Models.GOLD_D, Vector3.ZERO, 6))
	return p


func _add_bodies(lv: int) -> void:
	var boxes: Array = []
	if lv >= 2:
		boxes.append([Vector3(-3.1, 1.0, -0.4), Vector3(2.0, 2.0, 2.4)])
	if lv >= 3:
		boxes.append([Vector3(0, 1.0, -2.4), Vector3(4.4, 2.0, 1.5)])
	for b: Array in boxes:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[1]
		shape.shape = box
		body.position = b[0]
		body.add_child(shape)
		_bodies.add_child(body)


func _scaffold_parts() -> Array:
	var half := Vector2(11.9, 2.6) if group == &"stand" else Vector2(2.7, 2.3)
	var top := 3.0 if group == &"stand" else 4.4
	var parts: Array = []
	var pole := Color("b8894f")
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, half.y]:
			parts.append(MeshKit.cyl(0.06, 0.06, top, Vector3(x, top * 0.5, z), pole, Vector3.ZERO, 6))
		parts.append(MeshKit.box(Vector3(0.08, 0.08, half.y * 2.0), Vector3(x, top, 0), pole))
		parts.append(MeshKit.box(Vector3(0.08, 0.08, half.y * 2.0), Vector3(x, top * 0.55, 0), pole))
		parts.append(MeshKit.box(Vector3(0.5, 0.05, half.y * 2.0), Vector3(x, top * 0.56, 0), Models.WOOD_L))
	return parts


# ---------------------------------------------------------------- the Farm Stand
## Parts of the stand's look at a stage (0 to 3), in the stand's own space:
## shelf rows along z = -1.7 and +1.7, the aisle with the cash pad between them.
static func stand_parts(lv: int) -> Array:
	var K := MeshKit
	var p: Array = []
	var sign_col := [Models.WOOD_L, Models.CREAM, Color("fff6e3"), Color("2f5d3a")][clampi(lv, 0, 3)] as Color
	# The sign over the north entrance (the side facing the fields).
	var sign_y := [2.3, 2.9, 3.3, 3.9][clampi(lv, 0, 3)] as float
	var sign_w := [2.2, 2.8, 3.4, 5.0][clampi(lv, 0, 3)] as float
	for x: float in [-1.35, 1.35]:
		p.append(K.cyl(0.07, 0.08, sign_y, Vector3(x, sign_y * 0.5, -1.7), Models.WOOD_D, Vector3.ZERO, 8))
	p.append(K.box(Vector3(sign_w, 0.62, 0.1), Vector3(0, sign_y + 0.2, -1.7), sign_col, Vector3(0, 0, -2.0 if lv == 0 else 0.0)))
	p.append(K.box(Vector3(sign_w * 0.72, 0.1, 0.12), Vector3(0, sign_y + 0.28, -1.7), Models.RED if lv < 3 else Models.GOLD))
	p.append(K.box(Vector3(sign_w * 0.5, 0.08, 0.12), Vector3(0, sign_y + 0.08, -1.7), Models.GREEN_D if lv < 3 else Models.CREAM))
	if lv == 0:
		# A roadside table: crates at the ends of the two shelves it has.
		for x: float in [-3.7, 3.7]:
			p.append(K.box(Vector3(0.6, 0.45, 0.5), Vector3(x, 0.23, -0.5), Models.WOOD))
			p.append(K.box(Vector3(0.5, 0.4, 0.45), Vector3(x * 0.98, 0.65, -0.5), Models.WOOD_L, Vector3(0, 14, 0)))
		return p
	# Posts along the backs of the shelf rows, and the rafters they carry.
	var post_h := [0.0, 2.9, 3.2, 3.6][lv] as float
	var xs: Array = [-10.0, -5.4, 5.4, 10.0]
	var post_col := Models.WOOD_D if lv < 3 else Models.BRICK
	var post_r := 0.07 if lv < 3 else 0.16
	for x: float in xs:
		for z: float in [-0.98, 0.98]:
			if lv < 3:
				p.append(K.cyl(post_r, post_r, post_h, Vector3(x, post_h * 0.5, z), post_col, Vector3.ZERO, 8))
			else:
				p.append(K.box(Vector3(post_r * 2.0, post_h, post_r * 2.0), Vector3(x, post_h * 0.5, z), post_col))
				p.append(K.box(Vector3(post_r * 2.6, 0.12, post_r * 2.6), Vector3(x, post_h, z), ModelsV2.BRICK_D))
		p.append(K.box(Vector3(0.1, 0.1, 2.3), Vector3(x, post_h + 0.05, 0), Models.WOOD))
	p.append(K.box(Vector3(20.4, 0.1, 0.1), Vector3(0, post_h + 0.16, 0), Models.WOOD))
	# Stage 2: a striped awning, as pennants along the ridge, and a chalkboard.
	if lv == 1:
		var i := 0
		var x := -9.8
		while x <= 9.8:
			p.append(K.box(Vector3(0.36, 0.5, 0.04), Vector3(x, post_h - 0.14, 0), awning_colour() if i % 2 == 0 else Models.WHITE, Vector3(0, 0, 0)))
			x += 0.72
			i += 1
		p.append(K.box(Vector3(0.7, 0.95, 0.08), Vector3(1.9, 0.55, -2.6), Color("33413a"), Vector3(-14, 0, 0)))
		p.append(K.box(Vector3(0.8, 0.08, 0.1), Vector3(1.9, 1.04, -2.72), Models.WOOD))
		return p
	# Stages 3 and 4: an open frame of rafters (a roof you can see through),
	# low end walls, display crates and a bell over the door.
	var x := -9.4
	while x <= 9.4:
		for side: float in [-1.0, 1.0]:
			p.append(K.box(Vector3(0.08, 0.08, 1.35), Vector3(x, post_h + 0.42, side * 0.6), Models.WOOD_D if lv == 3 else Color("5b4636"), Vector3(side * 28.0, 0, 0)))
		x += 1.88
	p.append(K.box(Vector3(20.6, 0.12, 0.12), Vector3(0, post_h + 0.74, 0), awning_colour()))
	for x2: float in [-11.75, 11.75]:
		var wall := Color("efe2bf") if lv == 2 else Models.BRICK
		p.append(K.box(Vector3(0.18, 0.8, 0.7), Vector3(x2, 0.4, -1.9), wall))
		p.append(K.box(Vector3(0.18, 0.8, 0.7), Vector3(x2, 0.4, 1.9), wall))
		p.append(K.box(Vector3(0.26, 0.08, 0.8), Vector3(x2, 0.84, -1.9), Models.WOOD))
		p.append(K.box(Vector3(0.26, 0.08, 0.8), Vector3(x2, 0.84, 1.9), Models.WOOD))
	for x3: float in [-1.75, 1.75]:
		p.append(K.box(Vector3(0.5, 0.38, 0.5), Vector3(x3, 0.19, -2.55), Models.WOOD))
		p.append(K.sph(0.16, Vector3(x3 - 0.1, 0.5, -2.55), Models.ORANGE))
		p.append(K.sph(0.16, Vector3(x3 + 0.12, 0.5, -2.5), Models.RED))
	p.append(K.cyl(0.06, 0.16, 0.22, Vector3(0, sign_y - 0.3, -1.7), Models.GOLD, Vector3.ZERO, 10))
	p.append(K.sph(0.05, Vector3(0, sign_y - 0.44, -1.7), Models.GOLD_D))
	if lv == 2:
		return p
	# Stage 4: timber braces, section signs over each group of shelves and a car park.
	for xs2: float in xs:
		for z: float in [-0.98, 0.98]:
			p.append(K.box(Vector3(0.08, 0.9, 0.08), Vector3(xs2 + (0.35 if xs2 < 0.0 else -0.35), post_h - 0.4, z), Color("5b4636"), Vector3(0, 0, 38.0 if xs2 < 0.0 else -38.0)))
	for s: Array in STORE_SECTIONS:
		var pos: Vector3 = s[1]
		p.append(K.box(Vector3(1.9, 0.4, 0.06), Vector3(pos.x, post_h - 0.32, pos.z), s[2]))
		p.append(K.box(Vector3(1.3, 0.07, 0.08), Vector3(pos.x, post_h - 0.32, pos.z), Models.CREAM))
		for dx: float in [-0.8, 0.8]:
			p.append(K.box(Vector3(0.03, 0.3, 0.03), Vector3(pos.x + dx, post_h - 0.02, pos.z), Models.DARK))
	# Car park on the road side: painted bays and a sign.
	for i in 4:
		p.append(K.box(Vector3(0.08, 0.02, 2.4), Vector3(-17.6 + i * 1.6, 0.02, 6.4), Models.WHITE))
	p.append(K.cyl(0.05, 0.05, 2.0, Vector3(-18.2, 1.0, 5.0), Models.GREY_D, Vector3.ZERO, 6))
	p.append(K.box(Vector3(0.5, 0.5, 0.06), Vector3(-18.2, 2.1, 5.0), ModelsV2.ROOF_BLUE))
	return p


## Stage 4 sections: name, where its sign hangs (stand space), colour.
const STORE_SECTIONS := [
	["Produce", Vector3(5.4, 0, -0.98), Color("4fae3c")],
	["Bakery", Vector3(0.0, 0, 0.98), Color("d9a62e")],
	["Dairy", Vector3(-7.4, 0, -0.98), Color("4f7fc9")],
	["Preserves", Vector3(7.6, 0, 0.98), Color("c94f43")],
]


# ---------------------------------------------------------------- the Farmhouse
## Parts a stage adds to the restored Farmhouse (1 porch, 2 kitchen, 3 grand),
## in the house's own space (door on the +z side).
static func house_parts(lv: int) -> Array:
	var K := MeshKit
	var p: Array = []
	match lv:
		1:
			p.append(K.box(Vector3(4.4, 0.14, 1.3), Vector3(0, 0.2, 2.45), Models.WOOD_L))
			for x: float in [-2.1, -0.2, 2.1]:
				p.append(K.box(Vector3(0.1, 1.9, 0.1), Vector3(x, 1.2, 3.0), Models.WHITE))
			p.append(K.box(Vector3(4.6, 0.12, 1.5), Vector3(0, 2.2, 2.5), ModelsV2.ROOF_RED, Vector3(8, 0, 0)))
			p.append(K.box(Vector3(2.2, 0.07, 0.07), Vector3(1.0, 0.75, 3.0), Models.WHITE))
			# Rocking chair.
			p.append(K.box(Vector3(0.5, 0.07, 0.45), Vector3(1.2, 0.58, 2.5), Models.WOOD))
			p.append(K.box(Vector3(0.5, 0.6, 0.07), Vector3(1.2, 0.88, 2.3), Models.WOOD, Vector3(-10, 0, 0)))
			for x2: float in [0.98, 1.42]:
				p.append(K.box(Vector3(0.05, 0.05, 0.7), Vector3(x2, 0.31, 2.5), Models.WOOD_D, Vector3(6, 0, 0)))
			# Flower beds either side of the steps.
			for bx: float in [-2.1, 1.4]:
				p.append(K.box(Vector3(1.4, 0.2, 0.5), Vector3(bx, 0.1, 3.5), Models.SOIL))
				for i in 4:
					p.append(K.sph(0.13, Vector3(bx - 0.5 + i * 0.33, 0.32, 3.5), [Models.RED, Models.GOLD, Color("e58ad0"), Models.WHITE][i]))
			# Kitchen garden, fenced, west of the house.
			p.append(K.box(Vector3(1.8, 0.12, 1.6), Vector3(-3.5, 0.06, 2.6), Models.SOIL_B))
			for gx: float in [-4.1, -3.5, -2.9]:
				for gz: float in [2.1, 2.6, 3.1]:
					p.append(K.sph(0.14, Vector3(gx, 0.22, gz), Models.GREEN_L, Vector3(1, 0.8, 1)))
			for fx: float in [-4.45, -2.55]:
				p.append(K.box(Vector3(0.06, 0.45, 1.7), Vector3(fx, 0.28, 2.6), Models.WOOD_D))
		2:
			p.append(K.box(Vector3(2.0, 0.2, 2.4), Vector3(-3.1, 0.1, -0.4), ModelsV2.STONE_D))
			p.append(K.box(Vector3(1.9, 1.9, 2.3), Vector3(-3.1, 1.15, -0.4), ModelsV2.CREAM))
			p.append(K.box(Vector3(2.2, 0.16, 2.6), Vector3(-3.1, 2.18, -0.4), Color("b04439")))
			p.append(K.box(Vector3(0.9, 0.6, 0.1), Vector3(-3.1, 1.35, 0.8), Color("bfe3f5")))
			p.append(K.box(Vector3(1.0, 0.08, 0.14), Vector3(-3.1, 1.0, 0.82), Models.WHITE))
			p.append(K.box(Vector3(0.4, 1.1, 0.4), Vector3(-3.7, 2.8, -1.1), Models.BRICK))
			p.append(K.box(Vector3(0.5, 0.12, 0.5), Vector3(-3.7, 3.4, -1.1), ModelsV2.BRICK_D))
			# Herb patch.
			p.append(K.box(Vector3(1.2, 0.16, 0.7), Vector3(-4.9, 0.08, -0.3), Models.SOIL))
			for i in 4:
				p.append(K.sph(0.12, Vector3(-5.3 + i * 0.27, 0.26, -0.3), Models.GREEN_D if i % 2 == 0 else Models.GREEN_L))
		3:
			# A two-storey wing behind the house, with a balcony over the kitchen.
			p.append(K.box(Vector3(4.4, 4.6, 1.5), Vector3(0, 2.3, -2.4), ModelsV2.CREAM))
			for i in 4:
				var k := i / 4.0
				p.append(K.box(Vector3(4.8, 0.24, 1.9 * (1.0 - k * 0.75)), Vector3(0, 4.72 + i * 0.24, -2.4), ModelsV2.ROOF_RED if i % 2 == 0 else Color("b04439")))
			for wx: float in [-1.3, 0.0, 1.3]:
				p.append(K.box(Vector3(0.6, 0.6, 0.1), Vector3(wx, 4.0, -1.63), Color("ffe58a")))
				p.append(K.box(Vector3(0.7, 0.07, 0.12), Vector3(wx, 3.66, -1.62), Models.WHITE))
			p.append(K.box(Vector3(2.1, 0.1, 2.5), Vector3(-3.1, 2.3, -0.4), Models.WOOD_L))
			for bz: float in [-1.6, 0.8]:
				p.append(K.box(Vector3(2.1, 0.5, 0.06), Vector3(-3.1, 2.6, bz), Models.WHITE))
			p.append(K.box(Vector3(0.06, 0.5, 2.4), Vector3(-4.12, 2.6, -0.4), Models.WHITE))
			# Flag with the farm's colours.
			p.append(K.cyl(0.04, 0.04, 1.8, Vector3(1.8, 6.4, -2.4), Models.GREY_L, Vector3.ZERO, 6))
			p.append(K.box(Vector3(0.9, 0.5, 0.03), Vector3(2.28, 7.0, -2.4), Models.GREEN))
			p.append(K.box(Vector3(0.9, 0.12, 0.04), Vector3(2.28, 7.0, -2.4), Models.GOLD))
	return p


# ---------------------------------------------------------------- the Farmhouse card
func _info() -> Dictionary:
	var lv := level()
	var d := {"title": stage_name(), "description": "Home. It grows as the farm does.", "rows": [], "buttons": []}
	var rows: Array = d["rows"]
	var next := next_stage()
	if next != null:
		rows.append(Tappable.row("Next", next.display_name if GameState.restoration_done(&"farmhouse") else "Restore the Farmhouse first"))
	if lv >= 1:
		(d["buttons"] as Array).append({"text": "Wardrobe", "action": open_wardrobe})
	if lv >= 3:
		for row: Dictionary in trophy_rows():
			rows.append(row)
	return d


## 8.4: change the farmer's outfit at the porch.
func open_wardrobe() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("open_wardrobe"):
		hud.call("open_wardrobe")


## 8.4: the trophy wall of the Grand Farmhouse: the star level of every product sold.
static func trophy_rows() -> Array:
	var rows: Array = []
	var names := ["no star yet", "bronze star", "silver star", "gold star"]
	for id: StringName in GameState.items:
		var it: ItemData = GameState.items[id]
		if not it.sellable:
			continue
		var stars := GameState.star_level(id)
		if stars > 0 or int(GameState.sold_total.get(String(id), 0)) > 0:
			rows.append(Tappable.row(it.display_name, names[clampi(stars, 0, 3)]))
	if rows.is_empty():
		rows.append(Tappable.row("Trophy wall", "Sell products to earn stars"))
	return rows
