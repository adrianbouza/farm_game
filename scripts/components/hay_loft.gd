class_name HayLoft
extends Node3D
## Play-test 4: the Barn's hay store. A wooden bay against the back wall where
## hay bales are stacked: drop hay on its mat (west side) and take it from the
## other mat (east side). Feeders fetch hay here when the troughs run low, so a
## full loft keeps the cows and sheep fed while the Hay Baler rests.

const CAPACITY := 40
## Play-test 8: the bales stand 4 x 3 to a layer, so a full loft is four bales
## high inside its boards (3 x 2 stacked a tower out of the bay, into the wall).
const GRID := Vector2i(4, 3)
const BAY := Vector2(2.4, 1.5)     # inner width and depth
const BAY_Z := -0.25               # the bay's middle (its back board against the barn wall)

var hay: PileContainer


func _ready() -> void:
	add_to_group("item_sources")
	add_to_group("hay_lofts")
	var look := MeshKit.instance(_parts(), "hay_loft_v8")
	# Play-test 20: a hair clear of the barn's wall: the loft's back board lay
	# in the wall's own plane and the two flickered (devtools/flicker_check).
	look.position.z = 0.006
	add_child(look)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(BAY.x + 0.1, 1.4, BAY.y - 0.1)
	shape.shape = box
	shape.position = Vector3(0, 0.7, BAY_Z)
	body.add_child(shape)
	add_child(body)
	hay = PileContainer.new()
	hay.name = "Hay"
	hay.capacity = CAPACITY
	hay.grid = GRID
	hay.spacing = Vector2(0.56, 0.44)
	hay.layer_height = 0.3
	hay.base_height = 0.12
	hay.set_item_type(&"hay")
	hay.accept_ids.append(&"hay")
	hay.position = Vector3(0, 0, BAY_Z)
	hay.access_offset = Vector3(0, 0, 1.3)
	add_child(hay)
	var give := TransferZone.create(hay, TransferZone.Mode.GIVE, Vector3(1.3, 2.0, 1.4))
	give.position = Vector3(-0.75, 0, 1.45)
	hay.add_child(give)
	var take := TransferZone.create(hay, TransferZone.Mode.TAKE, Vector3(1.3, 2.0, 1.4))
	take.position = Vector3(0.75, 0, 1.45)
	hay.add_child(take)
	for pair: Array in [[-0.75, "arrow_in"], [0.75, "arrow_out"]]:
		var mat := MeshKit.instance([MeshKit.box(Vector3(1.2, 0.03, 1.2), Vector3(pair[0], 0.015, 1.25), Color("b08a52") if pair[1] == "arrow_in" else Color("8f6c3e"))])
		add_child(mat)
	var badge := Badge.new()
	badge.set_icon(UiKit.item_icon(&"hay"))
	badge.position = Vector3(0, 2.0, BAY_Z)
	add_child(badge)
	hay.changed.connect(func() -> void: badge.set_count(hay.total(), hay.get_capacity()))
	badge.set_count(hay.total(), hay.get_capacity())
	Tappable.attach(self, Vector3(2.0, 1.8, 2.6), _info).position.z = 0.4


func get_source_container(id: StringName) -> ItemContainer:
	return hay if id == &"hay" and hay.total() > 0 else null


func get_dest_container(id: StringName) -> ItemContainer:
	return hay if id == &"hay" else null


func produced_items() -> Array:
	return [&"hay"]


func _parts() -> Array:
	var K := MeshKit
	var hx := BAY.x * 0.5 + 0.04
	var back := BAY_Z - BAY.y * 0.5 - 0.04
	var front := BAY_Z + BAY.y * 0.5
	var p: Array = [K.box(Vector3(BAY.x + 0.1, 0.08, BAY.y), Vector3(0, 0.04, BAY_Z), Models.WOOD_D)]
	# Back and side boards (as high as a full loft), and a sign with a bale on it.
	p.append(K.box(Vector3(BAY.x + 0.16, 1.6, 0.08), Vector3(0, 0.8, back), Models.WOOD))
	for sx: float in [-hx, hx]:
		p.append(K.box(Vector3(0.08, 1.35, BAY.y), Vector3(sx, 0.675, BAY_Z), Models.WOOD))
		p.append(K.box(Vector3(0.12, 1.7, 0.12), Vector3(sx, 0.85, front), Models.WOOD_D))
		p.append(K.box(Vector3(0.1, 0.08, BAY.y + 0.06), Vector3(sx, 1.39, BAY_Z), Models.WOOD_D))
	p.append(K.box(Vector3(0.9, 0.36, 0.05), Vector3(0, 1.82, back + 0.07), Models.CREAM))
	p.append(K.box(Vector3(0.5, 0.22, 0.05), Vector3(0, 1.82, back + 0.11), Color("e3c66f")))
	# Loose straw on the floor.
	for k in 6:
		p.append(K.box(Vector3(0.4, 0.02, 0.05), Vector3(-0.8 + k * 0.33, 0.09, front + 0.1 + fmod(k * 0.37, 0.4)), Color("caa94f"), Vector3(0, k * 41.0, 0)))
	return p


func _info() -> Dictionary:
	return {"title": "Hay Loft", "icon": UiKit.item_icon(&"hay"),
		"description": "Stack hay here: drop it on the left mat, take it from the right one. Feeders fetch hay from the loft.",
		"rows": [Tappable.bar("Hay", hay.total(), hay.get_capacity(), UiKit.item_icon(&"hay"))]}
