class_name SpeechBubble
extends Node3D
## A comic speech bubble over somebody's head: paper with an ink outline and
## a tail, sized to what is said (play-test 23: "a funny conversation bubble
## of him angry should appear" when the neighbour catches the farmer at his
## marco). It pops in, shakes while it is an angry one, and goes by itself.

const TEXT_SIZE := 52
const PIXEL := 0.006
const HEIGHT := 0.66                 # metres
const PAD := 0.3                     # metres of paper left and right of the words
const LINE := 0.035                  # the ink outline, metres
const PAPER := Color("fffaf0")
const ANGRY_INK := Color("b3261e")
const TAIL := 0.26                   # metres
const PX_PER_M := 150.0

var _body: Node3D
var _paper: Sprite3D
var _ink: Sprite3D
var _tail: Sprite3D
var _label: Label3D
var _left: float = 0.0
var _age: float = 0.0
var _angry: bool = false
var _text: String = ""

static var _tail_tex: ImageTexture


## A bubble that floats `height` metres over `host`.
static func over(host: Node3D, height: float = 2.6) -> SpeechBubble:
	var b := SpeechBubble.new()
	b.name = "SpeechBubble"
	b.position.y = height
	host.add_child(b)
	return b


func _init() -> void:
	_body = Node3D.new()
	add_child(_body)
	_ink = UiKit.sprite3d(null, HEIGHT + LINE * 2.0, 7)
	_body.add_child(_ink)
	_paper = UiKit.sprite3d(null, HEIGHT, 8)
	_body.add_child(_paper)
	_tail = UiKit.sprite3d(_tail_texture(), TAIL, 9)
	_tail.offset = Vector2(0, -(HEIGHT * 0.5 + TAIL * 0.5 - LINE * 1.5) / _tail.pixel_size)
	_body.add_child(_tail)
	_label = UiKit.ink_label3d("", TEXT_SIZE)
	_label.pixel_size = PIXEL
	_label.render_priority = 10
	_body.add_child(_label)
	visible = false


## The tail: a paper triangle with ink on its two sloping sides.
static func _tail_texture() -> ImageTexture:
	if _tail_tex != null:
		return _tail_tex
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		# (the width falls from the whole square at the top to a point at the bottom)
		var half := (1.0 - float(y) / n) * n * 0.36
		for x in n:
			var d := absf(x + 0.5 - n * 0.42 - float(y) * 0.12) - half
			var c := Color(0, 0, 0, 0)
			if d < -3.5:
				c = PAPER
			elif d < 0.5:
				c = UiKit.INK
				c.a = clampf(0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	_tail_tex = ImageTexture.create_from_image(img)
	return _tail_tex


## Says `text` for `seconds`. An angry bubble has red words and shakes.
func say(text: String, seconds: float = 3.0, angry: bool = false) -> void:
	_text = text
	_angry = angry
	_left = seconds
	_age = 0.0
	_label.text = text
	_label.modulate = ANGRY_INK if angry else UiKit.INK
	var width := UiKit.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x * PIXEL + PAD * 2.0
	width = maxf(width, HEIGHT * 1.3)
	var w := int(round(width * PX_PER_M))
	var h := int(round(HEIGHT * PX_PER_M))
	var line := int(round(LINE * PX_PER_M))
	_paper.texture = UiKit.rounded_texture(w, h, h * 0.42, PAPER)
	_paper.pixel_size = HEIGHT / h
	_ink.texture = UiKit.rounded_texture(w + line * 2, h + line * 2, h * 0.42 + line, UiKit.INK)
	_ink.pixel_size = HEIGHT / h
	visible = true
	_body.scale = Vector3.ONE * 0.2


func is_talking() -> bool:
	return visible and _left > 0.0


func text() -> String:
	return _text if is_talking() else ""


func hush() -> void:
	_left = 0.0
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	_left -= delta
	if _left <= 0.0:
		visible = false
		return
	# Pops in with a little overshoot, and shrinks away at the end.
	var k := minf(1.0, _age / 0.16)
	var size := 1.0 + 0.18 * sin(k * PI) if k < 1.0 else 1.0
	size *= lerpf(0.2, 1.0, k)
	if _left < 0.15:
		size *= _left / 0.15
	_body.scale = Vector3.ONE * maxf(0.05, size)
	if _angry and _age < 1.2:
		var shake := (1.0 - _age / 1.2) * 0.05
		_body.position = Vector3(sin(_age * 61.0) * shake, cos(_age * 47.0) * shake, 0)
	else:
		_body.position = Vector3.ZERO
