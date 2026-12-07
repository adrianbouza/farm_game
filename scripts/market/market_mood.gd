class_name MarketMood
extends Node3D
## v5 (4.4): the farm shows its Busy level instead of a number. At level 4
## and 5 bunting hangs over the Farm Stand, a sign says "Busy day!" and the
## music is a little faster; at level 1 birds sing and the music slows down.

const BUNTING_COLOURS := [Color("e2574c"), Color("f2c14e"), Color("5aa9e6"), Color("7bc86c"), Color("f4f1de")]
const BUSY_PITCH := 1.04
const QUIET_PITCH := 0.97

## Half the length of the stand along X (the bunting spans it).
@export var half_length: float = 11.6

var _bunting: Node3D
var _sign: Node3D
var _bird_t: float = 8.0
var _chirp: AudioStreamWAV
var _shown: int = -1


func _ready() -> void:
	add_to_group("market_mood")
	_build()
	Adaptive.level_changed.connect(func(_l: int) -> void: refresh())
	refresh()


func _exit_tree() -> void:
	var music := AudioManager.music_player()
	if music != null:
		music.pitch_scale = 1.0


func is_busy() -> bool:
	return _bunting.visible


func is_quiet() -> bool:
	return _shown == 1


func _build() -> void:
	var K := MeshKit
	_bunting = Node3D.new()
	_bunting.name = "Bunting"
	var parts: Array = []
	var posts := [Vector3(-half_length, 0, 0), Vector3(half_length, 0, 0)]
	for p: Vector3 in posts:
		parts.append(K.box(Vector3(0.12, 3.4, 0.12), p + Vector3(0, 1.7, 0), Models.WOOD_D))
	var flags := int(half_length * 2.0 / 0.6)
	for i in flags + 1:
		var k := float(i) / flags
		var x := lerpf(-half_length, half_length, k)
		var sag := 0.55 * sin(k * PI)
		var y := 3.3 - sag
		parts.append(K.box(Vector3(0.62, 0.03, 0.03), Vector3(x, y, 0), Models.WOOD_D))
		parts.append(K.box(Vector3(0.3, 0.3, 0.03), Vector3(x, y - 0.2, 0), BUNTING_COLOURS[i % BUNTING_COLOURS.size()], Vector3(0, 0, 45)))
	var mi := K.instance(parts)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bunting.add_child(mi)
	add_child(_bunting)
	_sign = Node3D.new()
	_sign.name = "BusySign"
	_sign.position = Vector3(-half_length - 0.2, 0, 2.6)
	var board := K.instance([
		K.box(Vector3(0.1, 1.5, 0.1), Vector3(0, 0.75, 0), Models.WOOD_D),
		K.box(Vector3(1.5, 0.6, 0.08), Vector3(0, 1.5, 0), Models.WOOD)])
	_sign.add_child(board)
	var text := Label3D.new()
	text.text = "Busy day!"
	text.font_size = 56
	text.pixel_size = 0.005
	text.modulate = Color("5b3a1e")
	text.outline_size = 0
	text.position = Vector3(0, 1.5, 0.05)
	_sign.add_child(text)
	add_child(_sign)


func refresh() -> void:
	var level := Adaptive.level()
	_shown = level
	var busy := level >= 4
	if busy and not _bunting.visible and is_inside_tree():
		_bunting.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(_bunting, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bunting.visible = busy
	_sign.visible = busy
	var music := AudioManager.music_player()
	if music != null:
		music.pitch_scale = BUSY_PITCH if busy else (QUIET_PITCH if level == 1 else 1.0)


func _process(delta: float) -> void:
	if _shown != 1:
		return
	_bird_t -= delta
	if _bird_t <= 0.0:
		_bird_t = randf_range(5.0, 11.0)
		_sing()


## Two or three soft chirps, made in code (no audio file).
func _sing() -> void:
	if _chirp == null:
		_chirp = _make_chirp()
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.stream = _chirp
	p.volume_db = -14.0
	p.pitch_scale = randf_range(0.9, 1.25)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func _make_chirp() -> AudioStreamWAV:
	var rate := 22050
	var length := 0.5
	var frames := int(rate * length)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in frames:
		var t := float(i) / rate
		var note := fmod(t, 0.17)                      # three short notes
		var hz := 2600.0 + 1400.0 * sin(note * 38.0)
		phase += TAU * hz / rate
		var envelope := clampf(minf(note * 60.0, (0.12 - note) * 30.0), 0.0, 1.0)
		data.encode_s16(i * 2, int(sin(phase) * envelope * 0.35 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
