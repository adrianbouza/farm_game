class_name Shelf
extends PileContainer
## One product's shelf at the Farm Stand. Stocked by standing next to it;
## customers take from the other side.

@export var item: ItemData

var _badge: Badge


func _ready() -> void:
	add_to_group("shelves")
	capacity_stat = "shelf_capacity"
	grid = Vector2i(4, 2)
	spacing = Vector2(0.44, 0.4)
	base_height = 0.6
	set_item_type(item.id)
	access_offset = Vector3(0, 0, -1.05)
	add_child(MeshKit.model("shelf"))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.0, 0.95)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)
	var zone := TransferZone.create(self, TransferZone.Mode.GIVE, Vector3(2.1, 2.0, 1.5))
	zone.position = Vector3(0, 0, -1.25)
	add_child(zone)
	_badge = Badge.new()
	_badge.set_icon(item.icon)
	_badge.position.y = 2.0
	add_child(_badge)
	EventBus.upgrade_bought.connect(func(_id: StringName, _lvl: int) -> void: _on_changed())
	Tappable.attach(self, Vector3(2.0, 1.6, 1.1), func() -> Dictionary:
		return {"title": "%s Shelf" % item.display_name, "icon": item.icon,
			"description": "Customers buy from here. Stand behind the shelf to stock it.",
			"rows": [
				Tappable.row("Accepts", item.display_name),
				Tappable.row("Sells for", GameState.format_money(GameState.price_of(item.id))),
				Tappable.bar("Stock", total(), get_capacity(), item.icon),
				Tappable.row("Helpers", Tappable.helpers_for(self)),
			]})
	super._ready()
	_on_changed()


func _on_changed() -> void:
	if _badge != null:
		_badge.set_count(total(), get_capacity())


func customer_position() -> Vector3:
	return to_global(Vector3(0, 0, 1.2))


func get_source_container(_id: StringName) -> ItemContainer:
	return self


func get_dest_container(_id: StringName) -> ItemContainer:
	return self
