class_name UpgradeStation
extends Node3D
## Play-test 3: upgrades are bought at the building they improve, not from a
## menu. A station is a door mat in front of its building: stand still on it
## (or tap the mat or the building) and the upgrade panel opens with this
## building's upgrades only. A small sign bobs over the mat while one of them
## can be bought. The Workers Hut's station also hires and trains workers.

## Upgrade categories (UpgradeData.tab) sold here, in tab order.
@export var tabs: PackedStringArray = PackedStringArray()
@export var title: String = ""
## The building this station belongs to (its tap opens the panel too).
@export var building_path: NodePath
## The station opens once this is owned ("" = from the start).
@export var requires: StringName = &""
## The Workers Hut: workers are hired and trained here.
@export var hires: bool = false
## A tap box over the building, for buildings without a card of their own
## (zero size = the building's own card gets an Upgrades button instead).
@export var tap_size: Vector3 = Vector3.ZERO

const MAT_SIZE := Vector2(1.7, 1.1)
const BADGE_HEIGHT := 2.1
## Seconds the farmer stands (nearly) still on the mat before the panel opens:
## walking across it does nothing.
const STAND_DELAY := 0.35
const GROUP := "upgrade_stations"

var _area: Area3D
var _root: Node3D
var _badge: Node3D
var _badge_icon: Sprite3D
var _mat_tap: Tappable
var _building_tap: Tappable
var _stand: float = 0.0
## The panel has opened for this visit: it opens again only after stepping off.
var _used: bool = false
var _slow: float = 0.0
var _open: bool = false
var _t: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_root = Node3D.new()
	_root.name = "Mat"
	add_child(_root)
	var mat := MeshKit.model("door_mat")
	_root.add_child(mat)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(MAT_SIZE.x, 2.0, MAT_SIZE.y)
	shape.shape = box
	shape.position.y = 1.0
	_area.add_child(shape)
	add_child(_area)
	_mat_tap = Tappable.attach(self, Vector3(MAT_SIZE.x, 0.6, MAT_SIZE.y), _info)
	_mat_tap.on_tap = open_panel
	_build_badge()
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh.call_deferred())
	EventBus.restoration_finished.connect(func(_id: StringName) -> void: _refresh.call_deferred())
	_refresh.call_deferred()


func _build_badge() -> void:
	_badge = Node3D.new()
	_badge.name = "Badge"
	_badge.position.y = BADGE_HEIGHT
	_badge.visible = false
	add_child(_badge)
	_badge.add_child(UiKit.sprite3d(UiKit.badge_disc(), 0.66, 4))
	_badge_icon = UiKit.sprite3d(null, 0.44, 5)
	_badge.add_child(_badge_icon)
	var dot := UiKit.sprite3d(UiKit.tex("berry_dot"), 0.24, 6)
	dot.position = Vector3(0.24, 0.24, 0)
	_badge.add_child(dot)


## The building this station belongs to (null if it is missing).
func building() -> Node3D:
	return get_node_or_null(building_path) as Node3D


## Just in front of the building's door, beside the mat: where a new worker
## appears at the Workers Hut.
func door_position() -> Vector3:
	var b := building()
	if b == null:
		return global_position + Vector3(0.9, 0, 0)
	var to := b.global_position - global_position
	to.y = 0.0
	var side := Vector3(to.z, 0, -to.x).normalized() if to.length() > 0.01 else Vector3.RIGHT
	return global_position + side * 1.1


## True once the station's building stands (the Old Barn after its restoration...).
func is_open() -> bool:
	if requires != &"" and not GameState.is_unlocked(requires):
		return false
	var b := building()
	return b == null or b.is_visible_in_tree()


func _refresh() -> void:
	if not is_inside_tree():
		return
	var on := is_open()
	_open = on
	_root.visible = on
	_area.monitoring = on
	_mat_tap.collision_layer = Tappable.LAYER if on else 0
	if on and tap_size != Vector3.ZERO and _building_tap == null and building() != null:
		_building_tap = Tappable.attach(building(), tap_size, _info)
		_building_tap.name = "StationTap"
		_building_tap.on_tap = open_panel
	if _building_tap != null:
		_building_tap.collision_layer = Tappable.LAYER if on else 0
	if not on:
		_badge.visible = false


# ---------------------------------------------------------------- what is sold here
## Every upgrade sold at this station, in shop order.
func upgrades() -> Array[UpgradeData]:
	var out: Array[UpgradeData] = []
	for u in GameState.upgrade_order:
		if tabs.has(u.tab):
			out.append(u)
	return out


## The first thing here the player can pay for right now (an upgrade level or,
## at the hut, a worker), or null.
func affordable() -> Resource:
	if not _open:
		return null
	for u in upgrades():
		if GameState.can_buy_upgrade(u):
			return u
	if hires:
		for w in GameState.open_jobs():
			if GameState.can_hire(w):
				return w
	return null


## Tabs of the panel: the categories, and at the hut also "Hire" and "Team".
func panel_tabs() -> Array:
	var out: Array = []
	if hires:
		out.append_array(["Hire", "Team"])
	for t in tabs:
		out.append(t)
	return out


func open_panel() -> void:
	if not _open:
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("open_station"):
		AudioManager.play("click", 1.05)
		hud.call("open_station", self)


## (A tap opens the panel, not a card; this names it for the tap tests.)
func _info() -> Dictionary:
	return {"title": title, "rows": []}


# ---------------------------------------------------------------- the mat
func _physics_process(delta: float) -> void:
	if not _open:
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand = 0.0
		_used = false
		return
	if _used:
		return
	if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
		_stand += delta
	else:
		_stand = 0.0
	if _stand >= STAND_DELAY:
		_used = true
		open_panel()


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	_badge.position.y = BADGE_HEIGHT + sin(_t * 2.2) * 0.06
	_slow -= delta / maxf(Engine.time_scale, 0.001)
	if _slow > 0.0:
		return
	_slow = 0.4
	var what := affordable()
	_badge.visible = what != null
	if what is UpgradeData:
		_badge_icon.texture = (what as UpgradeData).icon
	elif what is UnlockData:
		_badge_icon.texture = job_icon(what as UnlockData)


## The job badge icon of a worker (the tool of its outfit).
static func job_icon(u: UnlockData) -> Texture2D:
	var main := GameState.world()
	var h := main.get_node_or_null(u.target_node) as Helper if main != null else null
	if h == null:
		return null
	var o := Helper.outfit_for(h.outfit_id())
	return o.badge_icon if o != null else null


# ---------------------------------------------------------------- lookups
## The station that sells this upgrade category (null if none).
static func for_tab(tree: SceneTree, tab: String) -> UpgradeStation:
	for s: UpgradeStation in tree.get_nodes_in_group(GROUP):
		if s.tabs.has(tab):
			return s
	return null


## The Workers Hut's station.
static func hut(tree: SceneTree) -> UpgradeStation:
	for s: UpgradeStation in tree.get_nodes_in_group(GROUP):
		if s.hires:
			return s
	return null


## The station whose building is `node` (its card gets an Upgrades button).
static func for_building(node: Node) -> UpgradeStation:
	if node == null or not node.is_inside_tree():
		return null
	for s: UpgradeStation in node.get_tree().get_nodes_in_group(GROUP):
		if s.building() == node and s.tap_size == Vector3.ZERO:
			return s
	return null
