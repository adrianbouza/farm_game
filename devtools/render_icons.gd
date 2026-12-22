extends Node
## Dev tool: renders every item / upgrade model to art/icons/<id>.png.
## Run (needs a window, not --headless):
##   godot --path . res://devtools/render_icons.tscn
## With "-- --app-icon" it makes the 1024 px app icon (opaque, as the App
## Store requires) from art/app_icon_source.png instead, and a 128 px copy at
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
			"up_scythe", "up_tools", "wheelbarrow", "bicycle", "up_golden", "trough_feed", "up_pump", "up_deals", "up_piggy", "up_hut", "icon_workers", "up_fence", "pad_land", "pad_marco"]:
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


## The app icon is the user's own picture (play-test 24: a hórreo on its
## stone legs, seedlings and a watering can; "use this as the app icon"),
## kept as art/app_icon_source.png: a rounded green tile on white paper. The
## App Store wants a square, opaque picture and rounds it itself, so the
## tile is cut out of the paper, its rounded corners are filled with its own
## green, and it is saved at 1024 px and at 128 px. (Until then the icon was
## painted here from the `app_icon_barn` model: a red barn on a hill.)
const ICON_SOURCE := "res://art/app_icon_source.png"


func _app_icon(path: String) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(ICON_SOURCE))
	if img == null:
		push_error("no picture at " + ICON_SOURCE)
		return
	img.convert(Image.FORMAT_RGBA8)
	var icon := icon_from(img)
	icon.save_png(path)
	var small := icon.duplicate() as Image
	small.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	small.save_png(path.replace("_1024", "_128"))
	print("app icon saved: ", path)


static func _paper(c: Color) -> bool:
	return c.a < 0.5 or (c.r > 0.9 and c.g > 0.9 and c.b > 0.9)


## The picture's tile, square to its corners, 1024 px and opaque.
static func icon_from(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	# The tile: the first and last pixels that are not paper, along the middle.
	var x0 := 0
	while x0 < w - 1 and _paper(img.get_pixel(x0, h / 2)):
		x0 += 1
	var x1 := w - 1
	while x1 > 0 and _paper(img.get_pixel(x1, h / 2)):
		x1 -= 1
	var y0 := 0
	while y0 < h - 1 and _paper(img.get_pixel(w / 2, y0)):
		y0 += 1
	var y1 := h - 1
	while y1 > 0 and _paper(img.get_pixel(w / 2, y1)):
		y1 -= 1
	var inset := 3      # (the tile's soft edge)
	var side := mini(x1 - x0, y1 - y0) + 1 - inset * 2
	var cx := (x0 + x1) / 2
	var cy := (y0 + y1) / 2
	var tile := img.get_region(Rect2i(cx - side / 2, cy - side / 2, side, side))
	# Its ground colour, from the plain strip under its top edge.
	var sum := Vector3.ZERO
	var n := 0
	for x in range(int(side * 0.3), int(side * 0.7), 4):
		for y in range(6, 18, 3):
			var c := tile.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	var ground := Color(sum.x / n, sum.y / n, sum.z / n)
	# The corners are rounded on paper: square them with the ground colour
	# (the phone rounds the icon itself). Paper and its soft edge are bluer
	# than the ground, nothing else in a corner is.
	var reach := 0
	while reach < side / 2 and tile.get_pixel(reach, 1).b > ground.b + 0.05:
		reach += 1
	reach += 24
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(side - reach, 0), Vector2i(0, side - reach), Vector2i(side - reach, side - reach)]:
		# What is paper here, or the soft edge between paper and tile...
		var paper := {}
		for y in reach:
			for x in reach:
				var px := tile.get_pixel(corner.x + x, corner.y + y)
				if px.a < 0.99 or px.b > ground.b + 0.03:
					paper[Vector2i(x, y)] = true
		# ... and three pixels round it, so no pale line is left.
		var paint := {}
		for at: Vector2i in paper:
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var q := at + Vector2i(dx, dy)
					if q.x >= 0 and q.y >= 0 and q.x < reach and q.y < reach:
						paint[q] = true
		# The tile's own green beside this corner.
		var local := Vector3.ZERO
		var count := 0
		for y in reach:
			for x in reach:
				if not paint.has(Vector2i(x, y)):
					var c := tile.get_pixel(corner.x + x, corner.y + y)
					if absf(c.r - ground.r) + absf(c.g - ground.g) + absf(c.b - ground.b) < 0.12:
						local += Vector3(c.r, c.g, c.b)
						count += 1
		var green := Color(local.x / count, local.y / count, local.z / count) if count > 0 else ground
		for at: Vector2i in paint:
			tile.set_pixel(corner.x + at.x, corner.y + at.y, green)
	# The straight edges: a line of paper may be left along them.
	for k in side:
		for d in 3:
			for at: Vector2i in [Vector2i(k, d), Vector2i(k, side - 1 - d), Vector2i(d, k), Vector2i(side - 1 - d, k)]:
				var px := tile.get_pixel(at.x, at.y)
				if px.a < 0.99 or px.b > ground.b + 0.03:
					tile.set_pixel(at.x, at.y, ground)
	tile.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	tile.convert(Image.FORMAT_RGB8)       # opaque, as the App Store requires
	return tile
