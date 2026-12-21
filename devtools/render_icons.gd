extends Node
## Dev tool: renders every item / upgrade model to art/icons/<id>.png.
## Run (needs a window, not --headless):
##   godot --path . res://devtools/render_icons.tscn
## With "-- --app-icon" it paints the 1024 px app icon (opaque, as the App
## Store requires) to art/app_icon_1024.png instead, and a 128 px copy to
## art/app_icon_128.png: the project's own icon (the window's and the web
## page's), the only one that travels inside the game's data.

const SIZE := 160


func _ready() -> void:
	if "--app-icon" in OS.get_cmdline_user_args():
		await _app_icon("res://art/app_icon_1024.png")
		get_tree().quit()
		return
	var jobs: Dictionary = {"cash": "item_cash", "shelf": "shelf", "heart": "icon_heart"}
	for id in GameState.items:
		jobs[String(id)] = "item_" + String(id)
	for m in ["up_basket", "up_shoes", "up_hands", "up_boots", "up_bags", "up_coffee", "up_fertiliser", "up_sign", "up_labels", "up_night",
			"up_scythe", "up_tools", "wheelbarrow", "bicycle", "up_golden", "trough_feed", "up_pump", "up_deals", "up_piggy", "up_hut", "icon_workers", "up_fence"]:
		jobs[m] = m
	for r: RestorationData in GameState.restoration_order:
		jobs["restore_" + String(r.id)] = r.model
	# Job badges: the tool of each helper outfit.
	for job: String in ["harvester", "carrier", "cashier", "feeder", "lumberjack", "quarry_worker", "builder", "loader", "gardener"]:
		var o := load("res://characters/outfits/%s.tres" % job) as OutfitData
		if o != null and o.prop_scene != null:
			jobs["job_" + job] = (o.prop_scene.instantiate() as ProceduralModel).model_id
	# (play-test 21: the sickle held in the hand reads as broken sticks or a
	# question mark at the size of a badge: a basket of the harvest instead)
	jobs["job_harvester"] = "icon_harvest"
	jobs["trash"] = "icon_trash"
	# Play-test 15: what a pad builds, printed on its tile (PadTile).
	for pair: Array in [["pad_horreo", "horreo"], ["pad_seed_shed", "seed_shed"], ["pad_mill", "mill"], ["pad_kitchen", "kitchen"],
			["pad_bakery", "bakery"], ["pad_pickup", "veh_pickup"], ["pad_van", "veh_van"], ["pad_chicken", "animal_chicken"],
			["pad_cow", "animal_cow"], ["pad_pig", "animal_pig"], ["pad_sheep", "animal_sheep"],
			["pad_upgrade", "icon_upgrade"], ["pad_worker", "icon_worker"]]:
		jobs[pair[0]] = pair[1]
	# "-- --only=a,b" renders just those files.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var keep := {}
			for f in arg.trim_prefix("--only=").split(","):
				if jobs.has(f):
					keep[f] = jobs[f]
			jobs = keep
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


## The app icon: the red barn with a pile of carrots on a grassy hill under
## a blue sky. Square and opaque; iOS rounds the corners itself.
func _app_icon(path: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.transparent_bg = false
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("5fb8ec")
	sky_mat.sky_horizon_color = Color("cdeefc")
	sky_mat.ground_horizon_color = Color("cdeefc")
	sky_mat.ground_bottom_color = Color("6fb043")
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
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
	# Grassy hill.
	var hill := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 9.0
	sphere.height = 18.0
	sphere.radial_segments = 64
	sphere.rings = 32
	hill.mesh = sphere
	var grass := StandardMaterial3D.new()
	grass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grass.albedo_color = Color("7cc04a")
	hill.material_override = grass
	hill.position = Vector3(0, -9.0, 0)
	vp.add_child(hill)
	# (play-test 22: the Old Barn is concrete blocks now; the icon keeps the red barn)
	var barn := MeshKit.instance(Models.parts("app_icon_barn"), "model_app_icon_barn")
	vp.add_child(barn)
	var aabb := barn.mesh.get_aabb()
	barn.position = Vector3(-aabb.get_center().x, -aabb.position.y, -aabb.get_center().z)
	var w := aabb.size.x
	for i in 3:
		var carrot := MeshKit.instance(Models.parts("item_carrot"), "model_item_carrot")
		carrot.scale = Vector3.ONE * 2.6
		carrot.position = Vector3(-0.2 + i * 0.75, 0.02 + (0.28 if i == 1 else 0.0), aabb.size.z * 0.78 + absf(i - 1) * 0.2)
		carrot.rotation_degrees = Vector3(0, 70.0 + i * 20.0, 0)
		vp.add_child(carrot)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.basis = Basis(Vector3.UP, deg_to_rad(35.0)) * Basis(Vector3.RIGHT, deg_to_rad(-24.0))
	cam.size = w * 1.75
	vp.add_child(cam)
	cam.position = Vector3(0.35, aabb.size.y * 0.5, aabb.size.z * 0.2) + cam.basis.z * 20.0
	cam.make_current()
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	var small := img.duplicate() as Image
	small.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	small.save_png(path.replace("_1024", "_128"))
	print("app icon saved: ", path)
	vp.queue_free()
