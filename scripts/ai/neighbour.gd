class_name Neighbour
extends Node3D
## Play-test 23: the neighbour, on the fields that are still his. He walks
## between a field's points (Land.parcels[..]["walk"]), hoes a little at each,
## and walks on to another of his fields after a while: across his own land
## where it joins, and where the farm lies between two of them he hops his
## fence and takes the road past the stand ("he becomes small and disappears.
## That should not happen").
##
## Mover marcos is hide and seek with him ("fun like a play and catch game"):
## he sees what is in front of him, in the wedge drawn on the ground. A push
## he looks at for NOTICE seconds is caught: an angry speech bubble, a fine,
## and he runs to his marco. After that he is alert for a while ("the
## neighbour should be alert after he catches you the first time. Then after
## some time he relaxes"): quicker, seeing further and wider, walking up and
## down by the marco he caught the farmer at. Then he goes back to his hoe.

const SPEED := 1.5
const ALERT_SPEED := 2.3
const RUN := 4.2
## How far and how wide he sees: metres, and the half angle of the wedge.
const SIGHT := 10.0
const ALERT_SIGHT := 13.0
const HALF_CONE := deg_to_rad(50.0)
const ALERT_HALF_CONE := deg_to_rad(75.0)
## This close he hears it, whichever way he looks.
const NEAR := 2.2
## Seconds of looking at a push before he is sure of it.
const NOTICE := 0.6
const ALERT_NOTICE := 0.35
## Seconds he stays alert after a catch; each catch while alert adds more.
const ALERT_TIME := 120.0
const ALERT_MORE := 60.0
const ALERT_MAX := 240.0
## Seconds he stays on one field.
const STAY := Vector2(35.0, 60.0)
const PAUSE := Vector2(3.0, 7.0)
const ALERT_PAUSE := Vector2(1.4, 2.6)
## The chance, on each visit to a field with a moved marco, that he sees it.
const FIND_CHANCE := 0.25
## Where he stands to look after a marco: this far into his field from it.
const GUARD := 2.0
const HOP := 0.75
## The verge he walks along, south of the fields' road fence.
const VERGE := 0.8
const CONE_Y := 0.09

## What he shouts (Galician, like the fields' names: not translated).
const ANGRY := ["Eh! O meu marco!", "Ladrón de leiras!", "Que te vin, larpeiro!", "Iso é meu dende o meu avó!",
	"Deixa o marco quedo!", "Vou chamar ó alcalde!", "Hei de pór un can!"]
const ANGRY_AGAIN := ["Arre demo! Outra vez?", "Outra vez ti?!", "Xa che dixen que non!"]
const FOUND := ["Quen moveu isto?!", "Isto non estaba aquí..."]
const BACK := ["Así! No seu sitio.", "E que non se mova!"]
const CALM := ["Bah...", "Será mellor ir sachar.", "Ai, que canseira."]

var land: Land
var model: CharacterRig
var bubble: SpeechBubble
var parcel: StringName = &""
var velocity: Vector3 = Vector3.ZERO
## Seconds of alertness left (0: he is at his work).
var alert_left: float = 0.0
var rng := RandomNumberGenerator.new()

var _points: Array = []
var _index: int = 0
var _step: int = 1
var _way: Array = []            # [[Vector3 point, bool hop over a fence], ...]
var _from: Vector3              # where the stretch being walked began
var _pause: float = 0.0
var _stay: float = 0.0
var _checked: bool = false
var _errand: StringName = &""   # the field whose marco he is going to look at
var _guard: StringName = &""    # the field he caught the farmer at
var _at_guard: bool = false
var _react: float = 0.0         # seconds left of jumping up and down
var _react_at: Vector3
var _notice: float = 0.0
var _noticed_frame: int = -1
var _shout: float = 0.0
var _caught_before: bool = false
var _gone: bool = false
var _look: float = 0.0          # where he looks while he stands (yaw)
var _scan: bool = false
var _scan_t: float = 0.0
var _placed: bool = false
var _mark: Label3D
var _cone: MeshInstance3D
var _cone_alert: bool = false


func _ready() -> void:
	add_to_group("neighbour")
	model = CharacterRig.new()
	add_child(model)
	var look := AppearanceData.preset(5)
	model.apply(look, load("res://characters/outfits/gardener.tres") as OutfitData)
	_mark = UiKit.label3d("!", 120)
	_mark.position.y = 2.5
	_mark.visible = false
	add_child(_mark)
	bubble = SpeechBubble.over(self, 2.75)
	_cone = MeshInstance3D.new()
	_cone.name = "Sight"
	_cone.position.y = CONE_Y
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cone)
	_draw_cone()
	rng.randomize()
	visible = false


# ------------------------------------------------------------------ what he sees
func is_alert() -> bool:
	return alert_left > 0.0


func sight() -> float:
	return ALERT_SIGHT if is_alert() else SIGHT


func half_cone() -> float:
	return ALERT_HALF_CONE if is_alert() else HALF_CONE


## The way he faces, on the ground.
func facing() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


## True when he is about on his fields (not gone home).
func present() -> bool:
	return visible and not _gone and parcel != &""


## He sees what happens at `at`: in front of him and near enough.
func sees(at: Vector3) -> bool:
	if not present() or _hopping():
		return false
	var to := Vector3(at.x - global_position.x, 0, at.z - global_position.z)
	var d := to.length()
	if d > sight():
		return false
	if d < NEAR:
		return true
	return facing().angle_to(to / d) <= half_cone()


## Called every frame of a push at `at`: true once he has looked at it long
## enough to be sure (the "?" over his head grows into a "!").
func notice(at: Vector3, delta: float) -> bool:
	_noticed_frame = Engine.get_physics_frames()
	if not sees(at):
		_notice = maxf(0.0, _notice - delta * 1.5)
		return false
	_notice += delta / (ALERT_NOTICE if is_alert() else NOTICE)
	if _notice < 1.0:
		return false
	_notice = 0.0
	return true


## How sure he is of what he sees, 0..1.
func noticing() -> float:
	return _notice


## He has caught the farmer pushing the marco of field `id`, at `at`.
func catch_at(id: StringName, at: Vector3) -> void:
	var lines: Array = ANGRY_AGAIN if _caught_before and rng.randf() < 0.6 else ANGRY
	_caught_before = true
	say(lines[rng.randi_range(0, lines.size() - 1)], 3.2, true)
	alert_left = minf(ALERT_MAX, alert_left + ALERT_MORE) if is_alert() else ALERT_TIME
	_guard = id
	_errand = id
	_way.clear()
	_pause = 0.0
	_react = 1.3
	_react_at = at
	_shout = 1.6
	_scan = false
	model.stop_action()
	model.express(&"strained", 4.0)
	_draw_cone()


func say(text: String, seconds: float = 3.0, angry: bool = false) -> void:
	bubble.say(text, seconds, angry)


func _pick(lines: Array) -> String:
	return lines[rng.randi_range(0, lines.size() - 1)]


## The wedge he sees, on the ground in front of him: straw-coloured at his
## work, red while he is alert.
func _draw_cone() -> void:
	_cone_alert = is_alert()
	var r := sight()
	var half := half_cone()
	var fill := Color(0.86, 0.22, 0.16, 0.1) if _cone_alert else Color(1.0, 0.93, 0.55, 0.1)
	var rim := Color(0.86, 0.22, 0.16, 0.5) if _cone_alert else Color(1.0, 0.95, 0.7, 0.45)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	var edge := 0.16
	# (no face of it lies on another: the flicker check looks at it too)
	var sliver := edge * 1.4 / r
	var angles: Array = [-half]
	for i in n + 1:
		angles.append(lerpf(-half + sliver, half - sliver, float(i) / n))
	angles.append(half)
	for i in angles.size() - 1:
		var pa := Vector3(sin(angles[i]), 0, cos(angles[i]))
		var pb := Vector3(sin(angles[i + 1]), 0, cos(angles[i + 1]))
		# A faint fill, a brighter line along the far edge (how far he sees)
		# and a brighter sliver down each side.
		var inner: Color = rim if i == 0 or i == angles.size() - 2 else fill
		for tri: Array in [[Vector3.ZERO, pb * (r - edge), pa * (r - edge), inner], [pa * (r - edge), pb * (r - edge), pb * r, rim], [pa * (r - edge), pb * r, pa * r, rim]]:
			for k in 3:
				st.set_color(tri[3])
				st.add_vertex(tri[k])
	_cone.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	_cone.material_override = m


# ------------------------------------------------------------------ his fields
## The fields he can be on: his own, the ones beside the farm first.
func _choices() -> Array:
	var near: Array = []
	var far: Array = []
	for id: StringName in land.parcels:
		var p: Dictionary = land.parcels[id]
		if Land.owns(id) or (p.get("walk", []) as Array).is_empty():
			continue
		if Land.owns(StringName(p.get("from", &""))):
			near.append(id)
		else:
			far.append(id)
	return near if not near.is_empty() else far


func _point(id: StringName, i: int) -> Vector3:
	var pts: Array = (land.parcels[id] as Dictionary).get("walk", [])
	var p: Vector2 = pts[clampi(i, 0, pts.size() - 1)]
	return Vector3(p.x, 0, p.y)


## Where he stands to look after the marco of field `id`.
func guard_point(id: StringName) -> Vector3:
	var place := land.marco_place(id)
	var post := (place[0] as Vector3) + (place[1] as Vector3) * GUARD
	# (beside his crops, where a plot lies behind the stone)
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) != 0:
		var free := NavigationServer3D.map_get_closest_point(map, post)
		if Vector2(free.x - post.x, free.z - post.z).length() < 3.0 and not Land.is_owned_at(free.x, free.z):
			post = Vector3(free.x, 0, free.z)
	return post


func _set_field(id: StringName) -> void:
	parcel = id
	_points = (land.parcels[id] as Dictionary).get("walk", [])
	_index = rng.randi_range(0, _points.size() - 1)
	_step = 1
	_stay = rng.randf_range(STAY.x, STAY.y)
	_checked = false
	_at_guard = false


## The first time: he is at his work when the farm is first seen.
func _place() -> bool:
	var options := _choices()
	if options.is_empty():
		return false
	_set_field(options[rng.randi_range(0, options.size() - 1)])
	position = _point(parcel, _index)
	rotation.y = rng.randf_range(-PI, PI)
	_look = rotation.y
	_pause = rng.randf_range(1.0, 3.0)
	visible = true
	return true


# ------------------------------------------------------------------ the way there
func _nav(from: Vector3, to: Vector3) -> PackedVector3Array:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(map, from, to, true)


func _reaches(path: PackedVector3Array, to: Vector3, slack: float = 1.2) -> bool:
	return not path.is_empty() and Vector2(path[-1].x - to.x, path[-1].z - to.z).length() <= slack


## A way over his own fields only: no step of it on the farm's land, on the
## road or out in the valley. (East of his last field the ground is open as
## far as the river, and a path from one of his fields to another was found
## round by the station, the road and the farm's own stand.)
func _own(path: PackedVector3Array) -> bool:
	for p in path:
		var lot := land.parcel_at(p.x, p.z)
		if lot == &"" or Land.owns(lot):
			return false
	return true


func _steps(path: PackedVector3Array) -> Array:
	var out: Array = []
	for p in path:
		out.append([Vector3(p.x, 0, p.z), false])
	return out


## The road's near edge: south of every field.
func _south() -> float:
	var z := -INF
	for id: StringName in land.parcels:
		z = maxf(z, land.bounds_of(id).end.y)
	return z


## A spot just inside the road fence of one of his fields that is walked to
## from `p` (or, `inward`, that `p` is walked to from). Vector3.INF: none.
func _frontage(p: Vector3, inward: bool) -> Vector3:
	var south := _south()
	var best := Vector3.INF
	for r in land.neighbour_rects():
		if absf(r.end.y - south) > 0.1 or r.size.x < 3.2:
			continue
		for x: float in [clampf(p.x, r.position.x + 1.5, r.end.x - 1.5), r.get_center().x]:
			var q := Vector3(x, 0, south - 0.9)
			if best != Vector3.INF and absf(q.x - p.x) >= absf(best.x - p.x):
				continue
			var path := _nav(q, p) if inward else _nav(p, q)
			if _reaches(path, p if inward else q, 0.9) and _own(path):
				best = q
	return best


## The way from where he stands to `to`: over his own land, or over his
## fence and along the road. Empty: there is none.
func _route(to: Vector3) -> Array:
	var from := Vector3(position.x, 0, position.z)
	var direct := _nav(from, to)
	if _reaches(direct, to) and _own(direct):
		return _steps(direct)
	var out_at := _frontage(from, false)
	var in_at := _frontage(to, true)
	if out_at == Vector3.INF or in_at == Vector3.INF:
		return []
	var road := _south() + VERGE
	var way := _steps(_nav(from, out_at))
	way.append([Vector3(out_at.x, 0, road), true])
	way.append([Vector3(in_at.x, 0, road), false])
	way.append([in_at, true])
	way.append_array(_steps(_nav(in_at, to)))
	return way


## His field was sold under his feet and no way leads off it: over the
## nearest fence onto land that is still his.
func _escape() -> Array:
	var from := Vector3(position.x, 0, position.z)
	var best := Vector3.INF
	for r in land.neighbour_rects():
		var inside := r.grow(-minf(1.0, minf(r.size.x, r.size.y) * 0.4))
		var q := Vector3(clampf(from.x, inside.position.x, inside.end.x), 0, clampf(from.z, inside.position.y, inside.end.y))
		if best == Vector3.INF or q.distance_to(from) < best.distance_to(from):
			best = q
	if best == Vector3.INF:
		return []
	# (straight there: the field he stands on was his a moment ago)
	var way: Array = []
	if from.distance_to(best) > 2.6:
		way.append([best + (from - best).normalized() * 2.0, false])
	way.append([best, true])
	return way


## Sets out for one of `fields` (the first that a way leads to).
func _head_for(fields: Array) -> bool:
	fields.shuffle()
	for id: StringName in fields:
		var pts: Array = (land.parcels[id] as Dictionary).get("walk", [])
		var i := rng.randi_range(0, pts.size() - 1)
		var way := _route(_point(id, i))
		if way.is_empty():
			continue
		_set_field(id)
		_index = i
		_go(way)
		return true
	return false


func _go(way: Array) -> void:
	_way = way
	_from = position
	_pause = 0.0
	_scan = false
	model.stop_action()


func _hopping() -> bool:
	return not _way.is_empty() and bool(_way[0][1])


## No field is left: he goes home, down the road and out of sight.
func _go_home() -> void:
	_gone = true
	parcel = &""
	_errand = &""
	alert_left = 0.0
	var from := Vector3(position.x, 0, position.z)
	var road := _south() + VERGE
	var way := _steps(_nav(from, Vector3(from.x, 0, road)))
	way.append([Vector3(from.x, 0, road), true])
	var west := INF
	for id: StringName in land.parcels:
		west = minf(west, land.bounds_of(id).position.x)
	# (as far as the widest view reaches, with the camera set far away too)
	way.append([Vector3(west - maxf(40.0, SpawnPlanner.worst_extent(Vector3(-1, 0, 0)) + Config.SPAWN_MARGIN + 2.0), 0, road), false])
	_go(way)


# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if land == null:
		return
	if not _placed:
		_placed = _place()
		if not _placed:
			return
	_marks(delta)
	_stay -= delta
	if not _gone and _choices().is_empty():
		_go_home()          # (the last of his fields was bought)
	if not _gone and parcel != &"" and Land.owns(parcel) and not _hopping():
		# (his field was bought: he does not finish his row, nor walk on to it)
		_way.clear()
		_pause = 0.0
	if alert_left > 0.0:
		alert_left = maxf(0.0, alert_left - delta)
		if alert_left == 0.0 and not _gone:
			_guard = &""
			say(_pick(CALM), 2.6)
	if _cone_alert != is_alert():
		_draw_cone()
	_cone.visible = not _gone and not _hopping()
	velocity = Vector3.ZERO
	if _react > 0.0:
		_react_step(delta)
		return
	if not _way.is_empty():
		_walk(delta)
		return
	if _gone:
		visible = false
		return
	if _pause > 0.0:
		_stand(delta)
		return
	_decide()
	model.animate(delta, 0.0)


## The "?" that grows while he looks at a push, the "!" when he is sure.
func _marks(delta: float) -> void:
	_shout = maxf(0.0, _shout - delta)
	if _noticed_frame < Engine.get_physics_frames() - 2:
		_notice = maxf(0.0, _notice - delta * 1.5)
	if _shout > 0.0:
		_mark.text = "!"
		_mark.modulate = Color("d9483b")
		_mark.scale = Vector3.ONE
		_mark.visible = not bubble.is_talking()
	elif _notice > 0.02:
		_mark.text = "?"
		_mark.modulate = Color("f2b93b")
		_mark.scale = Vector3.ONE * lerpf(0.55, 1.15, _notice)
		_mark.visible = true
	else:
		_mark.visible = false


## Caught at it: he turns to the farmer and jumps up and down.
func _react_step(delta: float) -> void:
	_react -= delta
	var to := _react_at - global_position
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, delta * 14.0))
	position.y = absf(sin(_react * TAU / 0.65)) * 0.32
	if _react <= 0.0:
		position.y = 0.0
	model.animate(delta, 0.0)


func _speed() -> float:
	if _errand != &"" and is_alert():
		return RUN
	return ALERT_SPEED if is_alert() else SPEED


func _walk(delta: float) -> void:
	var next: Vector3 = _way[0][0]
	var hop: bool = _way[0][1]
	var flat := Vector3(position.x, 0, position.z)
	var to := next - flat
	var d := to.length()
	var speed := _speed()
	var step := speed * delta
	if d <= step:
		position = next
		_way.remove_at(0)
		_from = position
		if _way.is_empty():
			_arrived()
		model.animate(delta, 1.0)
		return
	velocity = to / d * speed
	flat += velocity * delta
	var y := 0.0
	if hop:
		var whole := maxf(0.01, Vector2(next.x - _from.x, next.z - _from.z).length())
		y = sin(clampf(1.0 - (d - step) / whole, 0.0, 1.0) * PI) * HOP
	position = Vector3(flat.x, y, flat.z)
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, delta * 8.0))
	model.animate(delta, speed / SPEED)


func _arrived() -> void:
	_look = rotation.y
	if _gone:
		visible = false
		return
	if _errand != &"":
		# At his marco: back it goes, if it was moved.
		var id := _errand
		_errand = &""
		_at_guard = true
		_face_farm(id)
		if not Land.owns(id) and land.pushes(id) > 0:
			land.put_back(id)
			say(_pick(BACK), 2.6)
			model.play(&"hammer", false)
		_pause = 2.2
		_scan = true
		return
	if is_alert():
		_pause = rng.randf_range(ALERT_PAUSE.x, ALERT_PAUSE.y)
		_scan = true
		if _at_guard and _guard != &"" and land.parcels.has(_guard):
			_face_farm(_guard)
		return
	_pause = rng.randf_range(PAUSE.x, PAUSE.y)
	_scan = false
	if rng.randf() < 0.6:
		model.play(&"hoe", true, "prop_hoe")
	else:
		# (a look round, leaning on nothing)
		_look = rotation.y + rng.randf_range(-2.2, 2.2)


## He turns to look over marco `id` at the farm.
func _face_farm(id: StringName) -> void:
	var into: Vector3 = land.marco_place(id)[1]
	_look = atan2(-into.x, -into.z)


func _stand(delta: float) -> void:
	_pause -= delta
	var yaw := _look
	if _scan:
		# (alert: he looks from side to side)
		_scan_t += delta
		yaw += sin(_scan_t * 1.9) * 0.95
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * (5.0 if _scan else 3.0)))
	if _pause <= 0.0:
		model.stop_action()
		_scan = false
	model.animate(delta, 0.0)


## What next, standing with nothing to do.
func _decide() -> void:
	var fields := _choices()
	if fields.is_empty():
		_go_home()
		return
	var here := land.parcel_at(position.x, position.z)
	if Land.owns(parcel) or not land.parcels.has(parcel):
		# (his field was bought under his feet)
		_errand = &""
		if not _head_for(fields):
			var way := _escape()
			if way.is_empty():
				_go_home()
				return
			_go(way)
			var at: Vector3 = way[-1][0]
			var lot := land.parcel_at(at.x, at.z)
			if lot != &"" and not Land.owns(lot) and not ((land.parcels[lot] as Dictionary).get("walk", []) as Array).is_empty():
				_set_field(lot)
			else:
				_set_field(fields[0])
		return
	if _errand != &"":
		if Land.owns(_errand) or not _go_to(guard_point(_errand)):
			_errand = &""
		return
	if is_alert():
		_alert_round(fields)
		return
	# At his work. A marco of this field that was moved: now and then he sees it.
	if not _checked and here == parcel:
		_checked = true
		if land.pushes(parcel) > 0 and rng.randf() < FIND_CHANCE:
			say(_pick(FOUND), 2.8, true)
			alert_left = maxf(alert_left, ALERT_MORE)
			_guard = parcel
			_errand = parcel
			_pause = 1.0
			return
	if _stay <= 0.0 and fields.size() > 1:
		var others := fields.filter(func(id: StringName) -> bool: return id != parcel)
		if _head_for(others):
			return
		_stay = rng.randf_range(STAY.x, STAY.y)
	_next_point()


func _go_to(to: Vector3) -> bool:
	var way := _route(to)
	if way.is_empty():
		return false
	_go(way)
	return true


func _next_point() -> void:
	if _points.size() > 1:
		if _index + _step < 0 or _index + _step >= _points.size():
			_step = -_step
		_index += _step
	if not _go_to(_point(parcel, _index)):
		_pause = 2.0


## Alert: up and down between the marco he caught the farmer at and the
## nearest of the field's points, looking about at each end.
func _alert_round(fields: Array) -> void:
	var field := _guard
	if field == &"" or Land.owns(field) or not land.marco_open(field):
		field = &""
		for id: StringName in fields:
			if land.marco_open(id) and (field == &"" or id == parcel):
				field = id
	if field == &"":
		_next_point()
		return
	_guard = field
	if parcel != field and land.parcels.has(field) and not ((land.parcels[field] as Dictionary).get("walk", []) as Array).is_empty():
		_set_field(field)
	var post := guard_point(field)
	if _at_guard:
		_at_guard = false
		var best := -1
		for i in _points.size():
			if best < 0 or _point(parcel, i).distance_to(post) < _point(parcel, best).distance_to(post):
				best = i
		_index = maxi(best, 0)
		if not _go_to(_point(parcel, _index)):
			_pause = 1.5
	else:
		_at_guard = true
		if not _go_to(post):
			_pause = 1.5
