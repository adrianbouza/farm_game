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
## Play-test 11: one card, where the goal note was (the note hides while the
## card is up): the goal on a small first line, then what to do now, left
## aligned. Its button says "Got it": it puts this step away, nothing more (the
## cross had read as "turn all help off"). The next step comes up as usual
## during the first steps; the "?" badge brings a step back. Turning the guide
## off is in Settings > "Guide and tips".

const POLL := 0.35
## How long the line stays up after the goal note is tapped (play-test 8:
## steps no longer pop up by themselves once the tutorial is over).
const SHOW_TIME := 14.0
## The first steps end with this goal (play-test 8: the first customer served;
## the checkout sets the flag itself, so it ends even with the guide off).
const LAST_FIRST_STEP := "counter_served_1"
const MAX_WIDTH := 560.0
## Play-test 11: the step's text size, and the smaller one when the card
## would reach the middle of the screen (where the farmer stands).
const TEXT := 19
const TEXT_SMALL := 16
const OK_HEIGHT := 40.0
## The card ends above this share of the screen's height, or else it narrows
## to a column left of this share of its width (a phone on its side).
const MIDDLE_TOP := 0.38
const MIDDLE_LEFT := 0.35
const HELP_SIZE := 64.0

var _icon: TextureRect
var _label: Label
## The goal this step belongs to (small, over the step).
var _goal: Label
var _ok: Button
## The step put away with "Got it" (it stays away until the step changes).
var _dismissed: String = ""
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
	theme_type_variation = "NotePanel"        # the goal note's paper: it takes the note's place
	mouse_filter = Control.MOUSE_FILTER_STOP     # (taps on the card do not reach the farm)
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	# The goal and "Got it" on top, the step under them across the whole card
	# (beside the button, the words were squeezed a word a line on a phone).
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_goal = UiKit.label("", 16, "MutedLabel")
	_goal.name = "Goal"
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # (two lines at most)
	_goal.max_lines_visible = 2
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_goal)
	_ok = UiKit.button("Got it", "green", Vector2(0, OK_HEIGHT), 17)
	_ok.name = "GotIt"
	_ok.tooltip_text = "Hide this step"
	_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ok.pressed.connect(got_it)
	head.add_child(_ok)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	_hand = Control.new()
	_hand.custom_minimum_size = Vector2(30, 30)
	_hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.draw.connect(func() -> void:
		# A gold arrow pointing at the words' subject: "here".
		var c := _hand.size * 0.5
		var pts := PackedVector2Array([c + Vector2(12, 0), c + Vector2(-6, -10), c + Vector2(-2, 0), c + Vector2(-6, 10)])
		_hand.draw_colored_polygon(pts, UiKit.GOLD)
		pts.append(pts[0])
		_hand.draw_polyline(pts, UiKit.INK, 3.0, true))
	row.add_child(_hand)
	_icon = UiKit.icon_rect(null, 32)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.visible = false
	row.add_child(_icon)
	_label = UiKit.wrapped("", TEXT)
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_label)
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
	_dismissed = ""
	_key = ""
	_poll = 0.0


## Is the guide on (Settings > "Guide and tips")?
static func enabled() -> bool:
	return bool(ProfileManager.get_setting("guide"))


## Play-test 11: "Got it" puts this step away (the farmer has read it). The
## next step comes up by itself during the first steps; after them the guide
## waits for the "?" again. The guide stays on.
func got_it() -> void:
	AudioManager.play("click")
	_dismissed = _key
	follow = false
	_left = 0.0
	if not GameState.flags.has("guide_got_it"):
		GameState.flags["guide_got_it"] = true
		EventBus.banner.emit(tr("Tap ? to see the guide again"))
	visible = false


## Turns the guide off. During the tutorial: no more guide or tips until
## Settings (or the "?" badge) turns them on. After it: the line goes until the
## "?" is tapped again. (Play-test 11: the card no longer has a button for
## this; Settings > "Guide and tips" does it.)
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
	_dismissed = ""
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
	_place(real)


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
		modulate.a = 0.0           # (fades in, in _place)
		if first_steps():
			AudioManager.play("pop", 1.25, -10.0)
		_guide_to(pos)
	_pos = pos
	_goal.text = _goal_text()
	_goal.visible = _goal.text != ""
	var on := first_steps() or follow or _left > 0.0
	# (put away with "Got it": the marker on the ground stays during the first steps)
	visible = on and key != _dismissed
	_show_beacon(pos if on and (visible or first_steps()) else null)


## The goal this step is for, as the goal note says it ("" when there is none).
func _goal_text() -> String:
	var g := GoalTracker.current()
	if g == null:
		return ""
	return tr(GoalTracker.text(g))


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


## Play-test 11: top left, where the goal note is (the HUD hides the note
## while the card is up), as wide as the HUD allows.
func _place(real: float = 0.0) -> void:
	_place_help()
	if not visible:
		return
	var parent := get_parent() as Control
	if parent == null:
		return
	var hud := get_tree().get_first_node_in_group("hud")
	# Play-test 11: a toast that finds no room beside the card shows over it,
	# the card faded out until it is gone (about 2 s).
	var yields: bool = hud != null and hud.has_method("guide_yields") and hud.call("guide_yields")
	modulate.a = move_toward(modulate.a, 0.0 if yields else 1.0, real * 5.0)
	_ok.mouse_filter = Control.MOUSE_FILTER_IGNORE if yields else Control.MOUSE_FILTER_STOP
	var slot: Rect2 = hud.call("guide_slot") if hud != null and hud.has_method("guide_slot") else Rect2(Vector2(16, 90), Vector2(parent.size.x * 0.6, 0))
	var w := minf(MAX_WIDTH, slot.size.x)
	# Play-test 11: kept out of the middle of the screen. Too tall, it uses
	# smaller words; on a phone on its side it becomes a column on the left.
	var view := get_viewport().get_visible_rect().size
	var origin := parent.global_position + slot.position
	var px := TEXT
	if origin.y + _height(w, TEXT) > view.y * MIDDLE_TOP:
		px = TEXT_SMALL
		if view.x > view.y and origin.y + _height(w, TEXT_SMALL) > view.y * MIDDLE_TOP:
			w = clampf(view.x * MIDDLE_LEFT - 6.0 - origin.x, 200.0, w)
	if _label.get_theme_font_size("font_size") != px:
		_label.add_theme_font_size_override("font_size", px)
	custom_minimum_size.x = w
	_label.custom_minimum_size.x = _text_width(w)
	_goal.custom_minimum_size.x = _goal_width(w)
	reset_size()
	size.x = w
	position = slot.position


## Width of the step's words in a card `w` wide (beside the arrow and the icon).
func _text_width(w: float) -> float:
	var chrome := get_theme_stylebox("panel").get_minimum_size().x if has_theme_stylebox("panel") else 24.0
	return maxf(80.0, w - chrome - 38.0 - (40.0 if _icon.visible else 0.0) - 2.0)


## Width of the goal beside the "Got it" button.
func _goal_width(w: float) -> float:
	var chrome := get_theme_stylebox("panel").get_minimum_size().x if has_theme_stylebox("panel") else 24.0
	return maxf(60.0, w - chrome - _ok.get_combined_minimum_size().x - 10.0)


## Height of the card `w` wide with its words at `px`.
func _height(w: float, px: int) -> float:
	var chrome := get_theme_stylebox("panel").get_minimum_size().y if has_theme_stylebox("panel") else 24.0
	var font := _label.get_theme_font("font")
	var text_h := font.get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, _text_width(w), px).y
	text_h += maxf(0.0, text_h / maxf(1.0, font.get_height(px)) - 1.0) * float(_label.get_theme_constant("line_spacing"))
	var goal_font := _goal.get_theme_font("font")
	var goal_h := minf(goal_font.get_multiline_string_size(_goal.text, HORIZONTAL_ALIGNMENT_LEFT, _goal_width(w), 16).y, goal_font.get_height(16) * 2.0)
	return chrome + maxf(OK_HEIGHT, goal_h) + 2.0 + maxf(text_h, 32.0)


## Play-test 8: the "?" sits at the bottom left of the guide's space while the
## line is hidden (after the tutorial, or with the guide turned off).
func _place_help() -> void:
	if help == null or help.get_parent() == null:
		return
	# (play-test 11: also during the first steps, once a step was put away)
	var want := GameState.world() != null and not visible
	help.visible = want
	if not want:
		return
	var hud := get_tree().get_first_node_in_group("hud")
	help.position = hud.call("help_spot") if hud != null and hud.has_method("help_spot") else Vector2(16, 160)
