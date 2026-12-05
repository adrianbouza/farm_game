class_name Helper
extends Npc
## Hired worker bound to one job. State machine:
## Idle -> MoveToSource -> Load -> MoveToTarget -> Unload (-> Doze now and then).

enum Job { HARVESTER, CARRIER, CASHIER }
enum State { IDLE, MOVE_TO_SOURCE, LOAD, MOVE_TO_TARGET, UNLOAD, DOZE }

@export var job: Job = Job.HARVESTER
## Harvester: the Field. Carrier: where items come from. Cashier: the Checkout.
@export var source_path: NodePath
## Carrier only: building or shelf that receives the items.
@export var dest_path: NodePath
@export var item_id: StringName
@export var color_variant: int = 0

var state: State = State.IDLE
var state_time: float = 0.0      # seconds in the current state (stuck detection)
var stack: ItemStack

var _field: Field
var _src: ItemContainer
var _dst: ItemContainer
var _checkout: Checkout
var _resolved: bool = false
var _timer: float = 0.0
var _wait: float = 0.0
var _doze_timer: float = 0.0
var _state_before_doze: State = State.IDLE
var _zzz: Label3D


func _ready() -> void:
	add_to_group("helpers")
	var kind: String = ["harvester", "carrier", "cashier"][job]
	var colors: Array = Config.HELPER_COLORS[kind]
	build_body(colors[color_variant % colors.size()])
	stack = ItemStack.new()
	stack.name = "Stack"
	stack.persistent = false
	stack.body = self
	stack.capacity_getter = _carry_capacity
	stack.position = Vector3(0, 0.62, -0.44)
	add_child(stack)
	_zzz = UiKit.label3d("Zzz", 72)
	_zzz.position.y = 2.3
	_zzz.visible = false
	add_child(_zzz)
	_doze_timer = randf_range(Config.DOZE_MIN, Config.DOZE_MAX)


func _carry_capacity() -> int:
	var base := Config.HARVESTER_CARRY if job == Job.HARVESTER else Config.CARRIER_CARRY
	return base + int(GameState.get_stat("helper_carry_bonus"))


func _resolve() -> bool:
	if _resolved:
		return true
	var src_node := get_node_or_null(source_path)
	match job:
		Job.HARVESTER:
			_field = src_node as Field
			if _field == null or _field.crate == null:
				return false
			_dst = _field.crate
			item_id = _field.item_id()
		Job.CARRIER:
			var dst_node := get_node_or_null(dest_path)
			if src_node == null or dst_node == null:
				return false
			_src = src_node.call("get_source_container", item_id)
			_dst = dst_node.call("get_dest_container", item_id)
			if _src == null or _dst == null:
				return false
		Job.CASHIER:
			_checkout = src_node as Checkout
			if _checkout == null:
				return false
	_resolved = true
	return true


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0


func _physics_process(delta: float) -> void:
	if not _resolve():
		return
	speed = GameState.get_stat("helper_speed")
	state_time += delta
	if job == Job.CASHIER:
		_tick_cashier(delta)
	elif not _tick_doze(delta):
		if job == Job.HARVESTER:
			_tick_harvester(delta)
		else:
			_tick_carrier(delta)
	model.animate(delta, velocity.length() / speed)


# ---------------------------------------------------------------- harvester
func _tick_harvester(delta: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector3.ZERO
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = 0.3
			if not stack.is_full() and _field.has_ripe():
				go_to(_field.nearest_ripe(global_position))
				_set_state(State.MOVE_TO_SOURCE)
			elif stack.total() > 0:
				go_to(_dst.access_position())
				_set_state(State.MOVE_TO_TARGET)
		State.MOVE_TO_SOURCE:
			if walk(delta):
				_timer = Config.HELPER_ACTION_INTERVAL
				_set_state(State.LOAD)
		State.LOAD:
			_timer -= delta
			if _timer > 0.0:
				return
			if stack.has_space_for(item_id) and _field.harvest_near(global_position, Config.HARVEST_RADIUS):
				stack.push(item_id, _field.last_harvest_position)
			_timer = 0.0
			_set_state(State.IDLE)
		State.MOVE_TO_TARGET:
			if walk(delta):
				_timer = 0.0
				_set_state(State.UNLOAD)
		State.UNLOAD:
			_unload(delta)


# ---------------------------------------------------------------- carrier
func _tick_carrier(delta: float) -> void:
	match state:
		State.IDLE:
			if stack.total() > 0:
				_depart()
			else:
				go_to(_src.access_position())
				_set_state(State.MOVE_TO_SOURCE)
		State.MOVE_TO_SOURCE:
			if walk(delta):
				_timer = 0.0
				_wait = 0.0
				_set_state(State.LOAD)
		State.LOAD:
			velocity = Vector3.ZERO
			_timer -= delta
			var guard := 0
			while _timer <= 0.0 and guard < 32:
				guard += 1
				if stack.is_full():
					_depart()
					return
				if _src.is_visible_in_tree() and _src.count(item_id) > 0:
					_src.pop_id(item_id)
					stack.push(item_id, _src.last_pop_position)
					_wait = 0.0
					_timer += Config.HELPER_ACTION_INTERVAL
				else:
					# Source is empty: wait here; leave with a part load after a moment.
					if stack.total() > 0:
						_wait += 0.2
						if _wait >= Config.CARRIER_WAIT_FOR_MORE:
							_depart()
							return
					_timer = 0.2
					return
		State.MOVE_TO_TARGET:
			if walk(delta):
				_timer = 0.0
				_set_state(State.UNLOAD)
		State.UNLOAD:
			_unload(delta)


func _depart() -> void:
	go_to(_dst.access_position())
	_set_state(State.MOVE_TO_TARGET)


func _unload(delta: float) -> void:
	velocity = Vector3.ZERO
	_timer -= delta
	var guard := 0
	while _timer <= 0.0 and guard < 32:
		guard += 1
		if stack.total() == 0:
			loops_done += 1
			_timer = 0.0
			if job == Job.CARRIER:
				go_to(_src.access_position())
				_set_state(State.MOVE_TO_SOURCE)
			else:
				_set_state(State.IDLE)
			return
		var id: StringName = stack.items[stack.items.size() - 1]
		if not (_dst.is_visible_in_tree() and _dst.has_space_for(id)):
			_timer = 0.2     # target is full: wait
			return
		stack.pop_id(id)
		_dst.push(id, stack.last_pop_position, true)   # true = stocked by a helper
		_timer += Config.HELPER_ACTION_INTERVAL


# ---------------------------------------------------------------- cashier
func _tick_cashier(delta: float) -> void:
	match state:
		State.IDLE:
			go_to(_checkout.cashier_position())
			_set_state(State.MOVE_TO_TARGET)
		State.MOVE_TO_TARGET:
			if walk(delta):
				face(_checkout.global_position)
				_checkout.cashier_present = true
				loops_done += 1
				_set_state(State.UNLOAD)
		_:
			velocity = Vector3.ZERO
			_checkout.cashier_present = true


# ---------------------------------------------------------------- dozing
## Returns true while asleep.
func _tick_doze(delta: float) -> bool:
	if state == State.DOZE:
		velocity = Vector3.ZERO
		var p := GameState.player()
		if p != null and p.global_position.distance_to(global_position) <= Config.DOZE_WAKE_RADIUS:
			_wake()
			return false
		_zzz.position.y = 2.3 + sin(state_time * 2.5) * 0.08
		return true
	_doze_timer -= delta
	if _doze_timer <= 0.0:
		_doze_timer = randf_range(Config.DOZE_MIN, Config.DOZE_MAX)
		if Config.dozing_enabled and randf() < GameState.get_stat("doze_chance"):
			_state_before_doze = state
			_set_state(State.DOZE)
			_zzz.visible = true
			model.set_sleeping(true)
			return true
	return false


func _wake() -> void:
	_zzz.visible = false
	model.set_sleeping(false)
	_set_state(_state_before_doze)
	_timer = 0.0
	AudioManager.play("happy", 1.2, -8.0)
