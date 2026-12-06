extends Node3D
## Root of the farm map. Every unlockable object is already placed in
## the world's map.tscn; this script hides the locked ones, reveals them when
## GameState.unlock() fires and keeps the navigation mesh up to date.

## Nodes that exist only once an unlock id is owned (a restoration, a zone...):
## NodePath (relative to this node) -> unlock id. Used for everything that is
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
		var on := GameState.is_unlocked(StringName(gated[path]))
		_gate_state[path] = on
		set_node_active(gnode, on, false)
	EventBus.unlocked.connect(_on_unlocked)
	EventBus.restoration_finished.connect(func(_id: StringName) -> void: _check_world_completed())
	Graphics.apply(self)
	ProfileManager.settings_changed.connect(func() -> void: Graphics.apply(self))
	(func() -> void: GameState.offline_elapsed = 0.0).call_deferred()
	if GameState.flags.get("show_v2_welcome", false):
		GameState.flags.erase("show_v2_welcome")
		(func() -> void: EventBus.banner.emit("Welcome back! A gift is waiting by the stand")).call_deferred()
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
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 12, 0)
	sun.light_energy = 0.3
	sun.shadow_enabled = true
	sun.shadow_opacity = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 130.0
	sun.shadow_bias = 0.06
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
	EventBus.nav_rebaked.emit()


## A world counts as finished once everything is unlocked and every
## restoration project is done; that can open another world on the world
## select screen ("finish world X in any slot").
func _check_world_completed() -> void:
	if GameState.world_data == null or not GameState.all_unlocked():
		return
	for r in GameState.restoration_order:
		if not GameState.restoration_done(r.id):
			return
	ProfileManager.mark_completed(GameState.world_data.id)


# ---------------------------------------------------------------- unlocks
func _target_of(u: UnlockData) -> Node:
	if u.target_node.is_empty():
		return null
	var node := get_node_or_null(u.target_node)
	if node == null:
		push_warning("Unlock '%s' points at a missing node: %s" % [u.id, u.target_node])
	return node


## Shows/enables or hides/disables an unlockable object.
func set_node_active(node: Node, on: bool, animate: bool) -> void:
	if node.has_method("set_unlocked"):
		node.call("set_unlocked", on, animate)
		return
	if node is Node3D:
		(node as Node3D).visible = on
	node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_set_collision(node, on)
	if on and animate and node.has_method("on_hired"):
		node.call("on_hired")
	elif on and animate and node is Node3D:
		var n3 := node as Node3D
		n3.scale = Vector3.ONE * 0.01
		var tw := n3.create_tween()
		tw.tween_property(n3, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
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


func _on_unlocked(id: StringName) -> void:
	# Anything gated on this id (or granted together with it) appears now.
	for path in gated:
		var on := GameState.is_unlocked(StringName(gated[path]))
		if on and not _gate_state.get(path, false):
			_gate_state[path] = true
			var gnode := get_node_or_null(path)
			if gnode != null:
				set_node_active(gnode, true, true)
	var u: UnlockData = GameState.unlocks.get(id)
	if u == null:
		rebake_navigation()
		return
	var node := _target_of(u)
	var is_zone := u.kind == &"expansion"
	if node != null:
		set_node_active(node, true, true)
		if node is Node3D:
			EventBus.camera_focus.emit((node as Node3D).global_position, is_zone)
	AudioManager.play("fanfare", 1.0, -2.0)
	AudioManager.haptic(30)
	if is_zone:
		EventBus.banner.emit("%s unlocked!" % u.display_name)
	_check_world_completed()
	rebake_navigation()
