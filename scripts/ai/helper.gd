class_name Helper
extends Npc
## Hired worker bound to one job. State machine:
## Idle -> MoveToSource -> Load -> MoveToTarget -> Unload (-> Doze now and then).
##
## v1 jobs have a fixed route. The v2 jobs (feeder, builder, loader) pick a new
## source/target each trip, and gatherers work the nodes of a Woodlot or Quarry.

enum Job { HARVESTER, CARRIER, CASHIER, FEEDER, GATHERER, BUILDER, LOADER, GARDENER }
enum State { IDLE, MOVE_TO_SOURCE, LOAD, MOVE_TO_TARGET, UNLOAD, DOZE }

const KINDS := ["harvester", "carrier", "cashier", "feeder", "gatherer", "builder", "loader", "gardener"]
## How long a worker with a part load waits at the Well for the next bucket.
const WELL_WAIT := 5.0
const OUTFIT_DIR := "res://characters/outfits/%s.tres"

@export var job: Job = Job.HARVESTER
## Harvester: the Field. Runner: the workshop whose output it carries. Cashier: the Checkout.
## Feeder: the AnimalPen. Gatherer: the GatherArea. Loader: a VehicleBay or a
## node whose children are bays.
@export var source_path: NodePath
## Fixed-route carrier only (tests, old scenes): building or shelf that receives
## the items. A v5 Runner leaves this empty and picks where each load goes.
@export var dest_path: NodePath
@export var item_id: StringName

var state: State = State.IDLE
var state_time: float = 0.0      # seconds in the current state (stuck detection)
var stack: ItemStack

## Play-test 4: the cell a gardener is working on ([block, cell] or []).
var _cell: Array = []
## Cells claimed by gardeners (helper instance id -> [block, cell]).
static var _claims: Dictionary = {}
var _src: ItemContainer
var _dst: ItemContainer
var _checkout: Checkout
var _pen: AnimalPen
var _area: GatherArea
var _bays: Array = []
## v5 Runner: the workshop (or pen) whose finished goods this helper carries.
var _building: Node
## v5 Feeder: alternates a feed trip with taking the animals' products away.
var _product_turn: bool = false
var _resolved: bool = false
var _timer: float = 0.0
var _wait: float = 0.0
var _blocked: float = 0.0
var _doze_timer: float = 0.0
var _state_before_doze: State = State.IDLE
var _zzz: Label3D
var _home: Vector3
var _look: AppearanceData
var _outfit: OutfitData
var _badge: Node3D
var _badge_timer: float = 0.0
var _carry_prop: Node3D
var _poof: float = -1.0
## Play-test 3: a new hire walks from the Workers Hut to its job first.
var _arriving: bool = false
var _arrive_time: float = 0.0


func _ready() -> void:
	add_to_group("helpers")
	# Face, skin and hair are random but the same every session for this
	# helper; the clothes and the tool come from the job's OutfitData.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(get_path()))
	_look = AppearanceData.random(rng)
	_look.extra = "freckles" if _look.extra == "freckles" else "none"
	_outfit = outfit_for(outfit_id())
	build_body(_look, _outfit)
	stack = ItemStack.new()
	stack.name = "Stack"
	stack.persistent = false
	stack.body = self
	stack.capacity_getter = _carry_capacity
	stack.position = Vector3(0, 0.62, -0.44)
	if _outfit != null and _outfit.prop_slot == "front":
		stack.position = _outfit.prop_position + Vector3(0, 0.15, 0.02)     # rides on the hand truck
	else:
		# Play-test 8: everyone else carries on a frame on their back.
		var pack := MeshKit.model("backpack")
		pack.name = "Backpack"
		add_child(pack)
	add_child(stack)
	if _outfit != null and _outfit.carry_scene != null:
		_carry_prop = _outfit.carry_scene.instantiate() as Node3D
		_carry_prop.position = stack.position - Vector3(0, 0.07, 0)
		_carry_prop.visible = false
		add_child(_carry_prop)
	_build_badge()
	_zzz = UiKit.label3d("Zzz", 72)
	_zzz.position.y = 2.3
	_zzz.visible = false
	add_child(_zzz)
	_doze_timer = randf_range(Config.DOZE_MIN, Config.DOZE_MAX)
	_home = global_position
	Tappable.attach(self, Vector3(1.0, 1.9, 1.0), _info)


## The face, skin and hair of this helper (the same every session).
func look() -> AppearanceData:
	return _look


## The job's work clothes.
func outfit() -> OutfitData:
	return _outfit


## Which OutfitData this helper wears ("lumberjack" and "quarry_worker" are
## the two kinds of gatherer).
func outfit_id() -> StringName:
	if job == Job.GATHERER:
		var area := get_node_or_null(source_path) as GatherArea
		var gathered: StringName = area.node_data.item.id if area != null and area.node_data != null and area.node_data.item != null else &"log"
		if gathered == &"cut_grass":
			return &"gardener"        # play-test 5: the Mower wears the gardener's clothes
		return &"lumberjack" if gathered == &"log" else &"quarry_worker"
	return StringName(KINDS[job])


## A world may dress a job differently (WorldData.outfits); otherwise the
## shared outfit in res://characters/outfits is used.
static func outfit_for(id: StringName) -> OutfitData:
	var w := GameState.world_data
	if w != null and w.outfits.get(String(id)) is OutfitData:
		return w.outfits[String(id)]
	var path := OUTFIT_DIR % id
	return load(path) as OutfitData if ResourceLoader.exists(path) else null


func _build_badge() -> void:
	_badge = Node3D.new()
	_badge.position.y = 2.25
	_badge.visible = false
	add_child(_badge)
	_badge.add_child(UiKit.sprite3d(UiKit.badge_disc(), 0.62, 4))
	if _outfit != null and _outfit.badge_icon != null:
		_badge.add_child(UiKit.sprite3d(_outfit.badge_icon, 0.46, 5))


## The job badge shows when the player is close or this helper's card is open.
func _tick_badge(delta: float) -> void:
	_badge_timer -= delta / maxf(Engine.time_scale, 0.001)
	if _badge_timer > 0.0:
		return
	_badge_timer = 0.2
	var p := GameState.player()
	var near := p != null and p.global_position.distance_to(global_position) <= Config.JOB_BADGE_RADIUS
	_badge.visible = (near or InfoCard.open_owner == self) and not _zzz.visible


## Hire moment: arrive in plain clothes, then "poof" into the work outfit.
func on_hired() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if model == null:
		return
	model.apply(_look)
	_poof = Config.HIRE_POOF_TIME
	model.play(&"spin")
	Fx.sparkle(global_position + Vector3(0, 1.0, 0))
	Fx.dust(global_position + Vector3(0, 0.3, 0))
	EventBus.helper_hired.emit(self)
	if job == Job.CARRIER:
		_show_route.call_deferred()


## v4: a dotted line from the basket to where this carrier takes it, for a
## few seconds after hiring, so the player sees the job at a glance.
func _show_route() -> void:
	if not _resolve() or _src == null or _dst == null or not is_inside_tree():
		return
	var parent := get_parent() as Node3D
	var map := get_world_3d().navigation_map
	var a := NavigationServer3D.map_get_closest_point(map, _src.to_global(_src.access_offset))
	var b := NavigationServer3D.map_get_closest_point(map, _dst.to_global(_dst.access_offset))
	var path := NavigationServer3D.map_get_path(map, a, b, true)
	if path.size() < 2:
		path = PackedVector3Array([a, b])
	var parts: Array = []
	var carry := 0.0
	for i in range(1, path.size()):
		var seg := path[i] - path[i - 1]
		var length := seg.length()
		var d := carry
		while d < length:
			var p := path[i - 1] + seg * (d / maxf(length, 0.001))
			parts.append(MeshKit.cyl(0.11, 0.11, 0.03, Vector3(p.x, 0.06, p.z), Color("fff3b0"), Vector3.ZERO, 8))
			d += 0.6
		carry = d - length
	if parts.is_empty():
		return
	var line := MeshKit.instance(parts, "")
	line.name = "RouteLine"
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(line)
	line.global_position = Vector3.ZERO
	var tw := line.create_tween()
	tw.tween_interval(Config.ROUTE_LINE_TIME)
	tw.tween_callback(line.queue_free)


func is_being_hired() -> bool:
	return _poof >= 0.0


## Play-test 3: workers are hired at the Workers Hut. The new hire appears at
## its door and walks to its job place before it starts work.
func arrive_from(door: Vector3) -> void:
	global_position = Vector3(door.x, 0.0, door.z)
	_arriving = true
	_arrive_time = 0.0


## True while a new hire is still on its way from the hut.
func is_arriving() -> bool:
	return _arriving


## Where its job is (its home spot), the place it walks to after hiring.
func job_place() -> Vector3:
	return _home


func _tick_arrival(delta: float) -> void:
	_arrive_time += delta
	if not has_destination():
		go_to(_home)
	# Keen to start: a new hire jogs to its job as fast as a worker goes, whatever its level.
	speed = speed_limit()
	# A long walk is fine; one that gets nowhere (a path not baked yet) is cut short.
	if walk(delta) or global_position.distance_to(_home) < 0.6 or _arrive_time > 90.0:
		_arriving = false
		if _arrive_time > 90.0:
			global_position = _home
		velocity = Vector3.ZERO
	model.animate(delta, velocity.length() / maxf(speed, 0.01))


func _tick_poof(delta: float) -> void:
	velocity = Vector3.ZERO
	_poof -= delta
	if _poof <= 0.0:
		_poof = -1.0
		model.apply(_look, _outfit)
		model.play(&"celebrate")
		Fx.sparkle(global_position + Vector3(0, 1.3, 0))
		AudioManager.play("happy", 1.3, -8.0)
	model.animate(delta, 0.0)


## The field, workshop, pen or area this helper works for (null for roaming jobs).
func work_node() -> Node:
	return get_node_or_null(source_path) if not source_path.is_empty() else null


func is_dynamic() -> bool:
	return job == Job.FEEDER or job == Job.BUILDER or job == Job.LOADER or (job == Job.CARRIER and _building != null)


func is_asleep() -> bool:
	return state == State.DOZE


func _carry_capacity() -> int:
	var base := Config.CARRIER_CARRY
	if job == Job.HARVESTER or job == Job.GATHERER:
		base = Config.HARVESTER_CARRY
	elif job == Job.BUILDER or job == Job.LOADER:
		base = Config.BUILDER_CARRY
	return mini(base + int(GameState.get_stat("helper_carry_bonus")) + (level() - 1) * Config.HELPER_LEVEL_CARRY, carry_limit())


## Play-test 22: the most a worker carries: less than the farmer does.
static func carry_limit() -> int:
	var farmer := int(GameState.get_stat("player_capacity"))
	return maxi(1, mini(int(floor(farmer * Config.HELPER_CARRY_SHARE)), farmer - 1))


## Play-test 22: the fastest a worker walks: slower than the farmer.
static func speed_limit() -> float:
	return GameState.get_stat("player_speed") * Config.HELPER_SPEED_SHARE


## This worker's walking pace: its level's, never the farmer's.
func walk_speed() -> float:
	return minf(GameState.get_stat("helper_speed") * GameState.get_stat("helper_speed_mult") * level_mult(), speed_limit())


## True if this helper is the gatherer of `area`.
func gathers_at(area: GatherArea) -> bool:
	return job == Job.GATHERER and _area == area


## Play-test 2: this helper's own level (tap it to train it).
func level() -> int:
	return GameState.helper_level(String(name))


## Walk speed and work rate at this helper's level (a new hire is slow).
func level_mult() -> float:
	return GameState.helper_mult(String(name))


## Seconds between two hand actions at this helper's level.
func action_interval() -> float:
	return Config.HELPER_ACTION_INTERVAL / maxf(level_mult(), 0.1)


## Where this helper works, for the Workers Hut list ("Carrot Field", "Stone Mill").
func workplace() -> String:
	var n := get_node_or_null(source_path)
	match job:
		Job.HARVESTER:
			return "%s, every farm block" % Tappable.item_name(item_id)
		Job.GARDENER:
			return "Farm blocks"
		Job.CARRIER:
			var dn: Variant = n.get("display_name") if n != null else null
			return String(dn) if dn != null and String(dn) != "" else (String(n.name).capitalize() if n != null else "?")
		Job.CASHIER:
			return "Farm Stand"
		Job.FEEDER:
			return "%s Pen" % (n as AnimalPen).data.display_name if n is AnimalPen and (n as AnimalPen).data != null else "?"
		Job.GATHERER:
			return (n as GatherArea).area_name if n is GatherArea else "?"
		Job.BUILDER:
			return "Building sites"
	return "Loading Bay"


func role_name() -> String:
	match job:
		Job.HARVESTER: return "Harvester"
		Job.CARRIER: return "Runner"
		Job.CASHIER: return "Cashier"
		Job.FEEDER: return "Feeder"
		Job.GATHERER:
			if _area != null and _area.item_id() == &"cut_grass":
				return "Mower"
			return "Lumberjack" if _area != null and _area.item_id() == &"log" else "Quarry worker"
		Job.BUILDER: return "Builder"
		Job.GARDENER: return "Gardener"
	return "Loader"


## True if this helper's job touches `node` (used by info cards).
func serves(node: Node) -> bool:
	if node == get_node_or_null(source_path) or (not dest_path.is_empty() and node == get_node_or_null(dest_path)):
		return true
	if job == Job.LOADER:
		return _bays.has(node)
	if job == Job.BUILDER:
		return node is RestorationSite and (node as RestorationSite).is_active()
	return false


func _resolve() -> bool:
	if _resolved:
		return true
	var src_node := get_node_or_null(source_path)
	match job:
		Job.HARVESTER:
			# Play-test 4: harvests its crop (item_id) on every farm block.
			if item_id == &"":
				return false
		Job.GARDENER:
			pass
		Job.CARRIER:
			if src_node == null:
				return false
			if dest_path.is_empty():
				# v5 Runner: every finished product of this workshop.
				if not ("outputs" in src_node):
					return false
				_building = src_node
			else:
				var dst_node := get_node_or_null(dest_path)
				if dst_node == null:
					return false
				_src = src_node.call("get_source_container", item_id)
				_dst = dst_node.call("get_dest_container", item_id)
				if _src == null or _dst == null:
					return false
		Job.CASHIER:
			_checkout = src_node as Checkout
			if _checkout == null:
				return false
		Job.FEEDER:
			_pen = src_node as AnimalPen
			if _pen == null or _pen.feed == null:
				return false
		Job.GATHERER:
			_area = src_node as GatherArea
			if _area == null:
				return false
			item_id = _area.item_id()
			add_to_group("gatherers")
		Job.LOADER:
			if src_node is VehicleBay:
				_bays = [src_node]
			elif src_node != null:
				_bays = src_node.find_children("*", "VehicleBay", true, false)
			if _bays.is_empty():
				return false
	_resolved = true
	return true


func _set_state(s: State) -> void:
	if job == Job.FEEDER and _src != null:
		if s == State.LOAD:
			_src.feeder_waiting = self
		elif _src.feeder_waiting == self:
			_src.feeder_waiting = null
	state = s
	state_time = 0.0


func _physics_process(delta: float) -> void:
	if _poof >= 0.0:
		_tick_poof(delta)
		return
	_tick_badge(delta)
	if _arriving:
		_tick_arrival(delta)
		return
	if not _resolve():
		model.animate(delta, 0.0)
		return
	speed = walk_speed()
	state_time += delta
	if job == Job.CASHIER:
		_tick_cashier(delta)
	elif not _tick_doze(delta):
		match job:
			Job.HARVESTER:
				_tick_harvester(delta)
			Job.GARDENER:
				_tick_gardener(delta)
			Job.GATHERER:
				_tick_gatherer(delta)
			Job.CARRIER:
				if _building != null:
					_tick_dynamic(delta)
				else:
					_tick_carrier(delta)
			_:
				_tick_dynamic(delta)
	_animate(delta)


## Tool animation for the job, carrying pose and the carried-crate prop.
func _animate(delta: float) -> void:
	var carrying := stack.total() > 0
	if _carry_prop != null:
		_carry_prop.visible = carrying
	var working := false
	match job:
		Job.HARVESTER, Job.GATHERER:
			working = state == State.LOAD
		Job.GARDENER:
			working = state == State.UNLOAD
		Job.FEEDER, Job.BUILDER:
			working = state == State.UNLOAD and carrying
	if _outfit != null and _outfit.action != &"":
		if working and job == Job.GARDENER and not _cell.is_empty() and is_instance_valid(_cell[0]) and (_cell[0] as Field).cell_state(_cell[1]) == Field.WILD:
			# Play-test 21: wild ground is dug with a hoe (the bucket waits).
			model.play(&"hoe", true, "prop_hoe")
		elif working:
			model.play(_outfit.action, job != Job.HARVESTER)
		else:
			model.stop_action()
	var carry := CharacterRig.Carry.NONE
	if carrying and not working:
		carry = CharacterRig.Carry.FRONT if _outfit != null and _outfit.prop_slot == "front" else CharacterRig.Carry.STACK
	model.animate(delta, velocity.length() / maxf(speed, 0.01), carry)


# ---------------------------------------------------------------- harvester
func _tick_harvester(delta: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector3.ZERO
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = 0.3 / level_mult()
			# v5: harvest until full, then carry the load to where it is used.
			# With nowhere to put it the harvester does not pick at all.
			var field := Field.nearest_with_ripe(get_tree(), item_id, global_position)
			if not stack.is_full() and field != null and (stack.total() > 0 or pick_delivery(item_id) != null):
				go_to(field.nearest_ripe(global_position, item_id))
				_set_state(State.MOVE_TO_SOURCE)
			elif stack.total() > 0:
				_deliver()
		State.MOVE_TO_SOURCE:
			if walk(delta):
				_timer = action_interval()
				_set_state(State.LOAD)
		State.LOAD:
			_timer -= delta
			if _timer > 0.0:
				return
			var here := Field.nearest_with_ripe(get_tree(), item_id, global_position)
			if here != null and stack.has_space_for(item_id) and here.harvest_near(global_position, Config.HARVEST_RADIUS, item_id) != &"":
				for k in Field.YIELD:          # (play-test 14: a big cell gives two)
					if k == 0 or stack.has_space_for(item_id):
						stack.push(item_id, here.last_harvest_position)
			_timer = 0.0
			_set_state(State.IDLE)
		State.MOVE_TO_TARGET:
			if walk(delta):
				_timer = 0.0
				_set_state(State.UNLOAD)
		State.UNLOAD:
			_unload(delta)


# ---------------------------------------------------------------- gardener (play-test 4)
## Works the cells the farm has already grown something in: digs a worn-out
## cell, fetches Scraps (bins, pens, hórreos) to compost it, then plants the
## crop that grew there before, paying for the packet. New wild cells are left
## to the farmer, who chooses what to grow.
func _tick_gardener(delta: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector3.ZERO
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = 0.5 / level_mult()
			_cell = _claim_cell()
			if _cell.is_empty():
				return
			var f: Field = _cell[0]
			var i: int = _cell[1]
			if f.cell_state(i) == Field.DUG and stack.count(&"scraps") == 0:
				var src := GameState.find_source(&"scraps", global_position)
				if src == null:
					_release_cell()
					return
				_src = src
				go_to(src.access_position())
				_set_state(State.MOVE_TO_SOURCE)
				return
			go_to(f.to_global(f.cell_position(i)))
			_set_state(State.MOVE_TO_TARGET)
		State.MOVE_TO_SOURCE:
			if walk(delta):
				_timer = action_interval()
				_set_state(State.LOAD)
		State.LOAD:
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = action_interval() * 0.5
			if _src != null and _src.count(&"scraps") > 0 and stack.has_space_for(&"scraps"):
				_src.pop_id(&"scraps")
				stack.push(&"scraps", _src.last_pop_position)
				return
			_set_state(State.IDLE)
		State.MOVE_TO_TARGET:
			if _cell.is_empty() or walk(delta):
				_timer = action_interval()
				_set_state(State.UNLOAD)
		State.UNLOAD:
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = action_interval()
			if _cell.is_empty() or not is_instance_valid(_cell[0]):
				_set_state(State.IDLE)
				return
			var f: Field = _cell[0]
			var i: int = _cell[1]
			var at := f.to_global(f.cell_position(i)) + Vector3(0, 0.2, 0)
			match f.cell_state(i):
				Field.WILD:
					f.dig(i)
				Field.DUG:
					if stack.count(&"scraps") == 0:
						_set_state(State.IDLE)
						return
					stack.pop_id(&"scraps")
					Fx.fly_item(&"scraps", stack.last_pop_position, at)
					f.compost(i)
				Field.FED:
					# Play-test 19: a bag sows the block; the gardener pays for
					# one only when the block has no seed left.
					var crop := f.wanted_crop(i)
					var price := SeedStall.seed_price(crop)
					if f.use_seed(i):
						loops_done += 1
						_release_cell()
						_set_state(State.IDLE)
						return
					if crop == &"" or not SeedStall.crop_open(crop) or not f.wants_bag(crop) or not GameState.spend(price):
						_release_cell()
						_set_state(State.IDLE)
						return
					Fx.float_text("-" + GameState.format_money(price), at + Vector3(0, 1.0, 0))
					f.sow(crop)
					loops_done += 1
					_release_cell()
					_set_state(State.IDLE)
				_:
					_release_cell()
					_set_state(State.IDLE)


## The nearest cell needing a gardener that no other gardener has taken.
func _claim_cell() -> Array:
	var mine: Variant = _claims.get(get_instance_id())
	if mine is Array and not (mine as Array).is_empty() and is_instance_valid(mine[0]):
		var f: Field = mine[0]
		var s := f.cell_state(mine[1])
		if s == Field.WILD or s == Field.DUG or s == Field.FED:
			return mine
	var taken: Array = []
	for k in _claims:
		if k != get_instance_id():
			taken.append(_claims[k])
	var found := Field.needs_gardener(get_tree(), global_position, taken)
	# A composted cell whose crop cannot be paid for or is not sold yet waits.
	if not found.is_empty():
		var f: Field = found[0]
		var crop := f.wanted_crop(found[1])
		if f.cell_state(found[1]) == Field.FED and (not SeedStall.crop_open(crop) or GameState.money < SeedStall.seed_price(crop)):
			found = []
	if found.is_empty():
		_claims.erase(get_instance_id())
	else:
		_claims[get_instance_id()] = found
	return found


func _release_cell() -> void:
	_claims.erase(get_instance_id())
	_cell = []


# ---------------------------------------------------------------- gatherer (lumberjack, quarry worker)
func _tick_gatherer(delta: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector3.ZERO
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = 0.3
			if not stack.is_full() and _area.has_ready() and (stack.total() > 0 or pick_delivery(item_id) != null):
				go_to(_area.nearest_ready(global_position))
				_set_state(State.MOVE_TO_SOURCE)
			elif stack.total() > 0:
				_deliver()
		State.MOVE_TO_SOURCE:
			if walk(delta):
				_set_state(State.LOAD)
		State.LOAD:
			# The node drops its items onto the stack while we stand next to it.
			velocity = Vector3.ZERO
			if stack.is_full() or not _area.ready_near(global_position) or state_time > 20.0:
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
			_load(delta)
		State.MOVE_TO_TARGET:
			if walk(delta):
				_timer = 0.0
				_blocked = 0.0
				_set_state(State.UNLOAD)
		State.UNLOAD:
			_unload(delta)


func _load(delta: float) -> void:
	velocity = Vector3.ZERO
	_timer -= delta
	var guard := 0
	while _timer <= 0.0 and guard < 32:
		guard += 1
		# Dynamic jobs never carry more than the target can take.
		if stack.is_full() or (is_dynamic() and stack.total() >= _dst.space_for(item_id)):
			if stack.total() > 0:
				_depart()
			else:
				_set_state(State.IDLE)
			return
		if _src.is_visible_in_tree() and _src.count(item_id) > 0 and not _src.player_taking and not _src.feeder_first(self):
			_src.pop_id(item_id)
			stack.push(item_id, _src.last_pop_position)
			_wait = 0.0
			_timer += action_interval()
		else:
			# Source is empty: wait here; leave with a part load after a moment.
			# (Play-test 22: at the Well the next bucket is on its way up.)
			if stack.total() > 0:
				_wait += 0.2
				if _wait >= (WELL_WAIT if _src.on_demand else Config.CARRIER_WAIT_FOR_MORE):
					_depart()
					return
			elif is_dynamic():
				# v4: a feeder waits a little at an empty basket, like the
				# carriers it shares it with; otherwise it never gets a turn.
				_wait += 0.2
				if job != Job.FEEDER or _wait >= 8.0:
					_wait = 0.0
					_set_state(State.IDLE)
					return
			_timer = 0.2
			return


## Play-test 22: true while this worker stands at `c` waiting to load from it
## (the Well draws a bucket only while someone waits for one).
func waiting_at(c: ItemContainer) -> bool:
	if state != State.LOAD or _src != c or stack.is_full():
		return false
	# (a feeder never carries more than the trough can take)
	return not (is_dynamic() and _dst != null and stack.total() >= _dst.space_for(item_id))


func _depart() -> void:
	go_to(_dst.access_position())
	_set_state(State.MOVE_TO_TARGET)


## v5 whole-job helpers: take what is on the stack to wherever it is wanted.
func _deliver() -> void:
	var d := pick_delivery(stack.items[stack.items.size() - 1], true)
	if d != null:
		_dst = d
		_depart()


func _whole_job() -> bool:
	return job == Job.HARVESTER or job == Job.GATHERER or job == Job.FEEDER or (job == Job.CARRIER and _building != null)


## v5 (2.3): where a load of `id` goes. The emptiest of the item's shelf, the
## workshops and troughs that use it and a restoration site waiting for it
## (the shelf wins a tie); a hórreo when all of those are full.
## Null means nowhere has room: the helper then stops producing.
## v5 (2.3): where a whole-job helper takes `id` next. Places that use the item
## take turns (the one served longest ago goes first; the shelf wins a tie,
## then workshops, then animals), so one hungry workshop cannot starve the
## rest. Storage is the last resort. `commit` marks the choice as served.
static var _served: Dictionary = {}       # container instance id -> turn number
static var _turn: int = 0


func pick_delivery(id: StringName, commit: bool = false) -> ItemContainer:
	var options: Array[ItemContainer] = []
	var tree := get_tree()
	for s: Shelf in tree.get_nodes_in_group("shelves"):
		if s.item.id == id and s.is_visible_in_tree() and s.has_space_for(id):
			options.append(s)
	for b in tree.get_nodes_in_group("buildings"):
		var pb := b as ProcessingBuilding
		if pb == null or not pb.is_visible_in_tree() or not pb.trays.has(id):
			continue
		var tray: ItemContainer = pb.trays[id]
		if tray.is_visible_in_tree() and tray.has_space_for(id):
			options.append(tray)
	for p: AnimalPen in tree.get_nodes_in_group("pens"):
		if p.is_visible_in_tree() and p.feed != null and p.data.feed_items.has(id) and p.feed.has_space_for(id):
			options.append(p.feed)
	for site: RestorationSite in tree.get_nodes_in_group("restoration_sites"):
		if site.is_active() and site.needed_items().has(id) and site.sink != null and site.sink.has_space_for(id):
			options.append(site.sink)
	if id == &"cut_grass":
		# Play-test 5: cut grass goes into a Compost Bin that has room for scraps.
		var near: DisposalBin = null
		for bin: DisposalBin in tree.get_nodes_in_group("bins"):
			if bin.is_visible_in_tree() and bin.wants_grass() and (near == null
					or bin.global_position.distance_squared_to(global_position) < near.global_position.distance_squared_to(global_position)):
				near = bin
		if near != null:
			options.append(near)
	var best: ItemContainer = null
	var best_turn := 0
	for c in options:
		var turn := int(_served.get(c.get_instance_id(), -1))
		if best == null or turn < best_turn:
			best = c
			best_turn = turn
	if best == null and id != &"cut_grass":      # grass is cut when it is wanted, never stored
		best = Horreo.best_for(tree, id, global_position)
	if best != null and commit:
		_turn += 1
		_served[best.get_instance_id()] = _turn
	return best


func _unload(delta: float) -> void:
	velocity = Vector3.ZERO
	_timer -= delta
	var guard := 0
	while _timer <= 0.0 and guard < 32:
		guard += 1
		if stack.total() == 0:
			loops_done += 1
			_timer = 0.0
			if job == Job.CARRIER and _building == null:
				go_to(_src.access_position())
				_set_state(State.MOVE_TO_SOURCE)
			else:
				_set_state(State.IDLE)
			return
		var id: StringName = stack.items[stack.items.size() - 1]
		if not (_dst.is_visible_in_tree() and _dst.has_space_for(id)):
			if _whole_job():
				# v5: never stand holding produce while somewhere else has room.
				var alt := pick_delivery(id, true)
				if alt != null and alt != _dst:
					_dst = alt
					_depart()
					return
			_timer = 0.2     # target is full: wait
			_blocked += 0.2
			if is_dynamic() and _blocked >= Config.DYNAMIC_HELPER_GIVE_UP:
				_blocked = 0.0
				_reroute_leftover(id)
			return
		stack.pop_id(id)
		_blocked = 0.0
		_dst.push(id, stack.last_pop_position, true)   # true = stocked by a helper
		_timer += action_interval()


# ---------------------------------------------------------------- dynamic jobs (feeder, builder, loader)
func _tick_dynamic(delta: float) -> void:
	match state:
		State.IDLE:
			if has_destination():
				walk(delta)      # strolling back home between tasks
			else:
				velocity = Vector3.ZERO
			_timer -= delta
			if _timer > 0.0:
				return
			_timer = 0.5
			if stack.total() > 0:
				_reroute_leftover(stack.items[stack.items.size() - 1])
			elif _pick_task():
				go_to(_src.access_position())
				_set_state(State.MOVE_TO_SOURCE)
			elif not has_destination() and global_position.distance_to(_home) > 1.5:
				go_to(_home)
		State.MOVE_TO_SOURCE:
			if walk(delta):
				_timer = 0.0
				_wait = 0.0
				_set_state(State.LOAD)
		State.LOAD:
			_load(delta)
		State.MOVE_TO_TARGET:
			if walk(delta):
				_timer = 0.0
				_blocked = 0.0
				_set_state(State.UNLOAD)
		State.UNLOAD:
			_unload(delta)


## Chooses the next haul. Sets _src, _dst and item_id; false if there is nothing to do.
func _pick_task() -> bool:
	match job:
		Job.CARRIER:
			# v5 Runner: the fullest output pad of the workshop that has somewhere to go.
			var most := 0
			var outs: Dictionary = _building.get("outputs")
			for id: StringName in outs:
				var out: ItemContainer = outs[id]
				var n := out.count(id)
				if n <= most or not out.is_visible_in_tree():
					continue
				var d := pick_delivery(id)
				if d == null:
					continue
				most = n
				_src = out
				_dst = d
				item_id = id
			if most > 0:
				_dst = pick_delivery(item_id, true)
			return most > 0
		Job.FEEDER:
			# v5: on the way back from the troughs, the animals' products go to
			# their shelf or workshop.
			if _product_turn and _take_product():
				_product_turn = false
				return true
			var best_fill := 2.0
			var found := false
			var options: Array = []     # [target, item]
			if GameState.get_stat("water_pump") <= 0.0:
				options.append([_pen.water, &"water"])
			for fid in _pen.data.feed_items:
				options.append([_pen.feed, fid])
			for opt: Array in options:
				var target: PileContainer = opt[0]
				var space := target.space_for(opt[1])
				if space < 3 and target.total() > 0:
					continue
				var src := GameState.find_source(opt[1], global_position)
				if src == null:
					continue
				var fill := float(target.total()) / maxf(target.get_capacity(), 1.0)
				if fill < best_fill:
					best_fill = fill
					_src = src
					_dst = target
					item_id = opt[1]
					found = true
			if found:
				_product_turn = true
				return true
			if _take_product():
				return true
			# Nothing in stock anywhere: go and wait where the feed comes from
			# when the trough is running low.
			for fid: StringName in _pen.data.feed_items:
				if _pen.feed.total() * 2 > _pen.feed.get_capacity():
					continue
				for n in get_tree().get_nodes_in_group("item_sources"):
					if not (n as Node3D).is_visible_in_tree() or n.is_in_group("storage"):
						continue
					# A field hands out its crate for any id: only its own crop counts.
					if n is Field and (n as Field).item_id() != fid:
						continue
					var c: ItemContainer = n.call("get_source_container", fid)
					if c != null and c.is_visible_in_tree():
						_src = c
						_dst = _pen.feed
						item_id = fid
						_wait = 0.0
						return true
			return false
		Job.BUILDER:
			var sites: Array = get_tree().get_nodes_in_group("restoration_sites")
			sites.sort_custom(func(a: RestorationSite, b: RestorationSite) -> bool: return a.data.order < b.data.order)
			for s: RestorationSite in sites:
				if not s.is_active():
					continue
				for id: StringName in s.needed_items():
					var src := GameState.find_source(id, global_position)
					if src != null:
						_src = src
						_dst = s.sink
						item_id = id
						return true
		Job.LOADER:
			for b: VehicleBay in _bays:
				if not b.is_loading():
					continue
				for id: StringName in b.needed_items():
					var src := GameState.find_source(id, global_position)
					var sink := b.sink_for(id)
					if src != null and sink != null:
						_src = src
						_dst = sink
						item_id = id
						return true
	return false


func _take_product() -> bool:
	if _pen.product == null or _pen.data.product == null:
		return false
	var id: StringName = _pen.data.product.id
	if _pen.product.count(id) <= 0:
		return false
	var d := pick_delivery(id, true)
	if d == null:
		return false
	_src = _pen.product
	_dst = d
	item_id = id
	return true


## The target no longer wants what we carry (the player finished the job):
## bring it back to where it came from, or to a hórreo.
func _reroute_leftover(id: StringName) -> void:
	if _dst != null and _dst.is_visible_in_tree() and _dst.has_space_for(id):
		_depart()
		return
	var options: Array = []
	if _src != null:
		options.append(_src)
	var store := Horreo.best_for(get_tree(), id, global_position)
	if store != null:
		options.append(store)
	for c: ItemContainer in options:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.has_space_for(id):
			_dst = c
			_depart()
			return
	_set_state(State.IDLE)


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
				_checkout.cashier_mult = level_mult()
				loops_done += 1
				_set_state(State.UNLOAD)
		_:
			velocity = Vector3.ZERO
			_checkout.cashier_present = true
			_checkout.cashier_mult = level_mult()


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


# ---------------------------------------------------------------- info card
func _route_text() -> String:
	match job:
		Job.HARVESTER:
			return "%s on the farm blocks -> shelf, workshop or storage" % Tappable.item_name(item_id)
		Job.GARDENER:
			return "Digs, composts and replants worn-out cells"
		Job.CARRIER:
			if _building != null:
				return "%s -> shelf, workshop or storage" % String(_building.name).capitalize()
			var a := get_node_or_null(source_path)
			var b := get_node_or_null(dest_path)
			return "%s: %s -> %s" % [Tappable.item_name(item_id), a.name.capitalize() if a != null else "?", b.name.capitalize() if b != null else "?"]
		Job.CASHIER:
			return "Serves the checkout"
		Job.FEEDER:
			return "Feed and water -> %s pen, products -> shelf or workshop" % (_pen.data.display_name if _pen != null else "?")
		Job.GATHERER:
			return "%s -> workshop, building site or storage" % (_area.area_name if _area != null else "?")
		Job.BUILDER:
			return "Materials -> active restoration site"
	return "Stock -> waiting vehicles"


func _info() -> Dictionary:
	_resolve()
	var rows: Array = [
		Tappable.row("Route", _route_text()),
		Tappable.row("Carries", "%d items" % _carry_capacity() if job != Job.CASHIER else "-"),
		Tappable.row("Speed", "%s m/s" % str(snappedf(walk_speed(), 0.01))),
		Tappable.row("State", "Asleep" if is_asleep() else "Awake"),
	]
	# Play-test 2: train this helper (faster walking and working, carries one more).
	var lvl := level()
	var level_row := Tappable.row("Level", "%d / %d" % [lvl, Config.HELPER_LEVEL_MAX])
	if lvl < Config.HELPER_LEVEL_MAX:
		var cost := GameState.helper_level_cost(String(name))
		var text := "Train %s" % GameState.format_money(cost)
		level_row["button"] = {"text": text, "action": func() -> void: train(), "disabled": not GameState.can_upgrade_helper(String(name))}
	rows.insert(0, level_row)
	return {"title": role_name(), "description": "A hired helper. Train it to walk and work faster and carry more. Walk up to a sleeping helper to wake them.",
		"rows": rows}


## Buys this helper's next level.
func train() -> bool:
	if not GameState.upgrade_helper(String(name)):
		return false
	AudioManager.play("kaching", 1.15, -6.0)
	AudioManager.haptic()
	Fx.sparkle(global_position + Vector3(0, 1.0, 0))
	var text := "Level %d" % level()
	Fx.float_text(text, global_position + Vector3(0, 2.4, 0), Color("ffe58a"))
	return true
