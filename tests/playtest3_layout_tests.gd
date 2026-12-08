extends RefCounted
## Play-test 3 layout: one fenced farmland with the five plots side by side,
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
const PLOTS := [["CarrotField1", ""], ["WheatField1", "GateGoldenAcres"], ["TomatoField1", "GateRedRows"],
	["PumpkinField1", "GatePumpkinHollow"], ["StrawberryField1", "GateBerryHill"]]
const OUTPUTS := {
	"World/Buildings/StoneMill/Out_flour": "pallet", "World/Buildings/SauceKitchen/Out_sauce": "table",
	"World/Buildings/Bakery/Out_bread": "table", "World/Buildings/Bakery/Out_cake": "table", "World/Buildings/JamCottage/Out_jam": "table",
	"World/Buildings/Sawmill/Out_plank": "pallet", "World/Buildings/Kiln/Out_brick": "pallet", "World/Buildings/HayBaler/Out_hay": "pallet",
	"World/Buildings/Dairy/Out_cheese": "table", "World/Buildings/EggPacker/Out_carton": "table", "World/Buildings/Loom/Out_cloth": "basket",
	"World/Pens/ChickenPen/Product": "crate", "World/Pens/CowPen/Product": "cooler", "World/Pens/PigPen/Product": "crate",
	"World/Pens/SheepPen/Product": "basket", "World/Bins/BinHome/Scraps": "crate",
}
const DISPLAYS := {
	"carrot": "crates", "tomato": "crates", "pumpkin": "crates", "strawberry": "punnets", "wheat": "sacks", "flour": "sacks",
	"bread": "bread_rack", "pie": "bakery_table", "cake": "bakery_table", "sauce": "dresser", "jam": "dresser",
	"truffle": "deli_case", "egg": "chill", "carton": "chill", "milk": "chill", "cheese": "chill", "wool": "fabric_table", "cloth": "fabric_table",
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
	var in_block := true
	var outwards := true
	var level := true
	var last_d := -1.0
	var carrot := _field("CarrotField1")
	var z0 := carrot.global_position.z
	for p: Array in PLOTS:
		var f := _field(p[0])
		var r := Rect2(f.global_position.x - f.cols * 0.5, f.global_position.z - f.rows * 0.5, f.cols, f.rows)
		in_block = in_block and block.encloses(r)
		# Each plot in unlock order lies as far from the carrot plot as the last, or further.
		var dist := absf(f.global_position.x - carrot.global_position.x)
		outwards = outwards and dist >= last_d - 0.01
		level = level and absf(f.global_position.z - z0) < 1.0
		last_d = dist
	t.check(in_block and ground.bed_rects.size() == 5, "the five plots lie in one fenced farmland (%s)" % block)
	t.check(outwards and level, "side by side in one row, growing outwards from the carrot plot: wheat and tomato next to it, then pumpkin and strawberry")
	var till := (t._node("World/FarmStand") as FarmStand).checkout as Node3D
	var line := absf(till.global_position.x - carrot.global_position.x)
	var reach := Vector2(till.global_position.x - carrot.global_position.x, till.global_position.z - carrot.global_position.z).length()
	t.check(line < 1.0 and reach < 13.0, "the carrot plot is straight north of the hall's till (%.1f m)" % reach)
	var gaps_ok := true
	for i in range(1, ground.bed_rects.size()):
		var gap := ground.bed_rects[i].position.x - ground.bed_rects[i - 1].end.x
		gaps_ok = gaps_ok and gap > 0.5 and gap < 2.0
	t.check(gaps_ok, "a farm track runs between neighbouring beds")
	# Each locked plot opens with its own gate, in the old order and at the old prices.
	var costs: Array = []
	var own_gate := true
	for i in range(1, PLOTS.size()):
		var gate := t._node("World/Zones/" + String(PLOTS[i][1])) as ZoneGate
		var f := _field(PLOTS[i][0])
		own_gate = own_gate and gate.zone_rect.has_point(Vector2(f.global_position.x, f.global_position.z)) and not gate.is_open
		var uid := StringName("gate_" + String(PLOTS[i][1]).trim_prefix("Gate").to_snake_case())
		costs.append(GameState.unlocks[uid].money_cost)
	t.check(own_gate, "every plot but the carrots waits behind its own gate")
	var rising := true
	for i in range(1, costs.size()):
		rising = rising and int(costs[i]) > int(costs[i - 1])
	t.check(rising, "they unlock in the old order, each dearer than the last %s" % [costs])
	var open := true
	for g: ZoneGate in t.get_tree().get_nodes_in_group("zone_gates"):
		open = open and not g.zone_rect.has_point(Vector2(carrot.global_position.x, carrot.global_position.z))
	t.check(open, "the carrot plot is open from the start")
	# The workshops stand in a row behind the plots; the Windmill next to the Stone Mill.
	var mill := t._node("World/Buildings/StoneMill") as Node3D
	var wind := t._node("World/Sites/SiteWindmill") as Node3D
	var d := Vector2(mill.global_position.x - wind.global_position.x, mill.global_position.z - wind.global_position.z)
	t.check(d.length() < 7.0 and absf(d.y) < 1.0, "the Windmill stands right next to the Stone Mill (%.1f m)" % d.length())
	var row_ok := true
	for b: String in ["StoneMill", "SauceKitchen", "Bakery", "JamCottage"]:
		var n := t._node("World/Buildings/" + b) as Node3D
		row_ok = row_ok and n.global_position.z < block.position.y
	t.check(row_ok, "the workshops are in their own row behind the farmland")


func _farmhouse() -> void:
	print("\n[play-test 3] the Farmhouse starts as a cottage")
	await t._fresh(1.0)
	var site := t._node("World/Sites/SiteFarmhouse") as RestorationSite
	var look := site.get_node_or_null("StartLook") as Node3D
	t.check(site.start_model == "cottage" and look != null and look.visible, "a small lived-in cottage stands there from the start")
	# The grey ruin is gone: what is left to clear is a tidy pile, not a broken house.
	var grey := 0
	for part: Dictionary in site._ruin_parts():
		var c: Color = part["c"]
		if absf(c.r - c.g) < 0.03 and absf(c.g - c.b) < 0.06 and (part["p"] as Vector3).y > 0.5:
			grey += 1
	t.check(grey == 0 and site._ruin_parts().size() < 12, "no grey ruin around it (%d grey wall pieces)" % grey)
	var stages := t._node("World/FarmhouseStages") as StageBuilding
	t.check(stages.stage_name() == "Cottage", "it is called a cottage, not a ruin")
	GameState.complete_restoration(&"farmhouse")
	site._refresh()
	site._rebuild_visuals()
	await t._sim(0.2)
	t.check(not look.visible and stages.stage_name() == "Farmhouse", "the restored Farmhouse replaces the cottage")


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
		var segs: Array = g.leaf_segments()
		g.scale = was
		for seg: Array in segs:
			for k in 6:
				var at: Vector3 = (seg[0] as Vector3).lerp(seg[1], 0.1 + k * 0.16)
				var q := PhysicsShapeQueryParameters3D.new()
				var s := SphereShape3D.new()
				s.radius = 0.07
				q.shape = s
				q.transform = Transform3D(Basis(), Vector3(at.x, 0.67, at.z))
				q.collision_mask = 1
				for h: Dictionary in space.intersect_shape(q, 4):
					hits.append("%s -> %s" % [g.name, (h["collider"] as Node).get_parent().name])
	t.check(open_gates == 8 and hits.is_empty(), "open gates swing clear of every fence (%d gates) %s" % [open_gates, hits])
	# The market hall: room between the displays, and furniture that fits the product.
	var shelves: Array = t._main.find_children("Shelf*", "Shelf", true, false)
	var stand := t._node("World/FarmStand") as Node3D
	var gap := INF
	var rows := {}
	var wrong: Array = []
	for a: Shelf in shelves:
		var la := stand.to_local(a.global_position)
		rows[snappedf(la.z, 0.1)] = true
		for b: Shelf in shelves:
			var lb := stand.to_local(b.global_position)
			if a != b and absf(la.z - lb.z) < 0.5:
				gap = minf(gap, absf(la.x - lb.x) - 1.9)
		if a.display != String(DISPLAYS.get(String(a.item.id), "")) or not is_equal_approx(a.base_height, Furniture.top(a.display)):
			wrong.append("%s on %s" % [a.item.id, a.display])
	var zs: Array = rows.keys()
	zs.sort()
	var row_gap := INF
	for i in range(1, zs.size()):
		row_gap = minf(row_gap, float(zs[i]) - float(zs[i - 1]))
	t.check(shelves.size() == 18 and gap >= MIN_DISPLAY_GAP and row_gap >= MIN_ROW_GAP,
		"18 displays with %.1f m between their ends (>= %.1f) and rows %.1f m apart (>= %.1f)" % [gap, MIN_DISPLAY_GAP, row_gap, MIN_ROW_GAP])
	t.check(wrong.is_empty(), "every display suits its product: crates, sacks, racks, chill cabinets... %s" % [wrong])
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
	for i in 7:
		G.buy_upgrade(&"stand_level")
	for id: StringName in [&"stand_stall", &"stand_shop"]:
		G.unlock(id)
	await t._sim(1.8)      # the walls drop in piece by piece, then the roof
	var look := t._node("World/StandBuilding") as StageBuilding
	var roof := look.find_child("Roof", true, false) as GeometryInstance3D
	t.check(roof != null and look.find_child("GlassRoof", true, false) == null, "the Farm Shop has a real roof (no glass)")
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
	roof = look.find_child("Roof", true, false) as GeometryInstance3D
	t.check(roof != null and roof.visible and look.find_child("GlassRoof", true, false) == null, "the Country Store's roof is solid too")
