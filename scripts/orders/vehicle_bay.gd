class_name VehicleBay
extends Node3D
## One parking spot for one vehicle type. The vehicle drives in along a Path3D
## (local +X), waits with an order shown as slot pads beside it, and leaves when
## every slot is full or the time runs out. State lives in GameState.orders.

@export var data: VehicleData
## Slot pads sit at this local Z (the side the player walks on).
@export var slot_offset: float = 2.9
@export var slot_spacing: float = 1.7
@export var cash_pad_path: NodePath
@export var drive_distance: float = 70.0
## Draws a railway track along the drive path.
@export var rail_track: bool = false
## The vehicle leaves the way it came (the ship turns back to the river mouth).
@export var return_same_way: bool = false

var slots: Array = []        # {root, sink, badge, item}

var _path: Path3D
var _follow: PathFollow3D
var _vehicle: Node3D
var _cargo: Array = []
var _clock: Label3D
var _status: StatusIcon
var _paper: Node3D            # v5: the newspaper of a driver whose order is on hold
var _cash_pad: CashPad
var _slow: float = 0.0


func _ready() -> void:
	add_to_group("vehicle_bays")
	_cash_pad = get_node_or_null(cash_pad_path) as CashPad
	_path = Path3D.new()
	var curve := Curve3D.new()
	curve.add_point(Vector3(-drive_distance, 0, 0))
	curve.add_point(Vector3(0, 0, 0))
	curve.add_point(Vector3(drive_distance, 0, 0))
	_path.curve = curve
	add_child(_path)
	if rail_track:
		var rails: Array = [
			MeshKit.box(Vector3(drive_distance * 2.0, 0.08, 0.1), Vector3(0, 0.12, 0.55), ModelsV2.STEEL),
			MeshKit.box(Vector3(drive_distance * 2.0, 0.08, 0.1), Vector3(0, 0.12, -0.55), ModelsV2.STEEL),
			MeshKit.box(Vector3(drive_distance * 2.0, 0.04, 2.0), Vector3(0, 0.02, 0), Color("b7a98a")),
		]
		var x := -drive_distance
		while x <= drive_distance:
			rails.append(MeshKit.box(Vector3(0.3, 0.08, 1.6), Vector3(x, 0.06, 0), Models.WOOD_D))
			x += 1.2
		var track := MeshKit.instance(rails, "", "flat")
		track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(track)
	_follow = PathFollow3D.new()
	_follow.rotation_mode = PathFollow3D.ROTATION_NONE
	_follow.loop = false
	_path.add_child(_follow)
	_vehicle = MeshKit.model(data.model)
	_follow.add_child(_vehicle)
	for p: Vector3 in ModelsV2.CARGO.get(data.model, []):
		var crate := MeshKit.model("cargo_crate")
		crate.position = p
		crate.visible = false
		(crate as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_follow.add_child(crate)
		_cargo.append(crate)
	_clock = UiKit.label3d("", 56)
	_clock.position.y = ModelsV2.VEHICLE_HEIGHT.get(data.model, 2.4) + 0.5
	_follow.add_child(_clock)
	_status = StatusIcon.attach(_follow, ModelsV2.VEHICLE_HEIGHT.get(data.model, 2.4) + 1.3)
	_paper = MeshKit.instance([
		MeshKit.box(Vector3(0.62, 0.46, 0.04), Vector3(0, 0, 0), Color("f4f1de"), Vector3(-20, 0, 0)),
		MeshKit.box(Vector3(0.5, 0.05, 0.05), Vector3(0, 0.1, 0.02), Color("8a8577"), Vector3(-20, 0, 0)),
		MeshKit.box(Vector3(0.5, 0.05, 0.05), Vector3(0, -0.05, 0.02), Color("8a8577"), Vector3(-20, 0, 0))])
	_paper.name = "Newspaper"
	_paper.position = Vector3(0, ModelsV2.VEHICLE_HEIGHT.get(data.model, 2.4) + 0.45, 0)
	_paper.visible = false
	_follow.add_child(_paper)
	for i in data.slots_max:
		_make_slot(i)
	Tappable.attach(self, Vector3(maxf(data.slots_max * slot_spacing, 4.0), 2.2, absf(slot_offset) + 2.4), _info, Vector3(0, 0, slot_offset * 0.5))
	# Restore the saved order (vehicles never fill while the game is closed).
	var st := state()
	match String(st["state"]):
		"arriving":
			st["state"] = "loading"
			st["t"] = time_limit()
			st["limit"] = st["t"]
		"leaving":
			st["state"] = "cooldown"
			st["t"] = data.cooldown_s
		"cooldown":
			st["t"] = maxf(0.0, float(st["t"]) - GameState.offline_elapsed)
	_apply_state()


func _make_slot(i: int) -> void:
	var root := Node3D.new()
	root.position = Vector3((i - (data.slots_max - 1) * 0.5) * slot_spacing, 0, slot_offset)
	add_child(root)
	root.add_child(MeshKit.ground_quad(Vector2(slot_spacing - 0.25, 1.7), Color(1, 1, 1, 0.25), 0.03))
	root.add_child(UnlockPad.rope_outline(Vector2(slot_spacing - 0.25, 1.7)))
	var sink := SinkContainer.new()
	sink.need_fn = func(id: StringName) -> int: return _slot_need(i, id)
	sink.receive_fn = _receive
	sink.fly_offset = Vector3(-root.position.x, 1.0, -slot_offset)
	root.add_child(sink)
	sink.add_child(TransferZone.create(sink, TransferZone.Mode.GIVE, Vector3(slot_spacing - 0.1, 2.0, 1.8), false))
	var badge := Badge.new()
	badge.position.y = 1.5
	root.add_child(badge)
	slots.append({"root": root, "sink": sink, "badge": badge, "item": &""})


# ---------------------------------------------------------------- state
func state() -> Dictionary:
	var key := String(data.id)
	if not GameState.orders.has(key):
		GameState.orders[key] = {"state": "cooldown", "t": 2.0, "items": {}, "loaded": {}}
	return GameState.orders[key]


func phase() -> String:
	return String(state()["state"])


func is_loading() -> bool:
	return phase() == "loading" and is_visible_in_tree()


func time_left() -> float:
	return float(state()["t"])


func order_items() -> Dictionary:
	return state()["items"]


func loaded(item_id: StringName) -> int:
	return int((state()["loaded"] as Dictionary).get(String(item_id), 0))


func remaining(item_id: StringName) -> int:
	if phase() != "loading":
		return 0
	return maxi(0, int(order_items().get(String(item_id), 0)) - loaded(item_id))


## Items still missing: item_id (StringName) -> count.
func needed_items() -> Dictionary:
	var out := {}
	if not is_loading():
		return out
	for key in order_items():
		var n := remaining(StringName(key))
		if n > 0:
			out[StringName(key)] = n
	return out


func sink_for(item_id: StringName) -> SinkContainer:
	for s: Dictionary in slots:
		if s["item"] == item_id:
			return s["sink"]
	return null


func _slot_need(i: int, id: StringName) -> int:
	return remaining(id) if slots[i]["item"] == id else 0


func _receive(item_id: StringName) -> void:
	var l: Dictionary = state()["loaded"]
	l[String(item_id)] = int(l.get(String(item_id), 0)) + 1
	_refresh_slots()
	EventBus.order_changed.emit(data.id)
	if needed_items().is_empty():
		_finish(true)


func _apply_state() -> void:
	var ph := phase()
	var keys: Array = order_items().keys()
	for i in slots.size():
		var s: Dictionary = slots[i]
		var on := ph == "loading" and i < keys.size()
		s["item"] = StringName(keys[i]) if on else &""
		(s["root"] as Node3D).visible = on
		(s["root"] as Node3D).process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		if on:
			(s["badge"] as Badge).set_icon(UiKit.item_icon(s["item"]))
	_follow.visible = ph != "cooldown"
	_clock.visible = ph == "loading"
	if ph == "loading":
		_follow.progress_ratio = 0.5
	_refresh_slots()
	EventBus.order_changed.emit(data.id)


func _refresh_slots() -> void:
	var total := 0
	var have := 0
	for s: Dictionary in slots:
		if s["item"] == &"":
			continue
		var need := int(order_items().get(String(s["item"]), 0))
		var got := loaded(s["item"])
		total += need
		have += got
		(s["badge"] as Badge).set_text("%d/%d" % [got, need])
	var frac := float(have) / maxf(total, 1.0)
	for i in _cargo.size():
		(_cargo[i] as Node3D).visible = phase() != "cooldown" and i < int(round(frac * _cargo.size()))


# ---------------------------------------------------------------- flow
func _process(delta: float) -> void:
	var st := state()
	# v5 (6.2): a held order's timer pauses (the driver reads a newspaper).
	var held := String(st["state"]) == "loading" and bool(get_meta("need_held", false))
	if _paper != null:
		_paper.visible = held
	if not held:
		st["t"] = float(st["t"]) - delta
	match String(st["state"]):
		"cooldown":
			if float(st["t"]) <= 0.0:
				var items := OrderGenerator.generate(data)
				if items.is_empty():
					st["t"] = Config.ORDER_RETRY
				else:
					st["items"] = items
					st["loaded"] = {}
					st["state"] = "arriving"
					st["t"] = Config.VEHICLE_DRIVE_TIME
					_apply_state()
		"arriving":
			var k := 1.0 - clampf(float(st["t"]) / Config.VEHICLE_DRIVE_TIME, 0.0, 1.0)
			_follow.progress_ratio = 0.5 * ease(k, -2.0)
			if float(st["t"]) <= 0.0:
				st["state"] = "loading"
				st["t"] = time_limit()
				st["limit"] = st["t"]
				_apply_state()
				AudioManager.play("horn", 1.0, -8.0)
		"loading":
			_clock.text = Tappable.seconds(maxf(float(st["t"]), 0.0)) if float(st["t"]) >= 60.0 else "0:%02d" % int(maxf(float(st["t"]), 0.0))
			_slow += delta
			if _slow >= 0.25:
				_slow = 0.0
				if float(st["t"]) < Config.ORDER_WARN_SECONDS:
					_status.set_kind(StatusIcon.Kind.CLOCK, "0:%02d" % int(maxf(float(st["t"]), 0.0)))
				else:
					_status.set_kind(StatusIcon.Kind.NONE)
			if float(st["t"]) <= 0.0:
				_finish(false)
		"leaving":
			var k := 1.0 - clampf(float(st["t"]) / Config.VEHICLE_DRIVE_TIME, 0.0, 1.0)
			_follow.progress_ratio = 0.5 + (-0.5 if return_same_way else 0.5) * ease(k, 2.0)
			if float(st["t"]) <= 0.0:
				st["state"] = "cooldown"
				st["t"] = data.cooldown_s
				st["items"] = {}
				st["loaded"] = {}
				_apply_state()


func reward_preview() -> int:
	return int(round(OrderGenerator.value_of(order_items()) * data.reward_multiplier * GameState.get_stat("order_reward_mult")))


## completed: full bonus and hearts. Otherwise the loaded goods are paid at
## the normal shelf price, with no hearts and no other penalty.
func _finish(completed: bool, pay: bool = true) -> void:
	var st := state()
	if String(st["state"]) != "loading":
		return
	var value := OrderGenerator.value_of(st["loaded"])
	var amount := 0
	if pay:
		amount = int(round(value * data.reward_multiplier * GameState.get_stat("order_reward_mult"))) if completed else value
	var at := global_position + Vector3(0, 1.2, 0)
	if amount > 0:
		if _cash_pad != null and _cash_pad.is_visible_in_tree():
			_cash_pad.add_payment(amount, at)
		else:
			GameState.add_money(amount)
		Fx.float_text("+" + GameState.format_money(amount), at + Vector3(0, 1.6, 0), Color("b6f29a"))
	if completed:
		GameState.add_hearts(data.hearts)
		GameState.bump("orders_" + String(data.id))
		Fx.float_text("+%d" % data.hearts, at + Vector3(1.4, 2.2, 0), Config.COL_HEART)
		Fx.confetti(at)
		AudioManager.play("kaching", 1.0, -3.0)
	AudioManager.play("horn", 1.1, -6.0)
	if pay:
		Adaptive.note_order(completed, float(st["t"]) / maxf(float(st.get("limit", data.time_limit_s)), 1.0), not (st["loaded"] as Dictionary).is_empty())
	st["state"] = "leaving"
	st["t"] = Config.VEHICLE_DRIVE_TIME
	_status.set_kind(StatusIcon.Kind.NONE)
	_apply_state()
	EventBus.order_finished.emit(data.id, completed)
	SaveManager.save_game()


## v5 (4.3): the Busy level stretches or shortens the time limit.
func time_limit() -> float:
	return data.time_limit_s * Adaptive.lever("order_time")


## "Skip order": the vehicle leaves with no reward; the next one comes after the cooldown.
func skip_order() -> void:
	_finish(false, false)


func status_text() -> String:
	match phase():
		"loading":
			return "Loading, %s left" % Tappable.seconds(maxf(time_left(), 0.0))
		"arriving":
			return "Arriving"
		"leaving":
			return "Leaving"
	return "Next in %s" % Tappable.seconds(maxf(time_left(), 0.0))


func _info() -> Dictionary:
	var rows: Array = [Tappable.row("Status", status_text())]
	var buttons: Array = []
	if phase() == "loading":
		for key in order_items():
			var id := StringName(key)
			rows.append(Tappable.bar(Tappable.item_name(id), loaded(id), int(order_items()[key]), UiKit.item_icon(id)))
		rows.append(Tappable.row("Reward", "%s + %d hearts" % [GameState.format_money(reward_preview()), data.hearts]))
		rows.append(Tappable.row("If time runs out", "shelf price, no hearts"))
		buttons.append({"text": "Skip order", "action": skip_order})
	else:
		rows.append(Tappable.row("Pays", "x%s the shelf price + %d hearts" % [str(data.reward_multiplier), data.hearts]))
	rows.append(Tappable.row("Loader", Tappable.helpers_for(self)))
	return {"title": data.display_name, "description": data.description, "rows": rows, "buttons": buttons}
