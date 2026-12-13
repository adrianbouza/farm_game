class_name ProgressRing
extends MeshInstance3D
## Ring on the ground that fills as the player gets closer to affording
## something (unlock pads, tile pegs). It pulses from 80% and glows at 100%.
## set_progress(-1) hides it (EngagementConfig.progress_rings off).

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float progress = 0.0;
uniform float pulse = 0.0;
uniform vec4 fill : source_color = vec4(1.0, 0.84, 0.3, 1.0);
uniform vec4 track : source_color = vec4(1.0, 1.0, 1.0, 0.35);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float inner = 0.74 - pulse * 0.05;
	float ring = smoothstep(inner - 0.03, inner, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float a = atan(p.x, -p.y) / 6.28318 + 0.5;
	float on = step(a, progress);
	vec4 col = mix(track, fill, on);
	ALBEDO = col.rgb + vec3(pulse * 0.25) * on;
	ALPHA = ring * col.a;
}
"""

static var _shader: Shader

var radius: float = 1.0
var progress: float = 0.0
## Play-test 15: false keeps only the logic (mood, progress): the pad's tile
## shows it instead.
var draw: bool = true

var _mat: ShaderMaterial
var _t: float = 0.0


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	mesh = quad
	position.y = 0.11
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 1
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_progress(progress)


func set_progress(p: float) -> void:
	progress = p
	visible = p >= 0.0 and draw
	if _mat != null:
		_mat.set_shader_parameter("progress", clampf(p, 0.0, 1.0))
		_mat.set_shader_parameter("fill", Color(0.55, 0.95, 0.4) if p >= 1.0 else Color(1.0, 0.84, 0.3))


## "pulse" from 80%, "glow" at 100%, "" below.
func mood() -> String:
	if progress >= 1.0:
		return "glow"
	return "pulse" if progress >= 0.8 else ""


func _process(delta: float) -> void:
	if not visible or _mat == null:
		return
	if progress < 0.8:
		_mat.set_shader_parameter("pulse", 0.0)
		return
	_t += delta / maxf(Engine.time_scale, 0.001)
	var speed := 9.0 if progress >= 1.0 else 5.0
	_mat.set_shader_parameter("pulse", 0.5 + 0.5 * sin(_t * speed))
