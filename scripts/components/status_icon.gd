class_name StatusIcon
extends Node3D
## Small world-space icon above anything that needs attention. Drawn on top of
## everything so it can be read from anywhere on screen; fades in and out.

enum Kind { NONE, NEED, FULL, SLEEP, CLOCK }

const COLORS := {
	Kind.NEED: Color("ef5350"), Kind.FULL: Color("f39a3c"),
	Kind.SLEEP: Color("7e8ad6"), Kind.CLOCK: Color("ef5350"),
}

var kind: Kind = Kind.NONE
## v5 (6.2): the Farm Director holds this need back: no icon is shown.
var muted: bool = false

var _bg: Sprite3D
var _label: Label3D
var _alpha: float = 0.0
var _t: float = 0.0
var _base_y: float = 0.0


func _init() -> void:
	_bg = UiKit.sprite3d(UiKit.rounded_texture(96, 96, 48, Color.WHITE), 0.62, 7)
	add_child(_bg)
	_label = UiKit.label3d("!", 58)
	_label.outline_size = 0
	_label.render_priority = 8
	add_child(_label)
	visible = false


func _ready() -> void:
	_base_y = position.y


static func attach(to: Node3D, height: float) -> StatusIcon:
	var s := StatusIcon.new()
	s.position.y = height
	to.add_child(s)
	return s


func set_kind(k: Kind, text: String = "") -> void:
	if k == kind and (text == "" or text == _label.text):
		return
	kind = k
	if k == Kind.NONE:
		return
	_bg.modulate = COLORS[k]
	if text == "":
		text = {Kind.NEED: "!", Kind.FULL: "FULL", Kind.SLEEP: "Zzz", Kind.CLOCK: "0:59"}[k]
	_label.text = text
	_label.font_size = 58 if text.length() <= 1 else 30


func _process(delta: float) -> void:
	var target := 0.0 if (kind == Kind.NONE or muted) else 1.0
	if is_equal_approx(_alpha, target):
		if target == 0.0:
			visible = false
			return
	else:
		_alpha = move_toward(_alpha, target, delta * 4.0)
		visible = _alpha > 0.01
		_bg.modulate.a = _alpha
		_label.modulate.a = _alpha
	_t += delta
	position.y = _base_y + sin(_t * 3.0) * 0.07
