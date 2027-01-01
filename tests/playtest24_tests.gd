extends RefCounted
## Play-test 24: "more Galician products". Wheat became corn, pumpkins
## potatoes and strawberries kale ("berzas"); the pie is an empanada, the jam
## is caldo, cooked in the Caldo Pot. Nothing of the old names is left in the
## game's data, and a farm saved before keeps everything it had, under the
## new names.
## Called by tests/v5_tests.gd (also with --v5); `--p24` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _node)

const OLD := ["wheat", "pumpkin", "strawberry", "jam", "pie"]
const NEW := ["corn", "potato", "kale", "caldo", "empanada"]


func run(runner: Node) -> void:
	t = runner
	_products()
	_old_save()
	await _old_slot()
	_app_icon()
	await _new_bin_paths()
	_warehouse_board()
	await _waiting_pad()
	_no_sign_posts()
	await _camera_setting()
	_loading_picture()


## An old word in an id: alone, or between underscores.
func _old_word(id: String) -> String:
	for part: String in id.to_snake_case().split("_"):
		if OLD.has(part):
			return part
	return ""


func _products() -> void:
	print("-- play-test 24: corn, potatoes and kale, empanada and caldo")
	GameState.load_world()
	var have := true
	for id: String in NEW:
		have = have and GameState.items.has(StringName(id)) and (GameState.items[StringName(id)] as ItemData).icon != null
	for id: String in ["seed_corn", "seed_potato", "seed_kale"]:
		have = have and GameState.items.has(StringName(id))
	t.check(have, "the farm has corn, potatoes, kale, empanada and caldo, and the three seeds, each with its picture")
	var left := ""
	for group: Dictionary in [GameState.items, GameState.unlocks, GameState.crops, GameState.animals]:
		for id: Variant in group:
			if _old_word(String(id)) != "":
				left += String(id) + " "
	for u: UpgradeData in GameState.upgrade_order:
		if _old_word(String(u.id)) != "":
			left += String(u.id) + " "
	t.check(left == "", "no item, unlock or crop is called by an old name (%s)" % left)
	var names := ""
	for id: String in NEW:
		names += (GameState.items[StringName(id)] as ItemData).display_name + ", "
	t.check(names == "Corn, Potato, Kale, Caldo, Empanada, ", "they are named %s" % names)
	# The looks are their own: a model each, none the same as another's.
	var sizes := {}
	var drawn := true
	for id: String in ["item_corn", "item_potato", "item_kale", "item_empanada", "item_caldo", "crop_corn", "crop_potato", "crop_kale", "crop_sprout_kale"]:
		var parts := Models.parts(id)
		drawn = drawn and parts.size() >= 3
		sizes[id] = parts.size()
	t.check(drawn, "each has a model of its own (%s)" % str(sizes))
	t.check(Models.parts("crop_corn").size() > Models.parts("crop_carrot").size() and MeshKit.build(Models.parts("crop_corn")).get_aabb().size.y > 0.9,
		"corn stands tall in its bed (%.2f m)" % MeshKit.build(Models.parts("crop_corn")).get_aabb().size.y)
	t.check(MeshKit.build(Models.parts("crop_potato")).get_aabb().size.y < 0.65 and MeshKit.build(Models.parts("crop_kale")).get_aabb().size.y > 0.75,
		"a potato plant is a low bush, kale stands on its stalk")
	var chicken := GameState.animals.get(&"chicken") as AnimalData
	t.check(chicken != null and String(chicken.description).contains("corn"), "the chickens eat corn")


func _old_save() -> void:
	print("-- play-test 24: a farm saved before keeps what it had, under the new names")
	var old := {
		"version": 16, "money": 777, "farm_name": "Strawberry Jam Farm",
		"player_appearance": {"hat": "pie"}, "settings": {"note": "wheat"},
		"unlocked": ["start", "block_1", "seeds_wheat", "wheat_shelf", "harvester_wheat_1", "seeds_pumpkin", "pumpkin_shelf", "pie_shelf",
			"harvester_pumpkin_1", "seeds_strawberry", "strawberry_shelf", "house_jam_room", "jam_cottage", "jam_shelf", "carrier_jam_shelf", "stone_mill"],
		"upgrades": {"pie_recipe": 1, "jam_cottage_speed": 2, "stone_mill_speed": 1},
		"partial_payments": {"harvester_strawberry_1": 300},
		"containers": {"FarmStand/Shelves/Wheat": {"wheat": 3}, "Buildings/JamCottage/OutputJam": {"jam": 2},
			"horreo_1": {"pumpkin": 4, "strawberry": 1, "pie": 2, "carrot": 9}},
		"fields": {"Block3": {"crop": "wheat", "cells": [{"crop": "wheat"}, {"crop": "pumpkin"}]}},
		"goals_done": ["unlock_seeds_wheat", "unlock_pie_shelf"],
		"sold_total": {"pie": 5, "jam": 1, "wheat": 40},
		"produced_total": {"strawberry": 12},
		"shelf_levels": {"HarvesterWheat1": 2},
	}
	var data := SaveManager.migrate(old)
	t.check(int(data.get("version", 0)) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 17, "a version 16 save becomes version 17 (%s)" % str(data.get("version")))
	var text := JSON.stringify(data)
	var kept: Dictionary = data
	var rest := kept.duplicate(true)
	for key: String in ["farm_name", "player_appearance", "settings"]:
		rest.erase(key)
	var rest_text := JSON.stringify(rest)
	var found := ""
	for word: String in OLD + ["Wheat", "Pumpkin", "Strawberry", "Jam", "Pie"]:
		var rx := RegEx.create_from_string("(?<![A-Za-z])" + word + "(?![a-z])")
		if rx.search(rest_text) != null:
			found += word + " "
	t.check(found == "", "no old name is left in it (%s)" % found)
	var have: Array = data.get("unlocked", [])
	var all_known := ""
	for id in ["seeds_corn", "corn_shelf", "field_hand_1", "seeds_potato", "potato_shelf", "empanada_shelf", "field_hand_2",
			"seeds_kale", "kale_shelf", "house_caldo_room", "caldo_pot", "caldo_shelf", "carrier_caldo_shelf"]:
		if not have.has(id) or not GameState.unlocks.has(StringName(id)):
			all_known += id + " "
	t.check(all_known == "", "every purchase is still owned, and is one the game sells (%s)" % all_known)
	var ups: Dictionary = data.get("upgrades", {})
	t.check(int(ups.get("empanada_recipe", 0)) == 1 and int(ups.get("caldo_pot_speed", 0)) == 2 and int(ups.get("stone_mill_speed", 0)) == 1,
		"the recipe learnt and the workshop's speed are kept (%s)" % str(ups))
	var conts: Dictionary = data.get("containers", {})
	var barn: Dictionary = conts.get("horreo_1", {})
	t.check(int(barn.get("potato", 0)) == 4 and int(barn.get("kale", 0)) == 1 and int(barn.get("empanada", 0)) == 2 and int(barn.get("carrot", 0)) == 9,
		"what the hórreo held is there, as potatoes, kale and empanadas (%s)" % str(barn))
	t.check(int((conts.get("FarmStand/Shelves/Corn", {}) as Dictionary).get("corn", 0)) == 3 and int((conts.get("Buildings/CaldoPot/OutputCaldo", {}) as Dictionary).get("caldo", 0)) == 2,
		"shelves and workshops are found under their new names (%s)" % str(conts.keys()))
	var block: Dictionary = (data.get("fields", {}) as Dictionary).get("Block3", {})
	t.check(String(block.get("crop", "")) == "corn" and String(((block.get("cells", []) as Array)[1] as Dictionary).get("crop", "")) == "potato",
		"what grew in a bed still grows there (%s)" % str(block))
	t.check((data.get("goals_done", []) as Array).has("unlock_seeds_corn") and int((data.get("sold_total", {}) as Dictionary).get("empanada", 0)) == 5
		and int((data.get("produced_total", {}) as Dictionary).get("kale", 0)) == 12 and not (data.get("partial_payments", {}) as Dictionary).has("harvester_kale_1") and not (data.get("partial_payments", {}) as Dictionary).has("harvester_strawberry_1"),
		"goals met and sales counted are kept (the $300 paid in for a kale harvester came back: play-test 25)")
	t.check(String(data.get("farm_name", "")) == "Strawberry Jam Farm" and String((data.get("player_appearance", {}) as Dictionary).get("hat", "")) == "pie"
		and String((data.get("settings", {}) as Dictionary).get("note", "")) == "wheat", "the farm's name, the farmer's looks and the settings are left as they were typed")
	t.check(int(data.get("money", 0)) == 777 + 300 and text != "", "the money is the same, and the $300 paid in on the pad of a worker that is gone is back with it")
	# A save of today goes through untouched.
	var now := SaveManager.migrate({"version": Config.SAVE_VERSION, "unlocked": ["seeds_corn"], "sold_total": {"pie": 1}})
	t.check(int((now.get("sold_total", {}) as Dictionary).get("pie", 0)) == 1, "a save of today is not renamed again")


func _old_slot() -> void:
	print("-- play-test 24: the farm as it was is kept beside its slot")
	SaveManager.delete_slot(3)
	var old := {"version": 16, "money": 55, "farm_name": "Old Farm", "unlocked": ["start", "block_1", "block_2", "seeds_wheat"],
		"containers": {}, "sold_total": {"wheat": 7}}
	SaveManager.write_atomic(SaveManager.slot_path(3), JSON.stringify(old))
	var before := "%sslot_3.before_v17.json" % SaveManager.slots_dir()
	t.check(SaveManager.load_slot(3) and GameState.is_unlocked(&"seeds_corn") and int(GameState.sold_total.get("corn", 0)) == 7,
		"an old slot loads with corn seeds bought and its sales of corn (%s)" % str(GameState.sold_total))
	var copy: Variant = JSON.parse_string(FileAccess.get_file_as_string(before)) if FileAccess.file_exists(before) else null
	t.check(copy is Dictionary and int((copy as Dictionary).get("version", 0)) == 16 and ((copy as Dictionary).get("unlocked", []) as Array).has("seeds_wheat"),
		"a copy of the farm as it was lies beside the slot")
	var again := SaveManager.build_save()
	t.check(int(again.get("version", 0)) == Config.SAVE_VERSION and (again.get("unlocked", []) as Array).has("seeds_corn") and not (again.get("unlocked", []) as Array).has("seeds_wheat"),
		"saved again, the farm is of today's version")
	SaveManager.delete_slot(3)
	t.check(not FileAccess.file_exists(before) and not SaveManager.slot_exists(3), "deleting the farm takes the copy with it")
	SaveManager.close_slot()
	await t._fresh(1.0)
	await t._sim(0.2)


## "use this as the app icon": the picture of a hórreo, kept as
## art/app_icon_source.png. The icon is its green tile, square to the corners
## and opaque (devtools/render_icons.gd, `-- --app-icon`).
func _app_icon() -> void:
	print("-- play-test 24: the app icon is the picture of the hórreo")
	var source := Image.load_from_file(ProjectSettings.globalize_path("res://art/app_icon_source.png"))
	var icon := Image.load_from_file(ProjectSettings.globalize_path("res://art/app_icon_1024.png"))
	var small := Image.load_from_file(ProjectSettings.globalize_path("res://art/app_icon_128.png"))
	t.check(source != null and icon != null and small != null, "the picture and the two icons made from it are there")
	if source == null or icon == null or small == null:
		return
	t.check(icon.get_size() == Vector2i(1024, 1024) and small.get_size() == Vector2i(128, 128), "1024 px for the stores and 128 px for the window (%s, %s)" % [icon.get_size(), small.get_size()])
	t.check(icon.detect_alpha() == Image.ALPHA_NONE and small.detect_alpha() == Image.ALPHA_NONE, "both are opaque, as the App Store requires")
	# Square to its corners: the tile's green, no white paper left.
	var green := 0
	var edge := 0
	for k in range(0, 1024, 16):
		for at: Vector2i in [Vector2i(k, 0), Vector2i(k, 1023), Vector2i(0, k), Vector2i(1023, k), Vector2i(k / 8, k / 8), Vector2i(1023 - k / 8, k / 8), Vector2i(k / 8, 1023 - k / 8), Vector2i(1023 - k / 8, 1023 - k / 8)]:
			var c := icon.get_pixelv(at)
			edge += 1
			if c.g > c.r + 0.1 and c.g > c.b + 0.2:
				green += 1
	t.check(green == edge, "its edges and corners are the tile's green: the phone rounds it itself (%d of %d points)" % [green, edge])
	# The hórreo: its red tiles above, its wood in the middle.
	var roof := icon.get_pixel(600, 280)
	var wood := icon.get_pixel(560, 470)
	t.check(roof.r > 0.7 and roof.g < 0.5 and wood.r > wood.b + 0.25 and wood.g > wood.b, "it shows the hórreo (roof %s, boards %s)" % [roof.to_html(false), wood.to_html(false)])
	# It is what the tool makes of the picture (not the barn it painted before).
	source.convert(Image.FORMAT_RGBA8)
	var made: Image = load("res://devtools/render_icons.gd").icon_from(source)
	var worst := 0.0
	for y in range(8, 1024, 48):
		for x in range(8, 1024, 48):
			var a := made.get_pixel(x, y)
			var b := icon.get_pixel(x, y)
			worst = maxf(worst, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
	t.check(worst < 0.02, "the icon is what the tool makes of the picture (largest difference %.3f)" % worst)
	t.check(String(ProjectSettings.get_setting("application/config/icon")) == "res://art/app_icon_128.png", "and the project's icon is the small one")


## Found by the casual pacing bot: the farmer stood against the Kiln's compost
## bin from the minute the Kiln was restored to the end of the run. What a
## finished restoration brings pops in, and the walkable ground was cut once,
## round the bin at half its size: it ran 0.3 m from the bin's faces, nearer
## than the farmer's own width, and a walker steered round its corner stuck
## there. The paths are laid again when the new thing has its full size.
func _new_bin_paths() -> void:
	print("-- play-test 24: the paths know a restoration's new bin at its full size")
	await t._fresh(1.0)
	for id: String in ["block_1", "land_pendello", "land_souto", "land_camino", "gate_woodlot", "land_chousa", "gate_quarry"]:
		GameState.unlock(StringName(id))
	GameState.complete_restoration(&"sawmill")
	await t._sim(1.5)
	var bin := t._node("World/Bins/BinKiln") as Node3D
	t.check(bin != null and not bin.is_visible_in_tree(), "the Kiln's compost bin waits for the Kiln")
	if bin == null:
		return
	GameState.complete_restoration(&"kiln")
	await t._sim(1.5)
	t.check(bin.is_visible_in_tree() and bin.scale.is_equal_approx(Vector3.ONE), "it pops in with the Kiln")
	var map := (t._main as Node3D).get_world_3d().navigation_map
	var c := bin.global_position
	var radius := 0.35         # the farmer's
	var out := []
	for d: Array in [[Vector3(1, 0, 0), 0.65], [Vector3(-1, 0, 0), 0.65], [Vector3(0, 0, -1), 0.6]]:
		var k := 0.0
		while k < 3.0:
			var q: Vector3 = c + (d[0] as Vector3) * k
			var n := NavigationServer3D.map_get_closest_point(map, q)
			if Vector2(n.x - q.x, n.z - q.z).length() < 0.02:
				break
			k += 0.02
		out.append(k - float(d[1]))
	t.check(float(out[0]) >= radius + 0.08 and float(out[1]) >= radius + 0.08 and float(out[2]) >= radius + 0.08,
		"the walkable ground keeps more than the farmer's width from its faces (%.2f m east, %.2f m west, %.2f m north; the farmer is %.2f m)" % [out[0], out[1], out[2], radius])
	# Walked: from where the bot stood, and from the two places that stuck.
	var player := t._player as CharacterBody3D
	var left := 0
	var starts: Array = [Vector3(23.2, 0, -20.5), Vector3(23.6, 0, -20.6), Vector3(24.6, 0, -20.2)]
	for start: Vector3 in starts:
		player.global_position = start
		player.velocity = Vector3.ZERO
		var time := 0.0
		while time < 6.0 and player.global_position.distance_to(start) < 3.0:
			var path := NavigationServer3D.map_get_path(map, player.global_position, Vector3(-15.9, 0, -24.3), true)
			var next := Vector3(-15.9, 0, -24.3)
			for p in path:
				if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 0.35:
					next = p
					break
			player.auto_move = Vector3(next.x, 0, next.z)
			await t.get_tree().physics_frame
			time += t.get_physics_process_delta_time()
		if player.global_position.distance_to(start) >= 3.0:
			left += 1
	player.auto_move = null
	t.check(left == starts.size(), "a farmer beside it walks off to the Sawmill (%d of %d places)" % [left, starts.size()])



## "remove the board of the ceiling" (a picture of the Warehouse at stage 2:
## a cream board with three squares in the seeds' colours, standing through
## the sheets of the roof over the door). It hung over the door on the wall
## under the old roof; the roofs of play-test 22 come down in front of it.
func _warehouse_board() -> void:
	print("-- play-test 24: no board over the Warehouse's door")
	var b := t._node("World/Buildings/SeedHut") as InteriorBuilding
	t.check(b != null, "the Warehouse is there")
	if b == null:
		return
	var seeds: Array = [ModelsV2.SEED_COLOURS["carrot"], ModelsV2.SEED_COLOURS["corn"], ModelsV2.SEED_COLOURS["tomato"]]
	var face := b.size.y * 0.5 + InteriorBuilding.WALL
	var was: int = b.get("_look")
	for look: int in [BuildingLook.RUIN + 1, BuildingLook.RUIN + 2, BuildingLook.RUIN + 3]:
		b.set("_look", look)
		var roof: Array = b.call("_roof_parts")
		var squares := 0
		var boards := 0
		for p: Dictionary in roof:
			var at: Vector3 = p["p"]
			if at.z < face:
				continue
			if seeds.any(func(c: Color) -> bool: return (p["c"] as Color).is_equal_approx(c)):
				squares += 1
			if (p["c"] as Color).is_equal_approx(Models.CREAM) and absf(at.x - b.door_x) < 0.1 and at.y > 2.3:
				boards += 1
		t.check(not roof.is_empty() and squares == 0 and boards == 0, "stage %d: a roof of %d parts, no cream board over the door and no seed-coloured squares (%d, %d)" % [look - BuildingLook.RUIN, roof.size(), boards, squares])
	b.set("_look", was)


## "this pad is completely wrong. the text is too small" (a picture of the
## woodcutter's pad waiting for a bed: "Cabaña más grande 1" in one line of
## letters 9 cm high, a third of a price's). What a pad waits for is printed
## on two lines, as large as the two fit the tile.
func _waiting_pad() -> void:
	print("-- play-test 24: what a pad waits for is printed large, on two lines")
	t.check(PadTile.wrapped("$90").is_empty() and PadTile.wrapped("Upgrades").is_empty() and PadTile.wrapped("A free bed").size() == 2,
		"a price or a word stays on one line; a name of several words takes two")
	t.check(PadTile.wrapped("Cabaña más grande 1") == PackedStringArray(["Cabaña más", "grande 1"]) and PadTile.wrapped("Bigger Hut 1") == PackedStringArray(["Bigger", "Hut 1"])
		and PadTile.wrapped("Bigger Hut 1", true).is_empty(), "it is cut at the space nearest its middle (%s; %s)" % [PadTile.wrapped("Cabaña más grande 1"), PadTile.wrapped("Bigger Hut 1")])
	# A farm with every bed of the Workers Hut taken, and the Sawmill at work.
	await t._fresh(1.0)
	for u in GameState.unlock_order:
		if String(u.id) != "labourer_1" and String(u.id) != "labourer_2":
			GameState.unlock(u.id)
	for r in GameState.restoration_order:
		GameState.complete_restoration(r.id)
	await t._sim(1.5)
	var pad := t._node("World/Pads/Pad_labourer_1") as UnlockPad
	t.check(pad != null and pad.is_shown() and pad.is_locked(), "the labourer's pad is shown, waiting for a bed")
	if pad == null or pad.tile == null:
		return
	var tile := pad.tile
	var cap := tile.find_child("Caption", true, false) as Label3D
	var icon := tile.find_child("Icon", true, false) as Sprite3D
	var wait := GameState.waiting_for(pad.data)
	t.check(wait.contains(" ") and tile.caption_text() == wait and tile.caption_lines() == 2 and cap != null and cap.text == "\n".join(PadTile.wrapped(wait)),
		"it says what it waits for, on two lines (%s)" % (cap.text.replace("\n", " / ") if cap != null else "?"))
	if cap == null or icon == null:
		return
	# (it was one line at 0.74 of the face's width: 9 cm for these 12 letters' Spanish, 19 letters)
	var old_size := (tile.content_side() - 2.0 * PadTile.INSET) * 0.74 / (wait.length() * 36.0)
	t.check(cap.pixel_size >= old_size * 1.6 and cap.pixel_size * 64.0 >= 0.22, "its letters are %.0f cm high (%.0f cm on one line; a price's are %.0f cm)" % [
		cap.pixel_size * 6400.0, old_size * 6400.0, maxf(tile.content_side() * 0.0042, 0.0062) * 6400.0])
	# Every language's fits the tile, at 18 cm or more.
	var up := tile.screen_up()
	var reach := (PadTile.SIDE * 0.5 - PadTile.INSET) * sqrt(2.0) - 0.08
	var was: String = Loc.current
	var tight: Array = []
	var small: Array = []
	for lang: String in ["en", "es", "de", "fr", "it", "pt_BR"]:
		Loc.set_language(lang, false)
		pad.call("_refresh_tile")
		var rows := cap.text.split("\n")
		var line_h := cap.pixel_size * 64.0
		var pitch := PadTile.WRAP_PITCH * cap.pixel_size
		var mid := -cap.position.dot(up)
		if tile.caption_lines() != 2 or rows.size() != 2:
			tight.append("%s: %d lines" % [lang, tile.caption_lines()])
			continue
		var low := maxf(mid - pitch * 0.5 + line_h * 0.36 + rows[0].length() * 16.0 * cap.pixel_size, mid + pitch * 0.5 + line_h * 0.36 + rows[1].length() * 16.0 * cap.pixel_size)
		var icon_h := icon.pixel_size * icon.texture.get_height()
		var icon_up := icon.position.dot(up)
		var top := icon_up + icon_h * 0.5 + icon.pixel_size * icon.texture.get_width() * 0.25
		if low > reach or top > reach or icon_up - icon_h * 0.4 < -(mid - pitch * 0.5 - line_h * 0.4):
			tight.append("%s: text %.2f, picture %.2f of %.2f" % [lang, low, top, reach])
		if line_h < 0.18:
			small.append("%s: %.0f cm (%s)" % [lang, line_h * 100.0, cap.text.replace("\n", " / ")])
	Loc.set_language(was, false)
	pad.call("_refresh_tile")
	t.check(tight.is_empty(), "in six languages the two lines and the picture over them keep inside the tile %s" % [tight])
	t.check(small.is_empty(), "and the letters are 18 cm high or more %s" % [small])
	# With a bed free the price comes back on one line, and the picture at its size.
	var small_icon := icon.pixel_size * icon.texture.get_height()
	tile.set_caption(GameState.format_money(pad.data.money_cost), PadTile.INK, UiKit.item_icon(&"cash"))
	t.check(tile.caption_lines() == 1 and not cap.text.contains("\n") and tile.caption_text() == GameState.format_money(pad.data.money_cost)
		and icon.pixel_size * icon.texture.get_height() > small_icon * 1.15 and cap.pixel_size > 0.0045,
		"a price is on one line as before, and the picture is larger over it (%s; %.2f m, %.2f m over two lines)" % [tile.caption_text(), icon.pixel_size * icon.texture.get_height(), small_icon])
	pad.call("_refresh_tile")
	t.check(tile.caption_lines() == 2 and absf(icon.pixel_size * icon.texture.get_height() - small_icon) < 0.01, "and back: two lines under the smaller picture")


## "remove the post signs" (a picture of the tall grass, the field stones and
## the copse, a slate board on a post beside each). No area has one, nor the
## stand's front; an area's card opens on a tap of its trees, stones or tufts.
func _no_sign_posts() -> void:
	print("-- play-test 24: no slate boards on posts by the grass, the stones and the trees")
	var areas := t.get_tree().get_nodes_in_group("gather_areas")
	var slate := Color("2f3a36")
	var boards := 0
	var taps_ok := 0
	var cards_ok := 0
	for a: GatherArea in areas:
		for m: Node in a.find_children("*", "MeshInstance3D", true, false):
			var mesh := (m as MeshInstance3D).mesh
			if mesh == null:
				continue
			# A board is a mesh with the slate's colour in it.
			for si in mesh.get_surface_count():
				var cols: Variant = mesh.surface_get_arrays(si)[Mesh.ARRAY_COLOR]
				if cols is PackedColorArray:
					for c: Color in cols:
						if absf(c.r - slate.r) + absf(c.g - slate.g) + absf(c.b - slate.b) < 0.02:
							boards += 1
							break
		var taps := a.find_children("Tappable", "Tappable", true, false)
		if taps.size() == a.points.size() and a.points.size() > 0:
			taps_ok += 1
		var card: Dictionary = (taps[0] as Tappable).provider.call() if not taps.is_empty() else {}
		if String(card.get("title", "")) == a.area_name:
			cards_ok += 1
	t.check(areas.size() == 5 and boards == 0, "none of the %d areas has a slate board (%d)" % [areas.size(), boards])
	t.check(taps_ok == areas.size() and cards_ok == areas.size(), "every tree, stone and tuft opens its area's card (%d and %d of %d areas)" % [taps_ok, cards_ok, areas.size()])
	t.check(not Models.has("sign") and not ("sign_position" in areas[0]), "the sign is no model any more, and an area has no place for one")
	var decor: Node = t._node("World/Decor")
	var signs := 0
	if decor != null:
		for c in decor.get_children():
			if String(c.get("model_id")) == "sign":
				signs += 1
	t.check(decor != null and signs == 0, "and none stands in front of the stand")


## "I want a setting to make the camera closer or more far away." Settings
## has a "Camera distance" slider, 70% to 130% of the usual view; the camera
## glides to it, and characters still appear out of sight at the farthest.
func _camera_setting() -> void:
	print("-- play-test 24: a setting for the camera's distance")
	var key := ProfileManager.CAMERA_KEY
	var PM := ProfileManager
	t.check(int(PM.DEFAULT_SETTINGS[key]) == 100 and PM.CAMERA_NEAR == 70 and PM.CAMERA_FAR == 130, "the usual view is 100%; the setting goes from 70% to 130%")
	var junk_ok := true
	for v: Variant in [75, 60, 140, 1.3, 0.7, true, "far", null, -100, 105.5]:
		junk_ok = junk_ok and PM.valid_camera(v) == 100
	t.check(junk_ok and PM.valid_camera(70) == 70 and PM.valid_camera(130.0) == 130 and PM.valid_camera(90) == 90, "a stored value that is no step of the slider is read as 100%")
	var rig := t._node("CameraRig") as CameraRig
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	if rig == null or stand == null:
		t.check(false, "the camera and the stand are there")
		return
	PM.set_setting(key, 100)
	rig.set("_pullback", 0.0)
	var usual: float = rig.call("_desired_size")
	var reach_usual := 0.0
	for p: Vector3 in stand.spawn_points():
		reach_usual = maxf(reach_usual, absf(p.x - stand.global_position.x))
	PM.set_setting(key, 130)
	var far: float = rig.call("_desired_size")
	t.check(absf(far - usual * 1.3) < 0.01, "at 130%% the camera shows 1.3 times as much (%.1f m high, %.1f m usually)" % [far, usual])
	var was_scale := Engine.time_scale
	Engine.time_scale = 1.0
	# (counted in frames: a loaded machine's frames are worth less than their
	# wall-clock time, and 2.6 s by the clock left it 0.3 m short in a full run)
	var started := rig.camera.size
	var frames := 0
	while absf(rig.camera.size - far) >= 0.05 and frames < 900:
		await t.get_tree().process_frame
		frames += 1
	Engine.time_scale = was_scale
	t.check(absf(rig.camera.size - far) < 0.05 and frames > 3 and absf(started - far) > 1.0,
		"it glides there by itself (from %.1f m to %.2f m in %d frames)" % [started, rig.camera.size, frames])
	var hidden := true
	var reach_far := 0.0
	for p: Vector3 in stand.spawn_points():
		hidden = hidden and SpawnPlanner.worst_distance_outside(p, rig.bounds()) >= Config.SPAWN_MARGIN - 0.01
		reach_far = maxf(reach_far, absf(p.x - stand.global_position.x))
	t.check(hidden and stand.spawn_points().size() >= 1 and reach_far > reach_usual + 1.0,
		"customers still appear out of sight: further down the road (%.0f m from the stand, %.0f m usually)" % [reach_far, reach_usual])
	PM.set_setting(key, 70)
	var near: float = rig.call("_desired_size")
	var back := 0.0
	for p: Vector3 in stand.spawn_points():
		back = maxf(back, absf(p.x - stand.global_position.x))
	t.check(absf(near - usual * 0.7) < 0.01 and absf(back - reach_usual) < 0.01, "at 70%% it shows 0.7 times as much (%.1f m), and customers appear where they usually do" % near)
	PM.set_setting(key, 500)
	t.check(int(PM.get_setting(key)) == 130, "a value past the end is clamped (%d)" % int(PM.get_setting(key)))
	# Kept in the profile, and read back.
	PM.set_setting(key, 120)
	PM.load_profile()
	t.check(int(PM.get_setting(key)) == 120 and is_equal_approx(PM.camera_distance(), 1.2), "the profile keeps it (%d%%)" % int(PM.get_setting(key)))
	# The slider in Settings.
	var card: FitPanel = (load("res://menus/settings.tscn") as PackedScene).instantiate()
	t.add_child(card)
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var slider := card.find_child("Slider_" + key, true, false) as Range
	t.check(slider != null and slider.min_value == 70.0 and slider.max_value == 130.0 and slider.step == 10.0 and int(slider.value) == 120,
		"Settings has a \"Camera distance\" slider from 70 to 130, at the stored value")
	if slider != null:
		slider.value = 80
		var shown := ""
		for l: Node in slider.get_parent().get_children():
			if l is Label:
				shown = (l as Label).text
		t.check(int(PM.get_setting(key)) == 80 and shown == "80%" and absf(float(rig.call("_desired_size")) - usual * 0.8) < 0.01, "moving it changes the camera at once, and it reads %s" % shown)
	card.queue_free()
	PM.set_setting(key, 100)


## "The main picture with the barn should use the new style of the barn. also
## the guy running in the loading screen should run without carrots."
func _loading_picture() -> void:
	print("-- play-test 24: the picture's barn is of blocks, and the runner carries nothing")
	var tex := load(LoadingScreen.BACKGROUND) as Texture2D
	var img := tex.get_image() if tex != null else null
	if img == null:
		t.check(false, "the loading picture is there")
		return
	if img.is_compressed():
		img.decompress()
	var k := img.get_width() / 1536.0
	var red := 0
	var block := 0
	var roof := 0
	var door := 0
	# The barn stands between x 420 and 760, y 520 and 730 of the 1536 picture.
	for y in range(int(520 * k), int(730 * k)):
		for x in range(int(420 * k), int(760 * k)):
			var c := img.get_pixel(x, y)
			if _near(c, Color("d9503c")) or _near(c, Color("b83b29")):
				red += 1
			elif _near(c, Color("c6beb3")):
				block += 1
			elif _near(c, Color("bcbeb6")):
				roof += 1
			elif _near(c, Color("969c9c")):
				door += 1
	t.check(red == 0 and block > 6000 * k * k and roof > 6000 * k * k and door > 1500 * k * k,
		"the picture's barn: no red boards (%d), block wall (%d), uralita roof (%d), galvanised door (%d pixels)" % [red, block, roof, door])
	var screen := SceneRouter.loading_screen()
	var farmer: CharacterPortrait = screen.get("_farmer") if screen != null else null
	t.check(farmer != null and farmer.carry == CharacterRig.Carry.NONE and farmer.rig.get_node_or_null("Carrots") == null and farmer.run_ratio > 0.5,
		"the loading screen's farmer runs with nothing on his back")


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02
