class_name Customer
extends Npc
## Shopper: walks in from the road, takes what it wants from the shelves,
## queues at the checkout, pays and leaves.

enum State { TO_SHELF, AT_SHELF, WANT_QUEUE, IN_QUEUE, LEAVING }

var stand: FarmStand
var wants: Dictionary = {}       # item_id (StringName) -> count still wanted
var basket: Array = []           # [item_id, stocked_by_helper]
var state: State = State.TO_SHELF
var at_slot: bool = false
var hands: ItemStack
## v4: what the shopping goes in (hands, basket, trolley, hand cart, cargo bike).
var carrier: CarrierData
## Items the order asked for when the customer arrived.
var order_total: int = 0
var prop: Node3D
## Play-test 3: the packed bag or box this customer carries home.
var parcel: PackBox

var _shelf: Shelf
var _current_id: StringName
var _patience: float = 0.0
var _held_wait: float = 0.0       # seconds at a held, empty shelf
var _timer: float = 0.0
var _queue_index: int = -1
var _bubble: Node3D
var _bubble_ids: Array = []
var _bubble_labels: Dictionary = {}
var _side: float = 0.0


func setup(p_stand: FarmStand, p_wants: Dictionary, p_carrier: CarrierData = null) -> void:
	stand = p_stand
	wants = p_wants
	carrier = p_carrier
	order_total = 0
	for id in wants:
		order_total += int(wants[id])


func _ready() -> void:
	add_to_group("customers")
	speed = Config.CUSTOMER_SPEED
	# Civilian clothes only: a random look, never a work outfit.
	build_body(AppearanceData.random())
	hands = ItemStack.new()
	hands.persistent = false
	hands.wobble = false
	hands.capacity_getter = func() -> int: return 99
	hands.position = Vector3(0, 0.85, 0.5)
	if carrier != null:
		hands.position = carrier.load_offset
		hands.pile = carrier.pile
		if carrier.prop_scene != null:
			# The carrier is a real prop that fills up as they shop.
			prop = carrier.prop_scene.instantiate() as Node3D
			prop.position = carrier.prop_offset
			add_child(prop)
	add_child(hands)
	_side = randf_range(-0.55, 0.55)
	_refresh_bubble()
	_next_target()


# ---------------------------------------------------------------- bubble
func _refresh_bubble() -> void:
	var entries: Array = []
	for id in wants:
		if int(wants[id]) > 0:
			entries.append(id)
	# Same products as before: only the counts change (a cargo bike takes 30 items).
	if _bubble != null and entries == _bubble_ids:
		for id in entries:
			(_bubble_labels[id] as Label3D).text = "x%d" % int(wants[id])
		return
	if _bubble != null:
		_bubble.queue_free()
		_bubble = null
	_bubble_ids = entries
	_bubble_labels = {}
	if entries.is_empty():
		return
	_bubble = Node3D.new()
	_bubble.position.y = 2.35
	add_child(_bubble)
	var w := 0.95 * entries.size() + 0.15
	var bg := UiKit.sprite3d(UiKit.rounded_texture(int(w * 160.0), 104, 40, Color(1, 1, 1, 0.96)), 0.65, 2)
	_bubble.add_child(bg)
	for i in entries.size():
		var cx := (i - (entries.size() - 1) * 0.5) * 0.95
		var icon := UiKit.sprite3d(UiKit.item_icon(entries[i]), 0.5, 3)
		if icon.texture != null:
			icon.offset = Vector2((cx - 0.2) / icon.pixel_size, 0)
		_bubble.add_child(icon)
		var l := UiKit.label3d("x%d" % int(wants[entries[i]]), 48)
		l.modulate = UiKit.TEXT_DARK
		l.outline_size = 0
		l.offset = Vector2((cx + 0.24) / l.pixel_size, 0)
		_bubble.add_child(l)
		_bubble_labels[entries[i]] = l


func _show_emote(happy: bool) -> void:
	_bubble_ids = []
	if _bubble != null:
		_bubble.queue_free()
	_bubble = Node3D.new()
	_bubble.position.y = 2.35
	add_child(_bubble)
	_bubble.add_child(UiKit.sprite3d(UiKit.emote_texture(happy), 0.7, 3))


# ---------------------------------------------------------------- flow
func _next_target() -> void:
	for id in wants:
		if int(wants[id]) > 0:
			var shelf := stand.shelf_for(id)
			if shelf == null:
				wants[id] = 0
				continue
			_shelf = shelf
			_current_id = id
			_patience = 0.0
			_held_wait = 0.0
			go_to(shelf.customer_position() + Vector3(_side, 0, 0))
			state = State.TO_SHELF
			return
	if basket.is_empty():
		_leave(false)
	else:
		state = State.WANT_QUEUE
		_timer = 0.0


func _leave(happy: bool) -> void:
	state = State.LEAVING
	_show_emote(happy)
	model.set_base_expression(&"happy" if happy else &"strained")
	AudioManager.play("happy" if happy else "unhappy", 1.0, -8.0)
	EventBus.customer_left.emit(happy)
	go_to(stand.exit_position())


func _physics_process(delta: float) -> void:
	match state:
		State.TO_SHELF:
			if walk(delta):
				face(_shelf.global_position)
				_timer = Config.CUSTOMER_TAKE_INTERVAL
				state = State.AT_SHELF
		State.AT_SHELF:
			_tick_shelf(delta)
		State.WANT_QUEUE:
			velocity = Vector3.ZERO
			_timer -= delta
			if _timer <= 0.0:
				_timer = 0.4
				if stand.checkout.try_join(self):
					state = State.IN_QUEUE
					_queue_index = -1
		State.IN_QUEUE:
			var idx := stand.checkout.index_of(self)
			if idx != _queue_index:
				_queue_index = idx
				at_slot = false
				go_to(stand.checkout.slot_position(idx))
			if not at_slot and walk(delta):
				at_slot = true
				face(stand.checkout.global_position)
		State.LEAVING:
			if walk(delta):
				queue_free()
	var pushing := prop != null and carrier.tier >= 2
	var holding := hands.total() > 0 or (parcel != null and not pushing)
	model.animate(delta, velocity.length() / speed, CharacterRig.Carry.FRONT if holding or pushing else CharacterRig.Carry.NONE)


func _tick_shelf(delta: float) -> void:
	velocity = Vector3.ZERO
	_timer -= delta
	# v5 (6.2): at a shelf the Farm Director holds back, customers wait without losing patience.
	if not bool(_shelf.get_meta("need_held", false)):
		_patience += delta
	else:
		_held_wait += delta
	var guard := 0
	while _timer <= 0.0 and guard < 8:
		guard += 1
		if _shelf.is_visible_in_tree() and _shelf.count(_current_id) > 0:
			_shelf.pop_id(_current_id)
			basket.append([_current_id, _shelf.last_pop_meta == true])
			hands.push(_current_id, _shelf.last_pop_position)
			wants[_current_id] = int(wants[_current_id]) - 1
			_patience = 0.0
			_held_wait = 0.0
			_timer += Config.CUSTOMER_TAKE_INTERVAL
			_refresh_bubble()
			if int(wants[_current_id]) <= 0:
				_next_target()
				return
		else:
			_timer = 0.2
	# Play-test 22: ... but not for ever. Needs that show keep their place, and
	# two workshops nobody can feed kept theirs for good: every empty shelf
	# stayed held, all seven customers stood at one, each for something the
	# farm could not make, and none got as far as the carrots on the next
	# shelf. Nothing sold and no seed could be bought: a dead end. After
	# CUSTOMER_HELD_WAIT they go for the rest of their list, or home with no
	# complaint (the wait was never the player's fault).
	if _held_wait >= Config.CUSTOMER_HELD_WAIT and _shelf.count(_current_id) <= 0:
		_held_wait = 0.0
		wants[_current_id] = 0
		var more := false
		for id in wants:
			more = more or int(wants[id]) > 0
		if basket.is_empty() and not more:
			wants.clear()
			state = State.LEAVING
			go_to(stand.exit_position())
		else:
			_refresh_bubble()
			_next_target()
		return
	if _patience >= Adaptive.lever("patience"):
		# Gave up on this shelf. With an empty basket the customer leaves unhappy;
		# otherwise they pay for what they already hold.
		wants[_current_id] = 0
		if basket.is_empty():
			wants.clear()
			_leave(false)
		else:
			_refresh_bubble()
			_next_target()


func basket_size() -> int:
	return basket.size()


## Play-test 3: takes the packed purchase from the checkout.
func carry_parcel(p: PackBox) -> void:
	parcel = p
	add_child(p)


## Where the parcel rides: in the arms, or in the trolley, cart or bike.
func parcel_offset(box: bool) -> Vector3:
	if carrier != null and carrier.tier >= 2:
		return carrier.load_offset + Vector3(0, 0.02, 0)
	return Vector3(0, 0.62 if box else 0.72, 0.42)


## True when the customer got everything the order asked for.
func order_filled() -> bool:
	return order_total > 0 and basket.size() >= order_total


## Called by the checkout when this customer has been served.
## Returns the money paid (`pay_mult` is the rush-hour bonus).
func complete_purchase(pay_mult: float = 1.0) -> int:
	var paid := 0
	for entry: Array in basket:
		var price := int(round(GameState.price_of(entry[0]) * pay_mult))
		paid += price
		GameState.record_sale(entry[0], price, entry[1])
	basket.clear()
	hands.clear()
	_leave(true)
	return paid
