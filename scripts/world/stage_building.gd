class_name StageBuilding
extends Node3D
## v5 (8.3, 8.4): the look of a building that grows in stages. The Farm Stand
## swaps its look for the next one; the Farmhouse adds a part per stage.
## Stages are ordinary unlock pads (UnlockData.stage_group); this node only
## draws them: scaffolding while one is being paid, the pieces dropping in one
## by one when it is done, and a short celebration.
##
## Play-test 3: from the Farm Shop on, the hall has a real tiled roof. It
## fades away while the farmer is inside, so the shelves are always in view
## when they matter.

@export var group: StringName = &"stand"

const PIECES := 12
const STAND_NAMES := ["Roadside Stand", "Farm Stall", "Farm Shop", "Country Store"]

var _holder: Node3D
var _scaffold: Node3D
var _bodies: Node3D
var _shown_level: int = -1
var _slow: float = 0.0
var _roof: MeshInstance3D
var _roof_hidden: bool = false
var _roof_tween: Tween
var _land: String = ""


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
	EventBus.unlocked.connect(_on_unlocked)
	EventBus.appearance_changed.connect(_refresh_cosmetics)
	# Play-test 23: the stand is as wide as the farm's land.
	if group == &"stand":
		EventBus.pads_changed.connect(_on_land)
	_land = _land_key()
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
	# Play-test 3: before its restoration the Farmhouse is a small lived-in cottage.
	return "Farmhouse" if GameState.restoration_done(&"farmhouse") else "Old Farmhouse"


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
	if _roof != null and is_instance_valid(_roof):
		var inside := farmer_inside()
		if _roof_hidden and not inside:
			# Back on only once the farmer is well outside (no blinking in a doorway).
			var p := GameState.player()
			if p != null and p.is_inside_tree():
				var local := to_local(p.global_position)
				inside = local.x > HALL_W - 1.1 and local.x < HALL_E + 1.1 and local.z > HALL_N - 1.1 and local.z < HALL_S + 1.1
		if inside != _roof_hidden:
			_set_roof_hidden(inside)
	_slow += delta
	if _slow < 0.5:
		return
	_slow = 0.0
	_scaffold.visible = is_building()


## The scaffold of the stage being built next (the node stays, and whoever
## holds it: only its mesh is built again).
func _rebuild_scaffold() -> void:
	(_scaffold as MeshInstance3D).mesh = MeshKit.build(_scaffold_parts(), "")


func _land_key() -> String:
	return "%s %s" % [Land.owns(WEST_LAND), Land.owns(EAST_LAND)]


## A wing's field was bought (or a save loaded): the stand is drawn again.
func _on_land() -> void:
	var key := _land_key()
	if key == _land:
		return
	_land = key
	_rebuild_scaffold()
	var lv := _shown_level
	_shown_level = -1
	_show(lv if lv >= 0 else level(), false)


func _on_unlocked(id: StringName) -> void:
	var u: UnlockData = GameState.unlocks.get(id)
	if u == null or u.stage_group != group:
		return
	_show(level(), is_inside_tree())
	if not is_inside_tree():
		return
	_rebuild_scaffold()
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
	var door := global_position + Vector3(DOOR_X, 2.6, 0.6)
	Fx.float_text("Home sweet home!", door, Color("fff3b0"))
	var player := GameState.player()
	if player != null and player.has_method("cheer"):
		player.call("cheer")


func _show(lv: int, animate: bool) -> void:
	if lv == _shown_level:
		return
	var was := _shown_level
	_shown_level = lv
	BuildLapse.stop(self)
	# Out of the tree at once, so the new look can take the old names ("Roof").
	for c in _holder.get_children():
		_holder.remove_child(c)
		c.queue_free()
	for c in _bodies.get_children():
		_bodies.remove_child(c)
		c.queue_free()
	var old: Array = []
	var fresh: Array = []
	# Play-test 20: what the new look goes up on (the look before it).
	var before: Array = []
	var lapse: Array = []
	_roof = null
	_roof_hidden = false
	if group == &"stand":
		fresh = stand_parts(lv)
		lapse = fresh.duplicate()
		_add_stand_bodies(lv)
		if animate and was >= 0:
			before = stand_parts(was) + (roof_parts(was) if was >= 2 else [])
		if lv >= 2:
			var roof := roof_parts(lv)
			lapse.append_array(roof)
			_roof = MeshKit.instance(roof, "hall_roof_%d_%d" % [lv, int(GameState.settings.get("awning", 0))])
			_roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # see InteriorBuilding
			_roof.name = "Roof"
			_holder.add_child(_roof)
	else:
		for i in range(1, lv):
			old.append_array(house_parts(i))
		fresh = house_parts(lv)
		lapse = fresh
		_add_bodies(lv)
	if not old.is_empty():
		_holder.add_child(MeshKit.instance(old))
	if fresh.is_empty():
		return
	var built := MeshKit.instance(fresh)
	_holder.add_child(built)
	if not animate:
		return
	# Course by course, the lowest first, on the look that stood there
	# (BuildLapse; play-test 20: the old look vanished and the new one dropped
	# in from nothing). The Farmhouse keeps its earlier stages: only the new
	# parts go up.
	var hide: Array = [built]
	if _roof != null:
		hide.append(_roof)
	var roof_node := _roof
	BuildLapse.play(self, lapse, before, hide, func() -> void:
		if roof_node != null and is_instance_valid(roof_node):
			roof_node.visible = not _roof_hidden)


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
		# (Play-test 22: no welcome mat any more: it lay on the path in front of
		# the house, on its own until the Caldo Room's door stood behind it. Home
		# Sweet Home gives hearts; a farm that earned the mat keeps its flag.)
		if has.call("weather_vane"):
			# On a granite post at the garden's edge (the roof fades when you go in).
			var vp := Vector3(-4.9, 0, 3.7)
			p.append(K.box(Vector3(0.3, 1.6, 0.3), vp + Vector3(0, 0.8, 0), ModelsV2.HORREO_GRANITE))
			p.append(K.cyl(0.03, 0.03, 0.9, vp + Vector3(0, 2.05, 0), ModelsV2.STEEL, Vector3.ZERO, 6))
			p.append(K.box(Vector3(0.7, 0.05, 0.05), vp + Vector3(0, 2.4, 0), Models.DARK))
			p.append(K.box(Vector3(0.22, 0.2, 0.04), vp + Vector3(0.28, 2.4, 0), Models.DARK, Vector3(0, 0, 45)))
			p.append(K.sph(0.1, vp + Vector3(0, 2.55, 0), Models.GOLD))
		if has.call("golden_can"):
			p.append(K.cyl(0.16, 0.2, 0.3, Vector3(-1.75, 0.2, 1.0), Models.GOLD, Vector3.ZERO, 10))
			p.append(K.cyl(0.03, 0.05, 0.36, Vector3(-1.49, 0.3, 1.0), Models.GOLD_D, Vector3(0, 0, -55), 6))
			p.append(K.box(Vector3(0.04, 0.2, 0.16), Vector3(-1.95, 0.27, 1.0), Models.GOLD_D))
	elif g == &"stand" and GameState.flags.has("completion_100"):
		# 100%: the farm sign turns gold.
		p.append(K.box(Vector3(2.4, 0.5, 0.14), Vector3(0, 4.5, HALL_S), Models.GOLD))
		p.append(K.box(Vector3(1.6, 0.1, 0.16), Vector3(0, 4.5, HALL_S), Color("fff3a0")))
		p.append(K.cyl(0.05, 0.05, 0.7, Vector3(0, 3.95, HALL_S), Models.GOLD_D, Vector3.ZERO, 6))
	return p


func _add_bodies(lv: int) -> void:
	# Play-test 5: the garden's own solid things (the house has its own walls).
	var boxes: Array = []
	if lv >= 1:
		boxes.append([Vector3(-3.3, 1.0, 2.3), Vector3(2.9, 2.0, 1.95)])       # kitchen garden
		boxes.append([Vector3(2.05, 1.0, 2.25), Vector3(0.7, 2.0, 1.6)])       # table and stools
	if lv >= 2:
		boxes.append([Vector3(-3.3, 1.0, 3.85), Vector3(2.3, 2.0, 1.1)])       # herb patch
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
	if group == &"farmhouse":
		return house_scaffold_parts()
	var half := Vector2(HALL_X + 0.3, (HALL_S - HALL_N) * 0.5 + 0.3)
	var top := 3.0
	var parts: Array = []
	var pole := Color("b8894f")
	# (round the stage being built: play-test 23)
	var next := level() + 1
	for x: float in [hall_w(next) - 0.3, hall_e(next) + 0.3]:
		for z: float in [-half.y, half.y]:
			parts.append(MeshKit.cyl(0.06, 0.06, top, Vector3(x, top * 0.5, z), pole, Vector3.ZERO, 6))
		parts.append(MeshKit.box(Vector3(0.08, 0.08, half.y * 2.0), Vector3(x, top, 0), pole))
		parts.append(MeshKit.box(Vector3(0.08, 0.08, half.y * 2.0), Vector3(x, top * 0.55, 0), pole))
		parts.append(MeshKit.box(Vector3(0.5, 0.05, half.y * 2.0), Vector3(x, top * 0.56, 0), Models.WOOD_L))
	return parts


## Play-test 22: the Farmhouse's scaffolding stands against the house: two
## decks on the east wall, south of the front door, between the wall and the
## kitchen garden, with a ladder at its far end. (Its two frames stood out in
## the yard and across the farm's wall, on the road: they were placed for the
## L-shaped house of play-test 6 and never turned with the square one.)
## Along the wall (x) and out from it (z), in this node's space.
const SCAFFOLD_X := Vector2(-3.6, -1.75)
const SCAFFOLD_Z := Vector2(0.7, 1.2)
const SCAFFOLD_TOP := 3.2

static func house_scaffold_parts() -> Array:
	var K := MeshKit
	var pole := Color("b8894f")
	var p: Array = []
	var x0 := SCAFFOLD_X.x
	var x1 := SCAFFOLD_X.y
	var z0 := SCAFFOLD_Z.x
	var z1 := SCAFFOLD_Z.y
	var mid := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var length := x1 - x0
	var decks := [1.15, 2.3]
	for x: float in [x0, mid.x, x1]:
		for z: float in [z0, z1]:
			p.append(K.box(Vector3(0.08, SCAFFOLD_TOP, 0.08), Vector3(x, SCAFFOLD_TOP * 0.5, z), pole))
		for y: float in decks:
			p.append(K.box(Vector3(0.06, 0.06, z1 - z0 + 0.2), Vector3(x, y - 0.07, mid.z), pole))
	for y: float in decks:
		p.append(K.box(Vector3(length + 0.3, 0.05, z1 - z0 + 0.12), Vector3(mid.x, y, mid.z), Models.WOOD_L))
		# The rail along the outside of each deck, and one along the wall.
		p.append(K.box(Vector3(length + 0.1, 0.06, 0.06), Vector3(mid.x, y + 0.8, z1), pole))
	p.append(K.box(Vector3(length + 0.1, 0.06, 0.06), Vector3(mid.x, 0.45, z1), pole))
	# A brace across each bay of the outer face.
	var bay := length * 0.5
	for i in 2:
		var bx := x0 + bay * (i + 0.5)
		var lean := rad_to_deg(atan2(decks[0], bay)) * (1.0 if i == 0 else -1.0)
		p.append(K.box(Vector3(sqrt(bay * bay + decks[0] * decks[0]), 0.05, 0.04), Vector3(bx, decks[0] * 0.5, z1 + 0.05), pole, Vector3(0, 0, lean)))
	# The ladder at the south end, up to the top deck.
	var foot := 0.5
	var up: float = decks[1] + 0.25
	var rail := sqrt(up * up + foot * foot)
	var tilt := -rad_to_deg(atan2(foot, up))
	for z: float in [mid.z - 0.19, mid.z + 0.19]:
		p.append(K.box(Vector3(0.05, rail, 0.05), Vector3(x0 - 0.1 - foot * 0.5, up * 0.5, z), Models.WOOD_D, Vector3(0, 0, tilt)))
	for i in 7:
		var k := (i + 0.7) / 7.4
		p.append(K.box(Vector3(0.04, 0.04, 0.38), Vector3(x0 - 0.1 - foot * (1.0 - k), up * k, mid.z), Models.WOOD_D))
	# A bucket of mortar and a few stones on the top deck.
	p.append(K.cyl(0.13, 0.1, 0.2, Vector3(x1 - 0.4, decks[1] + 0.13, mid.z), Models.GREY_D, Vector3.ZERO, 10))
	for i in 3:
		p.append(K.box(Vector3(0.3, 0.16, 0.24), Vector3(x0 + 0.55 + (i % 2) * 0.32, decks[1] + 0.11 + (i / 2) * 0.16, mid.z), ModelsV2.GRANITE[i % 4]))
	return p


# ---------------------------------------------------------------- the Farm Stand
## Play-test 2: the stand grows into a market hall; play-test 3 made it bigger
## (stand space: x -12.4 to 12.4, z -6.1 to 6.0) so the displays have room
## around them. Three rows of six face the south door. The walls on the camera
## side (south and east) stay low; from the Farm Shop on a roof sits on posts
## above them and fades away while the farmer is inside.
## Play-test 6: the seed corner moved out to its own Seed Hut, so the hall is
## back to its play-test 3 size (HALL_W to HALL_E).
const HALL_X := 12.4
const HALL_W := -12.4
const HALL_E := 12.4
const HALL_N := -6.1
const HALL_S := 6.0
## Door openings: [side, from, to] along the wall (x for north/south, z for west/east).
## The three north doors face the farmland's three gaps; the west door faces the Farmhouse.
const DOORS := [["s", -2.0, 2.0], ["n", -9.3, -6.9], ["n", -1.2, 1.2], ["n", 6.9, 9.3],
	["w", 0.4, 2.2], ["e", 0.4, 2.2]]
const WALL_T := 0.22
## Play-test 6: the glass roof's panes and their glint.
const GLASS_PANE := Color("b6dbe9")
const GLINT := Color("eef8fc")


## Play-test 23: the stand stands on the farm's own land ("perhaps you need
## to make the store space small and then reposition the elements as it grows
## bigger"). On the home plot alone it is 15.7 m wide; the field on each side
## (WEST_LAND, EAST_LAND) gives it that wing, and the roofed hall (the Farm
## Shop and the Country Store) is built on both.
const SMALL_X := 7.85
const WEST_LAND := &"curro"
const EAST_LAND := &"cortina"


## The hall's west and east walls at a stage (as built now).
static func hall_w(lv: int) -> float:
	return HALL_W if lv >= 2 or Land.owns(WEST_LAND) else -SMALL_X


static func hall_e(lv: int) -> float:
	return HALL_E if lv >= 2 or Land.owns(EAST_LAND) else SMALL_X


## The wall segments around the hall with the doors left open:
## [centre (x, z), length, along x?, high?, side] (north and west walls are high).
## At `lv` (0 and 1: the open stand and the Farm Stall, as wide as the farm's
## land lets them be; the roofed hall is always whole).
static func wall_segments(lv: int = 3) -> Array:
	var out: Array = []
	var w := hall_w(lv)
	var e := hall_e(lv)
	var sides := {"n": [HALL_N, w, e, true], "s": [HALL_S, w, e, true],
		"w": [w, HALL_N, HALL_S, false], "e": [e, HALL_N, HALL_S, false]}
	for side: String in sides:
		var d: Array = sides[side]
		var cuts: Array = []
		for door: Array in DOORS:
			# (a wing not built yet has no door: nor has the side wall that
			# stands in its place, along the neighbour's fence)
			if door[0] == "w" and w > HALL_W or door[0] == "e" and e < HALL_E:
				continue
			if d[3] and (float(door[1]) < w or float(door[2]) > e):
				continue
			if door[0] == side:
				cuts.append([door[1], door[2]])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var start: float = d[1]
		for c: Array in cuts + [[d[2], d[2]]]:
			var length: float = float(c[0]) - start
			if length > 0.05:
				var mid := start + length * 0.5
				var centre := Vector2(mid, d[0]) if d[3] else Vector2(d[0], mid)
				out.append([centre, length, d[3], side == "n" or side == "w", side])
			start = c[1]
	return out


static func _wall_box(seg: Array, h: float, y0: float, col: Color, grow: float = 0.0) -> Dictionary:
	var c: Vector2 = seg[0]
	var size := Vector3(float(seg[1]) + grow, h, WALL_T + grow) if seg[2] else Vector3(WALL_T + grow, h, float(seg[1]) + grow)
	return MeshKit.box(size, Vector3(c.x, y0 + h * 0.5, c.y), col)


## Parts of the stand's look at a stage (0 to 3), in the stand's own space.
static func stand_parts(lv: int) -> Array:
	var K := MeshKit
	var p: Array = []
	lv = clampi(lv, 0, 3)
	var sign_col := [Models.WOOD_L, Models.CREAM, Color("fff6e3"), Color("2f5d3a")][lv] as Color
	# The sign over the south door, where customers come in.
	var sign_y := [2.3, 2.6, 2.9, 3.3][lv] as float
	var sign_w := [2.2, 3.0, 3.6, 4.6][lv] as float
	# Under a roof the sign stands on two posts just in front of the eaves.
	var door_z := HALL_S + (0.75 if lv >= 2 else 0.0)
	for x: float in [-2.1, 2.1]:
		p.append(K.cyl(0.08, 0.09, sign_y, Vector3(x, sign_y * 0.5, door_z), Models.WOOD_D if lv < 3 else ModelsV2.BRICK_D, Vector3.ZERO, 8))
	p.append(K.box(Vector3(sign_w, 0.62, 0.1), Vector3(0, sign_y + 0.2, door_z), sign_col, Vector3(0, 0, -2.0 if lv == 0 else 0.0)))
	p.append(K.box(Vector3(sign_w * 0.72, 0.1, 0.12), Vector3(0, sign_y + 0.28, door_z), Models.RED if lv < 3 else Models.GOLD))
	p.append(K.box(Vector3(sign_w * 0.5, 0.08, 0.12), Vector3(0, sign_y + 0.08, door_z), Models.GREEN_D if lv < 3 else Models.CREAM))
	p.append(K.box(Vector3(4.4, 0.12, 0.14), Vector3(0, sign_y - 0.15, door_z), Models.WOOD))
	# (play-test 23: as wide as the farm's land, see hall_w)
	var west := hall_w(lv)
	var east := hall_e(lv)
	if lv == 0:
		# A roadside table: crates by the ends of the first row.
		for x: float in [west + 0.8, east - 0.8]:
			p.append(K.box(Vector3(0.6, 0.45, 0.5), Vector3(x, 0.23, 0.0), Models.WOOD))
			p.append(K.box(Vector3(0.5, 0.4, 0.45), Vector3(x * 0.98, 0.65, 0.0), Models.WOOD_L, Vector3(0, 14, 0)))
		return p
	# A floor, so the hall reads as inside.
	var floor_col := [Models.WOOD_L, Color("d9b98a"), Color("e9dcc0"), Color("e9dcc0")][lv] as Color
	p.append(K.box(Vector3(east - west, 0.03, HALL_S - HALL_N), Vector3((east + west) * 0.5, 0.015, (HALL_S + HALL_N) * 0.5), floor_col))
	if lv == 3:
		# Chequered tiles along the aisles.
		var tz := HALL_N + 0.6
		var row := 0
		while tz < HALL_S - 0.3:
			var tx := HALL_W + 0.6 + (0.6 if row % 2 == 1 else 0.0)
			while tx < HALL_E - 0.3:
				p.append(K.box(Vector3(0.58, 0.01, 0.58), Vector3(tx, 0.034, tz), Color("cdb894")))
				tx += 1.2
			tz += 0.6
			row += 1
	var segs := wall_segments(lv)
	if lv == 1:
		# Farm Stall: a low rail fence all round with posts, lanterns at the corners.
		for seg: Array in segs:
			p.append(_wall_box(seg, 0.1, 0.45, Models.WOOD))
			p.append(_wall_box(seg, 0.1, 0.85, Models.WOOD_L))
			var c: Vector2 = seg[0]
			var half := float(seg[1]) * 0.5
			var n := maxi(1, int(round(float(seg[1]) / 1.8)))
			for i in n + 1:
				var t := -half + float(seg[1]) * i / n
				var at := Vector3(c.x + t, 0.5, c.y) if seg[2] else Vector3(c.x, 0.5, c.y + t)
				p.append(K.box(Vector3(0.14, 1.0, 0.14), at, Models.WOOD_D))
		for cx: float in [west, east]:
			for cz: float in [HALL_N, HALL_S]:
				p.append(K.box(Vector3(0.2, 1.8, 0.2), Vector3(cx, 0.9, cz), Models.WOOD_D))
				p.append(K.box(Vector3(0.26, 0.3, 0.26), Vector3(cx, 1.95, cz), Color("ffe58a")))
				p.append(K.box(Vector3(0.32, 0.06, 0.32), Vector3(cx, 2.13, cz), Models.WOOD_D))
		# A chalkboard by the door.
		p.append(K.box(Vector3(0.7, 0.95, 0.08), Vector3(3.0, 0.55, HALL_S + 0.5), Color("33413a"), Vector3(-14, 0, 0)))
		p.append(K.box(Vector3(0.8, 0.08, 0.1), Vector3(3.0, 1.04, HALL_S + 0.38), Models.WOOD))
		return p
	# Farm Shop and Country Store: real walls. High on the far sides (north,
	# west) with windows, low on the near sides so the camera sees in.
	# Play-test 5: Galician looks. The Farm Shop is whitewashed with chestnut
	# trim, the Country Store is granite.
	var wall := Color("f2ede1") if lv == 2 else ModelsV2.GRANITE_L
	var trim := Models.WOOD_D if lv == 2 else ModelsV2.GRANITE_JOINT
	var high := 2.6 if lv == 2 else 3.0
	var low := 1.0 if lv == 2 else 1.1
	for seg: Array in segs:
		var h := high if seg[3] else low
		p.append(_wall_box(seg, h, 0.0, wall))
		p.append(_wall_box(seg, 0.12, h, trim, 0.1))
		p.append(_wall_box(seg, 0.16, 0.0, trim, 0.04))
		var c: Vector2 = seg[0]
		var length := float(seg[1])
		if seg[3]:
			# Windows every 3 m on the high walls, facing into the hall.
			var n := int(length / 3.0)
			for i in n:
				var t := -length * 0.5 + length * (i + 0.5) / n
				var inward := 1.0 if (seg[2] and c.y < 0.0) or (not seg[2] and c.x < 0.0) else -1.0
				var off := (WALL_T * 0.5 + 0.02) * inward
				var at := Vector3(c.x + t, high * 0.55, c.y + off) if seg[2] else Vector3(c.x + off, high * 0.55, c.y + t)
				var size := Vector3(1.1, 0.9, 0.04) if seg[2] else Vector3(0.04, 0.9, 1.1)
				var frame := size + (Vector3(0.16, 0.16, 0.0) if seg[2] else Vector3(0.0, 0.16, 0.16))
				p.append(K.box(frame, at, Models.WHITE))
				p.append(K.box(size, at + Vector3(0, 0, 0.01 * inward) if seg[2] else at + Vector3(0.01 * inward, 0, 0), Color("bfe3f5")))
				if lv == 2:
					# A little striped awning over each window.
					var aw := at + Vector3(0, 0.62, 0.22 * inward) if seg[2] else at + Vector3(0.22 * inward, 0.62, 0)
					p.append(K.box(Vector3(1.3, 0.08, 0.5) if seg[2] else Vector3(0.5, 0.08, 1.3), aw, awning_colour()))
		else:
			# Flower boxes along the low walls.
			var n2 := int(length / 2.4)
			for i in n2:
				var t2 := -length * 0.5 + length * (i + 0.5) / n2
				var at2 := Vector3(c.x + t2, low + 0.12, c.y) if seg[2] else Vector3(c.x, low + 0.12, c.y + t2)
				# (Deeper than the wall's coping under it: as deep, the two flickered.)
				p.append(K.box(Vector3(0.9, 0.2, 0.36) if seg[2] else Vector3(0.36, 0.2, 0.9), at2, Models.WOOD))
				for k in 3:
					var f := (k - 1) * 0.28
					p.append(K.sph(0.1, at2 + (Vector3(f, 0.14, 0) if seg[2] else Vector3(0, 0.14, f)), [Models.RED, Models.GOLD, Color("e58ad0")][k] as Color))
	# Pillars at the corners and by the doors.
	for cx: float in [HALL_W, HALL_E]:
		for cz: float in [HALL_N, HALL_S]:
			var ph := high if (cz == HALL_N or cx == HALL_W) else low + 0.3
			p.append(K.box(Vector3(0.4, ph + 0.1, 0.4), Vector3(cx, (ph + 0.1) * 0.5, cz), trim))
	# Posts carry the roof over the low walls, with a beam along the eaves.
	var post_col := Models.WOOD_D
	for px: float in [HALL_W, -7.5, -2.15, 2.15, 7.5, HALL_E]:
		p.append(K.box(Vector3(0.2, high, 0.2), Vector3(px, high * 0.5, HALL_S), post_col))
	for i in 3:
		var pz := HALL_N + (HALL_S - HALL_N) * (i + 1) / 4.0
		p.append(K.box(Vector3(0.2, high, 0.2), Vector3(HALL_E, high * 0.5, pz), post_col))
	p.append(K.box(Vector3(HALL_E - HALL_W + 0.2, 0.2, 0.24), Vector3((HALL_W + HALL_E) * 0.5, high - 0.1, HALL_S), post_col))
	p.append(K.box(Vector3(0.24, 0.2, HALL_S - HALL_N + 0.2), Vector3(HALL_E, high - 0.1, (HALL_S + HALL_N) * 0.5), post_col))
	if lv == 2:
		return p
	# Country Store: a bell by the door. (Until December 2026 four coloured
	# section boards hung under the roof on two rods each. With the roof faded
	# away they read as red, green, blue and yellow bars lying on the floor
	# between the shelves, and nobody could tell what they were.)
	p.append(K.cyl(0.06, 0.16, 0.22, Vector3(2.3, sign_y - 0.1, HALL_S), Models.GOLD, Vector3.ZERO, 10))
	p.append(K.sph(0.05, Vector3(2.3, sign_y - 0.24, HALL_S), Models.GOLD_D))
	return p


## Play-test 3: the hall's roof. A gable roof along the hall with its eaves on
## the walls (high at the back, on posts at the front).
## Play-test 6: a glass roof, like an old covered market: panes of glass in a
## frame of white-painted wood (Farm Shop) or green iron (Country Store, its
## ridge in the awning colour), with a lighter glint on some panes.
static func roof_parts(lv: int) -> Array:
	var K := MeshKit
	var high := 2.6 if lv == 2 else 3.0
	var rise := 2.0 if lv == 2 else 2.3
	var mid := (HALL_S + HALL_N) * 0.5
	var half := (HALL_S - HALL_N) * 0.5
	var frame := Color("f4f1e8") if lv == 2 else Color("3e5b4a")
	var ridge := frame if lv == 2 else awning_colour().darkened(0.15)
	var cx := (HALL_W + HALL_E) * 0.5
	var length := HALL_E - HALL_W + 0.7
	var h2 := half + 0.35
	var rise2 := rise * h2 / half
	var p: Array = ModelsV2.gable_roof(length, h2, high - 0.08, rise2, Vector3(cx, 0, mid), GLASS_PANE, frame, false, 2, frame)
	# The ridge cap in its own colour (the Country Store's awning colour).
	var ang := atan2(rise2, h2)
	var top := high - 0.08 + rise2
	p.append(K.box(Vector3(length + 0.14, 0.22, 0.22), Vector3(cx, top + 0.14 / cos(ang), mid), ridge, Vector3(45, 0, 0)))
	# Glazing bars down each slope every 1.1 m, and a glint on every third pane.
	var slope := sqrt(h2 * h2 + rise2 * rise2) + 0.1
	for side: float in [-1.0, 1.0]:
		var down := Vector2(cos(ang) * side, -sin(ang))
		var nrm := Vector2(sin(ang) * side, cos(ang))
		var rot := Vector3(side * rad_to_deg(ang), 0, 0)
		var c := Vector2(0.0, top) + down * (slope * 0.5 - 0.05) + nrm * 0.16
		var n := int(length / 1.1)
		for i in n + 1:
			var x := cx - length * 0.5 + length * i / n
			p.append(K.box(Vector3(0.06, 0.05, slope), Vector3(x, c.y, mid + c.x), frame, rot))
			if i < n and (i + int(side > 0.0)) % 3 == 0:
				var g := Vector2(0.0, top) + down * (slope * 0.36) + nrm * 0.15
				p.append(K.box(Vector3(0.32, 0.02, slope * 0.3), Vector3(x + length / n * 0.35, g.y, mid + g.x), GLINT, rot))
		# A gutter along the eaves.
		var e := Vector2(0.0, top) + down * (slope - 0.05) + nrm * 0.05
		p.append(K.box(Vector3(length + 0.1, 0.12, 0.16), Vector3(cx, e.y, mid + e.x), frame.darkened(0.15)))
	var gable := Color("f2ede1") if lv == 2 else ModelsV2.GRANITE_L
	for x: float in [HALL_W, HALL_E]:
		var out := -1.0 if x == HALL_W else 1.0
		p.append(ModelsV2.prism(WALL_T, half * 2.0, rise, Vector3(x, high, mid), gable))
		# A round vent in each gable end.
		p.append(K.cyl(0.32, 0.32, 0.06, Vector3(x + out * 0.13, high + rise * 0.4, mid), Models.WHITE, Vector3(0, 0, 90), 12))
		p.append(K.cyl(0.24, 0.24, 0.07, Vector3(x + out * 0.14, high + rise * 0.4, mid), Models.DARK, Vector3(0, 0, 90), 12))
	return p


## True while the farmer is inside the hall (the roof is faded out then).
func farmer_inside() -> bool:
	var p := GameState.player()
	if p == null or not p.is_inside_tree():
		return false
	var local := to_local(p.global_position)
	return local.x > HALL_W - 0.3 and local.x < HALL_E + 0.3 and local.z > HALL_N - 0.3 and local.z < HALL_S + 0.3


func roof_hidden() -> bool:
	return _roof_hidden


func _set_roof_hidden(on: bool) -> void:
	_roof_hidden = on
	if _roof_tween != null and _roof_tween.is_valid():
		_roof_tween.kill()
	if not is_inside_tree():
		_roof.visible = not on
		return
	# Play-test 12: on and off at once. The roof's toon shader is opaque, so
	# the old 0.25 s "fade" on `transparency` showed nothing and then popped,
	# and it put the roof in the transparent pass (no depth writes) meanwhile.
	_roof.transparency = 0.0
	_roof.visible = not on


## The hall's walls block the way (doors are open), from the Farm Stall on.
func _add_stand_bodies(lv: int) -> void:
	if lv < 1:
		return
	for seg: Array in wall_segments(lv):
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var c: Vector2 = seg[0]
		box.size = Vector3(float(seg[1]), 2.0, WALL_T + 0.08) if seg[2] else Vector3(WALL_T + 0.08, 2.0, float(seg[1]))
		shape.shape = box
		body.position = Vector3(c.x, 1.0, c.y)
		body.add_child(shape)
		_bodies.add_child(body)


# ---------------------------------------------------------------- the Farmhouse
## Play-test 5: the house itself is a walk-in building (InteriorBuilding,
## style "farmhouse") that changes its own roof and upper floor. A stage adds
## its part of the garden in front of the house: this node stands on the
## house's wall, +z out into the garden; the door is at DOOR_X.
## Play-test 7: the house is a square and its front door is the Caldo Room's
## east door, onto the yard. The porch is a strip along the east wall: +x runs
## north along the wall (to 2.8 m, short of the Bakehouse's east door), -x
## south (to -5.2 m, the farm's wall); the yard opens out past z 3.4.
const DOOR_X := 0.0

static func house_parts(lv: int) -> Array:
	var K := MeshKit
	var M := ModelsV2
	var p: Array = []
	match lv:
		1:
			# A granite terrace in front of the door under a vine pergola (a
			# parra); a rocking chair and a stone table north of it, a flower
			# bed along the wall and a kitchen garden south of it.
			for i in 5:
				for j in 3:
					p.append(K.box(Vector3(0.46, 0.05, 0.46), Vector3(-1.0 + i * 0.5 + (0.12 if j == 1 else 0.0), 0.025, 0.4 + j * 0.5), M.GRANITE[(i + j) % 4]))
			for x: float in [-1.45, 1.45]:
				p.append(K.box(Vector3(0.2, 2.0, 0.2), Vector3(x, 1.0, 1.85), M.HORREO_GRANITE))
				p.append(K.box(Vector3(0.1, 0.1, 1.9), Vector3(x, 2.04, 0.95), Models.WOOD_D))
			p.append(K.box(Vector3(3.2, 0.1, 0.12), Vector3(0, 2.04, 1.85), Models.WOOD_D))
			for i in 9:
				p.append(K.box(Vector3(3.0, 0.04, 0.05), Vector3(0, 2.11, 0.25 + i * 0.2), Models.WOOD))
			# (Play-test 22: "remove this green area at the entrance": the vine
			# that covered the pergola, its grapes and its two stems, is gone.
			# The pergola is bare slats.)
			# The rocking chair against the wall, north of the door.
			var rc := Vector3(2.05, 0, 0.75)
			for rx: float in [-0.24, 0.24]:
				p.append(K.box(Vector3(0.05, 0.05, 0.8), rc + Vector3(rx, 0.05, 0), Models.WOOD_D, Vector3(6, 0, 0)))
				p.append(K.box(Vector3(0.05, 0.4, 0.05), rc + Vector3(rx, 0.26, 0.2), Models.WOOD_D))
				p.append(K.box(Vector3(0.05, 0.4, 0.05), rc + Vector3(rx, 0.26, -0.2), Models.WOOD_D))
			p.append(K.box(Vector3(0.54, 0.06, 0.5), rc + Vector3(0, 0.46, 0), Models.WOOD))
			p.append(K.box(Vector3(0.54, 0.7, 0.06), rc + Vector3(0, 0.8, -0.26), Models.WOOD, Vector3(-10, 0, 0)))
			p.append(K.box(Vector3(0.44, 0.05, 0.4), rc + Vector3(0, 0.51, 0.02), Color("c94f43")))
			# Stone table and two wooden stools beyond it.
			var tb := Vector3(2.05, 0, 2.25)
			p.append(K.box(Vector3(0.36, 0.62, 0.36), tb + Vector3(0, 0.31, 0), M.HORREO_GRANITE_D))
			p.append(K.box(Vector3(0.6, 0.08, 0.8), tb + Vector3(0, 0.66, 0), M.GRANITE_L))
			p.append(K.cyl(0.07, 0.09, 0.2, tb + Vector3(0.05, 0.79, -0.13), M.LAMP, Vector3.ZERO, 8))
			for sz: float in [-0.6, 0.6]:
				p.append(K.cyl(0.16, 0.16, 0.42, tb + Vector3(0, 0.21, sz), Models.WOOD, Vector3.ZERO, 8))
			# A flower bed along the wall, south of the door, with a granite border.
			var bx := -3.3
			var bw := 3.4
			p.append(K.box(Vector3(bw + 0.1, 0.1, 0.55), Vector3(bx, 0.05, 0.36), M.HORREO_GRANITE))
			p.append(K.box(Vector3(bw, 0.18, 0.45), Vector3(bx, 0.09, 0.36), Models.SOIL))
			var n := int(bw / 0.3)
			for i in n:
				var fx := bx - bw * 0.5 + 0.15 + i * (bw - 0.3) / maxf(n - 1, 1)
				p.append(K.sph(0.13, Vector3(fx, 0.25, 0.36), M.LEAF, Vector3(1, 0.8, 1)))
				p.append(K.sph(0.09, Vector3(fx, 0.38, 0.39), M.FLOWERS[i % M.FLOWERS.size()]))
			# The kitchen garden inside a low dry-stone wall.
			var kg := Vector3(-3.3, 0, 2.3)
			p.append(K.box(Vector3(2.6, 0.12, 1.7), kg + Vector3(0, 0.06, 0), Models.SOIL_B))
			for gx: float in [-0.9, -0.3, 0.3, 0.9]:
				for gz: float in [-0.5, 0.0, 0.5]:
					p.append(K.sph(0.14, kg + Vector3(gx, 0.22, gz), Models.GREEN_L if int(gx * 10) % 2 == 0 else Models.GREEN, Vector3(1, 0.8, 1)))
			for fx: float in [-1.4, 1.4]:
				p.append(K.box(Vector3(0.22, 0.34, 1.9), kg + Vector3(fx, 0.17, 0), M.GRANITE[1 if fx < 0.0 else 2]))
			p.append(K.box(Vector3(1.0, 0.34, 0.22), kg + Vector3(-0.8, 0.17, -0.95), M.GRANITE[0]))
			p.append(K.box(Vector3(0.9, 0.34, 0.22), kg + Vector3(0.85, 0.17, -0.95), M.GRANITE[3]))
		2:
			# The pantry stage: a herb patch beyond the kitchen garden and strings
			# of maize drying on the wall; the second chimney is the house's own.
			var hp := Vector3(-3.3, 0, 3.85)
			p.append(K.box(Vector3(2.3, 0.1, 1.1), hp + Vector3(0, 0.05, 0), M.HORREO_GRANITE))
			p.append(K.box(Vector3(2.1, 0.16, 0.9), hp + Vector3(0, 0.08, 0), Models.SOIL))
			for i in 7:
				for j in 2:
					p.append(K.sph(0.12, hp + Vector3(-0.9 + i * 0.3, 0.26, -0.22 + j * 0.44), Models.GREEN_D if (i + j) % 2 == 0 else Models.GREEN_L))
			for i in 6:
				p.append(K.sph(0.5, Vector3(1.75 + i * 0.16, 2.2 - (i % 2) * 0.06, 0.1), Color("e9c46a"), Vector3(0.1, 0.34, 0.1)))
			p.append(K.box(Vector3(1.1, 0.04, 0.04), Vector3(2.15, 2.42, 0.1), Models.WOOD_D))
		3:
			# Lanterns hanging from the pergola; the glazed galería is the
			# house's own. (Play-test 22: "remove this flag": the farm's flag on
			# its pole in the yard is gone.)
			for lx: float in [-0.7, 0.7]:
				p.append(K.box(Vector3(0.03, 0.2, 0.03), Vector3(lx, 1.9, 1.85), Models.DARK))
				p.append(K.box(Vector3(0.18, 0.22, 0.18), Vector3(lx, 1.7, 1.85), M.LAMP))
				p.append(K.cyl(0.02, 0.15, 0.1, Vector3(lx, 1.84, 1.85), Models.DARK, Vector3.ZERO, 4))
	return p


# ---------------------------------------------------------------- the Farmhouse card
func house_info() -> Dictionary:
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
