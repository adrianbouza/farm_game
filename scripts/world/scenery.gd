class_name Scenery
extends Node3D
## The world outside the farm (v4, 8.2): rolling grass, hedgerows, distant
## fields, clumps of trees and far farmhouses, so that no road or fence ends
## in view. Low detail, no collisions, merged into a few meshes. Everything is
## placed from a fixed seed, so the map looks the same every time.

## The playable area: nothing is placed inside it.
@export var inner_rect: Rect2 = Rect2(-38, 0, 76, 71)
@export var road_rect: Rect2 = Rect2(-130, 19, 260, 5)
@export var water_rects: Array[Rect2] = []
## Other ground that stays clear (the harbour yard, the railway).
@export var clear_rects: Array[Rect2] = []
## Width of the scenery ring around the playable area.
@export var ring: float = 78.0
@export var seed_value: int = 20260

const FIELD_COLORS := ["cfe08a", "e4d37a", "b9d86a", "d9c98c", "a9cf62"]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var K := MeshKit
	var outer := inner_rect.grow(ring)
	var keep: Array[Rect2] = [inner_rect.grow(2.5), road_rect.grow(1.5)]
	for w in water_rects:
		keep.append(w.grow(1.5))
	for c in clear_rects:
		keep.append(c.grow(1.5))
	var flat: Array = []
	var solid: Array = []
	# Distant fields: big soft rectangles of another green or of ripe grain.
	for i in 46:
		var size := Vector2(rng.randf_range(9.0, 20.0), rng.randf_range(7.0, 16.0))
		var r := Rect2(_point(rng, outer) - size * 0.5, size)
		if _free(r, keep):
			flat.append(K.box(Vector3(size.x, 0.02, size.y), Vector3(r.get_center().x, -0.012, r.get_center().y), Color(FIELD_COLORS[i % FIELD_COLORS.size()])))
			# Hedgerow along one or two sides.
			var hedge := Models.GREEN_D
			solid.append(K.box(Vector3(size.x, 0.7, 0.6), Vector3(r.get_center().x, 0.35, r.position.y), hedge))
			if i % 2 == 0:
				solid.append(K.box(Vector3(0.6, 0.7, size.y), Vector3(r.position.x, 0.35, r.get_center().y), hedge))
	# Rolling grass: low, wide domes.
	for i in 30:
		var p := _point(rng, outer)
		var rad := rng.randf_range(5.0, 11.0)
		if _free(Rect2(p - Vector2(rad, rad), Vector2(rad, rad) * 2.0), keep):
			solid.append(K.dome(rad, Vector3(p.x, -0.05, p.y), GameState.palette("border", Config.COL_BORDER).lightened(rng.randf_range(0.02, 0.1)), Vector3(1, rng.randf_range(0.12, 0.22), 1)))
	# Clumps of trees.
	for i in 70:
		var c := _point(rng, outer)
		if not _free(Rect2(c - Vector2(3, 3), Vector2(6, 6)), keep):
			continue
		for k in rng.randi_range(3, 6):
			var p := c + Vector2(rng.randf_range(-2.6, 2.6), rng.randf_range(-2.6, 2.6))
			var s := rng.randf_range(1.1, 1.7)
			_tree(solid, Vector3(p.x, 0, p.y), s, rng.randf() < 0.4)
	# Far farmhouses.
	for i in 9:
		var p := _point(rng, outer)
		if _free(Rect2(p - Vector2(5, 5), Vector2(10, 10)), keep) and not inner_rect.grow(26.0).has_point(p):
			_farmhouse(solid, Vector3(p.x, 0, p.y), rng.randf_range(0.0, 180.0), i % 2 == 0)
	# Where the road leaves the valley it bends away behind a hill and trees.
	for side: float in [-1.0, 1.0]:
		var end_x := road_rect.position.x if side < 0.0 else road_rect.end.x
		var z := road_rect.get_center().y
		for k in 6:
			var a := deg_to_rad(12.0 * (k + 1))
			var px := end_x + side * (sin(a) * 14.0)
			var pz := z - (1.0 - cos(a)) * 14.0
			flat.append(K.box(Vector3(3.6, 0.02, road_rect.size.y), Vector3(px, 0.002, pz), GameState.palette("road", Config.COL_ROAD), Vector3(0, rad_to_deg(a) * side, 0)))
		solid.append(K.dome(13.0, Vector3(end_x + side * 6.0, -0.2, z + 9.0), GameState.palette("border", Config.COL_BORDER).lightened(0.06), Vector3(1.2, 0.34, 1)))
		for k in 7:
			_tree(solid, Vector3(end_x + side * rng.randf_range(-3.0, 9.0), 0, z + rng.randf_range(4.5, 9.5)), rng.randf_range(1.4, 1.9), k % 2 == 0)
	var ground := K.instance(flat, "", "flat")
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var things := K.instance(solid, "")
	things.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(things)


func _point(rng: RandomNumberGenerator, outer: Rect2) -> Vector2:
	return Vector2(rng.randf_range(outer.position.x, outer.end.x), rng.randf_range(outer.position.y, outer.end.y))


func _free(r: Rect2, keep: Array[Rect2]) -> bool:
	for k in keep:
		if k.intersects(r):
			return false
	return true


func _tree(parts: Array, at: Vector3, s: float, pine: bool) -> void:
	var K := MeshKit
	var dark := Color("3f8f3a")
	var green := Color("4fae3c")
	parts.append(K.cyl(0.14 * s, 0.2 * s, 1.0 * s, at + Vector3(0, 0.5 * s, 0), Config.COL_WOOD_DARK, Vector3.ZERO, 5))
	if pine:
		parts.append(K.cyl(0.0, 0.8 * s, 1.5 * s, at + Vector3(0, 1.5 * s, 0), dark, Vector3.ZERO, 6))
	else:
		parts.append(K.sph(0.8 * s, at + Vector3(0, 1.6 * s, 0), dark if int(at.x) % 2 == 0 else green))


func _farmhouse(parts: Array, at: Vector3, yaw: float, red: bool) -> void:
	var K := MeshKit
	var rot := Vector3(0, yaw, 0)
	parts.append(K.box(Vector3(4.2, 2.4, 3.2), at + Vector3(0, 1.2, 0), Color("c8503c") if red else Color("f1e3c4"), rot))
	parts.append(K.box(Vector3(4.6, 0.5, 3.6), at + Vector3(0, 2.6, 0), Color("8a5a3a"), rot))
	parts.append(K.box(Vector3(3.4, 0.5, 2.4), at + Vector3(0, 3.05, 0), Color("7a4d30"), rot))
