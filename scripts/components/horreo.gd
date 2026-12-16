class_name Horreo
extends ItemContainer
## A hórreo: the Galician granary that replaced the Storage Shed and the
## Warehouse. The farm can build several; each one holds a single kind of item
## (up to Config.HORREO_CAPACITY). Play-test 4: it stands like the other
## buildings, long axis north to south (local z), and is used from its long
## sides: the farmer pushes items in on the pad at the east side (local +x)
## and pulls them out on the pad at the west side (local -x). An empty hórreo
## takes any item, and from then on only that one until it is empty again.

## Pad centres, metres from the hórreo's centre across its long axis.
const PAD_OFFSET := 2.0
const PAD_SIZE := Vector3(1.1, 2.0, 1.8)
## Play-test 13: a new hórreo is a plain wooden one; the hórreos' upgrade
## rebuilds them all in granite (BuildingLook).
const LOOK_UPGRADES := ["horreo_capacity"]

var push_zone: TransferZone
var pull_zone: TransferZone

var _icons: Node3D
var _model: Node3D
var _look: int = -1


func _ready() -> void:
	add_to_group("storage")
	add_to_group("item_sources")
	show_items = false
	if save_id == "":
		save_id = String(name).to_snake_case()
	access_offset = Vector3(PAD_OFFSET, 0, 0)
	_build_model()
	EventBus.upgrade_bought.connect(func(_id: StringName, _lv: int) -> void:
		var was := _look
		_build_model()
		if _look != was:
			# (play-test 20: the new look goes up on the old one)
			rise(BuildingLook.parts_of("horreo", was)))
	EventBus.pads_changed.connect(_build_model)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 2.3, 2.5)
	shape.shape = box
	shape.position.y = 1.2
	body.add_child(shape)
	add_child(body)
	# East side: walk on to store what you carry. Walking past hands over nothing.
	push_zone = TransferZone.create(self, TransferZone.Mode.GIVE, PAD_SIZE)
	push_zone.name = "PushPad"
	push_zone.pass_through = false
	push_zone.position = Vector3(PAD_OFFSET, 0, 0)
	add_child(push_zone)
	# West side: walk on to fill your stack from the hórreo.
	pull_zone = TransferZone.create(self, TransferZone.Mode.TAKE, PAD_SIZE)
	pull_zone.name = "PullPad"
	pull_zone.position = Vector3(-PAD_OFFSET, 0, 0)
	add_child(pull_zone)
	# Both arrows point west (-x): into the hórreo on the push pad, away from
	# it on the pull pad.
	for side: float in [1.0, -1.0]:
		var arrow := MeshKit.instance(_arrow_parts(0.0), "horreo_arrow")
		arrow.position = Vector3(side * PAD_OFFSET, 0, 0)
		arrow.rotation.y = -PI * 0.5
		add_child(arrow)
	_icons = Node3D.new()
	_icons.position.y = 3.4
	add_child(_icons)
	Tappable.attach(self, Vector3(2.0, 3.0, 2.8), _info)
	super._ready()
	_on_changed()


## A flat arrow on a pad, pointing along local +z (the caller turns it).
static func _arrow_parts(z: float) -> Array:
	var col := Color("8a6a45")
	return [MeshKit.box(Vector3(0.16, 0.02, 0.42), Vector3(0, 0.035, z - 0.14), col),
		MeshKit.prism(Vector3(0.5, 0.34, 0.02), Vector3(0, 0.035, z + 0.23), col, Vector3(90, 0, 0))]


# ---------------------------------------------------------------- container rules
func get_capacity() -> int:
	return int(GameState.get_stat("horreo_capacity"))


## The item this hórreo holds (&"" while it is empty and takes anything).
func item_id() -> StringName:
	return items[0] if not items.is_empty() else &""


func accepts(id: StringName) -> bool:
	return items.is_empty() or items[0] == id


func get_source_container(_id: StringName) -> ItemContainer:
	return self


func get_dest_container(_id: StringName) -> ItemContainer:
	return self


func _on_changed() -> void:
	if _icons == null:
		return
	for c in _icons.get_children():
		_icons.remove_child(c)
		c.queue_free()
	if items.is_empty():
		return
	var sign := Badge.new()
	sign.name = "Contents"
	sign.set_icon(UiKit.item_icon(item_id()))
	sign.set_text(str(items.size()))
	_icons.add_child(sign)


# ---------------------------------------------------------------- finding one
## The hórreo that should take `id`: one that already holds it and has room
## (the fullest first, so one kind is not spread thin), else the empty one
## nearest to `near`. Null when no hórreo can take it.
static func best_for(tree: SceneTree, id: StringName, near: Vector3 = Vector3.ZERO) -> Horreo:
	var best: Horreo = null
	var best_score := -INF
	for n in tree.get_nodes_in_group("storage"):
		var h := n as Horreo
		if h == null or not h.is_visible_in_tree() or not h.has_space_for(id):
			continue
		var score: float = 100000.0 + h.total() if h.total() > 0 else -h.global_position.distance_to(near)
		if score > best_score:
			best_score = score
			best = h
	return best


## Hórreos that are built, in the order they are built (by save id).
static func built(tree: SceneTree) -> Array[Horreo]:
	var out: Array[Horreo] = []
	for n in tree.get_nodes_in_group("storage"):
		var h := n as Horreo
		if h != null and h.is_visible_in_tree():
			out.append(h)
	out.sort_custom(func(a: Horreo, b: Horreo) -> bool: return a.save_id.naturalnocasecmp_to(b.save_id) < 0)
	return out


# ---------------------------------------------------------------- info cards
func _info() -> Dictionary:
	var rows: Array = []
	if items.is_empty():
		rows.append(Tappable.row("Contents", "empty: takes any item"))
	else:
		rows.append(Tappable.bar(Tappable.item_name(item_id()), items.size(), get_capacity(), UiKit.item_icon(item_id())))
	return {
		"title": "Hórreo",
		"description": "Holds one kind of item, up to %d. Push items in at the east side, pull them out at the west side. Once empty it takes anything." % get_capacity(),
		"rows": rows}


## The Storage badge: every hórreo the farm has built and what it holds.
static func overview_info() -> Dictionary:
	var rows: Array = []
	var list := built(Engine.get_main_loop() as SceneTree)
	for i in list.size():
		var h := list[i]
		if h.items.is_empty():
			rows.append(Tappable.row("Hórreo %d" % (i + 1), "empty"))
		else:
			rows.append(Tappable.bar(Tappable.item_name(h.item_id()), h.total(), h.get_capacity(), UiKit.item_icon(h.item_id())))
	return {
		"title": "Hórreos",
		"description": "Each hórreo holds one kind of item. Push items in at the east side, pull them out at the west side.",
		"rows": rows}


## Play-test 20: the granary goes up course by course (on `old_parts`, what
## stood there). Main calls this when it is paid for.
func rise(old_parts: Array = []) -> bool:
	var parts := BuildingLook.parts_of("horreo", _look)
	if parts.is_empty() or _model == null:
		return false
	BuildLapse.play(self, parts, old_parts, [_model])
	return true


## Its model for the look it has now (built again only when that changed).
func _build_model() -> void:
	# (A granary on legs is no ruin: it starts mended, its granite legs under
	# old boards and thatch; play-test 17.)
	var t := maxi(BuildingLook.tier(PackedStringArray(LOOK_UPGRADES)), BuildingLook.PATCHED)
	if _model != null and t == _look:
		return
	_look = t
	if _model != null:
		remove_child(_model)
		_model.queue_free()
	_model = BuildingLook.model("horreo", t)
	_model.name = "Model"
	add_child(_model)
	move_child(_model, 0)
