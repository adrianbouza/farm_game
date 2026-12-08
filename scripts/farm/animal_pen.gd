class_name AnimalPen
extends Node3D
## A fenced pen: feed trough, water trough, product spot and the animals.
## Animals make one product per cycle each while both troughs hold something.
## Local layout: the front (troughs, gate) is the +Z edge.

@export var data: AnimalData
@export var size: Vector2 = Vector2(9, 5)

var feed: PileContainer
var water: PileContainer
var product: PileContainer

var _animals: Array[Animal] = []
var _timers: PackedFloat32Array = PackedFloat32Array()
var _holder: Node3D
var _status: StatusIcon
var _meter: Label3D
var _bucket_t: float = 0.0
var _bucket_ok: float = 0.0
var _slow: float = 0.0
var _pump: float = 0.0
var _badge_list: Array = []


func _ready() -> void:
	add_to_group("pens")
	add_to_group("item_sources")
	add_to_group("producers")
	_build_fence()
	var hz := size.y * 0.5
	feed = _trough("Feed", "trough_feed", data.feed_items, Vector3(-0.6, 0, hz + 0.85))
	water = _trough("Water", "trough_water", [&"water"], Vector3(1.5, 0, hz + 0.85))
	product = PileContainer.new()
	product.name = "Product"
	product.capacity = Config.PEN_OUTPUT_CAP
	product.grid = Vector2i(3, 2)
	product.spacing = Vector2(0.46, 0.44)
	product.set_item_type(data.product.id)
	product.position = Vector3(3.6, 0, hz + 0.85)
	product.access_offset = Vector3(0, 0, 1.2)
	add_child(product)
	# Play-test 3: eggs in a crate, milk in a cooler, wool in a basket.
	Furniture.dress_output(product, data.product.id)
	var zone := TransferZone.create(product, TransferZone.Mode.TAKE, Vector3(1.9, 2.0, 1.9))
	zone.position = Vector3(0, 0, 0.3)
	product.add_child(zone)
	_badge(product, data.product.icon, 1.3)
	_holder = Node3D.new()
	add_child(_holder)
	# Sign with the happiness meter.
	var sign_post := MeshKit.model("pen_sign")
	sign_post.position = Vector3(-size.x * 0.5 + 0.3, 0, hz + 0.3)
	add_child(sign_post)
	var heart := UiKit.sprite3d(UiKit.item_icon(&"heart"), 0.36, 3)
	heart.position = sign_post.position + Vector3(-0.3, 1.75, 0)
	add_child(heart)
	_meter = UiKit.label3d("0%", 44)
	_meter.position = sign_post.position + Vector3(0.3, 1.75, 0)
	add_child(_meter)
	_status = StatusIcon.attach(self, 3.0)
	Tappable.attach(self, Vector3(size.x, 1.6, size.y), _info)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _sync_animals())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_badges())
	_sync_animals()
	_refresh_meter()


func _trough(node_name: String, model: String, accepts_ids: Array, pos: Vector3) -> PileContainer:
	var t := PileContainer.new()
	t.name = node_name
	t.capacity_stat = "trough_capacity"
	t.grid = Vector2i(3, 1)
	t.spacing = Vector2(0.42, 0.4)
	t.base_height = 0.32
	t.layer_height = 0.16
	for id in accepts_ids:
		t.accept_ids.append(StringName(id))
	t.position = pos
	t.access_offset = Vector3(0, 0, 1.2)
	add_child(t)
	t.add_child(MeshKit.model(model))
	var zone := TransferZone.create(t, TransferZone.Mode.GIVE, Vector3(1.9, 2.0, 1.9))
	zone.position = Vector3(0, 0, 0.3)
	t.add_child(zone)
	_badge(t, UiKit.item_icon(t.accept_ids[0]), 1.3)
	return t


func _badge(c: PileContainer, icon: Texture2D, y: float) -> void:
	var badge := Badge.new()
	badge.set_icon(icon)
	badge.position.y = y
	c.add_child(badge)
	_badge_list.append([badge, c])
	c.changed.connect(_refresh_badges)
	_refresh_badges()


func _refresh_badges() -> void:
	for pair: Array in _badge_list:
		(pair[0] as Badge).set_count((pair[1] as PileContainer).total(), (pair[1] as PileContainer).get_capacity())


## Rails around the pen with a gate gap at the front-left corner.
func _build_fence() -> void:
	var K := MeshKit
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var gap_from := -hx + 0.3
	var gap_to := -hx + 2.2
	var runs: Array = [
		[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz)],
		[Vector3(hx, 0, -hz), Vector3(hx, 0, hz)], [Vector3(gap_to, 0, hz), Vector3(hx, 0, hz)],
		[Vector3(-hx, 0, hz), Vector3(gap_from, 0, hz)],
	]
	var parts: Array = [K.box(Vector3(size.x, 0.04, size.y), Vector3(0, 0.02, 0), Color("c9b27a"))]
	var body := StaticBody3D.new()
	for run: Array in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var length := a.distance_to(b)
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var mid := (a + b) * 0.5
		var rail := Vector3(length, 0.1, 0.08) if along_x else Vector3(0.08, 0.1, length)
		parts.append(K.box(rail, mid + Vector3(0, 0.7, 0), Config.COL_WOOD))
		parts.append(K.box(rail, mid + Vector3(0, 0.38, 0), Config.COL_WOOD))
		var posts := maxi(2, int(round(length / 1.8)) + 1)
		for i in posts:
			parts.append(K.box(Vector3(0.17, 0.9, 0.17), a.lerp(b, float(i) / (posts - 1)) + Vector3(0, 0.45, 0), Config.COL_WOOD_DARK))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length, 1.3, 0.22) if along_x else Vector3(0.22, 1.3, length)
		shape.shape = box
		shape.position = mid + Vector3(0, 0.65, 0)
		body.add_child(shape)
	add_child(K.instance(parts, "pen_%d_%d" % [int(size.x * 10.0), int(size.y * 10.0)]))
	add_child(body)


# ---------------------------------------------------------------- animals
func pen_id() -> String:
	return String(data.id)


func animal_count() -> int:
	var n := data.start_count
	for i in range(1, data.max_count - data.start_count + 1):
		if GameState.is_unlocked(StringName("%s_extra_%d" % [data.id, i])):
			n += 1
	return mini(n, data.max_count)


func _sync_animals() -> void:
	var want := animal_count()
	while _animals.size() < want:
		var a := Animal.new()
		a.setup(data.model, data.id, Vector2(size.x * 0.5 - 0.8, size.y * 0.5 - 0.8))
		_holder.add_child(a)
		_animals.append(a)
		_timers.append(data.cycle_s * randf_range(0.5, 1.0))


func produced_items() -> Array:
	return [data.product.id]


func get_source_container(id: StringName) -> ItemContainer:
	return product if id == data.product.id else null


func get_dest_container(id: StringName) -> ItemContainer:
	return water if id == &"water" else feed


# ---------------------------------------------------------------- happiness
func _state() -> Dictionary:
	if not GameState.pens.has(pen_id()):
		GameState.pens[pen_id()] = {"buckets": [], "heart_t": 0.0}
	return GameState.pens[pen_id()]


## Share of the last 5 minutes in which both troughs had something in them.
func happiness() -> float:
	var buckets: Array = _state()["buckets"]
	var total := _bucket_ok
	var seconds := _bucket_t
	for v in buckets:
		total += float(v) * Config.HAPPINESS_BUCKET
		seconds += Config.HAPPINESS_BUCKET
	# A new pen is judged over the full window, so it has to earn its hearts.
	return total / maxf(seconds, Config.HAPPINESS_WINDOW) if seconds > 0.0 else 0.0


func is_happy() -> bool:
	return happiness() >= Config.HAPPY_THRESHOLD


func troughs_ok() -> bool:
	return feed.total() > 0 and water.total() > 0


func _refresh_meter() -> void:
	_meter.text = "%d%%" % int(round(happiness() * 100.0))
	_meter.modulate = Color("ffd0e0") if is_happy() else Color.WHITE


## Only the first HEART_PENS_MAX happy pens earn hearts.
func _earns_hearts() -> bool:
	if not is_happy():
		return false
	var rank := 0
	for p: AnimalPen in get_tree().get_nodes_in_group("pens"):
		if p == self:
			break
		if p.is_visible_in_tree() and p.is_happy():
			rank += 1
	return rank < Config.HEART_PENS_MAX


func _process(delta: float) -> void:
	var ok := troughs_ok()
	var st := _state()
	_bucket_t += delta
	if ok:
		_bucket_ok += delta
	if _bucket_t >= Config.HAPPINESS_BUCKET:
		var buckets: Array = st["buckets"]
		buckets.append(snappedf(_bucket_ok / _bucket_t, 0.01))
		var keep := int(Config.HAPPINESS_WINDOW / Config.HAPPINESS_BUCKET)
		while buckets.size() > keep:
			buckets.pop_front()
		_bucket_t = 0.0
		_bucket_ok = 0.0
	var happy := is_happy()
	if _earns_hearts():
		st["heart_t"] = float(st["heart_t"]) + delta
		if float(st["heart_t"]) >= Config.HEART_INTERVAL:
			st["heart_t"] = 0.0
			GameState.add_hearts(1)
			Fx.float_text("+1", global_position + Vector3(0, 2.6, 0), Config.COL_HEART)
			AudioManager.play("happy", 1.3, -6.0)
	# Production: one timer per animal, running only while fed and watered.
	if ok:
		var step := delta * (Config.HAPPY_SPEED_BONUS if happy else 1.0)
		for i in _animals.size():
			if _timers[i] > 0.0:
				_timers[i] -= step
			if _timers[i] <= 0.0 and feed.total() > 0 and water.total() > 0 and product.has_space_for(data.product.id):
				feed.pop_matching(func(_x: StringName) -> bool: return true)
				water.pop_id(&"water")
				product.push(data.product.id, _animals[i].global_position + Vector3(0, 0.4, 0))
				GameState.record_production(data.product.id)
				_timers[i] = data.cycle_s
				_animals[i].pop()
				_cry()
	# Water Pump upgrade: pipes from the Well keep the water trough full.
	if GameState.get_stat("water_pump") > 0.0:
		_pump += delta
		if _pump >= 0.4:
			_pump = 0.0
			if water.has_space_for(&"water"):
				water.push(&"water", water.global_position + Vector3(0, 1.6, 0))
	_slow += delta
	if _slow >= 0.5:
		_slow = 0.0
		_refresh_meter()
		if product.is_full():
			_status.set_kind(StatusIcon.Kind.FULL)
		elif not ok:
			_status.set_kind(StatusIcon.Kind.NEED)
		else:
			_status.set_kind(StatusIcon.Kind.NONE)
		var want: Texture2D = null
		if feed.total() == 0:
			want = UiKit.item_icon(data.feed_items[0])
		elif water.total() == 0:
			want = UiKit.item_icon(&"water")
		elif happy:
			want = UiKit.item_icon(&"heart")
		for i in _animals.size():
			_animals[i].show_want(want if i < 2 else null)


func _cry() -> void:
	var p := GameState.player()
	if p != null and p.global_position.distance_to(global_position) < 14.0:
		AudioManager.play(data.sound, randf_range(0.9, 1.1), -9.0)


func _info() -> Dictionary:
	var eats: Array = []
	for id in data.feed_items:
		eats.append(Tappable.item_name(id))
	return {
		"title": "%s Pen" % data.display_name, "icon": data.product.icon, "description": data.description,
		"rows": [
			Tappable.row("Animals", "%d / %d" % [_animals.size(), data.max_count]),
			Tappable.row("Eat", " or ".join(eats)),
			Tappable.row("Drink", "Water"),
			Tappable.row("Make", "%s every %s each" % [data.product.display_name, Tappable.seconds(data.cycle_s / (Config.HAPPY_SPEED_BONUS if is_happy() else 1.0))]),
			Tappable.row("Sells for", GameState.format_money(GameState.price_of(data.product.id))),
			Tappable.bar("Feed", feed.total(), feed.get_capacity(), UiKit.item_icon(data.feed_items[0])),
			Tappable.bar("Water", water.total(), water.get_capacity(), UiKit.item_icon(&"water")),
			Tappable.bar(data.product.display_name, product.total(), product.get_capacity(), data.product.icon),
			Tappable.bar("Happiness", int(round(happiness() * 100.0)), 100, UiKit.item_icon(&"heart")),
			Tappable.row("Feeder", Tappable.helpers_for(self)),
		]}
