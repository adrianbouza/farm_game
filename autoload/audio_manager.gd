extends Node
## Pooled SFX players + music, routed through "Music" and "SFX" buses.
## Sounds are the procedurally generated .wav files in res://audio (see
## tools/gen_audio.py); drop in replacements with the same file names.

const SFX_NAMES := ["pop", "thud", "cash", "kaching", "fanfare", "step", "happy", "unhappy", "click", "grind",
	"squelch", "chop", "mine", "cluck", "moo", "oink", "baa", "horn"]
const POOL_SIZE := 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _music_source: AudioStream
var _last_played: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	for n in SFX_NAMES:
		var path := "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	ProfileManager.settings_changed.connect(apply_settings)
	apply_settings()
	# The farm theme plays from the home screen onward.
	if ResourceLoader.exists("res://audio/music.wav"):
		play_music(load("res://audio/music.wav"))


## Starts (or keeps) a looping music track; each world brings its own.
func play_music(stream: AudioStream) -> void:
	if stream == null or stream == _music_source:
		return
	_music_source = stream
	_music.stream = looped(stream)
	if DisplayServer.get_name() != "headless":
		_music.play()


## Returns a looping copy of a WAV stream.
func looped(stream: AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav == null:
		return stream
	wav = wav.duplicate()
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


func get_stream(sfx: String) -> AudioStream:
	return _streams.get(sfx)


## Volumes are 0..100 sliders in the profile.
func apply_settings() -> void:
	_set_bus("Music", int(ProfileManager.get_setting("music_volume")))
	_set_bus("SFX", int(ProfileManager.get_setting("sfx_volume")))


func _set_bus(bus_name: String, percent: int) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(idx, percent <= 0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(percent / 100.0, 0.0001, 1.0)))


func play(sfx: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _streams.get(sfx)
	if stream == null:
		return
	# Throttle so a x20 debug time scale does not stack hundreds of voices.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sfx, -1000)) < 35:
		return
	_last_played[sfx] = now
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.volume_db = volume_db
	p.play()


## Short haptic tick on phones (toggle in settings).
func haptic(ms: int = 12) -> void:
	if bool(ProfileManager.get_setting("vibration")) and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		Input.vibrate_handheld(ms)
