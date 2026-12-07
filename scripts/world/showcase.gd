class_name Showcase
extends Node3D
## Home screen background: a small pre-built corner of a world (fields, a
## barn, a few animals, helpers walking) under a slowly orbiting camera.
## It is not a save and runs no gameplay, so it loads fast. Each world has its
## own showcase.tscn that only sets the lists below.

@export var crop_models: PackedStringArray = []
@export var building_models: PackedStringArray = []
@export var animal_models: PackedStringArray = []
@export var animal_styles: PackedStringArray = []
@export var helper_jobs: PackedStringArray = []
@export var tree_models: PackedStringArray = ["tree", "pine", "bush"]
@export var orbit_degrees_per_second: float = 3.0

var _camera: Camera3D
var _yaw: float = 35.0
var _walkers: Array = []     # {rig, node, path, index, speed}


func _ready() -> void:
	_environment()
	_ground()
	_fields()
	_buildings()
	_pen()
	_scenery()
	_helpers()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 21.0
	_camera.far = 200.0
	add_child(_camera)
	_camera.make_current()
	_place_camera()
	Graphics.apply(self)
	ProfileManager.settings_changed.connect(func() -> void: Graphics.apply(self))


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = GameState.palette("sky", Config.COL_BORDER)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 12, 0)
	sun.light_energy = 0.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_bias = 0.06
	add_child(sun)


func _slab(r: Rect2, top: float, col: Color) -> Dictionary:
	return MeshKit.box(Vector3(r.size.x, 0.02, r.size.y), Vector3(r.get_center().x, top - 0.01, r.get_center().y), col)


func _ground() -> void:
	var ground := GameState.palette("ground", Config.COL_GRASS)
	var parts: Array = [_slab(Rect2(-120, -120, 240, 240), -0.04, GameState.palette("border", Config.COL_BORDER)), _slab(Rect2(-24, -17, 48, 34), 0.0, ground)]
	for i in 12:
		if i % 2 == 0:
			parts.append(_slab(Rect2(-24 + i * 4.0, -17, 4, 34), 0.004, ground.lerp(GameState.palette("ground_2", Config.COL_GRASS_2), 0.22)))
	var path := GameState.palette("path", Config.COL_PATH)
	parts.append(_slab(Rect2(-24, 3.4, 48, 2.6), 0.012, path))
	parts.append(_slab(Rect2(-1.3, -17, 2.6, 21), 0.012, path))
	var mi := MeshKit.instance(parts, "", "flat")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _fields() -> void:
	var spots := [Vector3(-12, 0, -4), Vector3(-12, 0, -11.5), Vector3(8.5, 0, 10.5), Vector3(-9, 0, 11)]
	for i in mini(spots.size(), crop_models.size()):
		var origin: Vector3 = spots[i]
		var soil := MeshKit.instance([
			MeshKit.box(Vector3(10.6, 0.06, 5.4), origin + Vector3(0, 0.01, 0), Config.COL_SOIL_BORDER),
			MeshKit.box(Vector3(10.0, 0.08, 4.8), origin + Vector3(0, 0.02, 0), Config.COL_SOIL)], "", "flat")
		soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(soil)
		for cx in 8:
			for cz in 4:
				if (cx * 7 + cz * 3 + i) % 9 == 0:
					continue      # a few harvested gaps
				var crop := MeshKit.model(crop_models[i], "sway")
				crop.position = origin + Vector3(-4.2 + cx * 1.2, 0.06, -1.8 + cz * 1.2)
				if crop is GeometryInstance3D:
					(crop as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(crop)


func _buildings() -> void:
	var spots := [[Vector3(9, 0, -9), 0.0], [Vector3(17, 0, -3), -25.0], [Vector3(-19, 0, 9), 20.0], [Vector3(2.5, 0, -13), 0.0]]
	for i in mini(spots.size(), building_models.size()):
		var b := MeshKit.model(building_models[i])
		b.position = spots[i][0]
		b.rotation_degrees.y = spots[i][1]
		add_child(b)
	# v5 (8.4): once a farm has the Grand Farmhouse, the home screen shows it.
	if bool(ProfileManager.notices.get("grand_farmhouse", false)):
		var house := Node3D.new()
		house.name = "GrandFarmhouse"
		house.add_child(MeshKit.model("farmhouse"))
		var extra: Array = []
		for lv in range(1, 4):
			extra.append_array(StageBuilding.house_parts(lv))
		house.add_child(MeshKit.instance(extra))
		house.position = Vector3(-9, 0, -10)
		house.rotation_degrees.y = 15.0
		add_child(house)


## A little fenced pen with wandering animals.
func _pen() -> void:
	var c := Vector3(14, 0, 9.5)
	var half := Vector2(4.5, 3.0)
	var parts: Array = []
	for x in range(-4, 6, 2):
		for z: float in [-half.y, half.y]:
			parts.append(MeshKit.box(Vector3(0.16, 0.9, 0.16), c + Vector3(x - 0.5, 0.45, z), Config.COL_WOOD_DARK))
	for z in range(-3, 4, 2):
		for x: float in [-half.x, half.x]:
			parts.append(MeshKit.box(Vector3(0.16, 0.9, 0.16), c + Vector3(x, 0.45, z), Config.COL_WOOD_DARK))
	for y: float in [0.35, 0.7]:
		parts.append(MeshKit.box(Vector3(half.x * 2, 0.1, 0.08), c + Vector3(0, y, -half.y), Config.COL_WOOD))
		parts.append(MeshKit.box(Vector3(half.x * 2, 0.1, 0.08), c + Vector3(0, y, half.y), Config.COL_WOOD))
		parts.append(MeshKit.box(Vector3(0.08, 0.1, half.y * 2), c + Vector3(-half.x, y, 0), Config.COL_WOOD))
		parts.append(MeshKit.box(Vector3(0.08, 0.1, half.y * 2), c + Vector3(half.x, y, 0), Config.COL_WOOD))
	add_child(MeshKit.instance(parts))
	var holder := Node3D.new()
	holder.position = c
	add_child(holder)
	for i in animal_models.size():
		for k in 2:
			var a := Animal.new()
			holder.add_child(a)
			a.setup(animal_models[i], StringName(animal_styles[i] if i < animal_styles.size() else "chicken"), half - Vector2(0.9, 0.8))


func _scenery() -> void:
	if tree_models.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 34:
		var edge := i % 4
		var t := rng.randf_range(-1.0, 1.0)
		var p := Vector3(t * 25.0, 0, -18.5 - rng.randf() * 3.0)
		if edge == 1:
			p = Vector3(t * 25.0, 0, 18.5 + rng.randf() * 3.0)
		elif edge == 2:
			p = Vector3(-25.5 - rng.randf() * 3.0, 0, t * 18.0)
		elif edge == 3:
			p = Vector3(25.5 + rng.randf() * 3.0, 0, t * 18.0)
		var tree := MeshKit.model(tree_models[i % tree_models.size()])
		tree.position = p
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.25)
		add_child(tree)


func _helpers() -> void:
	var routes := [
		[Vector3(-16, 0, 4.6), Vector3(16, 0, 4.6)],
		[Vector3(0, 0, -15), Vector3(0, 0, 4.4), Vector3(8, 0, 4.8)],
		[Vector3(-12, 0, -7.6), Vector3(-5, 0, -7.6), Vector3(-5, 0, 3.6), Vector3(-17, 0, 3.6)],
		[Vector3(4, 0, 5.4), Vector3(4, 0, 13.6), Vector3(13, 0, 13.6), Vector3(13, 0, 5.4)],
		[Vector3(14, 0, -5), Vector3(3, 0, -5), Vector3(3, 0, 3.8)],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in mini(routes.size(), helper_jobs.size()):
		var node := Node3D.new()
		add_child(node)
		var rig := CharacterRig.new()
		node.add_child(rig)
		rig.apply(AppearanceData.random(rng), Helper.outfit_for(StringName(helper_jobs[i])))
		var path: Array = routes[i]
		node.position = path[0]
		_walkers.append({"rig": rig, "node": node, "path": path, "index": 1, "speed": 1.9 + 0.25 * i})


func _place_camera() -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-44.0))
	_camera.basis = basis
	_camera.position = Vector3(0, 1.0, 0) + basis.z * 60.0
	# Portrait windows are narrow: zoom out so the farm still fills them.
	var view := get_viewport().get_visible_rect().size
	_camera.size = 21.0 if view.x >= view.y else 34.0


func _process(delta: float) -> void:
	_yaw += orbit_degrees_per_second * delta
	_place_camera()
	for w: Dictionary in _walkers:
		var node: Node3D = w["node"]
		var path: Array = w["path"]
		var target: Vector3 = path[int(w["index"])]
		var to := target - node.position
		var step := float(w["speed"]) * delta
		if to.length() <= step:
			node.position = target
			w["index"] = (int(w["index"]) + 1) % path.size()
		else:
			node.position += to.normalized() * step
			node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 8.0))
		(w["rig"] as CharacterRig).animate(delta, 0.75)
