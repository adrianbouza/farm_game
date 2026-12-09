class_name Coach
extends PanelContainer
## Play-test 5: the guide. One short line at a time ("Walk into the tall
## grass to cut it"), with a marker on the ground where it happens, a dotted
## line from the farmer to it and the HUD's arrow when it is off screen.
## During a farm's first steps it is always there; later it comes up for a few
## seconds whenever the next thing to do changes, or when the goal note is
## tapped. The steps themselves come from GoalTracker.coach_step().
## Play-test 7: the cross at the end of the line turns the guide (and the tip
## cards) off; Settings > "Guide and tips" turns them back on.
## Play-test 8: the tutorial ends with the first customer served. From then on
## the guide comes up only when asked: the "?" badge (bottom left, while the
## line is hidden) keeps it on, step after step, until its cross is tapped.

const POLL := 0.35
## How long the line stays up after the goal note is tapped (play-test 8:
## steps no longer pop up by themselves once the tutorial is over).
const SHOW_TIME := 14.0
## The first steps end with this goal (play-test 8: the first customer served;
## the checkout sets the flag itself, so it ends even with the guide off).
const LAST_FIRST_STEP := "counter_served_1"
const MAX_WIDTH := 560.0
const HELP_SIZE := 64.0

var _icon: TextureRect
var _label: Label
var _hand: Control
var _poll: float = 0.0
var _key: String = ""
var _pos: Variant = null
var _left: float = 0.0
var _beacon: Node3D
var _t: float = 0.0
## Play-test 8: the player asked for the guide with the "?" badge.
var follow: bool = false
var help: WoodBadge


func _ready() -> void:
	theme_type_variation = "TagPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_hand = Control.new()
	_hand.custom_minimum_size = Vector2(34, 34)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.draw.connect(func() -> void:
		# A gold arrow pointing at the words' subject: "here".
		var c := _hand.size * 0.5
		var pts := PackedVector2Array([c + Vector2(13, 0), c + Vector2(-7, -11), c + Vector2(-3, 0), c + Vector2(-7, 11)])
		_hand.draw_colored_polygon(pts, UiKit.GOLD)
		pts.append(pts[0])
		_hand.draw_polyline(pts, UiKit.INK, 3.0, true))
	row.add_child(_hand)
	_icon = UiKit.icon_rect(null, 34)
	_icon.visible = false
	row.add_child(_icon)
	_label = UiKit.wrapped("", 20)
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_label)
	var off := UiKit.close_button("Turn off the guide")
	off.name = "Off"
	off.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	off.pressed.connect(turn_off)
	row.add_child(off)
	EventBus.goal_changed.connect(func() -> void: _poll = 0.0)
	Loc.language_changed.connect(func(_code: String) -> void: _key = "")
	help = WoodBadge.new("help", HELP_SIZE)
	help.name = "HelpBadge"
	help.tooltip_text = "Guide"
	help.visible = false
	help.pressed.connect(ask)
	_add_help.call_deferred()


func _add_help() -> void:
	if get_parent() != null and help.get_parent() == null:
		get_parent().add_child(help)


## The "?" badge: the guide comes back (on again if Settings had it off) and
## stays, step after step, until its cross is tapped.
func ask() -> void:
	AudioManager.play("click")
	if not enabled():
		ProfileManager.set_setting("guide", true)
	follow = true
	_key = ""
	_poll = 0.0


## Is the guide on (Settings > "Guide and tips")?
static func enabled() -> bool:
	return bool(ProfileManager.get_setting("guide"))


## The cross on the line. During the tutorial: no more guide or tips until
## Settings (or the "?" badge) turns them on. After it: the line goes until the
## "?" is tapped again.
func turn_off() -> void:
	AudioManager.play("click")
	follow = false
	_left = 0.0
	if first_steps():
		ProfileManager.set_setting("guide", false)
		EventBus.banner.emit(tr("Guide off. Turn it back on in Settings."))
	_hide()


## True during a farm's first steps (the guide never hides).
static func first_steps() -> bool:
	return not GameState.flags.has("coach_done")


## The line on screen now ("" when hidden), for the tests.
func showing() -> String:
	return _key if visible else ""


func target() -> Variant:
	return _pos


## Brings the current step back up (the goal note was tapped).
func remind() -> void:
	_left = SHOW_TIME
	_key = ""
	_poll = 0.0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_t += real
	_left -= real
	_poll -= real
	if _poll <= 0.0:
		_poll = POLL
		_refresh()
	if _beacon != null and is_instance_valid(_beacon) and _beacon.visible:
		var ring := _beacon.get_node("Ring") as Node3D
		var arrow := _beacon.get_node("Arrow") as Node3D
		var s := 1.0 + 0.16 * sin(_t * 4.0)
		ring.scale = Vector3(s, 1.0, s)
		arrow.position.y = 2.3 + 0.22 * absf(sin(_t * 3.2))
		arrow.rotation.y += real * 2.0
	_place()


func _refresh() -> void:
	if GameState.world() == null or not enabled():
		_hide()
		return
	if first_steps() and GameState.goals_done.has(LAST_FIRST_STEP):
		GameState.flags["coach_done"] = true
	var step := GoalTracker.coach_step()
	if step.is_empty():
		_hide()
		return
	var key: String = String(step["key"]) + "|" + String(step["arg"])
	var pos: Variant = step["pos"]
	if key != _key:
		_key = key
		# The finished English sentence is translated as a whole: a template with
		# a %s in it is no key of its own (see PatternTranslation).
		var text := String(step["key"])
		if text.contains("%s"):
			text = text % String(step["arg"])
		_label.text = tr(text)
		_icon.texture = UiKit.item_icon(step["icon"]) if step["icon"] != &"" else null
		_icon.visible = _icon.texture != null
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
		if first_steps():
			AudioManager.play("pop", 1.25, -10.0)
		_guide_to(pos)
	_pos = pos
	var on := first_steps() or follow or _left > 0.0
	visible = on
	_show_beacon(pos if on else null)


func _hide() -> void:
	visible = false
	_key = ""
	_pos = null
	_show_beacon(null)


## A dotted line from the farmer and the HUD's arrow, when the place is not close.
func _guide_to(pos: Variant) -> void:
	var p := GameState.player()
	var main := GameState.world()
	if pos == null or p == null or main == null:
		return
	var at: Vector3 = pos
	if p.global_position.distance_to(at) < 5.0:
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("asked_the_way") and bool(hud.call("asked_the_way")):
		return
	GuideLine.draw(main, p.global_position, at, GuideLine.SHOW_S)
	if hud != null and hud.has_method("point_at"):
		hud.call("point_at", at)


func _show_beacon(pos: Variant) -> void:
	var main := GameState.world()
	if pos == null or main == null:
		if _beacon != null and is_instance_valid(_beacon):
			_beacon.visible = false
		return
	if _beacon == null or not is_instance_valid(_beacon) or _beacon.get_parent() != main:
		_beacon = _make_beacon()
		main.add_child(_beacon)
	_beacon.visible = true
	var at: Vector3 = pos
	_beacon.global_position = Vector3(at.x, 0.0, at.z)


## A gold ring on the ground and a bouncing arrow over it.
static func _make_beacon() -> Node3D:
	var root := Node3D.new()
	root.name = "CoachBeacon"
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.78
	torus.rings = 24
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffcf3f")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.render_priority = 4
	torus.material = mat
	ring.mesh = torus
	ring.position.y = 0.09
	ring.scale.y = 0.25
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var arrow := MeshKit.instance([
		MeshKit.box(Vector3(0.2, 0.42, 0.2), Vector3(0, 0.55, 0), Color("ffcf3f")),
		ModelsV2.prism(0.2, 0.62, 0.42, Vector3(0, 0.0, 0), Color("ffcf3f")),
	], "coach_arrow")
	arrow.name = "Arrow"
	arrow.rotation.x = PI          # point down
	arrow.position.y = 2.3
	(arrow as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arrow)
	return root


## Bottom centre of the HUD, above the tip card when one is up.
func _place() -> void:
	_place_help()
	if not visible:
		return
	var parent := get_parent() as Control
	if parent == null:
		return
	var area := parent.size
	var hud := get_tree().get_first_node_in_group("hud")
	var free: Rect2 = hud.call("coach_area") if hud != null and hud.has_method("coach_area") else Rect2(Vector2.ZERO, area)
	var w := minf(MAX_WIDTH, free.size.x)
	custom_minimum_size.x = w
	# Room for the arrow, the icon and the Off cross beside the words.
	_label.custom_minimum_size.x = maxf(80.0, w - 200.0)
	reset_size()
	size.x = w
	position = Vector2(free.position.x + (free.size.x - w) * 0.5, free.end.y - size.y)


## Play-test 8: the "?" sits at the bottom left of the guide's space while the
## line is hidden (after the tutorial, or with the guide turned off).
func _place_help() -> void:
	if help == null or help.get_parent() == null:
		return
	var want := GameState.world() != null and not visible and (not first_steps() or not enabled())
	help.visible = want
	if not want:
		return
	var parent := get_parent() as Control
	var hud := get_tree().get_first_node_in_group("hud")
	var free: Rect2 = hud.call("coach_area") if hud != null and hud.has_method("coach_area") else Rect2(Vector2.ZERO, parent.size)
	help.position = Vector2(free.position.x, free.end.y - HELP_SIZE)
