class_name Item
extends Node3D
## Pooled, purely visual item. Moves between owners on a parabolic arc.

var item_id: StringName
var dest: Vector3 = Vector3.ZERO
var _tween: Tween
var _flying: bool = false
var _from: Vector3
var _arc_height: float = 1.0
var _auto_release: bool = false


func reset() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_flying = false
	_auto_release = false
	scale = Vector3.ONE
	rotation = Vector3.ZERO
	visible = true


## Arc from `from_local` to `to_local` (both in the parent's space), then a
## small squash on landing. `on_done` runs when the item touches down.
## With `auto_release` the item returns itself to the pool after landing.
func fly(from_local: Vector3, to_local: Vector3, duration: float, on_done: Callable = Callable(), auto_release: bool = false) -> void:
	reset()
	_auto_release = auto_release
	_from = from_local
	dest = to_local
	position = from_local
	_arc_height = 0.6 + from_local.distance_to(to_local) * 0.25
	_flying = true
	_tween = create_tween()
	# (play-test 14: eased, so an item leaves quickly and settles gently)
	_tween.tween_method(_arc, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_landed.bind(on_done))
	_tween.tween_property(self, "scale", Vector3(1.25, 0.7, 1.25), 0.05)
	_tween.tween_property(self, "scale", Vector3.ONE, 0.09)
	_tween.tween_callback(_finished)


func _finished() -> void:
	if _auto_release:
		Pool.release(self)


func _arc(t: float) -> void:
	position = _from.lerp(dest, t) + Vector3.UP * (4.0 * _arc_height * t * (1.0 - t))


func _landed(on_done: Callable) -> void:
	_flying = false
	position = dest
	if on_done.is_valid():
		on_done.call()


## Slide to a new resting place (stack collapsing after a removal).
func settle(to_local: Vector3, duration: float = 0.15) -> void:
	dest = to_local
	if _flying:
		return   # the running arc now lands on the new destination
	if not is_inside_tree() or position.is_equal_approx(to_local):
		position = to_local
		return
	if _tween != null:
		_tween.kill()
	scale = Vector3.ONE
	_tween = create_tween()
	_tween.tween_property(self, "position", to_local, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
