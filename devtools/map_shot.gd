extends Node
## Dev tool: saves pictures of the map itself (no bot).
##   godot --path . res://devtools/map_shot.tscn -- --test --out=/dir [--open] [--size=40] [--at=x,z]
## --open unlocks everything first. Without --at it also saves a wide overview.
## Play-test 3: "--views=name:x:z:size;..." saves one close-up per view in the
## same run, "--top" looks straight down (a plan of the map), "--stand=N" stops
## the Farm Stand at a look (0 stand .. 3 store), "--inside" puts the farmer in
## the market hall (its roof fades away).

func _ready() -> void:
	var out := "user://shots"
	var size := 0.0
	var at: Variant = null
	var views: Array = []
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--size="):
			size = float(a.trim_prefix("--size="))
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split_floats(",")
			at = Vector3(v[0], 0, v[1])
		if a.begins_with("--views="):
			for item in a.trim_prefix("--views=").split(";", false):
				var f := item.split(":")
				views.append([f[0], Vector3(float(f[1]), 0, float(f[2])), float(f[3])])
	DirAccess.make_dir_recursive_absolute(out)
	Config.unlock_camera_pan = false
	GameState.load_world()
	SaveManager.current_slot = 1
	SaveManager.delete_slot(1)
	GameState.reset_state()
	# "--house=N" (with --open) stops the Farmhouse at a look: -1 the starting
	# cottage, 0 just restored, 1 porch, 2 kitchen, 3 grand.
	var house := 3
	var stand := 3
	for a in args:
		if a.begins_with("--house="):
			house = int(a.trim_prefix("--house="))
		if a.begins_with("--stand="):
			stand = int(a.trim_prefix("--stand="))
	if "--open" in args:
		for u in GameState.unlock_order:
			if u.stage_group == &"farmhouse" and GameState.stages_of(&"farmhouse").find(u) >= house:
				continue
			if u.stage_group == &"stand" and GameState.stages_of(&"stand").find(u) >= stand:
				continue
			GameState.unlock(u.id)
		for r in GameState.restoration_order:
			if r.id == &"farmhouse" and house < 0:
				continue
			GameState.complete_restoration(r.id)
	var main: Node3D = (load("res://worlds/green_valley/map.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	var tag := "open" if "--open" in args else "new"
	if house != 3:
		tag += "_house%d" % house
	if stand != 3:
		tag += "_stand%d" % stand
	var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
	if "--nohud" in args:
		(main.get_node("HUD") as CanvasLayer).visible = false
	if "--nolabels" in args:
		# Plan views: no count badges or 3D labels over the map.
		for n in main.find_children("*", "Label3D", true, false) + main.find_children("*", "Sprite3D", true, false):
			(n as Node3D).visible = false
	if "--inside" in args:
		var player := main.get_node("Player") as Node3D
		var hall := main.get_node("World/FarmStand") as Node3D
		player.global_position = hall.global_position + Vector3(4.0, 0, -1.0)
		tag += "_inside"
		await get_tree().create_timer(1.2).timeout
	if "--top" in args:
		rig.camera.basis = Basis(Vector3.RIGHT, -PI * 0.5)
		rig.camera.position = Vector3(0, 90, 0)
		tag += "_top"
	if views.is_empty():
		await _save(out + "/map_%s_play.png" % tag)
		rig.set_process(false)
		if at != null:
			rig.global_position = at
		rig.camera.size = size if size > 0.0 else 46.0
		await get_tree().create_timer(0.4).timeout
		await _save(out + "/map_%s_wide.png" % tag)
	else:
		rig.set_process(false)
		for v: Array in views:
			rig.global_position = v[1]
			rig.camera.size = v[2]
			await get_tree().create_timer(0.3).timeout
			await _save(out + "/%s_%s.png" % [tag, v[0]])
	get_tree().quit()


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
