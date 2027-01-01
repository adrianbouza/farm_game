class_name UpgradeStation
extends Node3D
## Upgrades are bought at the building they improve. Play-test 5: there is no
## pad or mat any more. A station is only a marker on its building: tap the
## building (or use the Upgrades menu) and the upgrade panel opens with this
## building's upgrades; a small gold arrow floats over the building while
## something here can be bought. The Workers Hut's station also hires and
## trains workers.

## Upgrade categories (UpgradeData.tab) sold here, in tab order.
@export var tabs: PackedStringArray = PackedStringArray()
@export var title: String = ""
## The building this station belongs to (its tap opens the panel).
@export var building_path: NodePath
## The station opens once this is owned ("" = from the start).
@export var requires: StringName = &""
## The Workers Hut: workers sleep and are trained here (hired on their pads).
@export var hires: bool = false
## A tap box over the building, for buildings without a card of their own
## (zero size = the building's own card gets an Upgrades button instead).
@export var tap_size: Vector3 = Vector3.ZERO
## How high over the station the "something to buy" arrow floats.
@export var marker_height: float = 3.2
## Where a newly hired worker appears, from the station (the hut's door).
@export var door: Vector3 = Vector3(0.9, 0, 0)

const GROUP := "upgrade_stations"

var _marker: Node3D
## True while something here can be bought (the arrow shows).
var ready_to_buy: bool = false
var _building_tap: Tappable
var _slow: float = 0.0
var _open: bool = false
var _t: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	# A gold arrow pointing up: a shaft and a head.
	_marker = MeshKit.instance([
		MeshKit.box(Vector3(0.16, 0.3, 0.16), Vector3(0, 0.15, 0), Color("ffcf3f")),
		ModelsV2.prism(0.16, 0.5, 0.34, Vector3(0, 0.3, 0), Color("ffcf3f")),
	], "upgrade_arrow")
	_marker.name = "Marker"
	_marker.position.y = marker_height
	_marker.rotation.y = deg_to_rad(45.0)
	(_marker as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh.call_deferred())
	EventBus.restoration_finished.connect(func(_id: StringName) -> void: _refresh.call_deferred())
	_refresh.call_deferred()


## The building this station belongs to (null if it is missing).
func building() -> Node3D:
	return get_node_or_null(building_path) as Node3D


## Just outside the building's door: where a new worker appears at the
## Workers Hut.
func door_position() -> Vector3:
	return global_position + door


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
	if on and tap_size != Vector3.ZERO and _building_tap == null and building() != null:
		_building_tap = Tappable.attach(building(), tap_size, _info)
		_building_tap.name = "StationTap"
		_building_tap.on_tap = open_panel
	if _building_tap != null:
		_building_tap.collision_layer = Tappable.LAYER if on else 0
	if not on:
		ready_to_buy = false
		_marker.visible = false


# ---------------------------------------------------------------- what is sold here
## Every upgrade sold at this station, in shop order.
func upgrades() -> Array[UpgradeData]:
	var out: Array[UpgradeData] = []
	for u in GameState.upgrade_order:
		if tabs.has(u.tab):
			out.append(u)
	return out


## Play-test 25: what the panel sells: the building's own stage is not in it
## (it is paid on its pad outside).
func sold() -> Array[UpgradeData]:
	var out: Array[UpgradeData] = []
	for u in upgrades():
		if not u.building:
			out.append(u)
	return out


## The first thing here the player can pay for right now (an upgrade level or,
## at the hut, a worker), or null.
func affordable() -> Resource:
	if not _open:
		return null
	for u in sold():
		if GameState.can_buy_upgrade(u):
			return u
	return null


## Tabs of the panel: the categories, and at the hut also "Team" (play-test
## 21: workers are hired on their pads; the hut trains them and gives beds).
func panel_tabs() -> Array:
	var out: Array = []
	if hires:
		out.append("Team")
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


# ---------------------------------------------------------------- the arrow
func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	if _marker.visible:
		_marker.position.y = marker_height + 0.12 * sin(_t * 3.0)
		_marker.rotation.y += delta * 1.5
	_slow -= delta / maxf(Engine.time_scale, 0.001)
	if _slow > 0.0:
		return
	_slow = 0.4
	ready_to_buy = affordable() != null
	_marker.visible = ready_to_buy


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
## A station can also belong to a group of things under one node: the seed
## stalls of the Seed Hut, the hórreos.
static func for_building(node: Node) -> UpgradeStation:
	if node == null or not node.is_inside_tree():
		return null
	for s: UpgradeStation in node.get_tree().get_nodes_in_group(GROUP):
		if s.tap_size != Vector3.ZERO or not s.is_open():
			continue
		var b := s.building()
		if b != null and (b == node or b == node.get_parent()):
			return s
	return null


## Play-test 11: the open station whose building is exactly `node` (a tap on
## the building opens its upgrades; things inside it, such as the seed
## counters or a hórreo, keep their own cards).
static func of_building(node: Node) -> UpgradeStation:
	if node == null or not node.is_inside_tree():
		return null
	for s: UpgradeStation in node.get_tree().get_nodes_in_group(GROUP):
		if s.tap_size == Vector3.ZERO and s.is_open() and s.building() == node:
			return s
	return null


## The building's own card (its Tappable), if it has one.
func building_card() -> Tappable:
	var b := building()
	if b == null:
		return null
	for c in b.get_children():
		if c is Tappable and c != _building_tap:
			return c
	return null


## Every station that is open, in map order (the Upgrades menu lists them).
static func open_stations(tree: SceneTree) -> Array:
	var out: Array = []
	for s: UpgradeStation in tree.get_nodes_in_group(GROUP):
		if s.is_open():
			out.append(s)
	return out


## Upgrade levels that can be paid for right now.
func affordable_count() -> int:
	if not is_open():
		return 0
	var n := 0
	for u in sold():
		if GameState.can_buy_upgrade(u):
			n += 1
	return n


const WORKERS_ICON := preload("res://art/icons/icon_workers.png")


## The picture of this station in the Upgrades menu: its first upgrade's icon.
func icon() -> Texture2D:
	if hires:
		# (play-test 20: its own picture, the hut and two farmhands; it showed
		# the harvester's sickle)
		return WORKERS_ICON
	for u in upgrades():
		if u.icon != null:
			return u.icon
	return null
