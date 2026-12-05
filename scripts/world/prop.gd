class_name Prop
extends Node3D
## Static scenery with an optional box collider (e.g. the Helper Hut).

@export var model_id: String = ""
@export var collider_size: Vector3 = Vector3.ZERO


func _ready() -> void:
	if model_id != "":
		add_child(MeshKit.model(model_id))
	if collider_size != Vector3.ZERO:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = collider_size
		shape.shape = box
		shape.position.y = collider_size.y * 0.5
		body.add_child(shape)
		add_child(body)
