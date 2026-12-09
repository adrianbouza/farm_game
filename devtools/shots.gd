extends Node
## Dev tool: plays the game with the bot and saves screenshots.
##   godot --path . res://devtools/shots.tscn -- --test --out=/some/dir [--late]
##   (--fake-safe=44,30,36,21 adds notch margins, in logical units)
##
## v4 check screens (Section 2.5): every HUD state and panel with --ui, every
## menu screen with --menus, at the size given by Godot's own --resolution:
##   godot --path . --resolution 360x640 devtools/shots.tscn -- --test --ui --out=/some/dir
## Sizes to capture: 360x640, 390x844, 844x390, 768x1024, 1920x1080. On a
## small monitor use twice the size and say what the window stands for, e.g.
##   --resolution 720x1280 ... -- --test --ui --device=phone
## (--device=phone|tablet is read by UiScale; the layout is the same, sharper.)

var _out := "user://shots"
var _main: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		# --fake-safe=left,top,right,bottom: pretend the screen has a notch.
		if a.begins_with("--fake-safe="):
			var v := a.trim_prefix("--fake-safe=").split_floats(",")
			if v.size() == 4:
				Config.fake_safe_margins = Vector4(v[0], v[1], v[2], v[3])
	Config.unlock_camera_pan = false
	if Config.fake_safe_margins != null:
		_notch_overlay(Config.fake_safe_margins)
	if "--preview" in OS.get_cmdline_user_args():
		# Paints the picture slot cards show before a farm has a thumbnail.
		GameState.load_world()
		var w := GameState.world_data
		var show: Node3D = (load(w.showcase_scene) as PackedScene).instantiate()
		show.set("orbit_degrees_per_second", 0.0)
		add_child(show)
		await _wait(1.0)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://worlds/%s/preview.png" % w.id)
		print("preview saved")
		get_tree().quit()
		return
	if "--menus" in OS.get_cmdline_user_args():
		await _menus()
		get_tree().quit()
		return
	Config.save_enabled = false
	GameState.load_world()
	SaveManager.farm_name = "Sunny Hollow Farm"
	SaveManager.appearance = AppearanceData.preset(1).to_dict()
	_main = (load(GameState.world_data.map_scene) as PackedScene).instantiate()
	add_child(_main)
	if "--jobs" in OS.get_cmdline_user_args():
		await _jobs()
		get_tree().quit()
		return
	if "--ui" in OS.get_cmdline_user_args():
		await _ui()
		get_tree().quit()
		return
	if "--stations" in OS.get_cmdline_user_args():
		await _stations()
		get_tree().quit()
		return
	var bot := FarmBot.new()
	bot.main = _main
	bot.player = _main.get_node("Player")
	add_child(bot)
	if "--v2" in OS.get_cmdline_user_args():
		await _v2(bot)
	elif "--late" in OS.get_cmdline_user_args():
		await _late(bot)
	else:
		await _early(bot)
	get_tree().quit()


func _early(_bot: FarmBot) -> void:
	await _wait(1.0)
	await _shot("01_start")
	await _wait(5.0)
	await _shot("02_harvest")
	await _wait(6.0)
	await _shot("03_stock")
	await _wait(6.0)
	await _shot("04_serve")
	await _wait(8.0)
	await _shot("05_later")
	await _wait(10.0)
	await _shot("06_later")
	var hud := _main.get_node("HUD")
	hud._settings.open()
	await _wait(0.5)
	await _shot("07_settings")
	hud._settings.close()
	hud._welcome.show_earnings(12345, 5400.0)
	await _wait(0.5)
	await _shot("08_welcome")
	hud._welcome.close()
	hud.open_pause()
	await _wait(0.5)
	await _shot("09_pause")
	hud._pause.emit_signal("outfit_requested")
	await _wait(0.6)
	await _shot("10_outfit")
	hud._editor.emit_signal("cancelled")
	hud._pause.close()
	hud._upgrade_panel.open()
	await _wait(0.5)
	await _shot("11_upgrades")
	hud._upgrade_panel.close()
	hud._orders.open()
	await _wait(0.5)
	await _shot("12_orders")


## The HUD and every in-game panel, for the layout check of v4 (Section 2.5).
func _ui() -> void:
	var hud := _main.get_node("HUD")
	var view := get_viewport().get_visible_rect().size
	print("window ", get_tree().root.size, "  logical ", view, "  device ", UiScale.device, "  portrait ", UiScale.portrait)
	GameState.add_money(1234)
	await _wait(1.2)
	await _shot("u01_hud_goal_open")
	hud.show_banner("Golden Acres unlocked!")
	hud.show_ticket("+$12")
	await _wait(0.5)
	await _shot("u02_hud_toast")
	await _wait(5.0)
	hud.show_banner("Welcome back! A gift is waiting by the stand")
	await _wait(0.5)
	await _shot("u03_hud_goal_folded")
	hud._upgrade_panel.open()
	await _wait(0.6)
	await _shot("u04_upgrades")
	hud._upgrade_panel.close()
	hud._orders.open()
	await _wait(0.6)
	await _shot("u05_orders")
	hud._orders.close()
	hud.open_pause()
	await _wait(0.6)
	await _shot("u06_pause")
	hud._pause.emit_signal("settings_requested")
	await _wait(0.6)
	await _shot("u07_settings")
	hud._settings.close()
	await _wait(0.4)
	hud._pause.emit_signal("outfit_requested")
	await _wait(0.9)
	await _shot("u08_outfit")
	hud._editor.emit_signal("cancelled")
	hud._pause.close()
	hud._welcome.show_earnings(12345, 5400.0)
	await _wait(0.6)
	await _shot("u09_welcome_back")
	hud._welcome.close()
	await _wait(0.4)
	# Info card: the first tappable thing in the world.
	for t in _main.find_children("*", "Area3D", true, false):
		if t is Tappable and (t as Tappable).is_visible_in_tree() and (t as Tappable).collision_layer != 0:
			hud.info_card().open(t)
			break
	await _wait(0.6)
	await _shot("u10_info_card")
	hud.info_card().close()
	hud.toggle_debug()
	await _wait(0.4)
	await _shot("u12_debug_overlay")


## Front end: every screen of the new game flow, with real slot files in the
## test save folder (user://test/).
func _menus() -> void:
	# The router swaps the current scene, so this tool first moves out of it.
	await get_tree().process_frame
	var tree := get_tree()
	var dummy := Node.new()
	tree.root.add_child(dummy)
	tree.current_scene = dummy
	reparent(tree.root)
	for n in range(1, Config.SLOT_COUNT + 1):
		SaveManager.delete_slot(n)
	await SceneRouter.go_home()
	await _wait(1.2)
	await _shot("m01_home_fresh")
	await SceneRouter.go("slots")
	await _wait(0.6)
	await _shot("m02_slots_empty")
	SceneRouter.begin_new_game(1)
	await _wait(0.8)
	await _shot("m04_farmer_editor")
	SceneRouter.draft["appearance"] = AppearanceData.preset(3).to_dict()
	SceneRouter.go("name_farm")
	await _wait(0.8)
	await _shot("m05_name_farm")
	# Two farms on disk, then the filled cards and the home screen with Continue.
	SaveManager.create_slot(1, "Sunny Hollow Farm", AppearanceData.preset(3).to_dict())
	SaveManager.close_slot()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.slot_path(1)))
	d["money"] = 4321
	d["hearts"] = 7
	d["play_time_s"] = 11520
	SaveManager.write_atomic(SaveManager.slot_path(1), JSON.stringify(d))
	SaveManager.create_slot(3, "Mossy Creek Farm", AppearanceData.preset(4).to_dict())
	SaveManager.close_slot()
	for n in [2, 4, 5]:
		SaveManager.create_slot(n, "Farm number %d" % n, AppearanceData.preset(n).to_dict())
		SaveManager.close_slot()
	await SceneRouter.go("slots")
	await _wait(0.8)
	await _shot("m06_slots_filled")
	var slots: Node = get_tree().current_scene.call("current_screen")
	slots.call("ask_delete", 3)
	await _wait(0.5)
	await _shot("m07_delete_confirm")
	await SceneRouter.go_home()
	await _wait(1.0)
	await _shot("m08_home_continue")
	SceneRouter.go("credits")
	await _wait(0.5)
	await _shot("m09_credits")
	for c in get_tree().root.find_children("*", "Control", true, false):
		if c is FitPanel and (c as FitPanel).is_open():
			(c as FitPanel).close()
	await _wait(0.5)
	SceneRouter.go("settings")
	await _wait(0.8)
	await _shot("m10_settings")
	# The loading screen, as it stands while a farm loads.
	var loading := SceneRouter.loading_screen()
	loading.show_now(true, AppearanceData.preset(3).to_dict())
	loading.set_progress(0.62)
	await _wait(0.7)
	await _shot("m11_loading")
	loading.hide_now()
	for n in range(1, Config.SLOT_COUNT + 1):
		SaveManager.delete_slot(n)


## Every helper job side by side, in colour and in greyscale (each job must be
## identifiable by silhouette, hat and tool alone).
func _jobs() -> void:
	var player: Player = _main.get_node("Player")
	player.global_position = Vector3(0, 0, 9.5)
	var jobs := ["harvester", "carrier", "cashier", "feeder", "lumberjack", "quarry_worker", "builder", "loader"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var holder := Node3D.new()
	_main.add_child(holder)
	for i in jobs.size():
		var rig := CharacterRig.new()
		holder.add_child(rig)
		rig.apply(AppearanceData.random(rng), Helper.outfit_for(StringName(jobs[i])))
		rig.position = Vector3(-7.0 + i * 2.0, 0, 12.5)
		rig.rotation.y = PI * 0.25
		rig.snap()
	for i in 6:
		var rig := CharacterRig.new()
		holder.add_child(rig)
		rig.apply(AppearanceData.random(rng))
		rig.position = Vector3(-5.0 + i * 2.0, 0, 14.5)
		rig.rotation.y = PI * 0.25
		rig.snap()
	await _wait(1.0)
	await _shot("jobs_colour")
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var grey := ColorRect.new()
	grey.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform sampler2D screen : hint_screen_texture, filter_linear;\nvoid fragment() { vec3 c = texture(screen, SCREEN_UV).rgb; COLOR = vec4(vec3(dot(c, vec3(0.299, 0.587, 0.114))), 1.0); }"
	mat.shader = sh
	grey.material = mat
	layer.add_child(grey)
	await _wait(0.3)
	await _shot("jobs_grey")


func _late(bot: FarmBot) -> void:
	bot.enabled = false
	var player: Player = _main.get_node("Player")
	player.auto_move = null
	GameState.add_money(250000)
	preload("res://scripts/ui/debug_overlay.gd").unlock_all()
	Engine.time_scale = 6.0
	await _wait(60.0)
	Engine.time_scale = 1.0
	for spot: Array in [["home", Vector3(0, 0, 9.5)], ["stand", Vector3(6, 0, 11)], ["mill", Vector3(-23, 0, 10)],
			["kitchen", Vector3(24, 0, 10)], ["bakery", Vector3(-12, 0, -12)], ["jam", Vector3(12, 0, -12)]]:
		player.global_position = spot[1]
		await _wait(1.6)
		await _shot("late_" + spot[0])
	_main.get_node("HUD")._upgrade_panel.open()
	await _wait(0.5)
	await _shot("late_upgrades")


func _v2(bot: FarmBot) -> void:
	bot.enabled = false
	var player: Player = _main.get_node("Player")
	player.auto_move = null
	var hud := _main.get_node("HUD")
	# Early v2: Woodlot open, sawmill half rebuilt, loading bay with an order.
	GameState.add_money(3000)
	for id: StringName in [&"helper_hut", &"block_2", &"seeds_wheat", &"gate_woodlot", &"loading_bay", &"horreo_1"]:
		GameState.unlock(id)
	var site: RestorationSite = _main.get_node("World/Sites/SiteSawmill")
	site.finish_stage()
	site.state()["mats"] = {"log": 11}
	site.call("_after_progress")
	(_main.get_node("World/Orders/PickupBay") as VehicleBay).state()["t"] = 0.0
	await _wait(1.0)
	player.global_position = Vector3(-26, 0, 39.5)
	await _wait(5.0)
	await _shot("v2_woodlot_site")
	hud.call("tap", get_viewport().get_camera_3d().unproject_position(site.global_position + Vector3(0, 0.6, 0)))
	await _wait(0.6)
	await _shot("v2_info_card")
	if "--quick" in OS.get_cmdline_user_args():
		return
	hud.call("info_card").close()
	player.global_position = Vector3(24, 0, 27.6)
	await _wait(2.0)
	await _shot("v2_loading_bay")
	player.global_position = Vector3(-6, 0, 24.8)
	await _wait(1.6)
	await _shot("v2_commons")
	# Everything.
	GameState.add_money(250000)
	GameState.add_hearts(40)
	preload("res://scripts/ui/debug_overlay.gd").unlock_all()
	for pen: AnimalPen in get_tree().get_nodes_in_group("pens"):
		for i in 12:
			pen.feed.push(pen.data.feed_items[0])
			pen.water.push(&"water")
	Engine.time_scale = 6.0
	await _wait(70.0)
	Engine.time_scale = 1.0
	for spot: Array in [["barnyard_west", Vector3(-8, 0, 41)], ["barnyard_east", Vector3(9, 0, 40)], ["woodlot", Vector3(-28, 0, 40)],
			["quarry", Vector3(28, 0, 41)], ["meadow", Vector3(0, 0, 61)], ["bridge", Vector3(0, 0, 50)], ["commons_west", Vector3(-24, 0, 27)],
			["commons_mid", Vector3(-6, 0, 27)], ["stall", Vector3(10, 0, 28.5)], ["bay", Vector3(28, 0, 27.5)], ["station", Vector3(-33, 0, 42)],
			["harbour", Vector3(28, 0, 48)], ["bakery", Vector3(-14, 0, -12)]]:
		player.global_position = spot[1]
		await _wait(1.8)
		await _shot("v2_" + spot[0])
	hud._upgrade_panel.open()
	await _wait(0.5)
	await _shot("v2_upgrades")


## Red strips over the pretend notch / home-indicator areas.
func _notch_overlay(m: Vector4) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var view := get_viewport().get_visible_rect().size
	for r: Rect2 in [Rect2(0, 0, m.x, view.y), Rect2(0, 0, view.x, m.y), Rect2(view.x - m.z, 0, m.z, view.y), Rect2(0, view.y - m.w, view.x, m.w)]:
		var c := ColorRect.new()
		c.color = Color(1, 0, 0, 0.35)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.position = r.position
		c.size = r.size
		layer.add_child(c)


## The Workers Hut and its panel (Hire, Team, Hut), the Upgrades menu and the
## Seed Hut (play-test 5: no door mats, a building's card or the
## hammer menu opens its upgrades).
func _stations() -> void:
	var hud := _main.get_node("HUD")
	await _wait(1.0)
	for id in [&"block_2", &"seeds_wheat", &"wheat_shelf", &"helper_hut", &"stone_mill"]:
		GameState.unlock(id)
	GameState.add_money(400)
	await _wait(1.0)
	var hut := UpgradeStation.hut(get_tree())
	var player := _main.get_node("Player") as Node3D
	player.global_position = hut.building().global_position + Vector3(0, 0, 4.8)
	await _wait(1.0)
	await _shot("s01_workers_hut")
	hut.open_panel()
	await _wait(1.0)
	await _shot("s02_hut_hire")
	GameState.hire_worker(&"harvester_carrot_1")
	await _wait(0.4)
	await _shot("s03_hired_walks_out")
	var panel: FitPanel = hud.call("upgrade_panel")
	panel.call("_select_tab", "Team")
	await _wait(0.4)
	await _shot("s04_hut_team")
	panel.call("_select_tab", "Helpers")
	await _wait(0.4)
	await _shot("s05_hut_upgrades")
	panel.close()
	await _wait(3.0)
	await _shot("s06_hired_on_the_way")
	hud.call("open_upgrades_menu")
	await _wait(0.8)
	await _shot("s07_upgrades_menu")
	panel.close()
	var corner := _main.get_node("World/Buildings/SeedHut/StallCarrot") as Node3D
	player.global_position = corner.global_position + Vector3(1.6, 0, 0)
	await _wait(1.2)
	await _shot("s08_seed_hut")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	img.save_png(_out.path_join(shot_name + ".png"))
	print("shot ", shot_name, "  money=", GameState.money, "  draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  fps=", Engine.get_frames_per_second())
