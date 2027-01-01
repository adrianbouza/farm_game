class_name UpgradePad
extends Node3D
## Play-test 19: the third way to a building's upgrades, with the Upgrades
## menu and a tap on the building.
## - Outside a building, by its door: the building's own next stage
##   (`upgrade_id`: Bigger Hut, the Seed Hut's rebuilding). Standing on it a
##   moment pays the whole price of the next level: the money, and the
##   materials from the basket and the hórreos. It waits, red, while the farm
##   cannot pay (an upgrade is never paid in parts).
## - Inside a building: what is sold in there (no `upgrade_id`: hiring and
##   training at the Workers Hut, the seeds' upgrades...). Standing on it a
##   moment opens the building's panel; it opens again after a step off.
## Things with no inside (workshops, hórreos, the Loading Bay) have no pad:
## they are tapped. (Play-test 10's four pads at the Farm Stand, one for each
## of its upgrades, went with play-test 11.)

## The building's own upgrade this pad pays (&"": the pad opens the panel).
@export var upgrade_id: StringName
## The building's station (when the building stands, and what its panel sells).
@export var station_path: NodePath

const GROUP := "upgrade_pads"
## How long a level takes to pay once the farmer stands on the pad.
const PAY_SECONDS := 0.9
const PANEL := preload("res://scripts/ui/upgrade_panel.gd")
const RED := Color("b0554f")
## Play-test 22: every upgrades pad shows one of two pictures (each showed its
## own: a hut and a plus, a shed, tools, a sack of fertiliser...): a house and
## an arrow up where a building is upgraded, a farmhand where workers are
## hired and trained.
## Play-test 26 (the user: "the upgrade of the market should be a building
## with an up arrow as well like the rest of the buildings. The machines fields
## etc should be inside another upgrades pad"): three. The house and the arrow
## only where the building itself grows (a pad that pays); crossed tools where
## a panel of improvements opens (the fields', the animals', a machine's...).
const BUILDING_ICON := preload("res://art/icons/pad_upgrade.png")
const WORKER_ICON := preload("res://art/icons/pad_worker.png")
const IMPROVE_ICON := preload("res://art/icons/up_tools.png")

var data: UpgradeData
var border: PadBorder
var tile: PadTile

var _root: Node3D
var _area: Area3D
var _tap: Tappable
var _tag: Node3D
var _title: Label3D
var _badges: Dictionary = {}      # item id -> Badge
var _shown: bool = false
var _tween: Tween
var _stand: float = 0.0
var _paying: float = 0.0
var _bill: float = 0.0
var _mat_t: float = 0.0
var _streak: int = 0
## Something was paid in since the farm was last saved.
var _dirty: bool = false
var _poll: float = 0.0
## True once the panel was opened from this pad (until the farmer steps off).
var _opened: bool = false
var _signature: String = "-"


func _ready() -> void:
	add_to_group(GROUP)
	if upgrade_id != &"":
		data = GameState.upgrade_defs.get(upgrade_id)
		if data == null:
			queue_free()
			return
	_build()
	_root.visible = false
	_root.scale = Vector3.ONE * 0.01
	EventBus.pads_changed.connect(_refresh)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh.call_deferred())
	EventBus.restoration_finished.connect(func(_id: StringName) -> void: _refresh.call_deferred())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh.call_deferred())
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_labels())
	_refresh.call_deferred()


## True for a pad that pays the building's own stage (an outside pad).
func pays() -> bool:
	return data != null


func station() -> UpgradeStation:
	return get_node_or_null(station_path) as UpgradeStation


func pad_icon() -> Texture2D:
	var st := station()
	if pays():
		return BUILDING_ICON
	return WORKER_ICON if st != null and st.hires else IMPROVE_ICON


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Root"
	add_child(_root)
	tile = PadTile.make(PadTile.STANDARD, "site" if pays() else "buy")
	_root.add_child(tile)
	border = PadBorder.make(PadTile.STANDARD)
	border.name = "Border"
	_root.add_child(border)
	tile.border = border
	_tag = Node3D.new()
	_tag.name = "Tag"
	var up := tile.screen_up()
	var reach := PadTile.SIDE * 0.5 * (absf(up.x) + absf(up.z))
	_tag.position = up * (reach * 0.55) + Vector3(0, 0.9, 0)
	_root.add_child(_tag)
	_title = UiKit.label3d("", 34)
	_title.name = "Title"
	_tag.add_child(_title)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.8
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	_area.add_child(shape)
	add_child(_area)
	_tap = Tappable.attach(self, Vector3(1.6, 1.0, 1.6), _info)
	if not pays():
		_tap.on_tap = _open_panel


func level() -> int:
	return GameState.get_upgrade_level(upgrade_id) if pays() else 0


func cost() -> int:
	return GameState.upgrade_cost(data, level()) if pays() else 0


## The building stands (and, for a paying pad, its next stage is on offer).
## Not during the first steps: the farm's first money is for Farm Block 1.
func wanted() -> bool:
	var st := station()
	if st == null or not st.is_open() or not FarmStand.tutorial_done():
		return false
	# Play-test 23: not on a field that is still the neighbour's (the Farm
	# Stand's lies in its east wing; the till is tapped until then).
	if not Land.is_owned_at(global_position.x, global_position.z):
		return false
	# (a ruin has no inside yet: the Farmhouse's pad comes with its walls)
	var b := st.building()
	if b is InteriorBuilding and not (b as InteriorBuilding).is_standing():
		return false
	if not pays():
		return true
	# (play-test 26: a level that waits for the building's next stage gives the
	# spot to that stage's pad: the Farm Stand's level and its stages share one)
	return GameState.upgrade_available(data) and level() < data.max_level and not GameState.upgrade_capped(data)


func is_shown() -> bool:
	return _shown


func _refresh() -> void:
	if not is_inside_tree() or _root == null:
		return
	var should := wanted()
	_signature = "-"
	_refresh_labels()
	_area.monitoring = should
	if should == _shown:
		return
	_shown = should
	_tap.collision_layer = Tappable.LAYER if should else 0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if should:
		_root.visible = true
		_tween.tween_property(_root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_root, "scale", Vector3.ONE * 0.01, 0.2)
		_tween.tween_callback(func() -> void: _root.visible = false)


## What the pad says: the stage and its price, or "Upgrades" and how many
## things can be bought inside now.
func _refresh_labels() -> void:
	if _root == null or tile == null:
		return
	var st := station()
	if not pays():
		var n := st.affordable_count() if st != null else 0
		var sig := "_open %d %s" % [n, TranslationServer.get_locale()]
		if sig == _signature:
			return
		_signature = sig
		tile.set_icon(pad_icon())
		tile.set_caption(tr("Upgrades"), PadTile.INK)
		tile.ready_pulse = n > 0
		_title.text = tr("%d to buy now" % n) if n > 0 else ""
		return
	var lvl := level()
	# (play-test 20: what is left to pay; the pad keeps what it was given)
	var price := GameState.upgrade_remaining_cost(data)
	var mats := GameState.upgrade_materials(data, lvl) if lvl < data.max_level else {}
	var can := GameState.can_buy_upgrade(data)
	var sig2 := "%d %d %d %s %s %s" % [lvl, price, signi(GameState.money), can, _mats_text(mats), TranslationServer.get_locale()]
	if sig2 == _signature:
		return
	_signature = sig2
	tile.set_icon(pad_icon())
	tile.set_caption(GameState.format_money(price), PadTile.INK if GameState.money > 0 or price == 0 else RED, UiKit.item_icon(&"cash"))
	tile.ready_pulse = can
	_title.text = "%s %d/%d" % [tr(data.display_name), lvl, data.max_level]
	# One badge per material of the next level (they change from level to level).
	for id in _badges:
		(_badges[id] as Badge).queue_free()
	_badges.clear()
	var rows := 0.0
	for key in mats:
		var id := StringName(key)
		var badge := Badge.new()
		badge.set_icon(UiKit.item_icon(id))
		badge.set_pixel_offset(Vector2(0, rows))
		# How many it has been given; red while the rest is not at hand.
		var given := GameState.upgrade_delivered(data, id)
		badge.set_text("%d/%d" % [mini(given, int(mats[key])), int(mats[key])])
		badge.set_ink(UiKit.TEXT_DARK if given + GameState.count_materials(id) >= int(mats[key]) else RED)
		_tag.add_child(badge)
		_badges[id] = badge
		rows += 58.0
	_title.offset = Vector2(0, rows - 58.0 + 25.0 + Badge.LIFT / 0.006 + 23.0) if rows > 0.0 else Vector2(0, Badge.LIFT / 0.006 - 10.0)


func _mats_text(mats: Dictionary) -> String:
	var out := ""
	for key in mats:
		out += "%s%d+%d/" % [key, GameState.upgrade_delivered(data, StringName(key)), mini(GameState.count_materials(StringName(key)), int(mats[key]))]
	return out


func _process(delta: float) -> void:
	if _shown and _title != null:
		_title.visible = _title.text != "" and Badge.label_shown(global_position)
	# (a building that appears, a stack that fills: no signal of their own)
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		if wanted() != _shown:
			_refresh()
		elif _shown:
			_refresh_labels()


func _player_on() -> Player:
	for b in _area.get_overlapping_bodies():
		if b is Player:
			return b
	return null


func _physics_process(delta: float) -> void:
	if not _shown:
		if border != null:
			border.show_state(false, false, 0.0)
		return
	var player := _player_on()
	if player == null:
		_stand = 0.0
		_paying = 0.0
		_opened = false
		_streak = 0
		border.show_state(false, false, 0.0)
		if _dirty:
			# (what the pad was given is kept: written once the farmer walks off)
			_dirty = false
			SaveManager.save_game()
		return
	var armed := _stand >= Config.UNLOCK_STAND_DELAY
	if not armed:
		# Walking across the pad does not count as standing on it.
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand += delta
		border.show_state(true, false, 0.0)
		return
	if not pays():
		border.show_state(true, true, 1.0)
		if not _opened:
			_opened = true
			_open_panel()
		return
	if not GameState.upgrade_open(data):
		border.show_state(true, true, 0.0)
		return
	# Play-test 20: the pad takes what the farmer has, bit by bit, and keeps
	# it (it took the whole level at once, or nothing): the money drains as
	# on a building site, the materials come off the stack (then out of the
	# hórreos) one by one.
	var gave := _drain_money(delta, player)
	gave = _pull_materials(delta, player) or gave
	if gave:
		_dirty = true
		_signature = "-"
		_refresh_labels()
		EventBus.upgrade_progress.emit(upgrade_id)
	var broke := GameState.money <= 0 and GameState.upgrade_remaining_cost(data) > 0 and GameState.upgrade_materials_at_hand(data) == 0
	border.show_state(true, true, GameState.upgrade_fraction(data), broke)
	if GameState.upgrade_paid_up(data):
		# (the farmer stays on the pad: the next level starts after the stand delay again)
		_stand = 0.0
		_streak = 0
		_dirty = false
		if GameState.buy_upgrade(upgrade_id):
			AudioManager.play("kaching", 1.0, -4.0)


## Dollars from the wallet into the level, as fast as a building site takes them.
func _drain_money(delta: float, player: Player) -> bool:
	if GameState.upgrade_remaining_cost(data) <= 0 or GameState.money <= 0:
		return false
	var rate := maxf(cost() / Config.UNLOCK_DRAIN_SECONDS, Config.UNLOCK_MIN_DRAIN_RATE)
	_paying += rate * delta
	var amount := int(_paying)
	if amount <= 0:
		return false
	_paying -= amount
	if GameState.pay_into_upgrade(data, amount) <= 0:
		return false
	_bill -= delta
	if _bill <= 0.0:
		_bill = 0.08
		Fx.fly_item(Pool.CASH, player.global_position + Vector3(0, 1.1, 0), global_position + Vector3(0, 0.25, 0))
		AudioManager.play("cash", 1.3, -10.0)
	return true


## One material at a time: off the farmer's stack first, then out of the hórreos.
func _pull_materials(delta: float, player: Player) -> bool:
	if GameState.is_god_mode() or GameState.upgrade_missing(data).is_empty():
		return false
	var interval := Config.DROP_INTERVAL * TransferZone.speed_up(_streak)
	_mat_t += delta
	var gave := false
	var guard := 0
	while _mat_t >= interval and guard < 32:
		guard += 1
		var id := player.stack.pop_matching(func(x: StringName) -> bool: return GameState.upgrade_needed(data, x) > 0)
		var from := player.stack.last_pop_position
		if id == &"":
			for s: ItemContainer in get_tree().get_nodes_in_group("storage"):
				if not s.is_visible_in_tree():
					continue
				for key in GameState.upgrade_missing(data):
					if s.count(StringName(key)) > 0:
						id = StringName(key)
						s.pop_id(id)
						from = s.last_pop_position
						break
				if id != &"":
					break
		if id == &"":
			break
		_mat_t -= interval
		_streak += 1
		GameState.deliver_upgrade_material(data, id)
		Fx.fly_item(id, from, global_position + Vector3(0, 0.3, 0))
		AudioManager.play("thud", 1.1, -6.0)
		gave = true
	_mat_t = minf(_mat_t, interval)
	return gave


func _open_panel() -> void:
	var st := station()
	if st != null:
		st.open_panel()


func _info() -> Dictionary:
	var st := station()
	if not pays():
		return {"title": st.title if st != null else "Upgrades", "rows": []}
	var rows: Array = []
	var lvl := level()
	rows.append(Tappable.row("Level", "%d/%d" % [lvl, data.max_level]))
	if lvl < data.max_level:
		rows.append(Tappable.bar("Price", GameState.upgrade_paid(data), cost(), UiKit.item_icon(&"cash")))
		var mats := GameState.upgrade_materials(data, lvl)
		for key in mats:
			rows.append(Tappable.bar(Tappable.item_name(StringName(key)), mini(GameState.upgrade_delivered(data, StringName(key)), int(mats[key])), int(mats[key]), UiKit.item_icon(StringName(key))))
		rows.append(Tappable.row("Next", PANEL.effect_text(data, lvl)))
	rows.append({"note": "Stand on the pad to pay: it keeps what you give it. Materials come off your stack, then out of the hórreos."})
	return {"title": data.display_name, "icon": data.icon, "description": data.description, "rows": rows}
