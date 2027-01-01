extends RefCounted
## v4 checks on the built map (Sections 5.2, 8.3, 8.4). Used by the test suite
## and by devtools/world_check.tscn. Each line is {"ok": bool, "text": String}.
##
## Walking distance = length of the navigation path between the nearest points
## of the two interaction zones (where the farmer actually stands), with every
## zone open.

## Play-test 5: the hall's back wall holds the bakery and dairy units, so the
## produce tables stand a row further in.
const FIELD_TO_USE := 12.5      # field edge -> its shelf or a processing input (play-test 10: the farmland's gaps are on the tracks)
const SHELF_TO_TILL := 7.0      # shelf -> checkout and -> cash pad
const PAD_OVERLAP := 0.06       # two pad tiles may touch, not lie across each other (m)
## v5 (2.4): a Compost Bin within this walk of every spot where things are picked up.
## (Play-test 20: 11.5 m, from 10. The walk is measured with every workshop
## built and solid now, and round the Dairy its cheese is 11.3 m from the
## Barnyard's bin; the bin cannot stand nearer, its scraps would lie on the
## Dairy's milk tray.)
const BIN_REACH := 11.5
## Play-test 22: the Farmhouse has no bin of its own any more (its two stood
## on the open grass before its rooms were built, and were asked away): what
## its kitchens make is sold, and the farmland's or the Barnyard's bin is a
## walk across the yard.
const HOUSE_BIN_REACH := 28.5
const HOUSE_KITCHENS := ["Bakery", "SauceKitchen", "CaldoPot", "Loom"]
## (The Stone Mill's own bin went the same way: the workshop row's is the nearest.)
const MILL_BIN_REACH := 21.0
## Play-test 7: bins stand in the corners of the Woodlot and the Quarry, and the
## Sawmill has none of its own. Logs, stone and planks are building materials,
## never trash, so their spots may be further from one.
const MATERIAL_BIN_REACH := 25.0    # play-test 8: the bins by the Sawmill and the Seed Hut are gone (planks go to building sites)
const FIELD_GAP := Vector2(1.5, 3.0)
const HUB_TO_ZONE := 30.0
const SOURCE_TO_WORKSHOP := 8.0
## Play-test 4: the Barn's stalls are indoors, so their products walk further.
## Play-test 5: the oven is in the Farmhouse kitchen, across lane L1 from the
## Barnyard's south gate.
## Play-test 22: the oven stands against the Bakehouse's north wall and 0.7 m
## further from the back door (the player's choices), so the way from that
## door to its trays goes round its front instead of behind it, and the trays
## are further in: the eggs walk 37 m (35 m before).
const STALL_TO_WORKSHOP := 38.0
## Play-test 7: the Loom stands in the Farmhouse's old cottage (the player's
## choice), across the farm from the Sheep Meadow: the wool need only get there.
const LOOM_IN_HOUSE := 120.0
## Play-test 4: bins stand in the farmland's corners, so the middle blocks are a little further.
const BLOCK_BIN_REACH := 12.5         # (play-test 11: the farmland is 1.2 m wider, its bins at the strips' outer fence)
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
## its workshop right behind it (row 2), the Cruceiro (the site is still named SiteWindmill) next to the Stone Mill.
## Play-test 7: the Caldo Pot moved into the Farmhouse (row 4).
const MAP_AREAS := {
	"Woodlot": ["World/Gather/Woodlot", 1, 1], "Sawmill": ["World/Sites/SiteSawmill", 2, 1], "Quarry": ["World/Gather/Quarry", 3, 1],
	"Brick Kiln": ["World/Sites/SiteKiln", 4, 1], "Train Station": ["World/Sites/SiteTrainStation", 5, 0],
	"Barnyard": ["World/Pens/CowPen", 1, 2], "Seed Hut": ["World/Buildings/SeedHut", 2, 2],
	"Cruceiro": ["World/Sites/SiteWindmill", 3, 2],
	"Workers Hut": ["World/Buildings/HelperHut", 5, 2], "Stone Mill": ["World/Buildings/StoneMill", 6, 2],
	"Sheep Meadow": ["World/Pens/SheepPen", 7, 2],
	"Farm Block 7": ["World/Fields/Block7", 1, 3], "Farm Block 3": ["World/Fields/Block3", 2, 3], "Farm Block 1": ["World/Fields/Block1", 3, 3],
	"Farm Block 4": ["World/Fields/Block4", 4, 3], "Farm Block 8": ["World/Fields/Block8", 5, 3], "Hórreos": ["World/Storage/Horreo1", 6, 3],
	"Farmhouse": ["World/Buildings/Farmhouse", 1, 4], "Farm Stand": ["World/FarmStand", 2, 4], "Loading Bay": ["World/Orders/PickupBay", 3, 4],
}

var _lines: Array = []
## Play-test 10: every pad as a new farm has them ([name, transform, size, unlock id, node]).
var _pads_at_start: Array = []
var _start_at := Vector3.ZERO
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
	_check_pads()
	_check_pad_tiles()
	_check_invisible_walls("new game")
	_start_at = (main.get_node("Player") as Node3D).global_position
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
	_check_pad_access()
	_check_upgrade_pad_lines()
	# (the time-lapses end first: a building is hidden while its copy goes up)
	var waited := 0.0
	while BuildLapse.running > 0 and waited < 15.0:
		await tree.create_timer(0.5).timeout
		waited += 0.5
	await tree.create_timer(0.5).timeout
	_check_invisible_walls("everything open")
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
	# Anywhere along the block's edge (harvest reach from the border).
	return [f, Vector2(Field.SIZE * 0.5 + 0.3, Field.SIZE * 0.5 + 0.3)]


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
	# Play-test 4: any crop grows on any block, so a block only has to be near
	# somewhere one of the crops is used.
	for f: Field in fields:
		var best := INF
		var what := "nothing"
		for crop: StringName in GameState.crops:
			var shelf := _shelf(crop)
			if shelf != null:
				var ds := walk(_field_stop(f), _stop(shelf))
				if ds < best:
					best = ds
					what = "the %s shelf" % crop
			for b: ProcessingBuilding in _buildings():
				if b.trays.has(crop):
					var d := walk(_field_stop(f), _stop(b.trays[crop]))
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
		if ["StoneMill", "SauceKitchen", "Bakery", "CaldoPot"].has(String(b.name)):
			# (play-test 20: to its nearest tray. A workshop is solid from the
			# moment it is paid for, so its middle is no place to walk to;
			# it used to be measured while the new building was still a speck.)
			var near := INF
			for id: StringName in b.trays:
				near = minf(near, walk([stand, HUB_HALF], _stop(b.trays[id])))
			for id: StringName in b.outputs:
				near = minf(near, walk([stand, HUB_HALF], _stop(b.outputs[id])))
			_limit("hub -> %s" % b.name, near, HUB_TO_ZONE)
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
		# Tall grass is for the Compost Bin beside it first (see _check_bins);
		# the Hay Baler is in the Barnyard, with the animals it feeds.
		# (play-test 20: the copse and the field stones are by the farm, for
		# the first huts; the Woodlot and the Quarry feed the workshops)
		if what_g != "" and area.item_id() != &"cut_grass" and area.gate_id != &"":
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
				var stall: bool = n is AnimalPen and (n as AnimalPen).is_stall()
				var lim := STALL_TO_WORKSHOP if stall else SOURCE_TO_WORKSHOP
				if what == "Loom":
					lim = LOOM_IN_HOUSE
				_limit("%s %s -> %s" % [n.name, id, what], best, lim)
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
		_limit("%s -> a bin" % f.name, _nearest_bin(_field_stop(f)), BLOCK_BIN_REACH)
	for b: ProcessingBuilding in _buildings():
		for id: StringName in b.outputs:
			var item: ItemData = GameState.items.get(id)
			var reach := MATERIAL_BIN_REACH if item != null and item.category == &"material" else BIN_REACH
			if HOUSE_KITCHENS.has(String(b.name)):
				reach = HOUSE_BIN_REACH
			elif b.name == &"StoneMill":
				reach = MILL_BIN_REACH
			_limit("%s %s output -> a bin" % [b.name, id], _nearest_bin(_stop(b.outputs[id])), reach)
	for pen: AnimalPen in tree.get_nodes_in_group("pens"):
		# Barn stalls: the bins stand at the barn's two ends, clear of its doors.
		_limit("%s product -> a bin" % pen.name, _nearest_bin(_stop(pen.product)), 16.0 if pen.is_stall() else BIN_REACH)
	for area: GatherArea in tree.get_nodes_in_group("gather_areas"):
		var worst := 0.0
		for pt in area.points:
			var at := area.to_global(Vector3(pt.x, 0, pt.y))
			var holder := Node3D.new()
			_main.add_child(holder)
			holder.global_position = at
			worst = maxf(worst, maxf(0.0, _nearest_bin([holder, Vector2.ZERO]) - Config.GATHER_RADIUS))
			holder.free()
		var mat: ItemData = GameState.items.get(area.item_id())
		_limit("%s (furthest tree or rock) -> a bin" % area.name, worst, MATERIAL_BIN_REACH if mat != null and mat.category == &"material" else BIN_REACH)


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
	if pos.has("Train Station") and pos.has("Cruceiro"):
		_add(pos["Train Station"].z < pos["Cruceiro"].z, "master map: the Train Station is north of the Cruceiro")
	_add(swapped == 0 and missing == 0, "master map: %d areas keep their west-east and north-south order" % pos.size())
	var stand := _main.get_tree().get_first_node_in_group("farm_stand") as Node3D
	var river_east := true
	for key: String in pos:
		if key != "Sheep Meadow" and pos[key].x > 41.0:
			river_east = false
	_add(river_east and pos.get("Sheep Meadow", Vector3.ZERO).x > 47.0, "master map: only the Sheep Meadow lies east of the river")
	_add(stand != null and stand.global_position.z > 8.0, "master map: the Farm Stand is on the road at the south edge")


# ---------------------------------------------------------------- play-test 5: pads
## Every pad the farmer stands on (buy pads, building-site pads, seed mats,
## cash pads) lies on clear ground: not across a fence or a wall, not under a
## decoration, a pile or a worker's spot, and not across another pad that can
## be on the ground at the same time.
func _check_pads() -> void:
	var tree := _main.get_tree()
	var space := _main.get_world_3d().direct_space_state
	# [name, transform, size (x, z), unlock id it belongs to, node]
	var pads: Array = []
	for pad: UnlockPad in tree.get_nodes_in_group("unlock_pads"):
		pads.append([String(_main.get_path_to(pad)), pad.global_transform, pad.footprint, pad.unlock_id, pad])
	for site: RestorationSite in tree.get_nodes_in_group("restoration_sites"):
		var t := site.global_transform
		t.origin = site.to_global(site.pad_offset)
		pads.append([String(_main.get_path_to(site)) + " pad", t, site.pad_size, StringName("restore_" + String(site.data.id) if site.data != null else ""), site])
	for stall: SeedStall in tree.get_nodes_in_group("seed_stalls"):
		pads.append([String(_main.get_path_to(stall)) + " mat", stall.global_transform, SeedStall.MAT_SIZE, &"", stall])
	for cash: CashPad in tree.get_nodes_in_group("cash_pads"):
		pads.append([String(_main.get_path_to(cash)), cash.global_transform, CashPad.HALF * 2.0, &"", cash])
	var bad: Array = []
	var points: Array = []      # [name, position, owner node]
	for n: Node3D in _main.get_node("World/Decor").get_children():
		points.append(["decoration " + String(n.name), n.global_position, n])
	for h: Node3D in tree.get_nodes_in_group("helpers"):
		points.append(["worker " + String(h.name), h.global_position, h])
	for b: ProcessingBuilding in tree.get_nodes_in_group("buildings"):
		for id: StringName in b.trays:
			points.append(["%s %s tray" % [b.name, id], (b.trays[id] as Node3D).global_position, b])
		for id: StringName in b.outputs:
			points.append(["%s %s pile" % [b.name, id], (b.outputs[id] as Node3D).global_position, b])
	for p: Array in pads:
		var t: Transform3D = p[1]
		var size: Vector2 = p[2]
		var target: Node = null
		# (play-test 6: a building-site pad may cover what is built after it,
		# such as the Farmhouse Kitchen's pad and the range that goes in it)
		var later := func(n: Node) -> bool: return _follows(_gate_of(n), p[3])
		if p[3] != &"" and GameState.unlocks.has(p[3]):
			target = _main.get_node_or_null((GameState.unlocks[p[3]] as UnlockData).target_node)
		# Fences, walls and buildings (a pad may sit where its own building will stand).
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x - 0.16, 1.0, size.y - 0.16)
		q.shape = box
		q.transform = Transform3D(t.basis, t.origin + Vector3(0, 0.6, 0))
		q.collision_mask = 1
		for hit: Dictionary in space.intersect_shape(q, 8):
			var col := hit["collider"] as Node
			if col == null or col == p[4] or (p[4] as Node).is_ancestor_of(col) or (target != null and (target == col or target.is_ancestor_of(col))) or later.call(col):
				continue
			# A building site's ruin is cleared away before the pads of what follows it appear.
			var site := col.get_parent() as RestorationSite
			if site != null and site.data != null and _follows(p[3], StringName("restore_" + String(site.data.id))):
				continue
			bad.append("%s lies across %s" % [p[0], _main.get_path_to(col)])
		# Decorations, workers' spots and workshop piles.
		for pt: Array in points:
			if pt[2] == target or pt[2] == p[4] or (target != null and target.is_ancestor_of(pt[2])) or later.call(pt[2]):
				continue
			var local: Vector3 = t.affine_inverse() * (pt[1] as Vector3)
			if absf(local.x) < size.x * 0.5 and absf(local.z) < size.y * 0.5:
				# A worker hired on this very pad starts on it.
				if pt[2] is Helper and target == null and p[3] != &"" and String(p[3]).begins_with("carrier_"):
					continue
				bad.append("%s has %s on it" % [p[0], pt[0]])
	# Pads across each other (unless one only appears once the other is gone).
	for i in pads.size():
		for j in range(i + 1, pads.size()):
			var a: Array = pads[i]
			var b: Array = pads[j]
			var ta: Transform3D = a[1]
			var tb: Transform3D = b[1]
			var d := tb.origin - ta.origin
			var half := ((a[2] as Vector2) + (b[2] as Vector2)) * 0.5
			# (pads stand square to the map or a quarter turn round)
			var sa: Vector2 = a[2] if absf(ta.basis.x.x) > 0.7 else Vector2((a[2] as Vector2).y, (a[2] as Vector2).x)
			var sb: Vector2 = b[2] if absf(tb.basis.x.x) > 0.7 else Vector2((b[2] as Vector2).y, (b[2] as Vector2).x)
			half = (sa + sb) * 0.5
			if absf(d.x) >= half.x - 0.1 or absf(d.z) >= half.y - 0.1:
				continue
			if d.length() < 0.05 or _follows(a[3], b[3]) or _follows(b[3], a[3]):
				continue
			bad.append("%s and %s overlap" % [a[0], b[0]])
	for line: String in bad:
		_add(false, "pad: " + line)
	_add(bad.is_empty(), "%d pads lie on clear ground (no fence, wall, decoration, pile or other pad)" % pads.size())
	# (with what kind of pad each is: the pads are freed once bought)
	_pads_at_start = []
	for p: Array in pads:
		var kind := "unlock" if p[4] is UnlockPad else ("seed" if p[4] is SeedStall else "other")
		var needs: StringName = (p[4] as SeedStall).requires if p[4] is SeedStall else &""
		_pads_at_start.append([p[0], p[1], p[2], p[3], kind, needs])


# ---------------------------------------------------------------- play-test 22: no pad across another
## [name, rect on the ground (x, z), kind, id, node] of every tile painted on
## the ground: "buy" pads (id: their unlock), a building site's (id:
## "restore_<site>") and the ones that stay (drop pads, seed mats, the till's
## zone, a bin's pad, a door's upgrade pad; id: the unlock they appear with).
func pad_tiles() -> Array:
	var out: Array = []
	for tile: PadTile in _main.get_tree().get_nodes_in_group(PadTile.GROUP):
		if not _main.is_ancestor_of(tile):
			continue
		var kind := "fixed"
		var id: StringName = &""
		var n: Node = tile
		while n != null and n != _main:
			if n is UnlockPad:
				kind = "buy"
				id = (n as UnlockPad).unlock_id
				break
			if n is RestorationSite:
				kind = "site"
				id = StringName("restore_" + String((n as RestorationSite).data.id)) if (n as RestorationSite).data != null else &""
				break
			n = n.get_parent()
		if kind == "fixed":
			id = _gate_of(tile)
			# A seed counter's mat is laid when its seed is bought; an upgrade
			# pad, when its building stands.
			var up: Node = tile
			while up != null and up != _main:
				if up is SeedStall and (up as SeedStall).requires != &"":
					id = (up as SeedStall).requires
				if up is UpgradePad:
					var station := up.get_node_or_null((up as UpgradePad).station_path) as UpgradeStation
					if station != null:
						var b := station.building()
						id = station.requires if station.requires != &"" else _gate_of(b)
						# (a building that starts as a ruin has no inside, and
						# no pad in it, until it stands)
						if b is InteriorBuilding and (b as InteriorBuilding).appears_with != &"":
							id = (b as InteriorBuilding).appears_with
				up = up.get_parent()
		# (where it lies once its building stands: one that is still to come
		# waits a little smaller than life, for its pop into the world)
		var t := Transform3D.IDENTITY
		var up: Node = tile
		while up != null and up != _main:
			if up is Node3D:
				var local := (up as Node3D).transform
				t = Transform3D(local.basis.orthonormalized(), local.origin) * t
			up = up.get_parent()
		# (a tile laid smaller than the common one, such as a seed mat, by its own scale)
		var own := Vector2(tile.size.x * tile.scale.x, tile.size.y * tile.scale.z)
		var sz: Vector2 = own if absf(t.basis.x.x) > 0.7 else Vector2(own.y, own.x)
		out.append([String(_main.get_path_to(tile)), Rect2(t.origin.x - sz.x * 0.5, t.origin.z - sz.y * 0.5, sz.x, sz.y), kind, id, tile])
	return out


func _rect_text(r: Rect2) -> String:
	return "[x %.2f..%.2f, z %.2f..%.2f]" % [r.position.x, r.end.x, r.position.y, r.end.y]


## Two tiles that can be on the ground at the same time. A buy pad and a
## site's pad go when they are paid: what appears with that (or after it)
## never meets them.
func _tiles_meet(a: Array, b: Array) -> bool:
	# Play-test 26: the Farm Stand's level and its stages are paid on one spot,
	# in turn (the level's pad goes while the level waits for a stage; the
	# stage's pad comes only then: tests/playtest26_tests.gd).
	var names := String(a[0]) + " " + String(b[0])
	if names.contains("UpgradePad_StandBuild") and names.contains("Pad_stand_"):
		return false
	if a[2] == "fixed" and b[2] == "fixed":
		return true
	for pair: Array in [[a, b], [b, a]]:
		var pad: Array = pair[0]
		var other: Array = pair[1]
		if pad[2] == "fixed":
			continue
		if other[3] == pad[3] or _follows(other[3], pad[3]):
			return false
	return true


## Play-test 22: no two pads lie across each other (the till's zone lay
## across the first table's drop pad).
func _check_pad_tiles() -> void:
	var tiles := pad_tiles()
	var bad := 0
	for i in tiles.size():
		for j in range(i + 1, tiles.size()):
			var a: Array = tiles[i]
			var b: Array = tiles[j]
			var cut: Rect2 = (a[1] as Rect2).intersection(b[1] as Rect2)
			if cut.size.x < PAD_OVERLAP or cut.size.y < PAD_OVERLAP or not _tiles_meet(a, b):
				continue
			bad += 1
			_add(false, "pad tiles: %s %s and %s %s overlap by %.2f x %.2f m" % [a[0], _rect_text(a[1]), b[0], _rect_text(b[1]), cut.size.x, cut.size.y])
	var buy := tiles.filter(func(e: Array) -> bool: return e[2] != "fixed").size()
	_add(bad == 0 and buy > 20 and tiles.size() - buy > 40, "%d pad tiles (%d to pay on, %d that stay): no two that can be on the ground together overlap" % [tiles.size(), buy, tiles.size() - buy])


# ---------------------------------------------------------------- play-test 10: reaching every pad
const ACCESS_CELL := 0.35

## Every unlock pad can be walked to from the farmer's start without stepping
## on a farm block that is already planted (walking over one digs, plants or
## harvests it) or on another pad that is on show at the same time. Measured on
## the finished farm's walls and paths (a wall may only be in the way later,
## when the pad is long gone, so this errs on the strict side).
func _check_pad_access() -> void:
	var tree := _main.get_tree()
	var fields: Dictionary = {}          # unlock id -> Rect2 of the block's cells
	for f: Field in tree.get_nodes_in_group("fields"):
		var n := float(Field.SIZE)
		var r := Rect2(f.global_position.x - n * 0.5, f.global_position.z - n * 0.5, n, n)
		fields[StringName("block_" + String(f.name).trim_prefix("Block"))] = r
	var rect_of := func(p: Array) -> Rect2:
		var t: Transform3D = p[1]
		var sz: Vector2 = p[2]
		if absf(t.basis.x.x) < 0.7:
			sz = Vector2(sz.y, sz.x)
		return Rect2(t.origin.x - sz.x * 0.5, t.origin.z - sz.y * 0.5, sz.x, sz.y)
	# The walkable ground, once.
	var lo := Vector2(_start_at.x, _start_at.z)
	var hi := lo
	for p: Array in _pads_at_start:
		var o: Vector3 = (p[1] as Transform3D).origin
		lo = Vector2(minf(lo.x, o.x), minf(lo.y, o.z))
		hi = Vector2(maxf(hi.x, o.x), maxf(hi.y, o.z))
	lo -= Vector2(12, 12)
	hi += Vector2(12, 12)
	var w := int((hi.x - lo.x) / ACCESS_CELL) + 1
	var h := int((hi.y - lo.y) / ACCESS_CELL) + 1
	var walk := PackedByteArray()
	walk.resize(w * h)
	for j in h:
		for i in w:
			var at := Vector3(lo.x + i * ACCESS_CELL, 0, lo.y + j * ACCESS_CELL)
			var c := NavigationServer3D.map_get_closest_point(_map, at)
			walk[j * w + i] = 1 if Vector2(c.x - at.x, c.z - at.z).length() < 0.08 else 0
	var cell_of := func(x: float, z: float) -> int:
		var i := clampi(int(round((x - lo.x) / ACCESS_CELL)), 0, w - 1)
		var j := clampi(int(round((z - lo.y) / ACCESS_CELL)), 0, h - 1)
		return j * w + i
	var start: int = cell_of.call(_start_at.x, _start_at.z)
	var saved: Dictionary = GameState.unlocked.duplicate()
	var order: Array = []
	for u in GameState.unlock_order:
		order.append(u.id)
	var failed: Array = []
	var checked := 0
	for p: Array in _pads_at_start:
		var id: StringName = p[3]
		if p[4] != "unlock" or id == &"" or not GameState.unlocks.has(id):
			continue
		var k := order.find(id)
		if k < 0:
			continue
		# The farm as it is while this pad is on show: everything before it in
		# the guided order bought (the closest a plain list can come).
		var state := {}
		for m in k:
			state[String(order[m])] = true
		GameState.unlocked = state
		var shown := GameState.visible_pad_ids()
		GameState.unlocked = saved
		var blocked: Array[Rect2] = []
		for bid: StringName in fields:
			if state.has(String(bid)):
				blocked.append(fields[bid])
		for q: Array in _pads_at_start:
			if q == p:
				continue
			if q[4] == "unlock" and shown.has(q[3]):
				blocked.append((rect_of.call(q) as Rect2).grow(-0.1))
			elif q[4] == "seed" and (q[5] == &"" or state.has(String(q[5]))):
				blocked.append(rect_of.call(q))
		var goal: Rect2 = (rect_of.call(p) as Rect2).grow(0.2)
		var mask := walk.duplicate()
		for r: Rect2 in blocked:
			if r.intersects(goal):
				continue
			for j in range(maxi(0, int((r.position.y - lo.y) / ACCESS_CELL)), mini(h, int((r.end.y - lo.y) / ACCESS_CELL) + 2)):
				for i in range(maxi(0, int((r.position.x - lo.x) / ACCESS_CELL)), mini(w, int((r.end.x - lo.x) / ACCESS_CELL) + 2)):
					var c := Vector2(lo.x + i * ACCESS_CELL, lo.y + j * ACCESS_CELL)
					if r.has_point(c):
						mask[j * w + i] = 0
		# The pad's own ground is walkable (its building may stand there later).
		# Play-test 20: so is the ground its building takes: the walkable
		# ground is measured with everything built, and a building is solid
		# from the moment it is paid for (it was a speck while it popped up).
		var own: Array[Rect2] = [goal]
		var target := _main.call("_target_of", GameState.unlocks[id]) as Node3D
		if target != null and goal.has_point(Vector2(target.global_position.x, target.global_position.z)):
			for cs: CollisionShape3D in target.find_children("*", "CollisionShape3D", true, false):
				if not (cs.get_parent() is StaticBody3D) or cs.shape == null:
					continue
				var half := Vector2.ZERO
				if cs.shape is BoxShape3D:
					var bs: Vector3 = (cs.shape as BoxShape3D).size
					var bx := cs.global_transform.basis.x
					half = Vector2(bs.z, bs.x) * 0.5 if absf(bx.x) < 0.7 else Vector2(bs.x, bs.z) * 0.5
				elif cs.shape is CylinderShape3D:
					half = Vector2.ONE * (cs.shape as CylinderShape3D).radius
				else:
					continue
				var at := cs.global_position
				own.append(Rect2(at.x - half.x, at.z - half.y, half.x * 2.0, half.y * 2.0).grow(0.55))
		for g: Rect2 in own:
			for j in range(maxi(0, int((g.position.y - lo.y) / ACCESS_CELL)), mini(h, int((g.end.y - lo.y) / ACCESS_CELL) + 2)):
				for i in range(maxi(0, int((g.position.x - lo.x) / ACCESS_CELL)), mini(w, int((g.end.x - lo.x) / ACCESS_CELL) + 2)):
					# (of the building's ground only what cannot be walked on: its own hole)
					if g.has_point(Vector2(lo.x + i * ACCESS_CELL, lo.y + j * ACCESS_CELL)) and (g == goal or walk[j * w + i] == 0):
						mask[j * w + i] = 2
		mask[start] = 1
		checked += 1
		if not _reach(mask, w, h, start):
			failed.append(String(p[0]))
	for f: String in failed:
		_add(false, "pad access: %s can only be reached across a planted block or another pad" % f)
	_add(failed.is_empty(), "%d unlock pads can be reached without crossing a planted block or another pad" % checked)
	# From every track between two blocks the farmer walks straight out of the
	# farmland, north and south, without crossing a block (play-test 10: the
	# fence's gaps were behind the blocks).
	var all_blocks := walk.duplicate()
	var rows := {}
	var z_min := INF
	var z_max := -INF
	for bid: StringName in fields:
		var r: Rect2 = fields[bid]
		for j in range(maxi(0, int((r.position.y - lo.y) / ACCESS_CELL)), mini(h, int((r.end.y - lo.y) / ACCESS_CELL) + 2)):
			for i in range(maxi(0, int((r.position.x - lo.x) / ACCESS_CELL)), mini(w, int((r.end.x - lo.x) / ACCESS_CELL) + 2)):
				if r.has_point(Vector2(lo.x + i * ACCESS_CELL, lo.y + j * ACCESS_CELL)):
					all_blocks[j * w + i] = 0
		var key := snappedf(r.get_center().y, 0.1)
		if not rows.has(key):
			rows[key] = []
		(rows[key] as Array).append(r.get_center().x)
		z_min = minf(z_min, r.position.y)
		z_max = maxf(z_max, r.end.y)
	var long_ways: Array = []
	for key: float in rows:
		var xs: Array = rows[key]
		xs.sort()
		for k in xs.size() - 1:
			var x: float = (xs[k] + xs[k + 1]) * 0.5
			for out_z: float in [z_min - 1.2, z_max + 1.2]:      # the lanes just past the fence
				var steps := _steps(all_blocks, w, h, cell_of.call(x, key), cell_of.call(x, out_z))
				var straight := absf(out_z - key)
				if steps < 0 or steps * ACCESS_CELL > straight + 3.0:
					long_ways.append("x=%.1f z=%.1f -> z=%.1f: %s" % [x, key, out_z, "no way" if steps < 0 else "%.1f m (straight %.1f)" % [steps * ACCESS_CELL, straight]])
	# Play-test 11: the farmland's bins: each one's pad and scraps pile are
	# reached with every block planted (they sat where only a block led to
	# them). (Bins elsewhere are measured along the paths in _check_distances.)
	var farm := Rect2()
	for bid: StringName in fields:
		farm = fields[bid] if farm.size == Vector2.ZERO else farm.merge(fields[bid])
	farm = farm.grow(5.0)
	var bin_bad: Array = []
	var bins := 0
	for bin: DisposalBin in tree.get_nodes_in_group("bins"):
		if not bin.is_visible_in_tree():
			continue
		var spots := {"pad": bin.to_global(bin.access_offset)}
		if bin.scraps != null and bin.scraps.is_visible_in_tree():
			spots["scraps"] = bin.scraps.access_position()
		for k: String in spots:
			var at: Vector3 = spots[k]
			if not farm.has_point(Vector2(at.x, at.z)):
				continue
			bins += 1
			# (the spot itself may sit just off the walkable ground: any cell
			# within 0.7 m of it will do)
			var ok := false
			for dj in range(-2, 3):
				for di in range(-2, 3):
					var c: int = cell_of.call(at.x + di * ACCESS_CELL, at.z + dj * ACCESS_CELL)
					if not ok and all_blocks[c] == 1 and _steps(all_blocks, w, h, start, c) >= 0:
						ok = true
			if not ok:
				bin_bad.append("%s %s" % [bin.name, k])
	for l: String in bin_bad:
		_add(false, "bin access: %s can only be reached across a block" % l)
	_add(bin_bad.is_empty() and bins > 0, "the farmland's bins: %d pads and scraps piles are reached without crossing a block" % bins)
	for l: String in long_ways:
		_add(false, "farmland exit: " + l)
	_add(long_ways.is_empty(), "from every track between two blocks the farmer walks straight out of the farmland, north and south, over no block")


## Grid steps from `start` to `goal` (-1 if it cannot be reached).
func _steps(mask: PackedByteArray, w: int, h: int, start: int, goal: int) -> int:
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(-1)
	var queue := PackedInt32Array([start])
	dist[start] = 0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == goal:
			return dist[c]
		var ci := c % w
		for n: int in [c - 1, c + 1, c - w, c + w]:
			if n < 0 or n >= w * h or dist[n] >= 0 or (mask[n] == 0 and n != goal):
				continue
			if (n == c - 1 and ci == 0) or (n == c + 1 and ci == w - 1):
				continue
			dist[n] = dist[c] + 1
			queue.append(n)
	return -1


## Breadth-first walk over the grid: true once a cell marked 2 is reached.
func _reach(mask: PackedByteArray, w: int, h: int, start: int) -> bool:
	var seen := PackedByteArray()
	seen.resize(w * h)
	var queue := PackedInt32Array([start])
	seen[start] = 1
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if mask[c] == 2:
			return true
		var ci := c % w
		for n: int in [c - 1, c + 1, c - w, c + w]:
			if n < 0 or n >= w * h or seen[n] == 1 or mask[n] == 0:
				continue
			if (n == c - 1 and ci == 0) or (n == c + 1 and ci == w - 1):
				continue
			seen[n] = 1
			queue.append(n)
	return false


## True if unlock `later` can only be bought after `first` (directly or not).
## The unlock whose target is `n` (or holds it), if any.
func _gate_of(n: Node) -> StringName:
	for id: StringName in GameState.unlocks:
		var path := (GameState.unlocks[id] as UnlockData).target_node
		if path == NodePath(""):
			continue
		var t := _main.get_node_or_null(path)
		if t != null and (t == n or t.is_ancestor_of(n)):
			return id
	# (what appears with a restoration, or with an unlock that is not its own)
	var gated: Dictionary = _main.get("gated") if _main.get("gated") is Dictionary else {}
	for path2: NodePath in gated:
		var t2 := _main.get_node_or_null(path2)
		if t2 != null and (t2 == n or t2.is_ancestor_of(n)):
			return StringName(gated[path2])
	return &""


func _follows(later: StringName, first: StringName, depth: int = 0) -> bool:
	if later == &"" or first == &"" or depth > 12 or not GameState.unlocks.has(later):
		return false
	for pre: StringName in (GameState.unlocks[later] as UnlockData).prerequisites:
		if pre == first or _follows(pre, first, depth + 1):
			return true
	return false


## Nearest point of the checkout's serve zone to `toward`.
func _serve_point(checkout: Checkout, toward: Vector3) -> Vector3:
	var local := checkout.to_local(Vector3(toward.x, 0, toward.z))
	local.x = clampf(local.x, -Checkout.ZONE.x * 0.5, Checkout.ZONE.x * 0.5)
	local.z = clampf(local.z, Checkout.ZONE_Z - Checkout.ZONE.y * 0.5, Checkout.ZONE_Z + Checkout.ZONE.y * 0.5)
	local.y = 0.0
	return checkout.to_global(local)


func _rect_gap(a: Field, b: Field) -> float:
	var n := float(Field.SIZE)
	var ra := Rect2(a.global_position.x - n * 0.5, a.global_position.z - n * 0.5, n, n)
	var rb := Rect2(b.global_position.x - n * 0.5, b.global_position.z - n * 0.5, n, n)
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
	_add(bad.is_empty() and ground.reserved_rects.size() >= 5, "the %d spots kept for upgrade stations are free" % ground.reserved_rects.size())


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
	# Play-test 24: and with the camera set as far away as it goes (unsaved).
	var was: Variant = ProfileManager.settings.get(ProfileManager.CAMERA_KEY, 100)
	ProfileManager.settings[ProfileManager.CAMERA_KEY] = ProfileManager.CAMERA_FAR
	var far_ok := stand.spawn_points().size() >= 1
	var least := INF
	for p: Vector3 in stand.spawn_points():
		least = minf(least, SpawnPlanner.worst_distance_outside(p, bounds))
	for bay: Node3D in tree.get_nodes_in_group("vehicle_bays"):
		for side: float in [-1.0, 1.0]:
			var end := bay.global_position + bay.global_basis.orthonormalized() * Vector3(side * float(bay.get("drive_distance")), 0, 0)
			least = minf(least, SpawnPlanner.worst_distance_outside(end, bounds))
	far_ok = far_ok and least >= Config.SPAWN_MARGIN - 0.01
	_add(far_ok, "%s: customers and vehicles still appear out of sight with the camera at its farthest (%d%%: the nearest is %.1f m out)" % [label, ProfileManager.CAMERA_FAR, least])
	ProfileManager.settings[ProfileManager.CAMERA_KEY] = was
	for bay: Node3D in tree.get_nodes_in_group("vehicle_bays"):
		for side: float in [-1.0, 1.0]:
			# Unscaled: a bay that has just appeared is still popping in (main.gd's
			# elastic scale tween), which made this line pass or fail by timing.
			var p := bay.global_position + bay.global_basis.orthonormalized() * Vector3(side * float(bay.get("drive_distance")), 0, 0)
			var d := SpawnPlanner.worst_distance_outside(p, bounds)
			_add(d >= Config.SPAWN_MARGIN - 0.01, "%s: %s end x=%.0f is %.1f m out of sight (>= %.0f)" % [label, bay.name, p.x, d, Config.SPAWN_MARGIN])


# ---------------------------------------------------------------- play-test 20
## A tile's rectangle on the ground (world x, z).
func _tile_rect(t: PadTile) -> Rect2:
	var b := t.global_basis
	var half := Vector2(absf(b.x.x) * t.size.x + absf(b.z.x) * t.size.y, absf(b.x.z) * t.size.x + absf(b.z.z) * t.size.y) * 0.5
	var at := Vector2(t.global_position.x, t.global_position.z)
	return Rect2(at - half, half * 2.0)


func _nearest_in(r: Rect2, p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


func _segment_crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
			return true
	return false


## Play-test 20: an upgrades pad inside a building lies off the lines the
## farmer walks there: from each door to each tile (a counter's mat, a stall's,
## a shelf's drop zone...) and from tile to tile. It covers no other tile
## either. (The pad in the middle of the Seed Hut was walked over at every visit.)
func _check_upgrade_pad_lines() -> void:
	var tiles: Array = []
	for n: Node in _main.find_children("*", "", true, false):
		if n is PadTile and (n as PadTile).is_visible_in_tree():
			tiles.append(n)
	var hall: Node3D = _main.get_node_or_null("World/StandBuilding")
	var checked := 0
	for n: Node in _main.find_children("UpgradePad_*", "", true, false):
		var pad := n as UpgradePad
		if pad == null or pad.pays():
			continue
		# (play-test 26: a machine has no inside; the Stone Mill's pad, which
		# opens its panel, lies on the grass beside it: tests/playtest22_tests.gd)
		if pad.station() != null and pad.station().building() is ProcessingBuilding:
			continue
		var at := Vector2(pad.global_position.x, pad.global_position.z)
		var own := Rect2(at - PadTile.STANDARD * 0.5, PadTile.STANDARD)
		# The room around it and that room's doors.
		var room := Rect2()
		var doors: Array = []
		for o: Node in _main.get_tree().get_nodes_in_group("interiors"):
			var ib := o as InteriorBuilding
			if ib == null or not ib.on_floor(pad.global_position):
				continue
			var c := Vector2(ib.global_position.x, ib.global_position.z)
			room = Rect2(c - ib.size * 0.5, ib.size)
			if ib.door_width > 0.0:
				doors.append(c + Vector2(ib.door_x, ib.size.y * 0.5))
			if ib.east_door_width > 0.0:
				doors.append(c + Vector2(ib.size.x * 0.5, ib.east_door_z))
			if ib.north_door_width > 0.0:
				doors.append(c + Vector2(ib.north_door_x, -ib.size.y * 0.5))
		if room.size == Vector2.ZERO and hall != null:
			var hc := Vector2(hall.global_position.x, hall.global_position.z)
			room = Rect2(hc + Vector2(StageBuilding.HALL_W, StageBuilding.HALL_N), Vector2(StageBuilding.HALL_E - StageBuilding.HALL_W, StageBuilding.HALL_S - StageBuilding.HALL_N))
			for d: Array in StageBuilding.DOORS:
				var mid := (float(d[1]) + float(d[2])) * 0.5
				match String(d[0]):
					"s": doors.append(hc + Vector2(mid, StageBuilding.HALL_S))
					"n": doors.append(hc + Vector2(mid, StageBuilding.HALL_N))
					"w": doors.append(hc + Vector2(StageBuilding.HALL_W, mid))
					"e": doors.append(hc + Vector2(StageBuilding.HALL_E, mid))
		var title := String(pad.name)
		if not room.has_point(at):
			_add(false, "%s lies in no room" % title)
			continue
		checked += 1
		var rects: Array = []
		var covered: Array = []
		for t: PadTile in tiles:
			if pad.is_ancestor_of(t):
				continue
			var r := _tile_rect(t)
			# (a tile out in the yard is reached round the wall, not through it)
			if not room.has_point(r.get_center()):
				continue
			rects.append(r)
			if r.grow(-0.05).intersects(own):
				covered.append(String(_main.get_path_to(t)))
		_add(covered.is_empty(), "%s covers no other tile%s" % [title, "" if covered.is_empty() else ": " + ", ".join(covered)])
		# (10 cm of its rim does not count: a line may graze a corner)
		var core := own.grow(-0.1)
		var crossed := 0
		var worst := ""
		for r: Rect2 in rects:
			for d: Vector2 in doors:
				if _segment_crosses(core, d, _nearest_in(r, d)):
					crossed += 1
					worst = "a door at (%.1f, %.1f) to the tile at (%.1f, %.1f)" % [d.x, d.y, r.get_center().x, r.get_center().y]
			for r2: Rect2 in rects:
				if r2 == r:
					continue
				var a := _nearest_in(r, r2.get_center())
				var b := _nearest_in(r2, a)
				a = _nearest_in(r, b)
				if _segment_crosses(core, a, b):
					crossed += 1
					worst = "the tiles at (%.1f, %.1f) and (%.1f, %.1f)" % [r.get_center().x, r.get_center().y, r2.get_center().x, r2.get_center().y]
		_add(crossed == 0, "%s lies off the walking lines of its room (%d doors, %d tiles)%s" % [title, doors.size(), rects.size(),
			"" if crossed == 0 else ": %d lines cross it, such as %s" % [crossed, worst]])
		# Against a wall, not out in the room.
		var to_wall := minf(minf(own.position.x - room.position.x, room.end.x - own.end.x), minf(own.position.y - room.position.y, room.end.y - own.end.y))
		if rects.size() > 0:
			_add(to_wall < 0.6 or title == "UpgradePad_Stand", "%s lies by a wall (%.2f m from it)" % [title, to_wall])
	_add(checked >= 5, "%d upgrades pads inside buildings were measured" % checked)


# ---------------------------------------------------------------- invisible walls
## After play-test 20: the Farmhouse's works blocked a patch of its garden,
## beside the bin, before anything stood there (a body the size of the
## finished works). Every solid body must have something drawn in it: at
## least WALL_VERTICES vertices of the visible meshes within WALL_MARGIN.
const WALL_VERTICES := 8
const WALL_MARGIN := 0.25

func _check_invisible_walls(label: String) -> void:
	# Every vertex of every visible mesh, in 1 m cells.
	var cells := {}
	for node in _main.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null or m.transparency >= 0.99:
			continue
		var gt := m.global_transform
		for surface in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(surface)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = gt * v
				if w.y <= 0.15:
					continue      # the ground, a pad's tile
				var key := Vector2i(floori(w.x), floori(w.z))
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append(w)
	var checked := 0
	var bare: Array = []
	for node in _main.find_children("*", "CollisionShape3D", true, false):
		var c := node as CollisionShape3D
		var body := c.get_parent() as CollisionObject3D
		if body == null or c.disabled or c.shape == null or body is Area3D or body is CharacterBody3D or (body.collision_layer & 1) == 0:
			continue
		var half := Vector3.ZERO
		if c.shape is BoxShape3D:
			half = (c.shape as BoxShape3D).size * 0.5
		elif c.shape is CylinderShape3D:
			half = Vector3((c.shape as CylinderShape3D).radius, (c.shape as CylinderShape3D).height * 0.5, (c.shape as CylinderShape3D).radius)
		elif c.shape is SphereShape3D:
			half = Vector3.ONE * (c.shape as SphereShape3D).radius
		elif c.shape is CapsuleShape3D:
			half = Vector3((c.shape as CapsuleShape3D).radius, (c.shape as CapsuleShape3D).height * 0.5, (c.shape as CapsuleShape3D).radius)
		else:
			continue
		var box: AABB = c.global_transform * AABB(-half, half * 2.0)
		if box.end.y < 0.3:
			continue      # the floor
		checked += 1
		var inv := c.global_transform.affine_inverse()
		var found := 0
		for cx in range(floori(box.position.x - WALL_MARGIN), floori(box.end.x + WALL_MARGIN) + 1):
			for cz in range(floori(box.position.z - WALL_MARGIN), floori(box.end.z + WALL_MARGIN) + 1):
				if found >= WALL_VERTICES or not cells.has(Vector2i(cx, cz)):
					continue
				for w: Vector3 in (cells[Vector2i(cx, cz)] as Array):
					var l := inv * w
					if absf(l.x) <= half.x + WALL_MARGIN and absf(l.y) <= half.y + WALL_MARGIN and absf(l.z) <= half.z + WALL_MARGIN:
						found += 1
						if found >= WALL_VERTICES:
							break
		if found < WALL_VERTICES:
			bare.append("%s at (%.1f, %.1f), %.1f x %.1f m" % [_main.get_path_to(body), box.get_center().x, box.get_center().z, box.size.x, box.size.z])
	_add(bare.is_empty() and checked > 50, "nothing solid is invisible (%s): %d bodies checked%s" % [label, checked, "" if bare.is_empty() else "; nothing is drawn in " + ", ".join(bare)])
