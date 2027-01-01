extends RefCounted
## Play-test 3 layout: one fenced farmland (play-test 4: ten farm blocks),
## the workshop row behind it (the Windmill next to the Stone Mill), gates
## that never cross a fence, a bigger market hall with furniture that suits
## each product and a roof that fades while the farmer is inside, output piles
## on fitting furniture, and a Farmhouse that starts as a lived-in cottage.
## Called by v5_tests (also with --v5).

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)

## Displays in a row leave at least this much room between their ends.
const MIN_DISPLAY_GAP := 1.2
## The rows of displays are at least this far apart (aisles in between).
const MIN_ROW_GAP := 3.0
const OUTPUTS := {
	"World/Buildings/StoneMill/Out_flour": "pallet", "World/Buildings/SauceKitchen/Out_sauce": "table",
	"World/Buildings/Bakery/Out_bread": "table", "World/Buildings/Bakery/Out_cake": "table", "World/Buildings/CaldoPot/Out_caldo": "table",
	"World/Buildings/Sawmill/Out_plank": "pallet", "World/Buildings/Kiln/Out_brick": "pallet", "World/Buildings/HayBaler/Out_hay": "pallet",
	"World/Buildings/Dairy/Out_cheese": "table", "World/Buildings/Loom/Out_cloth": "basket",
	"World/Pens/ChickenPen/Product": "crate", "World/Pens/CowPen/Product": "cooler", "World/Pens/PigPen/Product": "crate",
	"World/Pens/SheepPen/Product": "basket", "World/Bins/BinFarmEast/Scraps": "crate",
}
const DISPLAYS := {
	"carrot": "crates", "tomato": "crates", "potato": "crates", "kale": "punnets", "corn": "sacks", "flour": "sacks",
	"bread": "bread_rack", "empanada": "bakery_table", "cake": "bakery_table", "sauce": "dresser", "caldo": "dresser",
	"truffle": "deli_case", "egg": "chill", "milk": "chill", "cheese": "chill", "wool": "fabric_table", "cloth": "fabric_table",
}


func run(runner: Node) -> void:
	t = runner
	await _farmland()
	await _farmhouse()
	await _everything_open()
	await _roof()


func _field(n: String) -> Field:
	return t._node("World/Fields/" + n) as Field


func _farmland() -> void:
	print("\n[play-test 3] one farmland, plots side by side")
	await t._fresh(1.0)
	var ground := t._node("World/Ground") as Ground
	var block: Rect2 = ground.farmland_rect
	# Play-test 4: ten blocks of 3x3 in two rows of five, Block1 in the middle of the south row.
	var in_block := true
	var rows := {}
	for f: Field in t.get_tree().get_nodes_in_group("fields"):
		var n := float(Field.SIZE)
		in_block = in_block and block.encloses(Rect2(f.global_position.x - n * 0.5, f.global_position.z - n * 0.5, n, n))
		var key := snappedf(f.global_position.z, 0.1)
		rows[key] = int(rows.get(key, 0)) + 1
	t.check(in_block and t.get_tree().get_nodes_in_group("fields").size() == 10, "ten farm blocks lie in one farmland (%s)" % block)
	t.check(rows.size() == 2 and rows.values().all(func(c: int) -> bool: return c == 5), "in two rows of five (%s)" % str(rows))
	var carrot := _field("Block1")
	var till := (t._node("World/FarmStand") as FarmStand).checkout as Node3D
	var line := absf(till.global_position.x - carrot.global_position.x)
	var reach := Vector2(till.global_position.x - carrot.global_position.x, till.global_position.z - carrot.global_position.z).length()
	t.check(line < 1.0 and reach < 13.0, "Farm Block 1 is straight north of the hall's till (%.1f m)" % reach)
	var costs: Array = []
	for k in range(2, 11):
		costs.append(GameState.unlocks[StringName("block_%d" % k)].money_cost)
	var rising := true
	for i in range(1, costs.size()):
		rising = rising and int(costs[i]) >= int(costs[i - 1])
	t.check(rising, "blocks 2 to 10 are bought in order, none cheaper than the last %s" % [costs])
	var open := true
	for g: ZoneGate in t.get_tree().get_nodes_in_group("zone_gates"):
		open = open and not g.zone_rect.has_point(Vector2(carrot.global_position.x, carrot.global_position.z))
	t.check(open and t.get_tree().get_nodes_in_group("fields").filter(func(f: Node3D) -> bool: return f.is_visible_in_tree()).size() == 1,
		"only Farm Block 1 is open at the start, with no gates in the farmland")
	# Play-test 5: tall grass grows behind the plots, either side of the Old Windmill;
	# the Caldo Pot keeps its place there.
	var wind := t._node("World/Sites/SiteWindmill") as Node3D
	var grass := t._node("World/Gather/TallGrass") as GatherArea
	var west := 0
	var east := 0
	var behind := true
	for p: Vector2 in grass.points:
		var g := grass.to_global(Vector3(p.x, 0, p.y))
		behind = behind and g.z < block.position.y
		if g.x < wind.global_position.x:
			west += 1
		else:
			east += 1
	# Play-test 6: the Seed Hut stands on the western patch; the eastern one stays.
	t.check(behind and west == 0 and east > 15, "tall grass grows behind the farmland, east of the Cruceiro (%d tufts)" % east)
	# Play-test 7: the Caldo Pot's stove stands in the Farmhouse's Caldo Room.
	t.check((t._node("World/Buildings/CaldoRoom") as InteriorBuilding).contains((t._node("World/Buildings/CaldoPot") as Node3D).global_position), "the Caldo Pot stands in the Farmhouse's Caldo Room")


func _farmhouse() -> void:
	print("\n[play-test 3] the Farmhouse is lived in from the start")
	await t._fresh(1.0)
	# Play-test 5: the house is a long granite building to walk into; its
	# restoration is roof works in the garden, not a ruin to clear.
	var site := t._node("World/Sites/SiteFarmhouse") as RestorationSite
	var house := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	t.check(house.is_visible_in_tree() and house.style == "farmhouse" and int(house.call("_house_state")) == 0, "the old house stands from the start, under its patched roof")
	var grey := 0
	for part: Dictionary in site._ruin_parts():
		var c: Color = part["c"]
		if absf(c.r - c.g) < 0.03 and absf(c.g - c.b) < 0.06 and (part["p"] as Vector3).y > 0.5:
			grey += 1
	t.check(grey == 0 and site._ruin_parts().size() < 12, "no grey ruin around it (%d grey wall pieces)" % grey)
	var stages := t._node("World/FarmhouseStages") as StageBuilding
	t.check(stages.stage_name() == "Old Farmhouse", "it is called the Old Farmhouse, not a ruin")
	GameState.complete_restoration(&"farmhouse")
	site._refresh()
	site._rebuild_visuals()
	await t._sim(0.2)
	t.check(int(house.call("_house_state")) == 1 and stages.stage_name() == "Farmhouse", "the restored Farmhouse has its new roof and upper floor")


func _everything_open() -> void:
	print("\n[play-test 3] fences, gates, displays and furniture")
	await t._fresh(1.0)
	var G := GameState
	for u in G.unlock_order:
		if u.kind != &"worker":
			G.unlock(u.id)
	for r in G.restoration_order:
		G.complete_restoration(r.id)
	await t._sim(1.5)
	# One post per spot: no two fence posts (or a fence post and a gate post) inside each other.
	var posts: Array[Vector3] = []
	for f: Fence in t._main.find_children("*", "Fence", true, false):
		if f.is_visible_in_tree():
			posts.append_array(f.post_points())
	for g: ZoneGate in t.get_tree().get_nodes_in_group("zone_gates"):
		# An opened plot's gate shrinks away with its fences; the others stand.
		var gone := g.is_open and g.get_node_or_null(g.plot_fences) != null
		if g.is_visible_in_tree() and not gone:
			posts.append(g.to_global(Vector3(-1.75, 0, 0)))
			posts.append(g.to_global(Vector3(1.75, 0, 0)))
	var doubled: Array = []
	for i in posts.size():
		for j in range(i + 1, posts.size()):
			if Vector2(posts[i].x - posts[j].x, posts[i].z - posts[j].z).length() < 0.15:
				doubled.append(Vector2(snappedf(posts[i].x, 0.01), snappedf(posts[i].z, 0.01)))
	t.check(doubled.is_empty() and posts.size() > 100, "no two posts stand inside each other (%d posts) %s" % [posts.size(), doubled])
	# Open gates: both leaves stand clear of every fence and building (a plot's
	# gate swings open before it shrinks away, so it is checked at full size).
	var space := (t._main as Node3D).get_world_3d().direct_space_state
	var hits: Array = []
	var open_gates := 0
	for g: ZoneGate in t.get_tree().get_nodes_in_group("zone_gates"):
		if not g.is_open:
			continue
		open_gates += 1
		var was := g.scale
		g.scale = Vector3.ONE
		# Play-test 18: a gate is pushed open either way.
		var segs: Array = g.leaf_segments(1.0)
		segs.append_array(g.leaf_segments(-1.0))
		g.scale = was
		# (Play-test 22: until Wooden Fences is bought a gate is one bed frame as
		# long as the gap. Onto the footbridge it folds back along the rail, which
		# ends at the gate's own post: it is looked at from 0.95 m out.)
		var from := 0.3 if g.single() else 0.1
		for seg: Array in segs:
			for k in 6:
				var at: Vector3 = (seg[0] as Vector3).lerp(seg[1], from + k * (0.9 - from) / 5.0)
				var q := PhysicsShapeQueryParameters3D.new()
				var s := SphereShape3D.new()
				s.radius = 0.07
				q.shape = s
				q.transform = Transform3D(Basis(), Vector3(at.x, 0.67, at.z))
				q.collision_mask = 1
				for h: Dictionary in space.intersect_shape(q, 4):
					hits.append("%s -> %s" % [g.name, (h["collider"] as Node).get_parent().name])
	t.check(open_gates == 5 and hits.is_empty(), "open gates swing clear of every fence (%d gates) %s" % [open_gates, hits])
	# The market hall: room between the displays, and furniture that fits the product.
	var shelves: Array = t._main.find_children("Shelf*", "Shelf", true, false)
	var stand := t._node("World/FarmStand") as Node3D
	var gap := INF
	var wall_gap := INF
	var units := 0
	var rows := {}
	var wrong: Array = []
	for a: Shelf in shelves:
		var la := stand.to_local(a.global_position)
		rows[snappedf(la.z, 0.1)] = true
		for b: Shelf in shelves:
			var lb := stand.to_local(b.global_position)
			if a != b and absf(la.z - lb.z) < 0.5:
				# Play-test 5: units against the back wall stand side by side
				# (nobody walks between them); tables on the floor keep an aisle.
				if a.wall_unit:
					wall_gap = minf(wall_gap, absf(la.x - lb.x) - 1.9)
				else:
					gap = minf(gap, absf(la.x - lb.x) - 1.9)
		var want := String(Furniture.WALL_KIND.get(a.item.id, "")) if a.wall_unit else String(DISPLAYS.get(String(a.item.id), ""))
		if a.wall_unit:
			units += 1
		if a.display != want or not is_equal_approx(a.base_height, Furniture.top(a.display)):
			wrong.append("%s on %s" % [a.item.id, a.display])
	var zs: Array = rows.keys()
	zs.sort()
	var row_gap := INF
	for i in range(1, zs.size()):
		row_gap = minf(row_gap, float(zs[i]) - float(zs[i - 1]))
	t.check(shelves.size() == 17 and gap >= MIN_DISPLAY_GAP and row_gap >= MIN_ROW_GAP,
		"17 displays with %.1f m between their ends (>= %.1f) and rows %.1f m apart (>= %.1f)" % [gap, MIN_DISPLAY_GAP, row_gap, MIN_ROW_GAP])
	t.check(units == 6 and wall_gap >= 0.6, "six of them are units against the back wall, %.2f m between their ends" % wall_gap)
	t.check(wrong.is_empty(), "every display suits its product: crates, sacks, racks, a fridge... %s" % [wrong])
	# Output piles.
	var bad: Array = []
	for path: String in OUTPUTS:
		var pile := t._node(path) as PileContainer
		if pile == null or String(pile.get_meta("furniture", "")) != OUTPUTS[path] or not is_equal_approx(pile.base_height, Furniture.top(OUTPUTS[path])) \
				or pile.get_node_or_null("Furniture") == null:
			bad.append("%s (%s)" % [path, pile.get_meta("furniture", "?") if pile != null else "missing"])
	var cash := (stand as FarmStand).cash_pad
	t.check(bad.is_empty() and String(cash.get_meta("furniture", "")) == "cash_table", "output piles stand on fitting furniture, the cash on a till table %s" % [bad])
	# Stacks sit on the furniture: the first item of a pile rests on its top.
	var on_top := true
	for path: String in OUTPUTS:
		var pile := t._node(path) as PileContainer
		if pile != null:
			on_top = on_top and is_equal_approx(pile.slot_position(0).y, Furniture.top(OUTPUTS[path]))
	t.check(on_top, "stacks start on the furniture's top")


func _roof() -> void:
	print("\n[play-test 3] the hall's roof")
	await t._fresh(1.0)
	var G := GameState
	G.add_money(1 << 30)
	# (play-test 26: the level goes as far as the stand's stage lets it; set here)
	G.upgrades["stand_level"] = 7
	G.invalidate_stats()
	for id: StringName in [&"stand_stall", &"stand_shop"]:
		G.unlock(id)
	await t._sim(1.8)      # the walls drop in piece by piece, then the roof
	var look := t._node("World/StandBuilding") as StageBuilding
	var roof := look.find_child("Roof", true, false) as GeometryInstance3D
	t.check(roof != null and look.find_child("GlassRoof", true, false) == null, "the Farm Shop has a real roof (glazed panes in a frame, not the old see-through glass)")
	t._teleport(look.global_position + Vector3(0, 0, 9.0))
	await t._sim(0.5)
	t.check(roof != null and roof.visible and not look.roof_hidden(), "from outside the roof covers the hall")
	t._teleport(look.global_position + Vector3(4.0, 0, -1.0))
	await t._sim(0.6)
	t.check(roof != null and look.roof_hidden() and not roof.visible, "with the farmer inside, the roof fades away")
	t._teleport(look.global_position + Vector3(0, 0, 9.0))
	await t._sim(0.6)
	t.check(roof != null and roof.visible and roof.transparency < 0.05, "and comes back when the farmer leaves")
	G.unlock(&"stand_store")
	await t._sim(1.8)
	await t._lapse_end()
	roof = look.find_child("Roof", true, false) as GeometryInstance3D
	t.check(roof != null and roof.visible and look.find_child("GlassRoof", true, false) == null, "the Country Store's roof is solid too")
