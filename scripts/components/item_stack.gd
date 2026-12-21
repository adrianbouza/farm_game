class_name ItemStack
extends ItemContainer
## Vertical stack carried by a character, with spring wobble and a "FULL" stamp.

var capacity_getter: Callable
var show_labels: bool = false
var wobble: bool = true
var body: CharacterBody3D          # whose velocity drives the wobble
## Wheelbarrow mode: items sit in a 2x2 pile instead of one tall column.
var pile: bool = false : set = set_pile

var _holder: Node3D
var _max_label: Sprite3D      # red rubber-stamp "FULL"
var _count_label: Label3D
var _sway: Vector2 = Vector2.ZERO
var _sway_vel: Vector2 = Vector2.ZERO
var _last_yaw: float = 0.0
var _count_timer: float = 0.0


func _init() -> void:
	_holder = Node3D.new()
	add_child(_holder)


func _ready() -> void:
	if show_labels:
		_max_label = UiKit.sprite3d(UiKit.stamp_full(), 0.7, 6)
		_max_label.visible = false
		add_child(_max_label)
		_count_label = UiKit.label3d("", 56)
		_count_label.visible = false
		add_child(_count_label)
	super._ready()


func visual_parent() -> Node3D:
	return _holder


func get_capacity() -> int:
	return int(capacity_getter.call()) if capacity_getter.is_valid() else 0


func set_pile(on: bool) -> void:
	if on == pile:
		return
	pile = on
	_relayout(0)


func slot_position(index: int) -> Vector3:
	if pile:
		var col := index % 4
		@warning_ignore("integer_division")
		return Vector3((col % 2 - 0.5) * 0.4, (index / 4) * 0.21, (col / 2 - 0.5) * 0.4)
	return Vector3(0, height_of(index), 0)


## Height of the first `n` items.
func height_of(n: int) -> float:
	if pile:
		@warning_ignore("integer_division")
		return ((mini(n, items.size()) + 3) / 4) * 0.21
	var y := 0.0
	for i in mini(n, items.size()):
		var data: ItemData = GameState.items.get(items[i])
		y += data.stack_height if data != null else 0.2
	return y


func entry_position() -> Vector3:
	return _holder.to_global(Vector3(0, height_of(items.size()), 0))


## Called by drop zones while the carrier stands in them: shows "n/cap".
func show_count() -> void:
	_count_timer = 0.25


func _process(delta: float) -> void:
	if wobble and body != null and not pile:
		_update_wobble(delta)
	elif pile:
		_holder.basis = Basis.IDENTITY
	if show_labels:
		var top := height_of(items.size())
		var lean := Vector3(_sway.x * top, top + 0.45, _sway.y * top)
		var full := not items.is_empty() and is_full()
		if full and not _max_label.visible:
			_max_label.texture = UiKit.stamp_full()
		_max_label.visible = full
		_max_label.position = _holder.position + lean
		_count_timer -= delta
		_count_label.visible = _count_timer > 0.0 and not full
		if _count_label.visible:
			_count_label.text = "%d/%d" % [items.size(), get_capacity()]
			_count_label.position = _holder.position + lean


func _update_wobble(delta: float) -> void:
	var local_vel := body.global_basis.inverse() * body.velocity
	var yaw := body.rotation.y
	var yaw_rate := angle_difference(_last_yaw, yaw) / maxf(delta, 0.0001)
	_last_yaw = yaw
	var tall := 1.0 / (1.0 + height_of(items.size()) * 0.18)
	var target := Vector2(-local_vel.x, -local_vel.z) * 0.03 * tall
	target.x += clampf(yaw_rate, -8.0, 8.0) * 0.012 * tall
	if delta > 0.1:
		_sway = target
		_sway_vel = Vector2.ZERO
	else:
		var steps := maxi(1, int(ceil(delta / 0.0167)))
		var dt := delta / steps
		for i in steps:
			var acc := (target - _sway) * 70.0 - _sway_vel * 6.5
			_sway_vel += acc * dt
			_sway += _sway_vel * dt
	_sway = _sway.limit_length(0.3)
	_holder.basis = Basis(Vector3(1, 0, 0), Vector3(_sway.x, 1, _sway.y), Vector3(0, 0, 1))
