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
	if "--late" in OS.get_cmdline_user_args():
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
	_main.get_node("HUD")._settings._toggle("unlimited_money")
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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out)
	img.save_png(_out.path_join(shot_name + ".png"))
	print("pixel ", img.get_pixel(300, 440).to_html(false), " ", img.get_pixel(880, 470).to_html(false))
	print("shot ", shot_name, "  money=", GameState.money, "  draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  fps=", Engine.get_frames_per_second())
