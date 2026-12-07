class_name Landmarks
extends Node3D
## v5 (8.1, 8.2): scenery that is part of the master map but not of play:
## the railway along the north edge (it runs off both map edges and crosses
## the river on a bridge) and the harbour at the river mouth, with a moored
## fishing boat. Nothing here has a collider or a need.

@export var rail_z: float = -28.0
@export var rail_from: float = -130.0
@export var rail_to: float = 150.0
@export var river_x: float = 44.0
@export var river_width: float = 6.0
@export var harbour: Vector3 = Vector3(39.4, 0, 30.0)

var _boat: Node3D
var _t: float = 0.0


func _ready() -> void:
	add_to_group("landmarks")
	var rail := MeshKit.instance(rail_parts(), "landmark_rail_%d_%d_%d" % [int(rail_z), int(rail_from), int(rail_to)])
	rail.name = "Railway"
	add_child(rail)
	var h := MeshKit.instance(harbour_parts(), "landmark_harbour")
	h.name = "Harbour"
	h.position = harbour
	add_child(h)
	_boat = MeshKit.instance(boat_parts(), "landmark_boat")
	_boat.name = "FishingBoat"
	_boat.position = Vector3(river_x, 0.0, harbour.z + 1.2)
	add_child(_boat)


func _process(delta: float) -> void:
	# The boat rocks gently at its mooring.
	_t += delta
	_boat.rotation.z = sin(_t * 1.1) * 0.035
	_boat.position.y = sin(_t * 0.8) * 0.04


func rail_parts() -> Array:
	var K := MeshKit
	var p: Array = []
	var length := rail_to - rail_from
	var mid := (rail_from + rail_to) * 0.5
	p.append(K.box(Vector3(length, 0.06, 2.0), Vector3(mid, 0.03, rail_z), Color("b9ab92")))
	for z: float in [-0.55, 0.55]:
		p.append(K.box(Vector3(length, 0.1, 0.1), Vector3(mid, 0.16, rail_z + z), ModelsV2.STEEL))
	var x := rail_from
	while x <= rail_to:
		p.append(K.box(Vector3(0.28, 0.08, 1.6), Vector3(x, 0.09, rail_z), Models.WOOD_D))
		x += 1.1
	# The bridge over the river: stone piers and iron sides.
	var half := river_width * 0.5 + 1.0
	for bx: float in [river_x - half, river_x + half]:
		p.append(K.box(Vector3(0.9, 1.2, 2.6), Vector3(bx, 0.1, rail_z), ModelsV2.STONE))
	for z2: float in [-1.15, 1.15]:
		p.append(K.box(Vector3(half * 2.0, 0.12, 0.12), Vector3(river_x, 1.0, rail_z + z2), ModelsV2.STEEL))
		var bxx := river_x - half
		while bxx <= river_x + half:
			p.append(K.box(Vector3(0.1, 0.9, 0.1), Vector3(bxx, 0.6, rail_z + z2), ModelsV2.STEEL))
			bxx += 1.3
	return p


func harbour_parts() -> Array:
	var K := MeshKit
	var p: Array = []
	# A wooden pier along the bank and a short jetty into the river.
	p.append(K.box(Vector3(2.4, 0.16, 7.0), Vector3(0, 0.3, 0), Models.WOOD_L))
	p.append(K.box(Vector3(3.2, 0.16, 1.6), Vector3(2.6, 0.3, 1.2), Models.WOOD))
	for z: float in [-3.2, -1.0, 1.2, 3.2]:
		for x: float in [-1.0, 1.0]:
			p.append(K.cyl(0.11, 0.11, 0.9, Vector3(x, 0.05, z), Models.WOOD_D, Vector3.ZERO, 8))
	for x2: float in [1.6, 3.8]:
		p.append(K.cyl(0.11, 0.11, 1.3, Vector3(x2, 0.2, 1.9), Models.WOOD_D, Vector3.ZERO, 8))
	# Crates, a barrel, a coil of rope and a lamp.
	p.append(K.box(Vector3(0.7, 0.6, 0.7), Vector3(-0.5, 0.68, -2.4), Models.WOOD))
	p.append(K.box(Vector3(0.55, 0.5, 0.55), Vector3(-0.45, 1.22, -2.4), Models.WOOD_L, Vector3(0, 20, 0)))
	p.append(K.cyl(0.3, 0.3, 0.7, Vector3(0.5, 0.73, -2.9), Models.WOOD_D, Vector3.ZERO, 10))
	p.append(K.cyl(0.28, 0.28, 0.12, Vector3(0.5, 0.44, 2.9), Models.TAN, Vector3.ZERO, 10))
	p.append(K.cyl(0.05, 0.05, 2.4, Vector3(-0.9, 1.5, 3.2), ModelsV2.STEEL, Vector3.ZERO, 6))
	p.append(K.sph(0.16, Vector3(-0.9, 2.75, 3.2), Color("ffe58a")))
	# A net drying on a rack.
	p.append(K.box(Vector3(0.06, 1.3, 0.06), Vector3(-0.9, 0.95, -0.6), Models.WOOD_D))
	p.append(K.box(Vector3(0.06, 1.3, 0.06), Vector3(-0.9, 0.95, 0.8), Models.WOOD_D))
	p.append(K.box(Vector3(0.04, 0.8, 1.4), Vector3(-0.9, 1.15, 0.1), Color("7fa6a0")))
	return p


func boat_parts() -> Array:
	var K := MeshKit
	var p: Array = []
	p.append(K.box(Vector3(1.5, 0.5, 3.6), Vector3(0, 0.25, 0), ModelsV2.NAVY))
	p.append(K.box(Vector3(1.1, 0.5, 0.9), Vector3(0, 0.28, 2.0), ModelsV2.NAVY, Vector3(0, 45, 0)))
	p.append(K.box(Vector3(1.6, 0.1, 3.7), Vector3(0, 0.52, 0), Models.WHITE))
	p.append(K.box(Vector3(1.3, 0.06, 3.3), Vector3(0, 0.5, 0), Models.WOOD_L))
	p.append(K.box(Vector3(0.9, 0.8, 1.0), Vector3(0, 0.95, -0.8), Models.WHITE))
	p.append(K.box(Vector3(1.0, 0.1, 1.1), Vector3(0, 1.4, -0.8), ModelsV2.ROOF_RED))
	p.append(K.box(Vector3(0.6, 0.3, 0.05), Vector3(0, 1.05, -0.28), Color("bfe3f5")))
	p.append(K.cyl(0.04, 0.04, 2.0, Vector3(0, 1.5, 0.6), Models.WOOD_D, Vector3.ZERO, 6))
	p.append(K.box(Vector3(0.5, 0.3, 0.03), Vector3(0.27, 2.3, 0.6), Models.RED))
	p.append(K.box(Vector3(0.4, 0.3, 0.4), Vector3(0.3, 0.7, 1.1), Models.WOOD))
	return p
