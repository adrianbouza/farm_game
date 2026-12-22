class_name Travel
extends Node3D
## v5 (Section 9): stimulation on the move. Every trip passes something worth
## doing or grabbing, and none of it can be lost or missed with a penalty.
##
##   9.1 pass-through: walking within 1.5 m of a shelf, tray, trough or order
##       slot hands over up to 3 matching items without stopping.
##   9.2 pickups: coin trails along the lanes, wild berry bushes beside long
##       paths (a few coins each; play-test 22: no longer crops in the
##       backpack), now and then a lost young animal of a kind the farm keeps (the
##       lucky parcel prefers paths too, see Engagement).
##   9.3 paths are 20% faster than grass. Play-test 3: the momentum boost and
##       its "flow" meter beside the farmer are gone (the user found the
##       filling bar distracting); the farmer always walks a little
##       faster instead (CRUISE), so speed only depends on the ground.
##
## Pickups never block a path, never expire and never count as needs.

# ---- 9.1
const PASS_RANGE_M := 1.5
const PASS_MAX_ITEMS := 3
const PASS_MIN_SPEED := 1.5
# ---- 9.2
const COINS_PER_TRAIL := Vector2i(5, 10)
const COIN_SPACING_M := 1.2
const TRAIL_RESPAWN_S := Vector2(120.0, 180.0)
const MAX_TRAILS := 3
const COIN_REACH_M := 0.9
const BUSH_ITEMS := 3
const BUSH_RESPAWN_S := Vector2(120.0, 180.0)
const BUSH_MIN_PATH_M := 14.0
const MAX_BUSHES := 3
const LOST_EVERY_S := Vector2(150.0, 260.0)
const LOST_REACH_M := 1.2
# Play-test 3: which animal can get lost, by the pen that must be built
# first, and how small the young one is next to a grown animal.
const LOST_KINDS := {"chicken": [&"chicken_pen", 1.0], "pig": [&"pig_pen", 0.6], "cow": [&"cow_pen", 0.55], "sheep": [&"sheep_pen", 0.65]}
const LOST_SOUNDS := {"chicken": "cluck", "pig": "oink", "cow": "moo", "sheep": "baa"}
# ---- 9.3
const PATH_SPEED := 1.2
## Play-test 3: the flow bar (up to +20% after 10 s of walking) is gone; in its
## place the farmer always walks a little faster, so the farm does not feel
## slower without it.
const CRUISE := 1.1

var coins_total: int = 0
var passed_total: int = 0

var _passed: Dictionary = {}       # TransferZone -> items handed over on this pass
var _trails: Array = []            # each: Array of coin nodes
var _trail_in: float = 6.0
var _jingle: int = 0
var _jingle_t: float = 0.0
var _bushes: Array = []            # {"node", "ready", "left"}
var _lost: Node3D
var _lost_in: float = 90.0
var _lost_t: float = 0.0
var _lost_dir: Vector3 = Vector3.RIGHT
var _lost_kind: String = "chicken"
var _slow: float = 0.0


static func instance() -> Travel:
	var main := GameState.world()
	return main.get_node_or_null("Travel") as Travel if main != null else null


func _ready() -> void:
	EventBus.unlocked.connect(func(_id: StringName) -> void:
		_open_cache.clear())
	_place_bushes.call_deferred()


func _ground() -> Node:
	var main := GameState.world()
	return main.get_node_or_null("World/Ground") if main != null else null


func path_rects() -> Array:
	var g := _ground()
	if g == null:
		return []
	var out: Array = (g.get("path_rects") as Array).duplicate()
	out.append(g.get("road_rect"))
	return out


func on_path(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for r: Rect2 in path_rects():
		if r.has_point(p):
			return true
	return false


## Is this spot in a part of the farm the player has opened?
func is_open(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for g in get_tree().get_nodes_in_group("zone_gates"):
		var gate := g as ZoneGate
		if gate != null and not gate.is_open and gate.zone_rect.has_point(p):
			return false
	var main := GameState.world()
	if main == null:
		return false
	var map := main.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false                     # the map is not ready yet
	var snapped := NavigationServer3D.map_get_closest_point(map, pos)
	return Vector2(snapped.x - pos.x, snapped.z - pos.z).length() < 0.5


# ---------------------------------------------------------------- 9.3 paths
## Everything this node does to the farmer's speed: paths are faster than
## grass, and the farmer always walks at CRUISE.
func speed_mult() -> float:
	var p := GameState.player()
	return (PATH_SPEED if p != null and on_path(p.global_position) else 1.0) * CRUISE


# ---------------------------------------------------------------- 9.1 pass-through
func _tick_pass(player: Node3D) -> void:
	var stack: ItemStack = player.get("stack")
	var speed := (player.get("velocity") as Vector3).length()
	for z in get_tree().get_nodes_in_group("transfer_zones"):
		var zone := z as TransferZone
		if zone == null or zone.container == null or not zone.is_inside_tree() or not zone.is_visible_in_tree():
			continue
		var flat := zone.global_position - player.global_position
		flat.y = 0.0
		if flat.length() > PASS_RANGE_M + maxf(zone.size.x, zone.size.z) * 0.5:
			_passed.erase(zone)
			continue
		if not zone.pass_through or zone.mode != TransferZone.Mode.GIVE or zone.monitoring == false:
			continue
		if speed < PASS_MIN_SPEED or stack == null or stack.total() == 0:
			continue
		# Standing inside the zone is the zone's own business (it empties everything).
		if zone.overlaps_body(player):
			continue
		var given := int(_passed.get(zone, 0))
		while given < PASS_MAX_ITEMS:
			var id := stack.pop_matching(zone.container.has_space_for)
			if id == &"":
				break
			zone.container.push(id, stack.last_pop_position, false)
			given += 1
			passed_total += 1
			GameState.bump("pass_items")
			# A short whoosh and a small coin pop.
			AudioManager.play("step", 1.7, -5.0)
			AudioManager.play("pop", 1.6, -9.0)
			Fx.sparkle(zone.global_position + Vector3(0, 1.0, 0))
		_passed[zone] = given


# ---------------------------------------------------------------- 9.2 coin trails
func coin_value() -> int:
	return maxi(1, int(round(GameState.recent_income_per_second() * 0.4)))


func trails() -> Array:
	return _trails


## A line of coins along a lane the player has opened (null when no room was found).
func spawn_trail(from: Variant = null, dir: Vector3 = Vector3.RIGHT, count: int = 0) -> Array:
	var points: Array = []
	if from != null:
		var n := count if count > 0 else randi_range(COINS_PER_TRAIL.x, COINS_PER_TRAIL.y)
		for i in n:
			points.append((from as Vector3) + dir.normalized() * COIN_SPACING_M * i)
	else:
		points = _trail_points()
	if points.size() < COINS_PER_TRAIL.x:
		return []
	var coins: Array = []
	for p: Vector3 in points:
		var coin := MeshKit.instance([
			MeshKit.cyl(0.2, 0.2, 0.05, Vector3(0, 0, 0), Models.GOLD, Vector3(90, 0, 0), 12),
			MeshKit.cyl(0.13, 0.13, 0.06, Vector3(0, 0, 0), Models.GOLD_D, Vector3(90, 0, 0), 10)], "trail_coin")
		coin.name = "TrailCoin"
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(coin)
		coin.global_position = Vector3(p.x, 0.5, p.z)
		coins.append(coin)
	_trails.append(coins)
	return coins


func _trail_points() -> Array:
	var rects := path_rects()
	rects.pop_back()
	for attempt in 14:
		if rects.is_empty():
			break
		var r: Rect2 = rects[randi() % rects.size()]
		var along_x := r.size.x >= r.size.y
		var n := randi_range(COINS_PER_TRAIL.x, COINS_PER_TRAIL.y)
		var length := (n - 1) * COIN_SPACING_M
		var room := (r.size.x if along_x else r.size.y) - length - 1.0
		if room <= 0.0:
			continue
		var start := randf() * room + 0.5
		# Play-test 16: down the middle of the lane (two trails at random
		# offsets in one lane made a ragged double row).
		var mid := (r.position.y + r.size.y * 0.5) if along_x else (r.position.x + r.size.x * 0.5)
		var pts: Array = []
		var ok := true
		for i in n:
			var d := start + i * COIN_SPACING_M
			var p := Vector3(r.position.x + d, 0, mid) if along_x else Vector3(mid, 0, r.position.y + d)
			if not is_open(p) or _near_coins(p, 2.5):
				ok = false
				break
			pts.append(p)
		if ok:
			return pts
	return []


## True if a coin of another trail lies within `reach` metres (a new trail
## never runs beside or across one already on the ground).
func _near_coins(p: Vector3, reach: float) -> bool:
	for trail: Array in _trails:
		for coin: Node3D in trail:
			if is_instance_valid(coin) and Vector2(coin.global_position.x - p.x, coin.global_position.z - p.z).length() < reach:
				return true
	return false


func _tick_coins(delta: float, player: Node3D) -> void:
	_jingle_t -= delta
	if _jingle_t <= 0.0:
		_jingle = 0
	for trail: Array in _trails:
		for i in range(trail.size() - 1, -1, -1):
			var coin: Node3D = trail[i]
			coin.rotation.y += delta * 3.0
			var flat := coin.global_position - player.global_position
			flat.y = 0.0
			if flat.length() <= COIN_REACH_M:
				trail.remove_at(i)
				_take_coin(coin)
	_trails = _trails.filter(func(t: Array) -> bool: return not t.is_empty())
	if _trails.size() < MAX_TRAILS:
		_trail_in -= delta
		if _trail_in <= 0.0:
			_trail_in = randf_range(TRAIL_RESPAWN_S.x, TRAIL_RESPAWN_S.y)
			spawn_trail()


func _take_coin(coin: Node3D) -> void:
	var value := coin_value()
	GameState.add_money(value)
	GameState.bump("trail_coins")
	coins_total += 1
	# A jingle that rises in pitch along the trail.
	AudioManager.play("cash", 1.0 + 0.08 * mini(_jingle, 10), -6.0)
	_jingle += 1
	_jingle_t = 1.2
	Fx.float_text("+" + GameState.format_money(value), coin.global_position + Vector3(0, 0.6, 0), Color("b8860b"))
	coin.queue_free()


# ---------------------------------------------------------------- 9.2 wild berry bushes
func bushes() -> Array:
	return _bushes


## Bushes stand just off the longest paths, so they never block one.
func _place_bushes() -> void:
	var rects := path_rects()
	rects.pop_back()
	rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return maxf(a.size.x, a.size.y) > maxf(b.size.x, b.size.y))
	for r: Rect2 in rects:
		if _bushes.size() >= MAX_BUSHES or maxf(r.size.x, r.size.y) < BUSH_MIN_PATH_M:
			break
		var along_x := r.size.x >= r.size.y
		for t: float in [0.3, 0.7]:
			if _bushes.size() >= MAX_BUSHES:
				break
			var p := Vector3(r.position.x + r.size.x * t, 0, r.position.y + 0.45) if along_x else Vector3(r.position.x + 0.45, 0, r.position.y + r.size.y * t)
			add_bush(p)


func add_bush(at: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.name = "BerryBush"
	node.add_child(MeshKit.instance([
		MeshKit.sph(0.5, Vector3(0, 0.35, 0), Models.GREEN_D, Vector3(1.2, 0.8, 1.2)),
		MeshKit.sph(0.36, Vector3(0.3, 0.5, 0.1), Models.GREEN, Vector3(1, 0.9, 1))]))
	var berries := MeshKit.instance([
		MeshKit.sph(0.09, Vector3(-0.2, 0.55, 0.3), Models.RED), MeshKit.sph(0.09, Vector3(0.25, 0.7, 0.25), Models.RED),
		MeshKit.sph(0.09, Vector3(0.05, 0.45, 0.45), Models.RED), MeshKit.sph(0.08, Vector3(0.42, 0.45, -0.1), Models.RED)])
	berries.name = "Berries"
	node.add_child(berries)
	add_child(node)
	node.global_position = Vector3(at.x, 0, at.z)
	var b := {"node": node, "ready": true, "left": 0.0}
	_bushes.append(b)
	return b


## Play-test 22: what a bush's berries are worth: BUSH_ITEMS of the dearest
## crop on sale in the Seed Hut. A bush pays that in coins. (It used to put
## three of a crop in the farmer's backpack, carrots on every farm since the
## blocks came: "a bug that randomly adds carrots", in the way of whatever was
## being carried.)
func bush_value() -> int:
	var best := 1
	for crop: StringName in GameState.crops:
		if SeedStall.crop_open(crop):
			best = maxi(best, GameState.price_of(crop))
	return BUSH_ITEMS * best


func _tick_bushes(delta: float, player: Node3D) -> void:
	for b: Dictionary in _bushes:
		var node: Node3D = b["node"]
		node.visible = is_open_cached(node)
		if not bool(b["ready"]):
			b["left"] = float(b["left"]) - delta
			if float(b["left"]) <= 0.0:
				b["ready"] = true
				(node.get_node("Berries") as Node3D).visible = true
			continue
		if not node.visible:
			continue
		var flat := node.global_position - player.global_position
		flat.y = 0.0
		if flat.length() > 1.3:
			continue
		# (nothing goes in the backpack: see bush_value)
		var value := bush_value()
		GameState.add_money(value)
		GameState.bump("bushes_picked")
		Fx.float_text("Wild berries +%s" % GameState.format_money(value), node.global_position + Vector3(0, 1.2, 0), Color("b8860b"))
		b["ready"] = false
		b["left"] = randf_range(BUSH_RESPAWN_S.x, BUSH_RESPAWN_S.y)
		(node.get_node("Berries") as Node3D).visible = false
		AudioManager.play("pop", 1.2, -5.0)
		Fx.sparkle(node.global_position + Vector3(0, 0.8, 0))


var _open_cache: Dictionary = {}


func is_open_cached(node: Node3D) -> bool:
	var main := GameState.world()
	if main == null or NavigationServer3D.map_get_iteration_id(main.get_world_3d().navigation_map) == 0:
		return false
	if not _open_cache.has(node):
		_open_cache[node] = is_open(node.global_position + Vector3(0, 0, 0.6)) or is_open(node.global_position + Vector3(0.6, 0, 0))
	return _open_cache[node]


# ---------------------------------------------------------------- 9.2 lost animals
func lost_animal() -> Node3D:
	return _lost


## Play-test 3: the kinds that can get lost, only those whose pen the farm has.
func lost_kinds() -> Array:
	var out: Array = []
	for kind: String in LOST_KINDS:
		if GameState.is_unlocked(LOST_KINDS[kind][0]):
			out.append(kind)
	return out


## A young animal of a kind the farm keeps wanders near a path (none before
## the first pen is built).
func spawn_lost(at: Variant = null) -> Node3D:
	if _lost != null:
		return _lost
	var kinds := lost_kinds()
	if kinds.is_empty():
		return null
	var pos: Vector3
	if at != null:
		pos = at
	else:
		var pts := _trail_points()
		if pts.is_empty():
			return null
		pos = pts[0]
	_lost_kind = kinds[randi() % kinds.size()]
	_lost = Node3D.new()
	_lost.name = "LostAnimal"
	var model := MeshKit.model("animal_" + _lost_kind)
	model.scale = Vector3.ONE * float(LOST_KINDS[_lost_kind][1])   # a piglet, calf or lamb
	_lost.add_child(model)
	var mark := UiKit.label3d("?", 54)
	mark.position.y = 1.3
	_lost.add_child(mark)
	add_child(_lost)
	_lost.global_position = Vector3(pos.x, 0, pos.z)
	_lost_dir = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	return _lost


func _tick_lost(delta: float, player: Node3D) -> void:
	if _lost == null:
		_lost_in -= delta
		if _lost_in <= 0.0:
			_lost_in = randf_range(LOST_EVERY_S.x, LOST_EVERY_S.y)
			spawn_lost()
		return
	# It potters about and never leaves the path it is on.
	_lost_t -= delta
	if _lost_t <= 0.0:
		_lost_t = randf_range(1.0, 2.5)
		_lost_dir = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var next := _lost.global_position + _lost_dir * 0.6 * delta
	if on_path(next) and is_open(next):
		_lost.global_position = next
		_lost.rotation.y = atan2(_lost_dir.x, _lost_dir.z)
	else:
		_lost_t = 0.0
	var flat := _lost.global_position - player.global_position
	flat.y = 0.0
	if flat.length() <= LOST_REACH_M:
		send_home()


## Walking into the lost animal sends it home: +1 heart and a happy sound.
func send_home() -> void:
	if _lost == null:
		return
	GameState.add_hearts(1)
	GameState.bump("lost_animals")
	AudioManager.play(LOST_SOUNDS.get(_lost_kind, "cluck"), 1.1, -3.0)
	AudioManager.play("happy", 1.2, -6.0)
	Fx.float_text("Home you go! +1 heart", _lost.global_position + Vector3(0, 1.4, 0), Color("e2557a"))
	Fx.sparkle(_lost.global_position + Vector3(0, 0.6, 0))
	var gone := _lost
	_lost = null
	var tw := gone.create_tween()
	tw.tween_property(gone, "scale", Vector3.ONE * 0.01, 0.35)
	tw.tween_callback(gone.queue_free)


# ---------------------------------------------------------------- loop
func _physics_process(delta: float) -> void:
	var player := GameState.player()
	if player == null:
		return
	if not Config.calm_extras:
		_tick_pass(player)
		return
	_tick_pass(player)
	_tick_coins(delta, player)
	_tick_bushes(delta, player)
	_tick_lost(delta, player)
