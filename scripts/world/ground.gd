class_name Ground
extends Node3D
## Flat ground: dark border grass, light zone grass, sandy paths, the road,
## the floor collider and invisible walls around the playable area.

@export var zone_rects: Array[Rect2] = []
@export var path_rects: Array[Rect2] = []
@export var road_rect: Rect2 = Rect2(-40, 19, 80, 5)
## The player cannot leave this rectangle.
@export var walk_rect: Rect2 = Rect2(-40, -30, 80, 50)
## Rivers: drawn as water (fences keep everyone out of them).
@export var water_rects: Array[Rect2] = []
## v5: extra invisible walls that stop the farmer only (the road over the bridge).
@export var player_walls: Array[Rect2] = []
## Play-test 3: the fenced farmland (packed-earth farm tracks) and the plots'
## beds on it (dark soil with a low board edging, drawn under the fields).
@export var farmland_rect: Rect2 = Rect2()
@export var bed_rects: Array[Rect2] = []
## Play-test 3: ground kept free for the upgrade stations (Seed Shed and the
## mats in front of doors). Nothing is drawn; the world check keeps them clear.
@export var reserved_rects: Array[Rect2] = []


## Play-test 22: damp earth ("darker more humid dirt"): the worked land
## round the beds, a bed, its furrows, a river's bank.
const FARMLAND := Color("a27a50")
const BED := Color("6f4a2e")
const FURROW := Color("593922")
const BANK := Color("c4b285")


var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("ground")
	redraw()
	_build_colliders()


## Draws the ground (again, when the farm's land changes: play-test 23). The
## farm's paths, farmland and beds stop at the neighbour's fence (Land.clip).
func redraw() -> void:
	var K := MeshKit
	var col_ground := GameState.palette("ground", Config.COL_GRASS)
	var col_ground_2 := GameState.palette("ground_2", Config.COL_GRASS_2)
	var col_path := GameState.palette("path", Config.COL_PATH)
	var col_water := GameState.palette("water", Config.COL_WATER)
	var parts: Array = []
	var outer := walk_rect.merge(road_rect).grow(70.0)
	parts.append(_slab(outer, -0.04, GameState.palette("border", Config.COL_BORDER)))
	for r in zone_rects:
		parts.append(_slab(r, 0.0, col_ground))
		# Soft mowing stripes so the grass is not one flat colour.
		var stripes := int(r.size.x / 4.0)
		for i in stripes:
			if i % 2 == 0:
				parts.append(_slab(Rect2(r.position.x + i * 4.0, r.position.y, minf(4.0, r.size.x - i * 4.0), r.size.y), 0.004, col_ground.lerp(col_ground_2, 0.22)))
	for r in path_rects:
		for piece in Land.clip(r):
			parts.append(_slab(piece, 0.012, col_path))
	# Play-test 14: the farm's layers stand 8 mm apart (they were 2 mm): on a
	# phone with a coarse depth buffer the farmland, beds and furrows fought,
	# flickering in dark triangles.
	if farmland_rect.has_area():
		for piece in Land.clip(farmland_rect):
			parts.append(_slab(piece, 0.02, FARMLAND))
	for r in bed_rects:
		# (a bed the neighbour's fence runs through is the neighbour's still)
		var mine := Land.clip(r)
		if mine.size() != 1 or not mine[0].is_equal_approx(r):
			continue
		parts.append(_slab(r, 0.028, BED))
		# Furrows across the bed and a low board edging around it (no collider: it is walked over).
		var fz := r.position.y + 0.35
		while fz < r.end.y - 0.2:
			parts.append(_slab(Rect2(r.position.x + 0.2, fz, r.size.x - 0.4, 0.12), 0.036, FURROW))
			fz += 0.5
		for e: Rect2 in [Rect2(r.position.x - 0.08, r.position.y - 0.08, r.size.x + 0.16, 0.1), Rect2(r.position.x - 0.08, r.end.y - 0.02, r.size.x + 0.16, 0.1),
				Rect2(r.position.x - 0.08, r.position.y, 0.1, r.size.y), Rect2(r.end.x - 0.02, r.position.y, 0.1, r.size.y)]:
			parts.append(MeshKit.box(Vector3(e.size.x, 0.08, e.size.y), Vector3(e.get_center().x, 0.04, e.get_center().y), Config.COL_WOOD))
	for r in water_rects:
		parts.append(_slab(r.grow(0.5), 0.014, BANK))      # the banks
		parts.append(_slab(r, 0.022, col_water))
		var wx := r.position.x + 2.0
		while wx < r.end.x - 2.0:
			parts.append(_slab(Rect2(wx, r.position.y + r.size.y * (0.3 + 0.4 * fmod(wx * 0.37, 1.0)), 1.6, 0.14), 0.03, col_water.lightened(0.35)))
			wx += 5.3
	parts.append(_slab(road_rect, 0.012, GameState.palette("road", Config.COL_ROAD)))
	var dash_z := road_rect.get_center().y
	var x := road_rect.position.x + 1.0
	while x < road_rect.end.x - 1.0:
		parts.append(_slab(Rect2(x, dash_z - 0.1, 1.4, 0.2), 0.02, col_path.lightened(0.25)))
		x += 3.2
	if _mesh != null:
		remove_child(_mesh)
		_mesh.queue_free()
	_mesh = K.instance(parts, "", "flat")
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	move_child(_mesh, 0)


func _build_colliders() -> void:
	# Floor collider (also the source geometry for the navigation mesh).
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	var nav_area := walk_rect.merge(road_rect).grow(1.0)
	floor_box.size = Vector3(nav_area.size.x, 1.0, nav_area.size.y)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(nav_area.get_center().x, -0.5, nav_area.get_center().y)
	floor_body.add_child(floor_shape)
	add_child(floor_body)

	# Invisible walls on the "bounds" layer: stop the player, ignored by navmesh.
	var walls := StaticBody3D.new()
	walls.collision_layer = 8
	walls.collision_mask = 0
	var c := walk_rect.get_center()
	var t := 2.0
	for wall: Array in [
		[Vector3(c.x, 1, walk_rect.position.y - t * 0.5), Vector3(walk_rect.size.x + t * 2, 2, t)],
		[Vector3(c.x, 1, walk_rect.end.y + t * 0.5), Vector3(walk_rect.size.x + t * 2, 2, t)],
		[Vector3(walk_rect.position.x - t * 0.5, 1, c.y), Vector3(t, 2, walk_rect.size.y + t * 2)],
		[Vector3(walk_rect.end.x + t * 0.5, 1, c.y), Vector3(t, 2, walk_rect.size.y + t * 2)],
	]:
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = wall[1]
		s.shape = b
		s.position = wall[0]
		walls.add_child(s)
	for r in player_walls:
		var ps := CollisionShape3D.new()
		var pb := BoxShape3D.new()
		pb.size = Vector3(r.size.x, 2.0, r.size.y)
		ps.shape = pb
		ps.position = Vector3(r.get_center().x, 1.0, r.get_center().y)
		walls.add_child(ps)
	add_child(walls)


func _slab(r: Rect2, top: float, col: Color) -> Dictionary:
	return MeshKit.box(Vector3(r.size.x, 0.02, r.size.y), Vector3(r.get_center().x, top - 0.01, r.get_center().y), col)
