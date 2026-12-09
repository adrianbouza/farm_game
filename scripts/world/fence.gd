class_name Fence
extends Node3D
## Wooden rail fence running `length` metres along local +X, with a collider.

@export var length: float = 4.0
## Play-test 3: posts this fence leaves out because another fence or a gate
## already has one on that spot (index 0 = the start, the last = the end).
## Two posts in one place flickered and looked like a clipping fence.
@export var skip_posts: PackedInt32Array = PackedInt32Array()


func post_count() -> int:
	return maxi(2, int(round(length / 2.0)) + 1)


## World positions of the posts this fence draws.
func post_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var posts := post_count()
	for i in posts:
		if not skip_posts.has(i):
			out.append(to_global(Vector3(length * i / (posts - 1), 0, 0)))
	return out


func _ready() -> void:
	var K := MeshKit
	var parts: Array = []
	var posts := post_count()
	for i in posts:
		if skip_posts.has(i):
			continue
		var x := length * i / (posts - 1)
		parts.append(K.box(Vector3(0.2, 1.0, 0.2), Vector3(x, 0.5, 0), Config.COL_WOOD_DARK))
	parts.append(K.box(Vector3(length, 0.12, 0.09), Vector3(length * 0.5, 0.75, 0), Config.COL_WOOD))
	parts.append(K.box(Vector3(length, 0.12, 0.09), Vector3(length * 0.5, 0.4, 0), Config.COL_WOOD))
	var key := "fence_%d" % int(round(length * 100.0))
	if not skip_posts.is_empty():
		key += "_s" + "_".join(Array(skip_posts).map(func(k: int) -> String: return str(k)))
	add_child(K.instance(parts, key))
	var body := StaticBody3D.new()
	# Play-test 4: the bicycle hops over wooden fences (never stone walls or gates).
	body.add_to_group("wood_fences")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 1.4, 0.24)
	shape.shape = box
	shape.position = Vector3(length * 0.5, 0.7, 0)
	body.add_child(shape)
	add_child(body)
