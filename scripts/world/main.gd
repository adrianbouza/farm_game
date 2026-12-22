extends Node3D
## Root of the farm map. Every unlockable object is already placed in
## the world's map.tscn; this script hides the locked ones, reveals them when
## GameState.unlock() fires and keeps the navigation mesh up to date.

## Nodes that exist only once an unlock id is owned (a restoration, a zone...):
## NodePath (relative to this node) -> unlock id (or several, "a,b"). Used for everything that is
## not the single target of an UnlockData.
@export var gated: Dictionary = {}

@onready var world: NavigationRegion3D = $World

var _bake_pending: bool = false
var _gate_state: Dictionary = {}


func _ready() -> void:
	_setup_environment()
	_setup_navigation()
	for u in GameState.unlock_order:
		var node := _target_of(u)
		if node != null:
			set_node_active(node, GameState.is_unlocked(u.id), false)
	for path in gated:
		var gnode := get_node_or_null(path)
		if gnode == null:
			push_warning("Gated node is missing: %s" % path)
			continue
		var on := _gate_open(String(gated[path]))
		_gate_state[path] = on
		set_node_active(gnode, on, false)
	EventBus.unlocked.connect(_on_unlocked)
	EventBus.level_up.connect(_on_level_up)
	Graphics.apply(self)
	ProfileManager.settings_changed.connect(func() -> void: Graphics.apply(self))
	(func() -> void: GameState.offline_elapsed = 0.0).call_deferred()
	if GameState.flags.get("show_v2_welcome", false):
		GameState.flags.erase("show_v2_welcome")
		(func() -> void: EventBus.banner.emit("Welcome back! A gift is waiting by the stand")).call_deferred()
	if GameState.flags.has("v4_refund"):
		var back := int(GameState.flags["v4_refund"])
		GameState.flags.erase("v4_refund")
		(func() -> void: EventBus.banner.emit("Fields now grow tile by tile: %s paid back" % GameState.format_money(back))).call_deferred()
	if GameState.flags.has("v5_refund"):
		var back5 := int(GameState.flags["v5_refund"])
		GameState.flags.erase("v5_refund")
		var note := "Your helpers now carry whole jobs"
		if back5 > 0:
			note += ": %s paid back" % GameState.format_money(back5)
		(func() -> void: EventBus.banner.emit(note)).call_deferred()
	if GameState.flags.has("v6_refund"):
		var back6 := int(GameState.flags["v6_refund"])
		GameState.flags.erase("v6_refund")
		var note6 := "Tap a helper to train it" if back6 <= 0 else "Tap a helper to train it. Helper Boots and Bags paid back: %s" % GameState.format_money(back6)
		(func() -> void: EventBus.banner.emit(note6)).call_deferred()
	EventBus.pads_changed.emit()
	rebake_navigation()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = GameState.palette("sky", Config.COL_BORDER)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# The toon shader adds its own ambient term so every renderer matches.
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# v4: distance haze, so the far scenery fades instead of ending.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = GameState.palette("sky", Config.COL_BORDER).lightened(0.35)
	env.fog_density = 0.55
	env.fog_depth_begin = 84.0
	env.fog_depth_end = 118.0
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	# Play-test 5: the sun stands well clear of both wall directions the camera
	# sees (south and east). At 12 degrees the east walls were lit at a grazing
	# angle, where shadows break up into dark flickering patches.
	sun.rotation_degrees = Vector3(-56, 40, 0)
	sun.light_energy = 0.3
	sun.shadow_enabled = true
	sun.shadow_opacity = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# Play-test 14: the camera stands 70 m off; nothing it shows is past 100 m,
	# so the shadow map covers that only (finer texels), its depth is 32-bit
	# (project.godot) and the normal bias is larger: on some phones' GPUs flat
	# ground showed dark triangles flickering in and out (shadow acne).
	sun.directional_shadow_max_distance = 100.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	add_child(sun)


# ---------------------------------------------------------------- navigation
func _setup_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.5
	nm.agent_max_climb = 0.25
	world.navigation_mesh = nm


## v4 level-up moment: confetti and a jingle (the camera pulls back, see CameraRig).
func _on_level_up(world_pos: Vector3, _text: String) -> void:
	if not Config.engagement.level_up_moments:
		return
	Fx.confetti(world_pos + Vector3(0, 1.4, 0))
	AudioManager.play("fanfare", 1.0, -4.0)
	AudioManager.haptic(40)


## Rebuilds the navigation mesh at the end of the frame (gate opened, building
## appeared). Baked on the main thread so it also works in single-threaded Web.
func rebake_navigation() -> void:
	if _bake_pending:
		return
	_bake_pending = true
	_do_bake.call_deferred()


func _do_bake() -> void:
	_bake_pending = false
	world.bake_navigation_mesh(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_free_player()
	EventBus.nav_rebaked.emit()


## The farmer was standing on the pad of something solid that has just
## appeared around them: step them out on the side facing the Farm Stand.
func _step_out_of(node: Node3D) -> void:
	var p := GameState.player() as CharacterBody3D
	if p == null or node.find_children("*", "StaticBody3D", true, false).is_empty():
		return
	var from := node.global_position
	var away := p.global_position - from
	away.y = 0.0
	if away.length() > 1.9:
		return
	var stand := get_tree().get_first_node_in_group("farm_stand") as Node3D
	var dir := (stand.global_position - from) if stand != null else Vector3(0, 0, 1)
	dir.y = 0.0
	if dir.length() < 0.5:
		dir = Vector3(0, 0, 1)
	var to := from + dir.normalized() * 2.4
	p.global_position = Vector3(to.x, p.global_position.y, to.z)
	p.velocity = Vector3.ZERO


## A building can appear where the farmer stands (they were on its pad). If
## that leaves them off the walkable ground, wedged behind it, step them out.
func _free_player() -> void:
	var p := GameState.player() as CharacterBody3D
	if p == null or not is_inside_tree():
		return
	var map := get_world_3d().navigation_map
	var here := p.global_position
	# (review of December 2026: asked before the query, which logged an error
	# at every farm's start)
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return        # the map has not synced yet
	var free := NavigationServer3D.map_get_closest_point(map, here)
	var gap := Vector2(free.x - here.x, free.z - here.z).length()
	if free.y > 0.3:
		return        # that is the top of an object, not the ground
	if gap > 0.45 and gap < 6.0:
		p.global_position = Vector3(free.x, here.y, free.z)
		p.velocity = Vector3.ZERO
		Fx.dust(p.global_position + Vector3(0, 0.2, 0))


# ---------------------------------------------------------------- unlocks
func _target_of(u: UnlockData) -> Node:
	if u.target_node.is_empty():
		return null
	var node := get_node_or_null(u.target_node)
	if node == null:
		push_warning("Unlock '%s' points at a missing node: %s" % [u.id, u.target_node])
	return node


## Play-test 17: a building that grows by its upgrades (the Workers Hut, the
## Stone Mill) is an old ruin until it is paid for: a course or two of stone
## and one standing corner where it will be, beside the node that is hidden.
func _plot_ruin(node: Node, on: bool) -> void:
	var n3 := node as Node3D
	if n3 == null or n3.get_parent() == null:
		return
	var old := n3.get_parent().get_node_or_null(String(n3.name) + "Ruin")
	if on:
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()
		return
	if old != null:
		return
	var parts := plot_ruin_parts(n3)
	if parts.is_empty():
		return
	var mesh := MeshKit.instance(parts, "plot_ruin_" + String(n3.name))
	mesh.name = String(n3.name) + "Ruin"
	mesh.transform = n3.transform
	n3.get_parent().add_child(mesh)


## The parts of the ruin on a building's plot, in the building's own space
## ([] for whatever has none). Play-test 20: the building goes up on them.
static func plot_ruin_parts(n3: Node3D) -> Array:
	var salt := hash(String(n3.name)) % 61
	if n3 is InteriorBuilding:
		return (n3 as InteriorBuilding).plot_ruin_parts()
	if n3 is ProcessingBuilding and BuildingLook.RUIN_WALLS.has((n3 as ProcessingBuilding).model_id) \
			and not (n3 as ProcessingBuilding).look_upgrades.is_empty():
		var spec: Array = BuildingLook.RUIN_WALLS[(n3 as ProcessingBuilding).model_id]
		var c: Vector3 = spec[0]
		var sz: Vector2 = spec[1]
		return BuildingLook.remnant(Rect2(c.x - sz.x * 0.5, c.z - sz.y * 0.5, sz.x, sz.y), spec[3], float(spec[2]) * 0.75, salt, false)
	return []


## Shows/enables or hides/disables an unlockable object.
func set_node_active(node: Node, on: bool, animate: bool) -> void:
	_plot_ruin(node, on)
	if node.has_method("set_unlocked"):
		node.call("set_unlocked", on, animate)
		return
	if node is Node3D:
		(node as Node3D).visible = on
	node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_set_collision(node, on)
	if on and animate and node.has_method("on_hired"):
		node.call("on_hired")
	elif on and animate and node.has_method("rise") and bool(node.call("rise", plot_ruin_parts(node as Node3D))):
		# Play-test 20: a building goes up course by course on its ruin
		# (BuildLapse); it popped out of nothing.
		pass
	elif on and animate and node is Node3D:
		var n3 := node as Node3D
		n3.scale = Vector3.ONE * 0.01
		var tw := n3.create_tween()
		tw.tween_property(n3, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		# Play-test 24: the paths are laid again when it has its full size.
		# What a finished restoration brings (the Kiln's compost bin) popped
		# in after the one bake of that moment, so the walkable ground was
		# cut round a bin of half its size: it ran 0.3 m from the bin's
		# faces, nearer than the farmer's own width, and a walker steered
		# round its corner stood against it for the rest of a bot's run.
		# (An unlock's own pad already baked twice, below.)
		tw.finished.connect(rebake_navigation)
		Fx.dust(n3.global_position + Vector3(0, 0.3, 0))
		Fx.confetti(n3.global_position + Vector3(0, 0.6, 0))


func _set_collision(node: Node, on: bool) -> void:
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		if on:
			if co.has_meta("orig_layer"):
				co.collision_layer = co.get_meta("orig_layer")
				co.collision_mask = co.get_meta("orig_mask")
		else:
			if not co.has_meta("orig_layer"):
				co.set_meta("orig_layer", co.collision_layer)
				co.set_meta("orig_mask", co.collision_mask)
			co.collision_layer = 0
			co.collision_mask = 0
	for child in node.get_children():
		_set_collision(child, on)


## Play-test 23: a gated node can wait for several unlocks ("a,b": its own
## and the parcel it stands on).
func _gate_open(ids: String) -> bool:
	for one in ids.split(","):
		if not GameState.is_unlocked(StringName(one)):
			return false
	return true


func _on_unlocked(id: StringName) -> void:
	# Anything gated on this id (or granted together with it) appears now.
	# (Play-test 20: what a finished restoration puts in the place of its
	# site was just built piece by piece: it stands at once, no time-lapse.)
	var built_already := String(id).begins_with("restore_")
	if built_already:
		BuildLapse.enabled = false
	for path in gated:
		var on := _gate_open(String(gated[path]))
		if on and not _gate_state.get(path, false):
			_gate_state[path] = true
			var gnode := get_node_or_null(path)
			if gnode != null:
				set_node_active(gnode, true, true)
	if built_already:
		BuildLapse.enabled = true
	var u: UnlockData = GameState.unlocks.get(id)
	if u == null:
		rebake_navigation()
		return
	var node := _target_of(u)
	var is_zone := u.kind == &"expansion"
	# A new worker appears beside the farmer and walks to its job, so the
	# camera stays put: on its pad (play-test 21), or at the Workers Hut's
	# door when hired from there (play-test 3; tests and the debug overlay).
	var hut := UpgradeStation.hut(get_tree()) if GameState.hiring_at_hut == id else null
	var hire_pad := get_node_or_null("World/Pads/Pad_" + String(id)) as Node3D if u.kind == &"worker" else null
	var arrives := node is Helper and (hut != null and hut.is_open() or hire_pad != null)
	if arrives:
		(node as Helper).arrive_from(hut.door_position() if hut != null and hut.is_open() else hire_pad.global_position)
	if node != null:
		set_node_active(node, true, true)
		if node is Node3D and not arrives:
			EventBus.camera_focus.emit((node as Node3D).global_position, is_zone)
			if not is_zone and u.kind != &"worker":
				_step_out_of(node as Node3D)
	AudioManager.play("fanfare", 1.0, -2.0)
	AudioManager.haptic(30)
	if is_zone:
		EventBus.banner.emit("%s unlocked!" % u.display_name)
		if node is Node3D:
			EventBus.level_up.emit((node as Node3D).global_position, "%s unlocked!" % u.display_name)
	rebake_navigation()
	# New things pop in from a tiny scale: bake again once they have their
	# full size, or walkers would path straight through them.
	get_tree().create_timer(0.55, false).timeout.connect(rebake_navigation)
