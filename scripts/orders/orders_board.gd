class_name OrdersBoard
extends Node3D
## Notice board next to the Loading Bay: shows the active and next order of
## every vehicle type so stock can be prepared in advance.

var _label: Label3D
var _slow: float = 0.0


func _ready() -> void:
	add_child(MeshKit.model("orders_board"))
	_label = UiKit.label3d("Orders", 40)
	_label.position.y = 2.5
	add_child(_label)
	Tappable.attach(self, Vector3(2.2, 2.2, 1.0), _info)


func _bays() -> Array:
	var out: Array = []
	for b: VehicleBay in get_tree().get_nodes_in_group("vehicle_bays"):
		if b.is_visible_in_tree():
			out.append(b)
	return out


func _process(delta: float) -> void:
	_slow += delta
	if _slow < 0.5:
		return
	_slow = 0.0
	var loading := 0
	for b: VehicleBay in _bays():
		if b.phase() == "loading":
			loading += 1
	_label.text = "Orders: %d active" % loading if loading > 0 else "Orders"


func _info() -> Dictionary:
	var rows: Array = []
	for b: VehicleBay in _bays():
		rows.append(Tappable.row(b.data.display_name, b.status_text()))
		if b.phase() == "loading":
			for key in b.order_items():
				var id := StringName(key)
				rows.append(Tappable.bar("   " + Tappable.item_name(id), b.loaded(id), int(b.order_items()[key]), UiKit.item_icon(id)))
	if rows.is_empty():
		rows.append(Tappable.row("Vehicles", "none yet"))
	return {"title": "Orders Board", "description": "Every vehicle that visits the farm, what it wants and when the next one arrives. Orders only ask for things you can already make.", "rows": rows}
