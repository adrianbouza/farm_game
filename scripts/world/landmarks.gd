class_name Landmarks
extends Node3D
## v5 (8.1): scenery that is part of the master map but not of play: the
## railway along the north edge (it runs off both map edges and crosses the
## river on a bridge). Nothing here has a collider or a need. (Play-test 2:
## the harbour is a restoration project with cargo ships, not scenery.)

@export var rail_z: float = -28.0
@export var rail_from: float = -130.0
@export var rail_to: float = 150.0
@export var river_x: float = 44.0
@export var river_width: float = 6.0


func _ready() -> void:
	add_to_group("landmarks")
	var rail := MeshKit.instance(rail_parts(), "landmark_rail_%d_%d_%d" % [int(rail_z), int(rail_from), int(rail_to)])
	rail.name = "Railway"
	add_child(rail)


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
