extends Node
## Loads the map headless and prints the v4 world checks (walking distances,
## fronts facing walkable ground, spawn points out of sight).
##
##   godot --headless --path . res://devtools/world_check.tscn -- --test [--all]
##
## Exit code 1 when a check fails. The same checks run in the test suite.

func _ready() -> void:
	GameState.load_world()
	SaveManager.current_slot = 1
	SaveManager.delete_slot(1)
	GameState.land_all = true          # (play-test 23: the whole map, as these checks were written for)
	GameState.reset_state()
	var main: Node3D = (load("res://worlds/green_valley/map.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 10:
		await get_tree().physics_frame
	var failed := 0
	if has_node("/root/WorldChecks") or ResourceLoader.exists("res://tests/world_checks.gd"):
		var checks: Object = (load("res://tests/world_checks.gd") as GDScript).new()
		var lines: Array = await checks.call("run_all", main, OS.get_cmdline_user_args().has("--all"))
		for l: Dictionary in lines:
			if not bool(l["ok"]) or OS.get_cmdline_user_args().has("--verbose"):
				print(("ok    " if l["ok"] else "FAIL  ") + String(l["text"]))
			if not bool(l["ok"]):
				failed += 1
		print("world checks: %d lines, %d failed" % [lines.size(), failed])
	get_tree().quit(1 if failed > 0 else 0)
