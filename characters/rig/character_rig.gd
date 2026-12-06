class_name CharacterRig
extends Node3D
## Modular chibi character shared by the player, helpers and customers.
## Every slot (head, hair, hat, top, arms, bottom, legs, boots, extras) is its
## own node built from primitives, so a part can be swapped for an imported
## model later. Colours are parameters of one palette material per character.
##
## To replace a part with artist-made art, save a scene at
## res://characters/rig/parts/<slot>_<option>.tscn (e.g. hat_straw.tscn).

const OVERRIDES := "res://characters/rig/parts/%s_%s.tscn"
## One-shot / looping tool animations: name -> seconds per cycle.
const ACTIONS := {&"swipe": 0.36, &"chop": 0.55, &"mine": 0.7, &"hammer": 0.32, &"pour": 0.9, &"celebrate": 0.6, &"spin": 0.5}

enum Carry { NONE, STACK, FRONT }

var appearance: AppearanceData
var outfit: OutfitData

var body: Node3D
var head: Node3D
var hat_node: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var hand_slot: Node3D
var belt_slot: Node3D
var back_slot: Node3D
var ear_slot: Node3D
var front_slot: Node3D

var _material: ShaderMaterial
var _slots: Dictionary = {}          # slot name -> Node3D holding that part
## The head leans back a little so the face reads from the high game camera.
var head_tilt: float = 0.32
var _face: MeshInstance3D
var _face_set: int = 0
var _freckles: bool = false
var _prop: Node3D
var _prop_rest: Node3D
var _prop_in_hand: bool = false

var _phase: float = 0.0
var _time: float = 0.0
var _carry_blend: float = 0.0
var _front_blend: float = 0.0
var _action: StringName = &""
var _action_t: float = 0.0
var _action_loop: bool = false
var _sleep: float = 0.0
var _sleeping: bool = false
var _look_timer: float = 2.0
var _look_yaw: float = 0.0
var _base_expression: StringName = &"neutral"
var _flash_expression: StringName = &""
var _flash_time: float = 0.0
var _shown_expression: StringName = &""
var _shoulder_x: float = 0.34


func _init() -> void:
	body = _node("Body", self)
	head = _node("Head", body, Vector3(0, CharacterParts.HEAD_Y, 0))
	arm_l = _node("ArmL", body)
	arm_r = _node("ArmR", body)
	leg_l = _node("LegL", self)
	leg_r = _node("LegR", self)
	hand_slot = _node("HandSlot", arm_r, Vector3(0, -CharacterParts.ARM_LEN - 0.04, 0.03))
	belt_slot = _node("BeltSlot", body, Vector3(0.27, 0.58, 0.08))
	back_slot = _node("BackSlot", body, Vector3(0, 0.92, -0.3))
	ear_slot = _node("EarSlot", head, Vector3(0.33, 0.07, 0.02))
	front_slot = _node("FrontSlot", self)
	for slot in ["Torso", "Hips"]:
		_slots[slot] = _node(slot, body)
	for slot in ["Skull", "Hair", "Extra"]:
		_slots[slot] = _node(slot, head)
	hat_node = _node("Hat", head)
	_slots["Hat"] = hat_node
	_slots["SleeveL"] = _node("Sleeve", arm_l)
	_slots["SleeveR"] = _node("Sleeve", arm_r)
	_slots["LegL"] = _node("Leg", leg_l)
	_slots["LegR"] = _node("Leg", leg_r)
	_slots["BootL"] = _node("Boot", leg_l)
	_slots["BootR"] = _node("Boot", leg_r)
	_face = MeshInstance3D.new()
	_face.name = "Face"
	_face.mesh = CharacterParts.face_mesh()
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(_face)
	_phase = randf() * TAU
	_time = randf() * 10.0


func _node(node_name: String, parent: Node, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


# ---------------------------------------------------------------- building
## Dresses the rig. With an outfit, the hat/clothes/boots come from the job
## and only body, skin, face and hair come from `p_appearance`.
func apply(p_appearance: AppearanceData, p_outfit: OutfitData = null) -> void:
	appearance = p_appearance
	outfit = p_outfit
	var a := appearance
	var o := outfit
	var hat: String = o.hat if o != null else a.hat
	var top: String = o.top if o != null else a.top
	var bottom: String = o.bottom if o != null else a.bottom
	var boots: String = o.boots if o != null else a.boots
	var acc: Array = Array(o.accessories) if o != null else []
	var extras: Array = [] if o != null else [a.extra]
	_freckles = a.extra == "freckles"
	_face_set = a.face
	var colors := {
		CharacterParts.SKIN: a.skin_color(), CharacterParts.HAIR: a.hair_tint(),
		CharacterParts.TOP: o.top_color if o != null else AppearanceData.cloth(a.top_color),
		CharacterParts.TOP2: o.top2_color if o != null else Color("fbfbf5"),
		CharacterParts.BOTTOM: o.bottom_color if o != null else AppearanceData.cloth(a.bottom_color),
		CharacterParts.BOOTS: o.boots_color if o != null else AppearanceData.boot(a.boots_color),
		CharacterParts.HAT: o.hat_color if o != null else AppearanceData.cloth(a.hat_color),
		CharacterParts.ACCENT: o.accent_color if o != null else Color("e5533d"),
	}
	if _material == null:
		_material = MeshKit.palette_material(colors)
	else:
		for slot in colors:
			_material.set_shader_parameter("pal_%d" % int(slot), colors[slot])

	var scale_xz: Vector3 = CharacterParts.BODY_SCALE.get(a.body, Vector3.ONE)
	_shoulder_x = CharacterParts.SHOULDER_X.get(a.body, 0.34)
	var hip_x: float = CharacterParts.HIP_X.get(a.body, 0.13)
	(_slots["Torso"] as Node3D).scale = scale_xz
	(_slots["Hips"] as Node3D).scale = scale_xz
	arm_l.position = Vector3(_shoulder_x, CharacterParts.SHOULDER_Y, 0)
	arm_r.position = Vector3(-_shoulder_x, CharacterParts.SHOULDER_Y, 0)
	leg_l.position = Vector3(hip_x, CharacterParts.HIP_Y, 0)
	leg_r.position = Vector3(-hip_x, CharacterParts.HIP_Y, 0)
	belt_slot.position.x = 0.27 * scale_xz.x

	_set_part("Skull", "skull", "base", CharacterParts.skull())
	_set_part("Hair", "hair", a.hair, CharacterParts.hair(a.hair, hat != "none"), "_hat" if hat != "none" else "")
	_set_part("Hat", "hat", hat, CharacterParts.hat(hat))
	_set_part("Extra", "extra", "_".join(extras), CharacterParts.extras(extras))
	_set_part("Torso", "top", top, CharacterParts.torso(top, acc), "_".join(acc))
	_set_part("Hips", "bottom", bottom, CharacterParts.hips(bottom))
	var arm_parts := CharacterParts.arm(top, acc)
	_set_part("SleeveL", "arm", top, arm_parts, "g" if acc.has("gloves") else "")
	_set_part("SleeveR", "arm", top, arm_parts, "g" if acc.has("gloves") else "")
	var leg_parts := CharacterParts.leg(bottom, acc)
	_set_part("LegL", "leg", bottom, leg_parts, "k" if acc.has("knee_pads") else "")
	_set_part("LegR", "leg", bottom, leg_parts, "k" if acc.has("knee_pads") else "")
	var boot_parts := CharacterParts.boot(boots)
	_set_part("BootL", "boots", boots, boot_parts)
	_set_part("BootR", "boots", boots, boot_parts)
	_set_prop(o)
	_shown_expression = &""
	_update_face()


## Fills one slot node: an artist-made scene if one exists, else primitives.
func _set_part(slot: String, kind: String, option: String, parts: Array, variant: String = "") -> void:
	var holder: Node3D = _slots[slot]
	var key := "%s_%s%s" % [kind, option, variant]
	if holder.get_meta("key", "") == key:
		return
	holder.set_meta("key", key)
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	var override := OVERRIDES % [kind, option]
	if ResourceLoader.exists(override):
		holder.add_child((load(override) as PackedScene).instantiate())
		return
	if parts.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.build(parts, "rig_" + key)
	mi.material_override = _material
	if slot != "Torso" and slot != "Skull":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)


func _set_prop(o: OutfitData) -> void:
	if _prop != null:
		_prop.get_parent().remove_child(_prop)
		_prop.queue_free()
		_prop = null
	_prop_in_hand = false
	if o == null or o.prop_scene == null:
		return
	_prop = o.prop_scene.instantiate() as Node3D
	if _prop is GeometryInstance3D:
		(_prop as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match o.prop_slot:
		"belt": _prop_rest = belt_slot
		"back": _prop_rest = back_slot
		"ear": _prop_rest = ear_slot
		"front": _prop_rest = front_slot
		_: _prop_rest = hand_slot
	_prop_rest.add_child(_prop)
	_pose_prop()


## Where the tool sits while it is not being used.
func _pose_prop() -> void:
	if _prop == null:
		return
	_prop.position = Vector3.ZERO
	_prop.rotation = Vector3.ZERO
	if _prop_in_hand:
		_prop.rotation_degrees = Vector3(90, 0, 0)     # tools point forward out of the fist
		return
	_prop.position = outfit.prop_position
	_prop.rotation_degrees = outfit.prop_rotation


func _hold_tool(in_hand: bool) -> void:
	if _prop == null or _prop_in_hand == in_hand or _prop_rest == hand_slot or outfit.prop_slot == "front" or outfit.prop_slot == "ear":
		return
	_prop_in_hand = in_hand
	_prop.get_parent().remove_child(_prop)
	(hand_slot if in_hand else _prop_rest).add_child(_prop)
	_pose_prop()


# ---------------------------------------------------------------- expressions
## The resting expression (e.g. "strained" while the stack is at MAX).
func set_base_expression(e: StringName) -> void:
	_base_expression = e


## A short reaction ("happy" on a sale, "surprised" ...).
func express(e: StringName, seconds: float = 1.2) -> void:
	_flash_expression = e
	_flash_time = seconds


func current_expression() -> StringName:
	if _sleeping:
		return &"sleepy"
	if _action == &"celebrate":
		return &"happy"
	if _flash_time > 0.0:
		return _flash_expression
	return _base_expression


func _update_face() -> void:
	var e := current_expression()
	if e == _shown_expression:
		return
	_shown_expression = e
	_face.material_override = FaceKit.material(_face_set, e, _freckles)


# ---------------------------------------------------------------- animation
## Plays a tool/celebrate animation once (or keeps looping it until stop_action).
func play(action: StringName, loop: bool = false) -> void:
	if not ACTIONS.has(action):
		return
	if _action == action:
		_action_loop = loop      # already playing: keep going, do not restart
		return
	_action = action
	_action_t = 0.0
	_action_loop = loop
	if action != &"celebrate" and action != &"spin":
		_hold_tool(true)


func stop_action() -> void:
	_action_loop = false


func is_playing(action: StringName) -> bool:
	return _action == action


func set_sleeping(sleeping: bool) -> void:
	_sleeping = sleeping
	if sleeping:
		_action = &""
		_action_loop = false
		_hold_tool(false)


## Call every frame. `ratio` = speed / top speed (0 = idle).
func animate(delta: float, ratio: float, carry: Carry = Carry.NONE) -> void:
	ratio = clampf(ratio, 0.0, 1.2)
	_time += delta
	_phase += delta * (4.0 + 9.0 * ratio)
	_flash_time = maxf(0.0, _flash_time - delta)
	_carry_blend = move_toward(_carry_blend, 1.0 if carry == Carry.STACK else 0.0, delta * 7.0)
	_front_blend = move_toward(_front_blend, 1.0 if carry == Carry.FRONT else 0.0, delta * 7.0)
	_sleep = move_toward(_sleep, 1.0 if _sleeping else 0.0, delta * 3.5)
	var idle := 1.0 - minf(ratio * 3.0, 1.0)

	# Legs and arms swing while running.
	var swing := sin(_phase) * 0.95 * ratio
	var leg_a := swing
	var leg_b := -swing
	var arm_lx := -swing * 0.9
	var arm_rx := swing * 0.9
	var arm_lz := 0.16
	var arm_rz := -0.16
	# Carrying a stack on the back: both arms up, steadying it.
	arm_lx = lerpf(arm_lx, -2.75 + sin(_phase) * 0.06 * ratio, _carry_blend)
	arm_rx = lerpf(arm_rx, -2.75 - sin(_phase) * 0.06 * ratio, _carry_blend)
	arm_lz = lerpf(arm_lz, -0.12, _carry_blend)
	arm_rz = lerpf(arm_rz, 0.12, _carry_blend)
	# Pushing / holding something in front.
	arm_lx = lerpf(arm_lx, -1.25, _front_blend)
	arm_rx = lerpf(arm_rx, -1.25, _front_blend)

	var bob := absf(sin(_phase)) * 0.07 * ratio
	var lean := 0.12 * ratio
	var jump := 0.0
	var spin := 0.0
	var breathe := sin(_time * 2.1) * 0.014 * idle

	# Tool actions.
	if _action != &"":
		var dur: float = ACTIONS[_action]
		_action_t += delta
		var t := clampf(_action_t / dur, 0.0, 1.0)
		match _action:
			&"swipe":
				arm_rx = -1.25
				arm_rz = lerpf(-1.05, 0.75, smoothstep(0.1, 0.8, t))
				lean += 0.1
			&"chop", &"mine":
				var strike := smoothstep(0.45, 0.72, t)
				var raise := smoothstep(0.0, 0.4, t) * (1.0 - strike)
				arm_rx = lerpf(-0.9, -2.9, raise)
				arm_lx = lerpf(-0.9, -2.7, raise)
				arm_rz = 0.22
				arm_lz = -0.22
				lean += strike * (0.3 if _action == &"mine" else 0.22) - raise * 0.12
			&"hammer":
				arm_rx = lerpf(-1.75, -0.95, smoothstep(0.35, 0.7, t))
				lean += 0.12
			&"pour":
				arm_rx = -1.35
				arm_rz = -0.3 - sin(t * PI) * 0.55
				lean += 0.1
			&"celebrate":
				jump = sin(t * PI) * 0.34
				arm_lx = -2.9
				arm_rx = -2.9
				arm_lz = 0.5
				arm_rz = -0.5
				leg_a = -0.35 * sin(t * PI)
				leg_b = 0.35 * sin(t * PI)
			&"spin":
				spin = t * TAU
				jump = sin(t * PI) * 0.12
		if _action_t >= dur:
			if _action_loop:
				_action_t = 0.0
			else:
				_action = &""
				_hold_tool(false)

	# Sleeping: sitting down, legs out, hat over the eyes.
	if _sleep > 0.0:
		leg_a = lerpf(leg_a, -1.5, _sleep)
		leg_b = lerpf(leg_b, -1.5, _sleep)
		arm_lx = lerpf(arm_lx, -0.25, _sleep)
		arm_rx = lerpf(arm_rx, -0.25, _sleep)
		lean = lerpf(lean, -0.06, _sleep)
		breathe = lerpf(breathe, sin(_time * 1.3) * 0.02, _sleep)
	var sit := _sleep * 0.34

	leg_l.rotation.x = leg_a
	leg_r.rotation.x = leg_b
	leg_l.position.y = CharacterParts.HIP_Y - sit + jump
	leg_r.position.y = CharacterParts.HIP_Y - sit + jump
	body.position.y = bob - sit + jump
	body.rotation.x = lean
	body.rotation.y = spin
	leg_l.rotation.y = spin
	leg_r.rotation.y = spin
	body.scale.y = 1.0 + breathe
	arm_l.rotation = Vector3(arm_lx, 0, arm_lz)
	arm_r.rotation = Vector3(arm_rx, 0, arm_rz)

	# Idle look-around.
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(2.5, 6.0)
		_look_yaw = randf_range(-0.55, 0.55) if randf() < 0.6 else 0.0
	var want_yaw := _look_yaw * idle * (1.0 - _sleep) if _action == &"" else 0.0
	head.rotation.y = lerp_angle(head.rotation.y, want_yaw, minf(1.0, delta * 5.0))
	head.rotation.x = lerpf(-lean * 0.6 - head_tilt, 0.42, _sleep)
	hat_node.position = Vector3(0, -0.1, 0.07) * _sleep
	hat_node.rotation.x = 0.5 * _sleep
	_update_face()


## Poses the rig without time passing (portraits, the first frame).
func snap() -> void:
	animate(0.0, 0.0)
