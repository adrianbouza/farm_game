class_name Fence
extends Node3D
## A fence running `length` metres along local +X, with a collider. Play-test
## 22: stakes and three wires ("estacas"), until the Wooden Fences upgrade is
## bought: then the rail fence it always was.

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


## Always a rail fence, whatever the farm's fences are (the footbridge's rails).
@export var rails: bool = false

const UPGRADE := &"wood_fences"

var _mesh: Node3D
var _wooden: bool = false


## True once the Wooden Fences upgrade is bought: rails and wooden gates.
static func wooden() -> bool:
	return GameState.get_upgrade_level(UPGRADE) > 0


## Calls `refresh` whenever the fences may have changed (the upgrade bought, a
## save loaded, the game reset): fences, gates and doors redraw themselves.
## (Connected to the node's own method, so the connection goes with the node.
## `refresh` does nothing when the fences are as they were.)
static func follow(refresh: Callable) -> void:
	EventBus.upgrade_bought.connect(refresh.unbind(2))
	EventBus.pads_changed.connect(refresh)


## `parts` as a node: its wires (ModelsV2.WIRE) in a mesh without outlines,
## the rest as usual. "fence wired should be way thinner": under the outline
## every part gets, a wire was as thick as a rail.
static func wired(parts: Array, key: String) -> Node3D:
	var root := Node3D.new()
	var solid: Array = []
	var wire: Array = []
	for p: Dictionary in parts:
		if (p["c"] as Color) == ModelsV2.WIRE:
			wire.append(p)
		else:
			solid.append(p)
	if not solid.is_empty():
		root.add_child(MeshKit.instance(solid, key))
	if not wire.is_empty():
		root.add_child(MeshKit.instance(wire, key + "_w" if key != "" else "", "flat"))
	return root


## The fence's parts in its space (`wood`: rails, else stakes and wire).
func parts(wood: bool) -> Array:
	if not wood:
		return ModelsV2.stake_fence(length, post_count(), skip_posts)
	var K := MeshKit
	var out: Array = []
	var posts := post_count()
	for i in posts:
		if skip_posts.has(i):
			continue
		var x := length * i / (posts - 1)
		out.append(K.box(Vector3(0.2, 1.0, 0.2), Vector3(x, 0.5, 0), Config.COL_WOOD_DARK))
	out.append(K.box(Vector3(length, 0.12, 0.09), Vector3(length * 0.5, 0.75, 0), Config.COL_WOOD))
	out.append(K.box(Vector3(length, 0.12, 0.09), Vector3(length * 0.5, 0.4, 0), Config.COL_WOOD))
	return out


func _draw_fence() -> void:
	var wood := rails or wooden()
	if _mesh != null and _wooden == wood:
		return
	_wooden = wood
	if _mesh != null:
		remove_child(_mesh)
		_mesh.queue_free()
	var key := "fence_%s_%d" % ["wood" if _wooden else "wire", int(round(length * 100.0))]
	if not skip_posts.is_empty():
		key += "_s" + "_".join(Array(skip_posts).map(func(k: int) -> String: return str(k)))
	if not _wooden:
		# (each stake leans its own way: no two fences share a mesh)
		key += "_%d_%d" % [int(round(global_position.x * 10.0)), int(round(global_position.z * 10.0))]
	_mesh = wired(parts(_wooden), key)
	add_child(_mesh)


func _ready() -> void:
	_draw_fence()
	follow(_draw_fence)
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
