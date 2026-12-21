class_name Showcase
extends Node3D
## Home screen background: a small pre-built corner of a world (fields, a
## barn, a few animals, helpers walking) under a slowly orbiting camera.
## It is not a save and runs no gameplay, so it loads fast. Each world has its
## own showcase.tscn that only sets the lists below.
## Play-test 13: one tidy farm, coherent from every angle of the orbit: the
## paths cross in the middle; each field has its own fence with a gate on the
## path; the farmhouse, barn and windmill stand to the north-east, the hut to
## the south-west, the animals in their own pen to the south-east (it used to
## stand on the pumpkin field, its fence cutting across the crops); grass
## reaches past every edge the camera sees.
## Play-test 21: the farmhouse in the middle, the hórreo beside it, cows in a
## meadow and three small fields, all within a few metres of the point the
## camera turns round (a phone held upright sees a strip some twelve metres
## wide). The barn, the windmill, the hut, the hens and the sheep are gone.

## Where things stand (x, z). Fields: centre; buildings: centre and turn.
const FIELD_SPOTS := [Vector3(-6.0, 0, 4.0), Vector3(-7.4, 0, -4.6), Vector3(-6.0, 0, 8.8)]
const FIELD_SIZE := Vector2(6.2, 3.8)
const FIELD_CROPS := Vector2i(5, 3)
const HOUSE_SPOT := Vector3(-0.2, 0, -4.7)
const HORREO_SPOT := Vector3(5.4, 0, -4.0)       # (east of the house, north of the path)
const PEN_CENTER := Vector3(6.2, 0, 6.4)
const PEN_HALF := Vector2(4.4, 3.6)
## The point the camera turns round: between the house, the hórreo and the cows.
const ORBIT := Vector3(1.8, 1.0, -0.6)
## The paths (x, z rectangles): one past the house's door, one south from it.
const PATHS := [Rect2(-60, -1.2, 120, 2.4), Rect2(-1.2, 1.2, 2.4, 60)]

@export var crop_models: PackedStringArray = []
@export var building_models: PackedStringArray = []
@export var animal_models: PackedStringArray = []
@export var animal_styles: PackedStringArray = []
@export var helper_jobs: PackedStringArray = []
## How many of each animal graze in the meadow.
@export var animals_each: int = 2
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
	_camera.size = 16.0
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
	sun.shadow_normal_bias = 1.6
	add_child(sun)


func _slab(r: Rect2, top: float, col: Color) -> Dictionary:
	return MeshKit.box(Vector3(r.size.x, 0.02, r.size.y), Vector3(r.get_center().x, top - 0.01, r.get_center().y), col)


func _ground() -> void:
	var ground := GameState.palette("ground", Config.COL_GRASS)
	var parts: Array = [_slab(Rect2(-120, -120, 240, 240), -0.04, ground)]
	for i in 30:
		if i % 2 == 0:
			parts.append(_slab(Rect2(-60 + i * 4.0, -60, 4, 120), 0.004, ground.lerp(GameState.palette("ground_2", Config.COL_GRASS_2), 0.22)))
	var path := GameState.palette("path", Config.COL_PATH)
	for r: Rect2 in PATHS:
		parts.append(_slab(r, 0.012, path))
	var mi := MeshKit.instance(parts, "", "flat")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _fields() -> void:
	var spots := FIELD_SPOTS
	for i in mini(spots.size(), crop_models.size()):
		var origin: Vector3 = spots[i]
		_field_fence(origin)
		var soil := MeshKit.instance([
			MeshKit.box(Vector3(FIELD_SIZE.x, 0.06, FIELD_SIZE.y), origin + Vector3(0, 0.01, 0), Config.COL_SOIL_BORDER),
			MeshKit.box(Vector3(FIELD_SIZE.x - 0.6, 0.08, FIELD_SIZE.y - 0.6), origin + Vector3(0, 0.02, 0), Config.COL_SOIL)], "", "flat")
		soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(soil)
		for cx in FIELD_CROPS.x:
			for cz in FIELD_CROPS.y:
				if (cx * 7 + cz * 3 + i) % 9 == 0:
					continue      # a few harvested gaps
				var crop := MeshKit.model(crop_models[i], "sway")
				crop.position = origin + Vector3((cx - (FIELD_CROPS.x - 1) * 0.5) * 1.2, 0.06, (cz - (FIELD_CROPS.y - 1) * 0.5) * 1.2)
				if crop is GeometryInstance3D:
					(crop as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(crop)


## A low rail fence round a field, open on the side facing the cross path.
func _field_fence(origin: Vector3) -> void:
	var half := FIELD_SIZE * 0.5 + Vector2(0.45, 0.45)
	var gate_side := 1.0 if origin.z < 0.0 else -1.0      # the field's side towards the east-west path
	var parts: Array = []
	var post := func(x: float, z: float) -> void:
		parts.append(MeshKit.box(Vector3(0.14, 0.7, 0.14), origin + Vector3(x, 0.35, z), Config.COL_WOOD_DARK))
	var rail := func(a: Vector2, b: Vector2) -> void:
		var mid := (a + b) * 0.5
		var size := Vector3(absf(b.x - a.x) + 0.08, 0.08, absf(b.y - a.y) + 0.08)
		for y: float in [0.28, 0.56]:
			parts.append(MeshKit.box(size, origin + Vector3(mid.x, y, mid.y), Config.COL_WOOD))
	var gate := 1.0        # half the gate's width, in the middle of the path side
	rail.call(Vector2(-half.x, -half.y * gate_side), Vector2(half.x, -half.y * gate_side))
	rail.call(Vector2(-half.x, -half.y), Vector2(-half.x, half.y))
	rail.call(Vector2(half.x, -half.y), Vector2(half.x, half.y))
	rail.call(Vector2(-half.x, half.y * gate_side), Vector2(-gate, half.y * gate_side))
	rail.call(Vector2(gate, half.y * gate_side), Vector2(half.x, half.y * gate_side))
	for x: float in [-half.x, -half.x * 0.5, -gate, gate, half.x * 0.5, half.x]:
		post.call(x, half.y * gate_side)
	for x: float in [-half.x, -half.x * 0.5, 0.0, half.x * 0.5, half.x]:
		post.call(x, -half.y * gate_side)
	for z: float in [-half.y * 0.5, half.y * 0.5]:
		post.call(-half.x, z)
		post.call(half.x, z)
	add_child(MeshKit.instance(parts))


func _buildings() -> void:
	# Play-test 21: the farmhouse north of the path, its door on it, and the
	# hórreo beside it (play-test 18: near the middle of the picture, in view
	# on a phone held upright too).
	var spots := {"farmhouse": [HOUSE_SPOT, 0.0], "horreo": [HORREO_SPOT, -8.0]}
	var extra_at := -1
	for i in building_models.size():
		var id := String(building_models[i])
		if not spots.has(id):
			continue
		var b := MeshKit.model(id)
		b.position = spots[id][0]
		b.rotation_degrees.y = spots[id][1]
		b.name = id.to_pascal_case()
		if id == "horreo" or id == "farmhouse":
			b.scale = Vector3.ONE * 1.2
		add_child(b)
		if id == "farmhouse":
			extra_at = b.get_index()
	# v5 (8.4): once a farm has the Grand Farmhouse, the home screen shows it,
	# on the farmhouse's own spot.
	if extra_at >= 0 and bool(ProfileManager.notices.get("grand_farmhouse", false)):
		var house := get_child(extra_at) as Node3D
		house.name = "GrandFarmhouse"
		var extra: Array = []
		for lv in range(1, 4):
			extra.append_array(StageBuilding.house_parts(lv))
		house.add_child(MeshKit.instance(extra))


## A little fenced pen with wandering animals.
func _pen() -> void:
	var c := PEN_CENTER
	var half := PEN_HALF
	var parts: Array = []
	for x: float in [-half.x, -half.x * 0.5, 0.0, half.x * 0.5, half.x]:
		for z: float in [-half.y, half.y]:
			parts.append(MeshKit.box(Vector3(0.16, 0.9, 0.16), c + Vector3(x, 0.45, z), Config.COL_WOOD_DARK))
	for z: float in [-half.y * 0.5, 0.0, half.y * 0.5]:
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
		for k in animals_each:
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
		var p := Vector3(t * 17.0, 0, -11.5 - rng.randf() * 5.0)
		if edge == 1:
			p = Vector3(t * 17.0, 0, 14.5 + rng.randf() * 5.0)
		elif edge == 2:
			p = Vector3(-14.5 - rng.randf() * 5.0, 0, t * 14.0)
		elif edge == 3:
			p = Vector3(14.5 + rng.randf() * 5.0, 0, t * 14.0)
		# (not on a path)
		if absf(p.z) < 2.4 or (absf(p.x) < 2.4 and p.z > 0.0):
			continue
		var tree := MeshKit.model(tree_models[i % tree_models.size()])
		tree.position = p
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.25)
		add_child(tree)


func _helpers() -> void:
	# Along the paths and round the fields, never through a fence or a wall.
	var routes := [
		[Vector3(-13, 0, 0.3), Vector3(13, 0, 0.3)],
		[Vector3(0.3, 0, 15), Vector3(0.3, 0, -0.4)],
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
	_camera.position = ORBIT + basis.z * 60.0
	# Portrait windows are narrow: zoom out so the farm still fills them.
	var view := get_viewport().get_visible_rect().size
	_camera.size = 16.0 if view.x >= view.y else 28.0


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
