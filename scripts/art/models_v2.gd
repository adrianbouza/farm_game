class_name ModelsV2
extends RefCounted
## v2 model library (materials, animals, restoration buildings, vehicles).
## Same rules as Models: original shapes built from primitives, merged into one
## mesh per model. Buildings are made of many small parts on purpose, so
## restoration sites can reveal them piece by piece.

const WOOL := Color("f7f3ea")
const HAY := Color("e6c15a")
const MUD := Color("7a5a3c")
const STONE := Color("a9a9b3")
const STONE_D := Color("83838f")
const BRICK_D := Color("b96a45")
const COW := Color("8a5a36")
const PIG := Color("f2a3b3")
const ROOF_RED := Color("c94f43")
const ROOF_BLUE := Color("4f7fc9")
const CREAM := Color("f6ecd2")
const LEAF := Color("5aa845")
const TRUCK_RED := Color("e0483e")
const TRUCK_GREEN := Color("4d9a52")
const STEEL := Color("5d6470")
const NAVY := Color("34507a")
# The Farmhouse: cream boards, a red tiled roof, sage shutters and door.
const ROOF_RED_D := Color("a8403a")
const WALL_2 := Color("ebdcb6")
const SHUTTER := Color("5f9a5b")
const SHUTTER_D := Color("4a7d48")
const GLASS := Color("bfe3f5")
const LAMP := Color("ffe58a")
const FLOWERS := [Color("e23b32"), Color("f2c94c"), Color("e58ad0"), Color("fbfbf5")]
# Bins: a green wheelie bin with a white mark.
const BIN_GREEN := Color("4f9a4f")
const BIN_GREEN_D := Color("3d7d40")
const BIN_LID := Color("5cae55")
# The hórreo: warm granite, weathered wood and terracotta tiles.
## Play-test 22: the Cruceiro's cross faces the camera (radians about y).
const CRUCEIRO_TURN := PI * 0.25
const HORREO_GRANITE := Color("c9c1b2")
const HORREO_GRANITE_D := Color("a59d8f")
const HORREO_WOOD := Color("8c5a36")
const HORREO_SHADOW := Color("3d2b20")
const HORREO_TILE := Color("c8643c")
const HORREO_TILE_D := Color("a64c2c")
## Play-test 22: the buildings' roofs are uralita, the grey corrugated sheets
## of fibre cement every farm in Galicia is roofed with (they were terracotta
## tiles, slate, shingles and thatch). `_OLD`: sheets gone dark and mossy, on
## a building that is only mended and on the Farmhouse before its restoration.
## A roof in one of these colours is drawn as sheets (see gable_roof, sheet).
const URALITA := Color("bcbeb6")
const URALITA_D := Color("9fa299")
const URALITA_OLD := Color("9c9f8d")
const URALITA_OLD_D := Color("7f8371")
## How far apart the ribs of a sheet are, and how wide.
const SHEET_RIB := 0.42
## Play-test 4: Galician granite masonry (the farmhouse, the boundary walls).
const GRANITE := [Color("c9c1b2"), Color("bdb5a5"), Color("d3ccbf"), Color("b0a898")]
const GRANITE_L := Color("ddd6ca")
const GRANITE_JOINT := Color("8e877b")
const MARCO_LICHEN := Color("b9b46a")
const WOOD_SHUTTER := Color("7a4a2a")

## Where loaded crates appear on each vehicle (local positions).
const CARGO := {
	"veh_pickup": [Vector3(-0.55, 0.95, -0.3), Vector3(-0.55, 0.95, 0.3), Vector3(-1.2, 0.95, -0.3), Vector3(-1.2, 0.95, 0.3)],
	"veh_van": [Vector3(-0.2, 2.05, 0), Vector3(-0.9, 2.05, 0), Vector3(0.5, 2.05, 0)],
	"veh_lumber": [Vector3(-0.1, 1.0, -0.32), Vector3(-0.1, 1.0, 0.32), Vector3(-0.8, 1.0, -0.32), Vector3(-0.8, 1.0, 0.32), Vector3(-1.5, 1.0, -0.32), Vector3(-1.5, 1.0, 0.32)],
	"veh_train": [Vector3(-3.9, 1.05, 0), Vector3(-3.9, 1.5, 0), Vector3(-1.3, 1.05, 0), Vector3(-1.3, 1.5, 0), Vector3(1.3, 1.05, 0), Vector3(1.3, 1.5, 0), Vector3(3.9, 1.05, 0), Vector3(3.9, 1.5, 0)],
	"veh_ship": [Vector3(-5.5, 1.5, 0), Vector3(-3.3, 1.5, 0), Vector3(-1.1, 1.5, 0), Vector3(1.1, 1.5, 0), Vector3(3.3, 1.5, 0), Vector3(5.5, 1.5, 0),
		Vector3(-5.5, 1.95, 0), Vector3(-3.3, 1.95, 0), Vector3(-1.1, 1.95, 0), Vector3(1.1, 1.95, 0), Vector3(3.3, 1.95, 0), Vector3(5.5, 1.95, 0)],
}
const VEHICLE_HEIGHT := {"veh_pickup": 1.9, "veh_van": 2.5, "veh_lumber": 2.0, "veh_train": 2.9, "veh_ship": 3.6}


static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


## Four walls made of `rows` rings of boards (alternating shades).
static func walls(w: float, d: float, h: float, col: Color, col2: Color, rows: int = 4, y0: float = 0.0, c: Vector3 = Vector3.ZERO) -> Array:
	var K := MeshKit
	var out: Array = []
	var rh := h / rows
	for r in rows:
		var colr := col if r % 2 == 0 else col2
		var y := y0 + rh * (r + 0.5)
		out.append(K.box(v(w, rh, 0.16), c + v(0, y, d * 0.5 - 0.08), colr))
		out.append(K.box(v(w, rh, 0.16), c + v(0, y, -d * 0.5 + 0.08), colr))
		out.append(K.box(v(0.16, rh, d - 0.32), c + v(w * 0.5 - 0.08, y, 0), colr))
		out.append(K.box(v(0.16, rh, d - 0.32), c + v(-w * 0.5 + 0.08, y, 0), colr))
	return out


## Play-test 4: granite walls laid in courses of uneven blocks, with lighter
## quoins at the corners. `w` x `d` around `c`, `h` high from `y0`.
static func granite_walls(w: float, d: float, h: float, y0: float = 0.0, c: Vector3 = Vector3.ZERO, salt: int = 0) -> Array:
	var K := MeshKit
	var out: Array = [K.box(v(w - 0.04, h, d - 0.04), c + v(0, y0 + h * 0.5, 0), GRANITE_JOINT)]
	var rows := maxi(2, int(round(h / 0.36)))
	var rh := h / rows
	# Play-test 7: irregular field stones with moss (scripts/art/rubble.gd), as
	# on the Farmhouse and the huts, instead of neat courses.
	var moss := 1.0 if y0 < 0.25 else 0.45
	for sgn: float in [1.0, -1.0]:
		out.append_array(_shift(Rubble.face(true, -w * 0.5, w * 0.5, sgn * d * 0.5, y0, y0 + h, salt + (1 if sgn > 0 else 2), sgn, moss), c))
		out.append_array(_shift(Rubble.face(false, -d * 0.5, d * 0.5, sgn * w * 0.5, y0, y0 + h, salt + (3 if sgn > 0 else 4), sgn, moss), c))
	# Quoins: long and short corner stones, alternating course by course.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for r in rows:
				var lx := 0.56 if r % 2 == 0 else 0.3
				var lz := 0.3 if r % 2 == 0 else 0.56
				# The quoins stand 2.5 cm proud of the blocks (flush faces flickered).
				var at := c + v(sx * (w * 0.5 - lx * 0.5 + 0.055), y0 + rh * (r + 0.5), sz * (d * 0.5 - lz * 0.5 + 0.055))
				out.append(K.box(v(lx, rh - 0.04, lz), at, GRANITE_L))
	return out


## Play-test 7: the Train Station's platform, on the far side of the farm's
## north wall, between the wall and the track (the station stands 4.4 m south
## of the wall; the track runs 2.4 m beyond it). A raised granite platform
## with a paved top, a white edge and a yellow safety line, a canopy on iron
## posts, two lamps, a bench and the name board.
## Play-test 12: the station's ramp, from the wall's gap up to the platform
## (local z -2.95 at the ground to -3.95 at the platform's 0.46 m).
const STATION_RAMP := Vector2(1.0, 0.46)            # (run, rise)
const STATION_RAMP_MID := Vector3(0, 0.23, -3.45)   # middle of its top face
const STATION_RAMP_TILT := 0.4311                   # atan(0.46 / 1.0)
const STATION_RAMP_UP := Vector3(0, 0.9086, 0.4176) # its top face's normal


## The station's brick walls with a doorway in the front and in the back.
static func _station_walls() -> Array:
	var K := MeshKit
	var out: Array = []
	var rows := 5
	var rh := 2.0 / rows
	for r in rows:
		var col := Models.BRICK if r % 2 == 0 else BRICK_D
		var y := 0.08 + rh * (r + 0.5)
		for zz: float in [0.62, -1.82]:
			if y > 1.85:
				out.append(K.box(v(2.6, rh, 0.16), v(0, y, zz), col))      # over the doorway
			else:
				for sx: float in [-1.0, 1.0]:
					out.append(K.box(v(0.75, rh, 0.16), v(sx * 0.925, y, zz), col))
		for sx2: float in [-1.0, 1.0]:
			out.append(K.box(v(0.16, rh, 2.28), v(sx2 * 1.22, y, -0.6), col))
	# Door frames.
	for zz2: float in [0.62, -1.82]:
		for sx3: float in [-1.0, 1.0]:
			out.append(K.box(v(0.08, 1.8, 0.2), v(sx3 * 0.57, 0.98, zz2), Models.WOOD_D))
		out.append(K.box(v(1.22, 0.1, 0.2), v(0, 1.88, zz2), Models.WOOD_D))
	return out


## Play-test 12: collision boxes of a model that is walked into or onto
## ([size, Transform3D] each, local); empty for the others (one box round it).
static func colliders(id: String) -> Array:
	var out: Array = []
	var box := func(size: Vector3, at: Vector3, basis: Basis = Basis()) -> void:
		out.append([size, Transform3D(basis, at)])
	match id:
		"station":
			for sx: float in [-1.0, 1.0]:
				box.call(Vector3(0.2, 2.2, 2.6), Vector3(sx * 1.22, 1.1, -0.6))        # side walls
				for zz: float in [0.62, -1.82]:
					box.call(Vector3(0.75, 2.2, 0.2), Vector3(sx * 0.925, 1.1, zz))   # beside the doors
				box.call(Vector3(0.2, 2.0, 0.2), Vector3(sx * 1.4, 1.0, 1.8))         # porch posts
			box.call(Vector3(1.2, 0.6, 0.45), Vector3(-0.8, 0.3, 1.6))                  # the bench
			# The ramp and the platform are floors (see floor_height); their two
			# ends and the track's edge stop the farmer, and what stands on it.
			box.call(Vector3(9.6, 1.6, 0.2), Vector3(0, 0.8, -5.5))
			for ex: float in [-1.0, 1.0]:
				box.call(Vector3(0.2, 1.6, 2.4), Vector3(ex * 4.6, 0.8, -4.4))
			var top := 0.46
			box.call(Vector3(1.3, 0.5, 0.45), Vector3(1.4, top + 0.25, -4.27))         # the bench
			for px: float in [-2.8, 2.8]:
				box.call(Vector3(0.18, 2.0, 0.18), Vector3(px, top + 1.0, -4.12))      # canopy posts
			for px2: float in [-2.0, -0.6]:
				box.call(Vector3(0.15, 2.0, 0.15), Vector3(px2, top + 1.0, -4.07))     # the name board's posts
	return out


## Play-test 12: the height of a model's walkable floor at `local` (x, z), or
## -1 where it has none (the farmer is otherwise always on the ground).
static func floor_height(id: String, local: Vector3) -> float:
	if id == "station":
		if absf(local.x) < 4.5 and local.z <= -3.87 and local.z >= -5.4:
			return 0.46                                                   # the platform
		if absf(local.x) < 0.7 and local.z < -2.95 and local.z > -3.95:
			return clampf((-2.95 - local.z) / STATION_RAMP.x, 0.0, 1.0) * STATION_RAMP.y    # the ramp
	return -1.0


static func _station_platform() -> Array:
	var K := MeshKit
	var p: Array = []
	var z := -4.62          # its middle (local), 1.5 m deep, clear of the wall
	var top := 0.46
	p.append(K.box(v(9.0, top - 0.04, 1.5), v(0, (top - 0.04) * 0.5, z), GRANITE[1]))
	for i in 9:
		p.append(K.box(v(0.96, 0.04, 1.2), v(-4.0 + i, top - 0.02, z + 0.1), GRANITE_L if i % 2 == 0 else GRANITE[0]))
	p.append(K.box(v(9.04, 0.07, 0.24), v(0, top, z - 0.66), Color("ece6d6")))
	p.append(K.box(v(9.0, 0.012, 0.07), v(0, top + 0.002, z - 0.44), Color("e9c43b")))
	# Steps down at both ends.
	for sx: float in [-1.0, 1.0]:
		for k in 2:
			p.append(K.box(v(0.3, top * (2 - k) / 3.0, 1.3), v(sx * (4.65 + k * 0.3), top * (2 - k) / 6.0, z + 0.05), GRANITE[2]))
	# The canopy over the middle.
	for x: float in [-2.8, 2.8]:      # (play-test 12: none in the middle, where the ramp arrives)
		p.append(K.cyl(0.06, 0.07, 2.3, v(x, top + 1.15, z + 0.5), NAVY, v(0, 0, 0), 8))
		p.append(K.box(v(0.1, 0.1, 0.9), v(x, top + 2.2, z + 0.05), NAVY, v(-12, 0, 0)))
	p.append(K.box(v(6.6, 0.1, 1.6), v(0, top + 2.4, z - 0.05), Color("2a4266"), v(-8, 0, 0)))
	p.append(K.box(v(6.7, 0.16, 0.08), v(0, top + 2.3, z - 0.82), Models.WHITE, v(-8, 0, 0)))
	# Lamps at both ends.
	for x2: float in [-4.0, 4.0]:
		p.append(K.cyl(0.04, 0.06, 2.1, v(x2, top + 1.05, z + 0.45), Models.DARK, v(0, 0, 0), 6))
		p.append(K.box(v(0.24, 0.3, 0.24), v(x2, top + 2.2, z + 0.45), Color("f6e7a8")))
		p.append(K.cyl(0.0, 0.2, 0.16, v(x2, top + 2.43, z + 0.45), Models.DARK, v(0, 0, 0), 4))
	# A bench and the name board.
	p.append(K.box(v(1.3, 0.08, 0.4), v(1.4, top + 0.42, z + 0.35), Models.WOOD))
	p.append(K.box(v(1.3, 0.34, 0.06), v(1.4, top + 0.64, z + 0.55), Models.WOOD))
	for bx: float in [0.85, 1.95]:
		p.append(K.box(v(0.06, 0.4, 0.36), v(bx, top + 0.2, z + 0.35), Models.DARK))
	for px: float in [-2.0, -0.6]:
		p.append(K.box(v(0.07, 1.8, 0.07), v(px, top + 0.9, z + 0.55), NAVY))
	p.append(K.box(v(1.7, 0.42, 0.07), v(-1.3, top + 1.62, z + 0.55), Models.WHITE))
	p.append(K.box(v(1.8, 0.5, 0.05), v(-1.3, top + 1.62, z + 0.585), NAVY))
	return p


## Parts moved by `c` (Rubble builds round the origin).
static func _shift(parts: Array, c: Vector3) -> Array:
	if c == Vector3.ZERO:
		return parts
	for part: Variant in parts:
		if part is Dictionary and (part as Dictionary).has("p"):
			part["p"] = (part["p"] as Vector3) + c
	return parts


## A stable pseudo-random number in [0, 1) (the same wall always looks the same).
static func _noise(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	return float(absi(h) % 10007) / 10007.0


## Stepped roof: `n` shrinking slabs.
static func roof(w: float, d: float, y: float, col: Color, col2: Color, n: int = 4, c: Vector3 = Vector3.ZERO) -> Array:
	var out: Array = []
	for i in n:
		var k := float(i) / n
		out.append(MeshKit.box(v((w + 0.5) * (1.0 - k * 0.85), 0.24, (d + 0.5) * (1.0 - k * 0.55)), c + v(0, y + 0.12 + i * 0.24, 0), col if i % 2 == 0 else col2))
	return out


## A triangular prism with its apex up (a gable end): `w` wide and `h` high
## from `base`, `length` long along x (or along z).
static func prism(length: float, w: float, h: float, base: Vector3, col: Color, along_z: bool = false) -> Dictionary:
	return MeshKit.prism(v(w, h, length), base + v(0, h * 0.5, 0), col, v(0, 0.0 if along_z else 90.0, 0))


## Play-test 22: the Old Barn is built of concrete blocks ("bloques de
## formigón"), bare as on any Galician farm: the block, its mortar joints, and
## the cast concrete of its ring beam, lintels and corner pillars.
const BLOCK := Color("c6beb3")
const BLOCK_D := Color("9c9489")
const BLOCK_L := Color("ddd8ce")
const BLOCK_LEN := 0.8
## Play-test 22: galvanised steel, for the sliding doors of the Old Barn and
## the Warehouse: the ribbed sheet, its ribs, the square tube of the frame and
## the track it hangs from.
const GALV := Color("969c9c")
const GALV_D := Color("8a9090")
const GALV_L := Color("c3c8c8")
const GALV_TRACK := Color("6b7275")
const RUST := Color("9a6038")
const BLOCK_H := 0.4


## Play-test 22: the farm's fences are stakes and wire, and its gates old bed
## frames, as in rural Galicia ("estacas" with horizontal wires; a "somier" for
## a gate), until the Wooden Fences upgrade puts up rails and wooden gates.
const STAKE := Color("8a6c4c")
const STAKE_D := Color("6d533a")
## (Wire is drawn without the dark outline every other part has, in a mesh of
## its own, Fence.wired: with it a wire of 2 cm was a bar of 8.)
const WIRE := Color("596063")
const WIRE_THICK := 0.018
const SOMIER := Color("8d5c3b")


## One stake of chestnut at `at`: rough, none quite as tall or as upright as
## the next (`k` picks its height and lean), `thick` across.
static func stake(at: Vector3, k: int, thick: float = 0.13, height: float = 1.05) -> Array:
	var h := height + 0.14 * fposmod(sin(k * 12.9898 + at.x * 3.1 + at.z * 1.7) * 43758.5453, 1.0)
	var lean := Vector3(4.0 * sin(k * 2.3 + at.x), 0, 4.0 * cos(k * 1.7 + at.z))
	return [MeshKit.box(Vector3(thick, h, thick), at + Vector3(0, h * 0.5, 0), STAKE if k % 2 == 0 else STAKE_D, lean),
		MeshKit.box(Vector3(thick * 0.6, 0.07, thick * 0.6), at + Vector3(0, h + 0.03, 0), STAKE_D, lean)]


## Play-test 23: a marco, the boundary stone between two fields: a rough
## granite post set in the ground, leaning a little, lichen on its head.
static func marco(at: Vector3, k: int, height: float = 0.78) -> Array:
	var K := MeshKit
	var lean := Vector3(5.0 * sin(k * 2.3 + at.x), 20.0 * sin(k * 1.3 + at.z), 5.0 * cos(k * 1.7 + at.z))
	var col: Color = GRANITE[k % GRANITE.size()]
	return [K.box(Vector3(0.34, height, 0.26), at + Vector3(0, height * 0.5 - 0.04, 0), col, lean),
		K.box(Vector3(0.28, 0.1, 0.2), at + Vector3(0, height + 0.0, 0), GRANITE_L, lean),
		K.box(Vector3(0.2, 0.05, 0.16), at + Vector3(0.02, height + 0.06, 0.01), MARCO_LICHEN, lean),
		K.box(Vector3(0.46, 0.1, 0.38), at + Vector3(0, 0.05, 0), GRANITE_JOINT, Vector3(0, lean.y, 0))]


## A fence of stakes and three wires, `length` along +x from the origin, with
## `posts` stakes (those in `skip` left out: another fence has one there).
static func stake_fence(length: float, posts: int, skip: PackedInt32Array = PackedInt32Array()) -> Array:
	var out: Array = []
	for i in posts:
		if not skip.has(i):
			out.append_array(stake(Vector3(length * i / (posts - 1), 0, 0), i))
	for y: float in [0.34, 0.62, 0.9]:
		out.append(MeshKit.box(Vector3(length, WIRE_THICK, WIRE_THICK), Vector3(length * 0.5, y, 0), WIRE))
	return out


## An old bed frame ("somier") hung as a gate: one sheet, hinged at x = 0,
## `l` long, on its side. A frame of rusty tube, the wire mesh that carried
## the mattress, and its legs sticking out of it.
static func somier(l: float) -> Array:
	var K := MeshKit
	var out: Array = []
	var x0 := 0.05
	var x1 := l - 0.02
	var y0 := 0.2
	var y1 := 1.02
	var mx := (x0 + x1) * 0.5
	var my := (y0 + y1) * 0.5
	for y: float in [y0, y1]:
		out.append(K.box(Vector3(x1 - x0, 0.055, 0.055), Vector3(mx, y, 0), SOMIER))
	# The stiles, and a bar across the middle of a long one.
	var bars: Array = [x0, x1]
	if l > 2.4:
		bars.append(mx)
	for x: float in bars:
		out.append(K.box(Vector3(0.055, y1 - y0 + 0.055, 0.055), Vector3(x, my, 0), SOMIER))
	# The mesh: thin wires up and down and along.
	var n := maxi(4, int(round((x1 - x0) / 0.17)))
	for i in range(1, n):
		out.append(K.box(Vector3(WIRE_THICK, y1 - y0 - 0.05, WIRE_THICK), Vector3(x0 + (x1 - x0) * i / n, my, 0), WIRE))
	for k in 4:
		out.append(K.box(Vector3(x1 - x0 - 0.05, WIRE_THICK, WIRE_THICK), Vector3(mx, y0 + (y1 - y0) * (k + 1) / 5.0, 0), WIRE))
	# The legs.
	for x: float in [x0, x1]:
		for y: float in [y0, y1]:
			out.append(K.box(Vector3(0.05, 0.05, 0.2), Vector3(x, y, 0.12), SOMIER))
	return out


## Play-test 22: a galvanised sliding door, as on the sheds and garages of
## rural Galicia ("the typical galician metal sliding doors"): a frame of
## square tube filled with ribbed sheet, three rails across it, a latch, hung
## from a track over the doorway. `c` is the middle of the doorway's foot on
## the wall's face, which looks along +z; the doorway is `w` wide and `h`
## high. `slide` is how far the leaf has slid along x (0: shut; +-w: open,
## parked on the wall beside the doorway). `old`: dull, with rust at its foot.
static func sliding_door(c: Vector3, w: float, h: float, slide: float = 0.0, old: bool = false) -> Array:
	var K := MeshKit
	var out: Array = []
	var sheet := GALV.darkened(0.16) if old else GALV
	var rib := GALV_D.darkened(0.16) if old else GALV_D
	var tube := GALV_L.darkened(0.16) if old else GALV_L
	var x := c.x + slide
	var mid := c.y + h * 0.5
	# The ribbed sheet: a mid grey, darker than glass and than the frame (a
	# pale sheet between its rails read as a glazed window), its ribs as wide
	# as the gaps between them so that their outlines are evenly spaced.
	out.append(K.box(Vector3(w - 0.12, h - 0.12, 0.03), Vector3(x, mid, c.z + 0.07), sheet))
	var n := maxi(3, int(round((w - 0.16) / 0.24)))
	var pitch := (w - 0.16) / n
	for i in n:
		out.append(K.box(Vector3(pitch * 0.5, h - 0.16, 0.012), Vector3(x - (w - 0.16) * 0.5 + (i + 0.5) * pitch, mid, c.z + 0.09), rib))
	# The frame: two stiles, a top and a bottom tube between them, three rails.
	for e: float in [-1.0, 1.0]:
		out.append(K.box(Vector3(0.08, h, 0.06), Vector3(x + e * (w * 0.5 - 0.04), mid, c.z + 0.08), tube))
		out.append(K.box(Vector3(w - 0.16, 0.08, 0.06), Vector3(x, mid + e * (h * 0.5 - 0.04), c.z + 0.08), tube))
	for k in 3:
		out.append(K.box(Vector3(w - 0.16, 0.05, 0.05), Vector3(x, c.y + h * (k + 1) / 4.0, c.z + 0.082), tube))
	# The latch, on the stile that meets the jamb.
	var lock := -1.0 if slide > 0.0 else 1.0
	out.append(K.box(Vector3(0.14, 0.12, 0.03), Vector3(x + lock * (w * 0.5 - 0.1), c.y + h * 0.5 - 0.12, c.z + 0.125), GALV_TRACK))
	if old:
		for i in 3:
			out.append(K.box(Vector3(0.09, 0.22 + 0.1 * (i % 2), 0.004), Vector3(x - w * 0.3 + i * w * 0.27 + 0.06, c.y + 0.2 + 0.05 * (i % 2), c.z + 0.098), RUST))
	# The track over the doorway and over where the leaf parks, and the two
	# hangers the leaf rolls on.
	var x0 := minf(c.x, x) - w * 0.5 - 0.1
	var x1 := maxf(c.x, x) + w * 0.5 + 0.1
	out.append(K.box(Vector3(x1 - x0, 0.09, 0.07), Vector3((x0 + x1) * 0.5, c.y + h + 0.075, c.z + 0.1), GALV_TRACK))
	for e: float in [-1.0, 1.0]:
		out.append(K.box(Vector3(0.12, 0.16, 0.03), Vector3(x + e * w * 0.3, c.y + h + 0.03, c.z + 0.15), rib))
	return out


## The joints of a wall of concrete blocks laid in running bond. The wall runs
## along x (or z) from `a0` to `a1` at `fixed`, from `y0` up to `y1`; `thick`
## is how deep the joints go across the wall (a little more than the wall, so
## they show on both faces). Courses are `course` high and counted from
## `origin`; the upright joints are counted from 0 along the wall, so the walls
## either side of a doorway and the wall over it carry on one bond.
static func block_joints(along_x: bool, a0: float, a1: float, fixed: float, y0: float, y1: float, thick: float, course: float = BLOCK_H, origin: float = 0.0) -> Array:
	var K := MeshKit
	var out: Array = []
	var line := 0.045
	var mid := (a0 + a1) * 0.5
	if a1 - a0 < 0.2 or y1 - y0 < 0.1:
		return out
	var k := int(floor((y0 - origin) / course + 0.001))
	while origin + k * course < y1 - 0.02:
		var bed := origin + k * course
		var has_bed := bed > y0 + 0.06 and bed < y1 - 0.06
		if has_bed:
			out.append(K.box(Vector3(a1 - a0, line, thick) if along_x else Vector3(thick, line, a1 - a0),
				Vector3(mid, bed, fixed) if along_x else Vector3(fixed, bed, mid), BLOCK_D))
		# The upright joints of this course, between its bed and the next one.
		var lo := maxf(y0, bed + (line * 0.5 if has_bed else 0.0))
		var next := bed + course
		var hi := minf(y1, next - (line * 0.5 if next > y0 + 0.06 and next < y1 - 0.06 else 0.0))
		if hi - lo > 0.08:
			var shift := BLOCK_LEN * 0.5 if posmod(k, 2) == 1 else 0.0
			var a := (floorf((a0 - shift) / BLOCK_LEN) + 1.0) * BLOCK_LEN + shift
			while a < a1 - 0.12:
				if a > a0 + 0.12:
					out.append(K.box(Vector3(line, hi - lo, thick) if along_x else Vector3(thick, hi - lo, line),
						Vector3(a, (lo + hi) * 0.5, fixed) if along_x else Vector3(fixed, (lo + hi) * 0.5, a), BLOCK_D))
				a += BLOCK_LEN
		k += 1
	return out


## True for a roof colour that is uralita (new or old).
## Play-test 22: the curved clay tiles of Galicia ("tella"), red-orange, on a
## building's last version (BuildingLook.FINE; the Grand Farmhouse). Their
## channels run down the slope like the ribs of the sheets they replace.
const TILE := Color("d0693a")
const TILE_D := Color("a94d2b")
const TILE_RIB := 0.3


## True for a roof colour that is clay tiles.
static func is_tile(col: Color) -> bool:
	for c: Color in [TILE, TILE_D]:
		if absf(col.r - c.r) + absf(col.g - c.g) + absf(col.b - c.b) < 0.005:
			return true
	return false


## (The colour itself, to a rounding: one of the wall's stones, Rubble.STONES'
## a3a29a, is 0.02 from a sheet's rib, and was taken for one.)
static func is_sheet(col: Color) -> bool:
	for c: Color in [URALITA, URALITA_D, URALITA_OLD, URALITA_OLD_D]:
		if absf(col.r - c.r) + absf(col.g - c.g) + absf(col.b - c.b) < 0.005:
			return true
	return false


## One sloping sheet of uralita with its ribs: `size` (x along the eave, z
## down the slope), tilted `tilt` degrees about x. For a lean-to.
static func sheet(size: Vector3, at: Vector3, tilt: float, old: bool = false) -> Array:
	var col := URALITA_OLD if old else URALITA
	var col2 := URALITA_OLD_D if old else URALITA_D
	var out: Array = [MeshKit.box(size, at, col, v(tilt, 0, 0))]
	var n := maxi(3, int(round(size.x / SHEET_RIB)))
	var up := v(0, cos(deg_to_rad(tilt)), sin(deg_to_rad(tilt))) * (size.y * 0.5 + 0.012)
	for i in n:
		out.append(MeshKit.box(v(0.13, 0.05, size.z + 0.04), at + up + v((i + 0.5) * size.x / n - size.x * 0.5, 0, 0), col2, v(tilt, 0, 0)))
	return out


## A pitched roof: two sloped slabs meeting at a ridge, rows of tiles (or the
## ribs of uralita, when `col` is one of its colours), a ridge cap and white
## barge boards on the gable ends. The ridge runs along x (or z)
## through `c`; the eaves hang `half` out from it at height `eave`, `rise` lower
## than the underside of the ridge.
static func gable_roof(length: float, half: float, eave: float, rise: float, c: Vector3, col: Color, col2: Color, along_z: bool = false, rows: int = 3, barge: Color = Models.WHITE) -> Array:
	var K := MeshKit
	var out: Array = []
	var t := 0.14
	var ang := atan2(rise, half)
	var slope := sqrt(half * half + rise * rise) + 0.1
	var top := eave + rise
	# (across, y) in the roof's cross-section -> model space.
	var at := func(a: float, y: float, along: float) -> Vector3:
		return c + (v(a, y, along) if along_z else v(along, y, a))
	var size := func(across: float, y: float, along: float) -> Vector3:
		return v(across, y, along) if along_z else v(along, y, across)
	for side: float in [-1.0, 1.0]:
		var down := Vector2(cos(ang) * side, -sin(ang))
		var nrm := Vector2(sin(ang) * side, cos(ang))
		var rot := v(0, 0, -side * rad_to_deg(ang)) if along_z else v(side * rad_to_deg(ang), 0, 0)
		var mid := Vector2(0.0, top) + down * (slope * 0.5 - 0.05) + nrm * (t * 0.5)
		out.append(K.box(size.call(slope, t, length), at.call(mid.x, mid.y, 0.0), col, rot))
		if is_sheet(col) or is_tile(col):
			# Uralita: ribs running down the slope, and the line where the
			# upper sheets lap over the lower ones. (Clay tiles: their
			# channels, closer together.)
			var n := maxi(3, int(round(length / (TILE_RIB if is_tile(col) else SHEET_RIB))))
			var rib := mid + nrm * (t * 0.5 + 0.012)
			for i in n:
				out.append(K.box(size.call(slope + 0.04, 0.05, 0.13), at.call(rib.x, rib.y, (i + 0.5) * length / n - length * 0.5), col2, rot))
			if slope > 2.2:
				var lap := Vector2(0.0, top) + down * (slope * 0.5) + nrm * (t + 0.045)
				out.append(K.box(size.call(0.07, 0.03, length + 0.02), at.call(lap.x, lap.y, 0.0), col2.darkened(0.12), rot))
		else:
			for i in rows:
				var q := Vector2(0.0, top) + down * (slope * (i + 1.0) / (rows + 1.0)) + nrm * (t + 0.02)
				out.append(K.box(size.call(0.1, 0.05, length + 0.02), at.call(q.x, q.y, 0.0), col2, rot))
		# The barge boards stand 1 cm proud of the tiles (flush, the two
		# flickered along every gable).
		for e: float in [-1.0, 1.0]:
			var b := mid - nrm * 0.03
			out.append(K.box(size.call(slope, t + 0.08, 0.07), at.call(b.x, b.y, e * (length * 0.5 + 0.02)), barge, rot))
	out.append(K.box(size.call(0.2, 0.2, length + 0.12), at.call(0.0, top + t / cos(ang) - 0.02, 0.0), col2, v(0, 0, 45) if along_z else v(45, 0, 0)))
	return out


## A window set in a wall: glass, a white frame with a cross, a sill and two
## shutters. It looks along +z (or +x with `on_x`), `out` = -1 flips it.
static func window(c: Vector3, w: float, h: float, on_x: bool = false, out: float = 1.0, shutter: Color = SHUTTER, flowers: bool = false) -> Array:
	var K := MeshKit
	var p: Array = []
	var at := func(u: float, y: float, n: float) -> Vector3:
		return c + (v(n * out, y, u) if on_x else v(u, y, n * out))
	var sz := func(su: float, sy: float, sn: float) -> Vector3:
		return v(sn, sy, su) if on_x else v(su, sy, sn)
	p.append(K.box(sz.call(w, h, 0.05), at.call(0, 0, 0.02), GLASS))
	p.append(K.box(sz.call(w * 0.3, h * 0.3, 0.04), at.call(-w * 0.22, h * 0.2, 0.045), Color("e4f4fb")))
	for s: float in [-1.0, 1.0]:
		p.append(K.box(sz.call(w + 0.16, 0.08, 0.1), at.call(0, s * (h * 0.5 + 0.04), 0.05), Models.WHITE))
		p.append(K.box(sz.call(0.08, h, 0.1), at.call(s * (w * 0.5 + 0.04), 0, 0.05), Models.WHITE))
		if shutter.a > 0.0:
			p.append(K.box(sz.call(w * 0.42, h + 0.08, 0.05), at.call(s * (w * 0.71 + 0.1), 0, 0.04), shutter))
			for k: float in [-0.22, 0.0, 0.22]:
				p.append(K.box(sz.call(w * 0.3, 0.03, 0.06), at.call(s * (w * 0.71 + 0.1), k * h, 0.045), shutter.darkened(0.18)))
	# (The cross stops short of the frame: flush, the two flickered.)
	p.append(K.box(sz.call(0.05, h - 0.02, 0.07), at.call(0, 0, 0.05), Models.WHITE))
	p.append(K.box(sz.call(w - 0.02, 0.05, 0.07), at.call(0, 0, 0.05), Models.WHITE))
	p.append(K.box(sz.call(w + 0.26, 0.07, 0.2), at.call(0, -h * 0.5 - 0.1, 0.1), Models.WHITE))
	if flowers:
		p.append(K.box(sz.call(w + 0.1, 0.2, 0.24), at.call(0, -h * 0.5 - 0.25, 0.17), Models.WOOD_D))
		var n := maxi(3, int(w / 0.2))
		for i in n:
			var u := -w * 0.5 + 0.05 + i * (w - 0.1) / (n - 1)
			p.append(K.sph(0.1, at.call(u, -h * 0.5 - 0.12, 0.2), LEAF, v(1, 0.8, 1)))
			p.append(K.sph(0.075, at.call(u, -h * 0.5 - 0.03, 0.24), FLOWERS[i % FLOWERS.size()]))
	return p


static func wheels(xs: Array, z: float, r: float = 0.32) -> Array:
	var out: Array = []
	for x: float in xs:
		for side: float in [-1.0, 1.0]:
			out.append(MeshKit.cyl(r, r, 0.22, v(x, r, z * side), Models.DARK, v(90, 0, 0), 10))
			out.append(MeshKit.cyl(r * 0.45, r * 0.45, 0.24, v(x, r, z * side), Models.GREY_L, v(90, 0, 0), 8))
	return out


static func parts(id: String) -> Array:
	var K := MeshKit
	if id.begins_with("item_seed_"):
		return _seed_sack(id.trim_prefix("item_seed_"))
	match id:
		# ------------------------------------------------------------ items
		"item_log":
			return [
				K.cyl(0.11, 0.11, 0.56, v(0, 0.11, 0), Color("9c6a3a"), v(0, 0, 90), 8),
				K.cyl(0.085, 0.085, 0.57, v(0, 0.11, 0), Color("e3c08a"), v(0, 0, 90), 8),
			]
		"item_plank":
			return [
				K.box(v(0.6, 0.07, 0.2), v(0, 0.035, 0.11), Models.WOOD_L),
				K.box(v(0.6, 0.07, 0.2), v(0, 0.035, -0.11), Color("d9a560")),
				K.box(v(0.6, 0.07, 0.2), v(0, 0.105, 0), Models.WOOD_L),
			]
		"item_stone":
			return [
				K.sph(0.2, v(0, 0.15, 0), STONE, v(1.2, 0.75, 1.0)),
				K.sph(0.11, v(0.14, 0.2, 0.08), STONE_D, v(1.1, 0.8, 1.0)),
			]
		"item_brick":
			return [
				K.box(v(0.26, 0.11, 0.16), v(-0.14, 0.055, 0.09), Models.BRICK),
				K.box(v(0.26, 0.11, 0.16), v(0.14, 0.055, 0.09), BRICK_D),
				K.box(v(0.26, 0.11, 0.16), v(-0.14, 0.055, -0.09), BRICK_D),
				K.box(v(0.26, 0.11, 0.16), v(0.14, 0.055, -0.09), Models.BRICK),
				K.box(v(0.26, 0.11, 0.16), v(0, 0.17, 0), Models.BRICK),
			]
		"item_water":
			return [
				K.cyl(0.19, 0.15, 0.3, v(0, 0.15, 0), Models.GREY_L, v(0, 0, 0), 10),
				K.cyl(0.165, 0.165, 0.03, v(0, 0.295, 0), Config.COL_WATER, v(0, 0, 0), 10),
				K.box(v(0.38, 0.03, 0.03), v(0, 0.36, 0), Models.GREY_D),
			]
		"item_hay":
			return [
				K.box(v(0.52, 0.3, 0.34), v(0, 0.15, 0), HAY),
				K.box(v(0.05, 0.31, 0.35), v(-0.13, 0.15, 0), Models.WOOD_D),
				K.box(v(0.05, 0.31, 0.35), v(0.13, 0.15, 0), Models.WOOD_D),
			]
		"item_scraps":
			return [
				K.sph(0.2, v(0, 0.12, 0), Color("7d6a45"), v(1.2, 0.6, 1.1)),
				K.sph(0.08, v(0.1, 0.2, 0.05), Models.GREEN_L),
				K.sph(0.07, v(-0.1, 0.19, -0.04), Models.ORANGE),
				K.sph(0.06, v(0, 0.22, -0.1), Models.RED),
			]
		"item_egg":
			return [K.sph(0.13, v(0, 0.14, 0), Color("fff4dc"), v(0.85, 1.1, 0.85))]
		"item_milk":
			return [
				K.cyl(0.13, 0.13, 0.3, v(0, 0.15, 0), Models.WHITE, v(0, 0, 0), 10),
				K.cyl(0.07, 0.11, 0.1, v(0, 0.35, 0), Models.WHITE, v(0, 0, 0), 10),
				K.cyl(0.075, 0.075, 0.05, v(0, 0.42, 0), Models.BLUE, v(0, 0, 0), 10),
			]
		"item_truffle":
			return [
				K.sph(0.15, v(0, 0.12, 0), Color("4a3728"), v(1.1, 0.8, 1.0)),
				K.sph(0.08, v(0.1, 0.17, 0.06), Color("5e4735")),
				K.sph(0.07, v(-0.09, 0.15, -0.07), Color("3a2a1e")),
			]
		"item_wool":
			return [
				K.sph(0.17, v(0, 0.16, 0), WOOL),
				K.sph(0.12, v(0.14, 0.14, 0.06), WOOL),
				K.sph(0.12, v(-0.13, 0.13, -0.05), Color("ebe5d8")),
				K.sph(0.1, v(0.02, 0.26, -0.04), WOOL),
			]
		"item_carton":
			return [
				K.box(v(0.5, 0.14, 0.3), v(0, 0.07, 0), Color("d9c9a3")),
				K.sph(0.07, v(-0.15, 0.16, 0.07), Color("fff4dc")), K.sph(0.07, v(0, 0.16, 0.07), Color("fff4dc")), K.sph(0.07, v(0.15, 0.16, 0.07), Color("fff4dc")),
				K.sph(0.07, v(-0.15, 0.16, -0.07), Color("fff4dc")), K.sph(0.07, v(0, 0.16, -0.07), Color("fff4dc")), K.sph(0.07, v(0.15, 0.16, -0.07), Color("fff4dc")),
			]
		"item_cheese":
			return [
				K.cyl(0.24, 0.24, 0.18, v(0, 0.09, 0), Color("f7c948"), v(0, 0, 0), 10),
				K.cyl(0.05, 0.05, 0.19, v(0.1, 0.09, 0.06), Color("e0a92e"), v(0, 0, 0), 6),
				K.cyl(0.04, 0.04, 0.19, v(-0.08, 0.09, -0.1), Color("e0a92e"), v(0, 0, 0), 6),
			]
		"item_cake":
			return [
				K.cyl(0.24, 0.24, 0.16, v(0, 0.08, 0), Color("e8b98a"), v(0, 0, 0), 12),
				K.cyl(0.25, 0.25, 0.06, v(0, 0.19, 0), Models.WHITE, v(0, 0, 0), 12),
				K.sph(0.06, v(0, 0.26, 0), Models.RED),
			]
		"item_cloth":
			return [
				K.cyl(0.13, 0.13, 0.5, v(0, 0.13, 0), Color("6aa9e0"), v(0, 0, 90), 10),
				K.cyl(0.135, 0.135, 0.08, v(0, 0.13, 0), WOOL, v(0, 0, 90), 10),
			]
		"icon_heart":
			return [
				K.sph(0.2, v(-0.15, 0.42, 0), Config.COL_HEART), K.sph(0.2, v(0.15, 0.42, 0), Config.COL_HEART),
				K.box(v(0.34, 0.34, 0.26), v(0, 0.26, 0), Config.COL_HEART, v(0, 0, 45)),
			]
		# ------------------------------------------------------------ gathering
		# Play-test 9: the trees to fell are eucalyptus, after the player's
		# drawing: a tall, slender, pale trunk flared brown at the foot, with
		# grey-brown patches of peeling bark; branches that fork up and out; and
		# drooping, ragged teal clumps of leaves at their tips.
		"wood_tree":
			var bark := Color("ece4d2")
			var patch := Color("b9a68a")
			var foot := Color("94704a")
			var leaf := Color("5c9c8a")
			var leaf_d := Color("44806f")
			var leaf_l := Color("86bcaa")
			# A limb from a to b (a cylinder turned along the line).
			var limb := func(a: Vector3, b: Vector3, r_end: float, r_start: float) -> Dictionary:
				var d := (b - a).normalized()
				var e := Basis(Quaternion(Vector3.UP, d)).get_euler()
				return K.cyl(r_end, r_start, a.distance_to(b), (a + b) * 0.5, bark, v(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z)), 6)
			var p: Array = [
				# The flared foot and the trunk.
				K.cyl(0.15, 0.26, 0.4, v(0, 0.2, 0), foot, v(0, 0, 0), 8),
				K.cyl(0.12, 0.15, 0.5, v(0, 0.65, 0), Color("c7ad8a"), v(0, 0, 0), 8),
				K.cyl(0.085, 0.12, 2.8, v(0, 2.3, 0), bark, v(0, 0, 0), 8),
				K.cyl(0.05, 0.085, 1.5, v(0.04, 4.45, 0), bark, v(0, 0, 3), 7),
				# Roots.
				K.box(v(0.38, 0.1, 0.11), v(0.2, 0.05, 0.04), foot, v(0, 15, -12)),
				K.box(v(0.11, 0.1, 0.34), v(-0.05, 0.05, 0.2), foot, v(12, -20, 0)),
				K.box(v(0.32, 0.09, 0.1), v(-0.19, 0.045, -0.09), foot, v(0, -30, 12)),
				# Peeling bark.
				K.box(v(0.04, 0.6, 0.1), v(0.1, 1.55, 0.05), patch, v(0, 25, 2)),
				K.box(v(0.04, 0.45, 0.09), v(-0.09, 2.35, 0.06), patch, v(0, -40, -2)),
				K.box(v(0.04, 0.5, 0.08), v(0.05, 3.1, -0.07), patch, v(0, 70, 3)),
				K.box(v(0.035, 0.35, 0.07), v(-0.06, 3.7, 0.04), patch, v(0, -15, -2)),
				# Branches, forking up and out.
				limb.call(v(0, 2.5, 0), v(0.95, 3.7, 0.12), 0.035, 0.07),
				limb.call(v(0, 2.15, 0), v(-0.9, 3.25, -0.15), 0.035, 0.07),
				limb.call(v(0.02, 3.55, 0), v(-0.5, 4.4, 0.4), 0.03, 0.06),
				limb.call(v(0.02, 3.8, 0), v(0.62, 4.55, -0.35), 0.03, 0.06),
				limb.call(v(0.45, 3.05, 0.06), v(0.15, 3.0, 0.62), 0.025, 0.04),
			]
			# Leaf clumps at the tips: a feathery tuft of narrow strands that fan
			# out and droop, darker below, lighter on top.
			var k := 0
			for c: Array in [[v(0.05, 5.1, 0.0), 0.75], [v(0.98, 3.8, 0.12), 0.65], [v(-0.92, 3.35, -0.15), 0.6],
					[v(-0.52, 4.5, 0.4), 0.58], [v(0.64, 4.65, -0.36), 0.58], [v(0.15, 3.05, 0.66), 0.42]]:
				var at: Vector3 = c[0]
				var r: float = c[1]
				p.append(K.sph(r * 0.55, at - v(0, r * 0.05, 0), leaf_d, v(1.0, 0.5, 1.0)))
				p.append(K.sph(r * 0.42, at + v(0, r * 0.1, 0), leaf, v(1.0, 0.5, 1.0)))
				# Lower ring: long, hanging strands.
				for j in 8:
					var yaw := j * 45.0 + k * 17.0
					var droop := 48.0 + 8.0 * float(j % 2)
					var length := r * (1.05 + 0.15 * float((j + k) % 3))
					var dir := Basis.from_euler(Vector3(deg_to_rad(droop), deg_to_rad(yaw), 0)) * Vector3(0, 0, 1)
					p.append(K.box(v(0.17, 0.035, length), at + dir * length * 0.5 - v(0, r * 0.08, 0), leaf_d if j % 2 == 0 else leaf, v(droop, yaw, 0)))
				# Upper ring: shorter, flatter strands.
				for j in 6:
					var yaw2 := j * 60.0 + 30.0 + k * 11.0
					var length2 := r * 0.8
					var dir2 := Basis.from_euler(Vector3(deg_to_rad(22.0), deg_to_rad(yaw2), 0)) * Vector3(0, 0, 1)
					p.append(K.box(v(0.16, 0.035, length2), at + dir2 * length2 * 0.5 + v(0, r * 0.12, 0), leaf if j % 2 == 0 else leaf_l, v(22.0, yaw2, 0)))
				# A tuft standing up in the middle.
				p.append(K.box(v(0.1, 0.035, r * 0.55), at + v(0, r * 0.32, 0), leaf_l, v(-60, k * 40.0, 0)))
				k += 1
			return p
		"wood_stump":
			return [
				K.cyl(0.22, 0.34, 0.42, v(0, 0.21, 0), Color("94704a"), v(0, 0, 0), 8),
				K.cyl(0.21, 0.21, 0.02, v(0, 0.43, 0), Color("e8c999"), v(0, 0, 0), 8),
				K.cyl(0.13, 0.13, 0.02, v(0, 0.445, 0), Color("d4ac76"), v(0, 0, 0), 8),
				K.cyl(0.05, 0.05, 0.02, v(0, 0.455, 0), Color("b98a5e"), v(0, 0, 0), 8),
				K.box(v(0.5, 0.12, 0.14), v(0.3, 0.06, 0.05), Color("94704a"), v(0, 15, -12)),
				K.box(v(0.14, 0.12, 0.45), v(-0.06, 0.06, 0.3), Color("94704a"), v(12, -20, 0)),
				K.box(v(0.4, 0.11, 0.13), v(-0.28, 0.05, -0.12), Color("94704a"), v(0, -30, 12)),
				K.box(v(0.18, 0.05, 0.07), v(0.42, 0.03, 0.35), Color("e8c999"), v(0, 35, 0)),
				K.box(v(0.14, 0.05, 0.06), v(-0.35, 0.03, 0.32), Color("e8c999"), v(0, -50, 0)),
			]
		"rock":
			return [
				K.sph(0.75, v(0, 0.45, 0), STONE, v(1.15, 0.8, 1.0)),
				K.sph(0.45, v(0.55, 0.3, 0.3), STONE_D, v(1, 0.8, 1)),
				K.sph(0.38, v(-0.5, 0.26, -0.3), Color("bdbdc6"), v(1, 0.75, 1)),
			]
		"rock_rubble":
			return [
				K.sph(0.22, v(0.2, 0.1, 0.1), STONE_D, v(1.2, 0.6, 1)), K.sph(0.18, v(-0.2, 0.09, -0.1), STONE, v(1.1, 0.6, 1)),
				K.sph(0.14, v(0, 0.08, 0.3), Color("bdbdc6"), v(1, 0.6, 1)),
			]
		# ------------------------------------------------------------ pens
		"trough_feed":
			return [
				K.box(v(1.5, 0.3, 0.6), v(0, 0.2, 0), Color("e2b23c")),
				K.box(v(1.3, 0.06, 0.4), v(0, 0.34, 0), Color("b98a24")),
				K.box(v(0.12, 0.2, 0.6), v(-0.6, 0.08, 0), Models.WOOD_D), K.box(v(0.12, 0.2, 0.6), v(0.6, 0.08, 0), Models.WOOD_D),
			]
		"trough_water":
			return [
				K.box(v(1.5, 0.3, 0.6), v(0, 0.2, 0), Models.BLUE),
				K.box(v(1.3, 0.06, 0.4), v(0, 0.34, 0), Config.COL_WATER),
				K.box(v(0.12, 0.2, 0.6), v(-0.6, 0.08, 0), Models.GREY_D), K.box(v(0.12, 0.2, 0.6), v(0.6, 0.08, 0), Models.GREY_D),
			]
		"pen_spot":
			return [
				K.cyl(0.85, 0.9, 0.1, v(0, 0.05, 0), HAY, v(0, 0, 0), 10),
				K.cyl(0.6, 0.65, 0.04, v(0, 0.11, 0), Color("d4ad45"), v(0, 0, 0), 10),
			]
		"pen_sign":
			return [
				K.box(v(0.1, 1.3, 0.1), v(0, 0.65, 0), Models.WOOD_D),
				K.box(v(0.9, 0.5, 0.08), v(0, 1.35, 0), Models.WOOD_L),
			]
		"animal_chicken":
			return [
				K.sph(0.24, v(0, 0.34, 0), Models.WHITE, v(0.9, 0.9, 1.15)),
				K.sph(0.15, v(0, 0.62, 0.17), Models.WHITE),
				K.box(v(0.07, 0.06, 0.12), v(0, 0.6, 0.33), Models.ORANGE),
				K.box(v(0.05, 0.1, 0.14), v(0, 0.77, 0.15), Models.RED),
				K.box(v(0.05, 0.2, 0.2), v(0, 0.45, -0.26), Models.WHITE, v(-30, 0, 0)),
				K.cyl(0.02, 0.02, 0.16, v(0.08, 0.08, 0), Models.ORANGE, v(0, 0, 0), 5), K.cyl(0.02, 0.02, 0.16, v(-0.08, 0.08, 0), Models.ORANGE, v(0, 0, 0), 5),
			]
		"animal_cow":
			return [
				K.box(v(0.7, 0.62, 1.25), v(0, 0.82, 0), COW),
				K.box(v(0.5, 0.48, 0.5), v(0, 1.05, 0.78), COW),
				K.box(v(0.36, 0.22, 0.2), v(0, 0.93, 1.06), Color("f2c9b8")),
				K.box(v(0.3, 0.28, 0.5), v(0.21, 0.9, -0.2), Models.WHITE), K.box(v(0.28, 0.26, 0.36), v(-0.22, 0.86, 0.3), Models.WHITE),
				K.box(v(0.08, 0.14, 0.08), v(0.2, 1.36, 0.72), Models.CREAM), K.box(v(0.08, 0.14, 0.08), v(-0.2, 1.36, 0.72), Models.CREAM),
				K.box(v(0.16, 0.5, 0.16), v(0.24, 0.26, 0.45), COW), K.box(v(0.16, 0.5, 0.16), v(-0.24, 0.26, 0.45), COW),
				K.box(v(0.16, 0.5, 0.16), v(0.24, 0.26, -0.45), COW), K.box(v(0.16, 0.5, 0.16), v(-0.24, 0.26, -0.45), COW),
				K.box(v(0.06, 0.45, 0.06), v(0, 0.8, -0.66), Color("6b4226"), v(20, 0, 0)),
			]
		"animal_pig":
			return [
				K.sph(0.38, v(0, 0.46, 0), PIG, v(0.95, 0.85, 1.35)),
				K.sph(0.26, v(0, 0.52, 0.5), PIG),
				K.cyl(0.11, 0.11, 0.1, v(0, 0.5, 0.74), Color("e58a9e"), v(90, 0, 0), 8),
				K.box(v(0.12, 0.14, 0.06), v(0.17, 0.74, 0.44), Color("e58a9e")), K.box(v(0.12, 0.14, 0.06), v(-0.17, 0.74, 0.44), Color("e58a9e")),
				K.box(v(0.13, 0.26, 0.13), v(0.18, 0.13, 0.28), PIG), K.box(v(0.13, 0.26, 0.13), v(-0.18, 0.13, 0.28), PIG),
				K.box(v(0.13, 0.26, 0.13), v(0.18, 0.13, -0.28), PIG), K.box(v(0.13, 0.26, 0.13), v(-0.18, 0.13, -0.28), PIG),
			]
		"animal_sheep":
			return [
				K.sph(0.42, v(0, 0.62, 0), WOOL, v(1, 0.9, 1.25)),
				K.sph(0.26, v(0.24, 0.72, -0.2), WOOL), K.sph(0.26, v(-0.24, 0.72, 0.15), WOOL), K.sph(0.24, v(0, 0.92, 0), WOOL),
				K.box(v(0.3, 0.32, 0.34), v(0, 0.72, 0.58), Color("3f3a36")),
				K.box(v(0.1, 0.34, 0.1), v(0.2, 0.17, 0.3), Color("3f3a36")), K.box(v(0.1, 0.34, 0.1), v(-0.2, 0.17, 0.3), Color("3f3a36")),
				K.box(v(0.1, 0.34, 0.1), v(0.2, 0.17, -0.3), Color("3f3a36")), K.box(v(0.1, 0.34, 0.1), v(-0.2, 0.17, -0.3), Color("3f3a36")),
			]
		# ------------------------------------------------------------ quality of life
		"compost_bin":
			# A green wheelie bin: ribbed body, wheels and a handle at the back.
			# Play-test 3: plain sides; the trash mark sits on the lid only (see DisposalBin).
			var p: Array = [K.box(v(1.04, 0.1, 0.94), v(0, 0.05, 0), BIN_GREEN_D)]
			p.append(K.box(v(1.1, 0.84, 1.0), v(0, 0.52, 0), BIN_GREEN))
			p.append(K.box(v(1.2, 0.09, 1.1), v(0, 0.94, 0), BIN_GREEN_D))
			for c: Array in [[-0.55, -0.5], [0.55, -0.5], [-0.55, 0.5], [0.55, 0.5]]:
				p.append(K.box(v(0.09, 0.84, 0.09), v(c[0], 0.52, c[1]), BIN_GREEN_D))
			# A moulded rib round the middle, so the plain sides still read as a bin.
			p.append(K.box(v(1.14, 0.07, 1.04), v(0, 0.6, 0), BIN_GREEN_D))
			for s: float in [-1.0, 1.0]:
				p.append(K.cyl(0.15, 0.15, 0.1, v(s * 0.42, 0.15, -0.56), Models.DARK, v(0, 0, 90), 10))
				p.append(K.cyl(0.06, 0.06, 0.12, v(s * 0.42, 0.15, -0.56), Models.GREY_L, v(0, 0, 90), 8))
				p.append(K.box(v(0.06, 0.18, 0.12), v(s * 0.3, 0.86, -0.58), Models.GREY_D))
			p.append(K.box(v(0.7, 0.07, 0.07), v(0, 0.93, -0.64), Models.GREY_D))
			return p
		"compost_lid":
			# Hinged at the back (z = -0.55 in the bin), a grip at the front.
			return [K.box(v(1.3, 0.1, 1.2), v(0, 0, 0), BIN_LID), K.box(v(1.1, 0.05, 1.0), v(0, 0.07, 0), BIN_GREEN),
				K.box(v(0.44, 0.08, 0.12), v(0, -0.02, 0.62), BIN_GREEN_D), K.box(v(1.0, 0.07, 0.08), v(0, -0.03, -0.6), BIN_GREEN_D)]
		"icon_trash":
			# A metal dustbin: the sign that marks every Compost Bin.
			var tc: Array = [K.cyl(0.3, 0.24, 0.62, v(0, 0.31, 0), Models.GREY_L, v(0, 0, 0), 16)]
			for ang: float in [-0.5, 0.0, 0.5]:
				tc.append(K.box(v(0.05, 0.5, 0.05), v(sin(ang) * 0.275, 0.32, cos(ang) * 0.275), Models.GREY, v(0, rad_to_deg(ang), 0)))
			tc.append(K.cyl(0.34, 0.34, 0.07, v(0, 0.66, 0), Models.GREY_D, v(0, 0, 0), 16))
			tc.append(K.cyl(0.2, 0.3, 0.06, v(0, 0.72, 0), Models.GREY_D, v(0, 0, 0), 16))
			tc.append(K.box(v(0.2, 0.06, 0.07), v(0, 0.8, 0), Models.DARK))
			return tc
		"horreo":
			# A small Galician hórreo, long axis along z: two pairs of granite
			# pillars ("pés") under round rat stones ("tornarratos"), a granite
			# sole, a chamber of wooden slats between granite posts, granite
			# gable ends, a terracotta roof, a cross on the -z gable and a
			# finial ("pináculo") on the +z one. Play-test 4: the doors are in
			# the middle of the long sides (x), where the pads are, each with a
			# granite step below it.
			var p: Array = []
			var L := 2.3           # chamber length (z)
			var W := 1.24          # chamber width (x)
			var y0 := 0.98         # chamber floor
			var H := 1.1           # chamber height
			for z: float in [-0.8, 0.8]:
				for x: float in [-0.45, 0.45]:
					p.append(K.box(v(0.22, 0.68, 0.22), v(x, 0.34, z), HORREO_GRANITE_D))
					p.append(K.box(v(0.16, 0.08, 0.16), v(x, 0.72, z), HORREO_GRANITE))
					p.append(K.cyl(0.25, 0.23, 0.08, v(x, 0.8, z), HORREO_GRANITE, Vector3.ZERO, 14))
			p.append(K.box(v(W + 0.16, 0.12, L + 0.16), v(0, 0.9, 0), HORREO_GRANITE))
			# Chamber: a dark core behind the slats, granite posts at the corners
			# and in the middle, a granite beam along each top edge.
			p.append(K.box(v(W - 0.2, H - 0.04, L - 0.2), v(0, y0 + H * 0.5, 0), HORREO_SHADOW))
			for z: float in [-L * 0.5 + 0.08, 0.0, L * 0.5 - 0.08]:
				for x: float in [-W * 0.5 + 0.08, W * 0.5 - 0.08]:
					p.append(K.box(v(0.16, H, 0.16), v(x, y0 + H * 0.5, z), HORREO_GRANITE))
			for x: float in [-W * 0.5 + 0.08, W * 0.5 - 0.08]:
				p.append(K.box(v(0.2, 0.12, L + 0.04), v(x, y0 + H + 0.02, 0), HORREO_GRANITE_D))
				p.append(K.box(v(0.18, 0.1, L - 0.1), v(x, y0 + 0.05, 0), HORREO_GRANITE_D))
			# Vertical slats on both long sides, with gaps for the air.
			var n := 5
			for half: float in [-1.0, 1.0]:
				for i in n:
					var z := half * (0.12 + (L * 0.5 - 0.26) * (float(i) + 0.5) / n)
					for x: float in [-W * 0.5 + 0.06, W * 0.5 - 0.06]:
						p.append(K.box(v(0.06, H - 0.18, 0.13), v(x, y0 + H * 0.5, z), Models.WOOD if i % 2 == 0 else HORREO_WOOD))
			# Gable ends: granite walls and triangles.
			for e: float in [-1.0, 1.0]:
				p.append(K.box(v(W - 0.3, H, 0.1), v(0, y0 + H * 0.5, e * (L * 0.5 - 0.06)), HORREO_GRANITE))
				p.append(prism(0.12, W + 0.1, 0.55, v(0, y0 + H + 0.08, e * (L * 0.5 - 0.06)), HORREO_GRANITE, true))
			# A door in the middle of each long side, a granite step below it.
			for e: float in [-1.0, 1.0]:
				p.append(K.box(v(0.07, 0.8, 0.56), v(e * W * 0.5, y0 + 0.48, 0), HORREO_GRANITE))
				p.append(K.box(v(0.06, 0.72, 0.46), v(e * (W * 0.5 + 0.02), y0 + 0.46, 0), Models.WOOD_D))
				p.append(K.box(v(0.07, 0.06, 0.06), v(e * (W * 0.5 + 0.04), y0 + 0.46, 0.14), Models.DARK))
				p.append(K.box(v(0.42, 0.5, 0.6), v(e * (W * 0.5 + 0.32), 0.25, 0), HORREO_GRANITE_D))
				p.append(K.box(v(0.3, 0.08, 0.64), v(e * (W * 0.5 + 0.28), 0.54, 0), HORREO_GRANITE))
			p.append_array(gable_roof(L + 0.4, W * 0.5 + 0.28, y0 + H + 0.12, 0.55, Vector3.ZERO, HORREO_TILE, HORREO_TILE_D, true, 3))
			# The cross over the -z gable, the finial over the +z one.
			var top := y0 + H + 0.12 + 0.55 + 0.18
			p.append(K.box(v(0.08, 0.5, 0.08), v(0, top + 0.22, -L * 0.5 - 0.18), HORREO_GRANITE))
			p.append(K.box(v(0.3, 0.08, 0.08), v(0, top + 0.32, -L * 0.5 - 0.18), HORREO_GRANITE))
			p.append(K.box(v(0.14, 0.12, 0.14), v(0, top + 0.03, L * 0.5 + 0.18), HORREO_GRANITE))
			p.append(K.cyl(0.0, 0.08, 0.36, v(0, top + 0.27, L * 0.5 + 0.18), HORREO_GRANITE, Vector3.ZERO, 6))
			p.append(K.sph(0.05, v(0, top + 0.47, L * 0.5 + 0.18), HORREO_GRANITE))
			return p
		"orders_board":
			return [
				K.box(v(0.12, 1.9, 0.12), v(-0.9, 0.95, 0), Models.WOOD_D), K.box(v(0.12, 1.9, 0.12), v(0.9, 0.95, 0), Models.WOOD_D),
				K.box(v(2.0, 1.1, 0.1), v(0, 1.4, 0), Models.WOOD), K.box(v(1.8, 0.9, 0.06), v(0, 1.4, 0.06), Models.CREAM),
				K.box(v(0.4, 0.5, 0.03), v(-0.55, 1.45, 0.1), Models.WHITE, v(0, 0, 4)), K.box(v(0.4, 0.5, 0.03), v(0, 1.4, 0.1), Color("ffe9a8"), v(0, 0, -3)),
				K.box(v(0.4, 0.5, 0.03), v(0.55, 1.45, 0.1), Models.WHITE, v(0, 0, 2)), K.box(v(2.2, 0.12, 0.3), v(0, 2.0, 0), ROOF_RED),
			]
		"wheelbarrow":
			return [
				K.box(v(0.95, 0.1, 1.0), v(0, 0.45, 0.15), Models.GREEN_D),
				K.box(v(0.08, 0.3, 1.0), v(-0.46, 0.62, 0.15), Models.GREEN), K.box(v(0.08, 0.3, 1.0), v(0.46, 0.62, 0.15), Models.GREEN),
				K.box(v(0.95, 0.3, 0.08), v(0, 0.62, 0.64), Models.GREEN),
				K.cyl(0.24, 0.24, 0.14, v(0, 0.24, 0.72), Models.DARK, v(0, 0, 90), 10),
				K.box(v(0.07, 0.07, 0.9), v(-0.4, 0.55, -0.65), Models.WOOD_D), K.box(v(0.07, 0.07, 0.9), v(0.4, 0.55, -0.65), Models.WOOD_D),
			]
		"bicycle":
			# A farm bike seen from above: two wheels, a red frame, a saddle and a
			# wicker basket over the front wheel (the stack rides in it).
			var red := Color("c8402e")
			var p: Array = []
			for wz: float in [-0.55, 0.62]:
				p.append(K.cyl(0.34, 0.34, 0.07, v(0, 0.34, wz), Models.DARK, v(0, 0, 90), 14))
				p.append(K.cyl(0.24, 0.24, 0.08, v(0, 0.34, wz), Models.GREY_L, v(0, 0, 90), 10))
			p.append(K.box(v(0.07, 0.07, 1.05), v(0, 0.62, 0.02), red, v(-8, 0, 0)))
			p.append(K.box(v(0.07, 0.5, 0.07), v(0, 0.5, -0.28), red, v(-15, 0, 0)))
			p.append(K.box(v(0.07, 0.55, 0.07), v(0, 0.55, 0.5), red, v(18, 0, 0)))
			p.append(K.box(v(0.2, 0.06, 0.3), v(0, 0.82, -0.3), Models.DARK))
			p.append(K.box(v(0.62, 0.06, 0.06), v(0, 0.88, 0.48), Models.DARK))
			p.append(K.box(v(0.6, 0.04, 0.5), v(0, 0.86, 0.8), Color("b9874a")))
			p.append(K.box(v(0.6, 0.22, 0.05), v(0, 0.96, 1.04), Color("c99a5a")))
			p.append(K.box(v(0.6, 0.22, 0.05), v(0, 0.96, 0.56), Color("c99a5a")))
			p.append(K.box(v(0.05, 0.22, 0.5), v(-0.3, 0.96, 0.8), Color("c99a5a")))
			p.append(K.box(v(0.05, 0.22, 0.5), v(0.3, 0.96, 0.8), Color("c99a5a")))
			p.append(K.box(v(0.62, 0.05, 0.07), v(0, 1.07, 1.04), Color("9c6a3a")))
			return p
		"cargo_crate":
			return [K.box(v(0.56, 0.42, 0.56), v(0, 0.21, 0), Models.WOOD_L), K.box(v(0.6, 0.08, 0.6), v(0, 0.21, 0), Models.WOOD_D)]
		# ------------------------------------------------------------ play-test 5
		"tall_grass":
			# Play-test 7: a tussock, a low round tuft with tapering blades that
			# bend outwards (three rings, longest in the middle) and two seed
			# stalks with a corn-like head. Fewer, wider blades read cleaner
			# under the outline than many thin sticks.
			var p: Array = [K.dome(0.36, v(0, 0.0, 0), Color("4f8a32"), v(1.0, 0.55, 1.0)),
				K.dome(0.26, v(0.05, 0.05, -0.04), Color("5f9c3a"), v(1.0, 0.7, 1.0))]
			var greens := [Color("6fae3e"), Color("86c24a"), Color("5c9a36"), Color("9ccf58"), Color("78b844")]
			var rings := [[6, 0.26, 0.5, 34.0], [5, 0.15, 0.72, 20.0], [3, 0.05, 0.9, 8.0]]
			var n := 0
			for ring: Array in rings:
				for i in int(ring[0]):
					var a := TAU * (i + 0.5 * _noise(23, n, 1)) / float(ring[0]) + float(ring[1]) * 3.0
					var r: float = ring[1]
					var h: float = float(ring[2]) * (0.85 + 0.3 * _noise(29, n, 2))
					var lean: float = float(ring[3]) + 10.0 * _noise(31, n, 3)
					var col: Color = greens[n % greens.size()]
					# A blade: a flat-sided cone, leaning away from the middle.
					p.append(K.cyl(0.006, 0.11, h, v(cos(a) * r, 0.12 + h * 0.5 * cos(deg_to_rad(lean)), sin(a) * r)
						+ v(cos(a), 0, sin(a)) * (h * 0.5 * sin(deg_to_rad(lean))), col,
						v(lean * sin(a), 0, -lean * cos(a)), 3))
					n += 1
			for i in 2:
				var a2 := 0.9 + i * 2.6
				var lean2 := 12.0
				var h2 := 1.05 + 0.1 * i
				var tip := v(cos(a2) * 0.08, 0.12, sin(a2) * 0.08) + v(cos(a2), 0, sin(a2)) * (h2 * sin(deg_to_rad(lean2))) + v(0, h2 * cos(deg_to_rad(lean2)), 0)
				p.append(K.cyl(0.012, 0.018, h2, (v(cos(a2) * 0.08, 0.12, sin(a2) * 0.08) + tip) * 0.5, Color("8fb84e"), v(lean2 * sin(a2), 0, -lean2 * cos(a2)), 4))
				p.append(K.sph(0.5, tip + v(0, 0.06, 0), Color("d9c56a"), v(0.075, 0.2, 0.075), v(lean2 * sin(a2), 0, -lean2 * cos(a2))))
			return p
		"grass_stubble":
			var p: Array = [K.box(v(0.7, 0.02, 0.7), v(0, 0.012, 0), Color("b7cf7a"), v(0, 30, 0))]
			for i in 5:
				var a := i * 1.3
				p.append(K.box(v(0.07, 0.12, 0.03), v(cos(a) * 0.2, 0.06, sin(a) * 0.2), Color("8fbf55"), v(0, -rad_to_deg(a), 0)))
			return p
		"item_cut_grass":
			# A small sheaf tied with twine.
			var p: Array = []
			for i in 5:
				p.append(K.box(v(0.5, 0.045, 0.06), v(0, 0.05 + (i % 2) * 0.035, -0.12 + i * 0.06), [Color("7fbf45"), Color("93cc52"), Color("6aa83a")][i % 3], v(0, (i - 2) * 5.0, 0)))
			p.append(K.box(v(0.05, 0.12, 0.34), v(0, 0.07, 0), Color("c9a66b")))
			return p
		"water_mill":
			# Play-test 5: a Galician water mill ("muíño") in granite, with a
			# tiled roof. Local +z is the river side: the wheel (the spinner)
			# hangs there on its axle between the wall and a pier in the water.
			# The door is on the -x side, where the corn goes in.
			var p: Array = [K.box(v(3.0, 0.2, 3.9), v(0, 0.1, -0.2), GRANITE_JOINT)]
			p.append_array(granite_walls(2.7, 3.5, 2.3, 0.2, v(0, 0, -0.2), 31))
			p.append(prism(3.44, 2.7, 0.95, v(0, 2.5, -0.2), GRANITE[1], true))
			p.append_array(gable_roof(3.9, 1.6, 2.4, 1.05, v(0, 0, -0.2), URALITA, URALITA_D, true, 3, GRANITE_L))
			# Door and a small window on the door side (-x), a window on +x.
			p.append(K.box(v(0.08, 1.5, 0.9), v(-1.38, 0.95, -0.9), WOOD_SHUTTER))
			p.append(K.box(v(0.1, 0.16, 1.2), v(-1.39, 1.78, -0.9), GRANITE_L))
			for k in 3:
				p.append(K.box(v(0.1, 1.44, 0.03), v(-1.4, 0.95, -1.2 + k * 0.3), WOOD_SHUTTER.darkened(0.2)))
			p.append_array(window(v(-1.36, 1.45, 0.55), 0.5, 0.5, true, -1.0, WOOD_SHUTTER, false))
			p.append_array(window(v(1.36, 1.45, -0.3), 0.5, 0.5, true, 1.0, WOOD_SHUTTER, false))
			# The axle's bearing on the river wall, and the pier in the water.
			p.append(K.box(v(0.5, 0.5, 0.16), v(0, 1.45, 1.6), GRANITE_L))
			p.append(K.box(v(0.9, 2.2, 0.5), v(0, 0.7, 3.85), GRANITE[3]))
			p.append(K.box(v(1.0, 0.14, 0.6), v(0, 1.85, 3.85), GRANITE_L))
			p.append(K.box(v(0.5, 0.3, 0.3), v(0, 1.5, 3.7), GRANITE_JOINT))
			# The flume: a wooden trough that pours water onto the wheel.
			p.append(K.box(v(2.6, 0.08, 0.6), v(1.75, 3.12, 2.9), Models.WOOD, v(0, 0, -5)))
			for side: float in [-0.3, 0.3]:
				p.append(K.box(v(2.6, 0.22, 0.06), v(1.75, 3.22, 2.9 + side), Models.WOOD_D, v(0, 0, -5)))
			p.append(K.box(v(2.5, 0.03, 0.46), v(1.75, 3.19, 2.9), Config.COL_WATER, v(0, 0, -5)))
			for px: float in [1.4, 2.8]:
				p.append(K.box(v(0.14, 3.2, 0.14), v(px, 1.5, 2.55), Models.WOOD_D))
			# Sacks of flour by the door.
			p.append(K.sph(0.5, v(-1.75, 0.26, 0.6), Furniture.BURLAP, v(0.6, 0.5, 0.5)))
			p.append(K.sph(0.5, v(-1.8, 0.24, 1.15), Furniture.BURLAP_D, v(0.55, 0.46, 0.5)))
			# Moss at the foot of the river wall.
			for k in 4:
				p.append(K.sph(0.5, v(-1.0 + k * 0.65, 0.3, 1.58), Color("6f9a4a") if k % 2 == 0 else Color("84aa55"), v(0.5, 0.3, 0.12)))
			return p
		"water_mill_spinner":
			# The wheel, built around its axle (local z): two rims of twelve
			# felloes, spokes, and paddles between the rims.
			var p: Array = [K.cyl(0.14, 0.14, 2.3, v(0, 0, 0), Models.WOOD_D, v(90, 0, 0), 8),
				K.cyl(0.3, 0.3, 0.8, v(0, 0, 0), Models.WOOD, v(90, 0, 0), 10)]
			var rad := 1.5
			for i in 12:
				var a := TAU * i / 12.0
				var deg := rad_to_deg(a)
				for z: float in [-0.3, 0.3]:
					p.append(K.box(v(0.84, 0.12, 0.08), v(cos(a) * rad, sin(a) * rad, z), Models.WOOD_D, v(0, 0, deg + 90.0)))
				# Paddles catch the water.
				p.append(K.box(v(0.42, 0.05, 0.62), v(cos(a) * (rad - 0.06), sin(a) * (rad - 0.06), 0), Models.WOOD_L, v(0, 0, deg)))
				if i % 2 == 0:
					for z2: float in [-0.3, 0.3]:
						p.append(K.box(v(rad, 0.08, 0.06), v(cos(a) * rad * 0.5, sin(a) * rad * 0.5, z2), Models.WOOD, v(0, 0, deg)))
			return p
		"range":
			# The Sauce Kitchen: a cast-iron range ("cociña de ferro") under a
			# stone chimney hood, a copper pot of sauce on the hob. Front: +z.
			var iron := Color("3a3d44")
			var p: Array = [K.box(v(2.0, 0.86, 0.95), v(0, 0.48, -0.1), iron),
				K.box(v(2.1, 0.08, 1.05), v(0, 0.95, -0.1), Color("55595f")),
				K.box(v(2.0, 0.1, 0.9), v(0, 0.05, -0.1), Models.DARK)]
			# Oven doors, the fire door, and the brass rail along the front.
			p.append(K.box(v(0.7, 0.44, 0.04), v(0.55, 0.52, 0.39), Color("4a4e55")))
			p.append(K.box(v(0.3, 0.05, 0.06), v(0.55, 0.66, 0.42), Models.GOLD))
			p.append(K.box(v(0.5, 0.3, 0.04), v(-0.55, 0.6, 0.39), Color("4a4e55")))
			p.append(K.box(v(0.34, 0.14, 0.05), v(-0.55, 0.58, 0.4), Models.ORANGE))
			p.append(K.cyl(0.025, 0.025, 2.0, v(0, 0.86, 0.47), Models.GOLD, v(0, 0, 90), 6))
			for hx: float in [-0.45, 0.5]:
				p.append(K.cyl(0.26, 0.26, 0.02, v(hx, 1.0, -0.1), Models.DARK, Vector3.ZERO, 12))
			# The copper pot (the spoon in it is the spinner) and a small pan.
			p.append(K.cyl(0.36, 0.3, 0.42, v(-0.45, 1.21, -0.1), Color("c8743a"), Vector3.ZERO, 12))
			p.append(K.cyl(0.32, 0.32, 0.03, v(-0.45, 1.41, -0.1), Color("c8281e"), Vector3.ZERO, 12))
			p.append(K.cyl(0.2, 0.17, 0.1, v(0.5, 1.05, -0.1), Models.DARK, Vector3.ZERO, 10))
			p.append(K.box(v(0.34, 0.03, 0.05), v(0.82, 1.08, -0.1), Models.DARK))
			# The hood: granite, on two corbels, with the flue going up.
			p.append(K.box(v(2.3, 0.6, 0.5), v(0, 2.2, -0.42), GRANITE[0]))
			p.append(K.box(v(2.4, 0.1, 0.6), v(0, 1.88, -0.4), GRANITE_L))
			p.append(K.box(v(0.9, 1.0, 0.44), v(0, 2.95, -0.44), GRANITE[1]))
			for cx: float in [-1.05, 1.05]:
				p.append(K.box(v(0.16, 1.9, 0.3), v(cx, 0.95, -0.5), GRANITE[3]))
			# Strings of chouriços and garlic hanging from the hood.
			for k in 4:
				p.append(K.sph(0.5, v(-0.75 + k * 0.5, 1.68, -0.2), Color("a8322a") if k % 2 == 0 else Color("efe6d0"), v(0.1, 0.28, 0.1)))
			return p
		"backpack":
			# Play-test 8: a wooden carrying frame on the back (a "cacharro" for
			# the farm), in the character's own space (front +z): what is
			# carried sits on its shelf at y 0.62, z -0.44, instead of floating.
			var leather := Color("7a4a2a")
			var wicker := Color("d2a865")
			var p: Array = [
				K.box(v(0.52, 0.05, 0.4), v(0, 0.585, -0.44), Models.WOOD_D),          # the shelf
				K.box(v(0.52, 0.07, 0.04), v(0, 0.63, -0.63), Models.WOOD),            # its lip
				K.box(v(0.44, 0.5, 0.05), v(0, 0.86, -0.27), wicker),                   # the woven back
			]
			for sx: float in [-0.23, 0.23]:
				p.append(K.box(v(0.05, 0.72, 0.05), v(sx, 0.9, -0.27), Models.WOOD_D))  # the rails
				p.append(K.box(v(0.04, 0.05, 0.36), v(sx, 0.6, -0.44), Models.WOOD))     # shelf runners
				p.append(K.box(v(0.07, 0.03, 0.3), v(sx * 0.62, 1.06, -0.13), leather))   # straps over the shoulders
				p.append(K.box(v(0.07, 0.36, 0.03), v(sx * 0.62, 0.9, 0.01), leather, v(-8, 0, 0)))
			for k in 3:
				p.append(K.box(v(0.44, 0.02, 0.055), v(0, 0.68 + k * 0.15, -0.26), Color("b88a4c")))
			return p
		"caldo_stove":
			# Play-test 7: the Caldo Pot's stove in the Farmhouse's Caldo Room: a
			# granite firebox with an iron top against the wall, the big copper
			# pot of caldo on it, a hood and flue up the wall, clay bowls along the edge
			# (play-test 24: it was the jam pan and its jars).
			# Front: +z.
			var iron := Color("3a3d44")
			var p: Array = granite_walls(1.9, 1.2, 0.7, 0.0, v(0, 0, -0.2), 113)
			p.append(K.box(v(2.0, 0.08, 1.3), v(0, 0.74, -0.2), iron))
			p.append(K.box(v(0.5, 0.3, 0.05), v(-0.45, 0.36, 0.42), Models.DARK))
			p.append(K.box(v(0.36, 0.16, 0.06), v(-0.45, 0.33, 0.43), Models.ORANGE))
			p.append(K.cyl(0.025, 0.025, 1.9, v(0, 0.62, 0.45), Models.GOLD, v(0, 0, 90), 6))
			# The pot: wide, full of green caldo, with a long handle; kale and
			# pieces of potato in it.
			p.append(K.cyl(0.5, 0.4, 0.3, v(-0.2, 0.93, -0.2), Color("c8743a"), Vector3.ZERO, 14))
			p.append(K.cyl(0.46, 0.46, 0.03, v(-0.2, 1.05, -0.2), Color("86b060"), Vector3.ZERO, 14))
			p.append(K.box(v(0.5, 0.04, 0.06), v(0.48, 1.0, -0.2), Color("a85e2c")))
			for k in 4:
				p.append(K.sph(0.06, v(-0.4 + k * 0.13, 1.07, -0.1 - (k % 2) * 0.15), Models.CREAM if k % 2 == 0 else Models.KALE, v(1.2, 0.5, 1.0)))
			# Bowls ("cuncas") waiting on the stove's edge.
			for k in 3:
				p.append(K.cyl(0.1, 0.06, 0.1, v(0.55 + (k % 2) * 0.2, 0.83, -0.55 + k * 0.2), Models.CLAY, Vector3.ZERO, 8))
				p.append(K.cyl(0.105, 0.105, 0.02, v(0.55 + (k % 2) * 0.2, 0.89, -0.55 + k * 0.2), Models.CLAY_D, Vector3.ZERO, 8))
			# The hood on two corbels and the flue up the wall.
			p.append(K.box(v(2.0, 0.45, 0.55), v(0, 2.05, -0.62), GRANITE[0]))
			p.append(K.box(v(2.1, 0.1, 0.62), v(0, 1.8, -0.6), GRANITE_L))
			p.append(K.box(v(0.8, 0.9, 0.42), v(0, 2.7, -0.7), GRANITE[1]))
			for cx: float in [-0.92, 0.92]:
				p.append(K.box(v(0.16, 1.05, 0.3), v(cx, 1.27, -0.7), GRANITE[3]))
			# Strings of chourizos smoking under the hood.
			for k in 4:
				p.append(K.sph(0.5, v(-0.6 + k * 0.4, 1.6, -0.5), Color("8f2f2a") if k % 2 == 0 else Color("a33a30"), v(0.08, 0.24, 0.08)))
			return p
		"loom_frame":
			# Play-test 7: the Loom in the Farmhouse's old cottage: a wooden floor
			# loom (warp beam at the back, the weaving at the front, heddles in
			# between) with its bench. Front: +z.
			var p: Array = []
			for x: float in [-0.95, 0.95]:
				for z: float in [-0.6, 0.5]:
					p.append(K.box(v(0.1, 1.7 if z < 0.0 else 1.0, 0.1), v(x, 0.85 if z < 0.0 else 0.5, z), Models.WOOD_D))
				p.append(K.box(v(0.1, 0.1, 1.2), v(x, 1.65, -0.05), Models.WOOD_D))
				p.append(K.box(v(0.08, 0.08, 1.2), v(x, 0.12, -0.05), Models.WOOD_D))
			p.append(K.box(v(2.0, 0.1, 0.1), v(0, 1.65, -0.6), Models.WOOD))
			p.append(K.cyl(0.11, 0.11, 1.8, v(0, 0.75, -0.6), Models.WOOD, v(0, 0, 90), 10))
			p.append(K.cyl(0.13, 0.13, 1.7, v(0, 0.75, -0.6), WOOL, v(0, 0, 90), 10))
			p.append(K.box(v(1.95, 0.1, 0.12), v(0, 0.95, 0.5), Models.WOOD))
			# The warp: threads from the beam over the heddles to the front.
			p.append(K.box(v(1.6, 0.015, 1.12), v(0, 0.88, -0.05), WOOL, v(-6, 0, 0)))
			for k in 9:
				p.append(K.box(v(0.012, 0.02, 1.1), v(-0.72 + k * 0.18, 0.9, -0.05), Color("e3dccd"), v(-6, 0, 0)))
			# The woven cloth at the front, rolling onto the breast beam.
			p.append(K.box(v(1.6, 0.03, 0.36), v(0, 0.94, 0.3), Color("7b5ea7")))
			p.append(K.box(v(1.6, 0.032, 0.08), v(0, 0.945, 0.22), Color("e9c46a")))
			# The heddle frames hanging from the top beams, and the treadles.
			for hz: float in [-0.12, 0.04]:
				p.append(K.box(v(1.7, 0.6, 0.04), v(0, 1.2, hz), Models.WOOD_L))
				p.append(K.box(v(1.6, 0.5, 0.045), v(0, 1.2, hz), Color("efe6d0")))
			p.append(K.box(v(1.9, 0.06, 0.06), v(0, 1.62, -0.04), Models.WOOD_D))
			for k in 4:
				p.append(K.box(v(0.1, 0.04, 0.8), v(-0.36 + k * 0.24, 0.1, 0.05), Models.WOOD_L, v(8, 0, 0)))
			# A shuttle on the cloth, and the weaver's bench.
			p.append(K.box(v(0.32, 0.05, 0.07), v(0.3, 0.98, 0.32), Models.WOOD_D))
			p.append(K.box(v(1.3, 0.07, 0.32), v(0, 0.5, 0.95), Models.WOOD))
			for bx: float in [-0.5, 0.5]:
				p.append(K.box(v(0.07, 0.48, 0.28), v(bx, 0.24, 0.95), Models.WOOD_D))
			return p
		"range_spinner":
			return [K.box(v(0.06, 0.8, 0.06), v(0.16, 0.4, 0), Models.WOOD_L, v(0, 0, -14))]
		"bread_oven":
			# The Bakery: a Galician stone oven ("forno"): a granite base with a
			# wood store, a domed vault, the mouth glowing on +z, a flue behind.
			var p: Array = granite_walls(2.2, 2.3, 0.95, 0.0, Vector3.ZERO, 47)
			p.append(K.box(v(2.3, 0.1, 2.4), v(0, 1.0, 0), GRANITE_L))
			p.append(K.dome(1.05, v(0, 1.05, -0.05), GRANITE[0], v(1.0, 0.92, 1.05)))
			# Rings of darker stone round the vault.
			p.append(K.cyl(1.07, 1.09, 0.14, v(0, 1.12, -0.05), GRANITE[3], Vector3.ZERO, 16))
			# The mouth: an arch, the fire and a ledge.
			p.append(K.box(v(0.9, 0.62, 0.3), v(0, 1.36, 0.98), GRANITE[1]))
			p.append(K.box(v(0.62, 0.42, 0.32), v(0, 1.28, 1.0), Models.DARK))
			p.append(K.box(v(0.5, 0.26, 0.33), v(0, 1.2, 1.0), Models.ORANGE))
			p.append(K.box(v(0.3, 0.14, 0.34), v(0, 1.16, 1.0), Color("ffd24a")))
			p.append(K.box(v(1.1, 0.07, 0.36), v(0, 1.03, 1.2), GRANITE_L))
			# The wood store under it.
			p.append(K.box(v(1.0, 0.56, 0.2), v(0, 0.36, 1.08), Models.DARK))
			for i in 5:
				p.append(K.cyl(0.1, 0.1, 0.3, v(-0.34 + (i % 3) * 0.34, 0.2 + (i / 3) * 0.2, 1.1), Color("9c6a3a") if i % 2 == 0 else Models.WOOD_L, v(90, 0, 0), 8))
			# The flue, and a peel leaning on the side.
			p.append(K.box(v(0.5, 1.5, 0.5), v(0, 2.45, -0.75), GRANITE[2]))
			p.append(K.box(v(0.6, 0.1, 0.6), v(0, 3.22, -0.75), GRANITE_JOINT))
			p.append(K.cyl(0.03, 0.03, 1.8, v(1.22, 0.9, 0.6), Models.WOOD_L, v(8, 0, 0), 6))
			p.append(K.box(v(0.06, 0.4, 0.34), v(1.22, 1.85, 0.72), Models.WOOD_L, v(8, 0, 0)))
			return p
		"roof_works":
			# The Farmhouse's works: the builders' yard in the garden, by the
			# house. What is paid for is stacked here (stone, beams, planks on
			# bearers, sheets of uralita for the roof, lime and a tub of
			# mortar); the house itself goes up when the last of it is there.
			# (Play-test 22: it was a scaffold tower with a ladder, standing on
			# its own in the grass, metres from the walls it was for.)
			var p: Array = []
			# Dressed stone, stacked three, two and one deep.
			for layer in 3:
				for i in 3 - layer:
					for j in 2:
						p.append(K.box(v(0.5, 0.26, 0.4), v(-1.05 + layer * 0.27 + i * 0.54, 0.13 + layer * 0.26, -0.78 + j * 0.43), GRANITE[(i + j + layer) % 4]))
			# Beams.
			for layer in 3:
				for i in 3 - (1 if layer == 2 else 0):
					p.append(K.box(v(2.3, 0.15, 0.17), v(-0.15 + (layer % 2) * 0.06, 0.08 + layer * 0.155, 0.36 + i * 0.2 + (0.1 if layer == 2 else 0.0)), Models.WOOD if (i + layer) % 2 == 0 else Models.WOOD_L))
			# Sheets of uralita for the roof, in two stacks, a rib showing on each.
			for stack in 2:
				for i in 5:
					var sc := v(0.62 + stack * 0.95, 0.04 + i * 0.07, -0.62)
					p.append(K.box(v(0.82, 0.06, 0.6), sc, URALITA if i % 2 == 0 else URALITA_D, v(0, (i % 3 - 1) * 3.0, 0)))
				for r in 3:
					p.append(K.box(v(0.1, 0.035, 0.6), v(0.36 + stack * 0.95 + r * 0.26, 0.375, -0.62), URALITA_D))
			# Planks, stacked on two bearers.
			for bx: float in [1.4, 2.4]:
				p.append(K.box(v(0.1, 0.08, 0.75), v(bx, 0.04, 0.6), Models.WOOD_D))
			for layer in 3:
				for i in 3:
					p.append(K.box(v(1.7, 0.05, 0.2), v(1.9 + (layer % 2) * 0.05, 0.105 + layer * 0.052, 0.38 + i * 0.22), Models.WOOD_L if (i + layer) % 2 == 0 else Models.WOOD))
			# The mortar tub with its shovel, two sacks of lime and a bucket.
			p.append(K.box(v(0.8, 0.24, 0.55), v(2.3, 0.12, -0.62), Models.GREY_D))
			p.append(K.box(v(0.68, 0.03, 0.43), v(2.3, 0.245, -0.62), GRANITE[2]))
			p.append(K.box(v(0.05, 0.9, 0.05), v(2.52, 0.5, -0.5), Models.WOOD_L, v(18, 0, -14)))
			p.append(K.box(v(0.52, 0.17, 0.34), v(-0.95, 0.09, 1.3), Color("e6dcc4")))
			p.append(K.box(v(0.5, 0.17, 0.34), v(-0.9, 0.26, 1.28), Color("d9cdb0"), v(0, 14, 0)))
			p.append(K.cyl(0.15, 0.12, 0.24, v(-0.2, 0.12, 1.3), Models.GREY_D, Vector3.ZERO, 10))
			# A ladder laid along the front, for the day the roof goes on.
			for z: float in [1.18, 1.5]:
				p.append(K.box(v(2.3, 0.06, 0.06), v(1.45, 0.04, z), Models.WOOD_D))
			for i in 6:
				p.append(K.box(v(0.05, 0.05, 0.34), v(0.5 + i * 0.38, 0.045, 1.34), Models.WOOD_D))
			return p
		"sheep_cabin":
			# Play-test 5: the sheep's cabin, a low granite hut under slate
			# slabs with an open doorway and a hay rack. Door on +z.
			var p: Array = granite_walls(3.4, 2.6, 1.5, 0.0, Vector3.ZERO, 59)
			p.append(prism(3.38, 2.6, 0.8, v(0, 1.5, 0), GRANITE[1]))
			p.append_array(gable_roof(3.9, 1.55, 1.5, 0.9, Vector3.ZERO, URALITA, URALITA_D, false, 3, GRANITE_JOINT))
			p.append(K.box(v(1.0, 1.15, 0.1), v(-0.5, 0.58, 1.3), Color("2b241f")))
			p.append(K.box(v(1.3, 0.2, 0.16), v(-0.5, 1.25, 1.31), GRANITE_L))
			p.append(K.box(v(0.5, 0.4, 0.06), v(0.9, 1.0, 1.31), Color("2b241f")))
			# Straw spilling out of the door, a hay rack on the wall.
			p.append(K.box(v(1.1, 0.05, 0.6), v(-0.5, 0.03, 1.55), HAY))
			p.append(K.box(v(1.0, 0.5, 0.3), v(0.9, 0.5, 1.5), HAY))
			for k in 5:
				p.append(K.box(v(0.04, 0.6, 0.04), v(0.45 + k * 0.225, 0.5, 1.68), Models.WOOD_D, v(-12, 0, 0)))
			p.append(K.box(v(1.1, 0.06, 0.06), v(0.9, 0.82, 1.74), Models.WOOD_D))
			for k in 3:
				p.append(K.sph(0.5, v(-1.5 + k * 1.4, 0.2, -1.32), Color("6f9a4a"), v(0.6, 0.26, 0.14)))
			return p
		"caldo_house":
			# The Caldo Pot in Galician dress: granite, a tiled roof, a
			# green door and shutters, a copper pot of caldo outside.
			var p: Array = [K.box(v(2.6, 0.14, 2.2), v(0, 0.07, 0), GRANITE_JOINT)]
			p.append_array(granite_walls(2.4, 2.0, 1.5, 0.14, Vector3.ZERO, 71))
			p.append(prism(2.38, 2.0, 0.85, v(0, 1.64, 0), GRANITE[1]))
			p.append_array(gable_roof(2.9, 1.25, 1.64, 0.95, Vector3.ZERO, URALITA, URALITA_D, false, 3, GRANITE_L))
			p.append(K.box(v(0.62, 1.1, 0.08), v(0.45, 0.69, 1.01), Color("5d8f6c")))
			p.append(K.box(v(0.8, 0.14, 0.12), v(0.45, 1.3, 1.02), GRANITE_L))
			p.append_array(window(v(-0.55, 1.0, 1.0), 0.5, 0.46, false, 1.0, Color("5d8f6c"), true))
			p.append_array(window(v(1.2, 1.0, 0.1), 0.46, 0.44, true, 1.0, Color("5d8f6c"), false))
			p.append(K.box(v(0.34, 0.9, 0.34), v(-0.7, 2.35, -0.3), GRANITE[2]))
			p.append(K.box(v(0.42, 0.08, 0.42), v(-0.7, 2.84, -0.3), GRANITE_JOINT))
			p.append(K.cyl(0.4, 0.32, 0.42, v(1.65, 0.21, 0.75), Color("c8743a"), Vector3.ZERO, 10))
			p.append(K.cyl(0.35, 0.35, 0.04, v(1.65, 0.42, 0.75), Color("86b060"), Vector3.ZERO, 10))
			return p
		# ------------------------------------------------------------ workshops
		"sawmill":
			# Play-test 5: boards on a granite footing, under a slate roof.
			var p: Array = granite_walls(2.7, 2.3, 0.4, 0.0, Vector3.ZERO, 83)
			p.append_array(walls(2.6, 2.2, 1.2, Models.WOOD, Models.WOOD_D, 3, 0.4))
			p.append(prism(2.58, 2.2, 0.8, v(0, 1.6, 0), Models.WOOD_D))
			p.append_array(gable_roof(3.0, 1.35, 1.6, 0.9, Vector3.ZERO, URALITA, URALITA_D, false, 3, Models.WOOD_L))
			p.append(K.box(v(1.6, 0.14, 1.0), v(0, 0.75, 1.5), Models.WOOD_L))
			p.append(K.cyl(0.5, 0.5, 0.06, v(0, 1.0, 1.5), Models.GREY_L, v(0, 0, 90), 14))
			p.append(K.box(v(0.14, 0.75, 0.14), v(-0.7, 0.375, 1.9), Models.WOOD_D)); p.append(K.box(v(0.14, 0.75, 0.14), v(0.7, 0.375, 1.9), Models.WOOD_D))
			p.append(K.cyl(0.14, 0.14, 1.1, v(1.6, 0.14, 0.6), Color("9c6a3a"), v(90, 0, 0), 8)); p.append(K.cyl(0.14, 0.14, 1.1, v(1.6, 0.4, 0.6), Color("9c6a3a"), v(90, 0, 0), 8))
			return p
		"kiln":
			var p: Array = []
			for i in 5:
				p.append(K.cyl(1.15 - i * 0.13, 1.25 - i * 0.13, 0.45, v(0, 0.225 + i * 0.45, 0), Models.BRICK if i % 2 == 0 else BRICK_D, v(0, 0, 0), 10))
			p.append(K.cyl(0.3, 0.4, 0.7, v(0, 2.6, 0), Models.GREY_D, v(0, 0, 0), 8))
			p.append(K.box(v(0.7, 0.7, 0.2), v(0, 0.45, 1.15), Models.DARK)); p.append(K.box(v(0.5, 0.4, 0.22), v(0, 0.4, 1.17), Models.ORANGE))
			for i in 4:
				p.append(K.box(v(0.3, 0.14, 0.2), v(1.5, 0.07 + i * 0.14, -0.3 + (i % 2) * 0.1), Models.BRICK))
				p.append(K.box(v(0.3, 0.14, 0.2), v(-1.5, 0.07 + i * 0.14, 0.2 - (i % 2) * 0.1), BRICK_D))
			return p
		"well":
			var p: Array = []
			for i in 3:
				p.append(K.cyl(0.85, 0.9, 0.3, v(0, 0.15 + i * 0.3, 0), STONE if i % 2 == 0 else STONE_D, v(0, 0, 0), 10))
			# (Clear of the stone's top face at 0.9: the two used to flicker.)
			p.append(K.cyl(0.65, 0.65, 0.04, v(0, 0.915, 0), Config.COL_WATER, v(0, 0, 0), 10))
			p.append(K.box(v(0.14, 1.5, 0.14), v(-0.8, 1.5, 0), Models.WOOD_D)); p.append(K.box(v(0.14, 1.5, 0.14), v(0.8, 1.5, 0), Models.WOOD_D))
			p.append(K.cyl(0.08, 0.08, 1.7, v(0, 2.0, 0), Models.WOOD, v(0, 0, 90), 8))
			p.append_array(roof(1.7, 1.1, 2.2, ROOF_RED, Color("b04439"), 2))
			return p
		"baler":
			# Play-test 5: a granite press house with a boarded top (no more green tin).
			var p: Array = granite_walls(2.4, 1.8, 0.75, 0.0, Vector3.ZERO, 101)
			p.append_array(walls(2.44, 1.84, 0.55, Models.WOOD, Models.WOOD_D, 2, 0.75))
			p.append(K.box(v(2.6, 0.16, 2.0), v(0, 1.38, 0), HORREO_TILE_D))
			p.append(K.box(v(0.9, 0.8, 0.9), v(0, 1.85, 0), Models.GOLD)); p.append(K.box(v(1.1, 0.14, 1.1), v(0, 2.3, 0), Models.GOLD_D))
			p.append(K.box(v(0.6, 0.4, 0.5), v(1.6, 0.2, 0.5), HAY)); p.append(K.box(v(0.6, 0.4, 0.5), v(1.6, 0.6, 0.45), Color("d4ad45")))
			p.append(K.cyl(0.3, 0.3, 0.2, v(-1.3, 0.3, 0.6), Models.DARK, v(0, 0, 90), 10))
			return p
		"packer":
			var p: Array = walls(2.4, 2.0, 1.5, CREAM, Color("e6d7b0"), 3)
			p.append_array(roof(2.4, 2.0, 1.5, ROOF_RED, Color("b04439"), 3))
			p.append(K.box(v(0.9, 1.1, 0.1), v(0, 0.55, 1.0), Models.WOOD_D))
			p.append(K.sph(0.34, v(0, 2.55, 0), Color("fff4dc"), v(0.85, 1.1, 0.85)))
			p.append(K.box(v(0.7, 0.2, 0.5), v(1.5, 0.1, 0.6), Color("d9c9a3"))); p.append(K.box(v(0.7, 0.2, 0.5), v(1.5, 0.3, 0.6), Color("c9b98f")))
			return p
		"dairy":
			# Play-test 5: whitewash on a granite footing, a slate roof, a blue door.
			var p: Array = granite_walls(2.7, 2.2, 0.45, 0.0, Vector3.ZERO, 89)
			p.append_array(walls(2.6, 2.1, 1.15, Color("f2ede1"), Color("e9e2d2"), 3, 0.45))
			for cx: float in [-1.3, 1.3]:
				for cz: float in [-1.05, 1.05]:
					p.append(K.box(v(0.2, 1.6, 0.2), v(cx, 0.8, cz), GRANITE_L))
			p.append(prism(2.58, 2.1, 0.8, v(0, 1.6, 0), Color("f2ede1")))
			p.append_array(gable_roof(3.0, 1.3, 1.6, 0.9, Vector3.ZERO, URALITA, URALITA_D, false, 3, GRANITE_L))
			p.append(K.box(v(0.9, 1.2, 0.1), v(-0.5, 0.6, 1.05), Models.BLUE))
			p.append(K.box(v(0.6, 0.5, 0.08), v(0.7, 1.0, 1.05), Color("bfe3f5")))
			p.append(K.cyl(0.3, 0.3, 0.7, v(1.6, 0.35, 0.5), Models.GREY_L, v(0, 0, 0), 10)); p.append(K.cyl(0.2, 0.3, 0.2, v(1.6, 0.8, 0.5), Models.GREY_L, v(0, 0, 0), 10))
			p.append(K.cyl(0.3, 0.3, 0.2, v(0, 2.5, 0.2), Color("f7c948"), v(90, 0, 0), 10))
			return p
		"loom":
			# Play-test 5: granite below, a boarded weaving loft above, tiles on top.
			var p: Array = granite_walls(2.5, 2.0, 0.9, 0.0, Vector3.ZERO, 97)
			p.append_array(walls(2.56, 2.06, 0.6, Models.WOOD, Models.WOOD_D, 2, 0.9))
			p.append(prism(2.54, 2.06, 0.8, v(0, 1.5, 0), Models.WOOD_D))
			p.append_array(gable_roof(2.95, 1.28, 1.5, 0.9, Vector3.ZERO, URALITA, URALITA_D, false, 3, Models.WOOD_L))
			p.append(K.box(v(0.7, 0.5, 0.06), v(0.75, 1.2, 1.06), Color("7b5ea7")))
			p.append(K.box(v(0.9, 1.1, 0.1), v(0, 0.55, 1.0), Models.WOOD_D))
			p.append(K.cyl(0.2, 0.2, 0.8, v(1.55, 0.3, 0.5), Color("6aa9e0"), v(90, 0, 0), 10)); p.append(K.cyl(0.2, 0.2, 0.8, v(1.55, 0.7, 0.5), WOOL, v(90, 0, 0), 10))
			p.append(K.sph(0.3, v(-1.5, 0.3, 0.5), WOOL))
			return p
		# ------------------------------------------------------------ restoration buildings
		"old_barn":
			var p: Array = [K.box(v(5.2, 0.2, 3.8), v(0, 0.1, 0), STONE_D)]
			# Play-test 22: concrete blocks (it was red boards on a timber frame):
			# cast pillars at the corners and along the sides, six courses of
			# blocks, a galvanised sliding door, a pitched roof of uralita (it
			# was five brown steps).
			for x: float in [-2.4, -0.8, 0.8, 2.4]:
				for z: float in [-1.7, 1.7]:
					p.append(K.box(v(0.22, 2.4, 0.22), v(x, 1.4, z), BLOCK_L))
			p.append_array(walls(5.0, 3.6, 2.4, BLOCK, BLOCK, 6, 0.2))
			for z: float in [-1.72, 1.72]:
				p.append_array(block_joints(true, -2.5, 2.5, z, 0.2, 2.6, 0.18, BLOCK_H, 0.2))
			for x: float in [-2.42, 2.42]:
				p.append_array(block_joints(false, -1.64, 1.64, x, 0.2, 2.6, 0.18, BLOCK_H, 0.2))
			p.append(K.box(v(1.5, 1.85, 0.1), v(0, 1.13, 1.79), Models.DARK))
			p.append_array(sliding_door(v(0, 0.2, 1.81), 1.6, 1.9))
			p.append(K.box(v(1.9, 0.2, 0.2), v(0, 2.36, 1.78), BLOCK_L))
			p.append(prism(3.6, 5.0, 1.3, v(0, 2.6, 0), BLOCK, true))
			p.append_array(gable_roof(4.2, 2.75, 2.55, 1.4, Vector3.ZERO, URALITA, URALITA_D, true, 3, BLOCK_L))
			p.append(K.box(v(0.7, 0.6, 0.1), v(0, 3.1, 1.82), Models.WOOD_D))
			return p
		"gate_posts_stake":
			# The posts of a gate in a fence of stakes and wire: two stout stakes.
			return stake(v(1.75, 0, 0), 0, 0.2, 1.25) + stake(v(-1.75, 0, 0), 3, 0.2, 1.25)
		"up_fence":
			# The Wooden Fences upgrade: a length of rail fence.
			var p: Array = []
			for x: float in [-0.5, 0.5]:
				p.append(K.box(v(0.14, 0.75, 0.14), v(x, 0.375, 0), Models.WOOD_D))
			for y: float in [0.3, 0.58]:
				p.append(K.box(v(1.3, 0.1, 0.08), v(0, y, 0), Models.WOOD))
			return p
		"pad_land":
			# Play-test 23: a parcel for sale: a marco, a length of wire fence
			# and the meadow behind it.
			var p: Array = [K.box(v(1.5, 0.06, 0.9), v(0.1, 0.03, -0.35), Color("86ad52"))]
			p.append_array(marco(v(-0.55, 0, 0.1), 0, 0.72))
			p.append_array(stake(v(0.25, 0, 0.1), 1, 0.11, 0.8))
			p.append_array(stake(v(0.85, 0, 0.1), 2, 0.11, 0.8))
			for y: float in [0.3, 0.55, 0.8]:
				p.append(K.box(v(1.4, 0.035, 0.035), v(0.15, y, 0.1), WIRE))
			return p
		"pad_marco":
			# "Mover marcos": the boundary stone and the way it is pushed.
			var p: Array = marco(v(-0.3, 0, 0), 0, 0.95)
			p.append(K.box(v(0.5, 0.16, 0.16), v(0.45, 0.5, 0), Models.GOLD))
			p.append(K.box(v(0.34, 0.16, 0.16), v(0.72, 0.6, 0), Models.GOLD, v(0, 0, -40)))
			p.append(K.box(v(0.34, 0.16, 0.16), v(0.72, 0.4, 0), Models.GOLD, v(0, 0, 40)))
			return p
		"app_icon_barn":
			# The red barn of boards the Old Barn was until play-test 22. The
			# app's icon was drawn from it until play-test 24 (the icon is a
			# picture of a hórreo now: devtools/render_icons.gd).
			var p: Array = [K.box(v(5.2, 0.2, 3.8), v(0, 0.1, 0), STONE_D)]
			for x: float in [-2.4, -0.8, 0.8, 2.4]:
				for z: float in [-1.7, 1.7]:
					p.append(K.box(v(0.22, 2.4, 0.22), v(x, 1.4, z), Models.WOOD_D))
			p.append_array(walls(5.0, 3.6, 2.4, ROOF_RED, Color("b04439"), 6, 0.2))
			p.append(K.box(v(1.6, 1.9, 0.12), v(0, 1.15, 1.82), Models.WOOD_L)); p.append(K.box(v(1.6, 0.14, 0.14), v(0, 1.15, 1.9), Models.WHITE, v(0, 0, 45))); p.append(K.box(v(1.6, 0.14, 0.14), v(0, 1.15, 1.9), Models.WHITE, v(0, 0, -45)))
			p.append(prism(3.6, 5.0, 1.3, v(0, 2.6, 0), Color("b04439"), true))
			p.append_array(gable_roof(4.2, 2.75, 2.55, 1.4, Vector3.ZERO, URALITA, URALITA_D, true, 3))
			p.append(K.box(v(0.7, 0.6, 0.1), v(0, 3.1, 1.82), Models.WOOD_D))
			return p
		"cruceiro":
			# Play-test 22: a Galician cruceiro, where the Old Windmill stood:
			# three granite steps ("gradas"), a plinth, a slender eight-sided
			# shaft ("fuste") of drums, a capital and the cross, its figure
			# towards the path (+z). Lichen on the stone, moss at its foot.
			# (From the ground up: the works raise it in that order.)
			var p: Array = []
			for i in 3:
				var side := 2.6 - i * 0.62
				p.append(K.box(v(side, 0.24, side), v(0, 0.12 + i * 0.24, 0), HORREO_GRANITE_D if i % 2 == 0 else HORREO_GRANITE))
				p.append(K.box(v(side - 0.1, 0.03, side - 0.1), v(0, 0.245 + i * 0.24, 0), GRANITE_L))
			p.append(K.box(v(0.66, 0.46, 0.66), v(0, 0.95, 0), HORREO_GRANITE))
			p.append(K.cyl(0.26, 0.33, 0.12, v(0, 1.24, 0), GRANITE_L, v(0, 22.5, 0), 8))
			for i in 5:
				var r0 := 0.2 - i * 0.012
				p.append(K.cyl(r0 - 0.012, r0, 0.44, v(0, 1.52 + i * 0.44, 0), HORREO_GRANITE if i % 2 == 0 else GRANITE_L, v(0, 22.5, 0), 8))
			p.append(K.cyl(0.2, 0.16, 0.08, v(0, 3.54, 0), HORREO_GRANITE_D, v(0, 22.5, 0), 8))
			p.append(K.cyl(0.34, 0.17, 0.3, v(0, 3.73, 0), GRANITE_L, v(0, 22.5, 0), 8))
			p.append(K.box(v(0.62, 0.1, 0.62), v(0, 3.93, 0), HORREO_GRANITE))
			# The cross: its upright, its arms (a little thicker at their ends)
			# and its top; the figure on it, and the small one at its back.
			# It stands a quarter turn to the steps, facing the camera: seen
			# edge-on it was a post.
			var cross: Array = []
			cross.append(K.box(v(0.22, 1.56, 0.17), v(0, 4.76, 0), GRANITE_L))
			cross.append(K.box(v(1.1, 0.2, 0.17), v(0, 5.06, 0), GRANITE_L))
			for sx: float in [-1.0, 1.0]:
				cross.append(K.box(v(0.11, 0.28, 0.19), v(sx * 0.55, 5.06, 0), HORREO_GRANITE))
			cross.append(K.box(v(0.3, 0.11, 0.19), v(0, 5.54, 0), HORREO_GRANITE))
			cross.append(K.sph(0.09, v(0, 5.25, 0.13), HORREO_GRANITE_D))
			cross.append(K.box(v(0.15, 0.5, 0.08), v(0, 4.87, 0.12), HORREO_GRANITE_D))
			cross.append(K.box(v(0.72, 0.07, 0.07), v(0, 5.1, 0.12), HORREO_GRANITE_D))
			cross.append(K.sph(0.08, v(0, 5.0, -0.13), HORREO_GRANITE_D))
			cross.append(K.box(v(0.17, 0.44, 0.08), v(0, 4.7, -0.12), HORREO_GRANITE_D))
			p.append_array(BuildingLook.turned(cross, CRUCEIRO_TURN))
			# Lichen and moss.
			for at: Vector3 in [v(-0.9, 0.25, 1.0), v(0.7, 0.49, 0.72), v(1.05, 0.25, -0.6), v(-0.55, 0.49, -0.7), v(0.2, 0.73, 0.38)]:
				p.append(K.sph(0.13, at, Color("d6c25a"), v(1.3, 0.12, 1.0)))
			for at: Vector3 in [v(-1.3, 0.05, 0.5), v(1.3, 0.05, 0.9), v(0.4, 0.05, -1.3), v(-0.8, 0.05, -1.3)]:
				p.append(K.sph(0.2, at, Color("5f8f3c"), v(1.4, 0.4, 1.0)))
			return p
		"bridge":
			# Flat deck (the player walks on it), low side rails.
			var p: Array = []
			for z: float in [-2.6, 0.0, 2.6]:
				p.append(K.box(v(0.4, 0.5, 0.4), v(-1.55, 0.0, z), STONE_D)); p.append(K.box(v(0.4, 0.5, 0.4), v(1.55, 0.0, z), STONE_D))
			p.append(K.box(v(0.2, 0.1, 6.6), v(-1.4, 0.03, 0), Models.WOOD_D)); p.append(K.box(v(0.2, 0.1, 6.6), v(1.4, 0.03, 0), Models.WOOD_D))
			for i in 13:
				p.append(K.box(v(3.2, 0.07, 0.46), v(0, 0.075, -3.0 + i * 0.5), Models.WOOD_L if i % 2 == 0 else Models.WOOD))
			for z: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
				p.append(K.box(v(0.14, 0.8, 0.14), v(-1.6, 0.45, z), Models.WOOD_D)); p.append(K.box(v(0.14, 0.8, 0.14), v(1.6, 0.45, z), Models.WOOD_D))
			p.append(K.box(v(0.1, 0.1, 6.2), v(-1.6, 0.8, 0), Models.WOOD)); p.append(K.box(v(0.1, 0.1, 6.2), v(1.6, 0.8, 0), Models.WOOD))
			return p
		"cottage":
			# Play-test 3: the Farmhouse before its restoration, a small tidy
			# cottage the family lives in (door on +z). It fits inside the
			# farmhouse's walls (x -2..2, z -1.6..1.6, roof below 3.6 m), so the
			# restoration grows the house around it.
			var p: Array = [K.box(v(3.2, 0.18, 2.4), v(0, 0.09, 0), STONE_D)]
			p.append_array(walls(3.0, 2.2, 1.55, CREAM, WALL_2, 4, 0.18))
			for cx: float in [-1.5, 1.5]:
				for cz: float in [-1.1, 1.1]:
					p.append(K.box(v(0.16, 1.55, 0.16), v(cx, 0.96, cz), Models.WHITE))
			p.append(prism(2.96, 2.2, 0.95, v(0, 1.73, 0), WALL_2))
			p.append_array(gable_roof(3.4, 1.32, 1.62, 1.12, Vector3.ZERO, URALITA_OLD, URALITA_OLD_D, false, 2))
			# Door with a lantern, a window with a flower box, a chimney.
			p.append(K.box(v(0.66, 1.2, 0.08), v(-0.6, 0.78, 1.11), SHUTTER))
			p.append(K.box(v(0.46, 0.36, 0.04), v(-0.6, 0.6, 1.16), SHUTTER_D))
			p.append(K.sph(0.04, v(-0.38, 0.8, 1.17), Models.GOLD))
			p.append(K.box(v(0.8, 0.1, 0.3), v(-0.6, 0.23, 1.25), STONE))
			p.append(K.box(v(0.14, 0.2, 0.14), v(-0.1, 1.5, 1.18), LAMP))
			p.append_array(window(v(0.65, 1.05, 1.1), 0.62, 0.5, false, 1.0, SHUTTER, true))
			p.append_array(window(v(1.5, 1.05, 0.0), 0.5, 0.46, true, 1.0, SHUTTER, false))
			p.append(K.box(v(0.36, 1.0, 0.36), v(0.8, 2.4, -0.45), Models.BRICK))
			p.append(K.box(v(0.44, 0.1, 0.44), v(0.8, 2.92, -0.45), BRICK_D))
			# A water butt and a log pile by the side wall.
			p.append(K.cyl(0.24, 0.22, 0.6, v(-1.72, 0.3, 0.7), Models.WOOD, Vector3.ZERO, 10))
			p.append(K.cyl(0.25, 0.25, 0.05, v(-1.72, 0.6, 0.7), Models.WOOD_D, Vector3.ZERO, 10))
			for i in 3:
				p.append(K.cyl(0.11, 0.11, 0.8, v(-1.7, 0.12 + i * 0.2, -0.45 + (i % 2) * 0.1), Models.WOOD_D if i % 2 == 0 else Models.WOOD, v(90, 0, 0), 8))
			return p
		"farmhouse":
			# Play-test 4: a Galician stone house, door on +z. Two storeys of
			# granite with light quoins, a low terracotta roof, an outside stone
			# stair up to a wooden balcony (the corredor), wooden shutters,
			# geraniums and a granite chimney with a slab cap.
			var p: Array = [K.box(v(4.4, 0.24, 3.6), v(0, 0.12, 0), HORREO_GRANITE_D)]
			p.append_array(granite_walls(4.0, 3.2, 3.3, 0.24, Vector3.ZERO, 1))
			p.append(K.box(v(4.1, 0.1, 3.3), v(0, 2.0, 0), GRANITE_L))
			p.append(K.box(v(4.08, 0.12, 3.28), v(0, 3.5, 0), GRANITE_L))
			# Gable ends and the roof (ridge along x; eaves 0.85 out, deep enough
			# to shelter the balcony).
			p.append(prism(3.96, 3.16, 0.72, v(0, 3.54, 0), HORREO_GRANITE))
			p.append_array(gable_roof(4.7, 2.45, 3.3, 0.95, Vector3.ZERO, URALITA, URALITA_D, false, 4, GRANITE_L))
			# Chimney: a granite stack with a slab on four short legs.
			p.append(K.box(v(0.56, 1.3, 0.56), v(1.3, 4.2, -0.6), HORREO_GRANITE))
			p.append(K.box(v(0.62, 0.1, 0.62), v(1.3, 4.6, -0.6), GRANITE_L))
			for cx: float in [-0.22, 0.22]:
				for cz: float in [-0.22, 0.22]:
					p.append(K.box(v(0.08, 0.2, 0.08), v(1.3 + cx, 4.95, -0.6 + cz), HORREO_GRANITE_D))
			p.append(K.box(v(0.8, 0.09, 0.8), v(1.3, 5.09, -0.6), HORREO_GRANITE_D))
			# The front door: dark wood in a granite frame, a stone step.
			p.append(K.box(v(0.84, 1.6, 0.1), v(-0.9, 1.07, 1.66), Models.WOOD_D))
			for dy: float in [0.65, 1.35]:
				p.append(K.box(v(0.6, 0.5, 0.04), v(-0.9, dy, 1.72), HORREO_WOOD))
			p.append(K.sph(0.05, v(-0.6, 1.05, 1.74), Models.DARK))
			for sgn: float in [-1.0, 1.0]:
				p.append(K.box(v(0.18, 1.72, 0.14), v(-0.9 + sgn * 0.51, 1.1, 1.66), GRANITE_L))
			p.append(K.box(v(1.22, 0.2, 0.16), v(-0.9, 1.94, 1.67), GRANITE_L))
			p.append(K.box(v(1.1, 0.14, 0.45), v(-0.9, 0.07, 1.86), HORREO_GRANITE_D))
			# A little window beside the door and a stone bench under it.
			p.append_array(window(v(-1.68, 1.25, 1.63), 0.36, 0.46, false, 1.0, Color(0, 0, 0, 0), false))
			p.append(K.box(v(0.62, 0.36, 0.34), v(-1.62, 0.18, 1.82), HORREO_GRANITE))
			# Lantern.
			p.append(K.box(v(0.06, 0.06, 0.2), v(-0.2, 1.72, 1.72), Models.DARK))
			p.append(K.box(v(0.16, 0.24, 0.16), v(-0.2, 1.58, 1.82), LAMP))
			p.append(K.box(v(0.2, 0.05, 0.2), v(-0.2, 1.72, 1.82), Models.DARK))
			# The outside stair: solid granite steps climbing west along the
			# front, from the ground at the east corner to the balcony.
			for i in 8:
				var top := 0.24 + 0.22 * (i + 1)
				var sx := 1.9 - i * 0.2
				p.append(K.box(v(0.2, top, 0.72), v(sx, top * 0.5, 1.96), GRANITE[i % 4]))
				p.append(K.box(v(0.22, 0.05, 0.78), v(sx, top - 0.02, 1.97), GRANITE_L))
			# The balcony: plank floor on granite corbels, posts up to the eaves,
			# a rail with turned balusters and pots of geraniums.
			p.append(K.box(v(2.5, 0.1, 0.8), v(-0.82, 2.02, 2.0), Models.WOOD_D))
			for bx: float in [-1.8, -0.82, 0.2]:
				p.append(K.box(v(0.16, 0.18, 0.82), v(bx, 1.88, 2.0), HORREO_GRANITE_D))
			p.append(K.box(v(2.52, 0.12, 0.1), v(-0.82, 2.02, 2.4), HORREO_WOOD))
			for px: float in [-2.0, -0.8, 0.36]:
				p.append(K.box(v(0.12, 1.28, 0.12), v(px, 2.7, 2.36), HORREO_WOOD))
			p.append(K.box(v(2.52, 0.1, 0.12), v(-0.82, 3.3, 2.36), HORREO_WOOD))
			p.append(K.box(v(2.4, 0.07, 0.08), v(-0.82, 2.86, 2.36), HORREO_WOOD))
			p.append(K.box(v(0.07, 0.07, 0.76), v(-2.0, 2.86, 1.98), HORREO_WOOD))
			var n := 15
			for i in n:
				p.append(K.box(v(0.05, 0.76, 0.05), v(-1.92 + i * 2.2 / (n - 1), 2.46, 2.36), Models.WOOD_D))
			for i in 2:
				p.append(K.box(v(0.05, 0.76, 0.05), v(-2.0, 2.46, 1.75 + i * 0.3), Models.WOOD_D))
			for gx: float in [-1.55, -0.3]:
				p.append(K.cyl(0.11, 0.08, 0.18, v(gx, 2.16, 2.18), BRICK_D, Vector3.ZERO, 8))
				p.append(K.sph(0.14, v(gx, 2.32, 2.18), LEAF))
				p.append(K.sph(0.07, v(gx + 0.04, 2.44, 2.22), FLOWERS[0]))
				p.append(K.sph(0.06, v(gx - 0.06, 2.42, 2.14), FLOWERS[0]))
			# Upper floor: a balcony door, windows with wooden shutters.
			p.append(K.box(v(0.7, 1.22, 0.1), v(-1.2, 2.69, 1.66), HORREO_WOOD))
			p.append(K.box(v(0.5, 0.5, 0.04), v(-1.2, 2.95, 1.72), GLASS))
			p.append(K.box(v(0.86, 0.14, 0.14), v(-1.2, 3.36, 1.67), GRANITE_L))
			p.append_array(window(v(-0.15, 2.75, 1.63), 0.5, 0.62, false, 1.0, WOOD_SHUTTER, false))
			p.append_array(window(v(1.2, 2.75, 1.63), 0.56, 0.66, false, 1.0, WOOD_SHUTTER, true))
			for wz: float in [-0.75, 0.75]:
				p.append_array(window(v(2.03, 1.2, wz), 0.52, 0.66, true, 1.0, WOOD_SHUTTER, false))
				p.append_array(window(v(2.03, 2.78, wz), 0.52, 0.66, true, 1.0, WOOD_SHUTTER, wz > 0.0))
			for wx: float in [-1.0, 1.0]:
				p.append_array(window(v(wx, 2.78, -1.63), 0.52, 0.62, false, -1.0, WOOD_SHUTTER, false))
			# Flagstones and two pots of geraniums by the step.
			for i in 2:
				p.append(K.box(v(0.5, 0.04, 0.24), v(-0.9 + (0.08 if i == 0 else -0.06), 0.02, 2.2 + i * 0.13), HORREO_GRANITE, v(0, 8 - i * 14, 0)))
			p.append(K.cyl(0.16, 0.12, 0.26, v(-0.25, 0.13, 2.2), BRICK_D, Vector3.ZERO, 8))
			p.append(K.sph(0.18, v(-0.25, 0.36, 2.2), LEAF))
			p.append(K.sph(0.08, v(-0.2, 0.5, 2.26), FLOWERS[0]))
			return p
		"station":
			# Play-test 12: the farmer walks through the station, in at its
			# front door and out at the back, through a gap in the farm's wall
			# and up a ramp onto the platform (see colliders()).
			var p: Array = [K.box(v(3.2, 0.08, 4.2), v(0, 0.04, 0), STONE)]
			p.append_array(_station_walls())
			p.append(K.box(v(0.5, 0.5, 0.1), v(0.85, 1.5, 0.72), Color("bfe3f5")))
			# Out at the back: flagstones to the wall's gap, then the ramp.
			for k in 3:
				p.append(K.box(v(1.3, 0.04, 0.34), v(0, 0.02, -2.25 - k * 0.38), GRANITE[k % 4]))
			p.append(K.box(v(1.3, 0.1, STATION_RAMP.length()), STATION_RAMP_MID - STATION_RAMP_UP * 0.05, GRANITE[1], v(rad_to_deg(STATION_RAMP_TILT), 0, 0)))
			for i in 4:
				var k := i / 4.0
				p.append(K.box(v(3.4 * (1.0 - k * 0.5), 0.24, 3.6 * (1.0 - k * 0.5)), v(0, 2.42 + i * 0.24, -0.4), NAVY if i % 2 == 0 else Color("2a4266")))
			p.append(K.box(v(0.14, 2.0, 0.14), v(-1.4, 1.3, 1.8), Models.WOOD_D)); p.append(K.box(v(0.14, 2.0, 0.14), v(1.4, 1.3, 1.8), Models.WOOD_D))
			p.append(K.box(v(3.2, 0.12, 1.4), v(0, 2.3, 1.5), NAVY))
			p.append(K.cyl(0.32, 0.32, 0.1, v(0, 3.0, 0.75), Models.WHITE, v(90, 0, 0), 12)); p.append(K.box(v(0.04, 0.22, 0.04), v(0, 3.06, 0.82), Models.DARK))
			p.append(K.box(v(1.2, 0.12, 0.4), v(-0.8, 0.6, 1.6), Models.WOOD)); p.append(K.box(v(0.1, 0.3, 0.4), v(-1.3, 0.45, 1.6), Models.WOOD_D)); p.append(K.box(v(0.1, 0.3, 0.4), v(-0.3, 0.45, 1.6), Models.WOOD_D))
			p.append_array(_station_platform())
			return p
		"dock":
			var p: Array = []
			for x: float in [-2.2, -0.75, 0.75, 2.2]:
				for z: float in [-1.6, 0.0, 1.6]:
					p.append(K.cyl(0.16, 0.16, 1.4, v(x, 0.1, z), Color("6b4a2e"), v(0, 0, 0), 8))
			for i in 11:
				p.append(K.box(v(0.46, 0.12, 4.0), v(-2.5 + i * 0.5, 0.5, 0), Models.WOOD_L if i % 2 == 0 else Models.WOOD))
			p.append(K.box(v(0.2, 2.6, 0.2), v(1.8, 1.8, -1.2), STEEL)); p.append(K.box(v(0.16, 0.16, 2.6), v(1.8, 3.0, 0.0), STEEL))
			p.append(K.box(v(0.05, 0.9, 0.05), v(1.8, 2.5, 1.2), Models.DARK)); p.append(K.box(v(0.3, 0.2, 0.3), v(1.8, 2.0, 1.2), Models.GOLD_D))
			p.append(K.box(v(0.7, 0.55, 0.7), v(-1.8, 0.83, -1.2), TRUCK_RED)); p.append(K.box(v(0.7, 0.55, 0.7), v(-1.0, 0.83, -1.3), Models.BLUE)); p.append(K.box(v(0.7, 0.55, 0.7), v(-1.4, 1.38, -1.25), Models.GOLD))
			p.append(K.cyl(0.22, 0.22, 0.5, v(-2.2, 0.8, 1.5), Models.WOOD_D, v(0, 0, 0), 8)); p.append(K.cyl(0.22, 0.22, 0.5, v(2.2, 0.8, 1.5), Models.WOOD_D, v(0, 0, 0), 8))
			return p
		# ------------------------------------------------------------ vehicles (front = +X)
		"veh_pickup":
			var p: Array = [
				K.box(v(3.4, 0.45, 1.5), v(0, 0.6, 0), TRUCK_RED),
				K.box(v(1.15, 0.75, 1.4), v(0.55, 1.2, 0), TRUCK_RED), K.box(v(0.08, 0.5, 1.2), v(1.14, 1.25, 0), Color("bfe3f5")),
				K.box(v(1.6, 0.4, 0.1), v(-0.9, 1.0, 0.72), TRUCK_RED), K.box(v(1.6, 0.4, 0.1), v(-0.9, 1.0, -0.72), TRUCK_RED), K.box(v(0.1, 0.4, 1.5), v(-1.68, 1.0, 0), TRUCK_RED),
				K.box(v(0.14, 0.2, 1.5), v(1.72, 0.5, 0), Models.GREY_L), K.box(v(0.1, 0.16, 0.3), v(1.71, 0.75, 0.5), Models.GOLD), K.box(v(0.1, 0.16, 0.3), v(1.71, 0.75, -0.5), Models.GOLD),
			]
			p.append_array(wheels([1.05, -1.05], 0.72))
			return p
		"veh_van":
			var p: Array = [
				K.box(v(3.6, 1.5, 1.6), v(-0.2, 1.2, 0), CREAM), K.box(v(0.9, 0.9, 1.6), v(1.75, 0.9, 0), CREAM),
				K.box(v(0.08, 0.5, 1.3), v(1.6, 1.6, 0), Color("bfe3f5")), K.box(v(3.7, 0.12, 1.7), v(-0.2, 2.0, 0), Color("e6d7b0")),
				# our own vegetable logo: a carrot on a green disc
				K.cyl(0.42, 0.42, 0.04, v(-0.3, 1.25, 0.81), Models.GREEN_L, v(90, 0, 0), 14), K.cyl(0.04, 0.14, 0.5, v(-0.3, 1.2, 0.84), Models.ORANGE, v(0, 0, 30), 8), K.sph(0.09, v(-0.42, 1.44, 0.84), Models.GREEN_D),
				K.cyl(0.42, 0.42, 0.04, v(-0.3, 1.25, -0.81), Models.GREEN_L, v(90, 0, 0), 14), K.cyl(0.04, 0.14, 0.5, v(-0.3, 1.2, -0.84), Models.ORANGE, v(0, 0, 30), 8),
				K.box(v(0.14, 0.2, 1.6), v(2.22, 0.5, 0), Models.GREY_L),
			]
			p.append_array(wheels([1.3, -1.3], 0.78))
			return p
		"veh_lumber":
			var p: Array = [
				K.box(v(4.0, 0.3, 1.5), v(-0.3, 0.7, 0), TRUCK_GREEN),
				K.box(v(1.1, 1.0, 1.5), v(1.35, 1.2, 0), TRUCK_GREEN), K.box(v(0.08, 0.5, 1.3), v(1.92, 1.35, 0), Color("bfe3f5")),
				K.box(v(0.12, 0.8, 1.5), v(0.7, 1.25, 0), STEEL),
				K.box(v(0.1, 0.5, 0.1), v(-0.4, 1.1, 0.7), STEEL), K.box(v(0.1, 0.5, 0.1), v(-0.4, 1.1, -0.7), STEEL), K.box(v(0.1, 0.5, 0.1), v(-2.1, 1.1, 0.7), STEEL), K.box(v(0.1, 0.5, 0.1), v(-2.1, 1.1, -0.7), STEEL),
				K.box(v(0.14, 0.2, 1.5), v(1.95, 0.55, 0), Models.GREY_L),
			]
			p.append_array(wheels([1.2, -0.9, -1.8], 0.72))
			return p
		"veh_train":
			var p: Array = [
				# engine
				K.box(v(3.0, 0.4, 1.5), v(7.0, 0.65, 0), Models.DARK), K.cyl(0.62, 0.62, 2.0, v(7.4, 1.4, 0), TRUCK_GREEN, v(0, 0, 90), 12),
				K.box(v(1.1, 1.5, 1.5), v(5.95, 1.55, 0), TRUCK_RED), K.box(v(1.3, 0.12, 1.7), v(5.95, 2.36, 0), Models.DARK),
				K.cyl(0.2, 0.26, 0.7, v(8.0, 2.3, 0), Models.DARK, v(0, 0, 0), 8), K.cyl(0.3, 0.2, 0.2, v(8.0, 2.7, 0), Models.DARK, v(0, 0, 0), 8),
				K.cyl(0.2, 0.2, 0.3, v(7.2, 2.1, 0), Models.GOLD, v(0, 0, 0), 8), K.box(v(0.5, 0.4, 1.3), v(8.6, 0.55, 0), TRUCK_RED),
			]
			p.append_array(wheels([6.1, 7.0, 7.9], 0.72, 0.36))
			for x: float in [-3.9, -1.3, 1.3, 3.9]:
				p.append(K.box(v(2.3, 0.25, 1.5), v(x, 0.7, 0), Models.DARK))
				p.append(K.box(v(2.3, 0.6, 0.1), v(x, 1.1, 0.7), Models.WOOD)); p.append(K.box(v(2.3, 0.6, 0.1), v(x, 1.1, -0.7), Models.WOOD))
				p.append(K.box(v(0.1, 0.6, 1.5), v(x - 1.1, 1.1, 0), Models.WOOD_D)); p.append(K.box(v(0.1, 0.6, 1.5), v(x + 1.1, 1.1, 0), Models.WOOD_D))
				p.append(K.box(v(0.3, 0.1, 0.2), v(x + 1.3, 0.7, 0), STEEL))
				p.append_array(wheels([x - 0.7, x + 0.7], 0.72, 0.3))
			return p
		"veh_ship":
			var p: Array = [
				K.box(v(15.0, 1.1, 3.0), v(-0.6, 0.5, 0), NAVY), K.box(v(15.2, 0.2, 3.2), v(-0.6, 1.1, 0), Models.WHITE),
				K.box(v(1.6, 1.1, 2.2), v(7.6, 0.55, 0), NAVY, v(0, 0, 0)), K.box(v(15.0, 0.3, 3.05), v(-0.6, 0.1, 0), TRUCK_RED),
				K.box(v(1.8, 1.6, 2.4), v(-7.2, 2.0, 0), Models.WHITE), K.box(v(1.4, 0.5, 2.5), v(-7.2, 2.2, 0), Color("bfe3f5")),
				K.box(v(2.0, 0.14, 2.6), v(-7.2, 2.87, 0), NAVY), K.cyl(0.3, 0.35, 0.9, v(-7.4, 3.4, 0), TRUCK_RED, v(0, 0, 0), 10),
			]
			var cols := [TRUCK_RED, Models.BLUE, Models.GOLD, TRUCK_GREEN, Color("e58a3c"), Color("7a5aa8")]
			for i in 6:
				p.append(K.box(v(1.9, 0.3, 1.9), v(-5.5 + i * 2.2, 1.35, 0), cols[i]))
			return p
		# ------------------------------------------------------------ unlock pads (v3)
		"pad_signpost":
			return [K.cyl(0.07, 0.09, 1.9, v(0, 0.95, 0), Models.WOOD_D, v(0, 0, 0), 8), K.cyl(0.1, 0.1, 0.06, v(0, 1.92, 0), Models.WOOD, v(0, 0, 0), 8),
				K.box(v(1.0, 0.09, 0.09), v(0, 1.72, 0), Models.WOOD), K.sph(0.07, v(-0.5, 1.72, 0), Models.WOOD_D), K.sph(0.07, v(0.5, 1.72, 0), Models.WOOD_D),
				K.cyl(0.16, 0.2, 0.1, v(0, 0.05, 0), Models.SOIL, v(0, 0, 0), 8)]
		"pad_mat":
			return [K.cyl(0.72, 0.76, 0.05, v(0, 0.025, 0), Models.STRAW, v(0, 0, 0), 16), K.cyl(0.52, 0.52, 0.055, v(0, 0.03, 0), Models.WOOD_L, v(0, 0, 0), 16),
				K.cyl(0.3, 0.3, 0.06, v(0, 0.035, 0), Models.STRAW, v(0, 0, 0), 12)]
		# ------------------------------------------------------------ play-test 3: upgrade stations
		"upgrade_pad":
			# Play-test 4: the upgrade pad. A round granite step with a wooden
			# disc and two gold "up" chevrons; it is
			# round so it never reads as an unlock pad (those are square).
			var up: Array = [K.cyl(0.8, 0.82, 0.05, v(0, 0.025, 0), HORREO_GRANITE_D, Vector3.ZERO, 24),
				K.cyl(0.7, 0.7, 0.06, v(0, 0.03, 0), Models.WOOD_L, Vector3.ZERO, 24),
				K.cyl(0.58, 0.58, 0.062, v(0, 0.031, 0), Color("d9a865"), Vector3.ZERO, 24)]
			# Two gold chevrons pointing at the building (-z), like "go up".
			for i in 2:
				var tip_z := -0.3 + i * 0.3
				for sgn: float in [-1.0, 1.0]:
					up.append(K.box(v(0.4, 0.03, 0.11), v(sgn * 0.13, 0.075, tip_z + 0.13), Models.GOLD, v(0, -sgn * 45.0, 0)))
			return up
		"seed_shed":
			# The Seed Shed: a small potting shed with a green gable roof, seed
			# packets on a shelf by the door, a watering can and a seedling sign.
			var green := Color("5c9e52")
			var green_d := Color("467f3f")
			var ss: Array = walls(2.0, 1.6, 1.3, Models.WOOD_L, Color("d9a865"), 4)
			ss.append_array(gable_roof(2.3, 1.05, 1.3, 0.55, v(0, 0, 0), green, green_d))
			ss.append(prism(1.96, 1.6, 0.5, v(0, 1.3, 0), Models.WOOD_L))
			ss.append_array([
				K.box(v(0.6, 1.05, 0.06), v(-0.35, 0.53, 0.81), Models.WOOD_D), K.sph(0.04, v(-0.12, 0.55, 0.85), Models.GOLD),
				K.box(v(0.62, 0.06, 0.24), v(0.5, 0.75, 0.9), Models.WOOD_D),
			])
			for i in 3:
				ss.append(K.box(v(0.13, 0.2, 0.03), v(0.32 + i * 0.18, 0.88, 0.92), [Models.RED, Models.GOLD, Color("e58ad0")][i]))
			ss.append_array([
				K.cyl(0.13, 0.15, 0.22, v(0.75, 0.11, 1.05), Color("6aa9e0"), v(0, 0, 0), 10), K.cyl(0.03, 0.03, 0.26, v(0.56, 0.2, 1.05), Color("6aa9e0"), v(0, 0, 55), 6),
				K.box(v(0.05, 0.75, 0.05), v(-0.95, 0.38, 1.0), Models.WOOD_D), K.box(v(0.46, 0.3, 0.05), v(-0.95, 0.85, 1.02), Models.CREAM),
				K.cyl(0.02, 0.02, 0.16, v(-0.95, 0.85, 1.06), Models.GREEN_D, v(0, 0, 0), 6),
				K.sph(0.06, v(-1.0, 0.92, 1.06), Models.GREEN_L, v(1.3, 0.6, 0.5)), K.sph(0.06, v(-0.9, 0.92, 1.06), Models.GREEN_L, v(1.3, 0.6, 0.5)),
			])
			ss.append_array(window(v(1.01, 0.8, 0.0), 0.5, 0.4, true, 1.0, green))
			return ss
		# Pieces the Workers Hut gains with each Bigger Hut level (kept for old art tools).
		"hut_lean_to", "hut_lean_to_e":
			# A lean-to with a log pile against the hut's west (or east) wall; its open side looks south.
			var side := 1.0 if id == "hut_lean_to" else -1.0
			var lt: Array = [K.box(v(0.95, 1.05, 0.1), v(0, 0.53, -0.8), Models.WOOD), K.box(v(0.1, 1.05, 1.7), v(-0.42 * side, 0.53, 0), Models.WOOD_D),
				K.box(v(1.15, 0.1, 1.9), v(0, 1.12, 0), ROOF_BLUE, v(0, 0, 14 * side)), K.box(v(0.08, 1.0, 0.08), v(-0.4 * side, 0.5, 0.78), Models.WOOD_D)]
			for i in 3:
				for j in 2:
					lt.append(K.cyl(0.11, 0.11, 0.85, v(-0.12 + j * 0.24, 0.12 + i * 0.2, 0.1), Color("9c6a3a") if (i + j) % 2 == 0 else Color("b07a44"), v(90, 0, 0), 8))
			return lt
		"hut_bunk":
			# A bunk room behind the hut: boards, a small window and its own roof.
			var bk: Array = walls(2.0, 1.0, 1.15, Models.WOOD_L, Color("d9a865"), 3)
			bk.append(K.box(v(2.3, 0.12, 1.3), v(0, 1.22, 0), ROOF_BLUE, v(-10, 0, 0)))
			bk.append_array(window(v(1.0, 0.7, 0.0), 0.36, 0.3, true, 1.0, SHUTTER))
			return bk
		"hut_chimney":
			return [K.box(v(0.34, 0.8, 0.34), v(0, 0.4, 0), BRICK_D), K.box(v(0.42, 0.1, 0.42), v(0, 0.82, 0), STONE_D)]
		"hut_lantern":
			return [K.box(v(0.06, 0.06, 0.3), v(0, 0, 0.15), Models.DARK), K.box(v(0.18, 0.24, 0.18), v(0, -0.12, 0.3), LAMP), K.box(v(0.22, 0.05, 0.22), v(0, 0.02, 0.3), Models.DARK),
				K.box(v(0.5, 0.2, 0.22), v(0.7, -0.55, 0.12), Models.WOOD_D), K.sph(0.08, v(0.58, -0.4, 0.14), Models.RED), K.sph(0.08, v(0.82, -0.4, 0.14), Models.GOLD)]
		"hut_flag":
			return [K.cyl(0.03, 0.03, 1.1, v(0, 0.55, 0), Models.WOOD_D, v(0, 0, 0), 6), K.box(v(0.5, 0.3, 0.03), v(0.26, 0.92, 0), Models.GOLD),
				K.box(v(0.18, 0.18, 0.035), v(0.22, 0.92, 0), Models.RED, v(0, 0, 45))]
		# ------------------------------------------------------------ upgrade icons
		"up_hut":
			# Bigger Hut (play-test 20, redrawn as the hut the farm has): granite
			# walls, a thatched gable roof over the door, one farmhand in a straw
			# hat beside it and a green plus over them. Few, large shapes: it is
			# read at the size of a thumbnail.
			var uh := _icon_hut()
			uh.append_array(_icon_farmhand(-0.78, 1.05, Models.WHITE))
			# The plus stands over the farmhand, clear of the roof: one more of them.
			uh.append_array([K.box(v(0.66, 0.22, 0.16), v(-0.83, 1.72, 1.15), Models.GREEN, v(0, 35, 0)),
				K.box(v(0.22, 0.66, 0.16), v(-0.83, 1.72, 1.15), Models.GREEN, v(0, 35, 0))])
			return uh
		"icon_workers":
			# The Workers Hut in the Upgrades menu and on its inside pad (play-
			# test 20: it showed the harvester's sickle, which read as broken
			# sticks): the hut, and two of its farmhands at the door.
			var wk := _icon_hut()
			# (one each side of the door, which shows between them)
			wk.append_array(_icon_farmhand(-0.78, 1.2, Models.WHITE, 1.2))
			wk.append_array(_icon_farmhand(1.05, 0.9, Color("e8574a"), 1.2))
			return wk
		"icon_upgrade":
			# Play-test 22: what every pad that upgrades a building shows (each
			# showed a picture of its own: a hut and a plus, a shed, tools, a
			# sack of fertiliser): a stone house and a green arrow pointing up.
			var ug := _icon_hut()
			var at := v(-0.86, 0.0, 1.2)
			ug.append_array([
				K.box(v(0.4, 0.74, 0.2), at + v(0, 0.47, 0), Color("2e8b3d"), v(0, 35, 0)),      # the shaft, its dark edge
				K.prism(v(1.06, 0.74, 0.2), at + v(0, 1.2, 0), Color("2e8b3d"), v(0, 35, 0)),    # the head
				K.box(v(0.26, 0.7, 0.24), at + v(0, 0.5, 0), Models.GREEN, v(0, 35, 0)),
				K.prism(v(0.8, 0.56, 0.24), at + v(0, 1.18, 0), Models.GREEN, v(0, 35, 0)),
			])
			return ug
		"icon_worker":
			# Play-test 22: the pad of the Workers Hut, where workers are hired
			# and trained: one farmhand, arms and all, and nothing else.
			var skin := Color("f2c9a0")
			var wr: Array = [
				K.cyl(0.21, 0.25, 0.46, v(0, 0.33, 0), Models.BLUE, v(0, 0, 0), 12),            # overalls
				K.cyl(0.23, 0.21, 0.22, v(0, 0.66, 0), Models.WHITE, v(0, 0, 0), 12),           # the shirt
				K.box(v(0.3, 0.2, 0.03), v(0, 0.62, 0.21), Models.BLUE),                         # the bib, its straps
				K.box(v(0.06, 0.2, 0.03), v(-0.11, 0.74, 0.2), Models.BLUE),
				K.box(v(0.06, 0.2, 0.03), v(0.11, 0.74, 0.2), Models.BLUE),
				K.cyl(0.075, 0.075, 0.34, v(-0.3, 0.6, 0), Models.WHITE, v(0, 0, -16), 8),      # the arms, the hands
				K.cyl(0.075, 0.075, 0.34, v(0.3, 0.6, 0), Models.WHITE, v(0, 0, 16), 8),
				K.sph(0.085, v(-0.35, 0.42, 0), skin),
				K.sph(0.085, v(0.35, 0.42, 0), skin),
				K.box(v(0.17, 0.12, 0.26), v(-0.12, 0.06, 0.04), Models.DARK),                   # the boots
				K.box(v(0.17, 0.12, 0.26), v(0.12, 0.06, 0.04), Models.DARK),
				K.sph(0.27, v(0, 1.02, 0), skin),                                                # the head, the eyes
				K.sph(0.035, v(-0.09, 1.04, 0.25), Models.DARK),
				K.sph(0.035, v(0.11, 1.04, 0.24), Models.DARK),
				# the straw hat, pushed back so the face shows
				K.cyl(0.4, 0.4, 0.05, v(0, 1.2, -0.12), Models.STRAW, v(-24, 0, 0), 14),
				K.cyl(0.19, 0.24, 0.2, v(0, 1.3, -0.17), Models.STRAW, v(-24, 0, 0), 12),
				K.cyl(0.245, 0.245, 0.05, v(0, 1.24, -0.14), Models.RED, v(-24, 0, 0), 12),
			]
			return wr
		"icon_harvest":
			# The harvester's badge (play-test 21: the sickle read as broken
			# sticks, then as a question mark). A wicker basket heaped with what
			# the fields give: carrots, a tomato and ears of corn.
			var wicker := Color("c98a4b")
			var wicker_d := Color("9a6331")
			var hv: Array = [
				K.cyl(0.42, 0.32, 0.42, v(0, 0.21, 0), wicker, v(0, 0, 0), 16),           # the basket
				K.cyl(0.44, 0.44, 0.07, v(0, 0.42, 0), wicker_d, v(0, 0, 0), 16),         # its rim
				K.cyl(0.4, 0.4, 0.05, v(0, 0.2, 0), wicker_d, v(0, 0, 0), 16),            # a woven band
				K.cyl(0.38, 0.38, 0.06, v(0, 0.44, 0), Color("6f4a2a"), v(0, 0, 0), 16),  # the heap's shadow
				# two carrots leaning out to the left, their leaves
				K.cyl(0.11, 0.0, 0.55, v(-0.28, 0.66, 0.08), Color("f08a24"), v(0, 0, 40), 10),
				K.cyl(0.1, 0.0, 0.5, v(-0.14, 0.7, 0.2), Color("f29a3a"), v(0, 0, 24), 10),
				K.box(v(0.05, 0.2, 0.05), v(-0.07, 0.9, 0.08), Color("4caf50"), v(0, 0, -30)),
				K.box(v(0.05, 0.18, 0.05), v(-0.01, 0.9, 0.2), Color("5cbf5e"), v(0, 0, -15)),
				# a tomato in front
				K.sph(0.17, v(0.14, 0.56, 0.24), Color("e53935")),
				K.sph(0.05, v(0.14, 0.72, 0.24), Color("2e7d32")),
				# two cobs of corn standing up at the back right, in their husks
				K.cap(0.085, 0.42, v(0.2, 0.74, -0.1), Color("f2c94c"), v(0, 0, -12)),
				K.cap(0.08, 0.4, v(0.36, 0.68, -0.02), Color("f2c94c"), v(0, 0, -28)),
				K.sph(0.1, v(0.17, 0.6, -0.1), Color("7ccf4a"), v(1.0, 1.5, 1.0), v(0, 0, -12)),
				K.sph(0.095, v(0.29, 0.56, -0.02), Color("7ccf4a"), v(1.0, 1.5, 1.0), v(0, 0, -28)),
			]
			return hv
		"up_scythe":
			return [K.box(v(0.07, 0.95, 0.07), v(0, 0.48, 0), Models.WOOD_D, v(0, 0, -18)), K.box(v(0.55, 0.12, 0.04), v(-0.12, 0.92, 0), Models.GREY_L, v(0, 0, 12)), K.box(v(0.2, 0.08, 0.04), v(-0.42, 0.82, 0), Models.GREY_L, v(0, 0, 50))]
		"up_golden":
			return [K.cyl(0.04, 0.14, 0.6, v(0, 0.3, 0), Models.GOLD, v(0, 0, 25), 8), K.sph(0.1, v(-0.13, 0.62, 0), Models.GOLD_D), K.box(v(0.1, 0.1, 0.03), v(0.3, 0.6, 0), Models.WHITE, v(0, 0, 45)), K.box(v(0.07, 0.07, 0.03), v(-0.32, 0.25, 0), Models.WHITE, v(0, 0, 45))]
		"up_tools":
			return [K.box(v(0.07, 0.8, 0.07), v(0, 0.4, 0), Models.WOOD_D, v(0, 0, 20)), K.box(v(0.3, 0.2, 0.08), v(-0.2, 0.74, 0), Models.GREY_L, v(0, 0, 20)), K.box(v(0.07, 0.8, 0.07), v(0.05, 0.4, 0.05), Models.WOOD, v(0, 0, -25)), K.box(v(0.5, 0.1, 0.06), v(0.22, 0.76, 0.05), Models.GREY_D, v(0, 0, -25))]
		"up_pump":
			return [K.cyl(0.12, 0.14, 0.7, v(0, 0.35, 0), Models.BLUE, v(0, 0, 0), 8), K.box(v(0.5, 0.08, 0.08), v(0.2, 0.72, 0), Models.GREY_D, v(0, 0, 20)), K.cyl(0.05, 0.05, 0.3, v(-0.2, 0.5, 0), Models.GREY_L, v(0, 0, 90), 6), K.sph(0.07, v(-0.36, 0.34, 0), Config.COL_WATER, v(0.8, 1.2, 0.8))]
		"up_deals":
			return [K.box(v(0.6, 0.42, 0.06), v(0, 0.4, 0), Models.CREAM), K.box(v(0.4, 0.06, 0.07), v(0, 0.5, 0), Models.CASH), K.box(v(0.3, 0.06, 0.07), v(-0.05, 0.36, 0), Models.CASH), K.sph(0.1, v(0.26, 0.2, 0.04), Models.RED, v(1, 1, 0.4))]
		"up_belt":
			return [K.box(v(0.8, 0.1, 0.34), v(0, 0.3, 0), Models.GREY_D), K.cyl(0.13, 0.13, 0.36, v(-0.4, 0.3, 0), Models.GREY_L, v(90, 0, 0), 8), K.cyl(0.13, 0.13, 0.36, v(0.4, 0.3, 0), Models.GREY_L, v(90, 0, 0), 8), K.box(v(0.24, 0.2, 0.24), v(0, 0.45, 0), Models.WOOD_L)]
		# ------------------------------------------------------------ v4: decor (crates now mean "harvest basket")
		"barrel":
			return [K.cyl(0.34, 0.34, 0.8, v(0, 0.4, 0), Models.WOOD, v(0, 0, 0), 10), K.cyl(0.37, 0.37, 0.07, v(0, 0.16, 0), Models.GREY_D, v(0, 0, 0), 10),
				K.cyl(0.37, 0.37, 0.07, v(0, 0.64, 0), Models.GREY_D, v(0, 0, 0), 10), K.cyl(0.3, 0.3, 0.03, v(0, 0.81, 0), Models.WOOD_D, v(0, 0, 0), 10)]
		"hay_bale":
			return [K.cyl(0.5, 0.5, 0.8, v(0, 0.5, 0), Models.STRAW, v(90, 0, 0), 12), K.cyl(0.52, 0.52, 0.06, v(0, 0.5, -0.2), Models.WOOD_L, v(90, 0, 0), 12),
				K.cyl(0.52, 0.52, 0.06, v(0, 0.5, 0.2), Models.WOOD_L, v(90, 0, 0), 12)]
		"flower_pot":
			return [K.cyl(0.26, 0.18, 0.34, v(0, 0.17, 0), Color("c8663c"), v(0, 0, 0), 10), K.cyl(0.29, 0.29, 0.06, v(0, 0.34, 0), Color("b3552e"), v(0, 0, 0), 10),
				K.sph(0.2, v(0, 0.48, 0), Models.GREEN, v(1.1, 0.7, 1.1)), K.sph(0.09, v(0.1, 0.62, 0.05), Color("ff8fb1")), K.sph(0.08, v(-0.11, 0.6, -0.04), Models.GOLD),
				K.sph(0.08, v(0, 0.64, -0.1), Models.WHITE)]
		"bollard":
			return [K.cyl(0.16, 0.2, 0.8, v(0, 0.4, 0), STONE, v(0, 0, 0), 8), K.sph(0.19, v(0, 0.82, 0), STONE.lightened(0.15), v(1, 0.7, 1))]
		"sheep_far":
			# A sheep on the far bank: seen dimmed, long before the bridge is rebuilt.
			var dim := Color("6f8a66")
			return [K.sph(0.42, v(0, 0.62, 0), dim, v(1, 0.9, 1.25)), K.sph(0.24, v(0, 0.92, 0), dim), K.box(v(0.3, 0.32, 0.34), v(0, 0.72, 0.58), Color("4d5f48")),
				K.box(v(0.1, 0.34, 0.1), v(0.2, 0.17, 0.3), Color("4d5f48")), K.box(v(0.1, 0.34, 0.1), v(-0.2, 0.17, -0.3), Color("4d5f48"))]
		"stone_bridge":
			# The road bridge over the river (the road runs along X).
			var sb: Array = [K.box(v(8.4, 0.34, 5.6), v(0, 0.0, 0), STONE.darkened(0.12)), K.box(v(8.4, 0.06, 4.6), v(0, 0.19, 0), Config.COL_ROAD)]
			for side: float in [-2.55, 2.55]:
				sb.append(K.box(v(8.8, 0.7, 0.4), v(0, 0.45, side), STONE))
				sb.append(K.box(v(8.9, 0.12, 0.5), v(0, 0.84, side), STONE.lightened(0.12)))
				for px: float in [-4.3, 0.0, 4.3]:
					sb.append(K.box(v(0.6, 1.1, 0.6), v(px, 0.55, side), STONE.darkened(0.06)))
			for ax: float in [-2.2, 2.2]:
				sb.append(K.cyl(1.3, 1.3, 5.7, v(ax, -0.5, 0), STONE.darkened(0.3), v(90, 0, 0), 10))
			return sb
		"up_piggy":
			var pink := Color("f29bb2")
			return [K.sph(0.3, v(0, 0.42, 0), pink, v(1.25, 1, 1)), K.cyl(0.11, 0.11, 0.1, v(0.38, 0.42, 0), pink.darkened(0.12), v(0, 0, 90), 8),
				K.box(v(0.1, 0.18, 0.1), v(-0.2, 0.12, 0.14), pink.darkened(0.1)), K.box(v(0.1, 0.18, 0.1), v(0.2, 0.12, 0.14), pink.darkened(0.1)),
				K.box(v(0.1, 0.18, 0.1), v(-0.2, 0.12, -0.14), pink.darkened(0.1)), K.box(v(0.1, 0.18, 0.1), v(0.2, 0.12, -0.14), pink.darkened(0.1)),
				K.box(v(0.2, 0.03, 0.05), v(0, 0.73, 0), Models.GREY_D), K.cyl(0.11, 0.11, 0.03, v(0, 0.86, 0), Models.GOLD, v(90, 0, 0), 10)]
		# ------------------------------------------------------------ v4: what customers carry their shopping in
		"carrier_basket":
			return [K.cyl(0.26, 0.2, 0.24, v(0, 0.12, 0), Models.STRAW, v(0, 0, 0), 10), K.cyl(0.28, 0.28, 0.04, v(0, 0.24, 0), Models.WOOD_L, v(0, 0, 0), 10),
				K.box(v(0.5, 0.04, 0.05), v(0, 0.44, 0), Models.WOOD_L), K.box(v(0.04, 0.22, 0.05), v(-0.24, 0.34, 0), Models.WOOD_L), K.box(v(0.04, 0.22, 0.05), v(0.24, 0.34, 0), Models.WOOD_L)]
		"carrier_trolley":
			var tr: Array = [K.box(v(0.56, 0.05, 0.8), v(0, 0.3, 0), Models.GREY_L), K.box(v(0.56, 0.36, 0.04), v(0, 0.5, 0.4), Models.GREY_L), K.box(v(0.56, 0.36, 0.04), v(0, 0.5, -0.4), Models.GREY_L),
				K.box(v(0.04, 0.36, 0.8), v(0.28, 0.5, 0), Models.GREY_L), K.box(v(0.04, 0.36, 0.8), v(-0.28, 0.5, 0), Models.GREY_L),
				K.box(v(0.6, 0.05, 0.05), v(0, 0.86, -0.5), Models.RED), K.box(v(0.04, 0.4, 0.04), v(0.26, 0.7, -0.46), Models.GREY_D, v(-18, 0, 0)), K.box(v(0.04, 0.4, 0.04), v(-0.26, 0.7, -0.46), Models.GREY_D, v(-18, 0, 0))]
			for w: Array in [[-0.24, -0.32], [0.24, -0.32], [-0.24, 0.32], [0.24, 0.32]]:
				tr.append(K.cyl(0.08, 0.08, 0.05, v(w[0], 0.08, w[1]), Models.GREY_D, v(0, 0, 90), 8))
				tr.append(K.box(v(0.04, 0.2, 0.04), v(w[0], 0.19, w[1]), Models.GREY_D))
			return tr
		"carrier_cart":
			var ct: Array = [K.box(v(0.9, 0.06, 1.2), v(0, 0.36, 0), Models.WOOD_D), K.box(v(0.9, 0.3, 0.06), v(0, 0.54, 0.6), Models.WOOD), K.box(v(0.9, 0.3, 0.06), v(0, 0.54, -0.6), Models.WOOD),
				K.box(v(0.06, 0.3, 1.2), v(0.45, 0.54, 0), Models.WOOD), K.box(v(0.06, 0.3, 1.2), v(-0.45, 0.54, 0), Models.WOOD),
				K.cyl(0.3, 0.3, 0.07, v(0.52, 0.3, 0.1), Models.WOOD_D, v(0, 0, 90), 12), K.cyl(0.3, 0.3, 0.07, v(-0.52, 0.3, 0.1), Models.WOOD_D, v(0, 0, 90), 12),
				K.box(v(0.05, 0.05, 0.7), v(0.36, 0.6, -0.9), Models.WOOD_L), K.box(v(0.05, 0.05, 0.7), v(-0.36, 0.6, -0.9), Models.WOOD_L), K.box(v(0.78, 0.05, 0.05), v(0, 0.6, -1.24), Models.WOOD_L)]
			return ct
		"carrier_bike":
			var teal := Color("3fa7a0")
			return [K.box(v(0.9, 0.06, 1.0), v(0, 0.42, 0.55), Models.WOOD_D), K.box(v(0.9, 0.4, 0.06), v(0, 0.64, 1.05), teal), K.box(v(0.9, 0.4, 0.06), v(0, 0.64, 0.05), teal),
				K.box(v(0.06, 0.4, 1.0), v(0.45, 0.64, 0.55), teal), K.box(v(0.06, 0.4, 1.0), v(-0.45, 0.64, 0.55), teal),
				K.cyl(0.3, 0.3, 0.06, v(0.5, 0.3, 0.6), Models.GREY_D, v(0, 0, 90), 12), K.cyl(0.3, 0.3, 0.06, v(-0.5, 0.3, 0.6), Models.GREY_D, v(0, 0, 90), 12),
				K.cyl(0.32, 0.32, 0.06, v(0, 0.32, -1.05), Models.GREY_D, v(0, 0, 90), 12), K.box(v(0.06, 0.06, 1.1), v(0, 0.62, -0.5), teal, v(18, 0, 0)),
				K.box(v(0.06, 0.5, 0.06), v(0, 0.72, -0.3), teal), K.box(v(0.26, 0.06, 0.16), v(0, 0.99, -0.3), Models.GREY_D), K.box(v(0.6, 0.05, 0.05), v(0, 0.98, -0.02), Models.GREY_D)]
		# ------------------------------------------------------------ v4: lucky parcel
		"lucky_parcel":
			return [K.box(v(0.7, 0.55, 0.7), v(0, 0.28, 0), Color("e9c46a")), K.box(v(0.74, 0.57, 0.14), v(0, 0.28, 0), Models.RED), K.box(v(0.14, 0.57, 0.74), v(0, 0.28, 0), Models.RED),
				K.sph(0.14, v(0.1, 0.64, 0), Models.RED, v(1.3, 0.7, 0.7)), K.sph(0.14, v(-0.1, 0.64, 0), Models.RED, v(1.3, 0.7, 0.7))]
	return CharacterProps.parts(id)


## Play-test 4: a paper seed packet, the crop's colour on the front and a
## little picture of it. Lies flat in a stack, so it is thin.
const SEED_COLOURS := {"carrot": Color("f28c28"), "corn": Color("e9c46a"), "tomato": Color("e23b32"),
	"potato": Color("c9a26b"), "kale": Color("5d9f6c")}


## The granite hut under thatch of the hut icons (seen from the front right).
static func _icon_hut() -> Array:
	var K := MeshKit
	var thatch := Color("e2b750")
	var thatch_d := Color("b98a2f")
	var uh: Array = [K.box(v(1.5, 0.9, 1.3), v(0, 0.45, 0), GRANITE[0])]
	# (stones of other tones, proud of the two walls the icon shows)
	for st: Array in [[-0.5, 0.2, 0.4, 0.26, 1], [0.5, 0.2, 0.36, 0.24, 3], [0.52, 0.62, 0.4, 0.26, 2], [-0.55, 0.66, 0.3, 0.22, 3]]:
		uh.append(K.box(v(st[2], st[3], 0.04), v(st[0], st[1], 0.65), GRANITE[st[4]]))
	for st: Array in [[-0.35, 0.22, 0.44, 0.26, 2], [0.3, 0.5, 0.4, 0.26, 3], [-0.2, 0.72, 0.36, 0.2, 1]]:
		uh.append(K.box(v(0.04, st[3], st[2]), v(0.75, st[1], st[0]), GRANITE[st[4]]))
	uh.append_array([
		K.prism(v(1.5, 0.75, 1.3), v(0, 1.27, 0), GRANITE_L),                                  # the gable
		K.box(v(1.12, 0.14, 1.6), v(-0.46, 1.34, 0), thatch, v(0, 0, 45)),                     # two slopes of thatch
		K.box(v(1.12, 0.14, 1.6), v(0.46, 1.34, 0), thatch, v(0, 0, -45)),
		K.box(v(0.2, 0.12, 1.66), v(0, 1.76, 0), thatch_d),                                    # the ridge
		K.box(v(0.42, 0.66, 0.06), v(0, 0.33, 0.66), Models.WOOD_D),                           # the door, its lintel
		K.box(v(0.56, 0.1, 0.08), v(0, 0.71, 0.66), GRANITE_JOINT),
		K.sph(0.035, v(0.13, 0.33, 0.7), Models.GOLD),
		K.box(v(0.26, 0.24, 0.05), v(0, 1.2, 0.66), Color("8fd3ff")),                          # a window in the gable
		K.box(v(0.34, 0.05, 0.07), v(0, 1.06, 0.67), Models.WOOD_D),
	])
	# (bands of darker straw across the slope the icon shows)
	for i in 3:
		uh.append(K.box(v(0.05, 0.15, 1.62), v(0.2 + i * 0.3, 1.6 - i * 0.3, 0), thatch_d, v(0, 0, -45)))
	return uh


## A farmhand of the hut icons: blue overalls, a shirt, a straw hat with a red band.
static func _icon_farmhand(x: float, z: float, shirt: Color, k: float = 1.0) -> Array:
	var K := MeshKit
	return [
		K.cyl(0.2 * k, 0.24 * k, 0.5 * k, v(x, 0.25 * k, z), Models.BLUE, v(0, 0, 0), 12),
		K.cyl(0.22 * k, 0.2 * k, 0.2 * k, v(x, 0.58 * k, z), shirt, v(0, 0, 0), 12),
		K.sph(0.2 * k, v(x, 0.86 * k, z), Color("f2c9a0")),
		K.cyl(0.36 * k, 0.36 * k, 0.05 * k, v(x, 1.0 * k, z), Models.STRAW, v(0, 0, 0), 14),
		K.cyl(0.15 * k, 0.19 * k, 0.16 * k, v(x, 1.1 * k, z), Models.STRAW, v(0, 0, 0), 12),
		K.cyl(0.2 * k, 0.2 * k, 0.04 * k, v(x, 1.05 * k, z), Models.RED, v(0, 0, 0), 12),
	]


## Play-test 22: seed comes in a sack (it was a flat paper packet): burlap,
## tied with a string in the crop's colour, a label with the crop on its front.
const BURLAP := Color("c9b48c")
const BURLAP_L := Color("d9c49a")
const BURLAP_D := Color("a8926a")

static func _seed_sack(crop: String) -> Array:
	var K := MeshKit
	var col: Color = SEED_COLOURS.get(crop, Models.GREEN_L)
	var p: Array = [
		K.cyl(0.15, 0.17, 0.08, v(0, 0.04, 0), BURLAP_D, v(0, 0, 0), 10),            # it sits flat
		K.sph(0.2, v(0, 0.17, 0), BURLAP, v(1.0, 0.82, 0.85)),                        # the full belly
		K.cyl(0.07, 0.12, 0.08, v(0, 0.34, 0), BURLAP, v(0, 0, 0), 8),                # the neck
		K.cyl(0.078, 0.078, 0.035, v(0, 0.375, 0), col.darkened(0.15), v(0, 0, 0), 8),  # the string
		K.cyl(0.11, 0.07, 0.07, v(0, 0.425, 0), BURLAP_L, v(0, 0, 0), 8),             # the gathered top
		K.box(v(0.22, 0.18, 0.02), v(0, 0.18, 0.166), col),                            # the label and its border
		K.box(v(0.17, 0.13, 0.02), v(0, 0.18, 0.174), Models.CREAM)]
	p.append_array(seed_emblem(crop, v(0, 0.18, 0.186), 1.0))
	return p


## The crop drawn on a seed sack's label (flat, facing +z), centred on `at`.
static func seed_emblem(crop: String, at: Vector3, k: float) -> Array:
	var K := MeshKit
	match crop:
		"carrot":
			var root := K.cyl(0.032 * k, 0.0, 0.09 * k, at + v(0, -0.012 * k, 0), Models.ORANGE, v(0, 0, 0), 6)
			root["s"] = v(1, 1, 0.3)          # (flat against the label)
			return [root, K.box(v(0.05 * k, 0.022 * k, 0.012), at + v(0, 0.044 * k, 0), Models.GREEN_L)]
		"corn":
			var cob := K.cyl(0.024 * k, 0.034 * k, 0.1 * k, at + v(0, 0.012 * k, 0), Models.GOLD, v(0, 0, 0), 6)
			cob["s"] = v(1, 1, 0.3)
			return [cob, K.box(v(0.062 * k, 0.03 * k, 0.012), at + v(0, -0.045 * k, 0), Models.GREEN_L)]
		"potato":
			return [K.sph(0.046 * k, at, Models.SPUD, v(1.3, 0.92, 0.3)),
				K.box(v(0.012 * k, 0.012 * k, 0.012), at + v(-0.02 * k, 0.012 * k, 0.004), Models.DARK),
				K.box(v(0.012 * k, 0.012 * k, 0.012), at + v(0.024 * k, -0.01 * k, 0.004), Models.DARK)]
		"tomato":
			return [K.sph(0.043 * k, at, Models.RED, v(1.1, 1.0, 0.3)),
				K.box(v(0.04 * k, 0.016 * k, 0.012), at + v(0, 0.045 * k, 0), Models.GREEN_L)]
		"kale":
			return [K.sph(0.05 * k, at + v(0, 0.008 * k, 0), Models.KALE, v(1.0, 1.1, 0.3)),
				K.box(v(0.014 * k, 0.09 * k, 0.012), at + v(0, -0.012 * k, 0.004), Models.KALE_STEM)]
	return [K.sph(0.03 * k, at, Models.WHITE, v(1.0, 0.6, 0.3))]
