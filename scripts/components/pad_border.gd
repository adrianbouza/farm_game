class_name PadBorder
extends MeshInstance3D
## Play-test 10: a pad's progress, lit while the farmer stands on it, so the
## player can see which pad is taking the money (and step across to another
## if it is the wrong one). Play-test 15: it is laid over the pad's tile
## (PadTile): a glowing band runs round the inside of the rim while the
## farmer is on it (pulsing until the pad starts paying), and the face fills
## with gold from the bottom of the screen up as the price is paid.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float progress = 0.0;
uniform float shown = 0.0;
uniform float pulse = 0.0;
uniform vec4 fill : source_color = vec4(1.0, 0.84, 0.3, 1.0);
uniform vec2 half_size = vec2(1.0, 1.0);
uniform float radius = 0.2;
uniform vec2 up_dir = vec2(0.0, -1.0);
varying vec2 p;
void vertex() {
	p = VERTEX.xz;
}
float sd(vec2 q) {
	vec2 d = abs(q) - (half_size - vec2(radius));
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - radius;
}
void fragment() {
	float d = sd(p);
	float inside = 1.0 - smoothstep(-0.012, 0.0, d);
	float ext = abs(up_dir.x) * half_size.x + abs(up_dir.y) * half_size.y;
	float t = (dot(p, up_dir) + ext) / (2.0 * ext);
	float on = 1.0 - smoothstep(progress - 0.008, progress, t);
	float band = smoothstep(-0.2, -0.13, d);
	vec3 glow = mix(vec3(1.0, 0.97, 0.85), fill.rgb, 0.45) + vec3(pulse * 0.25);
	ALBEDO = mix(glow, fill.rgb, on * (1.0 - band));
	ALPHA = shown * inside * clamp(on * 0.5 + band * (0.75 + 0.25 * pulse), 0.0, 1.0);
}
"""
## How far in from the tile's edge the face starts (PadTile.INSET).
const INSET := 0.13
const WIDTH := 0.2
const FILL := Color(1.0, 0.84, 0.3)
const DONE := Color(0.55, 0.95, 0.4)
const BROKE := Color(0.93, 0.45, 0.36)

static var _shader: Shader

## What the bar shows (0..1) and how much of it the farmer could reach now.
var progress: float = 0.0
## True while the farmer stands on the pad.
var active: bool = false
## True once the pad takes payment (after the short stand delay).
var armed: bool = false
## True if the pad cannot take anything now (no money): the fill turns red.
var stuck: bool = false

## Play-test 11: how fast the shown fill catches up (a pad loading one item at
## a time sets this high, so the bar follows each item's load exactly).
var follow_rate: float = 2.5

var _mat: ShaderMaterial
var _shown: float = 0.0
var _shown_progress: float = 0.0
var _t: float = 0.0
var _half: Vector2 = Vector2.ONE


static func make(size: Vector2) -> PadBorder:
	var b := PadBorder.new()
	b.mesh = strip(size)
	b._half = size * 0.5 - Vector2(INSET, INSET)
	return b


## The overlay's mesh: a quad over the tile's face (the shader rounds it).
static func strip(size: Vector2) -> ArrayMesh:
	var q := PlaneMesh.new()
	q.size = size - Vector2(INSET, INSET) * 2.0
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
	return am


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	position.y = PadTile.FACE_TOP + 0.006
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 2
	_mat.set_shader_parameter("half_size", _half)
	_mat.set_shader_parameter("radius", PadTile.RADIUS - INSET)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Called every physics frame by the pad.
func show_state(on: bool, paying: bool, fraction: float, broke: bool = false) -> void:
	active = on
	armed = paying
	progress = clampf(fraction, 0.0, 1.0)
	stuck = broke


func _process(delta: float) -> void:
	if _mat == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.001)
	_shown = move_toward(_shown, 1.0 if active else 0.0, real * 6.0)
	visible = _shown > 0.0
	if not visible:
		_shown_progress = 0.0
		return
	_t += real
	# While arming, the fill sweeps up to what is already paid.
	var target := progress if armed else 0.0
	_shown_progress = move_toward(_shown_progress, target, real * follow_rate) if target > _shown_progress else target
	var up := global_basis.inverse() * -Vector3(sin(deg_to_rad(Config.CAMERA_YAW_DEG)), 0, cos(deg_to_rad(Config.CAMERA_YAW_DEG)))
	_mat.set_shader_parameter("up_dir", Vector2(up.x, up.z).normalized())
	_mat.set_shader_parameter("shown", _shown)
	_mat.set_shader_parameter("progress", _shown_progress)
	_mat.set_shader_parameter("pulse", 0.0 if armed else 0.5 + 0.5 * sin(_t * 9.0))
	_mat.set_shader_parameter("fill", DONE if progress >= 1.0 else (BROKE if stuck else FILL))
