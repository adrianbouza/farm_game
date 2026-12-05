extends Node
## Small pooled effects: particles, flying visuals and floating text.

const POOL_PER_KIND := 6

var _particles: Dictionary = {}   # kind -> Array[CPUParticles3D]
var _cursor: Dictionary = {}


func _parent() -> Node3D:
	return GameState.world()


# ---------------------------------------------------------------- particles
func sparkle(pos: Vector3) -> void:
	_emit("sparkle", pos)


func dust(pos: Vector3) -> void:
	_emit("dust", pos)


func confetti(pos: Vector3) -> void:
	_emit("confetti", pos)


func _emit(kind: String, pos: Vector3) -> void:
	var parent := _parent()
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var arr: Array = _particles.get(kind, [])
	arr = arr.filter(func(p): return is_instance_valid(p))
	var p: CPUParticles3D
	if arr.size() < POOL_PER_KIND:
		p = _make_particles(kind)
		parent.add_child(p)
		arr.append(p)
	else:
		var i: int = (int(_cursor.get(kind, 0)) + 1) % arr.size()
		_cursor[kind] = i
		p = arr[i]
	_particles[kind] = arr
	p.global_position = pos
	p.restart()


func _make_particles(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.95
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	match kind:
		"sparkle":
			var m := BoxMesh.new()
			m.size = Vector3(0.09, 0.09, 0.09)
			m.material = mat
			p.mesh = m
			p.amount = 6
			p.lifetime = 0.5
			p.direction = Vector3.UP
			p.spread = 70.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.4
			p.gravity = Vector3(0, -3.0, 0)
			p.color = Color(1.0, 0.97, 0.7)
		"dust":
			var m := SphereMesh.new()
			m.radius = 0.22
			m.height = 0.44
			m.radial_segments = 8
			m.rings = 4
			m.material = mat
			p.mesh = m
			p.amount = 14
			p.lifetime = 0.6
			p.direction = Vector3.UP
			p.spread = 85.0
			p.flatness = 0.7
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 3.6
			p.gravity = Vector3(0, 1.0, 0)
			p.damping_min = 3.0
			p.damping_max = 4.0
			p.color = Color(0.96, 0.9, 0.78)
		_:
			var m := BoxMesh.new()
			m.size = Vector3(0.14, 0.02, 0.09)
			m.material = mat
			p.mesh = m
			p.amount = 40
			p.lifetime = 1.3
			p.direction = Vector3.UP
			p.spread = 35.0
			p.initial_velocity_min = 5.0
			p.initial_velocity_max = 8.5
			p.gravity = Vector3(0, -12.0, 0)
			p.angular_velocity_min = -400.0
			p.angular_velocity_max = 400.0
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
			g.colors = PackedColorArray([Color("ff5a5f"), Color("ffd23f"), Color("3fa9e8"), Color("6fd36b"), Color("f06fb4")])
			p.color_initial_ramp = g
	return p


# ---------------------------------------------------------------- flying visuals
## A pooled visual that arcs between two world positions and then vanishes.
func fly_item(id: StringName, from: Vector3, to: Vector3, on_done: Callable = Callable(), duration: float = Config.ITEM_FLY_TIME) -> void:
	var parent := _parent()
	if parent == null:
		if on_done.is_valid():
			on_done.call()
		return
	var it := Pool.get_item(id)
	parent.add_child(it)
	it.fly(from, to, duration, on_done, true)


# ---------------------------------------------------------------- floating text
func float_text(text: String, pos: Vector3, color: Color = Color.WHITE) -> void:
	var parent := _parent()
	if parent == null:
		return
	var l := UiKit.label3d(text, 72)
	l.modulate = color
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", pos.y + 1.6, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(l.queue_free)
