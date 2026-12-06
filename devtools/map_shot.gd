extends Node
## Dev tool: saves pictures of the map itself (no bot).
##   godot --path . res://devtools/map_shot.tscn -- --test --out=/dir [--open] [--size=40] [--at=x,z]
## --open unlocks everything first. Without --at it also saves a wide overview.

func _ready() -> void:
	var out := "user://shots"
	var size := 0.0
	var at: Variant = null
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--size="):
			size = float(a.trim_prefix("--size="))
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split_floats(",")
			at = Vector3(v[0], 0, v[1])
	DirAccess.make_dir_recursive_absolute(out)
	Config.unlock_camera_pan = false
	GameState.load_world(WorldRegistry.DEFAULT_WORLD)
	SaveManager.current_slot = 1
	SaveManager.delete_slot(1)
	GameState.reset_state()
	if "--open" in args:
		for u in GameState.unlock_order:
			GameState.unlock(u.id)
		for r in GameState.restoration_order:
			GameState.complete_restoration(r.id)
	var main: Node3D = (load("res://worlds/green_valley/map.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	var tag := "open" if "--open" in args else "new"
	await _save(out + "/map_%s_play.png" % tag)
	var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
	rig.set_process(false)
	if at != null:
		rig.global_position = at
	rig.camera.size = size if size > 0.0 else 46.0
	await get_tree().create_timer(0.4).timeout
	await _save(out + "/map_%s_wide.png" % tag)
	get_tree().quit()


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
