extends RefCounted
## Play-test 26, the user's notes after play-test 25:
## "you should not interact with something while running. you have to stop."
##   (the shelves and a ripe block: tests/v5_tests.gd, _travel; the tall
##   grass: tests/review_tests.gd, _grass; a tree and a parked barrow: here)
## "remove the cross from the horreo in the loading screen aswell as the cruceiro"
## "The upgrade of the market should be a building with an up arrow aswell like
##   the rest of the buildings. The machines fields etc should be inside another
##   upgrades pad or by tapping in the item."
## "sometimes i cant collect grass" (because no goal asked for it)
## "The default names of the characters and places should follow galician
##   namestyle, like Maruxa"
## Called by tests/v5_tests.gd (also with --v5); `--p26` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _node)


func run(runner: Node) -> void:
	t = runner
	await _standing()
	await _market_pad()
	_pictures()
	_names()


func _upgrade_pad(id: StringName) -> UpgradePad:
	for pad: UpgradePad in t.get_tree().get_nodes_in_group(UpgradePad.GROUP):
		if pad.upgrade_id == id:
			return pad
	return null


func _unlock_pad(id: StringName) -> UnlockPad:
	for pad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if (pad as UnlockPad).unlock_id == id:
			return pad
	return null


func _standing() -> void:
	print("-- play-test 26: nothing is done on the run; the farmer stops to work")
	await t._fresh(1.0)
	var G := GameState
	var player := G.player() as Player
	t.check(player.has_method("is_still") and player.is_still(), "a farmer standing is still")
	# A tree of the Old Copse: running past it cuts nothing, standing by it does.
	var copse: GatherArea = null
	for a: GatherArea in t.get_tree().get_nodes_in_group("gather_areas"):
		if a.item_id() == &"log" and a.gate_id == &"":
			copse = a
	var tree := copse.nearest_ready(player.global_position)
	var logs0 := player.stack.count(&"log")
	var moving := false
	t._teleport(tree + Vector3(0.9, 0, -6.0))
	player.auto_move = tree + Vector3(0.9, 0, 6.0)
	var guard := 0
	while guard < 400 and player.global_position.distance_to(tree + Vector3(0.9, 0, 6.0)) > 0.5:
		guard += 1
		moving = moving or not player.is_still()
		await t.get_tree().physics_frame
	player.auto_move = null
	t.check(moving and player.stack.count(&"log") == logs0, "running past a tree cuts no wood (%d logs)" % (player.stack.count(&"log") - logs0))
	t._teleport(copse.nearest_ready(player.global_position) + Vector3(0.9, 0, 0))
	await t._sim(4.0)
	t.check(player.stack.count(&"log") > logs0, "standing by it does (%d logs)" % (player.stack.count(&"log") - logs0))
	# Nothing is handed over on the run any more: no such code, no such medal.
	var travel := Travel.instance()
	var medal := false
	for a in Achievements.list:
		medal = medal or a.id == &"pass_it_on"
	t.check(not travel.has_method("_tick_pass") and not medal, "the pass-through and its achievement (Pass It On) are gone")
	# The till: customers are served by a farmer who stands behind it.
	var till := t._node("World/FarmStand/Checkout") as Checkout
	var spot := till.serve_position()
	t._teleport(spot)
	await t._sim(0.4)
	var standing := till.player_present()
	t._teleport(spot + Vector3(-4.0, 0, 0))
	player.auto_move = spot + Vector3(4.0, 0, 0)
	var served_running := false
	guard = 0
	while guard < 400 and player.global_position.distance_to(spot + Vector3(4.0, 0, 0)) > 0.5:
		guard += 1
		served_running = served_running or (till.player_present() and not player.is_still())
		await t.get_tree().physics_frame
	player.auto_move = null
	t.check(standing and not served_running, "the farmer serves standing behind the counter, not running past it")


func _market_pad() -> void:
	print("-- play-test 26: the market's pad is a building with an arrow; its level and its stages share it")
	await t._fresh(1.0)
	var G := GameState
	for u in G.unlock_order:
		if not String(u.id).begins_with("stand_"):
			G.unlock(u.id)
	G.money = 1000000
	G.upgrades.erase("stand_level")
	G.invalidate_stats()
	EventBus.pads_changed.emit()
	await t._sim(1.2)
	var level: UpgradeData = G.upgrade_defs[&"stand_level"]
	var counter: UpgradeStation = null
	for s: UpgradeStation in t.get_tree().get_nodes_in_group(UpgradeStation.GROUP):
		if String(s.name) == "Counter":
			counter = s
	t.check(level.building and level.cap_stat == "stand_cap" and not counter.sold().has(level) and counter.sold().size() == 2,
		"Stand Level is the building's own: the Farm Stand's panel sells its %d improvements, not its level" % counter.sold().size())
	var pad := _upgrade_pad(&"stand_level")
	var stall := _unlock_pad(&"stand_stall")
	t.check(pad != null and pad.pays() and pad.is_shown() and pad.pad_icon() == UpgradePad.BUILDING_ICON, "a pad in front of the hall pays the stand's level, under the house and the arrow")
	t.check(stall != null and pad != null and stall.global_position.distance_to(pad.global_position) < 0.1 and not stall.is_shown(),
		"on the spot the Farm Stall is built from, which stays out of sight until the level is there")
	t.check(G.waiting_for(stall.data) == "" and int(round(G.get_stat("stand_cap"))) == 3, "no pad waits in sight for \"Stand Level 3\"; the level goes to 3 before the Stall")
	# Standing on it pays a level.
	var player := G.player() as Player
	var mats := G.upgrade_materials(level)
	for key in mats:
		for i in int(mats[key]):
			player.stack.push(StringName(key))
	t._teleport(pad.global_position)
	await t._sim(6.0)
	t.check(G.get_upgrade_level(&"stand_level") >= 1, "standing on it pays a level (level %d)" % G.get_upgrade_level(&"stand_level"))
	t._teleport(t.AWAY)
	while player.stack.total() > 0:
		player.stack.pop_matching(func(_x: StringName) -> bool: return true)
	# Level 3: the Stall takes the spot.
	G.upgrades["stand_level"] = 3
	G.invalidate_stats()
	EventBus.pads_changed.emit()
	await t._sim(1.2)
	t.check(G.upgrade_capped(level) and not pad.is_shown() and stall.is_shown() and not stall.is_locked() and stall.tile != null
		and UnlockPad.tile_icon_for(stall.data) == UpgradePad.BUILDING_ICON,
		"at level 3 the level waits for the Stall: its pad is there instead, with the same picture (level pad %s, stall %s)" % [pad.is_shown(), stall.is_shown()])
	G.unlock(&"stand_stall")
	await t._sim(1.2)
	var shop := _unlock_pad(&"stand_shop")
	t.check(int(round(G.get_stat("stand_cap"))) == 5 and pad.is_shown() and (shop == null or not shop.is_shown()), "the Stall built: the level goes on to 5, on the same pad")
	G.upgrades["stand_level"] = 5
	G.invalidate_stats()
	EventBus.pads_changed.emit()
	await t._sim(1.2)
	t.check(not pad.is_shown() and shop != null and shop.is_shown(), "at level 5 the Farm Shop takes the spot")
	G.unlock(&"stand_shop")
	G.unlock(&"stand_store")
	await t._sim(1.2)
	t.check(int(round(G.get_stat("stand_cap"))) == 8 and pad.is_shown(), "with the Country Store the level goes to 8")
	# An old farm that bought level 8 from the panel before any stage: nothing is lost.
	G.unlocked.erase("stand_stall")
	G.unlocked.erase("stand_shop")
	G.unlocked.erase("stand_store")
	G.upgrades["stand_level"] = 8
	G.invalidate_stats()
	t.check(G.get_upgrade_level(&"stand_level") == 8 and G.prerequisites_met(G.unlocks[&"stand_stall"]), "a farm at level 8 with no Stall keeps its level and can build the Stall")


## One picture for each kind of pad.
func _pictures() -> void:
	print("-- play-test 26: the house and the arrow only where a building grows")
	var G := GameState
	var paying := 0
	var panels := 0
	var wrong: Array = []
	for pad: UpgradePad in t.get_tree().get_nodes_in_group(UpgradePad.GROUP):
		var st := pad.station()
		if pad.pays():
			paying += 1
			if pad.pad_icon() != UpgradePad.BUILDING_ICON or not pad.data.building:
				wrong.append(String(pad.name))
		else:
			panels += 1
			if pad.pad_icon() != (UpgradePad.WORKER_ICON if st != null and st.hires else UpgradePad.IMPROVE_ICON):
				wrong.append(String(pad.name))
	t.check(wrong.is_empty() and paying == 3 and panels >= 5, "%d pads pay a building's own upgrade (the house and the arrow); %d open a panel (tools, or a farmhand at the Workers Hut) %s" % [paying, panels, wrong])
	var mill: UpgradePad = t._node("World/Pads/UpgradePad_Mill")
	t.check(mill != null and not mill.pays() and mill.pad_icon() == UpgradePad.IMPROVE_ICON, "the Stone Mill's pad opens its panel: a faster machine is no building stage")
	var stages := 0
	var other: Array = []
	for u in G.unlock_order:
		if u.kind == &"stage":
			stages += 1
			if UnlockPad.tile_icon_for(u) != UpgradePad.BUILDING_ICON:
				other.append(String(u.id))
	t.check(stages >= 3 and other.is_empty(), "every building stage's pad (%d) shows the house and the arrow %s" % [stages, other])
	# The loading picture: no cruceiro, no cross on the hórreo.
	var painter := FileAccess.get_file_as_string("res://devtools/build_loading_bg.gd")
	t.check(not painter.contains("func _cruceiro") and not painter.contains("\t_cruceiro(") and not painter.contains("var cross"), "the loading picture's painter draws no cruceiro and no cross on the hórreo")


func _names() -> void:
	print("-- play-test 26: Galician names")
	var names: Array = []
	for p: Dictionary in AppearanceData.PRESETS:
		names.append(String(p["name"]))
	t.check(names == ["Maruxa", "Uxía", "Xoán", "Sabela", "Brais", "Antía"], "the ready-made farmers: %s" % ", ".join(names))
	t.check(AppearanceData.farmer_name(AppearanceData.preset(0).to_dict()) == "Maruxa", "the first farmer is Maruxa")
	t.check(SaveManager.clean_name("") == "A Miña Leira" and SaveManager.clean_name("My Farm") == "A Miña Leira" and SaveManager.clean_name("Casa de Rosa") == "Casa de Rosa",
		"a farm with no name, or the old default's, is \"A Miña Leira\"; a name the player gave stays")
	t.check(GameState.world_data.display_name == "Valverde", "the valley is Valverde (%s)" % GameState.world_data.display_name)
	# Names are not translated.
	var es := TranslationServer.get_translation_object("es")
	t.check(es == null or (String(es.get_message(&"Maruxa")) in ["Maruxa", ""] and String(es.get_message(&"Valverde")) in ["Valverde", ""]), "and they read the same in every language")
