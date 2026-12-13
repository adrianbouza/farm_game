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
## v5 (9.1): the farmer hands over up to 3 items just by walking past (Travel).
var pass_through: bool = true
## Play-test 4: TAKE zones can cap what a stack holds of an item (a bin gives
## only the scraps the fields can use). Called with the stack, returns the cap.
var take_limit: Callable
## Marks items pushed by this zone's users as "stocked by hand".
var _timer: float = 0.0
## Items moved without a pause: each one makes the next a little faster.
var _streak: int = 0
var _need: Sprite3D
var _tile: PadTile
var _need_time: float = 0.0


func _ready() -> void:
	add_to_group("transfer_zones")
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
		# Play-test 15: a light, see-through tile (PadTile "drop").
		_tile = PadTile.make(Vector2(size.x, size.z), "drop")
		add_child(_tile)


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
	if _tile != null:
		_tile.set_lit(user != null)      # (play-test 18: the zone lights up under whoever uses it)
	if user == null:
		_timer = 0.0
		_streak = 0
		hold = false
		container.player_taking = false
		_show_need(&"")
		return
	if hold:
		return
	var stack: ItemStack = user.get("stack")
	# v4: the farmer goes first. While they stand here taking, helpers wait.
	container.player_taking = mode != Mode.GIVE and user.is_in_group("player") and not stack.is_full()
	stack.show_count()
	_timer += delta
	var pickup: float = GameState.get_stat("pickup_interval")
	# (play-test 14: Quick Hands speeds up handing over as well)
	var drop: float = Config.DROP_INTERVAL * pickup / float(Config.BASE_STATS["pickup_interval"])
	var guard := 0
	var moved := false
	while guard < 64:
		guard += 1
		var k := speed_up(_streak)
		if mode != Mode.TAKE and _timer >= drop * k and _give(stack):
			_timer -= drop * k
			# v5 (9.1): handed over without stopping.
			if user is Player and (user as Player).velocity.length() >= Travel.PASS_MIN_SPEED:
				GameState.bump("pass_items")
			_streak += 1
			moved = true
			continue
		if mode != Mode.GIVE and _timer >= pickup * k and _take(stack, user):
			_timer -= pickup * k
			_streak += 1
			moved = true
			continue
		break
	_timer = minf(_timer, maxf(pickup, drop))
	if not moved and _timer >= maxf(pickup, drop):
		_streak = 0
	# Nothing to give here: show what this spot takes.
	_need_time = 0.0 if moved else _need_time + delta
	_show_need(needed_item(stack) if not moved and _need_time > 0.25 and user is Player else &"")


## Share of the normal interval after `streak` items in a row (v4: every item
## is 10% faster than the last, down to a quarter of the starting time).
static func speed_up(streak: int) -> float:
	if not Config.engagement.accelerating_transfers:
		return 1.0
	return maxf(Config.TRANSFER_MIN_SHARE, pow(Config.TRANSFER_ACCEL, streak))


## The item this drop zone is waiting for when `stack` has none of it
## (&"" when the zone takes nothing, is full, or the stack could give).
func needed_item(stack: ItemStack) -> StringName:
	if mode == Mode.TAKE or container == null:
		return &""
	var ids: Variant = container.get("accept_ids")
	if typeof(ids) != TYPE_ARRAY or (ids as Array).size() != 1:
		return &""
	var want := StringName((ids as Array)[0])
	if not container.has_space_for(want):
		return &""
	return &"" if stack.count(want) > 0 else want


func _show_need(id: StringName) -> void:
	if id == &"":
		if _need != null:
			_need.visible = false
		return
	if _need == null:
		_need = UiKit.sprite3d(null, 0.5, 6)
		_need.position.y = 2.6
		add_child(_need)
		var l := UiKit.label3d("needs", 30)
		l.position.y = 0.42
		_need.add_child(l)
	var tex := UiKit.item_icon(id)
	if tex != null and _need.texture != tex:
		_need.texture = tex
		_need.pixel_size = 0.5 / tex.get_height()
	_need.visible = true


func _give(stack: ItemStack) -> bool:
	var id := stack.pop_matching(container.has_space_for)
	if id == &"":
		return false
	container.push(id, stack.last_pop_position, false)
	AudioManager.play("thud", randf_range(0.9, 1.1), -6.0)
	AudioManager.haptic()
	return true


func _take(stack: ItemStack, user: Node3D) -> bool:
	var filter := stack.has_space_for
	if take_limit.is_valid():
		var cap: int = take_limit.call(stack)
		filter = func(i: StringName) -> bool: return stack.has_space_for(i) and stack.count(i) < cap
	var id := container.pop_matching(filter)
	if id == &"":
		return false
	stack.push(id, container.last_pop_position)
	if user.has_method("on_item_picked"):
		user.on_item_picked()
	return true
