extends RefCounted
## v4 checks on the built map (Sections 5.2, 8.3, 8.4). Used by the test suite
## and by devtools/world_check.tscn. Each line is {"ok": bool, "text": String}.
##
## Walking distance = length of the navigation path between the nearest points
## of the two interaction zones (where the farmer actually stands), with every
## zone open.

const FIELD_TO_USE := 8.0       # field edge -> its shelf or a processing input
const SHELF_TO_TILL := 6.0      # shelf -> checkout and -> cash pad
## v5 (2.4): a Compost Bin within this walk of every spot where things are picked up.
const BIN_REACH := 10.0
const FIELD_GAP := Vector2(1.5, 3.0)
const HUB_TO_ZONE := 30.0
const SOURCE_TO_WORKSHOP := 8.0
const BAY_TO_HUB := 10.0
const FRONT := 1.5              # clear walkable ground in front of everything
## Documented deviation (README, "v5 layout"): the stand holds all 18 shelves,
## so the two at each end of a row and the end caps are further from the till.
const OUTER_SHELF_TO_TILL := 11.0
const INNER_SHELF_X := 5.0
## The hub is the stand (play-test 2: a market hall): distances "to the hub" start at its walls.
## Play-test 3: the hall is bigger (StageBuilding.HALL_X, HALL_N, HALL_S).
const HUB_HALF := Vector2(12.4, 6.05)
## v5 (8.2): the areas of the master map. name: [node path under Main, column
## (west to east within its row), row (north to south)].
## Play-test 3: the crops lie side by side in one farmland (row 3), each with
## its workshop right behind it (row 2), the Windmill next to the Stone Mill.
const MAP_AREAS := {
	"Woodlot": ["World/Gather/Woodlot", 1, 1], "Sawmill": ["World/Sites/SiteSawmill", 2, 1], "Quarry": ["World/Gather/Quarry", 3, 1],
	"Brick Kiln": ["World/Sites/SiteKiln", 4, 1], "Train Station": ["World/Sites/SiteTrainStation", 5, 0],
	"Barnyard": ["World/Pens/CowPen", 1, 2], "Bakery": ["World/Buildings/Bakery", 2, 2], "Stone Mill": ["World/Buildings/StoneMill", 3, 2],
	"Windmill": ["World/Sites/SiteWindmill", 4, 2], "Sauce Kitchen": ["World/Buildings/SauceKitchen", 5, 2],
	"Jam Cottage": ["World/Buildings/JamCottage", 6, 2], "Sheep Meadow": ["World/Pens/SheepPen", 7, 2],
	"Pumpkin Hollow": ["World/Fields/PumpkinField1", 1, 3], "Golden Acres": ["World/Fields/WheatField1", 2, 3], "Home Field": ["World/Fields/CarrotField1", 3, 3],
	"Red Rows": ["World/Fields/TomatoField1", 4, 3], "Berry Hill": ["World/Fields/StrawberryField1", 5, 3], "Hórreos": ["World/Storage/Horreo1", 6, 3],
	"Farmhouse": ["World/Sites/SiteFarmhouse", 1, 4], "Farm Stand": ["World/FarmStand", 2, 4], "Loading Bay": ["World/Orders/PickupBay", 3, 4],
}

var _lines: Array = []
var _map: RID
var _main: Node3D


func _add(ok: bool, text: String) -> void:
	_lines.append({"ok": ok, "text": text})


func run_all(main: Node3D, _verbose: bool = false) -> Array:
	_lines = []
	_main = main
	var tree := main.get_tree()
	# Fresh-game checks first (what a new player sees).
	_check_spawns("new game")
	for u in GameState.unlock_order:
		GameState.unlock(u.id)
	for r in GameState.restoration_order:
		GameState.complete_restoration(r.id)
	for h: Node in tree.get_nodes_in_group("helpers"):
		h.set_physics_process(false)
	for i in 12:
		await tree.physics_frame
	_map = main.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(_map)
	await tree.physics_frame
	_check_distances()
	_check_bins()
	_check_layout()
	_check_fronts()
	_check_reserved()
	_check_spawns("everything open")
	return _lines


# ---------------------------------------------------------------- measuring
func path_length(from: Vector3, to: Vector3) -> float:
	var a := NavigationServer3D.map_get_closest_point(_map, Vector3(from.x, 0, from.z))
	var b := NavigationServer3D.map_get_closest_point(_map, Vector3(to.x, 0, to.z))
	var path := NavigationServer3D.map_get_path(_map, a, b, true)
	if path.size() < 2:
		return 0.0 if a.distance_to(b) < 0.3 else INF
	if path[path.size() - 1].distance_to(b) > 0.6:
		return INF        # not connected
	var d := 0.0
	for i in range(1, path.size()):
		d += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
	return d


## The spot inside a zone (a box on the ground) nearest to `toward`.
func _zone_point(zone: Node3D, half: Vector2, toward: Vector3) -> Vector3:
	var local := zone.to_local(Vector3(toward.x, zone.global_position.y, toward.z))
	local.x = clampf(local.x, -half.x, half.x)
	local.z = clampf(local.z, -half.y, half.y)
	local.y = 0.0
	return zone.to_global(local)


func _zone_of(container: Node) -> TransferZone:
	if container == null:
		return null
	for c in container.get_children():
		if c is TransferZone:
			return c
	for c in container.get_parent().get_children():
		if c is TransferZone and (c as TransferZone).container == container:
			return c
	return null


## Shortest walk between two stops. A stop is [node, half extents].
func walk(a: Array, b: Array) -> float:
	var na: Node3D = a[0]
	var nb: Node3D = b[0]
	var pa := _zone_point(na, a[1], nb.global_position)
	var pb := _zone_point(nb, b[1], pa)
	pa = _zone_point(na, a[1], pb)
	return path_length(pa, pb)


func _stop(container: Node) -> Array:
	var z := _zone_of(container)
	if z == null:
		return [container, Vector2.ZERO]
	# The farmer only has to touch the zone: its box plus their own radius.
	return [z, Vector2(z.size.x * 0.5, z.size.z * 0.5)]


func _field_stop(f: Field) -> Array:
	# Anywhere along the tilled edge (harvest reach from the border).
	return [f, Vector2(f.cols * 0.5 + 0.3, f.rows * 0.5 + 0.3)]


func _shelf(id: StringName) -> Shelf:
	for s: Shelf in _main.get_tree().get_nodes_in_group("shelves"):
		if s.item.id == id:
			return s
	return null


func _buildings() -> Array:
	var out := []
	for n in _main.get_tree().get_nodes_in_group("producers"):
		if n is ProcessingBuilding:
			out.append(n)
	return out


func _limit(ok_text: String, d: float, limit: float) -> void:
	_add(d <= limit, "%s: %.1f m (limit %.0f m)" % [ok_text, d, limit])


# ---------------------------------------------------------------- 5.2 walking distances
func _check_distances() -> void:
	var tree := _main.get_tree()
	var stand := tree.get_first_node_in_group("farm_stand") as FarmStand
	var fields: Array = tree.get_nodes_in_group("fields")
	for f: Field in fields:
		var best := INF
		var what := "nothing"
		var shelf := _shelf(f.item_id())
		if shelf != null:
			best = walk(_field_stop(f), _stop(shelf))
			what = "its shelf"
		for b: ProcessingBuilding in _buildings():
			if b.trays.has(f.item_id()):
				var d := walk(_field_stop(f), _stop(b.trays[f.item_id()]))
				if d < best:
					best = d
					what = String(b.name)
		_limit("%s edge -> %s" % [f.name, what], best, FIELD_TO_USE)
		_limit("hub -> %s" % f.name, walk([stand, HUB_HALF], _field_stop(f)), HUB_TO_ZONE)
	# Neighbouring fields: 2-3 m of path between them (tile edge to tile edge).
	for i in fields.size():
		for j in range(i + 1, fields.size()):
			var a: Field = fields[i]
			var b: Field = fields[j]
			var gap := _rect_gap(a, b)
			# v5: fields on either side of a lane are not neighbours.
			if gap < 4.5:
				_add(gap >= FIELD_GAP.x and gap <= FIELD_GAP.y, "%s <-> %s gap: %.1f m (2-3 m)" % [a.name, b.name, gap])
	for b: ProcessingBuilding in _buildings():
		if ["StoneMill", "SauceKitchen", "Bakery", "JamCottage"].has(String(b.name)):
			_limit("hub -> %s" % b.name, walk([stand, HUB_HALF], [b, Vector2.ZERO]), HUB_TO_ZONE)
	for s: Shelf in tree.get_nodes_in_group("shelves"):
		var inner := absf(stand.to_local(s.global_position).x) <= INNER_SHELF_X
		var limit := SHELF_TO_TILL if inner else OUTER_SHELF_TO_TILL
		_limit("%s -> checkout" % s.name, path_length(_zone_point(_stop(s)[0], _stop(s)[1], stand.checkout.serve_position()), _serve_point(stand.checkout, s.global_position)), limit)
		# Cash flies to the farmer from CASH_PICKUP_RADIUS away.
		var pad := walk(_stop(s), [stand.cash_pad, CashPad.HALF])
		_limit("%s -> cash pad" % s.name, maxf(0.0, pad - Config.CASH_PICKUP_RADIUS), limit)
	# v2: every raw source within 8 m of the workshop that uses it.
	for area: GatherArea in tree.get_nodes_in_group("gather_areas"):
		var best_g := INF
		var what_g := ""
		for b: ProcessingBuilding in _buildings():
			if not b.trays.has(area.item_id()):
				continue
			for pt in area.points:
				var d := maxf(0.0, path_length(area.to_global(Vector3(pt.x, 0, pt.y)), _zone_point(_stop(b.trays[area.item_id()])[0], _stop(b.trays[area.item_id()])[1], area.to_global(Vector3(pt.x, 0, pt.y)))) - Config.GATHER_RADIUS)
				if d < best_g:
					best_g = d
					what_g = String(b.name)
		if what_g != "":
			_limit("%s -> %s" % [area.name, what_g], best_g, SOURCE_TO_WORKSHOP)
	for n: Node in tree.get_nodes_in_group("item_sources"):
		if n is Field or n is ProcessingBuilding or n is Shelf or n is GatherArea or not (n is Node3D):
			continue
		if not n.has_method("produced_items"):
			continue
		for id: StringName in n.call("produced_items"):
			var src: ItemContainer = n.call("get_source_container", id)
			if src == null:
				continue
			var best := INF
			var what := ""
			for b: ProcessingBuilding in _buildings():
				if b.trays.has(id):
					var d := walk(_stop(src), _stop(b.trays[id]))
					if d < best:
						best = d
						what = String(b.name)
			if what != "":
				_limit("%s %s -> %s" % [n.name, id, what], best, SOURCE_TO_WORKSHOP)
	for bay: Node3D in tree.get_nodes_in_group("vehicle_bays"):
		if String(bay.name) == "PickupBay":
			var slots: Vector3 = bay.to_global(Vector3(0, 0, float(bay.get("slot_offset"))))
			_limit("hub -> Loading Bay", path_length(_zone_point(stand, HUB_HALF, slots), slots), BAY_TO_HUB)


# ---------------------------------------------------------------- v5: bins (2.4)
## Where the farmer drops things into a bin: its pad.
func _bin_stop(bin: Node3D) -> Array:
	var area := bin.get_node_or_null("Area") as Node3D
	return [area if area != null else bin, Vector2(0.6, 0.6)]


func _nearest_bin(stop: Array) -> float:
	var best := INF
	for bin: Node3D in _main.get_tree().get_nodes_in_group("bins"):
		if bin.is_visible_in_tree():
			best = minf(best, walk(stop, _bin_stop(bin)))
	return best


func _check_bins() -> void:
	var tree := _main.get_tree()
	var bins := tree.get_nodes_in_group("bins")
	_add(bins.size() >= 7, "%d Compost Bins on the map (about 7 or more)" % bins.size())
	for f: Field in tree.get_nodes_in_group("fields"):
		_limit("%s -> a bin" % f.name, _nearest_bin(_field_stop(f)), BIN_REACH)
	for b: ProcessingBuilding in _buildings():
		for id: StringName in b.outputs:
			_limit("%s %s output -> a bin" % [b.name, id], _nearest_bin(_stop(b.outputs[id])), BIN_REACH)
	for pen: AnimalPen in tree.get_nodes_in_group("pens"):
		_limit("%s product -> a bin" % pen.name, _nearest_bin(_stop(pen.product)), BIN_REACH)
	for area: GatherArea in tree.get_nodes_in_group("gather_areas"):
		var worst := 0.0
		for pt in area.points:
			var at := area.to_global(Vector3(pt.x, 0, pt.y))
			var holder := Node3D.new()
			_main.add_child(holder)
			holder.global_position = at
			worst = maxf(worst, maxf(0.0, _nearest_bin([holder, Vector2.ZERO]) - Config.GATHER_RADIUS))
			holder.free()
		_limit("%s (furthest tree or rock) -> a bin" % area.name, worst, BIN_REACH)


# ---------------------------------------------------------------- v5: master map (8.2)
## Areas keep the relative places of the master map: within a row they follow
## each other west to east, and the rows follow each other north to south.
func _check_layout() -> void:
	var pos := {}
	var missing := 0
	for key: String in MAP_AREAS:
		var n := _main.get_node_or_null(String(MAP_AREAS[key][0])) as Node3D
		if n == null:
			missing += 1
			_add(false, "master map: %s is missing (%s)" % [key, MAP_AREAS[key][0]])
			continue
		pos[key] = n.global_position
		if n is GatherArea:
			var sum := Vector3.ZERO
			for pt in (n as GatherArea).points:
				sum += n.to_global(Vector3(pt.x, 0, pt.y))
			pos[key] = sum / maxf(1.0, float((n as GatherArea).points.size()))
	var swapped := 0
	var keys: Array = pos.keys()
	for i in keys.size():
		for j in keys.size():
			if i == j:
				continue
			var a: Array = MAP_AREAS[keys[i]]
			var b: Array = MAP_AREAS[keys[j]]
			if int(a[2]) != 0 and int(a[2]) == int(b[2]) and int(a[1]) < int(b[1]) and pos[keys[i]].x >= pos[keys[j]].x:
				swapped += 1
				_add(false, "master map: %s must be west of %s" % [keys[i], keys[j]])
			if int(a[2]) != 0 and int(b[2]) != 0 and int(a[2]) < int(b[2]) and pos[keys[i]].z >= pos[keys[j]].z:
				swapped += 1
				_add(false, "master map: %s must be north of %s" % [keys[i], keys[j]])
	# The station stands on the railway at the north edge, the stand on the road at the south edge.
	if pos.has("Train Station") and pos.has("Windmill"):
		_add(pos["Train Station"].z < pos["Windmill"].z, "master map: the Train Station is north of the Windmill")
	_add(swapped == 0 and missing == 0, "master map: %d areas keep their west-east and north-south order" % pos.size())
	var stand := _main.get_tree().get_first_node_in_group("farm_stand") as Node3D
	var river_east := true
	for key: String in pos:
		if key != "Sheep Meadow" and pos[key].x > 41.0:
			river_east = false
	_add(river_east and pos.get("Sheep Meadow", Vector3.ZERO).x > 47.0, "master map: only the Sheep Meadow lies east of the river")
	_add(stand != null and stand.global_position.z > 8.0, "master map: the Farm Stand is on the road at the south edge")


## Nearest point of the checkout's serve zone to `toward`.
func _serve_point(checkout: Checkout, toward: Vector3) -> Vector3:
	var local := checkout.to_local(Vector3(toward.x, 0, toward.z))
	local.x = clampf(local.x, -Checkout.ZONE.x * 0.5, Checkout.ZONE.x * 0.5)
	local.z = clampf(local.z, -1.25 - Checkout.ZONE.y * 0.5, -1.25 + Checkout.ZONE.y * 0.5)
	local.y = 0.0
	return checkout.to_global(local)


func _rect_gap(a: Field, b: Field) -> float:
	var ra := Rect2(a.global_position.x - a.cols * 0.5, a.global_position.z - a.rows * 0.5, a.cols, a.rows)
	var rb := Rect2(b.global_position.x - b.cols * 0.5, b.global_position.z - b.rows * 0.5, b.cols, b.rows)
	var dx := maxf(maxf(ra.position.x - rb.end.x, rb.position.x - ra.end.x), 0.0)
	var dz := maxf(maxf(ra.position.y - rb.end.y, rb.position.y - ra.end.y), 0.0)
	return Vector2(dx, dz).length()


# ---------------------------------------------------------------- 8.4 fronts
## Every interaction zone must sit on walkable ground that is connected to
## the farm, with FRONT metres of it in front of the object.
func _check_fronts() -> void:
	var start := (_main.get_node("Player") as Node3D).global_position
	var zones: Array = []
	_collect(_main, zones)
	var bad := 0
	for z: Node3D in zones:
		if not z.is_visible_in_tree():
			continue
		# A cash pad is its own zone (walk up to it from any side), not a zone in
		# front of its parent: the hall's centre is not its back.
		var owner_node := (z if z is CashPad else z.get_parent()) as Node3D
		var centre := z.global_position
		centre.y = 0.0
		var why := ""
		var on_mesh := NavigationServer3D.map_get_closest_point(_map, centre)
		if Vector2(on_mesh.x - centre.x, on_mesh.z - centre.z).length() > 0.75:
			why = "its zone is not on walkable ground"
		elif is_inf(path_length(start, centre)):
			why = "its zone cannot be reached"
		else:
			# Front = from the object towards its zone.
			var from := owner_node.global_position
			from.y = 0.0
			var dir := centre - from
			if dir.length() > 0.3:
				var front := from + dir.normalized() * FRONT
				var snap := NavigationServer3D.map_get_closest_point(_map, front)
				if Vector2(snap.x - front.x, snap.z - front.z).length() > 0.6:
					why = "no clear ground %.1f m in front (at %.1f, %.1f)" % [FRONT, front.x, front.z]
		if why != "":
			bad += 1
			_add(false, "%s: %s" % [_main.get_path_to(z), why])
	_add(bad == 0, "every interactable faces walkable ground (%d checked, %d wrong)" % [zones.size(), bad])


## Play-test 3: the spots kept for the upgrade stations (the Seed Shed and the
## mats in front of doors, Ground.reserved_rects) hold nothing solid, no pad,
## no interaction zone and no decoration, with everything built.
func _check_reserved() -> void:
	var ground := _main.get_node("World/Ground") as Ground
	var space := _main.get_world_3d().direct_space_state
	var bad: Array = []
	for r: Rect2 in ground.reserved_rects:
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(r.size.x, 1.0, r.size.y)
		q.shape = box
		q.transform = Transform3D(Basis(), Vector3(r.get_center().x, 0.6, r.get_center().y))
		q.collision_mask = 1
		for hit: Dictionary in space.intersect_shape(q, 8):
			var at := String(_main.get_path_to(hit["collider"] as Node))
			if at.begins_with("World/Buildings/SeedShed/"):
				continue      # the Seed Shed now stands on the spot kept for it
			bad.append("%s in %s" % [at, r])
		var things: Array = []
		_collect(_main, things)
		things.append_array(_main.get_node("World/Decor").get_children())
		for n: Node3D in things:
			var p := n.global_position
			if r.has_point(Vector2(p.x, p.z)):
				bad.append("%s in %s" % [_main.get_path_to(n), r])
	for b: String in bad:
		_add(false, "kept-free spot: " + b)
	_add(bad.is_empty() and ground.reserved_rects.size() >= 6, "the %d spots kept for upgrade stations are free" % ground.reserved_rects.size())


func _collect(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is TransferZone or c is UnlockPad or c is CashPad:
			out.append(c)
		_collect(c, out)


# ---------------------------------------------------------------- 8.3 spawns
func _check_spawns(label: String) -> void:
	var tree := _main.get_tree()
	var rig := tree.get_first_node_in_group("camera_rig") as CameraRig
	rig.call("_update_bounds")
	var bounds := rig.bounds()
	var stand := tree.get_first_node_in_group("farm_stand") as FarmStand
	stand.set("_points", [] as Array[Vector3])
	for p: Vector3 in stand.spawn_points():
		var d := SpawnPlanner.worst_distance_outside(p, bounds)
		_add(d >= Config.SPAWN_MARGIN - 0.01, "%s: customer point x=%.0f is %.1f m out of sight (>= %.0f)" % [label, p.x, d, Config.SPAWN_MARGIN])
	_add(stand.spawn_points().size() >= 1, "%s: customers have a hidden point to appear at (camera bounds %s)" % [label, bounds])
	for bay: Node3D in tree.get_nodes_in_group("vehicle_bays"):
		for side: float in [-1.0, 1.0]:
			# Unscaled: a bay that has just appeared is still popping in (main.gd's
			# elastic scale tween), which made this line pass or fail by timing.
			var p := bay.global_position + bay.global_basis.orthonormalized() * Vector3(side * float(bay.get("drive_distance")), 0, 0)
			var d := SpawnPlanner.worst_distance_outside(p, bounds)
			_add(d >= Config.SPAWN_MARGIN - 0.01, "%s: %s end x=%.0f is %.1f m out of sight (>= %.0f)" % [label, bay.name, p.x, d, Config.SPAWN_MARGIN])
