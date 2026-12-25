extends RefCounted
## Play-test 18: gates are pushed open, the way the walker is going, and swing
## shut on their spring (they opened by themselves, always to one side); the
## Old Barn is red boards again; the hórreo is on the home screen's farm and
## in the loading picture; arms bend at the elbow (a runner's arms, a load
## held by its straps); pad tiles are bigger than what is printed on them;
## drop zones (the Farm Stand's above all) are a painted outline.
## Called by tests/v5_tests.gd (also with --v5); `--p18` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _gates()
	await _screens()
	_arms()
	await _pads()


func _gates() -> void:
	print("\n[play-test 18] a gate is pushed open, the way one walks")
	await t._fresh(1.0)
	var gate := t._node("World/Zones/GateWoodlot") as ZoneGate
	GameState.unlock(&"gate_woodlot")
	await t._sim(3.0)
	t.check(gate.is_open and absf(gate.leaf_angle()) < 0.05, "an open zone's gate hangs shut (%.2f)" % gate.leaf_angle())
	t._teleport(gate.to_global(Vector3(0, 0, 1.3)))
	await t._sim(0.5)
	t.check(absf(gate.leaf_angle()) < 0.05, "standing a step away does not open it")
	t._teleport(gate.to_global(Vector3(0, 0, 0.45)))
	await t._sim(0.1)
	var part := gate.leaf_angle()
	t._teleport(gate.to_global(Vector3(0, 0, -0.3)))
	await t._sim(0.3)
	var full := gate.leaf_angle()
	t.check(part < -0.02 and part > -1.2 and full < -1.3, "walking into it from one side pushes the leaves away, further the further one walks (%.2f, then %.2f)" % [part, full])
	t._teleport(gate.to_global(Vector3(0, 0, -1.2)))
	await t._sim(0.3)
	t.check(gate.leaf_angle() < -1.3, "they are held until the walker is past their tips")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.25)
	var back := gate.leaf_angle()
	var crossed := false
	for i in 30:
		await t._sim(0.1)
		crossed = crossed or gate.leaf_angle() > 0.03
	t.check(back > -1.5 and crossed and absf(gate.leaf_angle()) < 0.05, "then they swing back through shut and come to rest (%.2f)" % gate.leaf_angle())
	t._teleport(gate.to_global(Vector3(0, 0, -0.5)))
	await t._sim(0.05)
	t._teleport(gate.to_global(Vector3(0, 0, 0.3)))
	await t._sim(0.3)
	t.check(gate.leaf_angle() > 1.3, "from the other side they swing the other way (%.2f)" % gate.leaf_angle())
	t.check((gate.get("_body") as StaticBody3D).collision_layer == 0, "the gate never blocks the way")
	t._teleport(Vector3(0, 0, 14))
	var tight := 0
	for g: ZoneGate in t.get_tree().get_nodes_in_group("zone_gates"):
		if g.tight != 0.0:
			tight += 1
			t.check(g.limit(g.tight) < ZoneGate.SQUARE and is_equal_approx(g.limit(-g.tight), ZoneGate.SQUARE),
				"%s: where a fence stands near, the leaves stop short of square" % g.name)
	t.check(tight >= 1, "the generator marks the gates with a fence at one side (%d)" % tight)


func _screens() -> void:
	print("\n[play-test 18] the Old Barn's ruin is no stone ruin; the hórreo is on the home and loading screens")
	t.check(not RestorationSite.STONE_RUINS.has("old_barn"), "the Old Barn's ruin is not a stone one")
	var sc: Node3D = (load(GameState.world_data.showcase_scene) as PackedScene).instantiate()
	t.add_child(sc)
	await t.get_tree().process_frame
	var horreo := sc.get_node_or_null("Horreo") as Node3D
	var spot: Vector3 = (sc.get_script() as Script).get_script_constant_map()["HORREO_SPOT"]
	t.check(horreo != null and horreo.position.distance_to(spot) < 0.01 and Vector2(spot.x, spot.z).length() < 7.0,
		"the home screen's farm has a hórreo near the middle of the orbit")
	# Clear of the paths and of the helpers' rounds.
	var paths: Array = (sc.get_script() as Script).get_script_constant_map()["PATHS"]
	var foot := Rect2(spot.x - 1.3, spot.z - 2.0, 2.6, 4.0)
	var clear := true
	for p: Rect2 in paths:
		clear = clear and not foot.intersects(p)
	for w: Dictionary in sc.get("_walkers"):
		var path: Array = w["path"]
		for i in path.size():
			var a: Vector3 = path[i]
			var b: Vector3 = path[(i + 1) % path.size()]
			for k in 21:
				var q := a.lerp(b, k / 20.0)
				clear = clear and not foot.has_point(Vector2(q.x, q.z))
	t.check(clear, "it stands on no path and nobody walks through it")
	sc.queue_free()
	var img := (load(LoadingScreen.BACKGROUND) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var k := img.get_width() / 1536.0
	var roof := img.get_pixel(int(1005 * k), int(718 * k))
	var slat := img.get_pixel(int(1040 * k), int(800 * k))
	var barn := img.get_pixel(int(520 * k), int(650 * k))
	t.check(roof.r > 0.6 and roof.g < 0.55 and roof.b < 0.4 and slat.r > slat.b * 1.5 and slat.r < 0.75,
		"the loading picture has a hórreo right of the path: a tiled roof over slats (%s, %s)" % [roof.to_html(false), slat.to_html(false)])
	# (play-test 24: the picture's barn is of concrete blocks, as in the game)
	t.check(absf(barn.r - barn.b) < 0.12 and barn.r > 0.55 and barn.g > 0.55, "beside the barn of grey blocks (%s)" % barn.to_html(false))


func _arms() -> void:
	print("\n[play-test 18] arms bend at the elbow")
	var rig := CharacterRig.new()
	t.add_child(rig)
	rig.apply(AppearanceData.preset(0))
	t.check(rig.elbow_l != null and rig.elbow_r != null and rig.hand_slot.get_parent().get_parent() == rig.elbow_r
		and rig.elbow_l.find_children("*", "MeshInstance3D", true, false).size() > 0 and rig.arm_l.get_node("Sleeve").get_child_count() > 0,
		"each arm is an upper arm and a forearm on an elbow; the hand is on the forearm")
	var lo := INF
	var hi := 0.0
	var wide := 0.0
	var fore := 0.0
	var aft := 0.0
	for i in 60:
		rig.animate(0.03, 1.0)
		lo = minf(lo, -rig.elbow_l.rotation.x)
		hi = maxf(hi, -rig.elbow_l.rotation.x)
		wide = maxf(wide, absf(rig.arm_l.rotation.z))
		fore = minf(fore, rig.arm_l.rotation.x)
		aft = maxf(aft, rig.arm_l.rotation.x)
	t.check(lo > 0.8 and hi < 1.9 and hi - lo > 0.3, "running, the elbows stay bent near a right angle and pump (%.2f to %.2f)" % [lo, hi])
	t.check(wide < 0.2 and fore < -0.5 and aft > 0.6, "the arms swing from the shoulder, close to the body (%.2f to %.2f, %.2f out)" % [fore, aft, wide])
	var same := true
	for i in 30:
		rig.animate(0.03, 1.0)
		# An arm is forward while the leg on its side is back.
		if absf(rig.leg_l.rotation.x) > 0.3:
			same = same and signf(rig.arm_l.rotation.x) != signf(rig.leg_l.rotation.x - 0.0) or absf(rig.arm_l.rotation.x - 0.1) < 0.25
	t.check(same, "each arm swings against the leg on its side")
	var walk := 0.0
	for i in 60:
		rig.animate(0.03, 0.3)
		walk = maxf(walk, -rig.elbow_l.rotation.x)
	t.check(walk < 0.8 and walk > 0.1, "walking, they hang loose, a little bent (%.2f)" % walk)
	for i in 40:
		rig.animate(0.05, 0.0)
	t.check(-rig.elbow_l.rotation.x < 0.25 and absf(rig.arm_l.rotation.x) < 0.2, "standing, the arms hang down")
	var held := INF
	var up := 0.0
	for i in 40:
		rig.animate(0.05, 1.0, CharacterRig.Carry.STACK)
		if i > 15:
			held = minf(held, minf(-rig.elbow_l.rotation.x, -rig.elbow_r.rotation.x))
			up = minf(up, minf(rig.arm_l.rotation.x, rig.arm_r.rotation.x))
	t.check(held > 1.8 and up > -0.3, "carrying a load, the hands hold its straps at the chest: elbows bent (%.2f), arms never up (%.2f)" % [held, up])
	rig.play(&"chop")
	for i in 6:
		rig.animate(0.05, 0.0)
	t.check(rig.arm_r.rotation.x < -1.0, "tool actions still swing the whole arm (%.2f)" % rig.arm_r.rotation.x)
	rig.queue_free()


func _pads() -> void:
	print("\n[play-test 18] roomier tiles; drop zones are a painted outline")
	await t._fresh(1.0)
	GameState.unlock(&"block_1")
	GameState.unlock(&"seeds_corn")
	await t._sim(0.6)
	t.check(PadTile.SIDE >= PadTile.CONTENT + 0.2 and PadTile.SIDE <= 2.0, "a tile is a little bigger than what is printed on it (%.2f m for %.2f)" % [PadTile.SIDE, PadTile.CONTENT])
	var checked := 0
	var tight: Array = []
	for tile: PadTile in t.get_tree().root.find_children("Tile", "PadTile", true, false):
		if tile.style == "drop" or not tile.is_visible_in_tree():
			continue
		var icon := tile.find_child("Icon", true, false) as Sprite3D
		var cap := tile.find_child("Caption", true, false) as Label3D
		if icon == null or not icon.visible or cap == null or not cap.visible:
			continue
		checked += 1
		# On screen the tile is seen corner-on: what is printed must fit the
		# diamond, so its reach up, down and sideways from the middle is
		# measured against the face's half-diagonal.
		var half_diag := (PadTile.SIDE * 0.5 - PadTile.INSET) * sqrt(2.0)
		var up := tile.screen_up()
		var icon_h := icon.pixel_size * icon.texture.get_height()
		var icon_w := icon.pixel_size * icon.texture.get_width()
		var icon_up := icon.position.dot(up)
		var top := icon_up + icon_h * 0.5 + icon_w * 0.25
		var cap_down := -cap.position.dot(up)
		var line_h := cap.pixel_size * 64.0
		var cap_icon := tile.find_child("CaptionIcon", true, false) as Sprite3D
		var cap_w := float(cap.text.length()) * 32.0 * cap.pixel_size + (line_h * 1.3 if cap_icon != null and cap_icon.visible else 0.0)
		var bottom := cap_down + line_h * 0.36 + cap_w * 0.5
		if tile.caption_lines() == 2:
			# (play-test 24: what a pad waits for, on two lines: the label's
			# place is the middle of the two, and each line has its own width)
			var rows := cap.text.split("\n")
			var pitch := PadTile.WRAP_PITCH * cap.pixel_size
			bottom = maxf(cap_down - pitch * 0.5 + line_h * 0.36 + rows[0].length() * 16.0 * cap.pixel_size,
				cap_down + pitch * 0.5 + line_h * 0.36 + rows[1].length() * 16.0 * cap.pixel_size)
			cap_down -= pitch * 0.5
		if top > half_diag - 0.08 or bottom > half_diag - 0.08 or icon_up - icon_h * 0.4 < -(cap_down - line_h * 0.4):
			tight.append("%s: top %.2f, bottom %.2f of %.2f" % [tile.get_parent().get_parent().name, top, bottom, half_diag])
	t.check(checked >= 3 and tight.is_empty(), "the icon and the price keep clear of the rim (%d tiles) %s" % [checked, tight])
	var drops := 0
	var plain := 0
	for tile: PadTile in t.get_tree().root.find_children("Tile", "PadTile", true, false):
		if tile.style == "drop":
			drops += 1
			if tile.find_child("Line", true, false) is MeshInstance3D and tile.find_child("Wash", true, false) is MeshInstance3D:
				plain += 1
	t.check(drops >= 2 and plain == drops, "every drop zone is an outline with a faint wash inside (%d)" % drops)
	var stand := t._node("World/FarmStand") as FarmStand
	var serve := stand.checkout.get_node_or_null("ServeZone") as PadTile
	t.check(serve != null and serve.style == "drop" and serve.size == Checkout.ZONE, "the till's zone is one of them (it was a milky band)")
	var shelf: Shelf = null
	for s: Node in t._main.find_children("Shelf*", "Shelf", true, false):
		if (s as Node3D).is_visible_in_tree():
			shelf = s as Shelf
			break
	var zone: TransferZone = null
	if shelf != null:
		for z: Node in shelf.find_children("*", "TransferZone", true, false):
			zone = z as TransferZone
	var zt := zone.get("_tile") as PadTile if zone != null else null
	t.check(zt != null and not zt.is_lit(), "a shelf's zone is faint while nobody is in it")
	if zone != null and zt != null:
		t._teleport(zone.global_position)
		await t._sim(0.4)
		t.check(zt.is_lit(), "and lights up under the farmer")
		t._teleport(Vector3(0, 0, 14))
		await t._sim(0.4)
		t.check(not zt.is_lit(), "and fades when they leave")
