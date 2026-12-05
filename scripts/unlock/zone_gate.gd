class_name ZoneGate
extends Node3D
## Gate closing the fence gap of a locked zone, plus the grey veil over the
## zone. Target node of an "expansion" unlock: opens instead of appearing.

@export var zone_name: String = "Zone"
## The zone's rectangle in world X/Z (used for the veil and camera bounds).
@export var zone_rect: Rect2 = Rect2(0, 0, 10, 10)

var is_open: bool = false

var _pivot: Node3D
var _body: StaticBody3D
var _veil: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	add_to_group("zone_gates")
	add_child(MeshKit.model("gate_posts"))
	_pivot = Node3D.new()
	_pivot.position.x = -1.5
	_pivot.add_child(MeshKit.model("gate_leaf"))
	add_child(_pivot)
	_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 1.6, 0.3)
	shape.shape = box
	shape.position.y = 0.8
	_body.add_child(shape)
	add_child(_body)
	_veil = MeshKit.ground_quad(zone_rect.size, Color(0.36, 0.42, 0.36, 0.42), 0.045)
	_veil.material_override = (_veil.material_override as StandardMaterial3D).duplicate()
	_veil.top_level = true
	add_child(_veil)
	_veil.global_transform = Transform3D(Basis(), Vector3(zone_rect.get_center().x, 0.045, zone_rect.get_center().y))
	_label = UiKit.label3d(zone_name, 56)
	_label.position.y = 2.1
	add_child(_label)


## Called by Main for the unlock state (instead of the default show/hide).
func set_unlocked(on: bool, animate: bool) -> void:
	is_open = on
	_body.collision_layer = 0 if on else 1
	_label.visible = not on
	var angle := -1.9 if on else 0.0
	if animate and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_pivot, "rotation:y", angle, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var mat := _veil.material_override as StandardMaterial3D
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0 if on else 0.42, 0.8)
		tw.tween_callback(func() -> void: _veil.visible = not on)
		Fx.dust(global_position + Vector3(0, 0.3, 0))
		Fx.confetti(global_position + Vector3(0, 0.5, 0))
	else:
		_pivot.rotation.y = angle
		_veil.visible = not on
