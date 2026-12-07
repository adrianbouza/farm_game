extends Node
## v5 (Section 4): adaptive difficulty. Reads how the player is coping over the
## last 3 minutes of active play and moves a hidden Busy level from 1 (gentle)
## to 5 (hectic), one step at a time. A higher level brings more and bigger
## customers and orders and pays more; a lower level gives room to breathe.
## Prices of purchases never change with the level.
##
## Autoload name: Adaptive. The level itself is saved per slot
## (GameState.busy_level); everything measured here is forgotten on load.

signal level_changed(level: int)

const MIN_LEVEL := 1
const MAX_LEVEL := 5
const START_LEVEL := 2
const MOODS := ["Quiet", "Steady", "Lively", "Busy", "Packed"]
## Pace setting -> the range the level may move in (4.2).
const PACES := {"relaxed": [1, 3], "normal": [1, 5], "busy": [3, 5]}
const PACE_NAMES := {"relaxed": "Relaxed", "normal": "Normal", "busy": "Busy"}

const WINDOW_S := 180.0             # rolling window of active play
const SAMPLE_S := 1.0
const IDLE_S := 30.0                # no input for this long: away, not bored
const BORED_SCORE := -0.3
const SWAMPED_SCORE := 0.3
const BORED_HOLD_S := 90.0          # bored this long -> one level up
const SWAMPED_HOLD_S := 60.0        # swamped this long -> one level down
const CHANGE_COOLDOWN_S := 120.0
const LEVER_RAMP_S := 30.0          # a one-level change reaches the levers over this time
const RICH_HOLD_S := 60.0

## What each level changes (4.3): values at level 1, 3 and 5; 2 and 4 lie halfway.
const LEVERS := {
	"arrival": [0.7, 1.0, 1.4],          # customer arrival rate
	"tier": [-1.0, 0.0, 1.0],            # customer carrier mix, in Stand Level tiers
	"patience": [45.0, 30.0, 20.0],      # seconds at an empty shelf
	"order_size": [0.7, 1.0, 1.4],
	"order_time": [1.4, 1.0, 0.85],
	"rush_every": [480.0, 300.0, 180.0], # seconds between rush hours
	"needs_limit": [2.0, 3.0, 4.0],      # Farm Director (Section 6)
	"reward": [0.9, 1.0, 1.25],          # on all sales and orders
}

## Tests that count exact money switch the levers to their level 3 values.
var neutral: bool = false
## False stops measuring and moving (the levers still follow the saved level).
var enabled: bool = true

var score: float = 0.0
var signals: Dictionary = {}        # name -> -1 (bored) .. +1 (overwhelmed); missing = no data
var detail: Dictionary = {}         # name -> text for the debug overlay
var frozen: String = ""             # why the level cannot move right now ("" = it can)

var _eff: float = float(START_LEVEL)    # what the levers follow (moves gradually)
var _samples: Array = []                # one Dictionary per second of active play
var _events: Array = []                 # [active time, kind, value]
var _active_t: float = 0.0
var _sample_t: float = 0.0
var _idle_t: float = 0.0
var _bored_t: float = 0.0
var _swamped_t: float = 0.0
var _cooldown: float = 0.0
var _rich_t: float = 0.0
var _needs: int = -1
var _needs_limit: int = 0
var _last_player_pos: Vector3 = Vector3.ZERO
var _log_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE       # menus do not count
	EventBus.customer_left.connect(func(happy: bool) -> void: _event("customer", 1.0 if happy else 0.0))
	ProfileManager.settings_changed.connect(clamp_to_pace)
	reset()


# ---------------------------------------------------------------- level
func level() -> int:
	return clampi(GameState.busy_level, MIN_LEVEL, MAX_LEVEL)


func mood() -> String:
	return MOODS[level() - 1]


func pace() -> String:
	var p := String(ProfileManager.settings.get("pace", "normal"))
	return p if PACES.has(p) else "normal"


func level_range() -> Array:
	return PACES[pace()]


## Forgets everything measured (new game, load). The level is kept.
func reset() -> void:
	_samples.clear()
	_events.clear()
	signals.clear()
	detail.clear()
	score = 0.0
	_active_t = 0.0
	_sample_t = 0.0
	_idle_t = 0.0
	_bored_t = 0.0
	_swamped_t = 0.0
	_cooldown = 0.0
	_rich_t = 0.0
	_needs = -1
	clamp_to_pace()
	_eff = float(level())


## The Pace setting changed, or a slot was loaded: bring the level into range.
func clamp_to_pace() -> void:
	var r := level_range()
	var want := clampi(level(), int(r[0]), int(r[1]))
	if want != GameState.busy_level:
		set_level(want)


func set_level(v: int) -> void:
	v = clampi(v, MIN_LEVEL, MAX_LEVEL)
	if v == GameState.busy_level:
		return
	GameState.busy_level = v
	_cooldown = CHANGE_COOLDOWN_S
	_bored_t = 0.0
	_swamped_t = 0.0
	level_changed.emit(v)


## Sets the level and the levers at once (debug tools and tests).
func force_level(v: int) -> void:
	set_level(v)
	_eff = float(level())
	_cooldown = 0.0


# ---------------------------------------------------------------- levers
static func lever_at(lever_name: String, lvl: float) -> float:
	var row: Array = LEVERS[lever_name]
	var x := clampf(lvl, 1.0, 5.0)
	if x <= 3.0:
		return lerpf(float(row[0]), float(row[1]), (x - 1.0) / 2.0)
	return lerpf(float(row[1]), float(row[2]), (x - 3.0) / 2.0)


## Current value of a lever; follows the level gradually (4.3).
func lever(lever_name: String) -> float:
	return lever_at(lever_name, 3.0 if neutral else _eff)


## Stand Level tiers added to the customer carrier mix: -1, 0 or +1.
func tier_offset() -> int:
	return int(round(lever("tier")))


func needs_limit() -> int:
	if neutral:
		return 3
	return [2, 2, 3, 3, 4][clampi(int(round(_eff)), 1, 5) - 1]


func effective_level() -> float:
	return _eff


# ---------------------------------------------------------------- reports from the game
## A vehicle order ended. `time_left` is the share of its time limit that was left.
func note_order(completed: bool, time_left: float, loaded_any: bool) -> void:
	if completed:
		_event("order", -1.0 if time_left > 0.5 else 0.0)
	elif not loaded_any:
		_event("order", 1.0)
	else:
		_event("order", 0.5)


## The Farm Director reports how many needs are shown (Section 6).
func report_needs(count: int, limit: int) -> void:
	_needs = count
	_needs_limit = limit


func _event(kind: String, value: float) -> void:
	_events.append([_active_t, kind, value])


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadMotion or event is InputEventJoypadButton:
		_idle_t = 0.0


# ---------------------------------------------------------------- measuring
func _process(delta: float) -> void:
	var target := float(level())
	if not is_equal_approx(_eff, target):
		_eff = move_toward(_eff, target, delta / LEVER_RAMP_S)
	var main := GameState.world()
	var player := GameState.player()
	if not enabled or main == null or player == null:
		return
	# Away is not bored: with no input (and nobody walking) nothing is measured.
	var moved := player.global_position.distance_to(_last_player_pos) > 0.02
	_last_player_pos = player.global_position
	if moved:
		_idle_t = 0.0
	_idle_t += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	frozen = _freeze_reason()
	if _idle_t > IDLE_S or get_tree().get_first_node_in_group("info_card_open") != null:
		frozen = "away" if _idle_t > IDLE_S else "reading a card"
		return
	_active_t += delta
	_sample_t += delta
	if _sample_t >= SAMPLE_S:
		_sample_t -= SAMPLE_S
		_take_sample(player, moved)
		_score()
	if frozen != "":
		return
	if score < BORED_SCORE:
		_bored_t += delta
		_swamped_t = 0.0
	elif score > SWAMPED_SCORE:
		_swamped_t += delta
		_bored_t = 0.0
	else:
		_bored_t = 0.0
		_swamped_t = 0.0
	var r := level_range()
	if _bored_t >= BORED_HOLD_S and level() < int(r[1]):
		set_level(level() + 1)
	elif _swamped_t >= SWAMPED_HOLD_S and level() > int(r[0]):
		set_level(level() - 1)


func _freeze_reason() -> String:
	if _cooldown > 0.0:
		return "changed %d s ago" % int(CHANGE_COOLDOWN_S - _cooldown)
	if GameState.rush_left > 0.0:
		return "rush hour"
	if _delivering_order():
		return "delivering an order"
	return ""


## True while the farmer carries something a waiting vehicle asked for.
func _delivering_order() -> bool:
	var player := GameState.player()
	if player == null or not ("stack" in player) or player.stack.total() == 0:
		return false
	for b in get_tree().get_nodes_in_group("vehicle_bays"):
		if not b.has_method("is_loading") or not b.is_loading():
			continue
		for id: StringName in b.needed_items():
			if player.stack.count(id) > 0:
				return true
	return false


func _take_sample(player: Node3D, moved: bool) -> void:
	var shelves := 0
	var full := 0
	var empty := 0
	var stocked := 0
	for s in get_tree().get_nodes_in_group("shelves"):
		if not (s as Node3D).is_visible_in_tree():
			continue
		shelves += 1
		var cap: int = maxi(1, s.get_capacity())
		if s.total() >= cap:
			full += 1
		if s.total() == 0:
			empty += 1
		if float(s.total()) / cap >= 0.8:
			stocked += 1
	var stack_full: bool = ("stack" in player) and player.stack.total() >= player.stack.get_capacity() and player.stack.get_capacity() > 0
	var rich := GameState.money > 0 and GameState.money >= _cheapest_price()
	if rich and not moved:
		_rich_t += SAMPLE_S
	elif not rich:
		_rich_t = 0.0
	_samples.append({
		"full": float(full) / shelves if shelves > 0 else 0.0,
		"empty": float(empty) / shelves if shelves > 0 else 0.0,
		"waiting": 1.0 if (not moved and shelves > 0 and stocked == shelves) else 0.0,
		"hauling": 1.0 if (moved and stack_full) else 0.0,
		"needs": _needs, "limit": _needs_limit,
	})
	while _samples.size() > int(WINDOW_S / SAMPLE_S):
		_samples.pop_front()
	while not _events.is_empty() and float(_events[0][0]) < _active_t - WINDOW_S:
		_events.pop_front()


## Cheapest thing the player could buy now (pads on the map and field tiles).
func _cheapest_price() -> int:
	var best := 0
	for u in GameState.unlock_order:
		if GameState.is_unlocked(u.id) or u.money_cost <= 0 or not GameState.prerequisites_met(u):
			continue
		var left: int = u.money_cost - int(GameState.partial_payments.get(String(u.id), 0))
		if left > 0 and (best == 0 or left < best):
			best = left
	for f in get_tree().get_nodes_in_group("fields"):
		if (f as Node3D).is_visible_in_tree() and not f.is_full():
			var left: int = f.tile_money_left()
			if left > 0 and (best == 0 or left < best):
				best = left
	return best if best > 0 else 1 << 60


static func _ramp(x: float, from: float, to: float) -> float:
	return clampf((x - from) / maxf(to - from, 0.0001), 0.0, 1.0)


func _score() -> void:
	signals.clear()
	detail.clear()
	var n := _samples.size()
	if n < 20:
		score = 0.0
		return
	var full := 0.0
	var empty := 0.0
	var waiting := 0.0
	var hauling := 0.0
	var needs_n := 0
	var needs_zero := 0
	var needs_max := 0
	var needs_rising := false
	for smp: Dictionary in _samples:
		full += float(smp["full"])
		empty += float(smp["empty"])
		waiting += float(smp["waiting"])
		hauling += float(smp["hauling"])
		if int(smp["needs"]) >= 0:
			needs_n += 1
			if int(smp["needs"]) == 0:
				needs_zero += 1
			if int(smp["limit"]) > 0 and int(smp["needs"]) >= int(smp["limit"]):
				needs_max += 1
	full /= n
	empty /= n
	waiting /= n
	hauling /= n
	if needs_n >= 20:
		needs_rising = int(_samples[n - 1]["needs"]) > int(_samples[maxi(0, n - 30)]["needs"])
	# Shelf fill: full more than 40% of the time = bored, empty more than 50% = overwhelmed.
	signals["shelves"] = _ramp(empty, 0.3, 0.5) - _ramp(full, 0.25, 0.4)
	detail["shelves"] = "full %d%%, empty %d%%" % [int(full * 100.0), int(empty * 100.0)]
	# Visible needs (Section 6).
	if needs_n >= 20:
		var zero := float(needs_zero) / needs_n
		var at_limit := float(needs_max) / needs_n
		signals["needs"] = _ramp(at_limit, 0.4, 0.6) - _ramp(zero, 0.35, 0.5)
		detail["needs"] = "none %d%%, at the limit %d%%" % [int(zero * 100.0), int(at_limit * 100.0)]
	# Customers and orders.
	var customers := 0
	var unhappy := 0
	var orders := 0
	var order_sum := 0.0
	for e: Array in _events:
		if String(e[1]) == "customer":
			customers += 1
			if float(e[2]) < 0.5:
				unhappy += 1
		elif String(e[1]) == "order":
			orders += 1
			order_sum += float(e[2])
	if customers >= 4:
		var share := float(unhappy) / customers
		signals["customers"] = _ramp(share, 0.1, 0.2) if unhappy > 0 else -1.0
		detail["customers"] = "%d of %d left with nothing" % [unhappy, customers]
	if orders > 0:
		signals["orders"] = clampf(order_sum / orders, -1.0, 1.0)
		detail["orders"] = "%d ended" % orders
	# Movement: waiting by full shelves = bored; always hauling while needs rise = overwhelmed.
	var move := -_ramp(waiting, 0.15, 0.35)
	if hauling > 0.6 and (needs_rising or empty > 0.5):
		move = _ramp(hauling, 0.6, 0.8)
	signals["movement"] = move
	detail["movement"] = "waiting %d%%, hauling %d%%" % [int(waiting * 100.0), int(hauling * 100.0)]
	# Unspent money (never counts as overwhelmed: spending choices are free).
	signals["money"] = -1.0 if _rich_t >= RICH_HOLD_S else 0.0
	detail["money"] = "could buy for %d s" % int(_rich_t)
	var sum := 0.0
	for key: String in signals:
		sum += float(signals[key])
	score = clampf(sum / maxf(1.0, signals.size()) * 2.0, -1.0, 1.0)


func _physics_process(delta: float) -> void:
	# The pacing test logs the score, level and signals once a minute.
	if not Config.adaptive_log:
		return
	_log_t += delta
	if _log_t >= 60.0:
		_log_t = 0.0
		print("    [busy] ", debug_text().replace("\n", " | "))


## Score, level and every signal (debug overlay and pacing log).
func debug_text() -> String:
	var lines: Array[String] = ["Busy level %d (%s), levers at %.2f, pace %s" % [level(), mood(), _eff, PACE_NAMES[pace()]],
		"score %+.2f  bored %d s  swamped %d s%s" % [score, int(_bored_t), int(_swamped_t), ("  [held: %s]" % frozen) if frozen != "" else ""]]
	for key: String in signals:
		lines.append("%s %+.2f (%s)" % [key, float(signals[key]), String(detail.get(key, ""))])
	return "\n".join(lines)
