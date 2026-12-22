class_name FarmDirector
extends Node
## v5 (Section 6): limits how many things may ask for the player's attention
## at once. The limit comes from the Busy level (2, 3 or 4); needs beyond it
## are held, not ignored: a farmhand keeps a held workshop moving slowly, a
## held vehicle's timer pauses and customers at a held shelf wait patiently.
## The Director never creates a problem; it only holds back ones that would
## happen anyway.

enum Kind { EMPTY_INPUT, FULL_OUTPUT, EMPTY_SHELF, ORDER_EXPIRING, IDLE_HELPER }

const KIND_TEXT := {
	Kind.EMPTY_INPUT: "needs %s", Kind.FULL_OUTPUT: "is full of %s", Kind.EMPTY_SHELF: "shelf is empty",
	Kind.ORDER_EXPIRING: "order is running out", Kind.IDLE_HELPER: "has nowhere to put %s",
}
const TICK_S := 0.5
const EARLY_S := 600.0              # first 10 minutes: the limit is 2 whatever the level
const EARLY_LIMIT := 2
const CALM_CLEARS := 3              # this many needs cleared by the player ...
const CALM_WINDOW_S := 60.0         # ... within this time ...
const CALM_LIMIT := 1               # ... drop the limit to this ...
const CALM_S := 45.0                # ... for this long
const NEAR_M := 15.0
const CLEARED_BY_PLAYER_M := 6.0
const ORDER_EXPIRING_S := 60.0
const HELPER_IDLE_S := 20.0
const FARMHAND_INTERVAL_S := 6.0    # a farmhand moves 1 item every 6 s (under 25% of a helper)
const MAX_FARMHANDS := 2

## One thing that asks for attention.
class Need:
	var key: String
	var node: Node3D
	var kind: int
	var item: StringName
	var value: float            # dollars per minute lost while it lasts
	var born: float
	var visible: bool = false
	var seen: bool = true

	func text() -> String:
		var who := String(node.get("display_name")) if node.get("display_name") != null and String(node.get("display_name")) != "" else String(node.name).capitalize()
		var what := String(FarmDirector.KIND_TEXT[kind])
		if what.contains("%s"):
			var d: ItemData = GameState.items.get(item)
			what = what % (d.display_name.to_lower() if d != null else "stock")
		return "%s %s" % [who, what]

var needs: Dictionary = {}          # key -> Need
var calm_left: float = 0.0
var cleared_total: int = 0
var time_s: float = 0.0

var _tick: float = 0.0
var _clears: Array = []             # times the player cleared a visible need
var _farmhands: Array = []
var _prober: Farmhand


static func instance() -> FarmDirector:
	var main := GameState.world()
	return main.get_node_or_null("FarmDirector") as FarmDirector if main != null else null


func _ready() -> void:
	add_to_group("farm_director")


# ---------------------------------------------------------------- queries
func limit() -> int:
	if calm_left > 0.0:
		return CALM_LIMIT
	if SaveManager.play_time_s + time_s < EARLY_S and not Config.director_skip_early:
		return EARLY_LIMIT
	return Adaptive.needs_limit()


## Visible needs, the most urgent first (6.2).
func visible_needs() -> Array:
	var out: Array = []
	for n: Need in needs.values():
		if n.visible:
			out.append(n)
	out.sort_custom(func(a: Need, b: Need) -> bool: return _before(a, b))
	return out


func held_needs() -> Array:
	var out: Array = []
	for n: Need in needs.values():
		if not n.visible:
			out.append(n)
	return out


func need_of(node: Node) -> Need:
	for n: Need in needs.values():
		if n.node == node:
			return n
	return null


## True when this node's problem is being held back (no icon, no arrow).
func holds(node: Node) -> bool:
	var found := false
	for n: Need in needs.values():
		if n.node == node:
			if n.visible:
				return false
			found = true
	return found


## "green", "yellow" (held need) or "red" (visible need) for a set of nodes.
func light(nodes: Array) -> String:
	var out := "green"
	for n: Need in needs.values():
		if nodes.has(n.node):
			if n.visible:
				return "red"
			out = "yellow"
	return out


func score(n: Need) -> float:
	var s := maxf(n.value, 0.01)
	var goal := GoalTracker.current()
	if goal != null and _part_of_goal(n, goal):
		s *= 2.0
	var player := GameState.player()
	if player != null and player.global_position.distance_to(n.node.global_position) <= NEAR_M:
		s *= 1.5
	return s


func _part_of_goal(n: Need, goal: GoalData) -> bool:
	if goal.kind == &"produce":
		return n.item == goal.target or (n.node.has_method("produced_items") and (n.node.call("produced_items") as Array).has(goal.target))
	if goal.kind == &"order":
		return n.node is VehicleBay and (n.node as VehicleBay).data.id == goal.target
	return false


func _before(a: Need, b: Need) -> bool:
	var sa := score(a)
	var sb := score(b)
	if not is_equal_approx(sa, sb):
		return sa > sb
	return a.born < b.born


# ---------------------------------------------------------------- the two checks
func _physics_process(delta: float) -> void:
	time_s += delta
	calm_left = maxf(0.0, calm_left - delta)
	_tick += delta
	if _tick < TICK_S:
		return
	_tick = 0.0
	refresh()


## Collects what needs attention, decides which may show, applies the rest.
func refresh() -> void:
	for n: Need in needs.values():
		n.seen = false
	_collect()
	var player := GameState.player()
	for key: String in needs.keys():
		var n: Need = needs[key]
		if n.seen and is_instance_valid(n.node):
			continue
		# Gone. Cleared by the player if they are standing there.
		if n.visible and is_instance_valid(n.node) and player != null and player.global_position.distance_to(n.node.global_position) <= CLEARED_BY_PLAYER_M:
			_clears.append(time_s)
			cleared_total += 1
		if is_instance_valid(n.node):
			_apply(n, false)
		needs.erase(key)
	while not _clears.is_empty() and float(_clears[0]) < time_s - CALM_WINDOW_S:
		_clears.pop_front()
	if _clears.size() >= CALM_CLEARS and calm_left <= 0.0:
		calm_left = CALM_S
		_clears.clear()
	# Which may show: the ones already showing keep their place while they
	# fit (no flicker), then the highest scores.
	var order: Array = needs.values()
	order.sort_custom(func(a: Need, b: Need) -> bool:
		if a.visible != b.visible:
			return a.visible
		return _before(a, b))
	var cap := limit()
	for i in order.size():
		var n: Need = order[i]
		n.visible = i < cap
		_apply(n, true)
	Adaptive.report_needs(mini(order.size(), cap), cap)
	_run_farmhands()


func _raise(node: Node3D, kind: int, item: StringName, value: float) -> void:
	var key := "%d:%d" % [node.get_instance_id(), kind]
	var n: Need = needs.get(key)
	if n == null:
		n = Need.new()
		n.key = key
		n.node = node
		n.kind = kind
		n.born = time_s
		needs[key] = n
	n.item = item
	n.value = value
	n.seen = true


func _settled(node: Node) -> bool:
	var chains := ChainTracker.instance()
	return chains != null and chains.is_settled(node)


func _collect() -> void:
	var tree := get_tree()
	# Workshops: an empty input or a full output stops production.
	for b in tree.get_nodes_in_group("buildings"):
		var pb := b as ProcessingBuilding
		# (play-test 22: the Well works only while someone draws from it)
		if pb == null or not pb.is_visible_in_tree() or _settled(pb) or pb.is_working() or pb.on_demand:
			continue
		for i in pb.recipes.size():
			if not pb.recipe_active(i):
				continue
			var r: RecipeData = pb.recipes[i]
			var per_min := GameState.price_of(r.output.id) * r.output_count * 60.0 / maxf(pb.cycle_time(r), 0.1)
			var out: ItemContainer = pb.outputs[r.output.id]
			if out.total() + r.output_count > out.get_capacity():
				_raise(pb, Kind.FULL_OUTPUT, r.output.id, per_min)
				break
			var missing := _missing_input(pb, r)
			if missing != &"":
				_raise(pb, Kind.EMPTY_INPUT, missing, per_min)
				break
	# Animal pens.
	for p in tree.get_nodes_in_group("pens"):
		var pen := p as AnimalPen
		if pen == null or not pen.is_visible_in_tree() or _settled(pen) or pen.animal_count() <= 0:
			continue
		var per_min := GameState.price_of(pen.data.product.id) * pen.animal_count() * 60.0 / maxf(pen.data.cycle_s, 0.1)
		if pen.product.is_full():
			_raise(pen, Kind.FULL_OUTPUT, pen.data.product.id, per_min)
		elif pen.feed.total() == 0:
			_raise(pen, Kind.EMPTY_INPUT, pen.data.feed_items[0], per_min)
		elif pen.water.total() == 0 and GameState.get_stat("water_pump") <= 0.0:
			_raise(pen, Kind.EMPTY_INPUT, &"water", per_min)
	# Shelves: empty while a customer stands there wanting the product.
	var waiting := {}
	for c in tree.get_nodes_in_group("customers"):
		var cust := c as Customer
		if cust != null and cust.state == Customer.State.AT_SHELF and cust.get("_shelf") != null:
			waiting[cust.get("_shelf")] = int(waiting.get(cust.get("_shelf"), 0)) + 1
	for s in tree.get_nodes_in_group("shelves"):
		var shelf := s as Shelf
		if shelf == null or not shelf.is_visible_in_tree() or shelf.total() > 0 or not waiting.has(shelf) or _settled(shelf):
			continue
		_raise(shelf, Kind.EMPTY_SHELF, shelf.item.id, GameState.price_of(shelf.item.id) * 6.0 * int(waiting[shelf]))
	# Vehicle orders with under a minute left.
	for b in tree.get_nodes_in_group("vehicle_bays"):
		var bay := b as VehicleBay
		if bay == null or not bay.is_loading() or bay.needed_items().is_empty():
			continue
		if bay.time_left() < ORDER_EXPIRING_S:
			_raise(bay, Kind.ORDER_EXPIRING, &"", float(bay.reward_preview()))
	# Helpers standing with their hands full and nowhere to go.
	for h in tree.get_nodes_in_group("helpers"):
		var helper := h as Helper
		if helper == null or not helper.is_visible_in_tree() or helper.is_asleep() or helper.stack == null:
			continue
		if helper.state == Helper.State.IDLE and helper.state_time >= HELPER_IDLE_S and helper.stack.total() > 0 and not _settled(helper.work_node()):
			var id: StringName = helper.stack.items[0]
			_raise(helper, Kind.IDLE_HELPER, id, GameState.price_of(id) * 4.0)


func _missing_input(pb: ProcessingBuilding, r: RecipeData) -> StringName:
	for key in r.inputs:
		var id := StringName(key)
		if pb.trays.has(id) and (pb.trays[id] as ItemContainer).count(id) < int(r.inputs[key]):
			return id
	return &""


func _apply(n: Need, active: bool) -> void:
	var held := active and not n.visible
	n.node.set_meta("need_held", held)
	var status: Variant = n.node.get("_status")
	if status is StatusIcon:
		(status as StatusIcon).muted = held


# ---------------------------------------------------------------- farmhands (held needs keep moving)
func _run_farmhands() -> void:
	var jobs: Array = []
	for n: Need in held_needs():
		if n.kind == Kind.EMPTY_INPUT or n.kind == Kind.FULL_OUTPUT:
			jobs.append(n)
	jobs.sort_custom(func(a: Need, b: Need) -> bool: return _before(a, b))
	# A farmhand never makes anything: only needs with something to move count.
	if _prober == null:
		_prober = Farmhand.new()
		_prober.name = "FarmhandProbe"
		_prober.set_physics_process(false)
		get_parent().add_child(_prober)
	jobs = jobs.filter(func(n: Need) -> bool: return _prober.can_help(n))
	# Keep hands on the job they have; send free ones to what is left.
	var taken := {}
	for f: Farmhand in _farmhands:
		if f.need != null and needs.has(f.need.key) and not f.need.visible and jobs.has(f.need):
			taken[f.need.key] = true
		else:
			f.release()
	for n: Need in jobs:
		if taken.has(n.key):
			continue
		var free: Farmhand = null
		for f: Farmhand in _farmhands:
			if f.need == null:
				free = f
				break
		if free == null and _farmhands.size() < MAX_FARMHANDS:
			free = Farmhand.new()
			free.name = "Farmhand%d" % (_farmhands.size() + 1)
			get_parent().add_child(free)
			free.global_position = _farmhand_home()
			_farmhands.append(free)
		if free == null:
			break
		free.assign(n, _farmhand_home())
		taken[n.key] = true


func _farmhand_home() -> Vector3:
	var hut := get_parent().get_node_or_null("World/Buildings/HelperHut") as Node3D
	return hut.global_position + Vector3(0, 0, 4.8) if hut != null else Vector3(0, 0, 7.0)      # outside its door


func farmhands() -> Array:
	return _farmhands


func debug_text() -> String:
	var lines: Array[String] = ["Director: %d shown of %d (limit %d%s)" % [visible_needs().size(), needs.size(), limit(), ", calm %d s" % int(calm_left) if calm_left > 0.0 else ""]]
	for n: Need in visible_needs():
		lines.append("  ! %s (%.0f)" % [n.text(), score(n)])
	for n: Need in held_needs():
		lines.append("  held: %s" % n.text())
	return "\n".join(lines)
