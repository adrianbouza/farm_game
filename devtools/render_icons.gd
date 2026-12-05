extends Node
## Dev tool: renders every item / upgrade model to art/icons/<id>.png.
## Run (needs a window, not --headless):
##   godot --path . res://devtools/render_icons.tscn

const SIZE := 160


func _ready() -> void:
	var jobs: Dictionary = {"cash": "item_cash", "shelf": "shelf", "heart": "icon_heart"}
	for id in GameState.items:
		jobs[String(id)] = "item_" + String(id)
	for m in ["up_basket", "up_shoes", "up_hands", "up_boots", "up_bags", "up_coffee", "up_fertiliser", "up_sign", "up_labels", "up_night",
			"up_scythe", "up_tools", "wheelbarrow", "up_golden", "trough_feed", "up_pump", "up_deals", "up_belt"]:
		jobs[m] = m
	for r: RestorationData in GameState.restoration_order:
		jobs["restore_" + String(r.id)] = r.model
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/icons"))
	for file_name: String in jobs:
		await _render(jobs[file_name], "res://art/icons/%s.png" % file_name)
	print("icons rendered: ", jobs.size())
	get_tree().quit()


func _render(model_id: String, path: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.3
	vp.add_child(sun)
	var mi := MeshKit.instance(Models.parts(model_id), "model_" + model_id)
	vp.add_child(mi)
	var aabb := mi.mesh.get_aabb()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.basis = Basis(Vector3.UP, deg_to_rad(35.0)) * Basis(Vector3.RIGHT, deg_to_rad(-32.0))
	cam.size = maxf(aabb.size.length() * 1.02, 0.3)
	vp.add_child(cam)
	cam.position = aabb.get_center() + cam.basis.z * 10.0
	cam.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(path)
	vp.queue_free()
