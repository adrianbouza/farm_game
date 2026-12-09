class_name StoneWall
extends Node3D
## The farm's boundary: a Galician dry-stone wall (a "muro de cachotería").
## Play-test 5: irregular field stones of every size, fitted into each other
## without courses, with moss on top and in the joints and grass at the foot.
## It runs `length` metres along local +X. The bicycle cannot hop it (only the
## wooden fences inside the farm).
##
## The stones overlap each other on purpose: gaps of a centimetre or two
## between them were about one pixel wide and crawled when the camera moved.

@export var length: float = 4.0

const HEIGHT := 1.0
const THICK := 0.55
const STONES := [Color("b9b2a3"), Color("a8a193"), Color("c7c0b3"), Color("9c9689"), Color("b0a48f"), Color("8f8a80")]
const MOSS := [Color("6f9a4a"), Color("84aa55"), Color("5c8840")]


func _ready() -> void:
	add_to_group("stone_walls")
	add_child(MeshKit.instance(_parts(), "stone_wall_%d" % int(round(length * 100.0))))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 1.4, THICK + 0.05)
	shape.shape = box
	shape.position = Vector3(length * 0.5, 0.7, 0)
	body.add_child(shape)
	add_child(body)


func _parts() -> Array:
	var K := MeshKit
	var p: Array = []
	var seed := int(length * 977.0)
	# A dark core, so no light shows between the stones.
	p.append(K.box(Vector3(length, HEIGHT - 0.22, THICK - 0.16), Vector3(length * 0.5, (HEIGHT - 0.22) * 0.5, 0), Color("6f6a61")))
	# Two bands of stones that are not courses: big ones below, smaller ones
	# above, each at its own height, turned and tilted a little.
	var x := 0.0
	var k := 0
	while x < length - 0.05:
		var w := minf(0.55 + 0.5 * _hash(seed, 1, k), length - x)
		var h := 0.42 + 0.24 * _hash(seed, 2, k)
		var d := THICK - 0.04 + 0.1 * _hash(seed, 3, k)
		var rot := Vector3(0, (_hash(seed, 4, k) - 0.5) * 12.0, (_hash(seed, 5, k) - 0.5) * 9.0)
		var col: Color = STONES[int(_hash(seed, 6, k) * STONES.size()) % STONES.size()]
		p.append(K.box(Vector3(w + 0.1, h, d), Vector3(x + w * 0.5, h * 0.5, (_hash(seed, 7, k) - 0.5) * 0.05), col, rot))
		# The stones on top of it: one or two, up to the wall's uneven top.
		var x2 := x
		var j := 0
		while x2 < x + w - 0.05:
			var w2 := minf(0.3 + 0.36 * _hash(seed + 31, k, j), x + w - x2)
			var top := HEIGHT - 0.16 + 0.2 * _hash(seed + 37, k, j)
			var h2 := top - h + 0.12
			var col2: Color = STONES[int(_hash(seed + 41, k, j) * STONES.size()) % STONES.size()]
			var rot2 := Vector3(0, (_hash(seed + 43, k, j) - 0.5) * 16.0, (_hash(seed + 47, k, j) - 0.5) * 12.0)
			p.append(K.box(Vector3(w2 + 0.08, h2, THICK - 0.12 + 0.12 * _hash(seed + 53, k, j)), Vector3(x2 + w2 * 0.5, top - h2 * 0.5, (_hash(seed + 59, k, j) - 0.5) * 0.06), col2, rot2))
			# Moss: a cushion on top of about every other stone...
			if _hash(seed + 61, k, j) > 0.45:
				var m: Color = MOSS[int(_hash(seed + 67, k, j) * MOSS.size()) % MOSS.size()]
				p.append(K.sph(0.5, Vector3(x2 + w2 * 0.5, top - 0.02, 0), m, Vector3(w2 * 0.95, 0.16, THICK * 0.8)))
			x2 += w2
			j += 1
		# ...and a patch creeping down a joint, on one face or the other.
		if _hash(seed, 8, k) > 0.55:
			var side := 1.0 if _hash(seed, 9, k) > 0.5 else -1.0
			var m2: Color = MOSS[int(_hash(seed, 10, k) * MOSS.size()) % MOSS.size()]
			p.append(K.sph(0.5, Vector3(x + w, h * (0.5 + 0.4 * _hash(seed, 11, k)), side * (THICK * 0.5 + 0.02)), m2, Vector3(0.3, 0.36, 0.1)))
		# Grass at the foot.
		if _hash(seed, 12, k) > 0.6:
			var side2 := 1.0 if _hash(seed, 13, k) > 0.5 else -1.0
			p.append(K.sph(0.5, Vector3(x + w * 0.4, 0.05, side2 * (THICK * 0.5 + 0.1)), MOSS[1], Vector3(0.5, 0.24, 0.24)))
		x += w
		k += 1
	return p


## A stable pseudo-random number in [0, 1) for a stone (same wall, same look).
static func _hash(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = absi(h) % 10007
	return float(h) / 10007.0
