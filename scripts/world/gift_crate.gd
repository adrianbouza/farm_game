class_name GiftCrate
extends PileContainer
## One-time welcome gift for farms coming from v1: a crate of logs next to the
## stand. It vanishes once emptied.

func _ready() -> void:
	save_id = "gift_crate"
	capacity = 60
	grid = Vector2i(2, 2)
	spacing = Vector2(0.4, 0.4)
	base_height = 0.1
	layer_height = 0.2
	add_child(MeshKit.model("field_crate"))
	var zone := TransferZone.create(self, TransferZone.Mode.TAKE, Vector3(2.2, 2.0, 2.2))
	add_child(zone)
	var label := UiKit.label3d("Welcome gift", 48)
	label.position.y = 2.2
	add_child(label)
	Tappable.attach(self, Vector3(1.2, 1.4, 1.2), func() -> Dictionary:
		return {"title": "Welcome gift", "description": "Logs to start your first restoration project. Take them to the Sawmill shack in the Woodlot.",
			"rows": [Tappable.row("Logs left", total())]})
	super._ready()
	_on_changed()


func _on_changed() -> void:
	visible = total() > 0
	process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
