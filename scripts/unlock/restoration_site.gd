class_name RestorationSite
extends Node3D
## A run-down building rebuilt stage by stage. Every stage asks for materials,
## money and/or hearts, exactly like a build site. The building grows piece by
## piece while the stage fills. Progress lives in GameState.restoration.
##
## Play-test 20: there is no rubble to clear first (that was stage 0: stand on
## the pad for three seconds and the ruin was gone). The ruin is the
## foundation: it stays, and the new building goes up on it. Its stones are
## taken down from the top as the new walls take their place.

@export var data: RestorationData
## Size of the dashed pad the player stands on (local X/Z).
@export var pad_size: Vector2 = Vector2(3.0, 2.2)
## Pad centre relative to the building.
@export var pad_offset: Vector3 = Vector3(0, 0, 3.0)
## False for things the player walks on or through (the bridge).
@export var solid: bool = true
## Play-test 3: a model that stands here from the start instead of a grey ruin
## (the Farmhouse starts as a small lived-in cottage). The restoration builds
## around it; it goes once the building is finished. Stage 0 then clears a
## tidy pile of old boards and stones beside it.
@export var start_model: String = ""
## Play-test 5: before the work starts only a neat pile of boards and stones
## waits there (the Farmhouse is lived in: no grey ruin beside it).
@export var tidy_start: bool = false

var sink: SinkContainer

var _ruin: Node3D             # holds the ruin, cut into courses (the lowest first)
var _ruin_gone: int = 0       # courses the new walls have taken the place of
var _start: Node3D
var _built: Node3D            # finished stages + pieces of the current one
var _pieces: Array = []       # per stage: Array of part lists
var _shown: int = 0
var _pad: Node3D
## Play-test 10: the progress bar along the pad's border.
var border: PadBorder
## Play-test 15: the pad's tile (PadTile).
var tile: PadTile
var _area: Area3D
var _tag: Node3D
var _badges: Dictionary = {}  # key -> Badge
var _sign: Label3D
var _body: StaticBody3D
var _stand: float = 0.0
var _pay: float = 0.0
var _heart_t: float = 0.0
var _bill_t: float = 0.0
var _god_t: float = 0.0
var _active: bool = false
var _done: bool = false


func _ready() -> void:
	add_to_group("restoration_sites")
	_done = GameState.restoration_done(data.id)
	_split_pieces()
	_built = Node3D.new()
	add_child(_built)
	if start_model != "":
		_start = MeshKit.model(start_model)
		_start.name = "StartLook"
		add_child(_start)
	_ruin = Node3D.new()
	_ruin.name = "Ruin"
	add_child(_ruin)
	# (its trodden floor apart: the first new part, the building's own floor,
	# is laid in its place)
	var stones: Array = []
	var floor_parts: Array = []
	for part: Dictionary in _ruin_parts():
		var flat: bool = int(part["t"]) == MeshKit.BOX and (part["size"] as Vector3).y <= 0.12 \
				and (part["size"] as Vector3).x * (part["size"] as Vector3).z >= 2.0
		(floor_parts if flat else stones).append(part)
	for course: Array in BuildLapse.courses(stones, RUIN_COURSES):
		var mi: Node3D = MeshKit.instance(course) if not course.is_empty() else Node3D.new()
		_ruin.add_child(mi)
	var ground: Node3D = MeshKit.instance(floor_parts) if not floor_parts.is_empty() else Node3D.new()
	ground.name = "Floor"
	_ruin.add_child(ground)
	var aabb := MeshKit.build(Models.parts(data.model), "model_" + data.model).get_aabb()
	_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(clampf(aabb.size.x, 1.0, 12.0), 2.0, clampf(aabb.size.z, 1.0, 12.0))
	shape.shape = box
	shape.position = Vector3(aabb.get_center().x, 1.0, aabb.get_center().z)
	_body_box = [box.size, shape.position]
	_body.add_child(shape)
	add_child(_body)
	if not solid:
		_body.collision_layer = 0
	_sign = UiKit.label3d(data.display_name, 46)
	_sign.position = Vector3(aabb.get_center().x, minf(aabb.size.y, 4.5) + 0.7, aabb.get_center().z)
	# (play-test 22: over the top of something tall and slim, such as the
	# Cruceiro's cross, not across it)
	if aabb.size.y > 5.0 and aabb.size.x < 4.0:
		_sign.position.y = aabb.size.y + 0.55
	add_child(_sign)
	_build_pad()
	Tappable.attach(self, Vector3(maxf(aabb.size.x, 2.0), 2.4, maxf(aabb.size.z, 2.0)), _info, Vector3(aabb.get_center().x, 0, aabb.get_center().z))
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh())
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_badges())
	_rebuild_visuals()
	_refresh()


# ---------------------------------------------------------------- state
func state() -> Dictionary:
	return GameState.restoration_state(data.id)


## 1 for the first stage (0 in a farm from before play-test 20 counts as 1).
func stage() -> int:
	return maxi(1, int(state()["stage"]))


func total_stages() -> int:
	return data.stages.size()


func is_active() -> bool:
	return _active and not _done


func current() -> Dictionary:
	var s := stage()
	return data.stages[s - 1] if s >= 1 and s <= data.stages.size() else {}


func needs(item_id: StringName) -> int:
	if not is_active():
		return 0
	var mats: Dictionary = current().get("materials", {})
	return maxi(0, int(mats.get(String(item_id), 0)) - int((state()["mats"] as Dictionary).get(String(item_id), 0)))


## Items the current stage still needs: item_id (StringName) -> count.
func needed_items() -> Dictionary:
	var out := {}
	if not is_active():
		return out
	for key in current().get("materials", {}):
		var n := needs(StringName(key))
		if n > 0:
			out[StringName(key)] = n
	return out


func money_left() -> int:
	return maxi(0, int(current().get("money", 0)) - int(state()["money"]))


func hearts_left() -> int:
	return maxi(0, int(current().get("hearts", 0)) - int(state()["hearts"]))


## 0..1 progress of the current stage (average over its requirements).
func stage_progress() -> float:
	var c := current()
	var parts: Array = []
	if int(c.get("money", 0)) > 0:
		parts.append(float(state()["money"]) / int(c["money"]))
	if int(c.get("hearts", 0)) > 0:
		parts.append(float(state()["hearts"]) / int(c["hearts"]))
	var mats: Dictionary = c.get("materials", {})
	for key in mats:
		parts.append(float((state()["mats"] as Dictionary).get(key, 0)) / int(mats[key]))
	if parts.is_empty():
		return 1.0
	var sum := 0.0
	for p: float in parts:
		sum += clampf(p, 0.0, 1.0)
	return sum / parts.size()


## 0..1 over the whole restoration (the stages count the same).
func overall_progress() -> float:
	if _done:
		return 1.0
	var n := maxi(1, data.stages.size())
	return clampf((stage() - 1 + stage_progress()) / n, 0.0, 1.0)


# ---------------------------------------------------------------- visuals
## How many courses the ruin is cut into, and the share of the whole
## restoration by which the new walls have taken the place of all of them.
const RUIN_COURSES := 6
const RUIN_GONE_AT := 0.45


## The ruin is the foundation: the building goes up on it. Its stones are
## taken down from the top as the work goes on (the standing corner first),
## and its footing in the grass is the last to go, when the new floor and
## walls stand in its place. (Taken from below, the rest hung in the air.)
func _absorb_ruin(animate: bool) -> void:
	var want := int(floor(clampf(overall_progress() / RUIN_GONE_AT, 0.0, 1.0) * RUIN_COURSES + 0.0001)) if not _done else RUIN_COURSES
	# Its floor goes when the first new part is laid.
	var first: Array = _pieces[0] if not _pieces.is_empty() else []
	var started := _done or stage() > 1 or int(floor(stage_progress() * first.size() + 0.0001)) > 0
	(_ruin.get_node("Floor") as Node3D).visible = not started
	for i in RUIN_COURSES:
		var course := _ruin.get_child(i) as Node3D
		var gone := i >= RUIN_COURSES - want
		if gone == (not course.visible):
			continue
		if gone and animate and is_inside_tree():
			var tw := course.create_tween()
			tw.tween_property(course, "scale", Vector3(1.0, 0.02, 1.0), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void:
				course.visible = false
				course.scale = Vector3.ONE)
		else:
			course.visible = not gone
			course.scale = Vector3.ONE
	_ruin_gone = want


## True while any of the ruin still shows.
func ruin_shown() -> bool:
	return _ruin_gone < RUIN_COURSES
## Splits the finished model into per-stage piece lists, bottom to top.
func _split_pieces() -> void:
	var parts: Array = Models.parts(data.model).duplicate()
	# From the ground up; of what stands on the same level, the biggest first
	# (play-test 20: the floor and the posts, then the tufts and trimmings:
	# the first things paid for show among the stones of the ruin).
	parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ba := snappedf(BuildLapse.bottom(a), 0.1)
		var bb := snappedf(BuildLapse.bottom(b), 0.1)
		if not is_equal_approx(ba, bb):
			return ba < bb
		var ka := BuildLapse.bulk(a)
		var kb := BuildLapse.bulk(b)
		if not is_equal_approx(ka, kb):
			return ka > kb
		return (a["p"] as Vector3).x < (b["p"] as Vector3).x)
	var total := 0
	for st: Dictionary in data.stages:
		total += maxi(1, int(st.get("piece_count", 8)))
	var cursor := 0.0
	var per := float(parts.size()) / maxf(total, 1.0)
	_pieces.clear()
	for st: Dictionary in data.stages:
		var stage_pieces: Array = []
		for i in maxi(1, int(st.get("piece_count", 8))):
			var from := int(round(cursor))
			cursor += per
			var to := mini(int(round(cursor)), parts.size())
			if to > from:
				stage_pieces.append(parts.slice(from, to))
		_pieces.append(stage_pieces)


## The restorations that start as a stone ruin, and its plan. (Not the Old
## Barn: it is the farm's wooden building, and so is what is left of it.)
## (Play-test 22: "windmill" is the Cruceiro; a cross leaves no walls, only its
## steps and what fell from them.)
const STONE_RUINS := {"sawmill": "square", "kiln": "round", "windmill": "cross", "train_station": "square"}

## Grey, broken version of the building: its lowest parts plus some rubble.
## With a start model: only a neat pile of old boards and stones beside it.
func _ruin_parts() -> Array:
	if start_model != "" or tidy_start:
		var tidy: Array = []
		for i in 4:
			tidy.append(MeshKit.box(Vector3(1.3, 0.1, 0.24), Vector3(2.45, 0.06 + i * 0.1, 1.85 + (i % 2) * 0.05), Models.WOOD if i % 2 == 0 else Models.WOOD_L))
		for i in 3:
			tidy.append(MeshKit.box(Vector3(0.36, 0.26, 0.3), Vector3(2.2 + i * 0.4, 0.13, 2.35), Models.GREY if i % 2 == 0 else Models.GREY_L))
		tidy.append(MeshKit.box(Vector3(0.34, 0.24, 0.3), Vector3(2.4, 0.38, 2.35), Models.GREY_L))
		return tidy
	var src: Array = Models.parts(data.model)
	# Play-test 17: a building's ruin is a Galician one: broken walls of mossy
	# field stone, ivy up the corner that still stands, a fallen beam (it was
	# the lower half of the finished model painted grey). A tower's is round.
	if STONE_RUINS.has(String(data.id)) and not src.is_empty():
		var box := MeshKit.build(src, "model_" + data.model).get_aabb()
		var salt := hash(String(data.id)) % 71
		var hi := clampf(box.size.y * 0.5, 1.5, 2.4)
		if STONE_RUINS[String(data.id)] == "cross":
			return BuildingLook.cross_ruin(salt)
		if STONE_RUINS[String(data.id)] == "round":
			return BuildingLook.round_ruin(clampf(minf(box.size.x, box.size.z) * 0.5, 1.1, 2.2), hi, salt)
		return BuildingLook.ruin(_ruin_rect()[0], hi, salt)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(data.id))
	var top := 0.1
	for part: Dictionary in src:
		top = maxf(top, (part["p"] as Vector3).y)
	var out: Array = []
	var minp := Vector3(INF, 0, INF)
	var maxp := Vector3(-INF, 0, -INF)
	for part: Dictionary in src:
		var p: Vector3 = part["p"]
		minp = Vector3(minf(minp.x, p.x), 0, minf(minp.z, p.z))
		maxp = Vector3(maxf(maxp.x, p.x), 0, maxf(maxp.z, p.z))
		if p.y > top * 0.42 or rng.randf() < 0.25:
			continue
		var d := part.duplicate()
		var c: Color = d["c"]
		var g := c.get_luminance() * 0.75 + 0.12
		d["c"] = Color(g, g, g * 1.04)
		var r: Vector3 = d.get("r", Vector3.ZERO)
		d["r"] = r + Vector3(rng.randf_range(-7, 7), rng.randf_range(-5, 5), rng.randf_range(-7, 7))
		out.append(d)
	for i in 9:
		var pos := Vector3(rng.randf_range(minp.x - 0.4, maxp.x + 0.4), 0.12, rng.randf_range(minp.z - 0.4, maxp.z + 0.6))
		var col := [Models.GREY, Models.GREY_D, Models.WOOD_D, Color("6f8f4a")][i % 4] as Color
		if i % 4 == 3:
			out.append(MeshKit.sph(0.28, pos, col, Vector3(1.2, 0.7, 1.2)))
		else:
			out.append(MeshKit.box(Vector3(rng.randf_range(0.3, 0.8), 0.22, rng.randf_range(0.2, 0.5)), pos, col, Vector3(0, rng.randf_range(0, 180), rng.randf_range(-12, 12))))
	return out


func _rebuild_visuals() -> void:
	for c in _built.get_children():
		c.queue_free()
	_shown = 0
	if _start != null:
		_start.visible = not _done
	_absorb_ruin(false)
	if _done:
		if data.replaced_when_done:
			_set_body(false)
			_sign.visible = false
		else:
			_built.add_child(MeshKit.model(data.model))
			_custom_body()
		return
	var s := stage()
	# Finished stages as one mesh, the current stage piece by piece.
	var done_parts: Array = []
	for i in range(0, mini(s - 1, _pieces.size())):
		for piece: Array in _pieces[i]:
			done_parts.append_array(piece)
	if not done_parts.is_empty():
		_built.add_child(MeshKit.instance(done_parts))
	_reveal(false)


## Shows as many pieces of the current stage as its progress allows.
func _reveal(animate: bool) -> void:
	var s := stage()
	if s < 1 or s > _pieces.size():
		return
	_absorb_ruin(animate)
	var stage_pieces: Array = _pieces[s - 1]
	var want := int(floor(stage_progress() * stage_pieces.size() + 0.0001))
	while _shown < want and _shown < stage_pieces.size():
		var mi := MeshKit.instance(stage_pieces[_shown])
		_built.add_child(mi)
		if animate and is_inside_tree():
			mi.position.y = 1.4
			var tw := mi.create_tween()
			tw.tween_property(mi, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			AudioManager.play("thud", randf_range(0.8, 1.0), -5.0)
		_shown += 1
	_fit_body()
	_shape_body()


## Play-test 12: a finished building walked into (the Train Station) collides
## with its walls only, not with one box round it.
func _custom_body() -> void:
	add_to_group("raised_floors")
	var parts := ModelsV2.colliders(data.model)
	if parts.is_empty() or _body.has_meta("custom"):
		return
	_body.set_meta("custom", true)
	for c in _body.get_children():
		c.queue_free()
	for part: Array in parts:
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = part[0]
		shape.shape = b
		shape.transform = part[1]
		_body.add_child(shape)


## Play-test 12: the height of the finished building's floor under `world_pos`
## (-1 off it); the farmer walks on it (see Player).
func floor_height(world_pos: Vector3) -> float:
	if not _done or not is_visible_in_tree():
		return -1.0
	return ModelsV2.floor_height(data.model, to_local(world_pos))


## Play-test 22: what stops the farmer at a stone ruin with walls (the
## Sawmill's, the Train Station's). One box the size of the finished building
## stood there from the start: round the Station's ruin, whose doorway and
## floor lie open, it was an invisible wall, 10 m wide with the platform, that
## reached over most of the pad the works are paid on.
##  - untouched: the ruin's standing walls (it is walked into);
##  - being built, a building that is walked into when finished (the
##    Station): its walls, as when it is done;
##  - being built, any other: the one box.
var _body_mode: String = "box"
var _body_box: Array = []       # [size, middle] of the one box

func _shape_body() -> void:
	if _done or tidy_start or start_model != "" or _body.has_meta("custom") or _body_box.is_empty():
		return
	if String(STONE_RUINS.get(String(data.id), "")) != "square":
		return
	var first: Array = _pieces[0] if not _pieces.is_empty() else []
	var started := stage() > 1 or int(floor(stage_progress() * first.size() + 0.0001)) > 0
	var walls: Array = ModelsV2.colliders(data.model)
	var mode := "ruin" if not started else ("walls" if not walls.is_empty() else "box")
	if mode == _body_mode:
		return
	_body_mode = mode
	var shapes: Array = []
	match mode:
		"ruin":
			var r := _ruin_rect()
			for b: Array in BuildingLook.ruin_blocks(r[0], Vector2(-1, -1), r[1], 0.5, r[2]):
				shapes.append([b[0], Transform3D(Basis(), b[1])])
		"walls":
			shapes = walls
		_:
			shapes = [[_body_box[0], Transform3D(Basis(), _body_box[1])]]
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	for part: Array in shapes:
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = part[0]
		shape.shape = b
		shape.transform = part[1]
		_body.add_child(shape)
	if is_inside_tree():
		get_tree().call_group("main", "rebake_navigation")


## The footprint, the height and the salt of a square stone ruin (see _ruin_parts).
func _ruin_rect() -> Array:
	var box := MeshKit.build(Models.parts(data.model), "model_" + data.model).get_aabb()
	var w := clampf(box.size.x, 2.4, 7.0)
	var d := clampf(box.size.z, 2.4, 5.5)
	var c := box.get_center()
	return [Rect2(c.x - w * 0.5, c.z - d * 0.5, w, d), clampf(box.size.y * 0.5, 1.5, 2.4), hash(String(data.id)) % 71]


func _set_body(on: bool) -> void:
	var layer := 1 if on and solid else 0
	# Main hides and shows gated nodes by saving and restoring their layers:
	# keep that copy in step, or a restored site's body would come back.
	if _body.has_meta("orig_layer"):
		_body.set_meta("orig_layer", layer)
		if not is_visible_in_tree():
			return      # hidden: the body comes back with the site
	_body.collision_layer = layer


## Works that start as a pile of boards (the Farmhouse's, in its garden) have
## nothing standing in them at first, and their body was the size of the
## finished works: an invisible wall beside the garden's bin. The body is
## off until the first piece is up, and then wraps only what stands.
var _nav_mark: Array = []       # what the navigation mesh was last baked with

func _fit_body() -> void:
	if _done or not tidy_start or start_model != "" or _body.has_meta("custom"):
		return
	var box := AABB()
	var any := false
	for c in _built.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or mi.is_queued_for_deletion():
			continue
		box = box.merge(mi.get_aabb()) if any else mi.get_aabb()
		any = true
	_set_body(any)
	var mark: Array = [false]
	if any:
		var shape := _body.get_child(0) as CollisionShape3D
		(shape.shape as BoxShape3D).size = Vector3(maxf(box.size.x, 0.4), 2.0, maxf(box.size.z, 0.4))
		shape.position = Vector3(box.get_center().x, 1.0, box.get_center().z)
		mark = [true, (shape.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.25), shape.position.snapped(Vector3.ONE * 0.25)]
	# Play-test 22: the paths know about it. The body grew with the works and
	# the navigation mesh was never baked again: workers (and the pacing bot)
	# walked into the first walls of the Farmhouse and stood there.
	if mark != _nav_mark:
		var first := _nav_mark.is_empty()
		_nav_mark = mark
		if is_inside_tree() and not (first and not any):
			get_tree().call_group("main", "rebake_navigation")


func _build_pad() -> void:
	_pad = Node3D.new()
	_pad.position = pad_offset
	add_child(_pad)
	# Play-test 15: a building site's tile, with the project on it.
	tile = PadTile.make(pad_size, "site")
	_pad.add_child(tile)
	border = PadBorder.make(PadTile.STANDARD)
	border.name = "Border"
	_pad.add_child(border)
	tile.border = border
	var icon_path := "res://art/icons/restore_%s.png" % String(data.id)
	tile.set_icon(load(icon_path) if ResourceLoader.exists(icon_path) else UiKit.item_icon(&"plank"))
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(pad_size.x, 2.0, pad_size.y)
	shape.shape = box
	shape.position.y = 1.0
	_area.add_child(shape)
	_pad.add_child(_area)
	sink = SinkContainer.new()
	sink.name = "Sink"
	sink.need_fn = needs
	sink.receive_fn = _receive
	sink.fly_offset = -pad_offset + Vector3(0, 1.2, 0)
	sink.access_offset = Vector3.ZERO
	_pad.add_child(sink)
	sink.add_child(TransferZone.create(sink, TransferZone.Mode.GIVE, Vector3(pad_size.x, 2.0, pad_size.y), false))
	_tag = Node3D.new()
	_tag.position.y = 1.9
	_pad.add_child(_tag)


func _refresh() -> void:
	var was_done := _done
	_done = GameState.restoration_done(data.id)
	# Finished from outside the site (god mode, the tests): show the result.
	if _done and not was_done:
		_rebuild_visuals()
	var was := _active
	_active = GameState.restoration_available(data) and not _done
	_pad.visible = _active
	_pad.process_mode = Node.PROCESS_MODE_INHERIT if _active else Node.PROCESS_MODE_DISABLED
	_area.monitoring = _active
	_sign.modulate = Color(1, 1, 1, 1.0 if _active else 0.55)
	if _done:
		_sign.visible = not data.replaced_when_done
		_sign.modulate = Color(1, 1, 1, 0.0)
	if was != _active or _badges.is_empty():
		_rebuild_badges()
	_refresh_badges()


func _rebuild_badges() -> void:
	for c in _tag.get_children():
		c.queue_free()
	_badges.clear()
	if not _active:
		return
	var entries: Array = []      # [key, icon]
	var c := current()
	for key in c.get("materials", {}):
		entries.append([String(key), UiKit.item_icon(StringName(key))])
	if int(c.get("hearts", 0)) > 0:
		entries.append(["#hearts", UiKit.item_icon(&"heart")])
	# (play-test 16: the money left is printed on the pad's tile)
	for i in entries.size():
		var badge := Badge.new()
		badge.set_icon(entries[i][1])
		badge.set_pixel_offset(Vector2(0, i * 58.0))
		_tag.add_child(badge)
		_badges[entries[i][0]] = badge
	var title := UiKit.label3d("Stage %d/%d" % [stage(), total_stages()], 34)
	title.name = "StageTitle"
	# Just above the top badge (play-test 3: small badges, see Badge).
	title.offset = Vector2(0, entries.size() * 58.0 - 58.0 + 25.0 + Badge.LIFT / 0.006 + 23.0)
	_tag.add_child(title)


func _refresh_badges() -> void:
	if not _active or _badges.is_empty():
		return
	if tile != null:
		if money_left() > 0:
			tile.set_caption(GameState.format_money(money_left()), UiKit.TEXT_DARK, UiKit.item_icon(&"cash"))
		else:
			tile.set_caption("")
	var c := current()
	for key: String in _badges:
		var badge: Badge = _badges[key]
		match key:
			"#money":
				badge.set_text(GameState.format_money(money_left()))
			"#hearts":
				badge.set_text("%d/%d" % [int(state()["hearts"]), int(c["hearts"])])
			_:
				var need := int((c["materials"] as Dictionary)[key])
				badge.set_text("%d/%d" % [mini(int((state()["mats"] as Dictionary).get(key, 0)), need), need])


# ---------------------------------------------------------------- progress
func _receive(item_id: StringName) -> void:
	var mats: Dictionary = state()["mats"]
	mats[String(item_id)] = int(mats.get(String(item_id), 0)) + 1
	_after_progress()


func _after_progress() -> void:
	_refresh_badges()
	_reveal(true)
	EventBus.restoration_changed.emit(data.id)
	if _stage_complete():
		_advance()


func _stage_complete() -> bool:
	return money_left() <= 0 and hearts_left() <= 0 and needed_items().is_empty()


func _advance() -> void:
	var st := state()
	st["stage"] = stage() + 1
	st["money"] = 0
	st["hearts"] = 0
	st["mats"] = {}
	_stand = 0.0
	Fx.dust(global_position + Vector3(0, 0.5, 0))
	if int(st["stage"]) > data.stages.size():
		_finish()
		return
	AudioManager.play("kaching", 0.9, -6.0)
	_rebuild_visuals()
	_rebuild_badges()
	_refresh_badges()
	EventBus.restoration_changed.emit(data.id)
	SaveManager.save_game()


func _finish() -> void:
	_done = true
	_active = false
	Fx.confetti(global_position + Vector3(0, 1.0, 0))
	AudioManager.play("fanfare", 1.0, -2.0)
	AudioManager.haptic(40)
	EventBus.banner.emit("%s restored!" % data.display_name)
	EventBus.camera_focus.emit(global_position, true)
	_rebuild_visuals()
	if not data.replaced_when_done:
		var m := _built.get_child(_built.get_child_count() - 1) as Node3D
		m.scale = Vector3(1.0, 0.85, 1.0)
		var tw := m.create_tween()
		tw.tween_property(m, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	GameState.complete_restoration(data.id)


## Debug / tests: instantly completes the current stage.
func finish_stage() -> void:
	if _done or not GameState.restoration_available(data):
		return
	_active = true
	var c := current()
	var st := state()
	st["money"] = int(c.get("money", 0))
	st["hearts"] = int(c.get("hearts", 0))
	st["mats"] = (c.get("materials", {}) as Dictionary).duplicate()
	_advance()
	_refresh()


## Play-test 3: with "Pad labels" off the stage title shows only near the farmer.
func _process(_delta: float) -> void:
	if _tag == null:
		return
	var title := _tag.get_node_or_null("StageTitle") as Label3D
	if title != null:
		title.visible = Badge.label_shown(_tag.global_position)


func _physics_process(delta: float) -> void:
	if not is_active():
		if border != null:
			border.show_state(false, false, 0.0)
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand = 0.0
		_pay = 0.0
		border.show_state(false, false, 0.0)
		return
	border.show_state(true, _stand >= Config.UNLOCK_STAND_DELAY, stage_progress())
	if _stand < Config.UNLOCK_STAND_DELAY:
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand += delta
		return
	var changed := false
	if money_left() > 0 and GameState.money > 0:
		var rate := maxf(int(current()["money"]) / Config.UNLOCK_DRAIN_SECONDS, Config.UNLOCK_MIN_DRAIN_RATE)
		_pay += rate * delta
		var amount := mini(int(_pay), mini(GameState.money, money_left()))
		if amount > 0:
			_pay -= amount
			state()["money"] = int(state()["money"]) + amount
			GameState.add_money(-amount)
			changed = true
			_bill_t -= delta
			if _bill_t <= 0.0:
				_bill_t = 0.07
				Fx.fly_item(Pool.CASH, player.global_position + Vector3(0, 1.1, 0), _pad.global_position + Vector3(0, 0.25, 0))
				AudioManager.play("cash", 1.3, -10.0)
	# God mode: the materials still missing come out of thin air (stack items go
	# in through the drop zone as usual).
	if GameState.is_god_mode():
		_god_t += delta
		var guard := 0
		var at_stage := stage()
		while _god_t >= Config.GOD_MODE_DROP_INTERVAL and guard < 32:
			guard += 1
			var missing := needed_items()
			if missing.is_empty() or _done or stage() != at_stage:
				_god_t = 0.0
				break
			_god_t -= Config.GOD_MODE_DROP_INTERVAL
			sink.push(missing.keys()[0], player.global_position + Vector3(0, 1.4, 0))
		if _done or stage() != at_stage:
			return
	if hearts_left() > 0 and GameState.hearts > 0:
		_heart_t += delta
		if _heart_t >= 0.15:
			_heart_t = 0.0
			state()["hearts"] = int(state()["hearts"]) + 1
			GameState.add_hearts(-1)
			AudioManager.play("pop", 1.5, -6.0)
			changed = true
	if changed:
		_after_progress()


func _info() -> Dictionary:
	var rows: Array = []
	if _done:
		rows.append(Tappable.row("Status", "Restored"))
	elif not GameState.restoration_available(data):
		rows.append(Tappable.row("Status", "Not ready yet"))
		for p in data.prerequisites:
			if not GameState.is_unlocked(p):
				rows.append(Tappable.row("Needs first", _unlock_name(p)))
	else:
		rows.append(Tappable.row("Stage", "%d of %d" % [stage(), total_stages()]))
		var c := current()
		var mats: Dictionary = c.get("materials", {})
		for key in mats:
			rows.append(Tappable.bar(Tappable.item_name(StringName(key)), int((state()["mats"] as Dictionary).get(key, 0)), int(mats[key]), UiKit.item_icon(StringName(key))))
		if int(c.get("hearts", 0)) > 0:
			rows.append(Tappable.bar("Hearts", int(state()["hearts"]), int(c["hearts"]), UiKit.item_icon(&"heart")))
		if int(c.get("money", 0)) > 0:
			rows.append(Tappable.bar("Money", int(state()["money"]), int(c["money"]), UiKit.item_icon(&"cash")))
	rows.append(Tappable.row("When finished", data.effect_text))
	var icon_path := "res://art/icons/restore_%s.png" % data.id
	return {"title": data.display_name, "icon": load(icon_path) if ResourceLoader.exists(icon_path) else null,
		"description": data.description, "rows": rows}


static func _unlock_name(id: StringName) -> String:
	var u: UnlockData = GameState.unlocks.get(id)
	if u != null:
		return u.display_name
	var s := String(id)
	if s.begins_with("restore_"):
		var r: RestorationData = GameState.restorations.get(StringName(s.trim_prefix("restore_")))
		if r != null:
			return r.display_name + " restored"
	return s.capitalize()
