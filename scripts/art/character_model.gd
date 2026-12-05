class_name CharacterModel
extends Node3D
## Rounded stick figure: capsule body, sphere head, stubby limbs, no face.
## Shared by the player, helpers and customers; animated procedurally.

var _body: MeshInstance3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _phase: float = 0.0
var _carry_blend: float = 0.0


func setup(color: Color, hat: bool = false) -> void:
	var K := MeshKit
	var key := color.to_html(false)
	var parts: Array = [
		K.cap(0.27, 0.86, Vector3(0, 0.82, 0), color),
		K.sph(0.25, Vector3(0, 1.43, 0), color),
	]
	if hat:
		parts.append_array(Models.parts("hat"))
	_body = K.instance(parts, "char_body_%s_%s" % [key, hat])
	add_child(_body)
	var arm_mesh := K.build([K.cap(0.085, 0.52, Vector3(0, -0.2, 0), color)], "char_arm_" + key)
	var leg_mesh := K.build([K.cap(0.105, 0.5, Vector3(0, -0.2, 0), color)], "char_leg_" + key)
	_arm_l = _limb(arm_mesh, Vector3(0.34, 1.08, 0))
	_arm_r = _limb(arm_mesh, Vector3(-0.34, 1.08, 0))
	_leg_l = _limb(leg_mesh, Vector3(0.14, 0.45, 0))
	_leg_r = _limb(leg_mesh, Vector3(-0.14, 0.45, 0))
	_arm_l.rotation.z = 0.18
	_arm_r.rotation.z = -0.18


func _limb(mesh: Mesh, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MeshKit.material("toon")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	add_child(pivot)
	return pivot


## `ratio` is current speed / top speed (0 = idle). `carry_front` holds arms out.
func animate(delta: float, ratio: float, carry_front: bool = false) -> void:
	ratio = clampf(ratio, 0.0, 1.2)
	_phase += delta * (4.0 + 9.0 * ratio)
	_carry_blend = move_toward(_carry_blend, 1.0 if carry_front else 0.0, delta * 8.0)
	var swing := sin(_phase) * 0.95 * ratio
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	_arm_l.rotation.x = lerpf(-swing, -1.25, _carry_blend)
	_arm_r.rotation.x = lerpf(swing, -1.25, _carry_blend)
	var bob := absf(sin(_phase)) * 0.07 * ratio + sin(_phase * 0.5) * 0.012 * (1.0 - ratio)
	_body.position.y = bob
	_arm_l.position.y = 1.08 + bob
	_arm_r.position.y = 1.08 + bob
	_body.rotation.x = 0.12 * ratio


## Slumped pose for dozing helpers.
func set_sleeping(sleeping: bool) -> void:
	rotation.x = 0.35 if sleeping else 0.0
	if sleeping:
		_arm_l.rotation.x = 0.0
		_arm_r.rotation.x = 0.0
		_leg_l.rotation.x = 0.0
		_leg_r.rotation.x = 0.0
