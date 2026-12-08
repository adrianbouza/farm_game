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
const HORREO_GRANITE := Color("c9c1b2")
const HORREO_GRANITE_D := Color("a59d8f")
const HORREO_WOOD := Color("8c5a36")
const HORREO_SHADOW := Color("3d2b20")
const HORREO_TILE := Color("c8643c")
const HORREO_TILE_D := Color("a64c2c")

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


## A pitched roof: two sloped slabs meeting at a ridge, rows of tiles, a ridge
## cap and white barge boards on the gable ends. The ridge runs along x (or z)
## through `c`; the eaves hang `half` out from it at height `eave`, `rise` lower
## than the underside of the ridge.
static func gable_roof(length: float, half: float, eave: float, rise: float, c: Vector3, col: Color, col2: Color, along_z: bool = false, rows: int = 3) -> Array:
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
		for i in rows:
			var q := Vector2(0.0, top) + down * (slope * (i + 1.0) / (rows + 1.0)) + nrm * (t + 0.02)
			out.append(K.box(size.call(0.1, 0.05, length + 0.02), at.call(q.x, q.y, 0.0), col2, rot))
		for e: float in [-1.0, 1.0]:
			var b := mid - nrm * 0.04
			out.append(K.box(size.call(slope, t + 0.08, 0.07), at.call(b.x, b.y, e * (length * 0.5 + 0.02)), Models.WHITE, rot))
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
				p.append(K.box(sz.call(w * 0.3, 0.03, 0.06), at.call(s * (w * 0.71 + 0.1), k * h, 0.045), SHUTTER_D))
	p.append(K.box(sz.call(0.05, h, 0.07), at.call(0, 0, 0.05), Models.WHITE))
	p.append(K.box(sz.call(w, 0.05, 0.07), at.call(0, 0, 0.05), Models.WHITE))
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
		"wood_tree":
			return [
				K.cyl(0.2, 0.28, 1.5, v(0, 0.75, 0), Color("8a5a36"), v(0, 0, 0), 8),
				K.sph(0.85, v(0, 2.1, 0), LEAF, v(1, 0.95, 1)),
				K.sph(0.55, v(0.5, 1.75, 0.3), Models.GREEN_D), K.sph(0.5, v(-0.5, 1.8, -0.25), Models.GREEN_L),
			]
		"wood_stump":
			return [
				K.cyl(0.26, 0.3, 0.35, v(0, 0.175, 0), Color("8a5a36"), v(0, 0, 0), 8),
				K.cyl(0.22, 0.22, 0.02, v(0, 0.36, 0), Color("e3c08a"), v(0, 0, 0), 8),
				K.sph(0.12, v(0.2, 0.42, 0.1), Models.GREEN_L, v(1, 0.5, 1)),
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
				K.cyl(0.42, 0.42, 0.03, v(0, 0.1, 0), Models.CREAM, Vector3.ZERO, 16),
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
			# gable ends with a small door, a terracotta roof, a cross on the
			# -z gable (the push end) and a finial ("pináculo") on the +z one.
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
			# Gable ends: granite walls and triangles, a small door in each.
			for e: float in [-1.0, 1.0]:
				p.append(K.box(v(W - 0.3, H, 0.1), v(0, y0 + H * 0.5, e * (L * 0.5 - 0.06)), HORREO_GRANITE))
				p.append(prism(0.12, W + 0.1, 0.55, v(0, y0 + H + 0.08, e * (L * 0.5 - 0.06)), HORREO_GRANITE, true))
				p.append(K.box(v(0.46, 0.72, 0.06), v(0, y0 + 0.46, e * L * 0.5), Models.WOOD_D))
				p.append(K.box(v(0.06, 0.06, 0.07), v(0.14, y0 + 0.46, e * (L * 0.5 + 0.02)), Models.DARK))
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
		"cargo_crate":
			return [K.box(v(0.56, 0.42, 0.56), v(0, 0.21, 0), Models.WOOD_L), K.box(v(0.6, 0.08, 0.6), v(0, 0.21, 0), Models.WOOD_D)]
		# ------------------------------------------------------------ workshops
		"sawmill":
			var p: Array = walls(2.6, 2.2, 1.6, Models.WOOD, Models.WOOD_D, 4)
			p.append_array(roof(2.6, 2.2, 1.6, Color("6f8f4a"), Color("5c7a3c"), 3))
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
			p.append(K.cyl(0.65, 0.65, 0.04, v(0, 0.88, 0), Config.COL_WATER, v(0, 0, 0), 10))
			p.append(K.box(v(0.14, 1.5, 0.14), v(-0.8, 1.5, 0), Models.WOOD_D)); p.append(K.box(v(0.14, 1.5, 0.14), v(0.8, 1.5, 0), Models.WOOD_D))
			p.append(K.cyl(0.08, 0.08, 1.7, v(0, 2.0, 0), Models.WOOD, v(0, 0, 90), 8))
			p.append_array(roof(1.7, 1.1, 2.2, ROOF_RED, Color("b04439"), 2))
			return p
		"baler":
			var p: Array = walls(2.4, 1.8, 1.3, TRUCK_GREEN, Color("3f8346"), 3)
			p.append(K.box(v(2.5, 0.16, 1.9), v(0, 1.38, 0), Models.GREY_D))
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
			var p: Array = walls(2.6, 2.1, 1.6, Models.WHITE, Color("e4ecf2"), 4)
			p.append_array(roof(2.6, 2.1, 1.6, ROOF_BLUE, Color("3f6aab"), 3))
			p.append(K.box(v(0.9, 1.2, 0.1), v(-0.5, 0.6, 1.05), Models.BLUE))
			p.append(K.box(v(0.6, 0.5, 0.08), v(0.7, 1.0, 1.05), Color("bfe3f5")))
			p.append(K.cyl(0.3, 0.3, 0.7, v(1.6, 0.35, 0.5), Models.GREY_L, v(0, 0, 0), 10)); p.append(K.cyl(0.2, 0.3, 0.2, v(1.6, 0.8, 0.5), Models.GREY_L, v(0, 0, 0), 10))
			p.append(K.cyl(0.3, 0.3, 0.2, v(0, 2.5, 0.2), Color("f7c948"), v(90, 0, 0), 10))
			return p
		"loom":
			var p: Array = walls(2.5, 2.0, 1.5, Color("d9c2f5"), Color("c3a8e8"), 3)
			p.append_array(roof(2.5, 2.0, 1.5, Color("7a5aa8"), Color("684a94"), 3))
			p.append(K.box(v(0.9, 1.1, 0.1), v(0, 0.55, 1.0), Models.WOOD_D))
			p.append(K.cyl(0.2, 0.2, 0.8, v(1.55, 0.3, 0.5), Color("6aa9e0"), v(90, 0, 0), 10)); p.append(K.cyl(0.2, 0.2, 0.8, v(1.55, 0.7, 0.5), WOOL, v(90, 0, 0), 10))
			p.append(K.sph(0.3, v(-1.5, 0.3, 0.5), WOOL))
			return p
		# ------------------------------------------------------------ restoration buildings
		"old_barn":
			var p: Array = [K.box(v(5.2, 0.2, 3.8), v(0, 0.1, 0), STONE_D)]
			for x: float in [-2.4, -0.8, 0.8, 2.4]:
				for z: float in [-1.7, 1.7]:
					p.append(K.box(v(0.22, 2.4, 0.22), v(x, 1.4, z), Models.WOOD_D))
			p.append_array(walls(5.0, 3.6, 2.4, ROOF_RED, Color("b04439"), 6, 0.2))
			p.append(K.box(v(1.6, 1.9, 0.12), v(0, 1.15, 1.82), Models.WOOD_L)); p.append(K.box(v(1.6, 0.14, 0.14), v(0, 1.15, 1.9), Models.WHITE, v(0, 0, 45))); p.append(K.box(v(1.6, 0.14, 0.14), v(0, 1.15, 1.9), Models.WHITE, v(0, 0, -45)))
			for i in 5:
				var k := i / 5.0
				p.append(K.box(v(5.5 * (1.0 - k * 0.8), 0.26, 4.2), v(0, 2.73 + i * 0.26, 0), Color("8a5a36") if i % 2 == 0 else Color("7a4e2e")))
			p.append(K.box(v(0.7, 0.6, 0.1), v(0, 3.3, 2.1), Models.WOOD_D))
			return p
		"windmill":
			var p: Array = []
			for i in 7:
				p.append(K.cyl(1.25 - i * 0.1, 1.35 - i * 0.1, 0.5, v(0, 0.25 + i * 0.5, 0), CREAM if i % 2 == 0 else Color("e6d7b0"), v(0, 0, 0), 10))
			p.append(K.cyl(0.2, 0.9, 0.9, v(0, 3.95, 0), ROOF_RED, v(0, 0, 0), 10))
			p.append(K.box(v(0.7, 1.1, 0.1), v(0, 0.55, 1.3), Models.WOOD_D))
			p.append(K.box(v(0.4, 0.4, 0.1), v(0, 2.0, 1.02), Color("bfe3f5")))
			p.append(K.cyl(0.12, 0.12, 0.9, v(0, 3.2, 1.0), Models.WOOD_D, v(90, 0, 0), 8))
			for a: float in [0.0, 90.0, 180.0, 270.0]:
				p.append(K.box(v(0.14, 2.3, 0.08), v(sin(deg_to_rad(a)) * -1.15, 3.2 + cos(deg_to_rad(a)) * 1.15, 1.45), Models.WOOD_D, v(0, 0, a)))
				p.append(K.box(v(0.55, 1.7, 0.05), v(sin(deg_to_rad(a)) * -1.3 + cos(deg_to_rad(a)) * 0.3, 3.2 + cos(deg_to_rad(a)) * 1.3 + sin(deg_to_rad(a)) * 0.3, 1.47), Models.WHITE, v(0, 0, a)))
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
			p.append_array(gable_roof(3.4, 1.32, 1.62, 1.12, Vector3.ZERO, ROOF_RED, ROOF_RED_D, false, 2))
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
			# A one-storey farmhouse, door on +z: cream boards on a stone plinth,
			# a steep red roof with its gable to the east (+x), a brick chimney,
			# shuttered windows with flower boxes and a lantern by the door.
			var p: Array = [K.box(v(4.3, 0.24, 3.5), v(0, 0.12, 0), STONE_D)]
			p.append(K.box(v(4.36, 0.06, 3.56), v(0, 0.25, 0), STONE))
			p.append_array(walls(4.0, 3.2, 2.2, CREAM, WALL_2, 5, 0.24))
			for cx: float in [-2.0, 2.0]:
				for cz: float in [-1.6, 1.6]:
					p.append(K.box(v(0.2, 2.2, 0.2), v(cx, 1.34, cz), Models.WHITE))
			p.append(K.box(v(4.1, 0.1, 0.1), v(0, 2.42, 1.64), Models.WHITE))
			p.append(K.box(v(0.1, 0.1, 3.3), v(2.04, 2.42, 0), Models.WHITE))
			# Gable ends and the roof (ridge along x, 40 degrees).
			p.append(prism(3.96, 3.2, 1.36, v(0, 2.44, 0), WALL_2))
			p.append_array(gable_roof(4.52, 1.95, 2.14, 1.66, Vector3.ZERO, ROOF_RED, ROOF_RED_D, false, 3))
			# Round attic window in the east gable.
			p.append(K.cyl(0.3, 0.3, 0.08, v(2.02, 2.95, 0), Models.WHITE, v(0, 0, 90), 12))
			p.append(K.cyl(0.22, 0.22, 0.1, v(2.03, 2.95, 0), GLASS, v(0, 0, 90), 12))
			p.append(K.box(v(0.12, 0.44, 0.05), v(2.06, 2.95, 0), Models.WHITE))
			p.append(K.box(v(0.12, 0.05, 0.44), v(2.06, 2.95, 0), Models.WHITE))
			# Chimney on the back slope.
			p.append(K.box(v(0.55, 1.7, 0.55), v(1.25, 3.55, -0.75), Models.BRICK))
			p.append(K.box(v(0.57, 0.08, 0.57), v(1.25, 3.95, -0.75), BRICK_D))
			p.append(K.box(v(0.68, 0.14, 0.68), v(1.25, 4.45, -0.75), BRICK_D))
			p.append(K.cyl(0.1, 0.1, 0.2, v(1.25, 4.6, -0.75), Models.GREY_D, Vector3.ZERO, 8))
			# Front door: sage green in a white frame, with a knob, a little
			# window, a tiled hood and a stone step.
			p.append(K.box(v(0.8, 1.5, 0.1), v(-0.9, 0.99, 1.63), SHUTTER))
			for dy: float in [0.62, 1.2]:
				p.append(K.box(v(0.56, 0.4, 0.04), v(-0.9, dy, 1.69), SHUTTER_D))
			p.append(K.box(v(0.36, 0.24, 0.05), v(-0.9, 1.45, 1.7), GLASS))
			p.append(K.sph(0.05, v(-0.6, 0.98, 1.72), Models.GOLD))
			p.append(K.box(v(1.04, 0.12, 0.12), v(-0.9, 1.8, 1.66), Models.WHITE))
			for s: float in [-1.0, 1.0]:
				p.append(K.box(v(0.1, 1.56, 0.12), v(-0.9 + s * 0.46, 1.02, 1.66), Models.WHITE))
				p.append(K.box(v(0.07, 0.3, 0.32), v(-0.9 + s * 0.52, 1.88, 1.78), Models.WOOD_D, v(-30, 0, 0)))
			p.append(K.box(v(1.3, 0.08, 0.55), v(-0.9, 2.02, 1.86), ROOF_RED, v(18, 0, 0)))
			p.append(K.box(v(1.32, 0.06, 0.08), v(-0.9, 1.94, 2.12), Models.WHITE, v(18, 0, 0)))
			p.append(K.box(v(1.1, 0.16, 0.5), v(-0.9, 0.08, 1.98), STONE))
			# Lantern beside the door.
			p.append(K.box(v(0.06, 0.06, 0.18), v(-1.55, 1.62, 1.7), Models.DARK))
			p.append(K.box(v(0.16, 0.24, 0.16), v(-1.55, 1.48, 1.8), LAMP))
			p.append(K.box(v(0.2, 0.05, 0.2), v(-1.55, 1.62, 1.8), Models.DARK))
			# Windows: a double one at the front, two on the east side.
			p.append_array(window(v(0.85, 1.38, 1.6), 0.9, 0.78, false, 1.0, SHUTTER, true))
			for wz: float in [-0.75, 0.75]:
				p.append_array(window(v(2.0, 1.38, wz), 0.6, 0.72, true, 1.0, SHUTTER, wz > 0.0))
			# Flagstones and two pots by the step.
			for i in 2:
				p.append(K.box(v(0.5, 0.04, 0.24), v(-0.9 + (0.08 if i == 0 else -0.06), 0.02, 2.33 + i * 0.13), STONE, v(0, 8 - i * 14, 0)))
			for px: float in [-1.62, -0.18]:
				p.append(K.cyl(0.16, 0.12, 0.26, v(px, 0.13, 2.3), BRICK_D, Vector3.ZERO, 8))
				p.append(K.sph(0.18, v(px, 0.36, 2.3), LEAF))
				p.append(K.sph(0.07, v(px + 0.05, 0.5, 2.36), FLOWERS[0 if px < -1.0 else 2]))
			return p
		"station":
			var p: Array = [K.box(v(3.2, 0.3, 4.2), v(0, 0.15, 0), STONE)]
			p.append_array(walls(2.6, 2.6, 2.0, Models.BRICK, BRICK_D, 5, 0.3, v(0, 0, -0.6)))
			p.append(K.box(v(0.8, 1.3, 0.1), v(0, 0.95, 0.72), Models.WOOD_D)); p.append(K.box(v(0.5, 0.5, 0.1), v(0.85, 1.5, 0.72), Color("bfe3f5")))
			for i in 4:
				var k := i / 4.0
				p.append(K.box(v(3.4 * (1.0 - k * 0.5), 0.24, 3.6 * (1.0 - k * 0.5)), v(0, 2.42 + i * 0.24, -0.4), NAVY if i % 2 == 0 else Color("2a4266")))
			p.append(K.box(v(0.14, 2.0, 0.14), v(-1.4, 1.3, 1.8), Models.WOOD_D)); p.append(K.box(v(0.14, 2.0, 0.14), v(1.4, 1.3, 1.8), Models.WOOD_D))
			p.append(K.box(v(3.2, 0.12, 1.4), v(0, 2.3, 1.5), NAVY))
			p.append(K.cyl(0.32, 0.32, 0.1, v(0, 3.0, 0.75), Models.WHITE, v(90, 0, 0), 12)); p.append(K.box(v(0.04, 0.22, 0.04), v(0, 3.06, 0.82), Models.DARK))
			p.append(K.box(v(1.2, 0.12, 0.4), v(-0.8, 0.6, 1.6), Models.WOOD)); p.append(K.box(v(0.1, 0.3, 0.4), v(-1.3, 0.45, 1.6), Models.WOOD_D)); p.append(K.box(v(0.1, 0.3, 0.4), v(-0.3, 0.45, 1.6), Models.WOOD_D))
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
		"door_mat":
			# A coir door mat with a green "grow" arrow: stand on it to see what the building sells.
			var dm: Array = [K.box(v(1.6, 0.04, 1.0), v(0, 0.02, 0), Color("8a6a3e")), K.box(v(1.42, 0.05, 0.82), v(0, 0.025, 0), Models.STRAW)]
			for i in 5:
				dm.append(K.box(v(1.42, 0.052, 0.035), v(0, 0.027, -0.33 + i * 0.165), Color("d8b45a")))
			dm.append_array([K.box(v(0.16, 0.06, 0.36), v(0, 0.03, 0.08), Models.GREEN_D), K.prism(v(0.46, 0.26, 0.06), v(0, 0.03, -0.2), Models.GREEN_D, v(-90, 0, 0))])
			return dm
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
		# Pieces the Workers Hut gains with each Bigger Hut level (see WorkersHut).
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
			# Bigger Hut: the hut with a lean-to and a gold plus.
			var uh: Array = Models.parts("helper_hut").duplicate()
			uh.append_array([K.box(v(0.8, 0.9, 1.6), v(-1.5, 0.45, 0), Models.WOOD), K.box(v(1.0, 0.1, 1.8), v(-1.5, 0.95, 0), ROOF_BLUE, v(0, 0, 14)),
				K.box(v(0.8, 0.24, 0.24), v(1.1, 2.9, 0.6), Models.GOLD, v(0, 35, 0)), K.box(v(0.24, 0.8, 0.24), v(1.1, 2.9, 0.6), Models.GOLD, v(0, 35, 0))])
			return uh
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
