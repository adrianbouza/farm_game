extends RefCounted
## v4 checks on the built map (Sections 5.2, 8.3, 8.4). Used by the test suite
## and by devtools/world_check.tscn. Each line is {"ok": bool, "text": String}.
##
## Walking distance = length of the navigation path between the nearest points
## of the two interaction zones (where the farmer actually stands), with every
## zone open.

const FIELD_TO_USE := 8.0       # field edge -> its shelf or a processing input
const OUTPUT_TO_SHELF := 8.0    # processing output -> its shelf
const SHELF_TO_TILL := 6.0      # shelf -> checkout and -> cash pad
const FIELD_GAP := Vector2(1.5, 3.0)
const HUB_TO_ZONE := 30.0
const SOURCE_TO_WORKSHOP := 8.0
const BAY_TO_HUB := 10.0
const FRONT := 1.5              # clear walkable ground in front of everything
## Documented deviations (README, "Layout rules"): the animal-product shelves
## stand in the barn stall beside the hub, not inside the island.
const STALL_SHELF_TO_TILL := 21.0
## The hub is the stand island: distances "to the hub" start at its edge.
const HUB_HALF := Vector2(8.4, 1.7)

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
	_check_fronts()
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
			if gap < 6.0:
				_add(gap >= FIELD_GAP.x and gap <= FIELD_GAP.y, "%s <-> %s gap: %.1f m (2-3 m)" % [a.name, b.name, gap])
	for b: ProcessingBuilding in _buildings():
		var v1 := b.is_in_group("v1_buildings") or ["StoneMill", "SauceKitchen", "Bakery", "JamCottage"].has(String(b.name))
		for id: StringName in b.outputs:
			var shelf := _shelf(id)
			if shelf == null:
				continue
			var d := walk(_stop(b.outputs[id]), _stop(shelf))
			if v1 and shelf.get_parent() == stand:
				_limit("%s %s output -> shelf" % [b.name, id], d, OUTPUT_TO_SHELF)
		if v1:
			_limit("hub -> %s" % b.name, walk([stand, HUB_HALF], [b, Vector2.ZERO]), HUB_TO_ZONE)
	for s: Shelf in tree.get_nodes_in_group("shelves"):
		var island := s.get_parent() == stand
		var limit := SHELF_TO_TILL if island else STALL_SHELF_TO_TILL
		_limit("%s -> checkout" % s.name, path_length(_zone_point(_stop(s)[0], _stop(s)[1], stand.checkout.serve_position()), _serve_point(stand.checkout, s.global_position)), limit)
		# Cash flies to the farmer from CASH_PICKUP_RADIUS away.
		var pad := walk(_stop(s), [stand.cash_pad, CashPad.HALF])
		_limit("%s -> cash pad" % s.name, maxf(0.0, pad - Config.CASH_PICKUP_RADIUS), limit)
	# v2: every raw source within 8 m of the workshop that uses it.
	for n: Node in tree.get_nodes_in_group("item_sources"):
		if n is Field or n is ProcessingBuilding or n is Shelf or not (n is Node3D):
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
		var owner_node := z.get_parent() as Node3D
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
					why = "no clear ground %.1f m in front" % FRONT
		if why != "":
			bad += 1
			_add(false, "%s: %s" % [_main.get_path_to(z), why])
	_add(bad == 0, "every interactable faces walkable ground (%d checked, %d wrong)" % [zones.size(), bad])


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
	_add(stand.spawn_points().size() >= 1, "%s: customers have a hidden point to appear at" % label)
	for bay: Node3D in tree.get_nodes_in_group("vehicle_bays"):
		for side: float in [-1.0, 1.0]:
			var p := bay.to_global(Vector3(side * float(bay.get("drive_distance")), 0, 0))
			var d := SpawnPlanner.worst_distance_outside(p, bounds)
			_add(d >= Config.SPAWN_MARGIN - 0.01, "%s: %s end x=%.0f is %.1f m out of sight (>= %.0f)" % [label, bay.name, p.x, d, Config.SPAWN_MARGIN])
