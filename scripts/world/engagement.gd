class_name Engagement
extends Node
## v4 "reasons to keep playing" (Section 7.1) that live in the world: the
## harvest combo, rush hour and the lucky parcel. Each one reads its numbers
## from Config.engagement and can be switched off there. Nothing here ever
## takes anything away: a missed combo or an ignored parcel costs nothing.

const PARCEL_SCENE_ID := "lucky_parcel"

var combo: int = 0
var rush_in: float = 0.0
var parcel_in: float = 0.0
var parcel: Node3D
var parcels_opened: int = 0
var rushes: int = 0
## Level-ups celebrated this session.
var farm_levels: int = 0
var _level_poll: float = 0.0

var _combo_left: float = 0.0
var _parcel_bob: float = 0.0
var _strip: PanelContainer
var _strip_label: Label


## Play-test 17: the farm went up a level (FarmLevel): a banner with its new
## name, and the level-up moment where the farmer stands. It pays nothing.
func _check_level() -> void:
	var up := FarmLevel.take_level_up()
	if up <= 0 or not Config.calm_extras:
		return
	farm_levels += 1
	EventBus.banner.emit(tr("Farm level %d: %s") % [up, FarmLevel.title(up)])
	var p := GameState.player()
	if p != null:
		EventBus.level_up.emit(p.global_position, FarmLevel.title(up))


func _ready() -> void:
	add_to_group("engagement")
	var cfg := Config.engagement
	rush_in = _next_rush()
	parcel_in = randf_range(cfg.parcel_every_min_s, cfg.parcel_every_max_s)


static func instance() -> Engagement:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("engagement") as Engagement if tree != null else null


# ---------------------------------------------------------------- harvest combo
## Called by the player for every tile harvested by hand.
func harvested(item_id: StringName, at: Vector3) -> void:
	var cfg := Config.engagement
	if not cfg.combo_enabled:
		return
	combo += 1
	_combo_left = cfg.combo_window_s
	EventBus.combo_changed.emit(combo)
	var idx := cfg.combo_steps.find(combo)
	if idx == -1:
		return
	var coins := GameState.price_of(item_id) * cfg.combo_coin_mult[mini(idx, cfg.combo_coin_mult.size() - 1)]
	# Play-test 3: coins only, no speed boost (the user asked for no "walk faster" bar).
	GameState.add_money(coins)
	Fx.float_text("Combo x%d! +%s" % [combo, GameState.format_money(coins)], at + Vector3(0, 1.6, 0), Color("b8860b"))
	Fx.sparkle(at + Vector3(0, 0.8, 0))
	# The pitch climbs with each step.
	AudioManager.play("kaching", 1.0 + 0.2 * (idx + 1), -6.0)
	AudioManager.haptic(30)
	if idx == cfg.combo_steps.size() - 1:
		# The top step ends the run; the next harvest starts a new one.
		combo = 0
		_combo_left = 0.0
		EventBus.combo_changed.emit(0)


## Seconds left before the combo lapses (0 = no combo).
func combo_left() -> float:
	return _combo_left


# ---------------------------------------------------------------- rush hour
## v5 (4.3): the Busy level sets how often rush hours come (every 8, 5 or 3 minutes).
func _next_rush() -> float:
	var cfg := Config.engagement
	var base := (cfg.rush_every_min_s + cfg.rush_every_max_s) * 0.5
	return randf_range(cfg.rush_every_min_s, cfg.rush_every_max_s) * Adaptive.lever("rush_every") / maxf(base, 1.0)


func rush_active() -> bool:
	return GameState.rush_left > 0.0


func start_rush() -> void:
	var cfg := Config.engagement
	GameState.rush_left = cfg.rush_length_s
	rushes += 1
	EventBus.rush_changed.emit(true)
	EventBus.banner.emit("Rush hour! Customers pay +%d%%" % int(round(cfg.rush_pay_bonus * 100.0)))
	AudioManager.play("fanfare", 1.2, -6.0)


func _tick_rush(delta: float) -> void:
	var cfg := Config.engagement
	if GameState.rush_left > 0.0:
		GameState.rush_left = maxf(0.0, GameState.rush_left - delta)
		if GameState.rush_left <= 0.0:
			rush_in = _next_rush()
			EventBus.rush_changed.emit(false)
		return
	if not cfg.rush_enabled:
		return
	rush_in -= delta
	if rush_in <= 0.0:
		# Only once the stand sells something; otherwise try again shortly.
		if not GameState.sold_total.is_empty():
			start_rush()
		else:
			rush_in = 30.0


# ---------------------------------------------------------------- lucky parcel
func _tick_parcel(delta: float) -> void:
	var cfg := Config.engagement
	if parcel != null:
		_parcel_bob += delta
		parcel.get_child(0).position.y = 0.12 + 0.1 * sin(_parcel_bob * 3.0)
		parcel.rotation.y += delta * 0.8
		var p := GameState.player()
		if p != null and p.global_position.distance_to(parcel.global_position) < 1.3:
			open_parcel()
		return
	if not cfg.parcel_enabled:
		return
	parcel_in -= delta
	if parcel_in <= 0.0:
		drop_parcel()


## Puts a parcel on walkable ground near the stand. It waits there as long as
## it takes: there is no countdown on it.
func drop_parcel(at: Variant = null) -> Node3D:
	if parcel != null:
		return parcel
	var world := get_parent() as Node3D
	var pos: Vector3
	if at != null:
		pos = at
	else:
		var stand := get_tree().get_first_node_in_group("farm_stand") as Node3D
		var centre := stand.global_position if stand != null else Vector3.ZERO
		var map := world.get_world_3d().navigation_map
		pos = centre
		for attempt in 12:
			var a := randf() * TAU
			var guess := centre + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 9.0)
			var snapped := NavigationServer3D.map_get_closest_point(map, guess)
			# v5 (9.2): the parcel prefers to land on a path.
			var travel := Travel.instance()
			if attempt < 9 and travel != null and not travel.on_path(guess):
				continue
			if snapped.distance_to(guess) < 0.6:
				pos = snapped
				break
	pos.y = 0.0
	parcel = Node3D.new()
	parcel.name = "LuckyParcel"
	parcel.add_child(MeshKit.model(PARCEL_SCENE_ID))
	var glow := UiKit.sprite3d(UiKit.glow_texture(), 1.6, 1)
	glow.position.y = 0.5
	glow.modulate = Color(1, 0.9, 0.4, 0.7)
	parcel.add_child(glow)
	world.add_child(parcel)
	parcel.global_position = pos
	Fx.sparkle(pos + Vector3(0, 0.6, 0))
	return parcel


## Opens the parcel. `prize`: "cash", "items" or "boost" ("" = random).
func open_parcel(prize: String = "") -> String:
	if parcel == null:
		return ""
	var cfg := Config.engagement
	var pos := parcel.global_position
	parcel.queue_free()
	parcel = null
	parcel_in = randf_range(cfg.parcel_every_min_s, cfg.parcel_every_max_s)
	parcels_opened += 1
	if prize == "":
		prize = ["cash", "items", "boost"][randi() % 3]
	var stand := get_tree().get_first_node_in_group("farm_stand") as FarmStand
	if prize == "items" and (stand == null or stand.active_shelves().is_empty()):
		prize = "cash"
	var text := ""
	match prize:
		"cash":
			var amount := maxi(parcel_cash(), 1)
			GameState.add_money(amount)
			text = "Lucky parcel: +%s" % GameState.format_money(amount)
		"items":
			# Free stock, straight onto the emptiest shelf (any that will not fit is paid out).
			var shelves := stand.active_shelves()
			shelves.sort_custom(func(a: Shelf, b: Shelf) -> bool: return a.total() < b.total())
			var shelf: Shelf = shelves[0]
			var placed := 0
			for i in cfg.parcel_items:
				if shelf.has_space_for(shelf.item.id):
					shelf.push(shelf.item.id, pos + Vector3(0, 0.6, 0))
					placed += 1
			var spare := cfg.parcel_items - placed
			if spare > 0:
				GameState.add_money(spare * GameState.price_of(shelf.item.id))
			# (the product's name as it is written: a lower-case one has no translation)
			text = "Lucky parcel: %d free %s" % [cfg.parcel_items, shelf.item.display_name]
		_:
			if randi() % 2 == 0:
				GameState.set_boost("speed", 2.0, cfg.parcel_boost_time_s)
				text = "Lucky parcel: double speed for %d s" % int(cfg.parcel_boost_time_s)
			else:
				GameState.set_boost("price", 2.0, cfg.parcel_boost_time_s)
				text = "Lucky parcel: double prices for %d s" % int(cfg.parcel_boost_time_s)
	EventBus.banner.emit(text)
	Fx.confetti(pos + Vector3(0, 0.8, 0))
	AudioManager.play("fanfare", 1.4, -5.0)
	AudioManager.haptic(40)
	return prize


## The cash prize: parcel_cash_seconds of the current income (with a floor, so
## an early parcel is still worth opening).
func parcel_cash() -> int:
	var cfg := Config.engagement
	var floor_value := 10 + GameState.unlocked.size() * 4
	return maxi(int(round(GameState.recent_income_per_second() * cfg.parcel_cash_seconds)), floor_value)


# ---------------------------------------------------------------- HUD strip
## What is running right now, for the banner at the top of the screen:
## "Rush hour 0:32 (+50%)", "Combo x12", "Double speed 30 s".
func status_text() -> String:
	var parts: Array = []
	if GameState.rush_left > 0.0:
		# (play-test 21: the clock is put in as one piece: "%02d" is no placeholder the translations know)
		parts.append("Rush hour %s  +%d%%" % ["%d:%02d" % [int(GameState.rush_left) / 60, int(GameState.rush_left) % 60], int(round(Config.engagement.rush_pay_bonus * 100.0))])
	if GameState.boost_left("speed") > 0.0:
		parts.append("Double speed %d s" % int(ceil(GameState.boost_left("speed"))))
	if GameState.boost_left("price") > 0.0:
		parts.append("Double prices %d s" % int(ceil(GameState.boost_left("price"))))
	if combo >= 3:
		parts.append("Combo x%d" % combo)
	return "   ".join(parts)


func _tick_strip() -> void:
	var text := status_text()
	if _strip == null:
		if text == "":
			return
		var hud := get_tree().get_first_node_in_group("hud")
		if hud == null or not hud.has_method("banner_box"):
			return
		_strip = UiKit.panel("TagPanel")
		_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_strip_label = UiKit.label("", 22)
		_strip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strip.add_child(_strip_label)
		(hud.call("banner_box") as Control).add_child(_strip)
	_strip.visible = text != ""
	if text != _strip_label.text:
		_strip_label.text = text


func _process(delta: float) -> void:
	_tick_strip()
	if _combo_left > 0.0:
		_combo_left -= delta
		if _combo_left <= 0.0 and combo != 0:
			combo = 0
			EventBus.combo_changed.emit(0)
	_tick_rush(delta)
	_tick_parcel(delta)
	_level_poll += delta
	if _level_poll >= 1.0:
		_level_poll = 0.0
		_check_level()
