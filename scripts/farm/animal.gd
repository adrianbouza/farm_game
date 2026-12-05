class_name Animal
extends Node3D
## One animal in a pen: wanders slowly inside the fence and plays a small idle
## animation (chickens peck, cows chew, pigs root, sheep hop).

var half: Vector2 = Vector2(3, 2)      # wander area (half size, local to the pen)
var style: StringName = &"chicken"

var _model: Node3D
var _target: Vector3
var _pause: float = 0.0
var _t: float = 0.0
var _bubble: Node3D
var _bubble_icon: Sprite3D
var _squash: float = 0.0


func setup(model_id: String, p_style: StringName, p_half: Vector2) -> void:
	style = p_style
	half = p_half
	_model = MeshKit.model(model_id)
	(_model as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model)
	position = Vector3(randf_range(-half.x, half.x), 0, randf_range(-half.y, half.y))
	_target = position
	_t = randf() * 10.0
	_pause = randf_range(0.0, 3.0)


func show_want(tex: Texture2D) -> void:
	if tex == null:
		if _bubble != null:
			_bubble.visible = false
		return
	if _bubble == null:
		_bubble = Node3D.new()
		_bubble.position.y = 1.7
		_bubble.add_child(UiKit.sprite3d(UiKit.rounded_texture(104, 104, 40, Color(1, 1, 1, 0.96)), 0.6, 2))
		_bubble_icon = UiKit.sprite3d(tex, 0.44, 3)
		_bubble.add_child(_bubble_icon)
		add_child(_bubble)
	_bubble.visible = true
	if _bubble_icon.texture != tex:
		_bubble_icon.texture = tex
		_bubble_icon.pixel_size = 0.44 / tex.get_height()


## Small squash when a product pops out.
func pop() -> void:
	_squash = 0.25


func _process(delta: float) -> void:
	_t += delta
	var moving := false
	if _pause > 0.0:
		_pause -= delta
	else:
		var to := _target - position
		to.y = 0.0
		if to.length() < 0.1:
			_target = Vector3(randf_range(-half.x, half.x), 0, randf_range(-half.y, half.y))
			_pause = randf_range(1.5, 5.0)
		else:
			moving = true
			position += to.normalized() * 0.6 * delta
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, delta * 5.0))
	var hop := 0.0
	var pitch := 0.0
	match style:
		&"chicken":
			pitch = maxf(0.0, sin(_t * 7.0)) * 0.5 if not moving and fmod(_t, 4.0) < 1.3 else 0.0
			hop = absf(sin(_t * 9.0)) * 0.05 if moving else 0.0
		&"cow":
			pitch = sin(_t * 3.0) * 0.04
			_model.rotation.y = sin(_t * 1.3) * 0.06
		&"pig":
			pitch = (0.22 + sin(_t * 8.0) * 0.06) if not moving and fmod(_t, 5.0) < 2.0 else 0.0
		&"sheep":
			hop = absf(sin(_t * 5.0)) * (0.22 if moving else 0.0)
	_model.rotation.x = lerpf(_model.rotation.x, pitch, minf(1.0, delta * 10.0))
	_model.position.y = hop
	if _squash > 0.0:
		_squash -= delta
		var k := maxf(_squash, 0.0) * 4.0
		_model.scale = Vector3(1.0 + 0.25 * k, 1.0 - 0.25 * k, 1.0 + 0.25 * k)
	else:
		_model.scale = Vector3.ONE
