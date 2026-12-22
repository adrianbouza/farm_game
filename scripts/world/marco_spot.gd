class_name MarcoSpot
extends Node3D
## Play-test 23, "mover marcos": "a fun thing in Galicia, which consists on
## moving the delimiters of a field to steal from the neighbour". The boundary
## stone of a field that is still the neighbour's. The farmer stands on the
## small tile on the farm's side of it and, after PUSH_TIME, the stone is a
## step further in (Land.push): the strip behind it is the farm's and the
## field is cheaper to buy. There is a wait between two pushes, and it is
## hide and seek with the neighbour: a push he looks at (Neighbour.sees, the
## wedge on the ground in front of him) is caught, with a fine, and he is
## alert for a while after.

const PUSH_TIME := 2.5
## Standing still this long starts the push (walking past does nothing).
const ARM_TIME := 0.4
const TILE_SCALE := 0.62
## The tile's centre, from the stone.
const REACH := 1.0
const RED := Color("b0554f")

var land: Land
var parcel: StringName
## Unit vector from the farm's side into the neighbour's field.
var into: Vector3 = Vector3(1, 0, 0)

var tile: PadTile
var border: PadBorder
var _area: Area3D
var _stand: float = 0.0
var _progress: float = 0.0
var _caption: String = "-"
var _done: bool = false


func _ready() -> void:
	add_to_group("marco_spots")
	var stone := MeshKit.instance(ModelsV2.marco(Vector3.ZERO, 3, 1.02))
	stone.name = "Stone"
	stone.scale = Vector3(1.25, 1.0, 1.25)
	add_child(stone)
	var at := -into * REACH
	tile = PadTile.make(PadTile.STANDARD, "buy")
	tile.scale = Vector3(TILE_SCALE, 1.0, TILE_SCALE)
	tile.position = at
	add_child(tile)
	border = PadBorder.make(PadTile.STANDARD)
	border.name = "Border"
	border.scale = Vector3(TILE_SCALE, 1.0, TILE_SCALE)
	border.position = at
	add_child(border)
	tile.border = border
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.62
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	_area.add_child(shape)
	_area.position = at
	add_child(_area)
	var tap := Tappable.attach(self, Vector3(1.4, 1.4, 1.4), _info)
	tap.position = at * 0.5
	_refresh()


static func icon() -> Texture2D:
	var path := "res://art/icons/pad_marco.png"
	return load(path) if ResourceLoader.exists(path) else null


## Where the farmer stands to push.
func stand_position() -> Vector3:
	return global_position - into * REACH


func wait_left() -> float:
	return GameState.marco_wait


func _wait_text() -> String:
	var s := int(ceil(wait_left()))
	return "%d:%02d" % [s / 60, s % 60]


func _refresh() -> void:
	var waiting := wait_left() > 0.0
	var text := _wait_text() if waiting else "-%d%%" % int(round(Land.MARCO_DISCOUNT * 100.0))
	if text == _caption:
		return
	_caption = text
	tile.set_caption(text, RED if waiting else PadTile.INK)
	tile.set_icon(icon(), waiting)
	tile.ready_pulse = not waiting


func player_on() -> bool:
	for b in _area.get_overlapping_bodies():
		if b is Player:
			return true
	return false


func _physics_process(delta: float) -> void:
	if _done or land == null:
		return
	_refresh()
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand = 0.0
		_progress = 0.0
		border.show_state(false, false, 0.0)
		return
	if wait_left() > 0.0:
		# (red: nothing to be done yet)
		border.show_state(true, true, 0.0, true)
		return
	if _stand < ARM_TIME:
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand += delta
		border.show_state(true, false, 0.0)
		return
	_progress += delta / PUSH_TIME
	border.show_state(true, true, _progress, land.watched(player.global_position))
	# Hide and seek: a push the neighbour looks at long enough is caught.
	if land.noticed(player.global_position, delta):
		_progress = 0.0
		_stand = 0.0
		land.caught(parcel, player.global_position)
		return
	if _progress >= 1.0:
		_done = true
		border.show_state(true, true, 1.0)
		land.push(parcel, global_position)
		# (still here when the stone could not move)
		_done = false
		_progress = 0.0
		_stand = 0.0


func _info() -> Dictionary:
	var rows: Array = [Tappable.row("Field", land.parcel_name(parcel) if land != null else ""),
		Tappable.row("Pushed", "%d/%d" % [land.pushes(parcel) if land != null else 0, Land.MARCO_PUSHES])]
	if wait_left() > 0.0:
		rows.append(Tappable.row("Next push in", _wait_text()))
	return {"title": "Marco", "icon": icon(),
		"description": "The neighbour's boundary stone. Stand beside it to push it into his field: the strip is yours and the field is cheaper to buy. Push only while he looks away: if he sees you he fines you, and he keeps watch for a while.",
		"rows": rows}
