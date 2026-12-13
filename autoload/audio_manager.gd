extends Node
## Pooled SFX players + music, routed through the "Music" and "SFX" buses.
## Sound effects are the procedurally generated .wav files in res://audio
## (tools/gen_audio.py); the music loop is audio/music.ogg (OGG Vorbis, loop
## set by the importer; see devtools/encode_music.py).
##
## Music (v4, Section 3.2). One persistent player lives here, on the Music
## bus, and keeps running while the tree is paused:
##   - nothing is assumed to be playing until the first touch or key press:
##     that input starts (or restarts) the music;
##   - a watchdog looks every 2 s and starts the music again if it should be
##     playing and is not;
##   - the music pauses when the app loses focus or goes to the background and
##     comes back on focus-in / resume, each with a 1 s fade;
##   - changing track fades the old one out and the new one in (1 s each).
##   - v5 (Section 10.4): on phones, coming back from the background or from
##     an interruption (a call, Siri, an alarm) starts the stream again
##     instead of trusting a player that only thinks it is playing.
## The debug overlay shows debug_line(): playing yes/no, playback position,
## stream length, Music bus volume in dB and the last audio event; its
## "Test sound" button calls play_test_tone().
##
## iOS audio session (project.godot, audio/general/ios): category Playback
## (3) with "mix with others" on. The game is then heard with the ringer
## switch on silent, and the player's own music or podcast keeps playing.

const SFX_NAMES := ["pop", "thud", "cash", "kaching", "fanfare", "step", "happy", "unhappy", "click", "grind",
	"squelch", "chop", "mine", "cluck", "moo", "oink", "baa", "horn"]
const POOL_SIZE := 10
const MUSIC_PATH := "res://audio/music.ogg"
const FADE_TIME := 1.0
const WATCHDOG_INTERVAL := 2.0
const SILENT_DB := -40.0
const TEST_TONE_SECONDS := 0.6

## Tests turn this on to take the phone path of resume_music() on a desktop.
var restart_on_resume_override: bool = false

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
## The track that should be playing.
var _music_source: AudioStream
var _last_played: Dictionary = {}
## True once the player has touched the screen or pressed a key.
var _unlocked: bool = false
var _focused: bool = true
var _background: bool = false
var _fade: Tween
## True while the old track fades out before a new one starts.
var _changing: bool = false
var _watch: float = 0.0
var _last_event: String = "boot"
var _last_event_ms: int = 0
var _restarts: int = 0
var _last_restart_ms: int = -100000
var _paused_at: float = 0.0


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
	_music.name = "Music"
	_music.bus = "Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	# The playback type is left at the engine default (on the single-threaded
	# Web export that is "sample" playback through the browser).
	add_child(_music)
	ProfileManager.settings_changed.connect(apply_settings)
	apply_settings()
	# The farm theme plays from the home screen onward. On phones and in
	# browsers this first start may be dropped; the first input starts it again.
	if ResourceLoader.exists(MUSIC_PATH):
		play_music(load(MUSIC_PATH))


# ---------------------------------------------------------------- music
## Makes `stream` the current track (each world brings its own). The same
## track again is not restarted, but it is started if it is not playing.
func play_music(stream: AudioStream) -> void:
	if stream == null:
		return
	if stream == _music_source:
		ensure_music("same track")
		return
	var had_track := _music_source != null and _music.playing
	_music_source = stream
	if not had_track:
		_start_music("play")
		return
	# Cross-fade: the old track out, then the new one in.
	_note("track change")
	_kill_fade()
	_changing = true
	_fade = _new_fade()
	_fade.tween_property(_music, "volume_db", SILENT_DB, FADE_TIME)
	_fade.tween_callback(func() -> void: _start_music("track change"))


## Loops a stream: OGG and MP3 have a loop flag; a WAV gets loop points.
func looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
		return stream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
		return stream
	var wav := stream as AudioStreamWAV
	if wav == null:
		return stream
	wav = wav.duplicate()
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


## True if the settings ask for music (a track is chosen and the volume is above 0).
func music_wanted() -> bool:
	return _music_source != null and int(ProfileManager.get_setting("music_volume")) > 0


func music_playing() -> bool:
	return _music != null and _music.playing and not _music.stream_paused


func music_player() -> AudioStreamPlayer:
	return _music


func is_unlocked() -> bool:
	return _unlocked


## Starts the current track (from the beginning, or from `at` seconds),
## fading in over 1 s.
func _start_music(why: String, at: float = 0.0) -> void:
	if _music_source == null:
		return
	_kill_fade()
	_music.stream = looped(_music_source)
	_music.stream_paused = false
	_music.volume_db = SILENT_DB
	var length := _music.stream.get_length()
	_music.play(fposmod(at, length) if length > 0.0 and at > 0.0 else 0.0)
	_restarts += 1
	_note("start (%s)" % why)
	_fade = _new_fade()
	_fade.tween_property(_music, "volume_db", 0.0, FADE_TIME)


## Starts or unpauses the music if it should be playing and is not.
## Returns true if it had to do something.
func ensure_music(why: String) -> bool:
	if not music_wanted() or _background or not _focused:
		return false
	if _music.playing and not _music.stream_paused:
		return false
	if _music.stream_paused and _music.stream != null and _music.has_stream_playback():
		_kill_fade()
		_music.stream_paused = false
		_note("unpause (%s)" % why)
		_fade = _new_fade()
		_fade.tween_property(_music, "volume_db", 0.0, FADE_TIME)
		return true
	_start_music(why)
	return true


## Back in front after the background or an interruption (a phone call, Siri,
## an alarm, the lock screen). On phones and in browsers the system may have
## stopped the audio underneath a player that still reports "playing", so the
## stream is started again from where it was; elsewhere it is unpaused.
func resume_music(why: String) -> bool:
	if not music_wanted() or _background or not _focused:
		return false
	if _changing:
		return false
	# (A paused player reports "not playing", so both are looked at.)
	if (needs_gesture() or restart_on_resume_override) and _music.stream != null and (_music.playing or _music.stream_paused):
		# "Resumed" and "focus in" arrive together: one restart is enough.
		if Time.get_ticks_msec() - _last_restart_ms < 500 and not _music.stream_paused:
			return false
		_last_restart_ms = Time.get_ticks_msec()
		# A paused player reports no position: use the one noted when it paused.
		var at := _paused_at if _music.stream_paused else _music.get_playback_position()
		_music.stop()
		_start_music("restart: " + why, at)
		return true
	return ensure_music(why)


## Fades the music out over 1 s and pauses it (`now`: at once, because the
## app is about to be suspended and no further frame will run).
func _pause_music(why: String, now: bool = false) -> void:
	if not _music.playing or _music.stream_paused:
		return
	_kill_fade()
	_note("pause (%s)" % why)
	_paused_at = _music.get_playback_position()
	if now:
		_music.stream_paused = true
		return
	_fade = _new_fade()
	_fade.tween_property(_music, "volume_db", SILENT_DB, FADE_TIME)
	_fade.tween_callback(func() -> void: _music.stream_paused = true)


func _new_fade() -> Tween:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return tw


func _kill_fade() -> void:
	_changing = false
	if _fade != null:
		_fade.kill()
		_fade = null


func _note(event: String) -> void:
	_last_event = event
	_last_event_ms = Time.get_ticks_msec()


# ---------------------------------------------------------------- unlock, watchdog, focus
## First touch or key press after launch: audio is allowed from here on, on
## every platform. Starts the music, or restarts it where the start made at
## boot may have been dropped (phones and browsers).
func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed)
	if not press:
		return
	if _background:
		# A touch proves the app is in front: a missed "resumed" notification
		# must never leave the game muted or frozen.
		set_background(false)
		SceneRouter.set_pause("background", false)
	if not _focused:
		_focused = true
	if not _unlocked:
		unlock("first input")


## See _input. Public so a test can stand in for the first touch.
func unlock(why: String = "first input") -> void:
	if _unlocked:
		return
	_unlocked = true
	_clear_master_mute()
	# In a browser the engine resumes its AudioContext on this same input
	# event (it has no script API); the music is then started against a
	# running context.
	if needs_gesture() and music_wanted():
		_start_music("unlock: " + why)
	elif not ensure_music("unlock: " + why):
		_note("unlock: " + why)


## Platforms where audio started before the first gesture may be dropped.
func needs_gesture() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile")


func _process(delta: float) -> void:
	_watch += delta / maxf(Engine.time_scale, 0.001)
	if _watch >= WATCHDOG_INTERVAL:
		_watch = 0.0
		watchdog()


## Every 2 s: music enabled, volume above 0, player not playing -> start it.
func watchdog() -> bool:
	if _background or not _focused:
		return false
	_clear_master_mute()
	if _changing:
		return false       # between two tracks: the new one starts in a moment
	return ensure_music("watchdog")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_pause_music("app paused", true)
		NOTIFICATION_APPLICATION_RESUMED:
			_background = false
			AudioServer.set_bus_mute(0, false)
			_focused = true
			resume_music("app resumed")
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_focused = false
			_pause_music("focus out")
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_focused = true
			if _background:
				# Focus is back, so the app is in front, whatever was missed.
				_background = false
				SceneRouter.set_pause("background", false)
			_clear_master_mute()
			resume_music("focus in")


## Called by SaveManager when the app or browser tab goes to the background
## (true) and comes back (false). The master bus is muted only while hidden;
## coming back, any input and the watchdog all clear the mute, so it cannot
## stay stuck.
func set_background(hidden: bool) -> void:
	_background = hidden
	AudioServer.set_bus_mute(0, hidden)
	if hidden:
		_pause_music("background", true)
	else:
		resume_music("foreground")


func _clear_master_mute() -> void:
	if not _background and AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, false)
		_note("master unmuted")


## The audio lines of the debug overlay (v5, Section 10.4, step 4): is the
## music player playing, its playback position (it must keep growing), the
## length of the stream, and the Music bus volume in dB next to the 0-100
## setting it comes from.
func debug_line() -> String:
	var idx := AudioServer.get_bus_index("Music")
	var ago := (Time.get_ticks_msec() - _last_event_ms) / 1000.0
	var length := _music.stream.get_length() if _music.stream != null else 0.0
	return "music playing: %s   pos: %.1f s of %.1f s   bus: %d%% (%.1f dB%s)\nunlocked: %s   starts: %d   last: %s, %.0f s ago" % [
		"yes" if music_playing() else "no", music_position(), length,
		int(ProfileManager.get_setting("music_volume")), AudioServer.get_bus_volume_db(idx),
		", muted" if AudioServer.is_bus_mute(idx) or AudioServer.is_bus_mute(0) else "", "yes" if _unlocked else "no", _restarts, _last_event, ago]


## Where the music is in its loop, in seconds.
func music_position() -> float:
	if _music == null or not _music.playing:
		return 0.0
	return _music.get_playback_position() + AudioServer.get_time_since_last_mix()


## Debug overlay "Test sound": a short two-note tone on the Music bus, made in
## code, so it needs no file from the export. Hearing it and not the music
## means the bus and the device are fine and the music file or player is not;
## hearing neither points at the device (volume, audio session, output).
func play_test_tone() -> AudioStreamPlayer:
	_clear_master_mute()
	var rate := 22050
	var frames := int(rate * TEST_TONE_SECONDS)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / rate
		var hz := 660.0 if t < TEST_TONE_SECONDS * 0.5 else 880.0
		var envelope := minf(1.0, minf(t * 40.0, (TEST_TONE_SECONDS - t) * 12.0))
		data.encode_s16(i * 2, int(sin(t * TAU * hz) * envelope * 0.5 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	var p := AudioStreamPlayer.new()
	p.name = "TestTone"
	p.bus = "Music"
	p.stream = wav
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	_note("test tone")
	return p


func last_event() -> String:
	return _last_event


## How many times the stream has been started since launch.
func music_starts() -> int:
	return _restarts


# ---------------------------------------------------------------- sfx, volumes
func get_stream(sfx: String) -> AudioStream:
	return _streams.get(sfx)


## Volumes are 0..100 sliders in the profile.
func apply_settings() -> void:
	_set_bus("Music", int(ProfileManager.get_setting("music_volume")))
	_set_bus("SFX", int(ProfileManager.get_setting("sfx_volume")))
	if _music != null and not music_wanted() and _music.playing:
		_kill_fade()
		_music.stop()
		_note("stop (music volume 0)")
	elif _music != null and _unlocked:
		ensure_music("settings")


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


## Short haptic tick on phones (toggle in settings). Play-test 14: 25 ms at
## half strength by default (12 ms could not be felt on many phones), the
## tick of every item loaded into or out of the backpack.
func haptic(ms: int = 25, amplitude: float = 0.5) -> void:
	if bool(ProfileManager.get_setting("vibration")) and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		Input.vibrate_handheld(ms, amplitude)
