class_name Conveyor
extends Node3D
## A fixed belt from one output pad to one input tray. Purely cosmetic motion:
## an item is removed from the source, rides a Path3D on a tween, and is added
## to the destination when it arrives.

@export var data: ConveyorData

var _src: ItemContainer
var _dst: ItemContainer
var _path: Path3D
var _timer: float = 0.0
var _in_flight: int = 0
var _resolved: bool = false
var _length: float = 1.0


func _ready() -> void:
	add_to_group("conveyors")


func _resolve() -> bool:
	if _resolved:
		return true
	var main := GameState.world()
	if main == null or data == null:
		return false
	var a := main.get_node_or_null(data.from_node)
	var b := main.get_node_or_null(data.to_node)
	if a == null or b == null:
		return false
	_src = a.call("get_source_container", data.item_id)
	_dst = b.call("get_dest_container", data.item_id)
	if _src == null or _dst == null:
		return false
	_resolved = true
	_build()
	return true


func _build() -> void:
	global_transform = Transform3D.IDENTITY
	var from := _src.global_position
	var to := _dst.global_position
	var dir := to - from
	dir.y = 0.0
	_length = maxf(dir.length(), 0.5)
	var h := 1.5
	_path = Path3D.new()
	var curve := Curve3D.new()
	curve.add_point(from + Vector3(0, 0.5, 0))
	curve.add_point(from + dir.normalized() * minf(1.2, _length * 0.3) + Vector3(0, h, 0))
	curve.add_point(to - dir.normalized() * minf(1.2, _length * 0.3) + Vector3(0, h, 0))
	curve.add_point(to + Vector3(0, 0.6, 0))
	_path.curve = curve
	add_child(_path)
	# Belt: a dark strip on posts along the raised part of the path.
	var K := MeshKit
	var parts: Array = []
	var a := curve.get_point_position(1)
	var b := curve.get_point_position(2)
	var mid := (a + b) * 0.5
	var yaw := rad_to_deg(atan2(dir.x, dir.z))
	var run := a.distance_to(b)
	parts.append(K.box(Vector3(0.5, 0.08, run), mid - Vector3(0, 0.1, 0), Models.GREY_D, Vector3(0, yaw, 0)))
	parts.append(K.box(Vector3(0.62, 0.05, run), mid - Vector3(0, 0.16, 0), Models.WOOD_D, Vector3(0, yaw, 0)))
	var posts := maxi(2, int(run / 3.0) + 1)
	for i in posts:
		var p := a.lerp(b, float(i) / (posts - 1))
		parts.append(K.box(Vector3(0.14, h - 0.15, 0.14), Vector3(p.x, (h - 0.15) * 0.5, p.z), Models.WOOD_D))
	for end: Array in [[curve.get_point_position(0), a], [b, curve.get_point_position(3)]]:
		var e0: Vector3 = end[0]
		var e1: Vector3 = end[1]
		var seg := e1 - e0
		var pitch := -rad_to_deg(atan2(seg.y, Vector2(seg.x, seg.z).length()))
		parts.append(K.box(Vector3(0.5, 0.08, seg.length()), (e0 + e1) * 0.5 - Vector3(0, 0.1, 0), Models.GREY_D, Vector3(pitch, yaw, 0)))
	var mi := K.instance(parts)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	Tappable.attach(self, Vector3(1.2, 1.6, 1.2), _info, mid - Vector3(0, mid.y, 0))


func interval() -> float:
	return data.base_interval_s * GameState.get_stat("conveyor_interval") / float(Config.BASE_STATS["conveyor_interval"])


func _process(delta: float) -> void:
	if not _resolve():
		return
	_timer += delta
	if _timer < interval():
		return
	if not (_src.is_visible_in_tree() and _dst.is_visible_in_tree()):
		_timer = interval()
		return
	if _src.count(data.item_id) <= 0 or _dst.space_for(data.item_id) - _in_flight <= 0:
		_timer = interval()
		return
	_timer = 0.0
	_src.pop_id(data.item_id)
	_in_flight += 1
	var it := Pool.get_item(data.item_id)
	add_child(it)
	it.global_position = _path.curve.get_point_position(0)
	var total := _path.curve.get_baked_length()
	var tw := it.create_tween()
	tw.tween_method(func(d: float) -> void: it.global_position = _path.curve.sample_baked(d), 0.0, total, clampf(_length / 4.0, 1.0, 8.0))
	tw.tween_callback(_arrive.bind(it))


func _arrive(it: Item) -> void:
	_in_flight -= 1
	var from := it.global_position
	Pool.release(it)
	if _dst.has_space_for(data.item_id):
		_dst.push(data.item_id, from, true)
	elif _src.has_space_for(data.item_id):
		_src.push(data.item_id)


func _info() -> Dictionary:
	return {"title": data.display_name, "icon": UiKit.item_icon(data.item_id), "description": data.description,
		"rows": [
			Tappable.row("Carries", Tappable.item_name(data.item_id)),
			Tappable.row("Speed", "1 every %s" % Tappable.seconds(interval())),
			Tappable.row("Riding now", _in_flight),
		]}
