class_name Shelf
extends PileContainer
## One product's shelf at the Farm Stand. Stocked by standing next to it;
## customers take from the other side.

@export var item: ItemData
## Play-test 3: the furniture it is shown on (Furniture.DISPLAY_KIND: crates for
## vegetables, sacks for flour, a chill cabinet for milk...). Empty = by product.
@export var display: String = ""
## Play-test 5: a unit against a wall. The farmer restocks it from the front
## (the customers' side); its look comes from Furniture.WALL_KIND.
@export var wall_unit: bool = false

const STAR_NAMES := ["bronze", "silver", "gold"]
const STAR_COLORS := [Color("c8803c"), Color("cfd4da"), Color("ffd24a")]

var _badge: Badge
var _stars: MeshInstance3D


func _ready() -> void:
	add_to_group("shelves")
	capacity_stat = "shelf_capacity"
	grid = Vector2i(4, 2)
	spacing = Vector2(0.44, 0.4)
	if display == "" and wall_unit:
		display = Furniture.WALL_KIND.get(item.id, "")
	if display == "":
		display = Furniture.display_kind(item.id)
	base_height = Furniture.top(display)
	set_item_type(item.id)
	access_offset = Vector3(0, 0, 1.05 if wall_unit else -1.05)
	add_child(MeshKit.instance(Furniture.parts(display), "display_" + display))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.0, 0.95)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)
	var zone := TransferZone.create(self, TransferZone.Mode.GIVE, Vector3(2.1, 2.0, 1.5))
	zone.position = Vector3(0, 0, 1.2 if wall_unit else -1.25)
	add_child(zone)
	_badge = Badge.new()
	_badge.set_icon(item.icon)
	_badge.position.y = 1.6          # play-test 3: a small badge just over the shelf
	add_child(_badge)
	EventBus.upgrade_bought.connect(func(_id: StringName, _lvl: int) -> void: _on_changed())
	EventBus.star_earned.connect(func(id: StringName, level: int) -> void:
		if id == item.id:
			_refresh_stars()
			if is_visible_in_tree():
				Fx.confetti(global_position + Vector3(0, 1.6, 0))
				EventBus.banner.emit("%s earned a %s star! +%d%% price" % [item.display_name, STAR_NAMES[clampi(level, 1, 3) - 1],
					int(round(Config.engagement.star_price_bonus * 100.0 * level))])
				EventBus.level_up.emit(global_position, "%s star" % item.display_name))
	_refresh_stars()
	Tappable.attach(self, Vector3(2.0, 1.6, 1.1), func() -> Dictionary:
		return {"title": "%s Shelf" % item.display_name, "icon": item.icon,
			"description": "Customers buy from here. Stand in front of it to stock it." if wall_unit else "Customers buy from here. Stand behind the shelf to stock it.",
			"rows": [
				Tappable.row("Accepts", item.display_name),
				Tappable.row("Sells for", GameState.format_money(GameState.price_of(item.id))),
				Tappable.row("Sold", "%d  (%s)" % [int(GameState.sold_total.get(String(item.id), 0)),
					"no star yet" if star_level() == 0 else STAR_NAMES[star_level() - 1] + " star"]),
				Tappable.bar("Stock", total(), get_capacity(), item.icon),
				Tappable.row("Helpers", Tappable.helpers_for(self)),
			]})
	super._ready()
	_on_changed()


## Product stars (v4): bronze, silver, gold on the shelf sign.
func star_level() -> int:
	return GameState.star_level(item.id)


func _refresh_stars() -> void:
	var level := star_level()
	if _stars != null:
		_stars.queue_free()
		_stars = null
	if level <= 0:
		return
	var K := MeshKit
	var parts: Array = []
	var col: Color = STAR_COLORS[clampi(level, 1, 3) - 1]
	for i in level:
		var x := (i - (level - 1) * 0.5) * 0.3
		parts.append(K.cyl(0.13, 0.13, 0.05, Vector3(x, 1.16, 0.5), col, Vector3(90, 0, 0), 5))
		parts.append(K.cyl(0.07, 0.07, 0.06, Vector3(x, 1.16, 0.5), col.lightened(0.35), Vector3(90, 0, 0), 5))
	_stars = K.instance(parts, "shelf_stars_%d" % level)
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stars)


func _on_changed() -> void:
	if _badge != null:
		_badge.set_count(total(), get_capacity())


func customer_position() -> Vector3:
	return to_global(Vector3(0, 0, 1.2))


func get_source_container(_id: StringName) -> ItemContainer:
	return self


## v5 (2.5): how fast stock arrives here (items per second, averaged over a
## few minutes). Customers ask for products in proportion to it.
const DEMAND_TAU_S := 150.0
const DEMAND_FLOOR := 0.03
const DEMAND_CLEAR_S := 60.0
var stock_rate: float = 0.0
var _stocked: int = 0
var stocked_total: int = 0


func push(id: StringName, from: Variant = null, meta: Variant = null) -> void:
	super.push(id, from, meta)
	if is_inside_tree() and can_process():
		_stocked += 1
		stocked_total += 1
		GameState.bump("stocked")        # play-test 8: the tutorial's "stock the market"


func _physics_process(delta: float) -> void:
	var k := clampf(delta / DEMAND_TAU_S, 0.0, 1.0)
	stock_rate = lerpf(stock_rate, float(_stocked) / maxf(delta, 0.0001), k)
	_stocked = 0


func demand_weight() -> float:
	# A well stocked shelf draws a few more customers than a bare one.
	var fill := float(total()) / maxf(get_capacity(), 1.0)
	# What waits on the shelf asks to be sold within DEMAND_CLEAR_S: a full
	# shelf cannot be stocked, so its stock rate alone would starve it of customers.
	return maxf(stock_rate, DEMAND_FLOOR) * lerpf(0.5, 1.5, clampf(fill, 0.0, 1.0)) + float(total()) / DEMAND_CLEAR_S


func get_dest_container(_id: StringName) -> ItemContainer:
	return self
