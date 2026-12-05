class_name TransferZone
extends Area3D
## Stand-over interaction: while a character with a stack is inside, items move
## between that stack and the linked container at the character's intervals.

enum Mode { GIVE, TAKE, BOTH }   # GIVE: stack -> container, TAKE: container -> stack

var mode: Mode = Mode.GIVE
var container: ItemContainer
var size: Vector3 = Vector3(2.0, 2.0, 2.0)
var show_marker: bool = true
## While true nothing is given; cleared when the zone is empty (used after "Take").
var hold: bool = false
## Marks items pushed by this zone's users as "stocked by hand".
var _timer: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)
	if show_marker:
		add_child(MeshKit.ground_quad(Vector2(size.x, size.z), Color(1, 1, 1, 0.22), 0.025))


static func create(p_container: ItemContainer, p_mode: Mode, p_size: Vector3, marker: bool = true) -> TransferZone:
	var z := TransferZone.new()
	z.container = p_container
	z.mode = p_mode
	z.size = p_size
	z.show_marker = marker
	return z


func _physics_process(delta: float) -> void:
	if container == null:
		return
	var user: Node3D = null
	for b in get_overlapping_bodies():
		if b.get("stack") != null:
			user = b
			break
	if user == null:
		_timer = 0.0
		hold = false
		return
	if hold:
		return
	var stack: ItemStack = user.get("stack")
	stack.show_count()
	_timer += delta
	var pickup: float = GameState.get_stat("pickup_interval")
	var guard := 0
	while guard < 64:
		guard += 1
		if mode != Mode.TAKE and _timer >= Config.DROP_INTERVAL and _give(stack):
			_timer -= Config.DROP_INTERVAL
			continue
		if mode != Mode.GIVE and _timer >= pickup and _take(stack, user):
			_timer -= pickup
			continue
		break
	_timer = minf(_timer, maxf(pickup, Config.DROP_INTERVAL))


func _give(stack: ItemStack) -> bool:
	var id := stack.pop_matching(container.has_space_for)
	if id == &"":
		return false
	container.push(id, stack.last_pop_position, false)
	AudioManager.play("thud", randf_range(0.9, 1.1), -6.0)
	AudioManager.haptic()
	return true


func _take(stack: ItemStack, user: Node3D) -> bool:
	var id := container.pop_matching(stack.has_space_for)
	if id == &"":
		return false
	stack.push(id, container.last_pop_position)
	if user.has_method("on_item_picked"):
		user.on_item_picked()
	return true
