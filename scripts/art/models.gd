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
	"range": Vector3(-0.45, 1.3, -0.1),
	"water_mill": Vector3(0, 1.45, 2.75),
}
## The axis a spinner turns about (default: straight up) and whether it turns
## all the time (the water wheel) or only while the workshop works.
const SPINNER_AXIS := {"water_mill": Vector3(0, 0, 1)}
const SPINNER_ALWAYS := {"water_mill": 0.9}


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
			# Play-test 3: a tall vine tied to a cane, leaves up the stem and
			# round red tomatoes hanging in small trusses. Narrow and tall, so it
			# never reads like the low, wide strawberry rosette.
			var tp: Array = [
				K.cyl(0.022, 0.028, 1.12, v(0, 0.56, 0), WOOD_D, v(0, 0, 0), 6),
				K.cyl(0.03, 0.03, 0.025, v(0, 0.98, 0), STRAW, v(0, 0, 0), 6),
				K.cyl(0.03, 0.03, 0.025, v(0, 0.6, 0), STRAW, v(0, 0, 0), 6),
			]
			# The stem winds up beside the cane.
			for seg: Array in [[0.0, 0.2, 0.05, 6], [0.2, 0.45, -0.04, -6], [0.45, 0.72, 0.05, 6], [0.72, 0.96, -0.03, -5]]:
				tp.append(K.cyl(0.02, 0.026, seg[1] - seg[0] + 0.04, v(seg[2], (seg[0] + seg[1]) * 0.5, 0.05), GREEN_D, v(0, 0, seg[3]), 5))
			# Leaves in pairs going up, alternating sides, smaller near the top.
			for leaf: Array in [[0.18, 1.0, 0.2], [0.36, -1.0, 0.19], [0.55, 1.0, 0.17], [0.74, -1.0, 0.15], [0.92, 1.0, 0.12]]:
				var y: float = leaf[0]
				var s: float = leaf[1]
				var r: float = leaf[2]
				tp.append(K.sph_low(r * 0.62, v(s * r * 0.85, y, 0.02), GREEN, v(1.5, 0.42, 0.95), v(0, 25.0 * s, -18.0 * s)))
				tp.append(K.sph_low(r * 0.5, v(-s * r * 0.55, y + 0.05, -0.06), GREEN_L, v(1.4, 0.4, 0.9), v(0, -30.0 * s, 16.0 * s)))
				tp.append(K.sph_low(r * 0.42, v(s * 0.05, y + 0.03, r * 0.7), GREEN, v(0.9, 0.4, 1.4)))
			tp.append(K.sph(0.08, v(0.0, 1.06, 0.03), GREEN_L, v(1.2, 0.7, 1.2)))
			# Trusses of round tomatoes on the camera side, each with a green star on top.
			for fruit: Array in [[0.13, 0.28, 0.13, 0.085], [0.2, 0.36, 0.05, 0.075], [-0.12, 0.47, 0.14, 0.08], [-0.05, 0.4, 0.2, 0.07], [0.12, 0.66, 0.13, 0.072], [-0.1, 0.82, 0.1, 0.06]]:
				var fp := v(fruit[0], fruit[1], fruit[2])
				var fr: float = fruit[3]
				tp.append(K.sph_low(fr, fp, RED, v(1, 0.9, 1), v(0, 0, 0), 8))
				tp.append(K.cyl(fr * 0.55, fr * 0.55, 0.012, fp + v(0, fr * 0.88, 0), GREEN_D, v(0, 0, 0), 5))
			return tp
		"crop_pumpkin":
			return [
				K.sph(0.33, v(0, 0.25, 0), PUMPKIN, v(1, 0.76, 1)),
				K.sph(0.33, v(0, 0.25, 0), PUMPKIN_D, v(0.55, 0.79, 1.03)),
				K.sph(0.33, v(0, 0.25, 0), PUMPKIN_D, v(1.03, 0.79, 0.55)),
				K.cyl(0.035, 0.06, 0.13, v(0, 0.54, 0), GREEN_D, v(0, 0, 10), 6),
				K.sph(0.15, v(0.32, 0.04, 0.22), GREEN, v(1, 0.2, 0.8)),
			]
		"crop_strawberry":
			# Play-test 3: a low, wide rosette of three-part leaves, small
			# heart-shaped berries (pointed tip down, green cap) lying at its edge
			# and white flowers with yellow middles on top. Never taller than a hand.
			var sp: Array = [K.sph(0.13, v(0, 0.06, 0), GREEN_D, v(1.4, 0.45, 1.4))]
			for i in 6:
				var a := deg_to_rad(i * 60.0 + 15.0)
				var dir := v(cos(a), 0, sin(a))
				var yaw := -rad_to_deg(a)
				# A stalk and three round leaflets fanning out at its tip.
				sp.append(K.cyl(0.012, 0.014, 0.2, dir * 0.1 + v(0, 0.1, 0), GREEN_D, v(0, yaw, -55.0), 4))
				for k: float in [-1.0, 0.0, 1.0]:
					var la := a + k * 0.5
					var lp := dir * 0.2 + v(cos(la), 0, sin(la)) * 0.075 + v(0, 0.15 - absf(k) * 0.02, 0)
					sp.append(K.sph_low(0.075, lp, GREEN if (i + int(k)) % 2 == 0 else GREEN_L, v(1.25, 0.32, 1.0), v(0, -rad_to_deg(la), 0)))
			# Berries: a cone, wide at the cap, with a rounded top and a leafy green cap.
			# On the camera side, resting on the leaves so they show.
			for b: Array in [[0.27, 0.17, 0.17, 20.0], [0.08, 0.17, 0.31, -15.0], [0.31, 0.16, -0.06, 10.0], [-0.15, 0.16, 0.27, -25.0], [0.18, 0.2, 0.05, 5.0]]:
				var bp := v(b[0], b[1], b[2])
				var tilt: float = b[3]
				sp.append(K.cyl(0.066, 0.014, 0.13, bp, RED, v(tilt, 0, tilt * 0.5), 7))
				sp.append(K.sph_low(0.065, bp + v(0, 0.05, 0), RED, v(1, 0.55, 1), v(0, 0, 0), 8))
				sp.append(K.cyl(0.045, 0.058, 0.016, bp + v(0, 0.083, 0), GREEN_D, v(tilt, 0, tilt * 0.5), 6))
				sp.append(K.sph_low(0.009, bp + v(0.035, 0.01, 0.05), GOLD, v(1, 1, 1), v(0, 0, 0), 4))
				sp.append(K.sph_low(0.009, bp + v(-0.025, -0.025, 0.045), GOLD, v(1, 1, 1), v(0, 0, 0), 4))
			# Two white flowers with yellow middles.
			for f: Array in [[-0.05, 0.22, 0.06], [0.14, 0.2, -0.16]]:
				var fp := v(f[0], f[1], f[2])
				for p in 5:
					var pa := deg_to_rad(p * 72.0)
					sp.append(K.sph_low(0.032, fp + v(cos(pa), 0, sin(pa)) * 0.035, WHITE, v(1, 0.35, 1)))
				sp.append(K.sph_low(0.022, fp + v(0, 0.012, 0), GOLD, v(1, 0.6, 1)))
			return sp
		"crop_sprout_tomato":
			# Play-test 3: a seedling already tied to its cane.
			return [
				K.cyl(0.014, 0.018, 0.5, v(-0.06, 0.25, -0.02), WOOD_D, v(0, 0, 0), 5),
				K.cyl(0.013, 0.018, 0.2, v(0, 0.1, 0), GREEN, v(0, 0, 0), 5),
				K.sph(0.06, v(0.07, 0.18, 0.01), GREEN_L, v(1.5, 0.4, 0.8), v(0, 0, 25)),
				K.sph(0.06, v(-0.07, 0.15, 0.02), GREEN_L, v(1.5, 0.4, 0.8), v(0, 0, -25)),
				K.sph(0.045, v(0.02, 0.22, 0.05), GREEN, v(1.2, 0.5, 1.2)),
			]
		"crop_sprout_strawberry":
			# Play-test 3: a tiny flat rosette of round leaves, low on the soil.
			var ss: Array = []
			for i in 4:
				var a := deg_to_rad(i * 90.0 + 30.0)
				ss.append(K.sph_low(0.06, v(cos(a) * 0.08, 0.05, sin(a) * 0.08), GREEN_L if i % 2 == 0 else GREEN, v(1.2, 0.35, 1.0), v(0, -rad_to_deg(a), 0)))
			ss.append(K.sph(0.03, v(0, 0.07, 0), GREEN_D))
			return ss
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
		# Play-test 3: the posts stand where the fence ends (1.75 m out, the
		# fences leave their own post out there) and two half leaves swing a
		# right angle to one side, so an open gate never crosses a fence.
		"gate_posts":
			return [
				K.box(v(0.24, 1.3, 0.24), v(1.75, 0.65, 0), WOOD_D), K.box(v(0.3, 0.08, 0.3), v(1.75, 1.33, 0), WOOD),
				K.box(v(0.24, 1.3, 0.24), v(-1.75, 0.65, 0), WOOD_D), K.box(v(0.3, 0.08, 0.3), v(-1.75, 1.33, 0), WOOD),
			]
		"gate_leaf_half":
			return [
				K.box(v(1.56, 0.14, 0.1), v(0.8, 0.92, 0), WOOD),
				K.box(v(1.56, 0.14, 0.1), v(0.8, 0.42, 0), WOOD),
				K.box(v(1.62, 0.12, 0.08), v(0.8, 0.67, 0), WOOD_L, v(0, 0, 17.0)),
				K.box(v(0.12, 0.7, 0.11), v(0.08, 0.67, 0), WOOD),
				K.box(v(0.12, 0.7, 0.11), v(1.52, 0.67, 0), WOOD),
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
