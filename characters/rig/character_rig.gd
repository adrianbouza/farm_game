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
const ACTIONS := {&"pick": 0.3, &"swipe": 0.36, &"chop": 0.55, &"mine": 0.7, &"hammer": 0.32, &"pour": 0.9, &"celebrate": 0.6, &"spin": 0.5,
	# Play-test 21: working a field block: the hoe, a handful of scraps thrown down, seed cast from the hand.
	&"hoe": 0.6, &"toss": 0.42, &"sow": 0.64}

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
## Play-test 14: knees (the shin and the boot hang from them).
var knee_l: Node3D
var knee_r: Node3D
## Play-test 18: the arms bend (they were one stiff length each).
var elbow_l: Node3D
var elbow_r: Node3D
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
## Play-test 21: a tool held only while an action plays (the farmer's hoe, axe,
## pickaxe and sickle: they carry none otherwise).
var _tool: Node3D
var _tool_id: String = ""

var _phase: float = 0.0
var _time: float = 0.0
var _carry_blend: float = 0.0
var _front_blend: float = 0.0
var _action: StringName = &""
var _action_t: float = 0.0
var _action_loop: bool = false
var _sleep: float = 0.0
## Play-test 25: sitting down awake (a worker resting by the hut): the
## sleeper's seat, with the head up and the hat where it belongs.
var _sitting: bool = false
var _nod: float = 0.0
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
	knee_l = _node("KneeL", leg_l, Vector3(0, CharacterParts.KNEE_Y, 0))
	knee_r = _node("KneeR", leg_r, Vector3(0, CharacterParts.KNEE_Y, 0))
	# The lower-leg parts are built in hip space: undo the knee's offset.
	var lower_l := _node("", knee_l, Vector3(0, -CharacterParts.KNEE_Y, 0))
	var lower_r := _node("", knee_r, Vector3(0, -CharacterParts.KNEE_Y, 0))
	lower_l.name = "Lower"
	lower_r.name = "Lower"
	elbow_l = _node("ElbowL", arm_l, Vector3(0, CharacterParts.ELBOW_Y, 0))
	elbow_r = _node("ElbowR", arm_r, Vector3(0, CharacterParts.ELBOW_Y, 0))
	# (As the lower legs: the forearms are built in shoulder space.)
	var fore_l := _node("", elbow_l, Vector3(0, -CharacterParts.ELBOW_Y, 0))
	var fore_r := _node("", elbow_r, Vector3(0, -CharacterParts.ELBOW_Y, 0))
	fore_l.name = "Lower"
	fore_r.name = "Lower"
	hand_slot = _node("HandSlot", fore_r, Vector3(0, -CharacterParts.ARM_LEN - 0.04, 0.03))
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
	_slots["ForearmL"] = _node("Forearm", fore_l)
	_slots["ForearmR"] = _node("Forearm", fore_r)
	_slots["LegL"] = _node("Leg", leg_l)
	_slots["LegR"] = _node("Leg", leg_r)
	_slots["ShinL"] = _node("Shin", lower_l)
	_slots["ShinR"] = _node("Shin", lower_r)
	_slots["BootL"] = _node("Boot", lower_l)
	_slots["BootR"] = _node("Boot", lower_r)
	_face = MeshInstance3D.new()
	_face.name = "Face"
	_face.mesh = CharacterParts.face_mesh()
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(_face)
	_phase = randf() * TAU
	_time = randf() * 10.0


func _node(node_name: String, parent: Node, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	if node_name != "":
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
	var fore_parts := CharacterParts.forearm(top, acc)
	_set_part("ForearmL", "forearm", top, fore_parts, "g" if acc.has("gloves") else "")
	_set_part("ForearmR", "forearm", top, fore_parts, "g" if acc.has("gloves") else "")
	# (play-test 14: built per side, so pockets and stripes face outwards)
	var pads := "k" if acc.has("knee_pads") else ""
	_set_part("LegL", "leg", bottom, CharacterParts.leg(bottom, acc, 1.0), "L")
	_set_part("LegR", "leg", bottom, CharacterParts.leg(bottom, acc, -1.0), "R")
	_set_part("ShinL", "shin", bottom, CharacterParts.shin(bottom, acc, 1.0), "L" + pads)
	_set_part("ShinR", "shin", bottom, CharacterParts.shin(bottom, acc, -1.0), "R" + pads)
	_set_part("BootL", "boots", boots, CharacterParts.boot(boots, 1.0), "L")
	_set_part("BootR", "boots", boots, CharacterParts.boot(boots, -1.0), "R")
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	if slot == "Torso" or slot == "Skull":
		# The shadow is cast by a twin that is never drawn, in one plain
		# material for everybody (play-test 23: with a character's own palette
		# material in the shadow pass, a customer's head now and then threw a
		# shadow over half the farm for a few frames).
		var shade := MeshInstance3D.new()
		shade.name = "Shade"
		shade.mesh = mi.mesh
		shade.material_override = MeshKit.shade_material()
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		holder.add_child(shade)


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
## Play-test 21: `tool` (a prop's model id) is held in the hand while it plays.
func play(action: StringName, loop: bool = false, tool: String = "") -> void:
	if not ACTIONS.has(action):
		return
	if _action == action:
		_action_loop = loop      # already playing: keep going, do not restart
		return
	_action = action
	_action_t = 0.0
	_action_loop = loop
	_set_tool(tool)
	if tool == "" and action != &"celebrate" and action != &"spin" and action != &"pick" and action != &"toss" and action != &"sow":
		_hold_tool(true)


## Puts `id` in the hand for the action that plays ("" takes it away again).
## The rig's own tool, if it holds one in that hand, is out of sight meanwhile.
func _set_tool(id: String) -> void:
	if id == _tool_id:
		return
	if _tool != null:
		_tool.queue_free()
		_tool = null
	_tool_id = id
	if _prop != null and _prop.get_parent() == hand_slot:
		_prop.visible = id == ""
	if id == "":
		return
	_tool = MeshKit.model(id)
	_tool.name = "Tool"
	for mi in [_tool] + _tool.find_children("*", "GeometryInstance3D", true, false):
		if mi is GeometryInstance3D:
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tool.rotation_degrees = Vector3(90, 0, 0)     # tools point forward out of the fist
	hand_slot.add_child(_tool)


## The tool an action put in the hand ("" if none).
func tool_in_hand() -> String:
	return _tool_id


## Where the working hand is (world space).
func hand_position() -> Vector3:
	return hand_slot.global_position if hand_slot.is_inside_tree() else Vector3.ZERO


func stop_action() -> void:
	_action_loop = false


func is_playing(action: StringName) -> bool:
	return _action == action


func set_sitting(sitting: bool) -> void:
	_sitting = sitting


func is_sitting() -> bool:
	return _sitting and not _sleeping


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
	_sleep = move_toward(_sleep, 1.0 if _sleeping or _sitting else 0.0, delta * 3.5)
	_nod = move_toward(_nod, 1.0 if _sleeping else 0.0, delta * 3.5)
	var idle := 1.0 - minf(ratio * 3.0, 1.0)
	var run := smoothstep(0.35, 0.9, ratio)       # 0 = walking, 1 = running

	# Play-test 14: a softer gait. The thighs swing less, the knees bend as a
	# leg comes through (the foot kicks back when running) and stay a little
	# soft while it carries the body; the chest twists against the hips and
	# leans into a run. (It was two stiff sticks.)
	var s := sin(_phase)
	var c := cos(_phase)
	var thigh := lerpf(0.55, 0.72, run) * minf(ratio * 1.6, 1.0)
	var leg_a := s * thigh
	var leg_b := -s * thigh
	var bend := lerpf(0.55, 1.45, run) * minf(ratio * 2.0, 1.0)
	var knee_a := maxf(0.0, -c) * bend + 0.12 * ratio
	var knee_b := maxf(0.0, c) * bend + 0.12 * ratio
	var spread := 0.0
	# Play-test 18: a runner's arms. Each swings against its leg from the
	# shoulder, the elbow bent: nearly a right angle at a run, the hand
	# coming up to the chest in front and the elbow driving back behind;
	# loose and almost straight at a walk. The arms stay close to the body
	# and turn in a little, so the hands pump towards the middle. (They were
	# two straight sticks swinging like pendulums, spread wide at a run.)
	var moving := minf(ratio * 1.6, 1.0)
	var swing := s * lerpf(0.5, 0.78, run) * moving
	var arm_lx := -swing + 0.1 * run
	var arm_rx := swing + 0.1 * run
	var arm_lz := lerpf(0.16, 0.1, run)
	var arm_rz := -arm_lz
	var arm_ly := -0.28 * run
	var arm_ry := 0.28 * run
	var bent := 0.1 + lerpf(0.28, 1.2, run) * moving
	var elbow_a := bent + (maxf(0.0, s) * lerpf(0.3, 0.32, run) - maxf(0.0, -s) * 0.22 * run) * moving
	var elbow_b := bent + (maxf(0.0, -s) * lerpf(0.3, 0.32, run) - maxf(0.0, s) * 0.22 * run) * moving
	# Carrying a stack on the back: the hands hold its straps at the chest,
	# the elbows tucked in, giving a little with the stride. (Play-test 16
	# held it from below with straight arms behind the back; before that
	# both arms were up over the head.)
	arm_lx = lerpf(arm_lx, 0.3 - s * 0.12 * ratio, _carry_blend)
	arm_rx = lerpf(arm_rx, 0.3 + s * 0.12 * ratio, _carry_blend)
	arm_lz = lerpf(arm_lz, 0.2, _carry_blend)
	arm_rz = lerpf(arm_rz, -0.2, _carry_blend)
	arm_ly = lerpf(arm_ly, -0.38, _carry_blend)
	arm_ry = lerpf(arm_ry, 0.38, _carry_blend)
	elbow_a = lerpf(elbow_a, 2.15 + s * 0.1 * ratio, _carry_blend)
	elbow_b = lerpf(elbow_b, 2.15 - s * 0.1 * ratio, _carry_blend)
	# Pushing / holding something in front.
	arm_lx = lerpf(arm_lx, -1.25, _front_blend)
	arm_rx = lerpf(arm_rx, -1.25, _front_blend)
	arm_ly = lerpf(arm_ly, 0.0, _front_blend)
	arm_ry = lerpf(arm_ry, 0.0, _front_blend)
	elbow_a = lerpf(elbow_a, 0.15, _front_blend)
	elbow_b = lerpf(elbow_b, 0.15, _front_blend)

	# Up at the end of each stride, down as the legs pass; a dip when the
	# knees are bent.
	var bob := absf(s) * lerpf(0.03, 0.08, run) * ratio - 0.03 * ratio
	var lean := lerpf(0.06, 0.24, run) * ratio
	var twist := -s * lerpf(0.08, 0.16, run) * ratio
	var roll := c * 0.04 * ratio
	var squash := 0.0
	var jump := 0.0
	var spin := 0.0
	var dip := 0.0
	# Idle: breathing and a slow weight shift.
	var breathe := sin(_time * 2.1) * 0.014 * idle
	roll += sin(_time * 0.9) * 0.02 * idle

	# Tool actions (play-test 14: the whole body works: knees, hips, twist).
	# Play-test 16: an action blends in from the pose it starts in and back out
	# to the walk or the carry (it snapped there and back: every harvest threw
	# the arms up and down).
	if _action != &"":
		var dur: float = ACTIONS[_action]
		_action_t += delta
		var t := clampf(_action_t / dur, 0.0, 1.0)
		var base := [arm_lx, arm_rx, arm_lz, arm_rz, leg_a, leg_b, knee_a, knee_b, lean, twist, roll, dip, squash, jump, spread,
			arm_ly, arm_ry, elbow_a, elbow_b]
		if _action != &"pick":
			# A working arm is nearly straight, and square to the body.
			arm_ly = 0.0
			arm_ry = 0.0
			elbow_a = 0.15
			elbow_b = 0.15
		match _action:
			&"pick":
				# One hand reaches down to the plant, a small bob; the other
				# keeps hold of the load.
				var reach := sin(t * PI)
				arm_rx = lerpf(arm_rx, -1.15, reach)
				arm_rz = lerpf(arm_rz, -0.05, reach)
				arm_ry = lerpf(arm_ry, 0.0, reach)
				elbow_b = lerpf(elbow_b, 0.2, reach)
				lean += 0.32 * reach
				twist += 0.12 * reach
				knee_a += 0.3 * reach
				knee_b += 0.3 * reach
				dip = 0.06 * reach
			&"swipe":
				# A low sweep: wind up to the right, crouch, sweep across.
				var sweep := smoothstep(0.15, 0.75, t)
				var low := sin(t * PI)
				arm_rx = -1.2 - 0.2 * low
				arm_rz = lerpf(-1.15, 0.85, sweep)
				arm_lx = -0.5
				arm_lz = 0.5
				elbow_a = 0.7
				elbow_b = 0.3
				twist = lerpf(0.4, -0.45, sweep)
				lean += 0.18 + 0.15 * low
				leg_a = -0.35 * low
				leg_b = 0.15 * low
				knee_a = 0.45 * low
				knee_b = 0.6 * low
				dip = 0.07 * low
			&"toss":
				# A handful of scraps: the hand swings back, then forward and down, letting go.
				var throw := smoothstep(0.3, 0.7, t)
				var back := smoothstep(0.0, 0.3, t) * (1.0 - throw)
				arm_rx = lerpf(0.15, -1.7, throw) + 0.8 * back
				arm_rz = -0.28
				elbow_b = lerpf(0.5, 0.05, throw)
				arm_lx = -0.25
				arm_lz = 0.2
				elbow_a = 0.6
				lean += 0.08 + 0.3 * throw
				twist = 0.3 * back - 0.25 * throw
				knee_a = 0.25 * throw
				knee_b = 0.25 * throw
				dip = 0.03 * throw
			&"sow":
				# Seed cast from the hand: it dips to the bag at the hip, then
				# sweeps wide across the front, the body turning with it.
				var cast := smoothstep(0.3, 0.85, t)
				var dipin := sin(clampf(t / 0.3, 0.0, 1.0) * PI)
				arm_rx = lerpf(-0.55, -1.3, cast)
				arm_rz = lerpf(0.75, -1.05, cast)
				elbow_b = 0.9 * dipin + 0.15
				arm_lx = -0.55
				arm_lz = 0.3
				elbow_a = 1.1
				twist = lerpf(0.38, -0.42, cast)
				lean += 0.1
				leg_a = -0.16
				leg_b = 0.16
				knee_a = 0.12
				knee_b = 0.12
			&"chop", &"mine", &"hoe":
				# Feet apart; raise, a beat at the top, then strike and give at the knees.
				var strike := smoothstep(0.45, 0.72, t)
				var raise := smoothstep(0.0, 0.4, t) * (1.0 - strike)
				# (A hoe is not swung from over the head: a shorter lift, a deeper bow.)
				var top := -2.2 if _action == &"hoe" else -2.9
				arm_rx = lerpf(-0.9, top, raise)
				arm_lx = lerpf(-0.9, top + 0.2, raise)
				arm_rz = 0.22
				arm_lz = -0.22
				elbow_a = 0.15 + 0.55 * raise
				elbow_b = 0.15 + 0.55 * raise
				lean += strike * (0.42 if _action == &"hoe" else (0.34 if _action == &"mine" else 0.26)) - raise * 0.16
				spread = 0.14
				leg_a = -0.18
				leg_b = 0.18
				var give := strike * (1.0 - smoothstep(0.8, 1.0, t))
				knee_a = 0.15 + 0.45 * give
				knee_b = 0.15 + 0.45 * give
				dip = 0.06 * give - 0.02 * raise
				squash = -0.05 * give + 0.03 * raise
			&"hammer":
				# Half kneeling: one knee down, the hammer bounces.
				var hit := smoothstep(0.35, 0.7, t)
				arm_rx = lerpf(-1.9, -0.9, hit)
				arm_lx = -0.8
				elbow_a = 0.6
				elbow_b = lerpf(0.9, 0.2, hit)
				lean += 0.2 + 0.06 * hit
				leg_a = -1.0
				knee_a = 1.1
				leg_b = 0.4
				knee_b = 1.5
				dip = 0.16 + 0.02 * hit
			&"pour":
				# A step forward, the can tipping over.
				arm_rx = -1.35
				arm_rz = -0.3 - sin(t * PI) * 0.55
				arm_lx = -0.4
				elbow_a = 0.5
				elbow_b = 0.4
				lean += 0.14
				leg_a = -0.3
				knee_a = 0.3
				leg_b = 0.15
				knee_b = 0.1
				dip = 0.03
				roll = -0.08 * sin(t * PI)
			&"celebrate":
				# Squat, jump with the knees tucked, land soft.
				var air := sin(t * PI)
				var crouch := 1.0 - smoothstep(0.0, 0.25, t) + smoothstep(0.8, 1.0, t)
				jump = air * 0.38
				arm_lx = -2.9
				arm_rx = -2.9
				arm_lz = 0.5 + 0.3 * air
				arm_rz = -0.5 - 0.3 * air
				leg_a = -0.5 * air
				leg_b = -0.5 * air
				knee_a = 1.1 * air + 0.5 * crouch
				knee_b = 1.1 * air + 0.5 * crouch
				dip = 0.08 * crouch * (1.0 - air)
				squash = 0.06 * air - 0.06 * crouch * (1.0 - air)
			&"spin":
				spin = t * TAU
				jump = sin(t * PI) * 0.12
				arm_lz = 1.2
				arm_rz = -1.2
				arm_lx = 0.0
				arm_rx = 0.0
		var w := 1.0 if _action_loop else minf(smoothstep(0.0, 0.18, t), 1.0 - smoothstep(0.82, 1.0, t))
		if _action == &"pick" or _action == &"celebrate" or _action == &"spin":
			w = 1.0          # (these start and end in the base pose themselves)
		if w < 1.0:
			arm_lx = lerpf(base[0], arm_lx, w)
			arm_rx = lerpf(base[1], arm_rx, w)
			arm_lz = lerpf(base[2], arm_lz, w)
			arm_rz = lerpf(base[3], arm_rz, w)
			leg_a = lerpf(base[4], leg_a, w)
			leg_b = lerpf(base[5], leg_b, w)
			knee_a = lerpf(base[6], knee_a, w)
			knee_b = lerpf(base[7], knee_b, w)
			lean = lerpf(base[8], lean, w)
			twist = lerpf(base[9], twist, w)
			roll = lerpf(base[10], roll, w)
			dip = lerpf(base[11], dip, w)
			squash = lerpf(base[12], squash, w)
			jump = lerpf(base[13], jump, w)
			spread = lerpf(base[14], spread, w)
			arm_ly = lerpf(base[15], arm_ly, w)
			arm_ry = lerpf(base[16], arm_ry, w)
			elbow_a = lerpf(base[17], elbow_a, w)
			elbow_b = lerpf(base[18], elbow_b, w)
		if _action_t >= dur:
			if _action_loop:
				_action_t = 0.0
			else:
				_action = &""
				_hold_tool(false)
				_set_tool("")

	# Sleeping: sitting down, legs out, hat over the eyes.
	if _sleep > 0.0:
		leg_a = lerpf(leg_a, -1.5, _sleep)
		leg_b = lerpf(leg_b, -1.5, _sleep)
		knee_a = lerpf(knee_a, 0.15, _sleep)
		knee_b = lerpf(knee_b, 0.15, _sleep)
		arm_lx = lerpf(arm_lx, -0.25, _sleep)
		arm_rx = lerpf(arm_rx, -0.25, _sleep)
		arm_ly = lerpf(arm_ly, 0.0, _sleep)
		arm_ry = lerpf(arm_ry, 0.0, _sleep)
		elbow_a = lerpf(elbow_a, 0.5, _sleep)
		elbow_b = lerpf(elbow_b, 0.5, _sleep)
		lean = lerpf(lean, -0.06, _sleep)
		twist = lerpf(twist, 0.0, _sleep)
		roll = lerpf(roll, 0.0, _sleep)
		breathe = lerpf(breathe, sin(_time * 1.3) * 0.02, _sleep)
	var sit := _sleep * 0.34

	# A bent leg is shorter: the hips come down with the knees.
	var drop := dip + 0.06 * minf(minf(knee_a, knee_b), 1.0) * (1.0 - _sleep) * (1.0 if _action != &"" else 0.0)
	leg_l.rotation = Vector3(leg_a, spin, -spread)
	leg_r.rotation = Vector3(leg_b, spin, spread)
	knee_l.rotation.x = knee_a
	knee_r.rotation.x = knee_b
	leg_l.position.y = CharacterParts.HIP_Y - sit + jump - drop
	leg_r.position.y = CharacterParts.HIP_Y - sit + jump - drop
	body.position.y = bob - sit + jump - drop
	body.rotation = Vector3(lean, spin + twist, roll)
	body.scale.y = 1.0 + breathe + squash
	arm_l.rotation = Vector3(arm_lx, arm_ly, arm_lz)
	arm_r.rotation = Vector3(arm_rx, arm_ry, arm_rz)
	elbow_l.rotation.x = -elbow_a
	elbow_r.rotation.x = -elbow_b

	# Idle look-around.
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(2.5, 6.0)
		_look_yaw = randf_range(-0.55, 0.55) if randf() < 0.6 else 0.0
	var want_yaw := _look_yaw * idle * (1.0 - _sleep) if _action == &"" else 0.0
	want_yaw -= twist * 0.7          # the head keeps looking ahead
	head.rotation.y = lerp_angle(head.rotation.y, want_yaw, minf(1.0, delta * 5.0))
	head.rotation.x = lerpf(-lean * 0.6 - head_tilt, 0.42, minf(_sleep, _nod))
	hat_node.position = Vector3(0, -0.1, 0.07) * minf(_sleep, _nod)
	hat_node.rotation.x = 0.5 * minf(_sleep, _nod)
	_update_face()


## Poses the rig without time passing (portraits, the first frame).
func snap() -> void:
	animate(0.0, 0.0)
