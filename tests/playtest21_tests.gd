extends RefCounted
## Play-test 21: the title in one colour and a "Main menu" button; the home
## screen shows the farmhouse, the hórreo, cows and crops; doors in the Barn
## yard's fence and a real door on the Workers Hut; a farm block is worked as
## one, standing in it (dig, scraps, seed), with a hoe, and trees and stone
## with an axe and a pickaxe; customers no longer arrive like clockwork; the
## boosters and the other texts that stayed in English are translated.
## Called by tests/v5_tests.gd (also with --v5); `--p21` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _title_and_menu()
	await _home()
	await _doors()
	await _block_work()
	await _tools()
	_customers()
	await _texts()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _title_and_menu() -> void:
	print("\n[play-test 21] the title is one colour; the pause menu says Main menu")
	var img := (UiKit.tex("logo_sign") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	# The letters' fill: cream everywhere, no gold (the last three were ffd23f).
	var gold := 0
	var cream := [0, 0]          # in the left and the right third of the word
	for y in range(100, 200, 2):
		for x in range(60, 660, 2):
			var p := img.get_pixel(x, y)
			if p.a < 0.9:
				continue
			if p.r > 0.9 and p.g > 0.72 and p.g < 0.9 and p.b < 0.45:
				gold += 1
			if p.r > 0.95 and p.g > 0.92 and p.b > 0.82:
				cream[0 if x < 360 else 1] += 1
	t.check(gold == 0 and cream[0] > 400 and cream[1] > 400, "every letter of the title is cream (%d gold pixels, %d and %d cream)" % [gold, cream[0], cream[1]])
	await t._fresh(1.0)
	var hud := _hud()
	hud.call("open_pause")
	await _wait(0.3)          # (the game is paused while the menu is open)
	var pause := hud.get("_pause") as Node
	var texts: Array = []
	for b in pause.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	t.check(texts.has("Main menu") and not texts.has("Save and go to home screen"), "the pause menu's last button says Main menu (%s)" % ", ".join(texts))
	pause.call("close")
	await _wait(0.3)
	t.get_tree().paused = false


## Waits real time (the game may be paused).
func _wait(seconds: float) -> void:
	await t.get_tree().create_timer(seconds, true, false, true).timeout


func _home() -> void:
	print("\n[play-test 21] the home screen: the farmhouse, the hórreo, cows and crops")
	var sc: Node3D = (load(GameState.world_data.showcase_scene) as PackedScene).instantiate()
	t.add_child(sc)
	await t.get_tree().process_frame
	var consts := (sc.get_script() as Script).get_script_constant_map()
	var orbit: Vector3 = consts["ORBIT"]
	var house := sc.get_node_or_null("Farmhouse") as Node3D
	if house == null:
		house = sc.get_node_or_null("GrandFarmhouse") as Node3D
	var horreo := sc.get_node_or_null("Horreo") as Node3D
	t.check(house != null and horreo != null, "the farmhouse and the hórreo stand on it")
	t.check(sc.get_node_or_null("OldBarn") == null and sc.get_node_or_null("Windmill") == null and sc.get_node_or_null("HelperHut") == null,
		"the barn, the windmill and the hut are gone")
	var animals := sc.find_children("*", "Animal", true, false)
	var cows := 0
	for a in animals:
		if (a as Animal).style == &"cow":
			cows += 1
	t.check(animals.size() >= 3 and cows == animals.size(), "the animals are cows, all of them (%d of %d)" % [cows, animals.size()])
	var crops: PackedStringArray = sc.get("crop_models")
	var spots: Array = consts["FIELD_SPOTS"]
	t.check(crops.size() >= 3 and spots.size() >= crops.size(), "with %d fields of crops" % crops.size())
	# A phone held upright shows a strip some twelve metres wide through the
	# point the camera turns round: the subjects are near it.
	var far := 0.0
	for p: Vector3 in [house.position, horreo.position, consts["PEN_CENTER"]]:
		far = maxf(far, Vector2(p.x - orbit.x, p.z - orbit.z).length())
	t.check(far < 9.0, "the house, the hórreo and the cows are close to the middle of the picture (%.1f m at most)" % far)
	sc.queue_free()
	await t.get_tree().process_frame


func _doors() -> void:
	print("\n[play-test 21] doors in the Barn yard's fence; the Workers Hut has a real door")
	await t._fresh(1.0)
	t._no_goal_pay()
	GameState.complete_restoration(&"old_barn")
	await t._sim(0.5)
	var doors := t.get_tree().get_nodes_in_group("swing_doors")
	t.check(doors.size() == 2, "the yard's fence has two doors (%d)" % doors.size())
	if doors.size() == 2:
		var d := doors[0] as SwingDoor
		# Every gap of a fence at the door's line is the door's own.
		var fits := true
		for dd: SwingDoor in doors:
			var posts := 0
			for f in t.get_tree().get_nodes_in_group("wood_fences"):
				var fence := (f as Node).get_parent() as Fence
				if fence == null:
					continue
				for p in fence.post_points():
					if absf(p.distance_to(dd.global_position) - dd.width * 0.5) < 0.05:
						posts += 1
			fits = fits and posts == 2
		t.check(fits, "each hangs between the two posts of its gap")
		t.check(is_zero_approx(d.leaf_angle()), "a door is shut while nobody is at it")
		t._teleport(d.global_position + Vector3(0, 0, 0.2))
		await t._sim(0.5)
		t.check(absf(d.leaf_angle()) > 0.6, "walking into it pushes the leaves open (%.2f rad)" % d.leaf_angle())
		t._teleport(Vector3(0, 0, 14))
		await t._sim(2.5)
		t.check(absf(d.leaf_angle()) < 0.05, "and they swing shut behind (%.2f rad)" % d.leaf_angle())
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	t.check(hut.door_width > 0.0 and hut.door_leaf() >= 0.3, "the Workers Hut's doorway has two plank leaves (%.2f m each)" % hut.door_leaf())


func _block_work() -> void:
	print("\n[play-test 21] a farm block is worked as one, standing in it")
	await t._fresh(1.0, false, false)
	t._no_goal_pay()
	GameState.unlock(&"block_1")
	EventBus.pads_changed.emit()
	await t._sim(0.4)
	var f := t._node("World/Fields/Block1") as Field
	var player := t._player as Player
	player.stack.clear()
	t.check(f.count_state(Field.WILD) == 4, "a new block is four cells of wild ground")
	var spot := f.to_global(f.cell_position(0) * 0.6)
	t._teleport(spot)
	await t._sim(Config.DIG_TIME * 0.5)
	t.check(f.count_state(Field.WILD) == 4 and player.model.is_playing(&"hoe") and player.model.tool_in_hand() == "prop_hoe",
		"standing in it, the farmer digs with a hoe in hand")
	await t._sim(Config.DIG_TIME * 1.5)
	var dug := f.count_state(Field.DUG)
	t.check(dug >= 1 and dug < 4, "the cells are dug one after another (%d so far)" % dug)
	await t._sim(Config.DIG_TIME * 3.0)
	t.check(f.count_state(Field.DUG) == 4 and player.global_position.distance_to(spot) < 0.3, "the whole block is dug without a step (%d dug)" % f.count_state(Field.DUG))
	await t._sim(0.8)
	t.check(not player.model.is_playing(&"hoe") and player.model.tool_in_hand() == "", "then the hoe is put away")
	# Scraps: one a cell, a moment each.
	for k in 4:
		player.stack.push(&"scraps")
	await t._sim(Config.SPREAD_TIME * 1.5)
	var fed := f.count_state(Field.FED)
	t.check(fed >= 1 and fed < 4 and player.model.is_playing(&"toss"), "carrying scraps, they are spread cell by cell (%d so far)" % fed)
	await t._sim(Config.SPREAD_TIME * 3.5)
	t.check(f.count_state(Field.FED) == 4 and player.stack.count(&"scraps") == 0 and Field.scraps_needed(t.get_tree()) == 0,
		"the four cells take four scraps, standing still (%d composted, %d scraps left)" % [f.count_state(Field.FED), player.stack.count(&"scraps")])
	# Seed: the bag is opened at once, the cells are sown one after another.
	player.stack.push(&"seed_carrot")
	player.stack.push(&"seed_carrot")
	await t._sim(Config.SOW_TIME * 1.5)
	var sown := f.count_state(Field.GROWING)
	t.check(player.stack.count(&"seed_carrot") == 1 and sown >= 1 and sown < 4 and player.model.is_playing(&"sow"),
		"one bag is opened and the farmer casts the seed (%d sown so far)" % sown)
	# Walking off: the bag is cast already, the block sows the rest by itself.
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.25)
	var left := f.seed_left()
	t.check(left > 0 and left == f.count_state(Field.FED), "walking away at once leaves cells to sow (%d)" % left)
	await t._sim(Config.SOW_TIME * Field.SELF_SOW * 4.0 + 0.5)
	t.check(f.count_state(Field.GROWING) == 4 and f.seed_left() == 0 and player.stack.count(&"seed_carrot") == 1 and not player.model.is_playing(&"sow"),
		"and the block sows them by itself from the same bag: none is left half sown (%d growing)" % f.count_state(Field.GROWING))
	t.check(is_equal_approx(Config.DIG_TIME, 0.6) and Config.SPREAD_TIME > 0.3 and Config.SOW_TIME > 0.25, "each step takes a moment a cell (%.2f, %.2f, %.2f s)" % [Config.DIG_TIME, Config.SPREAD_TIME, Config.SOW_TIME])
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.3)


func _tools() -> void:
	print("\n[play-test 21] the tool for the job is in the farmer's hand")
	var player := t._player as Player
	var rig := player.model
	t.check(not Models.parts("prop_hoe").is_empty() and CharacterProps.IDS.has("prop_hoe"), "there is a hoe")
	var wants := {&"log": ["chop", "prop_axe"], &"stone": ["mine", "prop_pickaxe"], &"cut_grass": ["swipe", "prop_sickle"]}
	for id: StringName in wants:
		await t._sim(1.0)          # (the last swing is over)
		player.on_gathering(id, player.global_position + Vector3(1, 0, 0))
		t.check(rig.is_playing(StringName(wants[id][0])) and rig.tool_in_hand() == wants[id][1], "%s: %s in hand" % [id, wants[id][1]])
	await t._sim(1.2)
	t.check(rig.tool_in_hand() == "" and rig.hand_slot.get_node_or_null("Tool") == null, "the tool is put away when the swing is over")
	for a: StringName in [&"hoe", &"toss", &"sow"]:
		t.check(CharacterRig.ACTIONS.has(a), "the rig has the %s action" % a)


func _customers() -> void:
	print("\n[play-test 21] customers no longer arrive like clockwork")
	var n := 4000
	var sum := 0.0
	var lo := INF
	var hi := 0.0
	var quick := 0
	var slow := 0
	for i in n:
		var g := FarmStand.gap_factor((i + 0.5) / n)
		sum += g
		lo = minf(lo, g)
		hi = maxf(hi, g)
		if g < 0.6:
			quick += 1
		if g > 1.5:
			slow += 1
	t.check(absf(sum / n - 1.0) < 0.02, "the wait between two customers is spawn_interval() on average (x%.3f)" % (sum / n))
	t.check(lo > 0.3 and hi < 2.6, "never one on top of the other nor a long silence (x%.2f to x%.2f)" % [lo, hi])
	t.check(quick > n * 0.2 and slow > n * 0.12, "some come on each other's heels, some after a lull (%d%% and %d%%)" % [quick * 100 / n, slow * 100 / n])
	t.check(FarmStand.SPEED_SPREAD.x < 0.95 and FarmStand.SPEED_SPREAD.y > 1.05 and FarmStand.GOVERNOR_FOLLOW_S >= 20.0,
		"each walks at their own pace, and the pace of arrivals changes gently")


func _texts() -> void:
	print("\n[play-test 21] the boosters and other texts are translated")
	Loc.set_language("es", false)
	await t.get_tree().process_frame
	var cases := {
		"Rush hour 0:39  +50%   Double speed 43 s   Double prices 44 s": "Hora punta 0:39  +50%   Velocidad doble 43 s   Precios dobles 44 s",
		"Lucky parcel: +$120": "Paquete de la suerte: +$120",
		"Lucky parcel: double speed for 45 s": "Paquete de la suerte: velocidad doble durante 45 s",
		"Combo x5! +$5": "¡Combo x5! +$5",
		"Golden! +$12": "¡Dorada! +$12",
		"Tip +$3": "Propina +$3",
		"Main menu": "Menú principal",
		"Wardrobe": "Armario",
		"everything": "todo",
	}
	var bad: Array = []
	for src: String in cases:
		if t.tr(src) != cases[src]:
			bad.append("%s -> %s" % [src, t.tr(src)])
	t.check(bad.is_empty(), "Spanish: the strip, the parcel, the combo, the tip... (%s)" % "; ".join(bad))
	var listed := t.tr("In: Carrot")
	var padded := t.tr("   Cloth")
	var joined := t.tr("Harvester, Runner")
	t.check(listed.begins_with("Entra: ") and listed != "Entra: Carrot", "a row put together in code is translated with its product (%s)" % listed)
	t.check(padded.begins_with("   ") and padded != "   Cloth" and not joined.contains("Harvester") and joined.contains(", "),
		"and so are padded texts and lists (%s; %s)" % [padded.strip_edges(), joined])
	var fun := Engagement.instance()
	if fun != null:
		GameState.set_boost("speed", 2.0, 30.0)
		GameState.rush_left = 40.0
		var strip := fun.status_text()
		t.check(t.tr(strip) != strip and not t.tr(strip).contains("Rush hour") and not t.tr(strip).contains("Double"), "the strip at the top is in Spanish (%s)" % t.tr(strip))
		GameState.rush_left = 0.0
		GameState.boosts.clear()
	var stamp := UiKit.stamp_full()
	t.check(stamp != null and stamp.resource_path.ends_with("stamp_full_es.png"), "the stamp on a full basket is in Spanish too")
	Loc.set_language("en", false)
	t.check(UiKit.stamp_full().resource_path.ends_with("stamp_full.png") and t.tr("Main menu") == "Main menu", "and in English again")
	for code in ["de", "fr", "it", "pt_BR"]:
		t.check(ResourceLoader.exists("res://ui/theme/stamp_full_%s.png" % code), "there is a stamp for %s" % code)
