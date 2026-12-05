class_name Models
extends RefCounted
## The model library: every prop in the game as a list of primitive parts.
## All shapes are original and built from boxes, spheres, cylinders and capsules.

const WOOD := Color("c98a4b")
const WOOD_D := Color("a56a34")
const WOOD_L := Color("e0b070")
const GREEN := Color("4fae3c")
const GREEN_L := Color("7ccf4a")
const GREEN_D := Color("3c8f35")
const ORANGE := Color("f28c28")
const GOLD := Color("f2c94c")
const GOLD_D := Color("d9a62e")
const RED := Color("e23b32")
const PUMPKIN := Color("f5a623")
const PUMPKIN_D := Color("e08a12")
const CREAM := Color("f4ecd8")
const TAN := Color("d2a679")
const GREY := Color("9a9a9a")
const GREY_D := Color("707070")
const GREY_L := Color("c8c8c8")
const WHITE := Color("fbfbf5")
const DARK := Color("3a2616")
const SOIL := Color("9a5b2b")
const SOIL_B := Color("c07a3a")
const BRICK := Color("d98b5f")
const PINK := Color("e86a9a")
const BLUE := Color("4a90d9")
const CASH := Color("58b84f")
const CASH_L := Color("c8f0c0")
const STRAW := Color("e9c46a")

## Where the rotating part of a building sits (model id -> local position).
const SPINNER_POS := {
	"mill": Vector3(0, 0, 0),
	"kitchen": Vector3(-0.5, 1.45, 0),
}


static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func has(id: String) -> bool:
	return not parts(id).is_empty()


static func parts(id: String) -> Array:
	var K := MeshKit
	match id:
		# ------------------------------------------------------------ items
		"item_carrot":
			return [
				K.cyl(0.03, 0.11, 0.5, v(0, 0.11, 0), ORANGE, v(0, 0, 90), 8),
				K.sph(0.07, v(0.31, 0.11, 0), GREEN, v(1.7, 0.6, 0.6)),
				K.sph(0.06, v(0.3, 0.13, 0.07), GREEN_L, v(1.5, 0.6, 0.6), v(0, -25, 0)),
				K.sph(0.06, v(0.3, 0.13, -0.07), GREEN_L, v(1.5, 0.6, 0.6), v(0, 25, 0)),
			]
		"item_wheat":
			return [
				K.cyl(0.035, 0.035, 0.5, v(-0.03, 0.045, -0.07), GOLD_D, v(0, 0, 90), 6),
				K.cyl(0.035, 0.035, 0.5, v(-0.03, 0.045, 0.07), GOLD_D, v(0, 0, 90), 6),
				K.cyl(0.035, 0.035, 0.5, v(-0.03, 0.11, 0), GOLD_D, v(0, 0, 90), 6),
				K.sph(0.06, v(0.26, 0.05, -0.08), GOLD, v(2.0, 0.85, 0.85)),
				K.sph(0.06, v(0.26, 0.05, 0.08), GOLD, v(2.0, 0.85, 0.85)),
				K.sph(0.06, v(0.28, 0.12, 0), GOLD, v(2.0, 0.85, 0.85)),
				K.box(v(0.07, 0.17, 0.24), v(-0.08, 0.08, 0), WOOD_D),
			]
		"item_tomato":
			return [
				K.sph(0.17, v(0, 0.15, 0), RED, v(1, 0.88, 1)),
				K.cyl(0.08, 0.08, 0.03, v(0, 0.295, 0), GREEN, v(0, 0, 0), 5),
				K.cyl(0.015, 0.02, 0.07, v(0, 0.33, 0), GREEN_D, v(0, 0, 0), 5),
			]
		"item_pumpkin":
			return [
				K.sph(0.25, v(0, 0.19, 0), PUMPKIN, v(1, 0.76, 1)),
				K.sph(0.25, v(0, 0.19, 0), PUMPKIN_D, v(0.55, 0.79, 1.03)),
				K.sph(0.25, v(0, 0.19, 0), PUMPKIN_D, v(1.03, 0.79, 0.55)),
				K.cyl(0.03, 0.05, 0.1, v(0, 0.41, 0), GREEN_D, v(0, 0, 8), 6),
			]
		"item_strawberry":
			return [
				K.cyl(0.21, 0.16, 0.13, v(0, 0.065, 0), WOOD_L, v(0, 0, 0), 8),
				K.sph(0.085, v(0.08, 0.17, 0.07), RED),
				K.sph(0.085, v(-0.08, 0.17, 0.06), RED),
				K.sph(0.085, v(0.0, 0.17, -0.09), RED),
				K.sph(0.08, v(0.0, 0.24, 0.01), RED),
				K.cyl(0.04, 0.04, 0.02, v(0, 0.32, 0.01), GREEN, v(0, 0, 0), 5),
			]
		"item_flour":
			return [
				K.box(v(0.42, 0.19, 0.3), v(0, 0.095, 0), CREAM),
				K.box(v(0.16, 0.2, 0.31), v(0.02, 0.1, 0), TAN),
				K.sph(0.06, v(-0.23, 0.12, 0), CREAM, v(1, 1.2, 1.6)),
			]
		"item_sauce":
			return [
				K.cyl(0.12, 0.12, 0.2, v(0, 0.1, 0), Color("c8281e"), v(0, 0, 0), 10),
				K.cyl(0.125, 0.125, 0.09, v(0, 0.1, 0), CREAM, v(0, 0, 0), 10),
				K.cyl(0.1, 0.1, 0.06, v(0, 0.23, 0), GREY_L, v(0, 0, 0), 10),
			]
		"item_bread":
			return [
				K.cap(0.12, 0.46, v(0, 0.12, 0), Color("c98544"), v(0, 0, 90)),
				K.box(v(0.03, 0.03, 0.15), v(-0.1, 0.235, 0), Color("f0cf98"), v(0, 20, 0)),
				K.box(v(0.03, 0.03, 0.15), v(0.0, 0.235, 0), Color("f0cf98"), v(0, 20, 0)),
				K.box(v(0.03, 0.03, 0.15), v(0.1, 0.235, 0), Color("f0cf98"), v(0, 20, 0)),
			]
		"item_pie":
			return [
				K.cyl(0.24, 0.19, 0.1, v(0, 0.05, 0), Color("e2b475"), v(0, 0, 0), 12),
				K.cyl(0.19, 0.19, 0.03, v(0, 0.105, 0), PUMPKIN_D, v(0, 0, 0), 12),
				K.sph(0.04, v(0, 0.13, 0), CREAM, v(1, 0.7, 1)),
			]
		"item_jam":
			return [
				K.cyl(0.11, 0.11, 0.17, v(0, 0.085, 0), Color("c2255c"), v(0, 0, 0), 10),
				K.cyl(0.13, 0.13, 0.05, v(0, 0.195, 0), WHITE, v(0, 0, 0), 10),
				K.cyl(0.09, 0.09, 0.02, v(0, 0.23, 0), RED, v(0, 0, 0), 10),
			]
		"item_cash":
			return [
				K.box(v(0.36, 0.1, 0.2), v(0, 0.05, 0), CASH),
				K.box(v(0.09, 0.11, 0.21), v(0, 0.05, 0), CASH_L),
			]
		# ------------------------------------------------------------ crops
		"crop_sprout":
			return [
				K.cyl(0.015, 0.02, 0.12, v(0, 0.06, 0), GREEN, v(0, 0, 0), 5),
				K.sph(0.07, v(0.07, 0.14, 0), GREEN_L, v(1.3, 0.4, 0.8), v(0, 0, 25)),
				K.sph(0.07, v(-0.07, 0.14, 0), GREEN_L, v(1.3, 0.4, 0.8), v(0, 0, -25)),
			]
		"crop_carrot":
			return [
				K.cyl(0.11, 0.08, 0.18, v(0, 0.08, 0), ORANGE, v(0, 0, 0), 8),
				K.sph(0.09, v(0, 0.42, 0), GREEN, v(0.75, 2.6, 0.75)),
				K.sph(0.08, v(0.13, 0.35, 0.03), GREEN_L, v(0.7, 2.2, 0.7), v(0, 0, -28)),
				K.sph(0.08, v(-0.13, 0.35, -0.03), GREEN_L, v(0.7, 2.2, 0.7), v(0, 0, 28)),
				K.sph(0.07, v(0.02, 0.33, 0.13), GREEN, v(0.7, 2.0, 0.7), v(28, 0, 0)),
			]
		"crop_wheat":
			return [
				K.cyl(0.02, 0.025, 0.6, v(0, 0.3, 0), GOLD_D, v(0, 0, 0), 5),
				K.cyl(0.02, 0.025, 0.55, v(0.13, 0.27, 0.04), GOLD_D, v(0, 0, -12), 5),
				K.cyl(0.02, 0.025, 0.55, v(-0.13, 0.27, -0.04), GOLD_D, v(0, 0, 12), 5),
				K.sph(0.075, v(0, 0.72, 0), GOLD, v(0.85, 2.3, 0.85)),
				K.sph(0.07, v(0.2, 0.64, 0.05), GOLD, v(0.85, 2.2, 0.85), v(0, 0, -14)),
				K.sph(0.07, v(-0.2, 0.64, -0.05), GOLD, v(0.85, 2.2, 0.85), v(0, 0, 14)),
				K.sph(0.06, v(0.1, 0.2, 0.1), GOLD_D, v(0.5, 2.0, 0.5), v(20, 0, -30)),
			]
		"crop_tomato":
			return [
				K.cyl(0.025, 0.03, 1.0, v(0, 0.5, 0), WOOD_D, v(0, 0, 0), 5),
				K.sph(0.26, v(0, 0.4, 0), GREEN, v(1, 1.15, 1)),
				K.sph(0.16, v(0.04, 0.72, 0.02), GREEN_D),
				K.sph(0.1, v(0.2, 0.5, 0.14), RED),
				K.sph(0.1, v(-0.05, 0.34, 0.26), RED),
				K.sph(0.09, v(0.24, 0.3, -0.08), RED),
				K.sph(0.085, v(0.1, 0.78, 0.13), RED),
			]
		"crop_pumpkin":
			return [
				K.sph(0.33, v(0, 0.25, 0), PUMPKIN, v(1, 0.76, 1)),
				K.sph(0.33, v(0, 0.25, 0), PUMPKIN_D, v(0.55, 0.79, 1.03)),
				K.sph(0.33, v(0, 0.25, 0), PUMPKIN_D, v(1.03, 0.79, 0.55)),
				K.cyl(0.035, 0.06, 0.13, v(0, 0.54, 0), GREEN_D, v(0, 0, 10), 6),
				K.sph(0.15, v(0.32, 0.04, 0.22), GREEN, v(1, 0.2, 0.8)),
			]
		"crop_strawberry":
			return [
				K.sph(0.3, v(0, 0.2, 0), GREEN, v(1, 0.72, 1)),
				K.sph(0.17, v(-0.08, 0.36, -0.06), GREEN_D, v(1, 0.8, 1)),
				K.sph(0.075, v(0.24, 0.2, 0.12), RED, v(0.9, 1.15, 0.9)),
				K.sph(0.075, v(0.05, 0.16, 0.29), RED, v(0.9, 1.15, 0.9)),
				K.sph(0.07, v(0.12, 0.38, 0.12), RED, v(0.9, 1.15, 0.9)),
				K.sph(0.07, v(-0.2, 0.2, 0.22), RED, v(0.9, 1.15, 0.9)),
				K.sph(0.07, v(0.27, 0.22, -0.12), RED, v(0.9, 1.15, 0.9)),
			]
		# ------------------------------------------------------------ buildings
		"mill":
			return [
				K.cyl(1.5, 1.6, 0.25, v(0, 0.125, 0), GREY_D, v(0, 0, 0), 16),
				K.cyl(1.25, 1.3, 0.45, v(0, 0.47, 0), GREY, v(0, 0, 0), 16),
				K.box(v(0.1, 1.5, 0.1), v(0.5, 1.45, 0.5), WOOD_D),
				K.box(v(0.1, 1.5, 0.1), v(-0.5, 1.45, 0.5), WOOD_D),
				K.box(v(0.1, 1.5, 0.1), v(0.5, 1.45, -0.5), WOOD_D),
				K.box(v(0.1, 1.5, 0.1), v(-0.5, 1.45, -0.5), WOOD_D),
				K.cyl(0.85, 0.3, 0.8, v(0, 2.1, 0), WOOD, v(0, 45, 0), 4),
				K.box(v(1.0, 0.1, 0.55), v(1.75, 0.38, 0), WOOD, v(0, 0, -18)),
				K.box(v(1.0, 0.2, 0.07), v(1.75, 0.46, 0.28), WOOD_D, v(0, 0, -18)),
				K.box(v(1.0, 0.2, 0.07), v(1.75, 0.46, -0.28), WOOD_D, v(0, 0, -18)),
			]
		"mill_spinner":
			return [
				K.cyl(1.05, 1.05, 0.32, v(0, 0.86, 0), GREY_L, v(0, 0, 0), 16),
				K.cyl(0.2, 0.2, 0.2, v(0, 1.1, 0), WOOD_D, v(0, 0, 0), 8),
				K.box(v(2.5, 0.1, 0.12), v(0, 1.1, 0), WOOD),
				K.box(v(0.3, 0.05, 0.12), v(0.6, 1.03, 0.4), GREY),
				K.box(v(0.12, 0.05, 0.3), v(-0.5, 1.03, -0.5), GREY),
			]
		"kitchen":
			return [
				K.box(v(2.6, 0.9, 1.8), v(0, 0.45, 0), WOOD),
				K.box(v(2.8, 0.12, 2.0), v(0, 0.96, 0), WOOD_L),
				K.cyl(0.62, 0.5, 0.7, v(-0.5, 1.37, 0), GREY_D, v(0, 0, 0), 12),
				K.cyl(0.55, 0.55, 0.04, v(-0.5, 1.72, 0), Color("c8281e"), v(0, 0, 0), 12),
				K.cyl(0.13, 0.13, 0.22, v(0.75, 1.13, 0.45), Color("c8281e"), v(0, 0, 0), 8),
				K.cyl(0.11, 0.11, 0.06, v(0.75, 1.27, 0.45), GREY_L, v(0, 0, 0), 8),
				K.cyl(0.13, 0.13, 0.22, v(1.05, 1.13, 0.1), Color("c8281e"), v(0, 0, 0), 8),
				K.cyl(0.11, 0.11, 0.06, v(1.05, 1.27, 0.1), GREY_L, v(0, 0, 0), 8),
				K.box(v(0.12, 1.7, 0.12), v(1.25, 1.85, -0.85), WOOD_D),
				K.box(v(0.12, 1.7, 0.12), v(-1.25, 1.85, -0.85), WOOD_D),
				K.box(v(3.0, 0.12, 1.0), v(0, 2.72, -0.6), Color("e0564a"), v(18, 0, 0)),
			]
		"kitchen_spinner":
			return [
				K.box(v(0.08, 1.0, 0.08), v(0.25, 0.5, 0), WOOD_L, v(0, 0, -16)),
			]
		"bakery":
			return [
				K.box(v(2.4, 1.5, 2.0), v(0, 0.75, 0), BRICK),
				K.dome(1.2, v(0, 1.5, 0), Color("e6a878"), v(1, 0.8, 0.83)),
				K.box(v(0.95, 0.75, 0.1), v(0, 0.78, 1.0), DARK),
				K.box(v(0.7, 0.5, 0.12), v(0, 0.7, 1.0), Color("ff9a3c")),
				K.box(v(0.4, 1.3, 0.4), v(-0.75, 2.3, -0.5), GREY_D),
				K.box(v(0.5, 0.12, 0.5), v(-0.75, 2.95, -0.5), GREY),
				K.box(v(1.5, 0.08, 0.5), v(0, 0.36, 1.25), WOOD_L),
				K.box(v(0.1, 0.9, 2.0), v(1.2, 0.5, 0), Color("c57a50")),
			]
		"jam":
			return [
				K.box(v(2.4, 1.5, 2.0), v(0, 0.75, 0), CREAM),
				K.cyl(0.2, 2.05, 1.1, v(0, 2.05, 0), PINK, v(0, 45, 0), 4),
				K.box(v(0.6, 1.0, 0.1), v(0.4, 0.5, 1.0), WOOD_D),
				K.box(v(0.55, 0.5, 0.1), v(-0.55, 0.95, 1.0), Color("9fd8f0")),
				K.box(v(0.1, 0.5, 0.55), v(1.2, 0.95, 0.2), Color("9fd8f0")),
				K.box(v(0.3, 0.8, 0.3), v(-0.7, 2.3, -0.3), GREY_D),
				K.cyl(0.4, 0.32, 0.45, v(1.65, 0.23, 0.75), GREY_D, v(0, 0, 0), 10),
				K.cyl(0.35, 0.35, 0.04, v(1.65, 0.45, 0.75), Color("c2255c"), v(0, 0, 0), 10),
			]
		"helper_hut":
			return [
				K.box(v(2.2, 1.4, 2.0), v(0, 0.7, 0), WOOD_L),
				K.cyl(0.15, 1.95, 1.0, v(0, 1.9, 0), BLUE, v(0, 45, 0), 4),
				K.box(v(0.6, 1.0, 0.1), v(0, 0.5, 1.0), WOOD_D),
				K.box(v(0.1, 0.45, 0.5), v(1.1, 0.9, 0), Color("9fd8f0")),
				K.box(v(0.9, 0.3, 0.08), v(0, 1.22, 1.03), WHITE),
			]
		"shelf":
			return [
				K.box(v(0.1, 0.5, 0.1), v(0.8, 0.25, 0.35), WOOD_D),
				K.box(v(0.1, 0.5, 0.1), v(-0.8, 0.25, 0.35), WOOD_D),
				K.box(v(0.1, 0.5, 0.1), v(0.8, 0.25, -0.35), WOOD_D),
				K.box(v(0.1, 0.5, 0.1), v(-0.8, 0.25, -0.35), WOOD_D),
				K.box(v(1.9, 0.1, 0.95), v(0, 0.55, 0), WOOD),
				K.box(v(1.9, 0.18, 0.08), v(0, 0.68, -0.44), WOOD_D),
				K.box(v(0.08, 0.14, 0.95), v(0.91, 0.66, 0), WOOD_D),
				K.box(v(0.08, 0.14, 0.95), v(-0.91, 0.66, 0), WOOD_D),
			]
		"checkout":
			var out := [
				K.box(v(1.8, 0.85, 0.8), v(0, 0.425, 0), WOOD),
				K.box(v(1.95, 0.1, 0.95), v(0, 0.9, 0), WOOD_L),
				K.box(v(0.5, 0.3, 0.42), v(-0.5, 1.1, 0), GREY_D),
				K.box(v(0.42, 0.26, 0.06), v(-0.5, 1.36, -0.12), GREY_L, v(-20, 0, 0)),
				K.box(v(0.3, 0.05, 0.2), v(-0.5, 1.26, 0.1), CASH),
			]
			for i in 6:
				out.append(K.box(v(0.3, 0.4, 0.06), v(-0.75 + i * 0.3, 0.62, 0.42), RED if i % 2 == 0 else WHITE))
			return out
		"field_crate":
			return [
				K.box(v(0.9, 0.08, 0.9), v(0, 0.04, 0), WOOD_D),
				K.box(v(0.9, 0.42, 0.07), v(0, 0.27, 0.42), WOOD),
				K.box(v(0.9, 0.42, 0.07), v(0, 0.27, -0.42), WOOD),
				K.box(v(0.07, 0.42, 0.9), v(0.42, 0.27, 0), WOOD),
				K.box(v(0.07, 0.42, 0.9), v(-0.42, 0.27, 0), WOOD),
				K.box(v(0.1, 0.5, 0.1), v(0.42, 0.29, 0.42), WOOD_D),
				K.box(v(0.1, 0.5, 0.1), v(-0.42, 0.29, 0.42), WOOD_D),
				K.box(v(0.1, 0.5, 0.1), v(0.42, 0.29, -0.42), WOOD_D),
				K.box(v(0.1, 0.5, 0.1), v(-0.42, 0.29, -0.42), WOOD_D),
			]
		"tray":
			return [
				K.box(v(1.3, 0.08, 1.3), v(0, 0.04, 0), WOOD_L),
				K.box(v(1.3, 0.14, 0.07), v(0, 0.1, 0.62), WOOD_D),
				K.box(v(1.3, 0.14, 0.07), v(0, 0.1, -0.62), WOOD_D),
				K.box(v(0.07, 0.14, 1.3), v(0.62, 0.1, 0), WOOD_D),
				K.box(v(0.07, 0.14, 1.3), v(-0.62, 0.1, 0), WOOD_D),
			]
		"output_pad":
			return [
				K.box(v(1.9, 0.04, 1.5), v(0, 0.02, 0), GREY),
				K.box(v(1.7, 0.06, 1.3), v(0, 0.03, 0), GREY_L),
			]
		"cash_pad":
			return [
				K.box(v(2.4, 0.04, 2.0), v(0, 0.02, 0), Color("d99a52")),
				K.box(v(2.2, 0.06, 1.8), v(0, 0.03, 0), Color("efc188")),
			]
		"gate_posts":
			return [
				K.box(v(0.24, 1.3, 0.24), v(1.62, 0.65, 0), WOOD_D),
				K.box(v(0.24, 1.3, 0.24), v(-1.62, 0.65, 0), WOOD_D),
			]
		"gate_leaf":
			return [
				K.box(v(3.0, 0.14, 0.1), v(1.5, 0.92, 0), WOOD),
				K.box(v(3.0, 0.14, 0.1), v(1.5, 0.42, 0), WOOD),
				K.box(v(3.1, 0.12, 0.08), v(1.5, 0.67, 0), WOOD_L, v(0, 0, 9.5)),
				K.box(v(0.12, 0.7, 0.11), v(0.1, 0.67, 0), WOOD),
				K.box(v(0.12, 0.7, 0.11), v(2.9, 0.67, 0), WOOD),
			]
		"pad_button":
			return [
				K.cyl(0.62, 0.66, 0.12, v(0, 0.06, 0), WHITE, v(0, 0, 0), 16),
				K.cyl(0.5, 0.53, 0.1, v(0, 0.16, 0), Color("f7a77b"), v(0, 0, 0), 16),
				K.box(v(0.3, 0.06, 0.24), v(0, 0.23, 0.07), WHITE),
				K.box(v(0.055, 0.06, 0.16), v(0.09, 0.23, -0.1), WHITE),
				K.box(v(0.055, 0.06, 0.16), v(-0.09, 0.23, -0.1), WHITE),
				K.box(v(0.235, 0.06, 0.055), v(0, 0.23, -0.19), WHITE),
			]
		"build_site":
			return [
				K.sph(0.9, v(0, 0.0, 0), SOIL_B, v(1.35, 0.2, 1.0)),
				K.sph(0.5, v(0.3, 0.07, 0.05), SOIL, v(1.2, 0.2, 1.0)),
				K.box(v(0.08, 0.5, 0.08), v(-0.9, 0.25, -0.5), WOOD_D),
				K.box(v(0.08, 0.5, 0.08), v(-0.3, 0.25, -0.75), WOOD_D),
				K.box(v(0.75, 0.08, 0.06), v(-0.6, 0.38, -0.625), WOOD, v(0, 22, 0)),
			]
		# ------------------------------------------------------------ decor
		"bush":
			return [
				K.sph(0.5, v(0, 0.33, 0), GREEN_D, v(1, 0.8, 1)),
				K.sph(0.38, v(0.42, 0.26, 0.12), GREEN, v(1, 0.8, 1)),
				K.sph(0.33, v(-0.36, 0.24, 0.16), GREEN, v(1, 0.8, 1)),
			]
		"tree":
			return [
				K.cyl(0.14, 0.2, 1.0, v(0, 0.5, 0), WOOD_D, v(0, 0, 0), 6),
				K.sph(0.75, v(0, 1.5, 0), GREEN_D),
				K.sph(0.55, v(0.25, 2.15, 0.1), GREEN),
			]
		"pine":
			return [
				K.cyl(0.13, 0.17, 0.7, v(0, 0.35, 0), WOOD_D, v(0, 0, 0), 6),
				K.cyl(0.0, 0.8, 1.1, v(0, 1.15, 0), GREEN_D, v(0, 0, 0), 8),
				K.cyl(0.0, 0.6, 0.95, v(0, 1.8, 0), GREEN, v(0, 0, 0), 8),
			]
		"flowers":
			return [
				K.cyl(0.02, 0.02, 0.25, v(0, 0.125, 0), GREEN, v(0, 0, 0), 4),
				K.sph(0.08, v(0, 0.28, 0), Color("ff8fb1")),
				K.cyl(0.02, 0.02, 0.2, v(0.22, 0.1, 0.1), GREEN, v(0, 0, 0), 4),
				K.sph(0.07, v(0.22, 0.23, 0.1), WHITE),
				K.cyl(0.02, 0.02, 0.22, v(-0.15, 0.11, 0.18), GREEN, v(0, 0, 0), 4),
				K.sph(0.075, v(-0.15, 0.25, 0.18), GOLD),
			]
		"crate":
			return [
				K.box(v(0.8, 0.8, 0.8), v(0, 0.4, 0), WOOD),
				K.box(v(0.87, 0.1, 0.87), v(0, 0.75, 0), WOOD_D),
				K.box(v(0.87, 0.1, 0.87), v(0, 0.05, 0), WOOD_D),
				K.box(v(0.1, 0.9, 0.84), v(0.37, 0.4, 0), WOOD_L, v(48, 0, 0)),
			]
		"sign":
			return [
				K.box(v(0.1, 0.9, 0.1), v(0, 0.45, 0), WOOD_D),
				K.box(v(1.0, 0.66, 0.08), v(0, 1.1, 0), WOOD_L),
				K.box(v(0.86, 0.52, 0.1), v(0, 1.1, 0), Color("2f3a36")),
			]
		"hat":
			return [
				K.cyl(0.43, 0.45, 0.04, v(0, 1.6, 0), STRAW, v(0, 0, 0), 12),
				K.cyl(0.2, 0.25, 0.17, v(0, 1.69, 0), STRAW, v(0, 0, 0), 12),
				K.cyl(0.255, 0.255, 0.05, v(0, 1.64, 0), RED, v(0, 0, 0), 12),
			]
		# ------------------------------------------------------------ upgrade icons
		"up_basket":
			return [
				K.cyl(0.3, 0.22, 0.3, v(0, 0.15, 0), WOOD_L, v(0, 0, 0), 10),
				K.cyl(0.32, 0.32, 0.05, v(0, 0.3, 0), WOOD_D, v(0, 0, 0), 10),
				K.box(v(0.05, 0.3, 0.05), v(0.27, 0.45, 0), WOOD_D),
				K.box(v(0.05, 0.3, 0.05), v(-0.27, 0.45, 0), WOOD_D),
				K.box(v(0.59, 0.05, 0.05), v(0, 0.6, 0), WOOD_D),
			]
		"up_shoes":
			return [
				K.box(v(0.6, 0.07, 0.24), v(0, 0.035, 0), WHITE),
				K.box(v(0.6, 0.16, 0.24), v(0, 0.15, 0), RED),
				K.box(v(0.26, 0.2, 0.24), v(-0.17, 0.33, 0), RED),
				K.box(v(0.08, 0.17, 0.25), v(0.05, 0.15, 0), WHITE),
			]
		"up_hands":
			return [
				K.box(v(0.18, 0.42, 0.1), v(0.07, 0.5, 0), GOLD, v(0, 0, -28)),
				K.box(v(0.18, 0.42, 0.1), v(-0.07, 0.2, 0), GOLD, v(0, 0, -28)),
				K.box(v(0.34, 0.1, 0.1), v(0, 0.35, 0), GOLD),
			]
		"up_boots":
			return [
				K.box(v(0.5, 0.14, 0.24), v(0.05, 0.07, 0), WOOD_D),
				K.box(v(0.26, 0.45, 0.24), v(-0.07, 0.35, 0), Color("8a5a2b")),
				K.box(v(0.28, 0.08, 0.26), v(-0.07, 0.56, 0), WOOD_L),
			]
		"up_bags":
			return [
				K.sph(0.3, v(0, 0.27, 0), TAN, v(1, 0.9, 0.8)),
				K.cyl(0.14, 0.1, 0.14, v(0, 0.6, 0), TAN, v(0, 0, 0), 8),
				K.cyl(0.12, 0.12, 0.04, v(0, 0.53, 0), RED, v(0, 0, 0), 8),
			]
		"up_coffee":
			return [
				K.cyl(0.22, 0.17, 0.34, v(0, 0.17, 0), WHITE, v(0, 0, 0), 10),
				K.cyl(0.19, 0.19, 0.02, v(0, 0.345, 0), Color("6b4226"), v(0, 0, 0), 10),
				K.box(v(0.14, 0.18, 0.06), v(0.27, 0.18, 0), WHITE),
			]
		"up_fertiliser":
			return [
				K.box(v(0.42, 0.56, 0.22), v(0, 0.28, 0), GREEN),
				K.box(v(0.28, 0.24, 0.23), v(0, 0.3, 0), WHITE),
				K.box(v(0.3, 0.06, 0.1), v(0, 0.59, 0), GREEN_D),
			]
		"up_sign":
			return [
				K.box(v(0.07, 0.5, 0.07), v(0, 0.25, 0), WOOD_D),
				K.box(v(0.74, 0.4, 0.07), v(0, 0.64, 0), WOOD_D),
				K.box(v(0.64, 0.3, 0.09), v(0, 0.64, 0), GOLD),
			]
		"up_labels":
			return [
				K.box(v(0.56, 0.34, 0.06), v(0, 0.32, 0), GOLD, v(0, 0, 20)),
				K.box(v(0.3, 0.08, 0.07), v(0.05, 0.33, 0), CASH, v(0, 0, 20)),
				K.sph(0.05, v(-0.19, 0.27, 0), WHITE),
			]
		"up_night":
			return [
				K.sph(0.3, v(0, 0.35, 0), Color("f7e27a")),
				K.sph(0.07, v(0.12, 0.45, 0.24), Color("e3c95a")),
				K.sph(0.05, v(-0.05, 0.28, 0.28), Color("e3c95a")),
				K.box(v(0.1, 0.1, 0.03), v(0.42, 0.64, 0), WHITE, v(0, 0, 45)),
				K.box(v(0.07, 0.07, 0.03), v(-0.4, 0.6, 0), WHITE, v(0, 0, 45)),
			]
	return ModelsV2.parts(id)
