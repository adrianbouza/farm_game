extends Node
## v5 (8.5): achievements and the completion percentage.
##
## Nothing here depends on luck, on the Busy level or on the calendar: every
## achievement can be earned at any time, and 100% means everything in Green
## Valley is built, grown, automated and earned.

signal earned(a: AchievementData)
signal milestone(percent: int)

## Parts of the completion percentage: key, name, weight.
const PARTS := [
	["areas", "Areas and buildings", 20],
	["restorations", "Restorations", 20],
	["achievements", "Achievements", 20],
	["fields", "Fields", 10],
	["stages", "Farm Stand and Farmhouse", 10],
	["chains", "Mature chains", 10],
	["upgrades", "Upgrades", 10],
]
const MILESTONES := [25, 50, 75, 100]
## A milestone gives this many seconds of current income.
const MILESTONE_GIFT_S := 120.0
const CASH_REWARD_S := 60.0
const CASH_REWARD_MIN := 20
const CHECK_S := 0.5
## Unlock kinds that are not "areas and buildings".
const NOT_AREAS := [&"worker", &"stage", &"preplaced"]

var list: Array[AchievementData] = []
var by_id: Dictionary = {}
var _t: float = 0.0
var _last_percent: int = -1


func _ready() -> void:
	if GameState.world_data != null:
		load_from(GameState.world_data)
	EventBus.tile_bought.connect(func(_f: Node, _n: int) -> void: GameState.bump("tiles_bought"))
	EventBus.combo_changed.connect(func(n: int) -> void:
		if n > int(GameState.counters.get("combo_best", 0)):
			GameState.counters["combo_best"] = n)


## Called when the world's data is loaded.
func load_from(w: WorldData) -> void:
	list.assign(w.achievements)
	by_id.clear()
	for a in list:
		by_id[a.id] = a
	_last_percent = -1


func is_earned(id: StringName) -> bool:
	return GameState.flags.has("ach_" + String(id))


## Unix time it was earned (0 when not).
func earned_at(id: StringName) -> int:
	return int(GameState.flags.get("ach_" + String(id), 0))


func earned_count() -> int:
	var n := 0
	for a in list:
		if is_earned(a.id):
			n += 1
	return n


func groups() -> Array:
	var out: Array = []
	for a in list:
		if not out.has(a.group):
			out.append(a.group)
	return out


## [now, target] of an achievement. `now` never passes `target`.
func progress(a: AchievementData) -> Array:
	var now := 0
	var target := maxi(1, a.target)
	match a.kind:
		&"unlock":
			now = 1 if GameState.is_unlocked(a.param) else 0
		&"produced":
			now = int(GameState.produced_total.get(String(a.param), 0))
		&"sold_any":
			for id in GameState.sold_total:
				now += int(GameState.sold_total[id])
		&"counter":
			now = int(GameState.counters.get(String(a.param), 0))
		&"helpers":
			for u in GameState.unlock_order:
				if u.kind == &"worker" and GameState.is_unlocked(u.id):
					now += 1
		&"crops":
			now = 1
			for c in GameState.crops:
				if GameState.is_unlocked(StringName(String(c) + "_field_1")):
					now += 1
			target = GameState.crops.size()
		&"fields_full":
			var f := fields_done()
			now = int(f[0])
			if a.target <= 0:
				target = maxi(1, int(f[1]))
		&"star_any":
			for id: StringName in GameState.items:
				if GameState.star_level(id) >= int(String(a.param)):
					now = 1
		&"star_all":
			target = 0
			for id: StringName in GameState.items:
				if (GameState.items[id] as ItemData).sellable:
					target += 1
					if GameState.star_level(id) >= 3:
						now += 1
			target = maxi(1, target)
		&"pens_full":
			target = 0
			for id: StringName in GameState.animals:
				var d: AnimalData = GameState.animals[id]
				target += d.max_count
				if GameState.is_unlocked(StringName(String(id) + "_pen")):
					now += d.start_count
					for i in range(1, d.max_count - d.start_count + 1):
						if GameState.is_unlocked(StringName("%s_extra_%d" % [id, i])):
							now += 1
			target = maxi(1, target)
		&"restorations":
			for r in GameState.restoration_order:
				if GameState.restoration_done(r.id):
					now += 1
		&"chains":
			var c := chains_done()
			now = int(c[0])
			if a.target <= 0:
				target = maxi(1, int(c[1]))
		&"orders":
			for key in GameState.counters:
				if String(key).begins_with("orders_"):
					now += int(GameState.counters[key])
		&"busy_top":
			now = 1 if int(GameState.counters.get("busy_top", 0)) > 0 else 0
	return [mini(now, target), target]


func is_met(a: AchievementData) -> bool:
	var p := progress(a)
	return int(p[0]) >= int(p[1])


func _process(delta: float) -> void:
	if GameState.world() == null or list.is_empty():
		return
	_t += delta
	if _t < CHECK_S or not Config.calm_extras:
		return
	_t = 0.0
	check()


## Earns whatever is met and pays the completion milestones.
func check() -> void:
	# 8.5: the Busy Day achievement is the top level of the player's own pace,
	# so a relaxed player can reach 100% too.
	var busy := get_node_or_null("/root/Adaptive")
	if busy != null and not bool(busy.get("neutral")) and int(busy.call("level")) >= int((busy.call("level_range") as Array)[1]):
		GameState.counters["busy_top"] = 1
	for a in list:
		if not is_earned(a.id) and is_met(a):
			_earn(a)
	var pct := percent()
	if _last_percent == -1:
		_last_percent = pct
		# A save from before v5 may already be past a milestone: pay it once.
	for m: int in MILESTONES:
		if pct >= m and not GameState.flags.has("completion_%d" % m):
			GameState.flags["completion_%d" % m] = true
			_reach(m)
	_last_percent = pct


func _earn(a: AchievementData) -> void:
	GameState.flags["ach_" + String(a.id)] = int(Time.get_unix_time_from_system())
	var text := reward_text(a)
	match a.reward_kind:
		&"cash":
			GameState.add_money(cash_reward())
			text = GameState.format_money(cash_reward())
		&"hearts":
			GameState.add_hearts(a.reward_amount)
		&"cosmetic":
			GameState.flags["cosmetic_" + String(a.reward_id)] = true
			EventBus.appearance_changed.emit()
	earned.emit(a)
	EventBus.achievement_earned.emit(a.id, text)
	AudioManager.play("fanfare", 1.3, -8.0)
	_report(a)
	SaveManager.save_game()


## Cash rewards are 60 s of what the farm earns now.
func cash_reward() -> int:
	return maxi(CASH_REWARD_MIN, int(round(GameState.recent_income_per_second() * CASH_REWARD_S)))


func reward_text(a: AchievementData) -> String:
	match a.reward_kind:
		&"cash":
			return "Cash"
		&"hearts":
			return "1 heart" if a.reward_amount == 1 else "%d hearts" % a.reward_amount
	return a.reward_text


func has_cosmetic(id: StringName) -> bool:
	return GameState.flags.has("cosmetic_" + String(id))


## Game Center / Google Play Games, when a plugin for them is in the export
## and the player is signed in. The game is the same without them.
func _report(a: AchievementData) -> void:
	for singleton: String in ["GameCenter", "GodotPlayGameServices"]:
		if Engine.has_singleton(singleton):
			var s: Object = Engine.get_singleton(singleton)
			if s.has_method("award_achievement"):
				s.call("award_achievement", {"name": String(a.id), "progress": 100.0, "show_completion_banner": false})
			elif s.has_method("unlockAchievement"):
				s.call("unlockAchievement", String(a.id))


# ---------------------------------------------------------------- completion
## [done, total] of every field's tiles being bought.
func fields_done() -> Array:
	var done := 0
	var total := 0
	for c: StringName in GameState.crops:
		var crop: CropData = GameState.crops[c]
		total += 1
		var st: Dictionary = GameState.fields.get(_field_name(c), {})
		var owned := int(st.get("count", (st.get("tiles", []) as Array).size() + crop.start_tiles if st.has("tiles") else crop.start_tiles))
		for f in get_tree().get_nodes_in_group("fields"):
			var field := f as Field
			if field != null and field.item_id() == c:
				owned = field.tiles_owned()
		var has := c == &"carrot" or GameState.is_unlocked(StringName(String(c) + "_field_1"))
		if has and owned >= crop.max_tiles:
			done += 1
	return [done, total]


func _field_name(crop: StringName) -> String:
	return String(crop).capitalize().replace(" ", "") + "Field1"


func chains_done() -> Array:
	var total := GameState.world_data.chains.size() if GameState.world_data != null else 0
	var tracker := ChainTracker.instance()
	var done := tracker.mature_count() if tracker != null else (GameState.flags.get("chains_done", {}) as Dictionary).size()
	return [mini(done, total), total]


## Every part as {"key", "name", "weight", "done", "total"}.
func parts() -> Array:
	var out: Array = []
	for p: Array in PARTS:
		var done := 0
		var total := 0
		match String(p[0]):
			"areas":
				for u in GameState.unlock_order:
					if not NOT_AREAS.has(u.kind):
						total += 1
						if GameState.is_unlocked(u.id):
							done += 1
			"restorations":
				for r in GameState.restoration_order:
					total += 1
					if GameState.restoration_done(r.id):
						done += 1
			"achievements":
				total = list.size()
				done = earned_count()
			"fields":
				var f := fields_done()
				done = int(f[0])
				total = int(f[1])
			"stages":
				total = GameState.stage_order.size() + 1
				done = (1 if GameState.restoration_done(&"farmhouse") else 0)
				for u in GameState.stage_order:
					if GameState.is_unlocked(u.id):
						done += 1
			"chains":
				var c := chains_done()
				done = int(c[0])
				total = int(c[1])
			"upgrades":
				for u in GameState.upgrade_order:
					total += 1
					if GameState.get_upgrade_level(u.id) >= u.max_level:
						done += 1
		out.append({"key": p[0], "name": p[1], "weight": int(p[2]), "done": done, "total": total})
	return out


## 0 to 100, rounded down: 100 only when everything is done.
func percent() -> int:
	var sum := 0.0
	var all_done := true
	for p: Dictionary in parts():
		if int(p["total"]) > 0:
			sum += float(p["weight"]) * float(p["done"]) / float(p["total"])
		if int(p["done"]) < int(p["total"]):
			all_done = false
	var pct := int(floor(sum + 0.00001))
	return 100 if all_done else mini(pct, 99)


func is_complete() -> bool:
	return GameState.flags.has("completion_100")


func _reach(m: int) -> void:
	milestone.emit(m)
	if m < 100:
		var gift := maxi(100, int(round(GameState.recent_income_per_second() * MILESTONE_GIFT_S)))
		GameState.add_money(gift)
		EventBus.banner.emit("Green Valley %d%%! A gift of %s" % [m, GameState.format_money(gift)])
	else:
		GameState.flags["cosmetic_golden_straw"] = true
		EventBus.appearance_changed.emit()
		EventBus.banner.emit("Green Valley 100%! Everything is done.")
	AudioManager.play("fanfare", 1.0, -3.0)
	var player := GameState.player()
	if player != null:
		Fx.confetti(player.global_position + Vector3(0, 1.5, 0))
	if m == 100:
		# Fireworks over the Grand Farmhouse.
		for n in get_tree().get_nodes_in_group("stage_buildings"):
			var house := n as StageBuilding
			if house != null and house.group == &"farmhouse":
				EventBus.camera_focus.emit(house.global_position, true)
				var tw := house.create_tween()
				for i in 8:
					tw.tween_callback(func() -> void:
						Fx.confetti(house.global_position + Vector3(randf_range(-4.0, 4.0), randf_range(4.0, 7.5), randf_range(-3.0, 3.0)))
						AudioManager.play("pop", randf_range(0.7, 1.2), -4.0))
					tw.tween_interval(0.45)


## What is still missing: [{"text", "position" (Vector3 or null)}], most useful first.
func missing(limit: int = 12) -> Array:
	var out: Array = []
	var main := GameState.world()
	for r in GameState.restoration_order:
		if not GameState.restoration_done(r.id):
			out.append({"text": "Restore the %s" % r.display_name, "position": _site(r.id)})
	for u in GameState.stage_order:
		if not GameState.is_unlocked(u.id):
			out.append({"text": "Build the %s" % u.display_name, "position": _pad(u.id)})
	for u in GameState.unlock_order:
		if not NOT_AREAS.has(u.kind) and not GameState.is_unlocked(u.id):
			out.append({"text": "Unlock the %s" % u.display_name, "position": _pad(u.id)})
	for f in get_tree().get_nodes_in_group("fields"):
		var field := f as Field
		if field != null and field.is_visible_in_tree() and not field.is_full():
			out.append({"text": "Buy every tile of the %s field" % String(field.item_id()), "position": field.global_position})
	var tracker := ChainTracker.instance()
	if tracker != null and main != null:
		for c: ChainData in tracker.chains:
			if tracker.exists(c) and not tracker.is_mature(c):
				out.append({"text": "Automate the chain: %s" % c.display_name, "position": tracker.place_of(c)})
	for u in GameState.upgrade_order:
		if GameState.get_upgrade_level(u.id) < u.max_level:
			# Play-test 3: points at the building that sells it.
			var st := UpgradeStation.for_tab(get_tree(), u.tab)
			out.append({"text": "Upgrade %s to level %d" % [u.display_name, u.max_level], "position": st.global_position if st != null and st.is_open() else null})
	for a in list:
		if not is_earned(a.id):
			out.append({"text": "%s: %s" % [a.display_name, a.condition], "position": null})
	return out.slice(0, limit)


func _pad(id: StringName) -> Variant:
	var main := GameState.world()
	if main == null:
		return null
	var pad := main.get_node_or_null("World/Pads/Pad_" + String(id)) as Node3D
	return pad.global_position if pad != null and pad.is_visible_in_tree() else null


func _site(id: StringName) -> Variant:
	for s in get_tree().get_nodes_in_group("restoration_sites"):
		var site := s as Node3D
		if site != null and site.get("data") != null and (site.get("data") as RestorationData).id == id:
			return site.global_position
	return null
