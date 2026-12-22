class_name Furniture
extends RefCounted
## Play-test 3: what things stand on. Every market display and every output
## pile gets a piece of furniture that suits its product (crates of vegetables,
## sacks of flour, chill cabinets for milk and cheese, pallets of bricks...)
## instead of one grey pad for everything. The stacks sit on the furniture's
## top (`top()`); the pile's grid, zones and colliders stay as they were.

# ---------------------------------------------------------------- market displays
## Shelf display kinds. Footprint 1.9 x 0.95 m (the Shelf's collider), local +Z
## is the customers' side, -Z the side the farmer restocks from.
const DISPLAY_KIND := {
	&"carrot": "crates", &"tomato": "crates", &"potato": "crates", &"kale": "punnets",
	&"corn": "sacks", &"flour": "sacks",
	&"bread": "bread_rack", &"empanada": "bakery_table", &"cake": "bakery_table",
	&"sauce": "dresser", &"caldo": "dresser", &"truffle": "deli_case",
	&"egg": "chill", &"milk": "chill", &"cheese": "chill",
	&"wool": "fabric_table", &"cloth": "fabric_table",
}

# ---------------------------------------------------------------- output piles
## Output kinds by product. Footprint about 1.9 x 1.5 m; low and not solid, so
## the farmer still walks up to (and over the edge of) the pile.
const OUTPUT_KIND := {
	&"carrot": "crate", &"tomato": "crate", &"potato": "crate", &"kale": "crate", &"truffle": "crate", &"scraps": "crate", &"egg": "crate",
	&"log": "pallet", &"plank": "pallet", &"stone": "pallet", &"brick": "pallet", &"flour": "pallet", &"hay": "pallet", &"water": "pallet",
	&"bread": "table", &"empanada": "table", &"cake": "table", &"caldo": "table", &"sauce": "table", &"cheese": "table",
	&"milk": "cooler",
	&"wool": "basket", &"cloth": "basket",
}
const KIND_TOP := {"crate": 0.1, "pallet": 0.17, "table": 0.72, "cooler": 0.3, "basket": 0.12, "cash_table": 0.66,
	"crates": 0.62, "punnets": 0.74, "sacks": 0.5, "bread_rack": 0.78, "bakery_table": 0.8, "dresser": 0.86,
	"chill": 0.72, "deli_case": 0.84, "fabric_table": 0.76,
	"wall_bread": 0.8, "wall_pastry": 0.84, "wall_fridge": 0.62, "wall_dairy": 0.72, "wall_eggs": 0.8}
## Play-test 5: units that stand against the hall's back wall (customers and
## the farmer both use the front, local +Z).
const WALL_KIND := {&"bread": "wall_bread", &"empanada": "wall_pastry", &"cake": "wall_pastry",
	&"egg": "wall_eggs", &"milk": "wall_fridge", &"cheese": "wall_dairy"}

const BURLAP := Color("c9a66b")
const BURLAP_D := Color("a9874f")
const CHILL := Color("e8f1f4")
const CHILL_D := Color("9fb7c2")
const ICE := Color("bfe8f5")
const SAGE := Color("6f9f8f")
const SAGE_D := Color("557d70")
const CLOTH_RED := Color("d9534a")
const CLOTH_GREEN := Color("4f8a5b")


static func display_kind(id: StringName) -> String:
	return DISPLAY_KIND.get(id, "crates")


static func output_kind(id: StringName) -> String:
	return OUTPUT_KIND.get(id, "pallet")


static func top(kind: String) -> float:
	return KIND_TOP.get(kind, 0.06)


## Puts the furniture for `id` under an output pile and lifts the stacks onto it.
static func dress_output(pile: PileContainer, id: StringName) -> void:
	var kind := output_kind(id)
	pile.base_height = top(kind)
	pile.set_meta("furniture", kind)
	var mi := MeshKit.instance(parts(kind), "furniture_" + kind)
	mi.name = "Furniture"
	pile.add_child(mi)


static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func parts(kind: String) -> Array:
	var K := MeshKit
	var p: Array = []
	match kind:
		# ---- output piles
		"crate":
			# One big open produce crate: slatted sides, the stacks inside.
			p.append(K.box(v(1.8, 0.08, 1.4), v(0, 0.04, 0), Models.WOOD_D))
			for z: float in [-0.66, 0.66]:
				for y: float in [0.14, 0.3]:
					p.append(K.box(v(1.8, 0.12, 0.07), v(0, y, z), Models.WOOD if y < 0.2 else Models.WOOD_L))
			for x: float in [-0.87, 0.87]:
				for y: float in [0.14, 0.3]:
					p.append(K.box(v(0.07, 0.12, 1.3), v(x, y, 0), Models.WOOD if y < 0.2 else Models.WOOD_L))
				for z: float in [-0.66, 0.66]:
					p.append(K.box(v(0.1, 0.4, 0.1), v(x, 0.2, z), Models.WOOD_D))
		"pallet":
			# A shipping pallet: three runners and top boards.
			for z: float in [-0.6, 0.0, 0.6]:
				p.append(K.box(v(1.8, 0.09, 0.14), v(0, 0.045, z), Models.WOOD_D))
			for i in 7:
				p.append(K.box(v(0.22, 0.05, 1.42), v(-0.78 + i * 0.26, 0.12, 0), Models.WOOD_L if i % 2 == 0 else Models.WOOD))
		"table":
			# A plain work table with a cloth runner.
			for x: float in [-0.8, 0.8]:
				for z: float in [-0.56, 0.56]:
					p.append(K.box(v(0.09, 0.66, 0.09), v(x, 0.33, z), Models.WOOD_D))
			p.append(K.box(v(1.86, 0.08, 1.36), v(0, 0.68, 0), Models.WOOD))
			p.append(K.box(v(1.86, 0.1, 0.06), v(0, 0.58, 0.66), Models.WOOD_D))
			p.append(K.box(v(0.5, 0.01, 1.38), v(0, 0.725, 0), Models.CREAM))
		"cooler":
			# A low cooling bin: white sides, a blue rim, ice inside.
			p.append(K.box(v(1.8, 0.28, 1.4), v(0, 0.14, 0), CHILL))
			p.append(K.box(v(1.86, 0.06, 1.46), v(0, 0.3, 0), CHILL_D))
			p.append(K.box(v(1.6, 0.02, 1.2), v(0, 0.29, 0), ICE))
			p.append(K.box(v(1.8, 0.06, 0.04), v(0, 0.06, 0.71), Models.BLUE))
		"basket":
			# A wide wicker basket.
			p.append(K.box(v(1.7, 0.08, 1.3), v(0, 0.04, 0), Models.STRAW.darkened(0.15)))
			for z: float in [-0.63, 0.63]:
				p.append(K.box(v(1.74, 0.34, 0.08), v(0, 0.2, z), Models.STRAW))
			for x: float in [-0.83, 0.83]:
				p.append(K.box(v(0.08, 0.34, 1.26), v(x, 0.2, 0), Models.STRAW))
			for z2: float in [-0.66, 0.66]:
				p.append(K.box(v(1.78, 0.05, 0.1), v(0, 0.38, z2), Models.STRAW.darkened(0.2)))
		"cash_table":
			# The till table next to the counter: bills pile up on it.
			for x: float in [-0.66, 0.66]:
				for z: float in [-0.42, 0.42]:
					p.append(K.box(v(0.09, 0.6, 0.09), v(x, 0.3, z), Models.WOOD_D))
			p.append(K.box(v(1.52, 0.06, 1.02), v(0, 0.63, 0), Models.WOOD_L))
			p.append(K.box(v(1.4, 0.01, 0.88), v(0, 0.665, 0), Color("2f6b45")))
			p.append(K.box(v(1.52, 0.1, 0.05), v(0, 0.55, 0.5), Models.WOOD_D))
		# ---- market displays (1.9 x 0.95, customers on +Z)
		"crates":
			# Market crates tipped towards the customers on a low stand.
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.38, 0.38]:
					p.append(K.box(v(0.1, 0.4, 0.1), v(x, 0.2, z), Models.WOOD_D))
			p.append(K.box(v(1.9, 0.08, 0.95), v(0, 0.42, 0), Models.WOOD_D))
			for i in 4:
				var x2 := -0.71 + i * 0.475
				p.append(K.box(v(0.44, 0.05, 0.9), v(x2, 0.5, 0), Models.WOOD_L, v(-8, 0, 0)))
				p.append(K.box(v(0.44, 0.16, 0.05), v(x2, 0.56, 0.44), Models.WOOD, v(-8, 0, 0)))
				p.append(K.box(v(0.44, 0.2, 0.05), v(x2, 0.6, -0.44), Models.WOOD, v(-8, 0, 0)))
				p.append(K.box(v(0.04, 0.18, 0.9), v(x2 - 0.2, 0.58, 0), Models.WOOD, v(-8, 0, 0)))
			p.append(K.box(v(1.0, 0.16, 0.04), v(0, 0.3, 0.49), Models.CREAM))
		"punnets":
			# A small table with a green cloth and berry punnets.
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.38, 0.38]:
					p.append(K.box(v(0.08, 0.66, 0.08), v(x, 0.33, z), Models.WOOD_D))
			p.append(K.box(v(1.92, 0.06, 0.97), v(0, 0.69, 0), Models.WOOD))
			p.append(K.box(v(1.96, 0.3, 0.02), v(0, 0.56, 0.49), CLOTH_GREEN))
			p.append(K.box(v(1.96, 0.02, 0.99), v(0, 0.72, 0), CLOTH_GREEN))
			for i in 4:
				p.append(K.box(v(0.3, 0.05, 0.3), v(-0.66 + i * 0.44, 0.735, 0.2), Color("9ccf6a")))
		"sacks":
			# Open burlap sacks on a pallet, their tops rolled down.
			p.append(K.box(v(1.9, 0.12, 0.95), v(0, 0.06, 0), Models.WOOD_D))
			for i in 4:
				var x3 := -0.69 + i * 0.46
				for z3: float in [-0.21, 0.21]:
					p.append(K.cyl(0.2, 0.23, 0.36, v(x3, 0.3, z3), BURLAP, Vector3.ZERO, 8))
					p.append(K.cyl(0.22, 0.22, 0.07, v(x3, 0.47, z3), BURLAP_D, Vector3.ZERO, 8))
		"bread_rack":
			# A baker's rack: two slanted wooden tiers with wicker trays.
			for x: float in [-0.88, 0.88]:
				p.append(K.box(v(0.08, 1.0, 0.9), v(x, 0.5, 0), Models.WOOD_D))
			p.append(K.box(v(1.8, 0.06, 0.9), v(0, 0.28, 0), Models.WOOD, v(-10, 0, 0)))
			p.append(K.box(v(1.8, 0.06, 0.9), v(0, 0.74, 0), Models.WOOD, v(-6, 0, 0)))
			for i in 3:
				p.append(K.box(v(0.52, 0.06, 0.7), v(-0.6 + i * 0.6, 0.33, 0.02), Models.STRAW, v(-10, 0, 0)))
			p.append(K.box(v(1.9, 0.5, 0.05), v(0, 1.05, -0.46), Models.WOOD_L))
			p.append(K.box(v(1.2, 0.18, 0.06), v(0, 1.2, -0.43), Models.CREAM))
		"bakery_table":
			# A table with a red-and-white cloth and a cake stand.
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.38, 0.38]:
					p.append(K.box(v(0.08, 0.72, 0.08), v(x, 0.36, z), Models.WOOD_D))
			p.append(K.box(v(1.92, 0.06, 0.97), v(0, 0.75, 0), Models.WOOD))
			for i in 8:
				p.append(K.box(v(0.245, 0.3, 0.02), v(-0.86 + i * 0.245, 0.64, 0.49), CLOTH_RED if i % 2 == 0 else Models.WHITE))
			p.append(K.box(v(1.96, 0.02, 0.99), v(0, 0.79, 0), Models.WHITE))
			p.append(K.cyl(0.04, 0.06, 0.2, v(0.78, 0.9, -0.32), Models.WHITE, Vector3.ZERO, 8))
			p.append(K.cyl(0.18, 0.18, 0.03, v(0.78, 1.01, -0.32), Models.WHITE, Vector3.ZERO, 10))
		"dresser":
			# A painted dresser: cupboard doors below, a shelf of jars at the back.
			p.append(K.box(v(1.9, 0.8, 0.9), v(0, 0.4, 0), SAGE))
			p.append(K.box(v(1.96, 0.06, 0.97), v(0, 0.83, 0), Models.WOOD))
			for x: float in [-0.47, 0.47]:
				p.append(K.box(v(0.84, 0.6, 0.03), v(x, 0.42, 0.46), SAGE_D))
				p.append(K.sph(0.035, v(x + (0.32 if x < 0 else -0.32), 0.45, 0.49), Models.GOLD))
			p.append(K.box(v(1.9, 0.62, 0.06), v(0, 1.17, -0.45), SAGE))
			p.append(K.box(v(1.9, 0.04, 0.16), v(0, 1.2, -0.37), Models.WOOD))
			for i in 6:
				var jx := -0.75 + i * 0.3
				p.append(K.cyl(0.06, 0.06, 0.13, v(jx, 1.29, -0.37), [Models.RED, Color("d9534a"), Models.PUMPKIN][i % 3] as Color, Vector3.ZERO, 8))
				p.append(K.cyl(0.065, 0.065, 0.03, v(jx, 1.37, -0.37), Models.WHITE, Vector3.ZERO, 8))
		"chill":
			# A chill cabinet: white body, a frosty well and a blue light strip.
			p.append(K.box(v(1.9, 0.1, 0.95), v(0, 0.05, 0), Models.GREY_D))
			p.append(K.box(v(1.9, 0.6, 0.95), v(0, 0.4, 0), CHILL))
			p.append(K.box(v(1.94, 0.06, 0.99), v(0, 0.71, 0), CHILL_D))
			p.append(K.box(v(1.7, 0.02, 0.76), v(0, 0.7, 0), ICE))
			p.append(K.box(v(1.9, 0.06, 0.02), v(0, 0.56, 0.48), Models.BLUE))
			p.append(K.box(v(1.9, 0.36, 0.06), v(0, 0.92, 0.47), ICE, v(-12, 0, 0)))
			for x: float in [-0.94, 0.94]:
				p.append(K.box(v(0.04, 0.4, 0.95), v(x, 0.9, 0), CHILL_D))
		"deli_case":
			# A deli counter: wooden base, a glass front leaning back.
			p.append(K.box(v(1.9, 0.78, 0.9), v(0, 0.39, 0), Models.WOOD_D))
			p.append(K.box(v(1.96, 0.06, 0.97), v(0, 0.81, 0), Models.WOOD_L))
			for i in 4:
				p.append(K.box(v(0.4, 0.5, 0.03), v(-0.69 + i * 0.46, 0.4, 0.46), Models.WOOD))
			p.append(K.box(v(1.9, 0.42, 0.04), v(0, 1.05, 0.44), ICE, v(-22, 0, 0)))
			p.append(K.box(v(1.9, 0.04, 0.3), v(0, 1.27, 0.32), ICE))
			for x: float in [-0.94, 0.94]:
				p.append(K.box(v(0.04, 0.46, 0.6), v(x, 1.04, 0.18), Models.WOOD_L))
		"fabric_table":
			# A draper's table: a long cloth over it and a basket of yarn.
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.38, 0.38]:
					p.append(K.box(v(0.08, 0.7, 0.08), v(x, 0.35, z), Models.WOOD_D))
			p.append(K.box(v(1.92, 0.06, 0.97), v(0, 0.73, 0), Models.WOOD))
			p.append(K.box(v(1.96, 0.42, 0.02), v(0, 0.55, 0.49), Color("7b5ea7")))
			p.append(K.box(v(1.96, 0.02, 0.99), v(0, 0.765, 0), Color("7b5ea7")))
			p.append(K.cyl(0.2, 0.16, 0.24, v(-0.8, 0.12, 0.62), Models.STRAW, Vector3.ZERO, 10))
			for k in 3:
				p.append(K.sph(0.09, v(-0.86 + k * 0.08, 0.27, 0.6 + (k % 2) * 0.06), [Color("e86a9a"), Models.WHITE, Color("4a90d9")][k] as Color))
		# ---- play-test 5: wall units (2.3 m tall at the back, open to the front)
		"wall_bread":
			# A baker's wall: a chestnut counter, slatted shelves of loaves
			# above it and wicker baskets underneath.
			_wall_back(p, Models.WOOD_D, Models.WOOD, Color("f3e6c4"))
			p.append(K.box(v(1.9, 0.74, 0.9), v(0, 0.37, 0.02), Models.WOOD))
			p.append(K.box(v(1.96, 0.06, 0.97), v(0, 0.77, 0.02), Models.WOOD_L))
			for i in 3:
				p.append(K.box(v(0.5, 0.34, 0.04), v(-0.6 + i * 0.6, 0.36, 0.49), Models.STRAW))
				p.append(K.box(v(0.52, 0.05, 0.06), v(-0.6 + i * 0.6, 0.55, 0.49), Models.WOOD_D))
			for i in 5:
				var lx := -0.72 + i * 0.36
				p.append(K.sph(0.5, v(lx, 2.12, -0.33), Color("c98a4a") if i % 2 == 0 else Color("b9783a"), v(0.3, 0.2, 0.2)))
		"wall_pastry":
			# A pastry case: a glass-fronted counter on a white base, with a
			# shelf of cake stands on the wall behind it.
			_wall_back(p, Color("e8ded0"), Color("d9cdb8"), Color("f7efe2"))
			p.append(K.box(v(1.9, 0.78, 0.9), v(0, 0.39, 0.02), Color("f1e7d6")))
			p.append(K.box(v(1.96, 0.06, 0.97), v(0, 0.81, 0.02), Models.WOOD_L))
			p.append(K.box(v(1.9, 0.08, 0.92), v(0, 0.04, 0.02), Models.WOOD_D))
			for i in 3:
				p.append(K.box(v(0.5, 0.42, 0.03), v(-0.62 + i * 0.62, 0.42, 0.485), ICE))
			for i in 3:
				var sx := -0.62 + i * 0.62
				p.append(K.cyl(0.03, 0.05, 0.12, v(sx, 2.11, -0.33), Models.WHITE, Vector3.ZERO, 8))
				p.append(K.cyl(0.16, 0.16, 0.03, v(sx, 2.18, -0.33), Models.WHITE, Vector3.ZERO, 12))
				p.append(K.cyl(0.11, 0.11, 0.1, v(sx, 2.25, -0.33), [Color("e58ad0"), Color("f3d9a0"), Color("8a5a3c")][i] as Color, Vector3.ZERO, 12))
		"wall_fridge":
			# An upright chiller for bottles: white sides, a cold blue back, a
			# lit header and vents at the foot.
			_wall_back(p, CHILL, CHILL_D, ICE)
			p.append(K.box(v(1.9, 0.56, 0.9), v(0, 0.28, 0.02), CHILL))
			p.append(K.box(v(1.94, 0.06, 0.94), v(0, 0.59, 0.02), CHILL_D))
			p.append(K.box(v(1.7, 0.02, 0.74), v(0, 0.615, 0.02), ICE))
			for i in 6:
				p.append(K.box(v(0.2, 0.05, 0.02), v(-0.7 + i * 0.28, 0.16, 0.48), CHILL_D))
			p.append(K.box(v(1.9, 0.05, 0.02), v(0, 0.5, 0.48), Models.BLUE))
			p.append(K.box(v(1.9, 0.26, 0.5), v(0, 2.18, -0.2), CHILL))
			p.append(K.box(v(1.5, 0.14, 0.02), v(0, 2.18, 0.06), Models.BLUE))
			for x: float in [-0.93, 0.93]:
				p.append(K.box(v(0.05, 1.5, 0.5), v(x, 1.36, -0.2), ICE))
		"wall_dairy":
			# A cheese counter: a cold marble top, a slanted glass guard and
			# wheels of cheese on the wall shelf.
			_wall_back(p, CHILL, CHILL_D, Color("f3ead2"))
			p.append(K.box(v(1.9, 0.66, 0.9), v(0, 0.33, 0.02), SAGE))
			p.append(K.box(v(1.96, 0.06, 0.97), v(0, 0.69, 0.02), Color("efefe9")))
			p.append(K.box(v(1.9, 0.08, 0.92), v(0, 0.04, 0.02), SAGE_D))
			p.append(K.box(v(1.9, 0.3, 0.03), v(0, 0.86, 0.47), ICE, v(-16, 0, 0)))
			for i in 4:
				p.append(K.cyl(0.17, 0.17, 0.12, v(-0.66 + i * 0.44, 2.12, -0.33), Color("f2c94c") if i % 2 == 0 else Color("e9b23a"), Vector3.ZERO, 12))
		"wall_eggs":
			# Egg shelves: a painted dresser with straw-lined trays and a row
			# of baskets on the wall shelf.
			_wall_back(p, SAGE, SAGE_D, Color("f3ead2"))
			p.append(K.box(v(1.9, 0.74, 0.9), v(0, 0.37, 0.02), SAGE))
			p.append(K.box(v(1.96, 0.06, 0.97), v(0, 0.77, 0.02), Models.WOOD_L))
			p.append(K.box(v(1.8, 0.03, 0.8), v(0, 0.805, 0.02), Models.STRAW))
			for i in 2:
				p.append(K.box(v(0.8, 0.5, 0.03), v(-0.46 + i * 0.92, 0.38, 0.485), SAGE_D))
				p.append(K.sph(0.04, v(-0.46 + i * 0.92, 0.5, 0.51), Models.GOLD))
			for i in 3:
				var bx := -0.6 + i * 0.6
				p.append(K.cyl(0.17, 0.13, 0.16, v(bx, 2.14, -0.33), Models.STRAW, Vector3.ZERO, 10))
				p.append(K.sph(0.07, v(bx - 0.05, 2.24, -0.33), Models.WHITE))
				p.append(K.sph(0.07, v(bx + 0.06, 2.24, -0.3), Color("f0d9b5")))
	return p


## The tall part every wall unit shares: a back panel against the wall, two
## side panels, a shelf high up for the dressing and a pelmet over it.
static func _wall_back(p: Array, frame: Color, frame_d: Color, back: Color) -> void:
	var K := MeshKit
	p.append(K.box(v(1.9, 2.4, 0.07), v(0, 1.2, -0.44), back))
	for x: float in [-0.95, 0.95]:
		p.append(K.box(v(0.07, 2.4, 0.34), v(x, 1.2, -0.3), frame))
	p.append(K.box(v(1.9, 0.05, 0.3), v(0, 2.02, -0.3), frame_d))
	p.append(K.box(v(1.98, 0.1, 0.4), v(0, 2.44, -0.28), frame_d))
	p.append(K.box(v(1.9, 0.18, 0.04), v(0, 2.34, -0.1), frame))
