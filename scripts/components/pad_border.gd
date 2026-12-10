class_name PadBorder
extends MeshInstance3D
## Play-test 10: a progress bar laid along a pad's border, just inside its rope.
## It lights up while the farmer stands on the pad, so the player can see
## which pad is taking the money (and step across to another if it is the
## wrong one). The pale track shows as soon as the farmer is on the pad; it
## pulses until the pad starts paying, then fills (clockwise on screen, from
## the top corner) with how much of the price is paid.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float progress = 0.0;
uniform float shown = 0.0;
uniform float pulse = 0.0;
uniform vec4 fill : source_color = vec4(1.0, 0.84, 0.3, 1.0);
uniform vec4 track : source_color = vec4(1.0, 1.0, 1.0, 0.55);
void fragment() {
	float on = step(UV.x, progress);
	vec4 col = mix(track, fill, on);
	// a soft dark rim on both edges of the band keeps it readable on pale ground
	float rim = smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y);
	ALBEDO = mix(vec3(0.36, 0.22, 0.1), col.rgb + vec3(pulse * 0.3), rim);
	ALPHA = shown * mix(0.8, col.a, rim);
}
"""
## How far in from the rope the band starts, and how wide it is.
const INSET := 0.1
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


static func make(size: Vector2) -> PadBorder:
	var b := PadBorder.new()
	b.mesh = strip(size)
	return b


## The band's mesh: four quads round the rectangle, UV.x running along it.
static func strip(size: Vector2) -> ArrayMesh:
	var hx := size.x * 0.5 - INSET
	var hz := size.y * 0.5 - INSET
	var ix := hx - WIDTH
	var iz := hz - WIDTH
	var outer := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	var inner := [Vector3(-ix, 0, -iz), Vector3(ix, 0, -iz), Vector3(ix, 0, iz), Vector3(-ix, 0, iz)]
	var lengths := [2.0 * hx, 2.0 * hz, 2.0 * hx, 2.0 * hz]
	var total := 4.0 * (hx + hz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := 0.0
	for k in 4:
		var n := (k + 1) % 4
		var u2 := u + float(lengths[k]) / total
		var quad := [[outer[k], Vector2(u, 0)], [outer[n], Vector2(u2, 0)], [inner[n], Vector2(u2, 1)], [inner[k], Vector2(u, 1)]]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(quad[i][1])
			st.add_vertex(quad[i][0])
		u = u2
	return st.commit()


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	position.y = 0.06
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 1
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
	_mat.set_shader_parameter("shown", _shown)
	_mat.set_shader_parameter("progress", _shown_progress)
	_mat.set_shader_parameter("pulse", 0.0 if armed else 0.5 + 0.5 * sin(_t * 9.0))
	_mat.set_shader_parameter("fill", DONE if progress >= 1.0 else (BROKE if stuck else FILL))
