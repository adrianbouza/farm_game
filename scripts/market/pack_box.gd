class_name PackBox
extends Node3D
## Play-test 3: what a purchase is packed into at the checkout. A paper bag
## for a small basket, a cardboard box for a big one. The items hop in one by
## one (each landing gives it a little bump), then it is closed (the bag's top
## folds over, the box's flaps fold down and get a strip of tape) and handed
## to the customer, who leaves carrying it.

## Baskets of this many items or more are packed in a box.
const BOX_FROM := 6
const KRAFT := Color("cfa56c")
const KRAFT_D := Color("a97f4b")
const CARD := Color("c4955a")
const CARD_D := Color("9c7040")
const TAPE := Color("e8d6a8")

var is_box: bool = false
var items_in: int = 0
var closed: bool = false
## Inner size (x, height, z) in metres: where items land.
var size: Vector3

var _body: Node3D
var _flaps: Array[Node3D] = []
var _tape: Node3D
var _bump: Tween


static func for_items(items: int) -> PackBox:
	var p := PackBox.new()
	p.is_box = items >= BOX_FROM
	p.name = "PackBox" if p.is_box else "PaperBag"
	p._build()
	return p


func _build() -> void:
	var K := MeshKit
	_body = Node3D.new()
	add_child(_body)
	var col := CARD if is_box else KRAFT
	var dark := CARD_D if is_box else KRAFT_D
	size = Vector3(0.62, 0.36, 0.46) if is_box else Vector3(0.34, 0.42, 0.24)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var h := size.y
	var t := 0.025
	# Open at the top, so the camera sees into it while it fills up.
	var parts: Array = [
		K.box(Vector3(size.x, t, size.z), Vector3(0, t * 0.5, 0), dark),
		K.box(Vector3(size.x, h, t), Vector3(0, h * 0.5, hz), col),
		K.box(Vector3(size.x, h, t), Vector3(0, h * 0.5, -hz), col),
		K.box(Vector3(t, h, size.z), Vector3(hx, h * 0.5, 0), col.darkened(0.08)),
		K.box(Vector3(t, h, size.z), Vector3(-hx, h * 0.5, 0), col.darkened(0.08)),
	]
	if not is_box:
		# A bag: pleated sides (a darker crease down each narrow side).
		parts.append(K.box(Vector3(t * 1.2, h * 0.9, 0.03), Vector3(hx + 0.004, h * 0.47, 0), dark))
		parts.append(K.box(Vector3(t * 1.2, h * 0.9, 0.03), Vector3(-hx - 0.004, h * 0.47, 0), dark))
	else:
		# A box: a printed arrow label on the front.
		parts.append(K.box(Vector3(0.18, 0.12, 0.01), Vector3(0, h * 0.55, hz + 0.014), Color("f4ead2")))
	var mi := K.instance(parts, "pack_%s" % ("box" if is_box else "bag"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)
	# Flaps hinged at the top edges. Open: standing up (bag) or splayed out (box).
	if is_box:
		for side: float in [-1.0, 1.0]:
			_flaps.append(_flap(Vector3(size.x, t, hz), Vector3(0, h + t, side * hz), Vector3(0, 0, -side * hz * 0.5), col, Vector3(side * 120.0, 0, 0)))
		for side: float in [-1.0, 1.0]:
			_flaps.append(_flap(Vector3(hx, t * 0.8, size.z), Vector3(side * hx, h, 0), Vector3(-side * hx * 0.5, 0, 0), col.darkened(0.05), Vector3(0, 0, -side * 120.0)))
	else:
		for side: float in [-1.0, 1.0]:
			_flaps.append(_flap(Vector3(size.x, t, hz), Vector3(0, h, side * hz), Vector3(0, 0, -side * hz * 0.5), col, Vector3(side * 90.0, 0, 0)))
	if is_box:
		# A strip of tape over the closed flaps.
		_tape = K.instance([K.box(Vector3(0.09, 0.012, size.z + 0.04), Vector3(0, h + t * 2.0, 0), TAPE)])
	else:
		# A bag's top is rolled over and held with a little red sticker.
		_tape = K.instance([K.cyl(0.04, 0.04, size.x + 0.01, Vector3(0, h + 0.03, 0), KRAFT_D, Vector3(0, 0, 90), 8),
			K.box(Vector3(0.06, 0.07, 0.01), Vector3(0, h - 0.01, hz + 0.02), Color("e2574c"))])
	_tape.visible = false
	_body.add_child(_tape)


## A flap: pivot on the hinge, the board reaching inward from it.
func _flap(board: Vector3, hinge: Vector3, offset: Vector3, col: Color, open_deg: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hinge
	var mi := MeshKit.instance([MeshKit.box(board, offset, col)])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	pivot.rotation_degrees = open_deg
	pivot.set_meta("open", open_deg)
	_body.add_child(pivot)
	return pivot


## Where a flying item lands (world space): just inside the opening.
func drop_position() -> Vector3:
	return to_global(Vector3(randf_range(-0.25, 0.25) * size.x, size.y * 0.75, randf_range(-0.2, 0.2) * size.z))


## An item landed: count it and give the bag a small squash.
func add_item() -> void:
	items_in += 1
	bump()


func bump() -> void:
	if _bump != null:
		_bump.kill()
	_body.scale = Vector3(1.08, 0.9, 1.08)
	_bump = create_tween()
	_bump.tween_property(_body, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Folds the top shut (seconds = how long the fold takes).
func close(seconds: float = 0.35) -> void:
	if closed:
		return
	closed = true
	if not is_inside_tree() or seconds <= 0.0:
		for f in _flaps:
			f.rotation_degrees = Vector3.ZERO
		_show_closed()
		return
	var tw := create_tween()
	tw.set_parallel(true)
	for i in _flaps.size():
		var f: Node3D = _flaps[i]
		# The box's long flaps (the first two) close last, over the short ones.
		var wait := seconds * 0.4 if is_box and i < 2 else 0.0
		tw.tween_property(f, "rotation_degrees", Vector3.ZERO, seconds * 0.6).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(func() -> void:
		_show_closed()
		bump())


func _show_closed() -> void:
	_tape.visible = true
	if not is_box:
		# The folded halves are now the rolled top.
		for f in _flaps:
			f.visible = false
