extends Node
## Dev tool: plays the game with the bot and saves screenshots.
##   godot --path . res://devtools/shots.tscn -- --test --out=/some/dir [--late]

var _out := "user://shots"
var _main: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	Config.save_enabled = false
	Config.unlock_camera_pan = false
	GameState.reset_state()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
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
	_main.get_node("HUD")._settings.open()
	_main.get_node("HUD")._settings._toggle("god_mode")
	await _wait(0.4)
	await _shot("07_settings")
	_main.get_node("HUD")._settings.close()
	_main.get_node("HUD")._welcome.show_earnings(12345, 5400.0)
	await _wait(0.4)
	await _shot("08_welcome")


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
	for id: StringName in [&"carrot_field_2", &"helper_hut", &"gate_golden_acres", &"gate_woodlot", &"loading_bay", &"storage_shed"]:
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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	img.save_png(_out.path_join(shot_name + ".png"))
	print("pixel ", img.get_pixel(300, 440).to_html(false), " ", img.get_pixel(880, 470).to_html(false))
	print("shot ", shot_name, "  money=", GameState.money, "  draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  fps=", Engine.get_frames_per_second())
