class_name BuildingLook
extends RefCounted
## Play-test 13: a building's own upgrades (each asks for materials as well as
## money) rebuild it, step by step. A building names the upgrades that count
## (`look_upgrades`); the levels bought of them, added up, give its look.
##
## Play-test 17: Galicia builds in stone, and the farm is an old one being
## brought back. Before it is paid for, a building is an overgrown ruin: a
## few courses of granite in the grass and one corner still standing
## (`remnant`). Paid for, it is that RUIN cleared and put to use: broken
## walls of mossy field stone, open to the sky, a lean-to of old uralita on posts
## over the back. The first level mends it (PATCHED: the walls up to the
## eaves, a roof of old mossy uralita, old boards for doors and shutters), the
## second builds it properly (BUILT: new sheets, glass, whitewash inside) and
## FINE_AT levels add the flower pots and the pennant, and (play-test 22) put
## clay tiles where the sheets were. (Play-test 13's wooden
## hut and play-test 16's plank shelter are gone: nothing here is a shack.)

enum { RUIN, PATCHED, BUILT, FINE }

## Levels (added up) that make a building BUILT.
const BUILT_AT := 2

## Levels (added up) that make a building FINE.
const FINE_AT := 4

## Where a model's pennant stands, on its ridge (a model's own footprint is
## not a safe place for pots: a mill's wheel, a hórreo's pads).
const FLAG_AT := {"water_mill": Vector3(0, 3.45, -1.7), "horreo": Vector3(0, 2.75, 0)}

## Weathered boards, darkest to lightest (an old part maps by its brightness).
const BOARDS := [Color("4f3d2c"), Color("6b5139"), Color("866746"), Color("a18259"), Color("b89c72")]
## How much of the old colour shows through the boards (a hint of what it will be).
const HINT := 0.12
## Thatch ("colmo": rye straw), lightest to darkest.
const THATCH := [Color("d6b55e"), Color("b99443"), Color("94742f")]
## Trodden earth: a ruin's floor.
const EARTH := Color("a98d63")
## Ivy and bramble on old stone.
const IVY := [Color("3f7a35"), Color("56913f"), Color("2f6630")]
## The walls a model's ruin has: [centre, size (x, z), tallest height, the
## corner that still stands highest (signs of x and z), the side its doorway
## is in ("+x", "-x", "+z", "-z") and where along that side].
const RUIN_WALLS := {
	"water_mill": [Vector3(0, 0, -0.2), Vector2(2.7, 3.5), 2.2, Vector2(1, 1), "-x", -0.9],
}
## Wall thickness of a ruin.
const THICK := 0.3


## The levels bought of `ids`, added up.
static func levels(ids: PackedStringArray) -> int:
	var n := 0
	for id in ids:
		n += GameState.get_upgrade_level(StringName(id))
	return n


## RUIN, PATCHED, BUILT or FINE (BUILT when nothing counts: the building has
## no tiers).
static func tier(ids: PackedStringArray) -> int:
	if ids.is_empty():
		return BUILT
	var n := levels(ids)
	if n == 0:
		return RUIN
	# (play-test 19: FINE too once every level is bought: the Seed Hut's own
	# three stages are mended, built and fine)
	var top := 0
	for id in ids:
		var u: UpgradeData = GameState.upgrade_defs.get(StringName(id))
		top += u.max_level if u != null else 0
	return PATCHED if n < BUILT_AT else (BUILT if n < mini(FINE_AT, top) else FINE)


## Weathered board colour for a part that would be `col`.
static func board(col: Color) -> Color:
	var i := clampi(int(col.get_luminance() * BOARDS.size()), 0, BOARDS.size() - 1)
	return (BOARDS[i] as Color).lerp(col, HINT)


## True for a roof colour (uralita, an hórreo's tiles): what a mended
## building has an old roof in place of.
static func is_roof(col: Color) -> bool:
	if ModelsV2.is_sheet(col) or ModelsV2.is_tile(col):
		return true
	for c: Color in [ModelsV2.HORREO_TILE, ModelsV2.HORREO_TILE_D, Color("5d6672"), Color("4a525d")]:
		if absf(col.r - c.r) + absf(col.g - c.g) + absf(col.b - c.b) < 0.04:
			return true
	return false


## A model's parts mended (PATCHED): the stone stays stone, the roof is
## old uralita (an hórreo's is thatch), and whatever is wood or paint is old boards.
static func patched(parts: Array) -> Array:
	var out: Array = []
	for p: Dictionary in parts:
		var q := p.duplicate()
		var col: Color = p["c"]
		if ModelsV2.is_sheet(col):
			# (play-test 22: old sheets, dark and mossy; the hórreos keep their thatch)
			q["c"] = ModelsV2.URALITA_OLD if col.get_luminance() > ModelsV2.URALITA_D.get_luminance() + 0.03 else ModelsV2.URALITA_OLD_D
		elif is_roof(col):
			q["c"] = THATCH[0] if absf(col.r - ModelsV2.HORREO_TILE_D.r) > 0.04 and col.get_luminance() > 0.38 else THATCH[1]
		elif col.s >= 0.2 and not (col.h > 0.18 and col.h < 0.7):
			q["c"] = board(col)       # (stone is grey, moss and water are green and blue: they stay)
		out.append(q)
	return out


## Play-test 22: `parts` with its sheets of uralita turned to clay tiles: the
## roof of a building's last version ("the first versions of the buildings
## should have uralita roof but the latest should have the typical red-orange
## tiles of galicia").
static func tiled(parts: Array) -> Array:
	var out: Array = []
	for p: Dictionary in parts:
		var col: Color = p["c"]
		if ModelsV2.is_sheet(col):
			var q := p.duplicate()
			q["c"] = ModelsV2.TILE if col.get_luminance() > ModelsV2.URALITA_D.get_luminance() + 0.03 else ModelsV2.TILE_D
			out.append(q)
		else:
			out.append(p)
	return out


# ---------------------------------------------------------------- ruins
## How high a ruin's wall still stands at (x, z). `box`: the footprint (x, z);
## `corner`: the corner that stands highest (signs of x and z); `hi`, `lo`:
## its height there and at the far corner. Rough: it steps down in lumps, with
## a breach here and there, and is the same every time for the same `salt`.
static func ruin_height(x: float, z: float, box: Rect2, corner: Vector2, hi: float, lo: float, salt: int) -> float:
	var fx := (x - box.position.x) / maxf(box.size.x, 0.1)
	var fz := (z - box.position.y) / maxf(box.size.y, 0.1)
	if corner.x > 0.0:
		fx = 1.0 - fx
	if corner.y > 0.0:
		fz = 1.0 - fz
	var t := clampf((fx + fz) * 0.5, 0.0, 1.0)
	var h := lerpf(hi, lo, pow(t, 0.75))
	var k := int(floor(x / 0.95)) + 40
	var j := int(floor(z / 0.95)) + 40
	h += (Rubble.rnd(salt, k, j) - 0.5) * 0.7
	if Rubble.rnd(salt + 5, k, j) < 0.14 and t > 0.2:
		h *= 0.5                                   # a breach
	h += (Rubble.rnd(salt + 9, int(floor(x / 0.45)) + 80, int(floor(z / 0.45)) + 80) - 0.5) * 0.2
	return clampf(h, 0.22, hi)


## A broken wall of field stone. It runs along x (or z) from `a0` to `a1`, its
## middle at `fixed` on the other axis, `thick` thick; `height` (a Callable of
## the place along it) says how high it still stands there (under 0.1: a gap).
## Stones on both faces, laid as on every stone wall (Rubble), kept up to the
## height of the wall behind them: the top is ragged, stone by stone.
static func broken_wall(along_x: bool, a0: float, a1: float, fixed: float, thick: float, height: Callable, salt: int, moss: float = 1.3) -> Array:
	var K := MeshKit
	var out: Array = []
	if a1 - a0 < 0.12:
		return out
	var n := maxi(1, int(ceil((a1 - a0) / 0.45)))
	var w := (a1 - a0) / n
	var hs: Array = []
	var top := 0.0
	for i in n:
		var h: float = height.call(a0 + w * (i + 0.5))
		hs.append(h)
		top = maxf(top, h)
		if h < 0.1:
			continue
		var u := a0 + w * (i + 0.5)
		# The wall's heart, a little lower than its faces, and a stone lying on top.
		var core: Color = Rubble.STONES[(i + salt) % Rubble.STONES.size()]
		var cap: Color = Rubble.STONES[(i * 3 + salt + 2) % Rubble.STONES.size()]
		var tilt := (Rubble.rnd(salt + 3, i, 7) - 0.5) * 14.0
		if along_x:
			out.append(K.box(Vector3(w + 0.01, h - 0.06, thick - 0.02), Vector3(u, (h - 0.06) * 0.5, fixed), core.darkened(0.12)))
			out.append(K.box(Vector3(w * 0.8, 0.14, thick + 0.04), Vector3(u, h - 0.05, fixed), cap, Vector3(0, tilt, tilt * 0.4)))
		else:
			out.append(K.box(Vector3(thick - 0.02, h - 0.06, w + 0.01), Vector3(fixed, (h - 0.06) * 0.5, u), core.darkened(0.12)))
			out.append(K.box(Vector3(thick + 0.04, 0.14, w * 0.8), Vector3(fixed, h - 0.05, u), cap, Vector3(tilt * 0.4, tilt, 0)))
	if top < 0.1:
		return out
	for side: float in [1.0, -1.0]:
		for st: Dictionary in Rubble.face(along_x, a0, a1, fixed + side * thick * 0.5, 0.0, top, salt + (0 if side > 0.0 else 11), side, moss):
			var pos: Vector3 = st["p"]
			var u2 := pos.x if along_x else pos.z
			var h2: float = hs[clampi(int((u2 - a0) / w), 0, n - 1)]
			var half := 0.0
			if st.has("size"):
				half = (st["size"] as Vector3).y * 0.5
			if h2 >= 0.1 and pos.y + half <= h2 + 0.04:
				out.append(st)
	return out


## The four broken walls of a ruin round `box` (x, z; the walls stand inside
## it), with a doorway `door_w` wide in `door_side` ("+z" the front, "-z",
## "+x", "-x"; "" for none) at `door_at` along it.
static func ruin_walls(box: Rect2, corner: Vector2, hi: float, lo: float, salt: int, door_side: String = "+z", door_at: float = 0.0, door_w: float = 1.1) -> Array:
	var out: Array = []
	var x0 := box.position.x
	var x1 := box.end.x
	var z0 := box.position.y
	var z1 := box.end.y
	var t := THICK
	for wall: Array in [["-z", true, x0, x1, z0 + t * 0.5], ["+z", true, x0, x1, z1 - t * 0.5], ["-x", false, z0 + t, z1 - t, x0 + t * 0.5], ["+x", false, z0 + t, z1 - t, x1 - t * 0.5]]:
		var along_x: bool = wall[1]
		var fixed: float = wall[4]
		var is_door: bool = wall[0] == door_side
		var f := func(u: float) -> float:
			if is_door and absf(u - door_at) < door_w * 0.5:
				return 0.0
			return ruin_height(u if along_x else fixed, fixed if along_x else u, box, corner, hi, lo, salt)
		out.append_array(broken_wall(along_x, wall[2], wall[3], fixed, t, f, salt + out.size()))
	return out


## Play-test 22: where a ruin's walls (see ruin_walls, the same arguments)
## still stand high enough to stop a walker: [size, middle] boxes along its
## four sides. The doorway, the breaches and the stretches under `min_h` are
## left open: a ruin is walked into.
static func ruin_blocks(box: Rect2, corner: Vector2, hi: float, lo: float, salt: int, door_side: String = "+z", door_at: float = 0.0, door_w: float = 1.1, min_h: float = 0.4) -> Array:
	var out: Array = []
	var x0 := box.position.x
	var x1 := box.end.x
	var z0 := box.position.y
	var z1 := box.end.y
	var t := THICK
	for wall: Array in [["-z", true, x0, x1, z0 + t * 0.5], ["+z", true, x0, x1, z1 - t * 0.5], ["-x", false, z0 + t, z1 - t, x0 + t * 0.5], ["+x", false, z0 + t, z1 - t, x1 - t * 0.5]]:
		var along_x: bool = wall[1]
		var fixed: float = wall[4]
		var is_door: bool = wall[0] == door_side
		var a0: float = wall[2]
		var a1: float = wall[3]
		if a1 - a0 < 0.12:
			continue
		# (the same pieces as broken_wall)
		var n := maxi(1, int(ceil((a1 - a0) / 0.45)))
		var w := (a1 - a0) / n
		var from := -1
		for i in n + 1:
			var stands := false
			if i < n:
				var u := a0 + w * (i + 0.5)
				if not (is_door and absf(u - door_at) < door_w * 0.5):
					stands = ruin_height(u if along_x else fixed, fixed if along_x else u, box, corner, hi, lo, salt) >= min_h
			if stands and from < 0:
				from = i
			elif not stands and from >= 0:
				var u0 := a0 + w * from
				var u1 := a0 + w * i
				if along_x:
					out.append([Vector3(u1 - u0, 2.0, t), Vector3((u0 + u1) * 0.5, 1.0, fixed)])
				else:
					out.append([Vector3(t, 2.0, u1 - u0), Vector3(fixed, 1.0, (u0 + u1) * 0.5)])
				from = -1
	return out


## What lies about a ruin whose footprint is `box`: stones fallen from its
## walls, a beam of the old roof, ivy up its tallest corner and grass.
static func litter(box: Rect2, corner: Vector2, hi: float, salt: int, inside: bool = true) -> Array:
	var K := MeshKit
	var out: Array = []
	for i in 9:
		# Round the walls, close to their feet.
		var side := i % 4
		var f := Rubble.rnd(salt + 21, i, side)
		var off := 0.3 + 0.35 * Rubble.rnd(salt + 23, i, 1)
		var at := Vector3.ZERO
		match side:
			0: at = Vector3(lerpf(box.position.x, box.end.x, f), 0, box.position.y - off)
			1: at = Vector3(box.position.x - off, 0, lerpf(box.position.y, box.end.y, f))
			2: at = Vector3(lerpf(box.position.x, box.end.x, f), 0, box.end.y + off)
			_: at = Vector3(box.end.x + off, 0, lerpf(box.position.y, box.end.y, f))
		var sz := 0.22 + 0.26 * Rubble.rnd(salt + 27, i, 2)
		var col: Color = Rubble.STONES[(i + salt) % Rubble.STONES.size()]
		out.append(K.box(Vector3(sz * 1.3, sz * 0.75, sz), at + Vector3(0, sz * 0.3, 0), col, Vector3(Rubble.rnd(salt, i, 3) * 16.0 - 8.0, Rubble.rnd(salt, i, 4) * 180.0, 0)))
		if i % 3 == 0:
			out.append(K.sph(0.5, at + Vector3(0.18, 0.04, 0.1), Rubble.MOSS[i % Rubble.MOSS.size()], Vector3(0.5, 0.3, 0.42)))
	# Ivy over the corner that still stands.
	var cx := box.end.x - THICK * 0.5 if corner.x > 0.0 else box.position.x + THICK * 0.5
	var cz := box.end.y - THICK * 0.5 if corner.y > 0.0 else box.position.y + THICK * 0.5
	for i in 6:
		var up := hi * (0.35 + 0.11 * i)
		var along := 0.25 * i * (-corner.x if i % 2 == 0 else 0.0)
		var deep := 0.25 * i * (-corner.y if i % 2 == 1 else 0.0)
		out.append(K.sph(0.5, Vector3(cx + along, up, cz + deep), IVY[i % IVY.size()], Vector3(0.62 - 0.05 * i, 0.5, 0.62 - 0.05 * i)))
	if inside:
		# A beam of the old roof, one end still on the wall.
		var len := minf(box.size.y, box.size.x) * 0.75
		var mid := Vector3(cx - corner.x * box.size.x * 0.3, hi * 0.28, cz - corner.y * len * 0.42)
		out.append(K.box(Vector3(0.16, 0.16, len), mid, BOARDS[0], Vector3(-corner.y * 28.0, 12.0, 0)))
		for i in 4:
			var g := Vector3(lerpf(box.position.x + 0.6, box.end.x - 0.6, Rubble.rnd(salt + 31, i, 0)), 0.0, lerpf(box.position.y + 0.6, box.end.y - 0.6, Rubble.rnd(salt + 33, i, 0)))
			out.append(K.sph(0.5, g + Vector3(0, 0.05, 0), Rubble.MOSS[(i + 1) % Rubble.MOSS.size()], Vector3(0.6, 0.34, 0.5)))
	return out


## A whole ruin, standing free: its walls, its floor of earth and its litter.
static func ruin(box: Rect2, hi: float, salt: int, corner: Vector2 = Vector2(-1, -1), door_side: String = "+z", door_at: float = 0.0) -> Array:
	var out: Array = [MeshKit.box(Vector3(box.size.x - 0.1, 0.03, box.size.y - 0.1), Vector3(box.get_center().x, 0.015, box.get_center().y), EARTH)]
	out.append_array(ruin_walls(box, corner, hi, 0.5, salt, door_side, door_at))
	out.append_array(litter(box, corner, hi, salt))
	return out


## A round ruin (a tower mill, a kiln): eight broken walls in a ring of
## `radius`, the tallest at the back.
static func round_ruin(radius: float, hi: float, salt: int) -> Array:
	var K := MeshKit
	var out: Array = [K.cyl(radius - 0.1, radius - 0.1, 0.03, Vector3(0, 0.015, 0), EARTH, Vector3.ZERO, 12)]
	var n := 8
	var half := radius * tan(PI / n)
	var apothem := radius - THICK * 0.5
	for i in n:
		var ang := TAU * i / n
		# The front (towards +z) is the doorway's side: the lowest.
		var back := 0.5 - 0.5 * cos(ang)
		var top := lerpf(0.55, hi, back)
		var gap := i == 0
		var f := func(u: float) -> float:
			if gap and absf(u) < 0.45:
				return 0.0
			return clampf(top + (Rubble.rnd(salt + i, int(floor(u / 0.45)) + 20, 1) - 0.5) * 0.6, 0.25, hi)
		out.append_array(turned(broken_wall(true, -half - 0.02, half + 0.02, apothem, THICK, f, salt + i * 13), ang))
	for i in 7:
		var a := Rubble.rnd(salt + 41, i, 0) * TAU
		var r := radius + 0.3 + 0.4 * Rubble.rnd(salt + 43, i, 0)
		var sz := 0.22 + 0.24 * Rubble.rnd(salt + 47, i, 0)
		out.append(K.box(Vector3(sz * 1.3, sz * 0.75, sz), Vector3(sin(a) * r, sz * 0.3, cos(a) * r), Rubble.STONES[(i + salt) % Rubble.STONES.size()], Vector3(0, a * 57.0, 8.0)))
	for i in 5:
		out.append(K.sph(0.5, Vector3(sin(PI + 0.3 * i) * apothem, hi * (0.4 + 0.1 * i), cos(PI + 0.3 * i) * apothem), IVY[i % IVY.size()], Vector3(0.6 - 0.05 * i, 0.5, 0.6 - 0.05 * i)))
	return out


## Play-test 22: what is left of a cruceiro: its steps, their stones parted
## and mossy, the stump of its shaft, the drums that fell from it and the
## broken cross in the grass.
static func cross_ruin(salt: int) -> Array:
	var K := MeshKit
	var out: Array = []
	# The steps, stone by stone (the top one has lost a corner).
	for i in 3:
		var side := 2.6 - i * 0.62
		var n := 5 - i
		var w := side / n
		for a in n:
			for b in n:
				if i == 2 and a == n - 1 and b == n - 1:
					continue
				var k := i * 31 + a * 7 + b
				var col: Color = Rubble.STONES[int(Rubble.rnd(salt + 5, k, i) * Rubble.STONES.size()) % Rubble.STONES.size()]
				var sink := 0.05 * Rubble.rnd(salt + 9, k, 2)
				out.append(K.box(Vector3(w - 0.035, 0.24 - sink, w - 0.035), Vector3(-side * 0.5 + w * (a + 0.5), i * 0.24 + (0.24 - sink) * 0.5, -side * 0.5 + w * (b + 0.5)),
					col, Vector3((Rubble.rnd(salt + 11, k, 3) - 0.5) * 5.0, (Rubble.rnd(salt + 13, k, 4) - 0.5) * 6.0, (Rubble.rnd(salt + 15, k, 5) - 0.5) * 5.0)))
	# The plinth and the stump of the shaft, broken off aslant.
	out.append(K.box(Vector3(0.66, 0.44, 0.66), Vector3(0, 0.93, 0), Rubble.STONES[(salt + 2) % Rubble.STONES.size()], Vector3(0, 6, 0)))
	out.append(K.cyl(0.17, 0.2, 0.5, Vector3(0.02, 1.38, 0), Rubble.STONES[(salt + 4) % Rubble.STONES.size()], Vector3(4, 22.5, -9), 8))
	# Fallen drums, the capital and the cross, in two pieces.
	out.append(K.cyl(0.17, 0.19, 0.8, Vector3(1.75, 0.19, 0.7), Rubble.STONES[(salt + 1) % Rubble.STONES.size()], Vector3(90, 38, 0), 8))
	out.append(K.cyl(0.16, 0.17, 0.6, Vector3(-1.7, 0.18, 1.05), Rubble.STONES[(salt + 6) % Rubble.STONES.size()], Vector3(90, -64, 0), 8))
	out.append(K.cyl(0.32, 0.17, 0.3, Vector3(-1.75, 0.16, -0.5), Rubble.STONES[(salt + 3) % Rubble.STONES.size()], Vector3(72, 20, 0), 8))
	out.append(K.box(Vector3(0.84, 0.15, 0.17), Vector3(1.55, 0.09, -0.75), Rubble.STONES[(salt + 5) % Rubble.STONES.size()], Vector3(0, 24, 0)))
	out.append(K.box(Vector3(0.18, 0.15, 0.6), Vector3(1.5, 0.09, -0.42), Rubble.STONES[(salt + 5) % Rubble.STONES.size()], Vector3(0, 24, 0)))
	out.append(K.box(Vector3(0.18, 0.15, 0.46), Vector3(0.75, 0.09, -1.75), Rubble.STONES[(salt + 7) % Rubble.STONES.size()], Vector3(0, -50, 4)))
	# Small stones in the grass, moss on the steps and ivy up the stump.
	for i in 6:
		var ang := Rubble.rnd(salt + 41, i, 0) * TAU
		var r := 1.75 + 0.4 * Rubble.rnd(salt + 43, i, 0)
		var sz := 0.16 + 0.16 * Rubble.rnd(salt + 47, i, 0)
		out.append(K.box(Vector3(sz * 1.3, sz * 0.7, sz), Vector3(sin(ang) * r, sz * 0.3, cos(ang) * r), Rubble.STONES[(i + salt) % Rubble.STONES.size()], Vector3(0, ang * 57.0, 8.0)))
	for i in 7:
		var ang2 := Rubble.rnd(salt + 51, i, 0) * TAU
		var r2 := 0.5 + 0.75 * Rubble.rnd(salt + 53, i, 0)
		var step := clampi(int((1.3 - r2) / 0.31), 0, 2)
		out.append(K.sph(0.2, Vector3(sin(ang2) * r2, (step + 1) * 0.24, cos(ang2) * r2), Rubble.MOSS[i % Rubble.MOSS.size()], Vector3(1.3, 0.3, 1.0)))
	for i in 4:
		out.append(K.sph(0.24, Vector3(-0.16 + 0.07 * i, 0.9 + 0.2 * i, -0.24 + 0.05 * i), IVY[i % IVY.size()], Vector3(0.7, 0.6, 0.7)))
	return out


## `parts` turned by `angle` (radians) about the y axis.
static func turned(parts: Array, angle: float) -> Array:
	var out: Array = []
	for p: Dictionary in parts:
		var q := p.duplicate()
		q["p"] = (p["p"] as Vector3).rotated(Vector3.UP, angle)
		var r: Vector3 = p.get("r", Vector3.ZERO)
		q["r"] = Vector3(r.x, r.y + rad_to_deg(angle), r.z)
		out.append(q)
	return out


## What is left of a building before it is paid for (the walls round `box`,
## x and z): a course or two of stone in the grass, and the corner `corner`
## still standing `hi` high. Nothing here is tall enough to be in the way.
static func remnant(box: Rect2, corner: Vector2, hi: float, salt: int, bramble: bool = true) -> Array:
	var out: Array = []
	var x0 := box.position.x
	var x1 := box.end.x
	var z0 := box.position.y
	var z1 := box.end.y
	var t := THICK
	var cx := x1 if corner.x > 0.0 else x0
	var cz := z1 if corner.y > 0.0 else z0
	for wall: Array in [[true, x0, x1, z0 + t * 0.5], [true, x0, x1, z1 - t * 0.5], [false, z0 + t, z1 - t, x0 + t * 0.5], [false, z0 + t, z1 - t, x1 - t * 0.5]]:
		var along_x: bool = wall[0]
		var fixed: float = wall[3]
		var n0 := out.size()
		var f := func(u: float) -> float:
			var x := u if along_x else fixed
			var z := fixed if along_x else u
			var d := maxf(absf(x - cx), absf(z - cz))
			var k := int(floor(u / 0.9)) + 30
			var low := 0.2 + 0.3 * Rubble.rnd(salt + n0, k, 2)
			if Rubble.rnd(salt + n0 + 3, k, 5) < 0.22:
				low = 0.0                      # a gap: the stones were carried off
			if d < 2.1:
				return maxf(low, hi * (1.0 - d / 2.1) + 0.3)
			return low
		out.append_array(broken_wall(along_x, wall[1], wall[2], fixed, t, f, salt + n0, 1.6))
	out.append_array(litter(box, corner, hi * 0.8, salt, false))
	# Bramble and tall grass where the floor was (not where a pad lies).
	for i in (7 if bramble else 0):
		var g := Vector3(lerpf(x0 + 0.7, x1 - 0.7, Rubble.rnd(salt + 51, i, 0)), 0.0, lerpf(z0 + 0.7, z1 - 0.7, Rubble.rnd(salt + 53, i, 0)))
		var sc := 0.5 + 0.5 * Rubble.rnd(salt + 57, i, 0)
		out.append(MeshKit.sph(0.5, g + Vector3(0, 0.08, 0), IVY[i % IVY.size()] if i % 2 == 0 else Rubble.MOSS[i % Rubble.MOSS.size()], Vector3(0.9 * sc, 0.5 * sc, 0.8 * sc)))
	return out


## A lean-to over the back of `box` (local space, the front is +z): four
## posts and a roof of old uralita sloping down to the front, which stays open to
## the sky, so what works under it shows from the camera. At most
## MAX_SHELTER wide. The cover a ruin gets when it is put to use.
const MAX_SHELTER := Vector2(5.6, 4.4)

static func lean_to(box: AABB) -> Array:
	var K := MeshKit
	var out: Array = []
	var cx := box.get_center().x
	var half_w := minf(box.size.x, MAX_SHELTER.x) * 0.5 - 0.15
	var x0 := cx - half_w
	var x1 := cx + half_w
	var z0 := box.position.z + 0.15
	var z1 := z0 + minf(box.size.z - 0.3, MAX_SHELTER.y) * 0.55
	var back_h := clampf(box.size.y * 0.6, 2.1, 2.5)
	var front_h := back_h - 0.4
	for c: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		var h := back_h if c.y < (z0 + z1) * 0.5 else front_h
		out.append(K.box(Vector3(0.14, h, 0.14), Vector3(c.x, h * 0.5, c.y), BOARDS[1]))
	out.append(K.box(Vector3(x1 - x0 + 0.14, 0.12, 0.12), Vector3((x0 + x1) * 0.5, back_h - 0.06, z0), BOARDS[0]))
	out.append(K.box(Vector3(x1 - x0 + 0.14, 0.12, 0.12), Vector3((x0 + x1) * 0.5, front_h - 0.06, z1), BOARDS[0]))
	var depth := z1 - z0 + 0.5
	var slope := rad_to_deg(atan2(back_h - front_h, z1 - z0))
	var mid := Vector3((x0 + x1) * 0.5, (back_h + front_h) * 0.5 + 0.06, (z0 + z1) * 0.5 + 0.1)
	# Play-test 22: old sheets of uralita (it was bundles of straw), and two
	# poles laid across them to hold them down.
	out.append_array(ModelsV2.sheet(Vector3(x1 - x0 + 0.5, 0.08, depth), mid, slope, true))
	for f: float in [-0.25, 0.25]:
		var zz := mid.z + depth * f
		var yy := mid.y + 0.12 - (zz - mid.z) * tan(deg_to_rad(slope))
		out.append(K.box(Vector3(x1 - x0 + 0.6, 0.06, 0.07), Vector3(mid.x, yy, zz), BOARDS[0], Vector3(slope, 0, 0)))
	return out


## A model as a ruin put to use: its broken walls (RUIN_WALLS), whatever of
## it stands outside them (a mill's wheel pier and flume, sacks by the door)
## and a lean-to of old uralita over the back.
static func ruin_model(model_id: String, parts: Array) -> Array:
	var spec: Array = RUIN_WALLS[model_id]
	var c: Vector3 = spec[0]
	var sz: Vector2 = spec[1]
	var box := Rect2(c.x - sz.x * 0.5, c.z - sz.y * 0.5, sz.x, sz.y)
	var out: Array = [MeshKit.box(Vector3(sz.x + 0.3, 0.2, sz.y + 0.4), Vector3(c.x, 0.1, c.z), ModelsV2.GRANITE_JOINT)]
	for p: Dictionary in parts:
		var pos: Vector3 = p["p"]
		if not box.grow(0.12).has_point(Vector2(pos.x, pos.z)):
			var q := p.duplicate()
			var col: Color = p["c"]
			if is_roof(col) or (col.s < 0.2 and pos.y > float(spec[2])):
				continue                  # (the roof's eaves and verges reach past the walls)
			if col.s >= 0.2 and not (col.h > 0.18 and col.h < 0.7):
				q["c"] = board(col)
			out.append(q)
	var side: String = spec[4]
	out.append_array(ruin_walls(box, spec[3], spec[2], 0.7, hash(model_id) % 97, side, float(spec[5]) + (c.z if side.ends_with("x") else c.x)))
	out.append_array(litter(box, spec[3], spec[2], hash(model_id) % 89, false))
	out.append_array(lean_to(AABB(Vector3(box.position.x, 0, box.position.y), Vector3(box.size.x, float(spec[2]) + 1.6, box.size.y))))
	return out


## The finishing touches round a building whose footprint is `box` (local
## space; the front is +z, the top the ridge): flower pots at the front
## corners and a pennant on a pole beside its east side.
static func fine_parts(box: AABB) -> Array:
	var K := MeshKit
	var p: Array = []
	var front := box.end.z + 0.35
	var flowers := [Color("e8546b"), Color("f2c14e"), Color("b98ae0")]
	var i := 0
	for x: float in [box.position.x + 0.3, box.end.x - 0.3]:
		var at := Vector3(x, 0, front)
		p.append(K.cyl(0.24, 0.18, 0.36, at + Vector3(0, 0.18, 0), Color("b5643c"), Vector3.ZERO, 10))
		p.append(K.sph(0.24, at + Vector3(0, 0.44, 0), Color("4f9a4a"), Vector3(1.0, 0.7, 1.0)))
		for k in 3:
			var a := TAU * k / 3.0 + i
			p.append(K.sph(0.08, at + Vector3(cos(a) * 0.13, 0.55, sin(a) * 0.13), flowers[(k + i) % flowers.size()]))
		i += 1
	var top := box.end.y + 0.6
	p.append_array(flag(Vector3(box.end.x + 0.35, 0, (box.position.z + box.end.z) * 0.5), top))
	return p


## A pennant on a pole `height` tall standing at `at`.
static func flag(at: Vector3, height: float) -> Array:
	return [MeshKit.cyl(0.04, 0.05, height, at + Vector3(0, height * 0.5, 0), Models.WOOD_D, Vector3.ZERO, 6),
		MeshKit.prism(Vector3(0.05, 0.4, 0.7), at + Vector3(0, height - 0.25, 0.35), Color("d94a3d"), Vector3(90, 0, 0))]


## The model `model_id` with look `t` (an artist-made override scene, or a
## model without parts, always looks the same; a model without ruin walls of
## its own starts PATCHED).
static func model(model_id: String, t: int) -> Node3D:
	var parts: Array = Models.parts(model_id)
	if t == BUILT or parts.is_empty() or ResourceLoader.exists("res://scenes/models/%s.tscn" % model_id):
		return MeshKit.model(model_id)
	if t == RUIN and not RUIN_WALLS.has(model_id):
		t = PATCHED
	return MeshKit.instance(parts_of(model_id, t), "look_%s_%d" % [model_id, t])


## The parts of model `model_id` with look `t`, as `model` builds them (the
## time-lapse lays them course by course). Empty for an artist-made scene.
static func parts_of(model_id: String, t: int) -> Array:
	var parts: Array = Models.parts(model_id)
	if parts.is_empty() or ResourceLoader.exists("res://scenes/models/%s.tscn" % model_id):
		return []
	if t == BUILT:
		return parts
	if t == RUIN and RUIN_WALLS.has(model_id):
		return ruin_model(model_id, parts)
	if t == RUIN or t == PATCHED:
		return patched(parts)
	# FINE: tiles where the sheets were, and a pennant.
	parts = tiled(parts)
	if FLAG_AT.has(model_id):
		return parts + flag(FLAG_AT[model_id], 1.2)
	return parts


## Dust, confetti and a thud where a building has just been rebuilt.
static func cheer(node: Node3D, height: float) -> void:
	if not node.is_inside_tree() or not node.is_visible_in_tree():
		return
	Fx.dust(node.global_position + Vector3(0, 0.3, 0))
	Fx.confetti(node.global_position + Vector3(0, height, 0))
	AudioManager.play("thud", 0.9, -4.0)
