class_name CharacterPortrait
extends SubViewportContainer
## A character shown inside the UI (farmer editor turntable, option tiles,
## slot cards). It owns a tiny 3D world with one CharacterRig.

const FRAMES := {
	# framing: [look-at height, orthographic size]
	"full": [0.88, 2.25], "head": [1.38, 1.0], "face": [1.47, 1.2], "torso": [0.86, 1.25], "legs": [0.3, 0.95], "bust": [1.2, 1.5],
}

var rig: CharacterRig
## Turntable: radians per second (0 = still). Still portraits render once.
var spin_speed: float = 0.0
var drag_to_rotate: bool = false
## Gentle left-right turn (radians) so the face stays in view.
var sway: float = 0.0
## Running on the spot (loading screen): speed ratio passed to the rig
## (0 = standing) and what the character carries.
var run_ratio: float = 0.0
var carry: CharacterRig.Carry = CharacterRig.Carry.NONE
var _sway_t: float = 0.0
var _sway_base: float = 0.0

var _vp: SubViewport
var _pivot: Node3D
var _camera: Camera3D
var _live: bool = false
var _dragging: bool = false
var _resume_spin: float = 0.0


func _init(p_live: bool = false, pixels: int = 160) -> void:
	_live = p_live
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(pixels, pixels)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if p_live else SubViewport.UPDATE_ONCE
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_energy = 0.3
	_vp.add_child(sun)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	rig = CharacterRig.new()
	rig.head_tilt = 0.06
	_pivot.add_child(rig)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_camera)
	set_framing("full")
	_pivot.rotation.y = 0.35


func set_framing(framing: String) -> void:
	var f: Array = FRAMES.get(framing, FRAMES["full"])
	_camera.size = f[1]
	_camera.basis = Basis(Vector3.RIGHT, deg_to_rad(-10.0))
	_camera.position = Vector3(0, float(f[0]), 0) + _camera.basis.z * 6.0
	_redraw()


func set_look(appearance: AppearanceData, outfit: OutfitData = null) -> void:
	rig.apply(appearance, outfit)
	rig.snap()
	_redraw()


func set_yaw(yaw: float) -> void:
	_pivot.rotation.y = yaw
	_redraw()


## A happy little jump (the turntable plays it when anything changes).
func react() -> void:
	rig.play(&"celebrate")
	rig.express(&"happy", 1.2)


## Starts or stops the drawing of a live portrait (a hidden one costs nothing).
func set_live(on: bool) -> void:
	_live = on
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func _redraw() -> void:
	if not _live:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	if drag_to_rotate:
		mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if not _live or not is_visible_in_tree():
		return
	if not _dragging:
		if _resume_spin > 0.0:
			_resume_spin -= delta
		else:
			_pivot.rotation.y += spin_speed * delta
			if sway > 0.0:
				_sway_t += delta
				_pivot.rotation.y = lerp_angle(_pivot.rotation.y, _sway_base + sin(_sway_t * 0.7) * sway, minf(1.0, delta * 2.0))
	rig.animate(delta, run_ratio, carry)


func _gui_input(event: InputEvent) -> void:
	if not drag_to_rotate:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_resume_spin = 1.5
	elif event is InputEventMouseMotion and _dragging:
		_pivot.rotation.y += event.relative.x * 0.012
		_sway_base = _pivot.rotation.y
		_sway_t = 0.0
