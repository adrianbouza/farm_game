class_name CharacterProps
extends RefCounted
## Tools and props carried by helpers (ids start with "prop_"). They are
## ordinary Models entries, so each has an asset scene and an icon.

const WOOD := Color("c98a4b")
const WOOD_D := Color("a56a34")
const STEEL := Color("c8c8c8")
const STEEL_D := Color("8a8f98")
const INK := Color("3a2616")

const IDS := ["prop_sickle", "prop_bag", "prop_pencil", "prop_bucket", "prop_axe", "prop_pickaxe", "prop_hammer", "prop_dolly", "prop_crate", "prop_hoe"]


static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


## Hand-held props point up (+Y) from the grip at the origin.
static func parts(id: String) -> Array:
	var K := MeshKit
	match id:
		"prop_sickle":
			var p: Array = [K.cyl(0.03, 0.035, 0.22, v(0, 0.02, 0), WOOD_D, v(0, 0, 0), 8)]
			for i in 6:
				var a := deg_to_rad(-20.0 + i * 36.0)
				p.append(K.box(v(0.035, 0.13, 0.02), v(sin(a) * 0.17 - 0.17, 0.2 + (1.0 - cos(a)) * 0.17, 0), STEEL, v(0, 0, -rad_to_deg(a))))
			return p
		"prop_bag":
			return [K.box(v(0.3, 0.26, 0.12), v(0, -0.02, 0), Color("b5803f")), K.box(v(0.31, 0.12, 0.13), v(0, 0.06, 0.005), Color("8a5a2b")),
				K.box(v(0.05, 0.05, 0.02), v(0, 0.01, 0.075), Color("f2c94c")), K.box(v(0.04, 0.62, 0.03), v(0.03, 0.34, 0.02), Color("8a5a2b"), v(0, 0, 38))]
		"prop_pencil":
			return [K.cyl(0.018, 0.018, 0.2, v(0, 0, 0), Color("f2c94c"), v(90, 0, 0), 6), K.cyl(0.0, 0.018, 0.05, v(0, 0, 0.125), Color("e8c9a0"), v(90, 0, 0), 6),
				K.cyl(0.019, 0.019, 0.03, v(0, 0, -0.11), Color("e86a9a"), v(90, 0, 0), 6)]
		"prop_bucket":
			return [K.cyl(0.15, 0.11, 0.22, v(0, -0.2, 0), STEEL, v(0, 0, 0), 10), K.cyl(0.155, 0.155, 0.03, v(0, -0.09, 0), STEEL_D, v(0, 0, 0), 10),
				K.cyl(0.13, 0.13, 0.02, v(0, -0.1, 0), Color("59b7e8"), v(0, 0, 0), 10), K.box(v(0.02, 0.1, 0.02), v(0.14, -0.05, 0), STEEL_D, v(0, 0, 30)),
				K.box(v(0.02, 0.1, 0.02), v(-0.14, -0.05, 0), STEEL_D, v(0, 0, -30)), K.box(v(0.2, 0.02, 0.02), v(0, 0, 0), STEEL_D)]
		"prop_axe":
			return [K.cyl(0.028, 0.034, 0.7, v(0, 0.25, 0), WOOD, v(0, 0, 0), 8), K.box(v(0.2, 0.17, 0.045), v(0.1, 0.53, 0), STEEL),
				K.box(v(0.06, 0.2, 0.05), v(0.2, 0.53, 0), Color("f1f1f1")), K.box(v(0.09, 0.12, 0.06), v(0, 0.53, 0), Color("e23b32"))]
		"prop_hoe":
			# Play-test 21: the farmer's hoe: a long handle, the blade square
			# to it (it points down when the tool is held out of the fist).
			return [K.cyl(0.026, 0.032, 0.86, v(0, 0.3, 0), WOOD, v(0, 0, 0), 8), K.box(v(0.07, 0.07, 0.09), v(0, 0.72, 0.02), STEEL_D),
				K.box(v(0.2, 0.035, 0.2), v(0, 0.72, 0.13), STEEL), K.box(v(0.2, 0.036, 0.04), v(0, 0.72, 0.225), Color("f1f1f1"))]
		"prop_pickaxe":
			var p: Array = [K.cyl(0.028, 0.034, 0.72, v(0, 0.26, 0), WOOD, v(0, 0, 0), 8), K.box(v(0.1, 0.09, 0.07), v(0, 0.6, 0), STEEL_D)]
			for s: float in [-1.0, 1.0]:
				p.append(K.box(v(0.22, 0.06, 0.05), v(0.14 * s, 0.59, 0), STEEL, v(0, 0, -14 * s)))
				p.append(K.box(v(0.14, 0.045, 0.04), v(0.3 * s, 0.53, 0), STEEL, v(0, 0, -32 * s)))
			return p
		"prop_hammer":
			return [K.cyl(0.026, 0.03, 0.42, v(0, 0.14, 0), WOOD, v(0, 0, 0), 8), K.box(v(0.24, 0.1, 0.1), v(0, 0.36, 0), STEEL_D),
				K.box(v(0.05, 0.11, 0.11), v(0.13, 0.36, 0), STEEL), K.box(v(0.05, 0.11, 0.11), v(-0.13, 0.36, 0), STEEL)]
		"prop_dolly":
			# Stands on the ground behind the helper: toe plate, frame, two wheels.
			return [K.box(v(0.62, 0.04, 0.5), v(0, 0.12, 0), Color("e5533d")), K.box(v(0.05, 1.1, 0.05), v(0.27, 0.65, -0.24), Color("e5533d"), v(-8, 0, 0)),
				K.box(v(0.05, 1.1, 0.05), v(-0.27, 0.65, -0.24), Color("e5533d"), v(-8, 0, 0)), K.box(v(0.6, 0.05, 0.05), v(0, 1.18, -0.31), INK),
				K.box(v(0.58, 0.04, 0.04), v(0, 0.7, -0.25), Color("e5533d")), K.cyl(0.13, 0.13, 0.07, v(0.34, 0.13, -0.2), INK, v(0, 0, 90), 10),
				K.cyl(0.13, 0.13, 0.07, v(-0.34, 0.13, -0.2), INK, v(0, 0, 90), 10)]
		"prop_crate":
			var p: Array = [K.box(v(0.56, 0.06, 0.56), v(0, 0.03, 0), WOOD_D)]
			for s: float in [-1.0, 1.0]:
				p.append(K.box(v(0.56, 0.2, 0.05), v(0, 0.14, 0.255 * s), WOOD))
				p.append(K.box(v(0.05, 0.2, 0.56), v(0.255 * s, 0.14, 0), WOOD))
			return p
	return []
