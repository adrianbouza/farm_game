class_name Fence
extends Node3D
## Wooden rail fence running `length` metres along local +X, with a collider.

@export var length: float = 4.0


func _ready() -> void:
	var K := MeshKit
	var parts: Array = []
	var posts := maxi(2, int(round(length / 2.0)) + 1)
	for i in posts:
		var x := length * i / (posts - 1)
		parts.append(K.box(Vector3(0.2, 1.0, 0.2), Vector3(x, 0.5, 0), Config.COL_WOOD_DARK))
	parts.append(K.box(Vector3(length, 0.12, 0.09), Vector3(length * 0.5, 0.75, 0), Config.COL_WOOD))
	parts.append(K.box(Vector3(length, 0.12, 0.09), Vector3(length * 0.5, 0.4, 0), Config.COL_WOOD))
	add_child(K.instance(parts, "fence_%d" % int(round(length * 100.0))))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 1.4, 0.24)
	shape.shape = box
	shape.position = Vector3(length * 0.5, 0.7, 0)
	body.add_child(shape)
	add_child(body)
