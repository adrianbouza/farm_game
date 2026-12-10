class_name ChainTracker
extends Node
## v5 (Section 7): knows which production chains are mature (every step
## covered by a helper or an upgrade). A mature chain gets a gold
## flag and a short celebration, never raises a need (FarmDirector asks
## here), and the badges of its area fade so settled parts of the farm stop
## asking for attention.

const FADE_OPACITY := 0.4           # badges of a settled area
const FADE_HIDE_M := 12.0           # and hidden beyond this distance from the farmer
const FADE_SHOW_M := 10.0           # (play-test 12) shown again only within this one, so
									# walking about 12 m away does not make them blink
const FLAG_GOLD := Color("f2c14e")

var chains: Array[ChainData] = []
var _mature: Dictionary = {}        # chain id -> true
var _by_node: Dictionary = {}       # Node -> Array[ChainData]
var _flags: Dictionary = {}         # chain id -> Node3D
var _badges: Dictionary = {}        # Node -> Array of GeometryInstance3D
var _slow: float = 0.0
var _started: bool = false


static func instance() -> ChainTracker:
	var main := GameState.world()
	return main.get_node_or_null("ChainTracker") as ChainTracker if main != null else null


func _ready() -> void:
	add_to_group("chain_tracker")
	if GameState.world_data != null:
		chains = GameState.world_data.chains
	EventBus.unlocked.connect(func(_id: StringName) -> void: _recheck.call_deferred(true))
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _recheck.call_deferred(true))
	_start.call_deferred()


func _start() -> void:
	var main := get_parent()
	for c in chains:
		for path in c.nodes:
			var n := main.get_node_or_null(path)
			if n == null:
				continue
			if not _by_node.has(n):
				_by_node[n] = []
			(_by_node[n] as Array).append(c)
	_started = true
	_recheck(false)


# ---------------------------------------------------------------- queries
func exists(c: ChainData) -> bool:
	return c.requires == &"" or GameState.is_unlocked(c.requires)


func step_covered(c: ChainData, step: int) -> bool:
	for cover in c.covers(step):
		if cover.begins_with("upgrade:"):
			if GameState.get_upgrade_level(StringName(cover.trim_prefix("upgrade:"))) > 0:
				return true
		elif GameState.is_unlocked(StringName(cover)):
			return true
	return false


func covered_steps(c: ChainData) -> int:
	var n := 0
	for i in c.step_count():
		if step_covered(c, i):
			n += 1
	return n


func is_mature(c: ChainData) -> bool:
	return exists(c) and c.step_count() > 0 and covered_steps(c) == c.step_count()


func mature_count() -> int:
	var n := 0
	for c in chains:
		if is_mature(c):
			n += 1
	return n


func chains_of(node: Node) -> Array:
	return _by_node.get(node, [])


## True when the node belongs to chains that are all mature (7.1: it cannot raise a need).
func is_settled(node: Node) -> bool:
	var list: Array = _by_node.get(node, [])
	var any := false
	for c: ChainData in list:
		if not exists(c):
			continue
		any = true
		if not is_mature(c):
			return false
	return any


func chain(id: StringName) -> ChainData:
	for c in chains:
		if c.id == id:
			return c
	return null


func place_of(c: ChainData) -> Vector3:
	var n := get_parent().get_node_or_null(c.place) as Node3D
	return n.global_position if n != null else Vector3.ZERO


## Items per minute of the chain's last product, measured.
func output_per_minute(c: ChainData) -> float:
	if c.items.is_empty():
		return 0.0
	return GameState.production_rate(c.items[c.items.size() - 1]) * 60.0


# ---------------------------------------------------------------- maturity
func _recheck(celebrate: bool) -> void:
	if not _started:
		return
	var done: Dictionary = GameState.flags.get("chains_done", {}) if typeof(GameState.flags.get("chains_done")) == TYPE_DICTIONARY else {}
	for c in chains:
		var now := is_mature(c)
		if now and not _mature.has(c.id):
			_mature[c.id] = true
			_plant_flag(c)
			if celebrate and not done.has(String(c.id)):
				_celebrate(c)
			done[String(c.id)] = true
		elif not now and _mature.has(c.id):
			_mature.erase(c.id)
	GameState.flags["chains_done"] = done
	_slow = 1.0


func _celebrate(c: ChainData) -> void:
	var at := place_of(c)
	EventBus.banner.emit("Chain complete! %s runs by itself" % c.display_name)
	EventBus.level_up.emit(at, "Chain complete!")
	Fx.confetti(at + Vector3(0, 1.5, 0))
	AudioManager.play("fanfare", 1.0, -6.0)
	GameState.bump("chains_matured")


func _plant_flag(c: ChainData) -> void:
	if _flags.has(c.id):
		return
	var K := MeshKit
	var flag := K.instance([
		K.box(Vector3(0.07, 2.2, 0.07), Vector3(0, 1.1, 0), Models.WOOD_D),
		K.box(Vector3(0.6, 0.38, 0.04), Vector3(0.33, 1.95, 0), FLAG_GOLD),
		K.box(Vector3(0.22, 0.2, 0.04), Vector3(0.72, 1.95, 0), FLAG_GOLD, Vector3(0, 0, 45))])
	flag.name = "GoldFlag_" + String(c.id)
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flag)
	var n := get_parent().get_node_or_null(c.place) as Node3D
	var at := place_of(c) + Vector3(1.9, 0, -1.9)
	if n is Field:
		at = place_of(c) + Vector3(-Field.SIZE * 0.5 - 0.35, 0, -Field.SIZE * 0.5 - 0.35)
	flag.global_position = at
	if is_inside_tree() and Engine.get_process_frames() > 30:
		flag.scale = Vector3(1, 0.05, 1)
		flag.create_tween().tween_property(flag, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flags[c.id] = flag


func has_flag(id: StringName) -> bool:
	return _flags.has(id)


# ---------------------------------------------------------------- fading (7.2)
func _process(delta: float) -> void:
	_slow += delta
	if _slow < 0.4 or not _started:
		return
	_slow = 0.0
	var player := GameState.player()
	for n: Variant in _by_node.keys():
		if not is_instance_valid(n):
			_by_node.erase(n)
			_badges.erase(n)
			continue
		var node := n as Node3D
		if node == null or not node.is_visible_in_tree():
			continue
		var settled := is_settled(node)
		var opacity := 1.0
		if settled:
			opacity = FADE_OPACITY
			if player != null:
				var far := player.global_position.distance_to(node.global_position)
				var hidden := float(node.get_meta("badge_opacity", 1.0)) == 0.0
				if far > FADE_HIDE_M or (hidden and far > FADE_SHOW_M):
					opacity = 0.0
		if is_equal_approx(float(node.get_meta("badge_opacity", 1.0)), opacity):
			continue
		node.set_meta("badge_opacity", opacity)
		for part: Variant in _badge_parts(node):
			# A badge may have been rebuilt (and its old parts freed) since it was listed.
			if is_instance_valid(part):
				(part as GeometryInstance3D).transparency = 1.0 - opacity


## Opacity the tracker last gave a node's badges (1 = normal).
func badge_opacity(node: Node) -> float:
	return float(node.get_meta("badge_opacity", 1.0))


func _badge_parts(node: Node) -> Array:
	# The list is kept until one of its parts is freed (a badge that was rebuilt).
	if _badges.has(node) and (_badges[node] as Array).all(func(p: Variant) -> bool: return is_instance_valid(p)):
		return _badges[node]
	var out: Array = []
	for b in node.find_children("*", "Node3D", true, false):
		if b is Badge:
			for part in (b as Node).get_children():
				if part is GeometryInstance3D:
					out.append(part)
	_badges[node] = out
	return out
