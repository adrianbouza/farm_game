class_name InteriorBuilding
extends Node3D
## Play-test 4: a building the farmer walks into (the Barn). Play-test 5: the
## Workers Hut (beds for the workers) and the Farmhouse (a kitchen with the
## Bakery's oven and the Sauce Kitchen's range, and the farmer's bedroom).
## The camera looks north-west, so the back walls (north and west) are tall
## and the front walls (south and east) are low: the inside is always in view.
## Outside it wears a full roof; the roof fades away while the farmer is
## inside, like the market hall's. One door in the south wall.

## Inner size (x, z), metres.
@export var size: Vector2 = Vector2(10.0, 6.0)
## The door: centre along the south wall (local x) and width.
@export var door_x: float = 0.0
@export var door_width: float = 2.2
## A second door in the east wall (local z of its centre; 0 width = none).
@export var east_door_z: float = 0.0
@export var east_door_width: float = 0.0
## "seed_shed" and "hut" (whitewashed Galician stone, tiled roof), "barn"
## (concrete blocks; red boards until play-test 22) or "farmhouse" (granite,
## whitewashed inside).
@export var style: String = "seed_shed"
## A back door in the tall north wall (local x of its centre; 0 width = none).
@export var north_door_x: float = 0.0
@export var north_door_width: float = 0.0
## A low wall across the room at this local x, with a doorway (0 = none).
@export var partition_x: float = 0.0
@export var back_height: float = 2.7
@export var front_height: float = 0.85
@export var title: String = ""
@export var description: String = ""
## Play-test 6: walls this building does not build itself, because a
## neighbour's wall stands there ("n", "s", "e", "w"): the Farmhouse's wings.
@export var wall_off: String = ""
## Buildings with the same link fade their roofs together, so the farmer can
## see through a whole house from any of its rooms.
@export var link: StringName = &""
## The Farmhouse's rooms: "loom" (the old cottage), "kitchen", "bakehouse",
## "caldo" (play-test 7: the square's fourth corner).
@export var room: String = ""
## The Farmhouse: this wing gets the upper floor when the house is restored.
@export var upper_floor: bool = true
## The roof's ridge runs along z (the Bakehouse, the L's leg).
@export var roof_along_z: bool = false
## Play-test 10: the building only stands once this unlock is bought ("" =
## from the start). Until then its ground shows what is to come: the
## Farmhouse's footings, or the Seed Hut's first counter in the open under an
## awning. What stands inside (the seed counters) is there all along.
@export var appears_with: StringName = &""
## Play-test 16: ... or with this one, whichever comes first (the Farmhouse
## rises when it is restored, or with its Kitchen, which leans on its wall).
@export var appears_or: StringName = &""
## Metres of roof left off the west end (a neighbour's eave is there).
## Play-test 7: 0.41 on the Bakehouse, so its gable board sits back to back
## with the cottage's instead of overlapping it (the seam flickered).
@export var roof_trim_w: float = 0.0
## Play-test 6: a building rebuilt bigger as an upgrade levels up (the Workers
## Hut). Size `grow_sizes[i]` from level `grow_levels[i]` of `grow_upgrade`,
## its walls `grow_heights[i]` high at the back. The south wall stays put.
@export var grow_upgrade: StringName = &""
@export var grow_sizes: PackedVector2Array = PackedVector2Array()
@export var grow_levels: PackedInt32Array = PackedInt32Array()
@export var grow_heights: PackedFloat32Array = PackedFloat32Array()
@export var grow_names: PackedStringArray = PackedStringArray()
## Play-test 13: the upgrades whose levels rebuild it (BuildingLook: a wooden
## shack, then stone, then flower pots and a pennant). Empty = always stone.
@export var look_upgrades: PackedStringArray = PackedStringArray()

const WALL := 0.3
const PARTITION_DOOR_Z := 2.05
const PARTITION_DOOR_W := 1.7
const PARTITION_H := 1.25
## The Farmhouse's upper floor (it comes with the restoration).
const UPPER := 1.5
## Play-test 7: how far the Farmhouse's outer boxes stand proud of the walls'
## ends at a corner, so no two faces share a plane there (they flickered).
const PROUD := 0.004
## Play-test 7: where the Sauce Kitchen's range stands in the Kitchen (x, the
## generator's HOUSE_KITCHEN[0] - 1.2), for its chimney.
const RANGE_X := -1.2
## Play-test 22: where the Bakery's oven's flue goes up, in the Bakehouse's
## space (x, z): the oven stands against the north wall (see BAKERY_Z in the
## generator), and its chimney comes out of the roof over it.
const OVEN_FLUE := Vector2(0.3, -2.45)
## Workers Hut: beds along the north wall, then along the south wall, then
## upper bunks over the north row.
const BED_PITCH := 1.6
const BED_COLOURS := [Color("c94f43"), Color("4f7fc9"), Color("5f9a5b"), Color("e0a83a"), Color("8a5aa8"), Color("3f9a9a")]

var _roof: MeshInstance3D
var _roof_hidden: bool = false
var _roof_tween: Tween
var _slow: float = 0.0
var _roof_state: int = -1
var _beds: Node3D
var _beds_shown: int = -1
var _wall_mesh: MeshInstance3D
var _body: StaticBody3D
var _tap: Tappable
var _south_z: float = 0.0
var _tier: int = -1
var _on: bool = true
## True once the building stands (see `appears_with`, `appears_or`).
func _appears() -> bool:
	return appears_with == &"" or GameState.is_unlocked(appears_with) or (appears_or != &"" and GameState.is_unlocked(appears_or))


## Play-test 10: the walls, the roof and their colliders (hidden until `appears_with`).
var _shell: Node3D
## What stands on the ground before the building does.
var _before: Node3D
var _standing: bool = true
var _look: int = BuildingLook.BUILT


func _ready() -> void:
	# Not in "buildings": that group is the workshops (ProcessingBuilding).
	add_to_group("interiors")
	if not grow_sizes.is_empty():
		# The scene places the building at the middle of its first size.
		_south_z = position.z + size.y * 0.5
		_tier = grow_tier()
		_resize(_tier)
	_look = BuildingLook.tier(look_upgrades)
	_standing = _appears()
	_build_shell()
	_show_standing(false)
	if appears_with != &"":
		EventBus.unlocked.connect(func(id: StringName) -> void:
			if id == appears_with or (appears_or != &"" and id == appears_or):
				_set_standing(true, true))
		# (a save loaded, or the game reset, after this building was set up)
		EventBus.pads_changed.connect(func() -> void: _set_standing(_appears(), false))
	if style == "hut" or not look_upgrades.is_empty():
		EventBus.upgrade_bought.connect(func(_id: StringName, _lv: int) -> void: _on_upgrade())
	if not look_upgrades.is_empty():
		EventBus.pads_changed.connect(func() -> void:
			if BuildingLook.tier(look_upgrades) != _look:
				_look = BuildingLook.tier(look_upgrades)
				_build_shell())
	if style == "farmhouse":
		EventBus.restoration_finished.connect(func(id: StringName) -> void:
			# (the house's state changes with the unlock that follows: this is
			# the old roof still)
			_reroof_from = _roof_parts() if id == &"farmhouse" and _standing and _on and is_inside_tree() else []
			_build_roof())
		EventBus.unlocked.connect(_on_house_unlock)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _sync_labels.call_deferred())
	get_tree().create_timer(0.3).timeout.connect(_sync_labels)


## Play-test 22: the Farmhouse's restoration shows on the house. The new roof
## (and the upper floor under it) goes up course by course on the old one, as
## every other building does (BuildLapse). The old roof was swapped for the
## new one in a blink: all the works had shown was their yard in the garden.
var _reroof_from: Array = []

func _on_house_unlock(id: StringName) -> void:
	var old := _reroof_from
	_reroof_from = []
	var was := _roof_state
	_build_roof()
	if old.is_empty() or id != &"restore_farmhouse" or _roof_state == was or BuildLapse.playing(self):
		return
	var roof := _roof
	BuildLapse.play(self, _roof_parts(), old, [roof], func() -> void:
		if is_instance_valid(roof):
			roof.visible = not _roof_hidden)


## The walls, their colliders, the roof, the beds and the tap box (built again
## when the building grows).
func _build_shell() -> void:
	for old: Node in [_wall_mesh, _body, _tap]:
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()
	if _shell == null:
		_shell = Node3D.new()
		_shell.name = "Shell"
		add_child(_shell)
	_wall_mesh = MeshKit.instance(_wall_parts(), "interior_%s_%s_%d_%d_%s_%d" % [style, room, int(size.x * 10), int(size.y * 10), wall_off, _look])
	_wall_mesh.name = "WallMesh"
	_shell.add_child(_wall_mesh)
	_body = StaticBody3D.new()
	_body.name = "Walls"
	_shell.add_child(_body)
	for seg: Array in _segments() + _furniture_boxes():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg[2], 2.0, seg[3])
		shape.shape = box
		shape.position = Vector3(seg[0], 1.0, seg[1])
		_body.add_child(shape)
	if not _on or not _standing:
		_body.set_meta("orig_layer", _body.collision_layer)
		_body.collision_layer = 0
	_roof_state = -1
	_build_roof()
	if style == "hut":
		_beds_shown = -1
		_build_beds()
	_tap = null
	if title != "":
		_tap = Tappable.attach(self, Vector3(size.x + 0.6, back_height, size.y + 0.6), _info)
		_tap.position.y = back_height * 0.5
		# Play-test 7: inside (roof faded) a tap reaches the machines and stalls.
		_tap.pass_through = roof_hidden


# ---------------------------------------------------------------- unlocking and growing (play-test 6)
## Main calls this when the building's unlock is bought (or a save is loaded):
## it rises out of the ground instead of popping in.
func set_unlocked(on: bool, animate: bool) -> void:
	_on = on
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for b in find_children("*", "CollisionObject3D", true, false):
		var co := b as CollisionObject3D
		if co is Tappable:
			continue
		if not co.has_meta("orig_layer"):
			co.set_meta("orig_layer", co.collision_layer)
		co.collision_layer = int(co.get_meta("orig_layer")) if on else 0
	if not _standing and _body != null:
		_body.collision_layer = 0
	if on and animate:
		_step_out()
		# Play-test 20: it goes up course by course on the ruin of its plot.
		if _standing:
			_rise(plot_ruin_parts())


## What stands on its plot before it is paid for: a course or two of stone in
## the grass and one standing corner (Main puts it there; the building then
## goes up on it). Nothing for a building that has no looks of its own.
func plot_ruin_parts() -> Array:
	if look_upgrades.is_empty():
		return []
	return BuildingLook.remnant(_wall_box(), Vector2(-1, -1), minf(back_height * 0.6, 1.9), hash(String(name)) % 61, false)


## Everything the shell is made of (the time-lapse lays it course by course).
func _shell_parts() -> Array:
	return _wall_parts() + _roof_parts()


# ---------------------------------------------------------------- appearing (play-test 10)
func is_standing() -> bool:
	return _standing


func _set_standing(on: bool, animate: bool) -> void:
	if on == _standing:
		return
	_standing = on
	_show_standing(animate)


func _show_standing(animate: bool) -> void:
	_shell.visible = _standing
	if _body != null:
		if not _body.has_meta("orig_layer"):
			_body.set_meta("orig_layer", _body.collision_layer)
		_body.collision_layer = int(_body.get_meta("orig_layer")) if _standing and _on else 0
	if not _standing and _before == null:
		_before = MeshKit.instance(_before_parts(), "interior_before_%s_%s_%d_%d" % [style, room, int(size.x * 10), int(size.y * 10)])
		_before.name = "Before"
		add_child(_before)
	var had_before := _before != null and _before.visible
	if _before != null:
		_before.visible = not _standing
	if _standing and animate and is_inside_tree():
		_step_out()
		# Play-test 20: built on what stood there (the old walls, the heap of
		# stone and the beams), course by course. It stretched up from a
		# flat copy of itself.
		_rise(_before_parts() if had_before else [])
		get_tree().create_timer(0.3, false).timeout.connect(func() -> void:
			get_tree().call_group("main", "rebake_navigation"))


## (Play-test 22: the Warehouse has no sign on a post in front of it any more:
## its pad, its card and the journal name it.)


## What stands on the building's ground before it is built.
func _before_parts() -> Array:
	var K := MeshKit
	var M := ModelsV2
	var out: Array = []
	if style == "seed_shed":
		# An open-air seed counter: a plank deck round the first counters (the
		# carrots' and, play-test 12, the corn's: the hut is built round them
		# later) and a few seed sacks. (Play-test 22: the striped parasol
		# beside them is gone.)
		var x0 := -2.3
		var x1 := 1.8
		var zb := -size.y * 0.5 + 0.1
		var zf := -size.y * 0.5 + 2.6
		# (low: the counter's mat lies on it)
		out.append(K.box(Vector3(x1 - x0, 0.016, zf - zb), Vector3((x0 + x1) * 0.5, 0.008, (zb + zf) * 0.5), Color("c49a62")))
		for i in int((x1 - x0) / 0.5):
			out.append(K.box(Vector3(0.03, 0.018, zf - zb), Vector3(x0 + 0.5 * (i + 1), 0.009, (zb + zf) * 0.5), Color("a77f4d")))
		for sack: Array in [[Vector3(0.25, 0.22, -size.y * 0.5 + 0.45), Color("d9c49a")], [Vector3(0.05, 0.2, -size.y * 0.5 + 0.85), Color("c9b48c")]]:
			out.append(K.sph(0.24, sack[0], sack[1], Vector3(1.0, 0.95, 0.85)))
			out.append(K.cyl(0.08, 0.12, 0.12, sack[0] + Vector3(0, 0.24, 0), (sack[1] as Color).darkened(0.15), Vector3.ZERO, 6))
		# Play-test 17: the counter was set up in the old seed store's ruin.
		for part: Dictionary in BuildingLook.remnant(_wall_box(), Vector2(-1, -1), minf(back_height * 0.6, 1.9), 17 + int(size.x * 3.0)):
			# (nothing of it on the deck, where the counters and their mats are)
			var at: Vector3 = part["p"]
			if not (at.x > x0 - 0.2 and at.x < x1 + 0.2 and at.z > zb + 0.25 and at.z < zf + 0.3):
				out.append(part)
		return out
	# Play-test 17: what is left of the old building: a course or two of
	# granite in the grass and one corner still standing, bramble where the
	# floor was (it was neat new footings with pegs and string), and by it a
	# heap of stone and a stack of beams for the work.
	out.append(K.box(Vector3(size.x - 0.2, 0.03, size.y - 0.2), Vector3(0, 0.015, 0), BuildingLook.EARTH))
	out.append_array(BuildingLook.remnant(_wall_box(), Vector2(-1, -1), minf(back_height * 0.6, 1.9), 17 + int(size.x * 3.0)))
	for i in 3:
		out.append(K.box(Vector3(2.4, 0.16, 0.18), Vector3(1.3, 0.09 + i * 0.17, 1.2 + (i % 2) * 0.05), Models.WOOD if i % 2 == 0 else Models.WOOD_D, Vector3(0, 4.0 * i, 0)))
	return out


## Play-test 6: a building put up (or rebuilt bigger) round the farmer, who
## stood on its pad, would wall them in among its furniture: whoever is inside
## steps out of its door first.
func _step_out() -> void:
	if not is_inside_tree():
		return
	var at: Vector3
	if door_width > 0.0:
		at = to_global(Vector3(door_x, 0, size.y * 0.5 + WALL + 1.1))
	elif east_door_width > 0.0:
		at = to_global(Vector3(size.x * 0.5 + WALL + 1.1, 0, east_door_z))
	else:
		at = to_global(Vector3(0, 0, size.y * 0.5 + WALL + 1.1))
	var who: Array = get_tree().get_nodes_in_group("helpers")
	var p := GameState.player()
	if p != null:
		who.append(p)
	for n: Node in who:
		var body := n as CharacterBody3D
		if body == null or not body.is_inside_tree() or not contains(body.global_position):
			continue
		body.global_position = Vector3(at.x, body.global_position.y, at.z)
		body.velocity = Vector3.ZERO
		if "auto_move" in body:
			body.set("auto_move", null)


## Play-test 20: the walls and the roof go up as a time-lapse (BuildLapse) on
## `old_parts`, what stood there before (`old_offset`: where that stood, seen
## from the building's middle now). They rose out of the ground in one piece.
func _rise(old_parts: Array = [], old_offset: Vector3 = Vector3.ZERO) -> void:
	BuildLapse.play(self, _shell_parts(), old_parts, [_shell], Callable(), old_offset)


## Which of its sizes the building has now (-1: it does not grow).
func grow_tier() -> int:
	if grow_sizes.is_empty():
		return -1
	var lv := GameState.get_upgrade_level(grow_upgrade)
	var t := 0
	for i in grow_levels.size():
		if lv >= grow_levels[i]:
			t = i
	return mini(t, grow_sizes.size() - 1)


## The name of its size now ("" when it does not grow).
func grow_name() -> String:
	return grow_names[_tier] if _tier >= 0 and _tier < grow_names.size() else ""


## The upgrade level that brings the next size (0: none left).
func next_grow_level() -> int:
	return grow_levels[_tier + 1] if _tier >= 0 and _tier + 1 < grow_levels.size() else 0


func _resize(t: int) -> void:
	size = grow_sizes[t]
	if t < grow_heights.size():
		back_height = grow_heights[t]
	position.z = _south_z - size.y * 0.5


## Its look now (BuildingLook.RUIN, PATCHED, BUILT or FINE).
func look_tier() -> int:
	return _look


## Not built properly yet: a ruin put to use, or mended under old uralita (old
## boards for shutters, no glass, no whitewash).
func _poor() -> bool:
	return _look == BuildingLook.PATCHED or _look == BuildingLook.RUIN


## Play-test 17: the first look of the Workers Hut and the Seed Hut: the old
## ruin's broken stone walls, open to the sky (the beds and counters stand
## where they will), a lean-to of old uralita over the back (play-test 22: over
## the Workers Hut's beds only; the Seed Hut has none).
func _ruin() -> bool:
	return _look == BuildingLook.RUIN and style != "farmhouse"


## The footprint of the walls (x, z), and how high the ruin's wall stands at
## a place along a wall (`tall`: a back wall; the front ones stay low, so the
## inside shows).
func _wall_box() -> Rect2:
	return Rect2(-size.x * 0.5 - WALL, -size.y * 0.5 - WALL, size.x + WALL * 2.0, size.y + WALL * 2.0)


func _ruin_top(x: float, z: float, tall: bool) -> float:
	var h := BuildingLook.ruin_height(x, z, _wall_box(), Vector2(-1, -1), back_height * 0.9, 1.0, 17 + int(size.x * 3.0))
	return h if tall else clampf(h * 0.5, 0.3, front_height)


func _on_upgrade() -> void:
	var look := BuildingLook.tier(look_upgrades)
	var t := grow_tier()
	var shown := is_inside_tree() and is_visible_in_tree() and _standing and _on
	if look != _look and (t == _tier or t < 0):
		# Rebuilt in its new look (the same size). Play-test 20: the new look
		# goes up on the old one, which is its foundation.
		var old: Array = _shell_parts() if shown else []
		_look = look
		_build_shell()
		if shown:
			_rise(old)
			if look == BuildingLook.PATCHED:
				EventBus.banner.emit(tr("%s mended: a roof over it!") % tr(title))
			elif look == BuildingLook.BUILT:
				EventBus.banner.emit(tr("%s rebuilt in stone!") % tr(title))
		return
	if t != _tier and t >= 0:
		var old_parts: Array = _shell_parts() if shown else []
		var old_z := position.z
		_look = look
		_tier = t
		_resize(t)
		_build_shell()
		if is_inside_tree() and is_visible_in_tree():
			_step_out()
			_rise(old_parts, Vector3(0, 0, old_z - position.z))
			EventBus.banner.emit(tr("%s rebuilt: %s!" % [title, grow_name()]))
			EventBus.camera_focus.emit(global_position, true)
			get_tree().create_timer(0.3, false).timeout.connect(func() -> void:
				get_tree().call_group("main", "rebake_navigation"))
		return
	_look = look
	_build_beds()


## Wall boxes [x, z, width x, depth z] in local space, the doors left open.
func _segments() -> Array:
	var w := size.x * 0.5 + WALL * 0.5
	var d := size.y * 0.5 + WALL * 0.5
	var out: Array = []
	# With no west wall of its own, the walls start at the neighbour's wall.
	var x_w := -size.x * 0.5 - (0.0 if "w" in wall_off else WALL)
	if "n" in wall_off:
		pass
	elif north_door_width <= 0.0:
		out.append([(x_w + size.x * 0.5 + WALL) * 0.5, -d, size.x * 0.5 + WALL - x_w, WALL])                 # north
	else:
		var n0 := x_w
		var n1 := north_door_x - north_door_width * 0.5
		var n2 := north_door_x + north_door_width * 0.5
		var n3 := size.x * 0.5 + WALL
		out.append([(n0 + n1) * 0.5, -d, n1 - n0, WALL])
		out.append([(n2 + n3) * 0.5, -d, n3 - n2, WALL])
	if not "w" in wall_off:
		out.append([-w, 0.0, WALL, size.y])                               # west
	# south, split by the door (a door 0 wide: no door)
	if door_width <= 0.0:
		out.append([(x_w + size.x * 0.5 + WALL) * 0.5, d, size.x * 0.5 + WALL - x_w, WALL])
	else:
		var left := x_w - (door_x - door_width * 0.5)
		var right := (size.x * 0.5 + WALL) - (door_x + door_width * 0.5)
		if absf(left) > 0.05:
			out.append([(x_w + door_x - door_width * 0.5) * 0.5, d, absf(left), WALL])
		if right > 0.05:
			out.append([(size.x * 0.5 + WALL + door_x + door_width * 0.5) * 0.5, d, right, WALL])
	# east, split by its door if any
	if "e" in wall_off:
		pass
	elif east_door_width <= 0.0:
		out.append([w, 0.0, WALL, size.y])
	else:
		var top := (east_door_z - east_door_width * 0.5) - (-size.y * 0.5)
		var bottom := size.y * 0.5 - (east_door_z + east_door_width * 0.5)
		if top > 0.05:
			out.append([w, -size.y * 0.5 + top * 0.5, WALL, top])
		if bottom > 0.05:
			out.append([w, size.y * 0.5 - bottom * 0.5, WALL, bottom])
	if partition_x != 0.0:
		# The fifth number is the wall's own height.
		var z0 := PARTITION_DOOR_Z - PARTITION_DOOR_W * 0.5
		var z1 := PARTITION_DOOR_Z + PARTITION_DOOR_W * 0.5
		out.append([partition_x, (-size.y * 0.5 + z0) * 0.5, 0.2, z0 + size.y * 0.5, PARTITION_H])
		if size.y * 0.5 - z1 > 0.05:
			out.append([partition_x, (z1 + size.y * 0.5) * 0.5, 0.2, size.y * 0.5 - z1, PARTITION_H])
	return out


## Furniture the farmer walks round: [x, z, width x, depth z].
func _furniture_boxes() -> Array:
	if style != "farmhouse":
		return []
	var n := -size.y * 0.5
	var wx := -size.x * 0.5
	var ex := size.x * 0.5
	match room:
		"loom":
			return [
				[ex - 0.95, n + 0.6, 1.8, 1.2],          # the hearth (a lareira)
				[wx + 1.1, n + 0.55, 1.0, 0.8],          # the spinning wheel
				[ex - 0.55, size.y * 0.5 - 0.55, 0.9, 0.9],     # baskets of wool
			]
		"caldo":
			var s := size.y * 0.5
			return [
				[0.6, s - 0.55, 1.7, 0.9],               # the jar table
				[-4.3, -s + 0.3, 1.7, 0.6],              # the cupboard of jars
			]
		"kitchen":
			return [
				[wx + 0.35, 1.2, 0.6, 1.4],              # dresser (south of the range's tomatoes)
				[-2.4, 1.75, 1.2, 1.3],                  # table and bench
			]
	return []


## How far the Farmhouse has come: 0 = the old roof, 1 = restored (a new roof
## and an upper floor), 2.. = 1 + its stage (3: second chimney).
func _house_state() -> int:
	if style != "farmhouse":
		return 0
	return 1 + GameState.stage_level(&"farmhouse") if GameState.restoration_done(&"farmhouse") else 0


## Play-test 22: the Farmhouse's last version, the Grand Farmhouse, has a roof
## of clay tiles (uralita until then: old sheets, then new ones).
static func house_tiled() -> bool:
	return GameState.restoration_done(&"farmhouse") and GameState.is_unlocked(&"farmhouse_grand")


## What the roof depends on: the house's state (and, for the Kitchen, whether
## the Caldo Room's roof continues its own).
func _roof_key() -> int:
	var key := _house_state() * 2 + _look * 100
	if room == "kitchen" and GameState.is_unlocked(&"house_caldo_room"):
		key += 1
	return key


func _build_roof() -> void:
	var state := _roof_key()
	if _roof != null and state == _roof_state:
		return
	_roof_state = state
	if _roof != null:
		if _roof_tween != null and _roof_tween.is_valid():
			_roof_tween.kill()
		_roof.get_parent().remove_child(_roof)
		_roof.queue_free()
	var parts := _roof_parts()
	# (no parts: no roof yet, a node with nothing to draw)
	_roof = MeshKit.instance(parts, "interior_roof_%s_%s_%d_%d_%d" % [style, room, int(size.x * 10), int(size.y * 10), state]) if not parts.is_empty() else MeshInstance3D.new()
	# The roof throws no shadow: the room would be dark until the roof had
	# faded away, then jump to bright.
	(_roof as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_roof.name = "Roof"
	_roof.visible = not _roof_hidden
	_shell.add_child(_roof)


# ---------------------------------------------------------------- Workers Hut beds
## Where bed `i` stands: [position, head to the north, upper bunk]. Beds go
## along the north wall, then either side of the door along the south wall,
## then as upper bunks over the north row and over the south row (play-test 6:
## the layout follows the hut's size as it grows).
func _bed_spot(i: int) -> Array:
	var north := _north_beds()
	var south := _south_beds()
	var x0 := -(north - 1) * BED_PITCH * 0.5
	var zn := -size.y * 0.5 + 1.05
	var zs := size.y * 0.5 - 1.05
	if i < north:
		return [Vector3(x0 + i * BED_PITCH, 0, zn), true, false]
	i -= north
	if i < south.size():
		return [Vector3(south[i], 0, zs), false, false]
	i -= south.size()
	if i < north:
		return [Vector3(x0 + i * BED_PITCH, 0, zn), true, true]
	i -= north
	return [Vector3(south[i % maxi(south.size(), 1)] if not south.is_empty() else x0, 0, zs), false, true]


func _north_beds() -> int:
	return maxi(1, int((size.x - 0.4) / BED_PITCH))


## x of the beds along the south wall, either side of the door.
func _south_beds() -> Array:
	var out: Array = []
	var x := -size.x * 0.5 + 0.8
	while x + 0.55 < door_x - door_width * 0.5 - 0.15:
		out.append(x)
		x += BED_PITCH
	x = size.x * 0.5 - 0.8
	while x - 0.55 > door_x + door_width * 0.5 + 0.15:
		out.append(x)
		x -= BED_PITCH
	return out


func beds() -> int:
	return clampi(GameState.worker_slots(), 0, (_north_beds() + _south_beds().size()) * 2)


func _build_beds() -> void:
	# Only the Workers Hut has beds. (Play-test 19: any upgrade bought while
	# the Seed Hut stood put the workers' beds in it too: every building that
	# changes its look listens for upgrades since play-test 13, and the
	# handler ended by laying out the beds whatever the building.)
	if style != "hut":
		return
	var n := beds()
	if n == _beds_shown:
		return
	_beds_shown = n
	if _beds != null:
		remove_child(_beds)
		_beds.queue_free()
	_beds = Node3D.new()
	_beds.name = "Beds"
	add_child(_beds)
	var parts: Array = []
	var body := StaticBody3D.new()
	for k in n:
		var spot := _bed_spot(k)
		parts.append_array(bed_parts(spot[0], spot[1], BED_COLOURS[k % BED_COLOURS.size()], spot[2], 0.95))
		if spot[2]:
			continue
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 2.0, 2.0)
		shape.shape = box
		shape.position = (spot[0] as Vector3) + Vector3(0, 1.0, 0)
		body.add_child(shape)
	if not _on:
		body.collision_layer = 0
	_beds.add_child(MeshKit.instance(parts))
	_beds.add_child(body)


## A wooden bed with a mattress, a pillow and a blanket; `upper` = the top bunk.
static func bed_parts(at: Vector3, head_north: bool, blanket: Color, upper: bool = false, width: float = 0.95) -> Array:
	var K := MeshKit
	var p: Array = []
	var s := -1.0 if head_north else 1.0          # the head's side along z
	var y := 1.25 if upper else 0.0
	var wood := Models.WOOD_D
	if upper:
		for px: float in [-width * 0.5, width * 0.5]:
			for pz: float in [-0.95, 0.95]:
				p.append(K.box(Vector3(0.09, 1.9, 0.09), at + Vector3(px, 0.95, pz), wood))
		for r in 3:
			p.append(K.box(Vector3(0.05, 0.05, 0.4), at + Vector3(width * 0.5 + 0.03, 0.5 + r * 0.32, -s * 0.9), wood))
	else:
		for px: float in [-width * 0.5 + 0.05, width * 0.5 - 0.05]:
			for pz: float in [-0.92, 0.92]:
				p.append(K.box(Vector3(0.09, 0.3, 0.09), at + Vector3(px, 0.15, pz), wood))
	p.append(K.box(Vector3(width, 0.14, 1.95), at + Vector3(0, y + 0.32, 0), Models.WOOD))
	p.append(K.box(Vector3(width, 0.62, 0.08), at + Vector3(0, y + 0.56, s * 0.96), wood))
	p.append(K.box(Vector3(width, 0.3, 0.07), at + Vector3(0, y + 0.44, -s * 0.96), wood))
	p.append(K.box(Vector3(width - 0.08, 0.14, 1.82), at + Vector3(0, y + 0.46, 0), Color("f3ecdc")))
	p.append(K.box(Vector3(width - 0.2, 0.1, 0.36), at + Vector3(0, y + 0.57, s * 0.68), Models.WHITE))
	p.append(K.box(Vector3(width - 0.04, 0.06, 1.25), at + Vector3(0, y + 0.55, -s * 0.3), blanket))
	p.append(K.box(Vector3(width - 0.04, 0.065, 0.16), at + Vector3(0, y + 0.553, s * 0.26), blanket.lightened(0.35)))
	return p


## Stones as a skin over a wall face that runs from `a0` to `a1` along x (or
## z) at `fixed` on the other axis, looking south (or east). Play-test 6:
## irregular rubble with moss (Rubble), mossier near the ground.
static func stone_face(along_x: bool, a0: float, a1: float, fixed: float, y0: float, y1: float, salt: int) -> Array:
	return Rubble.face(along_x, a0, a1, fixed, y0, y1, salt, 1.0, 1.0 if y0 < 0.05 else 0.45)


## Play-test 6: the Farmhouse, the Workers Hut and the Seed Hut are stone:
## irregular rubble with moss outside, whitewash inside.
func _stone() -> bool:
	return style == "farmhouse" or style == "hut" or style == "seed_shed"


## The height of a course of the barn's blocks: a whole number of courses up
## to the eaves.
func _block_course() -> float:
	return back_height / maxf(1.0, roundf(back_height / ModelsV2.BLOCK_H))


## Play-test 22: a building at its last version has a roof of clay tiles.
func _colours() -> Dictionary:
	var c := _base_colours()
	if _look == BuildingLook.FINE and style != "farmhouse":
		c["roof"] = ModelsV2.TILE
		c["roof_d"] = ModelsV2.TILE_D
	return c


func _base_colours() -> Dictionary:
	if _poor():
		# Play-test 17: mended, not built: stone under an old roof (play-test
		# 22: mossy sheets of uralita; it was thatch), old boards for lintels
		# and sills, a floor of trodden earth.
		return {"wall": Rubble.JOINT, "wall_d": ModelsV2.GRANITE[3], "trim": BuildingLook.BOARDS[2], "base": ModelsV2.GRANITE[3],
			"floor": BuildingLook.EARTH, "roof": ModelsV2.URALITA_OLD, "roof_d": ModelsV2.URALITA_OLD_D}
	if style == "barn":
		# Play-test 22: the Old Barn is built of bare concrete blocks, as the
		# player asked ("this concrete brick typical of galicia"): blocks and
		# their joints, cast concrete for the ring beam, the lintels and the
		# corner pillars. (It was red boards with white trim; play-test 17
		# made it granite and play-test 18 asked for the boards back.)
		return {"wall": ModelsV2.BLOCK, "wall_d": ModelsV2.BLOCK_D, "trim": ModelsV2.BLOCK_L, "base": Color("8f8a82"),
			"floor": Color("d9b77a"), "roof": ModelsV2.URALITA, "roof_d": ModelsV2.URALITA_D}
	if style == "farmhouse":
		return {"wall": ModelsV2.GRANITE_JOINT, "wall_d": ModelsV2.GRANITE[3], "trim": ModelsV2.GRANITE_L, "base": ModelsV2.GRANITE[3],
			"floor": Color("b9b1a2"), "roof": ModelsV2.URALITA, "roof_d": ModelsV2.URALITA_D}
	if style == "seed_shed":
		return {"wall": Rubble.JOINT, "wall_d": ModelsV2.GRANITE[3], "trim": ModelsV2.GRANITE_L, "base": ModelsV2.GRANITE[3],
			"floor": Color("c49a62"), "roof": ModelsV2.URALITA, "roof_d": ModelsV2.URALITA_D}
	return {"wall": Rubble.JOINT, "wall_d": ModelsV2.GRANITE[3], "trim": ModelsV2.GRANITE_L, "base": ModelsV2.GRANITE[3],
		"floor": Color("c9b48c"), "roof": ModelsV2.URALITA, "roof_d": ModelsV2.URALITA_D}


func _wall_parts() -> Array:
	var K := MeshKit
	var c := _colours()
	var p: Array = [K.box(Vector3(size.x, 0.04, size.y), Vector3(0, 0.02, 0), c["floor"])]
	var w := size.x * 0.5 + WALL * 0.5
	var d := size.y * 0.5 + WALL * 0.5
	for seg: Array in _segments():
		var tall: bool = seg[1] < -d + 0.01 or seg[0] < -w + 0.01
		var h: float = seg[4] if seg.size() > 4 else (back_height if tall else front_height)
		if _ruin():
			# Broken walls of field stone, ragged at the top.
			var ax: bool = seg[2] > seg[3]
			var fixed: float = seg[1] if ax else seg[0]
			var mid: float = seg[0] if ax else seg[1]
			var span: float = seg[2] if ax else seg[3]
			var top := func(u: float) -> float:
				return _ruin_top(u if ax else fixed, fixed if ax else u, tall)
			p.append_array(BuildingLook.broken_wall(ax, mid - span * 0.5, mid + span * 0.5, fixed, WALL, top, 31 + p.size()))
			continue
		if seg.size() > 4:
			# The partition: whitewash under a wooden rail.
			p.append(K.box(Vector3(seg[2], h, seg[3]), Vector3(seg[0], h * 0.5, seg[1]), Color("f2ede1")))
			p.append(K.box(Vector3(seg[2] + 0.08, 0.08, seg[3] + 0.04), Vector3(seg[0], h + 0.04, seg[1]), Models.WOOD_D))
			p.append(K.box(Vector3(seg[2] + 0.04, 0.2, seg[3]), Vector3(seg[0], 0.1, seg[1]), c["base"]))
			continue
		p.append(K.box(Vector3(seg[2], h, seg[3]), Vector3(seg[0], h * 0.5, seg[1]), c["wall"]))
		if _stone():
			p.append_array(_farmhouse_skin(seg, h, tall))
		p.append(K.box(Vector3(seg[2] + 0.04, 0.3, seg[3] + 0.04), Vector3(seg[0], 0.15, seg[1]), c["base"]))
		p.append(K.box(Vector3(seg[2] + 0.06, 0.1, seg[3] + 0.06), Vector3(seg[0], h + 0.05, seg[1]), c["trim"]))
		if style == "barn":
			# The blocks' joints, on both faces of the wall (play-test 22; it
			# was upright boards).
			var along_x: bool = seg[2] > seg[3]
			var span: float = seg[2] if along_x else seg[3]
			var mid: float = seg[0] if along_x else seg[1]
			# (1 cm short of the wall's ends: the north wall's end is in the
			# plane of the east wall's face, where the two would flicker)
			p.append_array(ModelsV2.block_joints(along_x, mid - span * 0.5 + 0.012, mid + span * 0.5 - 0.012, seg[1] if along_x else seg[0], 0.3, h,
				(seg[3] if along_x else seg[2]) + 0.02, _block_course()))
	if north_door_width > 0.0 and style == "barn":
		p.append_array(ModelsV2.block_joints(true, north_door_x - north_door_width * 0.5, north_door_x + north_door_width * 0.5, -d,
			minf(2.2, back_height - 0.3) + 0.2, back_height, WALL + 0.02, _block_course()))
	if north_door_width > 0.0:
		# Over the back door: the wall goes on, with a wooden lintel and frame.
		var dh := minf(2.2, back_height - 0.3)
		p.append(K.box(Vector3(north_door_width, back_height - dh, WALL), Vector3(north_door_x, (back_height + dh) * 0.5, -d), c["wall"]))
		if style != "barn":
			p.append(K.box(Vector3(north_door_width + 0.02, back_height - dh, 0.04), Vector3(north_door_x, (back_height + dh) * 0.5, -d + WALL * 0.5 + 0.01),
				Color("f2ede1")))
		p.append(K.box(Vector3(north_door_width + 0.4, 0.2, WALL + 0.12), Vector3(north_door_x, dh + 0.1, -d), Models.WOOD_D))
		for e: float in [-1.0, 1.0]:
			p.append(K.box(Vector3(0.2, dh, WALL + 0.12), Vector3(north_door_x + e * (north_door_width * 0.5 + 0.07), dh * 0.5, -d), Models.WOOD_D))
		p.append(K.box(Vector3(north_door_width, 0.05, WALL + 0.3), Vector3(north_door_x, 0.04, -d), c["trim"]))       # threshold
	# Granite corner stones (quoins) on the tall corners.
	for corner: Vector2 in [Vector2(-w, -d), Vector2(w, -d), Vector2(-w, d)]:
		if _ruin():
			break
		if ("w" in wall_off and corner.x < 0.0) or ("n" in wall_off and corner.y < 0.0) or ("e" in wall_off and corner.x > 0.0):
			continue
		var h2 := back_height if corner.y < 0.0 or corner.x < 0.0 else front_height
		p.append(K.box(Vector3(WALL + 0.1, h2 + 0.02, WALL + 0.1), Vector3(corner.x, h2 * 0.5, corner.y), c["trim"]))
	# Windows with wooden shutters on the tall back walls (seen from inside)
	# and on the front gables (seen from outside, see _roof_parts).
	if style == "farmhouse":
		p.append_array(_room_parts())
	if style == "seed_shed":
		p.append_array(_seed_hut_parts())
	if _look == BuildingLook.FINE and style != "farmhouse":
		p.append_array(BuildingLook.fine_parts(AABB(Vector3(-w, 0, -d), Vector3(w * 2.0, back_height + 1.4, d * 2.0))))
	if (style == "seed_shed" or style == "hut") and not "n" in wall_off and not _ruin():
		for wx in [-size.x * 0.3, size.x * 0.3]:
			p.append(K.box(Vector3(1.0, 0.8, 0.06), Vector3(wx, 1.7, -d + WALL * 0.5 + 0.03), _glass()))
			p.append(K.box(Vector3(1.1, 0.08, 0.1), Vector3(wx, 1.26, -d + WALL * 0.5 + 0.05), c["trim"]))
	# Door frames.
	if _ruin():
		p.append_array(BuildingLook.litter(_wall_box(), Vector2(-1, -1), back_height * 0.9, 17 + int(size.x * 3.0), false))
		return p
	if door_width > 0.0:
		# Play-test 7: the frames stand 3 cm into the opening, so their faces
		# never lie in the plane of the wall's end (the two flickered).
		p.append(K.box(Vector3(0.2, front_height + 0.5, WALL + 0.08), Vector3(door_x - door_width * 0.5 - 0.07, (front_height + 0.5) * 0.5, d), c["trim"]))
		p.append(K.box(Vector3(0.2, front_height + 0.5, WALL + 0.08), Vector3(door_x + door_width * 0.5 + 0.07, (front_height + 0.5) * 0.5, d), c["trim"]))
	if east_door_width > 0.0:
		for e: float in [east_door_z - east_door_width * 0.5 - 0.07, east_door_z + east_door_width * 0.5 + 0.07]:
			p.append(K.box(Vector3(WALL + 0.08, front_height + 0.5, 0.2), Vector3(w, (front_height + 0.5) * 0.5, e), c["trim"]))
	return p


## The Farmhouse's walls: granite outside, whitewash inside.
func _farmhouse_skin(seg: Array, h: float, tall: bool) -> Array:
	var K := MeshKit
	var p: Array = []
	var along_x: bool = seg[2] > seg[3]
	var white := Color("cdc2a9") if _poor() else Color("f2ede1")      # (old lime until it is built properly)
	if along_x:
		var x0: float = seg[0] - seg[2] * 0.5
		var x1: float = seg[0] + seg[2] * 0.5
		if tall:        # north wall: whitewash on its south face
			var i0 := maxf(x0, -size.x * 0.5)
			var i1 := minf(x1, size.x * 0.5)
			p.append(K.box(Vector3(i1 - i0, h - 0.3, 0.04), Vector3((i0 + i1) * 0.5, 0.3 + (h - 0.3) * 0.5, seg[1] + WALL * 0.5 + 0.01), white))
		else:           # south wall: stone outside, whitewash inside
			p.append_array(stone_face(true, x0, x1, seg[1] + WALL * 0.5 + 0.012, 0.0, h, 3 + int(x0)))
			p.append(K.box(Vector3(seg[2] - 0.02, h - 0.3, 0.04), Vector3(seg[0], 0.3 + (h - 0.3) * 0.5, seg[1] - WALL * 0.5 - 0.01), white))
	else:
		var z0: float = seg[1] - seg[3] * 0.5
		var z1: float = seg[1] + seg[3] * 0.5
		if tall:        # west wall: whitewash on its east face
			p.append(K.box(Vector3(0.04, h - 0.3, size.y), Vector3(seg[0] + WALL * 0.5 + 0.01, 0.3 + (h - 0.3) * 0.5, 0), white))
		else:           # east wall
			p.append_array(stone_face(false, z0 - (WALL if z0 < -size.y * 0.5 + 0.01 else 0.0), z1 + (WALL if z1 > size.y * 0.5 - 0.01 else 0.0),
				seg[0] + WALL * 0.5 + 0.012, 0.0, h, 11 + int(z0)))
			p.append(K.box(Vector3(0.04, h - 0.3, seg[3] - 0.02), Vector3(seg[0] - WALL * 0.5 - 0.01, 0.3 + (h - 0.3) * 0.5, seg[1]), white))
	return p


## Play-test 6: the Seed Hut. Planks on the floor; sacks and a barrel of seed
## by the door, a rack of tools in the corner. The seed counters themselves
## are SeedStall nodes along the north wall.
func _seed_hut_parts() -> Array:
	var K := MeshKit
	var p: Array = []
	var x := -size.x * 0.5 + 0.35
	while x < size.x * 0.5 - 0.1:
		p.append(K.box(Vector3(0.03, 0.012, size.y - 0.3), Vector3(x, 0.046, 0), Color("a57f4e")))
		x += 0.7
	var s := size.y * 0.5
	var ex := size.x * 0.5
	# Sacks of seed and a barrel in the north-west corner, between the two
	# rows of counters (play-test 20: they stood by the door, where the
	# upgrades pad now lies, out of the way).
	var cx := -ex + 0.5
	var cz := -s + 0.45
	for sk: Array in [[cx + 0.7, cz, Furniture.BURLAP], [cx, cz + 0.65, Furniture.BURLAP_D], [cx + 0.7, cz + 0.7, Furniture.BURLAP]]:
		var col: Color = sk[2]
		p.append(K.sph(0.5, Vector3(sk[0], 0.3, sk[1]), col, Vector3(0.62, 0.62, 0.62)))
		p.append(K.box(Vector3(0.16, 0.07, 0.24), Vector3(sk[0], 0.62, sk[1]), col.darkened(0.2)))
	p.append(K.sph(0.5, Vector3(cx + 0.4, 0.78, cz + 0.4), Furniture.BURLAP, Vector3(0.58, 0.55, 0.62), Vector3(0, 20, 0)))
	var b := Vector3(cx + 0.05, 0, cz + 0.02)
	p.append(K.cyl(0.36, 0.3, 0.8, b + Vector3(0, 0.4, 0), Models.WOOD, Vector3.ZERO, 10))
	p.append(K.cyl(0.38, 0.38, 0.06, b + Vector3(0, 0.25, 0), Models.DARK, Vector3.ZERO, 10))
	p.append(K.cyl(0.38, 0.38, 0.06, b + Vector3(0, 0.62, 0), Models.DARK, Vector3.ZERO, 10))
	p.append(K.cyl(0.33, 0.33, 0.04, b + Vector3(0, 0.8, 0), Color("e0c98a"), Vector3.ZERO, 10))
	# A rack of tools on the east wall: a rake, a hoe and a spade.
	p.append(K.box(Vector3(0.1, 0.08, 1.3), Vector3(ex - 0.08, 1.35, -0.55), Models.WOOD_D))
	for i in 3:
		var tz := -1.0 + i * 0.45
		p.append(K.cyl(0.03, 0.03, 1.5, Vector3(ex - 0.15, 0.78, tz), Models.WOOD_L, Vector3(0, 0, 6), 6))
		p.append(K.box(Vector3(0.04, 0.16 if i != 2 else 0.3, 0.3), Vector3(ex - 0.23, 0.1 if i != 2 else 0.16, tz), Models.GREY))
	return p


## Play-test 6: what stands in each room of the Farmhouse.
func _room_parts() -> Array:
	match room:
		"loom":
			return _cottage_parts()
		"caldo":
			return _caldo_room_parts()
		"kitchen":
			return _kitchen_parts()
		"bakehouse":
			return _bakehouse_parts()
	return []


## Flagstones over the whole floor.
func _flagstones() -> Array:
	var p: Array = []
	var cols := maxi(1, int(size.x / 0.95))
	var rows := maxi(1, int(size.y / 0.95))
	var tw := size.x / cols
	var td := size.y / rows
	for i in cols:
		for j in rows:
			p.append(MeshKit.box(Vector3(tw - 0.04, 0.02, td - 0.04), Vector3(-size.x * 0.5 + (i + 0.5) * tw, 0.045, -size.y * 0.5 + (j + 0.5) * td),
				ModelsV2.GRANITE[(i * 3 + j * 5 + (i * j) % 3) % 4]))
	return p


## A window in the tall north wall, seen from inside.
func _back_window(x: float) -> Array:
	var K := MeshKit
	var n := -size.y * 0.5
	return [K.box(Vector3(0.9, 0.8, 0.05), Vector3(x, 2.0, n + 0.04), Color("9fc6d9")),
		K.box(Vector3(1.04, 0.08, 0.12), Vector3(x, 1.56, n + 0.07), ModelsV2.GRANITE_L),
		K.box(Vector3(0.05, 0.78, 0.06), Vector3(x, 2.0, n + 0.05), Models.WOOD_D),
		K.box(Vector3(0.88, 0.05, 0.06), Vector3(x, 2.0, n + 0.05), Models.WOOD_D)]


## The old cottage. Play-test 7: no bed any more; the Loom stands in it (its
## own node; play-test 22: against the north wall, it stood in the middle), with the hearth the farmer cooked on before the house
## had a kitchen, a spinning wheel, baskets of wool and a shelf of cloth.
func _cottage_parts() -> Array:
	var K := MeshKit
	var M := ModelsV2
	var p: Array = []
	var n := -size.y * 0.5
	var wx := -size.x * 0.5
	var ex := size.x * 0.5
	# Boards.
	var boards := int(size.x / 0.32)
	for i in boards:
		p.append(K.box(Vector3(size.x / boards - 0.02, 0.02, size.y), Vector3(wx + (i + 0.5) * size.x / boards, 0.045, 0), Color("b98a55") if i % 2 == 0 else Color("a97b48")))
	# The hearth in the north-east corner: a raised stone floor, the fire, a
	# pot on its chain and a hood that goes up into the chimney.
	var h := Vector3(ex - 0.95, 0, n + 0.6)
	p.append(K.box(Vector3(1.8, 0.35, 1.2), h + Vector3(0, 0.175, 0), M.GRANITE[1]))
	p.append(K.box(Vector3(1.86, 0.06, 1.26), h + Vector3(0, 0.37, 0), M.GRANITE_L))
	for k in 3:
		p.append(K.cyl(0.06, 0.06, 0.6, h + Vector3(-0.15 + k * 0.15, 0.45, 0.05), Models.WOOD_D, Vector3(0, k * 50.0, 90), 6))
	p.append(K.sph(0.5, h + Vector3(0, 0.5, 0.05), Color("f28b30"), Vector3(0.5, 0.3, 0.4)))
	p.append(K.sph(0.5, h + Vector3(0, 0.58, 0.05), Color("ffd166"), Vector3(0.28, 0.22, 0.22)))
	p.append(K.cyl(0.24, 0.18, 0.32, h + Vector3(0, 0.95, 0.05), Models.DARK, Vector3.ZERO, 10))
	p.append(K.box(Vector3(0.02, 0.7, 0.02), h + Vector3(0, 1.45, 0.05), Models.DARK))
	p.append(K.box(Vector3(1.9, 0.12, 1.0), h + Vector3(0, 2.0, -0.1), M.GRANITE_L))
	p.append(K.cyl(0.55, 0.85, 0.7, h + Vector3(0, 2.4, -0.15), M.GRANITE[2], Vector3.ZERO, 4))
	# A spinning wheel in the north-west corner, a stool beside it.
	var sw := Vector3(wx + 1.1, 0, n + 0.55)
	p.append(K.box(Vector3(0.9, 0.08, 0.26), sw + Vector3(0, 0.36, 0), Models.WOOD_D, Vector3(0, 0, -8)))
	for lx: float in [-0.35, 0.3]:
		p.append(K.box(Vector3(0.06, 0.36, 0.06), sw + Vector3(lx, 0.18, 0.08), Models.WOOD_D))
		p.append(K.box(Vector3(0.06, 0.36, 0.06), sw + Vector3(lx, 0.18, -0.08), Models.WOOD_D))
	p.append(K.cyl(0.36, 0.36, 0.05, sw + Vector3(0.2, 0.86, 0), Models.WOOD, Vector3(90, 0, 0), 14))
	p.append(K.cyl(0.29, 0.29, 0.06, sw + Vector3(0.2, 0.86, 0), Models.WOOD_L, Vector3(90, 0, 0), 14))
	for b in 2:
		p.append(K.box(Vector3(0.05, 0.55, 0.05), sw + Vector3(0.2 + (b - 0.5) * 0.12, 0.62, 0), Models.WOOD_D))
	p.append(K.cyl(0.04, 0.04, 0.5, sw + Vector3(-0.3, 0.72, 0), Models.WOOD_D, Vector3.ZERO, 6))
	p.append(K.sph(0.11, sw + Vector3(-0.3, 1.02, 0), ModelsV2.WOOL))
	p.append(K.cyl(0.17, 0.17, 0.42, sw + Vector3(-0.2, 0.21, 0.55), Models.WOOD, Vector3.ZERO, 8))
	# Baskets of wool in the south-east corner.
	var bk := Vector3(ex - 0.55, 0, size.y * 0.5 - 0.55)
	for k in 2:
		var bp := bk + Vector3(-0.15 + k * 0.3, 0, -0.15 + k * 0.25)
		p.append(K.cyl(0.24, 0.2, 0.34, bp + Vector3(0, 0.17, 0), Color("b08a52"), Vector3.ZERO, 10))
		p.append(K.sph(0.22, bp + Vector3(0, 0.36, 0), ModelsV2.WOOL if k == 0 else Color("e9dccb"), Vector3(1, 0.6, 1)))
	# A shelf of folded cloth on the west wall.
	p.append(K.box(Vector3(0.3, 0.05, 1.4), Vector3(wx + 0.17, 1.55, 1.0), Models.WOOD))
	for k in 3:
		for j in 2:
			p.append(K.box(Vector3(0.26, 0.09, 0.4), Vector3(wx + 0.17, 1.62 + j * 0.1, 0.5 + k * 0.48),
				[Color("e9dccb"), Color("7b5ea7"), Color("c94f43")][(k + j) % 3]))
	# (play-test 22: the Loom stands against this wall, x -2.25 to -0.15: the
	# window moved from behind it to between it and the hearth)
	p.append_array(_back_window(wx + 5.0))
	return p


## Play-test 7: the Caldo Room, the square's fourth corner (the old garden): the
## Caldo Pot's stove against the Bakehouse's wall, a cupboard of clay pots by
## the kale's tray and a table where the bowls are filled (play-test 24: it was
## the Jam Room).
func _caldo_room_parts() -> Array:
	var K := MeshKit
	var p: Array = _flagstones()
	var n := -size.y * 0.5
	var s := size.y * 0.5
	# A low cupboard of clay pots against the north wall, west of the stove (the
	# Bakehouse's wall is low on this side).
	var cb := Vector3(-4.3, 0, n + 0.3)
	p.append(K.box(Vector3(1.6, 0.78, 0.5), cb + Vector3(0, 0.39, 0), Models.WOOD_D))
	p.append(K.box(Vector3(1.7, 0.06, 0.56), cb + Vector3(0, 0.81, 0), Models.WOOD))
	for dx: float in [-0.4, 0.4]:
		p.append(K.box(Vector3(0.7, 0.6, 0.03), cb + Vector3(dx, 0.4, 0.26), Models.WOOD))
		p.append(K.sph(0.035, cb + Vector3(dx + (0.25 if dx < 0.0 else -0.25), 0.45, 0.29), Models.GOLD))
	for k in 5:
		var jc: Color = [Models.CLAY, Color("c98a4b"), Models.CLAY_D][k % 3]
		p.append(K.cyl(0.08, 0.08, 0.17, cb + Vector3(-0.6 + k * 0.3, 0.93, -0.05 + (k % 2) * 0.1), jc, Vector3.ZERO, 8))
		p.append(K.cyl(0.085, 0.085, 0.04, cb + Vector3(-0.6 + k * 0.3, 1.03, -0.05 + (k % 2) * 0.1), Color("f3ecdc"), Vector3.ZERO, 8))
	# The table by the south wall: bowls for the caldo and a bowl of kale.
	var t := Vector3(0.6, 0, s - 0.55)
	p.append(K.box(Vector3(1.6, 0.08, 0.7), t + Vector3(0, 0.78, 0), Models.WOOD))
	for lx: float in [-0.7, 0.7]:
		for lz: float in [-0.27, 0.27]:
			p.append(K.box(Vector3(0.08, 0.74, 0.08), t + Vector3(lx, 0.37, lz), Models.WOOD_D))
	for k in 4:
		p.append(K.cyl(0.08, 0.08, 0.17, t + Vector3(-0.55 + k * 0.22, 0.91, -0.1), Models.CLAY if k % 2 == 0 else Color("f3ecdc"), Vector3.ZERO, 8))
	p.append(K.cyl(0.2, 0.13, 0.12, t + Vector3(0.45, 0.88, 0.05), Color("f3ecdc"), Vector3.ZERO, 10))
	for k in 5:
		p.append(K.sph(0.07, t + Vector3(0.38 + (k % 3) * 0.07, 0.97, (0.09 if k >= 3 else 0.0)), [Models.KALE, Models.KALE_L, Models.KALE_D][k % 3] as Color, Vector3(1.2, 0.5, 1.0)))
	# Sacks of white beans under it.
	for k in 2:
		p.append(K.sph(0.24, t + Vector3(-0.35 + k * 0.5, 0.2, 0.05), Color("efe6d0"), Vector3(1, 0.85, 0.8)))
	return p


## The Farmhouse Kitchen, built onto the cottage's south side: the Sauce
## Kitchen's range stands against the north wall (play-test 7); a dresser, a
## table with a bench, copper pans and strings of peppers.
func _kitchen_parts() -> Array:
	var K := MeshKit
	var p: Array = _flagstones()
	var n := -size.y * 0.5
	var wx := -size.x * 0.5
	# The dresser on the west wall, plates on its shelves.
	var dr := Vector3(wx + 0.35, 0, 1.2)
	p.append(K.box(Vector3(0.5, 0.9, 1.4), dr + Vector3(0, 0.45, 0), Models.WOOD_D))
	p.append(K.box(Vector3(0.56, 0.06, 1.5), dr + Vector3(0, 0.93, 0), Models.WOOD))
	p.append(K.box(Vector3(0.1, 1.1, 1.4), dr + Vector3(-0.2, 1.5, 0), Models.WOOD_D))
	for sy: float in [1.35, 1.8]:
		p.append(K.box(Vector3(0.26, 0.05, 1.4), dr + Vector3(-0.08, sy, 0), Models.WOOD))
		for k in 3:
			p.append(K.cyl(0.14, 0.14, 0.03, dr + Vector3(-0.1, sy + 0.17, -0.45 + k * 0.45), Color("f3ecdc") if k % 2 == 0 else Color("9fc6d9"), Vector3(0, 0, 80), 10))
	# The table and its bench, with bowls and a jug.
	var t := Vector3(-2.4, 0, 2.05)
	p.append(K.box(Vector3(1.1, 0.08, 0.7), t + Vector3(0, 0.78, 0), Models.WOOD))
	for lx: float in [-0.46, 0.46]:
		for lz: float in [-0.27, 0.27]:
			p.append(K.box(Vector3(0.08, 0.74, 0.08), t + Vector3(lx, 0.37, lz), Models.WOOD_D))
	p.append(K.box(Vector3(1.0, 0.07, 0.26), t + Vector3(0, 0.45, -0.6), Models.WOOD))
	for lx2: float in [-0.4, 0.4]:
		p.append(K.box(Vector3(0.07, 0.42, 0.22), t + Vector3(lx2, 0.21, -0.6), Models.WOOD_D))
	p.append(K.cyl(0.13, 0.08, 0.08, t + Vector3(-0.3, 0.86, -0.1), Color("f3ecdc"), Vector3.ZERO, 10))
	p.append(K.cyl(0.13, 0.08, 0.08, t + Vector3(0.25, 0.86, 0.12), Color("f3ecdc"), Vector3.ZERO, 10))
	p.append(K.cyl(0.08, 0.11, 0.26, t + Vector3(0.05, 0.95, -0.15), Color("b5523b"), Vector3.ZERO, 10))
	# Copper pans on the west wall by the range, peppers drying past the dresser.
	for k in 4:
		p.append(K.cyl(0.17 - k * 0.02, 0.17 - k * 0.02, 0.05, Vector3(wx + 0.07, 2.0, n + 0.5 + k * 0.5), Color("c8743a"), Vector3(0, 0, 90), 10))
	for i in 6:
		p.append(K.sph(0.5, Vector3(wx + 0.12, 2.1 - i * 0.14, 2.25), Color("c94f43"), Vector3(0.09, 0.16, 0.09)))
	return p


## The Bakehouse, the L's other arm: the Bakery's oven in the middle, a shelf
## of loaves and the bakers' peels on the north wall.
func _bakehouse_parts() -> Array:
	var K := MeshKit
	var p: Array = _flagstones()
	var n := -size.y * 0.5
	# (play-test 22: the oven stands against this wall, x -0.85 to 1.45: the
	# second window moved from behind it to between it and the back door)
	for x: float in [-2.2, 2.45]:
		p.append_array(_back_window(x))
	# A shelf of loaves over the trays, peels hanging under it.
	var sx := -3.9
	p.append(K.box(Vector3(2.0, 0.06, 0.3), Vector3(sx, 1.6, n + 0.18), Models.WOOD))
	for k in 5:
		p.append(K.sph(0.5, Vector3(sx - 0.8 + k * 0.4, 1.72, n + 0.2), Color("d9a55a"), Vector3(0.32, 0.18, 0.22)))
	for k in 3:
		var px := sx - 0.6 + k * 0.6
		p.append(K.box(Vector3(0.05, 1.1, 0.03), Vector3(px, 0.95, n + 0.08), Models.WOOD_L))
		p.append(K.box(Vector3(0.32, 0.34, 0.025), Vector3(px, 0.35, n + 0.08), Models.WOOD_L))
	return p


## The Farmhouse from outside: before its restoration low houses under old
## patched roofs; restored, an upper floor under new tiles on the cottage and
## the Bakehouse; then a second chimney. (Play-test 10: no glazed galería: the
## back range is two storeys, the front wings one, under a lean-to.)
## Play-test 6: one wing of the house (see `room`); the Kitchen, the L's leg,
## has its ridge along z (_leg_roof_parts).
func _farmhouse_roof_parts() -> Array:
	if roof_along_z:
		return _leg_roof_parts()
	var K := MeshKit
	var M := ModelsV2
	var state := _house_state()
	var up := UPPER if state >= 1 and upper_floor else 0.0
	var eave := back_height + up + 0.05
	var half := size.y * 0.5 + WALL + 0.35
	var rise := 1.7
	var tile: Color = M.URALITA if state >= 1 else M.URALITA_OLD
	var tile_d: Color = M.URALITA_D if state >= 1 else M.URALITA_OLD_D
	if house_tiled():
		tile = M.TILE
		tile_d = M.TILE_D
	var wo := "w" in wall_off
	var x0 := -size.x * 0.5 - (0.0 if wo else WALL)     # the west face (a neighbour's wall when it has none)
	var ex := size.x * 0.5 + WALL                       # the east face
	var r0 := x0 + roof_trim_w if wo else x0 - 0.3
	var r1 := ex + 0.3
	var out: Array = M.gable_roof(r1 - r0, half, eave, rise, Vector3((r0 + r1) * 0.5, 0, 0), tile, tile_d, false, 6, M.GRANITE_L)
	var od := size.y + WALL * 2.0
	# The attic and the gables.
	out.append(M.prism(ex - x0 - 0.06, od, rise * (od * 0.5) / half - 0.04, Vector3((x0 + ex) * 0.5, eave - 0.02, 0), M.GRANITE[1]))
	var sz := size.y * 0.5 + WALL          # the south face
	var door_h := minf(2.3, back_height - 0.3)
	# South face, ground floor: stone either side of the door and over it.
	var spans: Array = [Vector2(x0, ex)]
	if door_width > 0.0:
		spans = [Vector2(x0, door_x - door_width * 0.5), Vector2(door_x + door_width * 0.5, ex)]
	for span: Vector2 in spans:
		if span.y - span.x < 0.05:
			continue
		out.append(K.box(Vector3(span.y - span.x, back_height - front_height, WALL), Vector3((span.x + span.y) * 0.5, (back_height + front_height) * 0.5, sz - WALL * 0.5), Rubble.JOINT))
		out.append_array(stone_face(true, span.x, span.y, sz + 0.012, front_height, back_height, 23 + int(span.x)))
	if door_width > 0.0:
		out.append(K.box(Vector3(door_width, back_height - door_h, WALL), Vector3(door_x, (back_height + door_h) * 0.5, sz - WALL * 0.5), Rubble.JOINT))
		out.append(K.box(Vector3(door_width + 0.5, 0.3, 0.12), Vector3(door_x, door_h + 0.15, sz + 0.03), M.GRANITE_L))        # lintel
		out.append_array(stone_face(true, door_x - door_width * 0.5, door_x + door_width * 0.5, sz + 0.012, door_h + 0.3, back_height, 29))
		for side: float in [-1.0, 1.0]:      # door jambs
			out.append(K.box(Vector3(0.2, door_h - front_height, 0.12), Vector3(door_x + side * (door_width * 0.5 + 0.07), (door_h + front_height) * 0.5, sz + 0.03), M.GRANITE_L))
		# The door stands open: two leaves folded back against the wall.
		for side: float in [-1.0, 1.0]:
			out.append(K.box(Vector3(door_width * 0.4, door_h - front_height, 0.07), Vector3(door_x + side * (door_width * 0.8), (door_h + front_height) * 0.5, sz + 0.08), M.WOOD_SHUTTER))
	# East face, ground floor (with its door).
	if not "e" in wall_off:
		var ex_w := ex - WALL * 0.5
		if east_door_width > 0.0:
			for span: Vector2 in [Vector2(-sz, east_door_z - east_door_width * 0.5), Vector2(east_door_z + east_door_width * 0.5, sz)]:
				out.append(K.box(Vector3(WALL + PROUD * 2.0, back_height - front_height, span.y - span.x), Vector3(ex_w + PROUD, (back_height + front_height) * 0.5, (span.x + span.y) * 0.5), Rubble.JOINT))
				out.append_array(stone_face(false, span.x, span.y, ex + 0.012, front_height, back_height, 37 + int(span.x)))
			out.append(K.box(Vector3(WALL + PROUD * 2.0, back_height - door_h, east_door_width), Vector3(ex_w + PROUD, (back_height + door_h) * 0.5, east_door_z), Rubble.JOINT))
			out.append(K.box(Vector3(0.12, 0.3, east_door_width + 0.5), Vector3(ex + 0.03, door_h + 0.15, east_door_z), M.GRANITE_L))
			out.append_array(stone_face(false, east_door_z - east_door_width * 0.5, east_door_z + east_door_width * 0.5, ex + 0.012, door_h + 0.3, back_height, 41))
		else:
			out.append(K.box(Vector3(WALL + PROUD * 2.0, back_height - front_height, od), Vector3(ex_w + PROUD, (back_height + front_height) * 0.5, 0), Rubble.JOINT))
			out.append_array(stone_face(false, -sz, sz, ex + 0.012, front_height, back_height, 37))
		out.append_array(Rubble.quoins(ex, sz, 1.0, 1.0, 0.0, eave - 0.05))
	# Ground-floor windows on the south face.
	var k := -size.x * 0.5 + 1.3
	while k <= size.x * 0.5 - 1.0:
		if door_width <= 0.0 or absf(k - door_x) > door_width * 0.5 + 1.3:
			out.append_array(M.window(Vector3(k, 1.75, sz + 0.03), 0.8, 0.8, false, 1.0, M.WOOD_SHUTTER, state >= 2))
		k += 2.9
	# Upper floor.
	if up > 0.0:
		var y0 := back_height
		var y1 := back_height + up + 0.05
		var ow := ex - x0
		var cx := (x0 + ex) * 0.5
		out.append(K.box(Vector3(ow, up + 0.05, WALL + PROUD * 2.0), Vector3(cx, (y0 + y1) * 0.5, sz - WALL * 0.5 + PROUD), Rubble.JOINT))
		out.append(K.box(Vector3(ow, up + 0.05, WALL), Vector3(cx, (y0 + y1) * 0.5, -sz + WALL * 0.5), M.GRANITE[1]))
		if not "e" in wall_off:
			out.append(K.box(Vector3(WALL + PROUD * 2.0, up + 0.05, od + PROUD * 4.0), Vector3(ex - WALL * 0.5 + PROUD, (y0 + y1) * 0.5, 0), Rubble.JOINT))
			out.append_array(stone_face(false, -sz, sz, ex + 0.012, y0, y1, 59))
			out.append(K.box(Vector3(0.1, 0.1, od + 0.1), Vector3(ex + 0.04, y0, 0), M.GRANITE_L))
		if not wo:
			out.append(K.box(Vector3(WALL, up + 0.05, od), Vector3(x0 + WALL * 0.5, (y0 + y1) * 0.5, 0), M.GRANITE[1]))
		out.append_array(stone_face(true, x0, ex, sz + 0.012, y0, y1, 53))
		out.append(K.box(Vector3(ow + 0.1, 0.1, 0.1), Vector3(cx, y0, sz + 0.04), M.GRANITE_L))             # string course
		# (play-test 10: no glazed galería any more)
		k = -size.x * 0.5 + 1.3
		while k <= size.x * 0.5 - 1.0:
			out.append_array(M.window(Vector3(k, y0 + up * 0.52, sz + 0.03), 0.7, 0.7, false, 1.0, M.WOOD_SHUTTER, false))
			k += 2.9
		if not "e" in wall_off:
			out.append_array(M.window(Vector3(ex + 0.03, y0 + up * 0.52, -1.3), 0.7, 0.7, true, 1.0, M.WOOD_SHUTTER, false))
			out.append_array(M.window(Vector3(ex + 0.03, y0 + up * 0.52, 1.3), 0.7, 0.7, true, 1.0, M.WOOD_SHUTTER, false))
	# Chimneys: over the cottage's hearth, over the Bakehouse's oven (and, with
	# the pantry stage, a second one at the Bakehouse's east end).
	var chimneys: Array = []
	if room == "loom":
		chimneys.append(Vector3(size.x * 0.5 - 0.95, 0, -size.y * 0.5 + 0.45))
	elif room == "bakehouse":
		chimneys.append(Vector3(OVEN_FLUE.x, 0, OVEN_FLUE.y))
		if state >= 3:
			chimneys.append(Vector3(size.x * 0.5 - 1.2, 0, -1.8))
	for cpos: Vector3 in chimneys:
		out.append_array(_chimney(cpos, eave, rise, half, state >= 1))
	if state == 0:
		# The old roof: tarpaulins and bare patches where tiles have slipped.
		var ang := atan2(rise, half)
		for patch: Array in [[-0.31, 0.35, Color("5d6b78"), 1.5], [-0.03, 0.62, Color("4a3a2e"), 1.0], [0.18, 0.3, Color("4a3a2e"), 0.8], [0.4, 0.55, Color("7d8a5a"), 1.3]]:
			var tz: float = patch[1] * half
			out.append(K.box(Vector3(minf(patch[3], size.x * 0.25), 0.05, 1.1), Vector3(float(patch[0]) * size.x, eave + rise * (1.0 - patch[1]) + 0.2, tz), patch[2], Vector3(rad_to_deg(ang), 0, 0)))
	return out


## A granite chimney standing on the roof at `cpos` (x, z), up past the ridge.
func _chimney(cpos: Vector3, eave: float, rise: float, half: float, restored: bool) -> Array:
	var K := MeshKit
	var M := ModelsV2
	var out: Array = []
	var base_y := eave + rise * (1.0 - absf(cpos.z) / half)
	var top_y := eave + rise + 0.75
	var cw := 0.7 if restored else 0.55
	out.append(K.box(Vector3(cw, top_y - base_y + 0.4, cw), Vector3(cpos.x, (top_y + base_y - 0.4) * 0.5, cpos.z), M.GRANITE[2]))
	out.append(K.box(Vector3(cw + 0.2, 0.1, cw + 0.2), Vector3(cpos.x, top_y + 0.05, cpos.z), M.GRANITE_JOINT))
	for cx: float in [-0.2, 0.2]:
		out.append(K.box(Vector3(0.1, 0.2, cw), Vector3(cpos.x + cx, top_y + 0.2, cpos.z), M.GRANITE[3]))
	out.append(K.box(Vector3(cw + 0.3, 0.07, cw + 0.3), Vector3(cpos.x, top_y + 0.33, cpos.z), M.GRANITE_L))
	return out


## Play-test 10: the Farmhouse's front wings (the Kitchen and the Caldo Room)
## are one storey under a single lean-to roof that falls to the road: one
## plane from under the back range's eaves down to their south walls (the two
## gables side by side made a W). Both wings use the same heights, so their
## roofs meet in one plane; the Kitchen leaves its east end bare once the Caldo
## Room is built against it (see _roof_key).
const LEAN_HIGH := 3.25         # the roof's underside where it meets the back range's wall


## The roof of one front wing.
func _leg_roof_parts() -> Array:
	var K := MeshKit
	var M := ModelsV2
	var state := _house_state()
	var tile: Color = M.URALITA if state >= 1 else M.URALITA_OLD
	var tile_d: Color = M.URALITA_D if state >= 1 else M.URALITA_OLD_D
	if house_tiled():
		tile = M.TILE
		tile_d = M.TILE_D
	var nz := -size.y * 0.5               # the back range's south face
	var sz := size.y * 0.5 + WALL         # the south face
	var ex := size.x * 0.5 + WALL
	var wx := -size.x * 0.5 if "w" in wall_off else -ex
	var low := back_height + 0.05         # the roof's underside on the south wall
	var tan_a := (LEAN_HIGH - low) / (sz - nz)
	var ang := atan(tan_a)
	var under := func(z: float) -> float: return low + (sz - z) * tan_a
	# The roof's ends: the Kitchen's east end stops at its wall when the Caldo
	# Room continues the plane; the Caldo Room starts at that wall.
	var joined := room == "kitchen" and GameState.is_unlocked(&"house_caldo_room")
	var r0 := wx if "w" in wall_off else wx - 0.3
	var r1 := ex if joined else ex + 0.3
	var z0 := nz - 0.35                   # tucked under the back range's eaves
	var z1 := sz + 0.35
	var t := 0.14
	var slope := (z1 - z0) / cos(ang)
	var nrm := Vector3(0, cos(ang), sin(ang))
	var mid_z := (z0 + z1) * 0.5
	var at := func(z: float, off: float) -> Vector3: return Vector3((r0 + r1) * 0.5, under.call(z), z) + nrm * off
	var out: Array = []
	out.append(K.box(Vector3(r1 - r0, t, slope), at.call(mid_z, t * 0.5), tile, Vector3(rad_to_deg(ang), 0, 0)))
	# (play-test 22: uralita: ribs down the slope and one lap line across it)
	var ribs := maxi(3, int(round((r1 - r0) / M.SHEET_RIB)))
	for i in ribs:
		var rx := r0 + (i + 0.5) * (r1 - r0) / ribs
		out.append(K.box(Vector3(0.13, 0.05, slope + 0.04), Vector3(rx, 0, 0) + (at.call(mid_z, t + 0.012) as Vector3) * Vector3(0, 1, 1), tile_d, Vector3(rad_to_deg(ang), 0, 0)))
	out.append(K.box(Vector3(r1 - r0 + 0.02, 0.03, 0.07), at.call(mid_z, t + 0.045), tile_d.darkened(0.12), Vector3(rad_to_deg(ang), 0, 0)))
	# The flashing where the roof meets the back range, and the gutter board on the low edge.
	out.append(K.box(Vector3(r1 - r0, 0.1, 0.24), at.call(z0 + 0.12, t + 0.04), M.GRANITE_L, Vector3(rad_to_deg(ang), 0, 0)))
	out.append(K.box(Vector3(r1 - r0 + 0.04, 0.2, 0.08), Vector3((r0 + r1) * 0.5, under.call(z1) + 0.02, z1 + 0.02), Models.WHITE))
	# Barge boards on the open ends.
	var ends: Array = []
	if not "w" in wall_off:
		ends.append(r0 - 0.035)
	if not joined:
		ends.append(r1 + 0.035)
	for xe: float in ends:
		out.append(K.box(Vector3(0.07, t + 0.1, slope), Vector3(xe, under.call(mid_z) + t * 0.5 - 0.02, mid_z), Models.WHITE, Vector3(rad_to_deg(ang), 0, 0)))
	# The space under the roof: one wedge over the whole wing (its walls end
	# at back_height; this fills them up to the slope).
	var wedge_h := LEAN_HIGH - back_height - 0.02
	var wedge := K.prism(Vector3(sz - nz - 0.06, wedge_h, ex - wx - 0.06), Vector3((wx + ex) * 0.5, back_height + wedge_h * 0.5, (sz + nz) * 0.5), M.GRANITE[1], Vector3(0, 90, 0))
	wedge["ltr"] = 1.0
	out.append(wedge)
	# The south face: stone from the low wall up to the eaves.
	var gz := sz - WALL * 0.5
	out.append(K.box(Vector3(ex - wx, back_height - front_height, WALL), Vector3((wx + ex) * 0.5, (back_height + front_height) * 0.5, gz), Rubble.JOINT))
	out.append_array(stone_face(true, wx, ex, sz + 0.012, front_height, back_height, 67))
	var mx := (wx + ex) * 0.5
	for wpos: float in ([-1.4] if room == "kitchen" else [mx - 2.6, mx + 2.6]):
		out.append_array(M.window(Vector3(wpos, 1.5, sz + 0.03), 0.8, 0.8, false, 1.0, M.WOOD_SHUTTER, state >= 2))
	out.append_array(Rubble.quoins(ex, sz, 1.0, 1.0, 0.0, back_height))
	if room == "kitchen":
		# The range's chimney: up from its hood against the north wall, out
		# through the roof (play-test 7: the range left the middle).
		var cx := RANGE_X
		var cz := nz + 0.32
		var base := back_height - 0.1
		var top: float = under.call(cz) + 1.1
		out.append(K.box(Vector3(0.95, top - base, 0.6), Vector3(cx, (top + base) * 0.5, cz), Rubble.JOINT))
		out.append_array(Rubble.face(true, cx - 0.47, cx + 0.47, cz + 0.3, base, top, 73, 1.0, 0.8))
		out.append(K.box(Vector3(1.1, 0.1, 0.75), Vector3(cx, top + 0.05, cz), M.GRANITE_L))
		for dx: float in [-0.25, 0.25]:
			out.append(K.box(Vector3(0.12, 0.22, 0.6), Vector3(cx + dx, top + 0.21, cz), M.GRANITE[3]))
		out.append(K.box(Vector3(1.2, 0.07, 0.85), Vector3(cx, top + 0.35, cz), M.GRANITE_L))
	# The east face with its door onto the garden.
	var door_h := minf(2.1, back_height - 0.25)
	var ew := ex - WALL * 0.5
	if east_door_width > 0.0:
		for span: Vector2 in [Vector2(nz, east_door_z - east_door_width * 0.5), Vector2(east_door_z + east_door_width * 0.5, sz)]:
			out.append(K.box(Vector3(WALL + PROUD * 2.0, back_height - front_height, span.y - span.x), Vector3(ew + PROUD, (back_height + front_height) * 0.5, (span.x + span.y) * 0.5), Rubble.JOINT))
			out.append_array(stone_face(false, span.x, span.y, ex + 0.012, front_height, back_height, 79 + int(span.x)))
		out.append(K.box(Vector3(WALL + PROUD * 2.0, back_height - door_h, east_door_width), Vector3(ew + PROUD, (back_height + door_h) * 0.5, east_door_z), Rubble.JOINT))
		out.append(K.box(Vector3(0.12, 0.3, east_door_width + 0.5), Vector3(ex + 0.03, door_h + 0.15, east_door_z), M.GRANITE_L))
	if state == 0:
		# The old roof: a tarpaulin over a patch where tiles have slipped.
		var pz := lerpf(z0, z1, 0.55)
		out.append(K.box(Vector3(1.1, 0.05, 1.3), Vector3(mx + (r1 - r0) * 0.2, under.call(pz) + t + 0.05, pz), Color("5d6b78"), Vector3(rad_to_deg(ang), 0, 0)))
	return out


func _roof_parts() -> Array:
	if style == "farmhouse":
		return _farmhouse_roof_parts()
	var c := _colours()
	if _ruin():
		# Play-test 22: the Seed Hut's ruin is open to the sky (its lean-to of
		# its own read as a roof too small for the hut, and hid the counters).
		if style == "seed_shed":
			return []
		var hw := size.x * 0.5
		var hd := size.y * 0.5
		return BuildingLook.lean_to(AABB(Vector3(-hw, 0, -hd), Vector3(hw * 2.0, back_height + 0.8, hd * 2.0)))
	var y := back_height + 0.05
	# Ridge along x (the long side).
	var blocks := style == "barn"
	var out: Array = ModelsV2.gable_roof(size.x + WALL * 2.0 + 0.5, size.y * 0.5 + WALL + 0.35, y, 1.3, Vector3.ZERO, c["roof"], c["roof_d"], false, 5,
		ModelsV2.BLOCK_L if blocks else Models.WHITE)
	# The front walls are low: from outside, the wall goes on up to the roof,
	# with the door openings left open (a lintel over each).
	var K := MeshKit
	var fh := back_height - front_height
	var fy := front_height + fh * 0.5
	var fz := size.y * 0.5 + WALL + 0.02
	var door_h := minf(2.3, back_height - 0.3)
	var sx0 := -size.x * 0.5 - WALL
	var sx1 := size.x * 0.5 + WALL
	for span: Vector2 in [Vector2(sx0, door_x - door_width * 0.5), Vector2(door_x + door_width * 0.5, sx1)]:
		if span.y - span.x > 0.05:
			out.append(K.box(Vector3(span.y - span.x, fh, WALL), Vector3((span.x + span.y) * 0.5, fy, size.y * 0.5 + WALL * 0.5), c["wall"]))
			if blocks:
				out.append_array(ModelsV2.block_joints(true, span.x, span.y, size.y * 0.5 + WALL * 0.5, front_height, back_height, WALL + 0.02, _block_course()))
			if _stone():
				out.append_array(stone_face(true, span.x, span.y, size.y * 0.5 + WALL + 0.012, front_height, back_height, 83 + int(span.x * 3.0)))
	out.append(K.box(Vector3(door_width, back_height - door_h, WALL), Vector3(door_x, door_h + (back_height - door_h) * 0.5, size.y * 0.5 + WALL * 0.5), c["wall"]))
	if blocks:
		out.append_array(ModelsV2.block_joints(true, door_x - door_width * 0.5, door_x + door_width * 0.5, size.y * 0.5 + WALL * 0.5, door_h + 0.22, back_height, WALL + 0.02, _block_course()))
	if _stone():
		out.append_array(stone_face(true, door_x - door_width * 0.5, door_x + door_width * 0.5, size.y * 0.5 + WALL + 0.012, door_h + 0.22, back_height, 89))
		out.append_array(Rubble.quoins(size.x * 0.5 + WALL, size.y * 0.5 + WALL, 1.0, 1.0, 0.0, back_height))
		out.append_array(Rubble.quoins(-size.x * 0.5 - WALL, size.y * 0.5 + WALL, -1.0, 1.0, 0.0, back_height))
	var ex := size.x * 0.5 + WALL * 0.5
	var ez0 := -size.y * 0.5 - WALL
	var ez1 := size.y * 0.5 + WALL
	if east_door_width > 0.0:
		for span: Vector2 in [Vector2(ez0, east_door_z - east_door_width * 0.5), Vector2(east_door_z + east_door_width * 0.5, ez1)]:
			out.append(K.box(Vector3(WALL, fh, span.y - span.x), Vector3(ex, fy, (span.x + span.y) * 0.5), c["wall"]))
			if blocks:
				out.append_array(ModelsV2.block_joints(false, span.x, span.y, ex, front_height, back_height, WALL + 0.02, _block_course()))
		out.append(K.box(Vector3(WALL, back_height - door_h, east_door_width), Vector3(ex, door_h + (back_height - door_h) * 0.5, east_door_z), c["wall"]))
		if blocks:
			out.append_array(ModelsV2.block_joints(false, east_door_z - east_door_width * 0.5, east_door_z + east_door_width * 0.5, ex, door_h + 0.22, back_height, WALL + 0.02, _block_course()))
		out.append(K.box(Vector3(0.1, 0.22, east_door_width + 0.3), Vector3(ex + WALL * 0.5 + 0.03, door_h + 0.11, east_door_z), c["trim"]))
	else:
		out.append(K.box(Vector3(WALL, fh, size.y + WALL * 2.0), Vector3(ex, fy, 0), c["wall"]))
		if blocks:
			out.append_array(ModelsV2.block_joints(false, ez0, ez1, ex, front_height, back_height, WALL + 0.02, _block_course()))
		if _stone():
			out.append_array(stone_face(false, ez0, ez1, ex + WALL * 0.5 + 0.012, front_height, back_height, 97))
	out.append(K.box(Vector3(door_width + 0.3, 0.22, 0.1), Vector3(door_x, door_h + 0.11, fz), c["trim"]))
	if style == "barn":
		# Play-test 22: a galvanised sliding door, slid open along the wall
		# (two leaves of red boards with white braces were swung back there).
		out.append_array(_sliding_door(door_h))
		# A hay door high in the gable.
		out.append(K.box(Vector3(1.2, 0.9, 0.06), Vector3(door_x, back_height + 0.35, fz + 0.04), c["trim"]))
		out.append(K.box(Vector3(1.0, 0.7, 0.07), Vector3(door_x, back_height + 0.35, fz + 0.05), Models.WOOD_D))
		return out
	# Play-test 21: the doorway stands open, its two plank leaves swung back
	# against the wall (a plain brown board hung in it, clear of the ground:
	# it read as a cloth).
	var leaf := door_leaf()
	# Play-test 22: the Warehouse has a galvanised sliding door, like the Barn.
	if style == "seed_shed":
		out.append_array(_sliding_door(door_h))
	for side: float in ([] if style == "seed_shed" else [-1.0, 1.0]):
		var at := Vector3(door_x + side * (door_width * 0.5 + 0.12 + leaf * 0.5), door_h * 0.5 + 0.03, fz + 0.1)
		out.append(K.box(Vector3(leaf, door_h - 0.06, 0.07), at, Models.WOOD))
		var planks := maxi(int(round(leaf / 0.28)), 2)
		for i in range(1, planks):
			out.append(K.box(Vector3(0.025, door_h - 0.1, 0.075), Vector3(at.x - leaf * 0.5 + leaf * i / planks, at.y, at.z), Models.WOOD_D))
		for ly: float in [0.34, door_h - 0.34]:
			out.append(K.box(Vector3(leaf + 0.02, 0.14, 0.1), Vector3(at.x, ly, at.z), Models.WOOD_D))        # ledges
		out.append(K.box(Vector3(0.07, 0.2, 0.13), Vector3(at.x + side * (leaf * 0.5 - 0.14), door_h * 0.48, at.z), Models.DARK))      # handle
		for hy: float in [0.34, door_h - 0.34]:
			out.append(K.box(Vector3(0.2, 0.07, 0.12), Vector3(at.x - side * (leaf * 0.5 - 0.06), hy, at.z), Models.DARK))               # hinges
	var shutter: Color = Color("4f7a4a") if style == "seed_shed" else (ModelsV2.WOOD_SHUTTER if style == "hut" else c["trim"])
	if _poor():
		shutter = BuildingLook.BOARDS[1]
	var xs: Array = []
	var span := size.x * 0.5 - 0.9
	var k := -span
	while k <= span + 0.01:
		if absf(k - door_x) > door_width * 0.5 + 0.12 + leaf + 0.85:
			xs.append(k)
		k += 2.2
	for wx: float in xs:
		out.append(K.box(Vector3(0.8, 0.7, 0.04), Vector3(wx, 1.65, fz), _glass()))
		out.append(K.box(Vector3(0.9, 0.1, 0.08), Vector3(wx, 1.25, fz + 0.02), c["trim"]))
		out.append(K.box(Vector3(0.36, 0.76, 0.05), Vector3(wx - 0.6, 1.65, fz + 0.01), shutter))
		out.append(K.box(Vector3(0.36, 0.76, 0.05), Vector3(wx + 0.6, 1.65, fz + 0.01), shutter))
	# (Play-test 24, "remove the board of the ceiling": the Warehouse had a
	# cream board with three squares in the seeds' colours over its door. The
	# roof's low edge comes down in front of that wall, so the board stood
	# through the sheets, and flickered there as the camera moved.)
	return out


## Play-test 22: the front doorway's sliding door (the Old Barn's and the
## Warehouse's), open: one leaf as wide as the doorway, parked on the wall on
## the side that has more room, under its track. In the roof's parts: from
## inside, the front wall is low and the door is not seen.
func _sliding_door(door_h: float) -> Array:
	# (a stone wall's stones and moss stand up to 13 cm out of it: the leaf
	# hangs clear of them)
	var face := size.y * 0.5 + WALL + (0.14 if _stone() else 0.03)
	return ModelsV2.sliding_door(Vector3(door_x, 0.03, face), door_width, door_h - 0.06, sliding_door_side() * (door_width + 0.08), _poor())


## The side the sliding door parks on (+1: east of the doorway).
func sliding_door_side() -> float:
	var east := size.x * 0.5 + WALL - (door_x + door_width * 0.5)
	var west := door_x - door_width * 0.5 + size.x * 0.5 + WALL
	return 1.0 if east >= west else -1.0


## Width of each of the front door's two leaves: half the doorway, or what
## the wall beside it has room for.
func door_leaf() -> float:
	var room := size.x * 0.5 + WALL - absf(door_x) - door_width * 0.5 - 0.2
	return clampf(minf(door_width * 0.5, room), 0.3, 1.2)


## True while the farmer is inside (play-test 6: or in a linked wing).
func farmer_inside() -> bool:
	var p := GameState.player()
	if p == null or not p.is_inside_tree() or not is_visible_in_tree():
		return false
	if on_floor(p.global_position):
		return true
	if link != &"":
		for other: Node in get_tree().get_nodes_in_group("interiors"):
			var ib := other as InteriorBuilding
			if ib != null and ib != self and ib.link == link and ib.is_visible_in_tree() and ib.on_floor(p.global_position):
				return true
	return false


## Play-test 12: the farmer is in only once past the wall, on the floor. A
## path that cut across a doorway outside opened the whole house for a moment
## and shut it again: a flash of light over half the screen.
func on_floor(world_pos: Vector3) -> bool:
	var local := to_local(world_pos)
	return absf(local.x) < size.x * 0.5 - 0.15 and absf(local.z) < size.y * 0.5 - 0.15


func contains(world_pos: Vector3) -> bool:
	var local := to_local(world_pos)
	return absf(local.x) < size.x * 0.5 + 0.2 and absf(local.z) < size.y * 0.5 + 0.2


func roof_hidden() -> bool:
	return _roof_hidden


func _process(delta: float) -> void:
	_slow -= delta
	if _slow > 0.0:
		return
	_slow = 0.1
	# The roof comes back only once the farmer is well outside, so standing in
	# the doorway does not make it blink.
	var p := GameState.player()
	var inside := farmer_inside()
	if _roof_hidden and not inside and p != null and p.is_inside_tree():
		var local := to_local(p.global_position)
		inside = absf(local.x) < size.x * 0.5 + 1.0 and absf(local.z) < size.y * 0.5 + 1.0
		if not inside and link != &"":
			for other: Node in get_tree().get_nodes_in_group("interiors"):
				var ib := other as InteriorBuilding
				if ib != null and ib != self and ib.link == link and ib.is_visible_in_tree():
					var l2 := ib.to_local(p.global_position)
					inside = inside or (absf(l2.x) < ib.size.x * 0.5 + 1.0 and absf(l2.z) < ib.size.y * 0.5 + 1.0)
	if inside != _roof_hidden:
		_set_roof_hidden(inside)


## Counts and names of what stands inside (stalls, the hay loft, the bin) only
## show while the roof is off: otherwise they would float over the roof.
const LABEL_GROUPS := ["pens", "hay_lofts", "bins", "buildings"]

func _sync_labels() -> void:
	if not is_inside_tree():
		return
	for g: String in LABEL_GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			var n3 := n as Node3D
			if n3 == null or not contains(n3.global_position):
				continue
			for b in n3.find_children("*", "Badge", true, false):
				(b as Node3D).visible = _roof_hidden
			# Only the object's own labels: a badge looks after its inner label.
			for c in n3.get_children():
				if (c is Sprite3D or c is Label3D) and not (c is StatusIcon):
					(c as Node3D).visible = _roof_hidden


func _set_roof_hidden(on: bool) -> void:
	_roof_hidden = on
	_sync_labels()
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


func _info() -> Dictionary:
	if style == "farmhouse":
		# The Farmhouse's card: its stage, what comes next, the wardrobe.
		for sb: StageBuilding in get_tree().get_nodes_in_group("stage_buildings"):
			if sb.group == &"farmhouse":
				var d := sb.house_info()
				d["description"] = description
				return d
	if style == "hut":
		var rows: Array = [Tappable.row("Beds", "%d of %d taken" % [GameState.workers_hired(), GameState.worker_slots()])]
		if grow_name() != "":
			rows.append(Tappable.row("Building", grow_name()))
			var nxt := next_grow_level()
			if nxt > 0:
				rows.append(Tappable.row("Rebuilt bigger at", "Bigger Hut %d" % nxt))
		return {"title": title, "description": description, "rows": rows}
	return {"title": title, "description": description, "rows": []}


## Window glass (a mended building has open holes with shutters, no glass).
func _glass() -> Color:
	return Color("3b3026") if _poor() else Color("9fc6d9")
