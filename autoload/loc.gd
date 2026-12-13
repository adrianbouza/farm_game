extends Node
## v5 (10.2): the six languages. On first launch the device language is used
## when it is one of them, otherwise English; the choice is kept in the
## profile and changing it updates every screen at once.

signal language_changed(code: String)

## Code and the language's own name.
const LANGUAGES := [
	["en", "English"], ["es", "Español"], ["de", "Deutsch"], ["fr", "Français"], ["it", "Italiano"], ["pt_BR", "Português (Brasil)"],
]
const FOLDER := "res://locale/"
## Test mode: every string 40% longer, with accents (Godot's pseudolocalisation).
const PSEUDO_EXPANSION := 0.4

var current: String = "en"
var _loaded: Dictionary = {}       # code -> PatternTranslation


func _ready() -> void:
	for l: Array in LANGUAGES:
		var code: String = l[0]
		if code == "en":
			continue
		var messages := read_po(code)
		if messages.is_empty():
			messages = read_packed(code)
		if messages.is_empty():
			continue
		var t := PatternTranslation.new()
		t.locale = code
		t.setup(messages)
		TranslationServer.add_translation(t)
		_loaded[code] = t
	set_language(ProfileManager.language if is_supported(ProfileManager.language) else device_language(), false)


## The texts of a language from its .po file: the source, there when the game
## runs from the project. (Empty when the file is not there.)
static func read_po(code: String) -> Dictionary:
	var path := FOLDER + code + ".po"
	var out := {}
	if not ResourceLoader.exists(path):
		return out
	var base := load(path) as Translation
	if base == null:
		return out
	for msgid in base.get_message_list():
		var text := String(base.get_message(msgid))
		if text != "":
			out[String(msgid)] = text
	return out


## The same texts from the packed file the exported game carries instead
## (locale/<code>.json.gz, written by tools/i18n_extract.py: a quarter of the
## .po's size). The .po files are left out of the export.
static func read_packed(code: String) -> Dictionary:
	var path := FOLDER + code + ".json.gz"
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8())
	return data if data is Dictionary else {}


func codes() -> Array:
	return LANGUAGES.map(func(l: Array) -> String: return l[0])


func is_supported(code: String) -> bool:
	return codes().has(code)


## Is a translation file loaded for this language? (English needs none.)
func has_translation(code: String) -> bool:
	return code == "en" or _loaded.has(code)


func own_name(code: String) -> String:
	for l: Array in LANGUAGES:
		if l[0] == code:
			return l[1]
	return code


## The device language if it is one of the six, otherwise English.
func device_language(locale: String = "") -> String:
	var lang := (locale if locale != "" else OS.get_locale()).substr(0, 2).to_lower()
	if lang == "pt":
		return "pt_BR"
	return lang if is_supported(lang) else "en"


func set_language(code: String, remember: bool = true) -> void:
	if not is_supported(code):
		code = "en"
	current = code
	TranslationServer.set_locale(code)
	if remember:
		ProfileManager.set_language(code)
	language_changed.emit(code)


## Texts shown since launch that the current language has no translation for.
func missing_keys() -> Array:
	var t: PatternTranslation = _loaded.get(current)
	return t.missing.keys() if t != null else []


## Pseudo-language test mode (10.2): every string 40% longer, with accents.
func set_pseudo(on: bool) -> void:
	ProjectSettings.set_setting("internationalization/pseudolocalization/expansion_ratio", PSEUDO_EXPANSION)
	ProjectSettings.set_setting("internationalization/pseudolocalization/replace_with_accents", true)
	TranslationServer.pseudolocalization_enabled = on
	if on:
		TranslationServer.set_locale("en")
	else:
		TranslationServer.set_locale(current)
	TranslationServer.reload_pseudolocalization()
	get_tree().root.propagate_notification(NOTIFICATION_TRANSLATION_CHANGED)
	language_changed.emit(current)


func is_pseudo() -> bool:
	return TranslationServer.pseudolocalization_enabled


## Texts under `root` that are cut off: a Label or Button whose text does not
## fit the room it has (clipped, ellipsis, or wrapped past its last line).
## Used by the pseudo-language check; returns ["NodePath: text", ...].
static func cut_texts(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var ctl := n as Control
		if ctl == null or not ctl.is_visible_in_tree() or ctl.size.x <= 1.0:
			continue
		if ctl is Label:
			var l := ctl as Label
			if l.text.strip_edges() == "":
				continue
			if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
				if l.get_visible_line_count() < l.get_line_count():
					out.append("%s: %s" % [l.get_path(), l.text])
				continue
			if l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				var font := l.get_theme_font("font")
				var width := font.get_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				if width > l.size.x + 1.5:
					out.append("%s: %s" % [l.get_path(), l.text])
		elif ctl is Button:
			var b := ctl as Button
			if b.text.strip_edges() == "" or not (b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
				continue
			var bfont := b.get_theme_font("font")
			var bw := bfont.get_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			var box := b.get_theme_stylebox("normal")
			if bw + box.get_minimum_size().x > b.size.x + 1.5:
				out.append("%s: %s" % [b.get_path(), b.text])
	return out


## The translations are scripts: they must be gone before the engine shuts
## its script languages down (a crash on quit otherwise).
func _exit_tree() -> void:
	for code: String in _loaded:
		TranslationServer.remove_translation(_loaded[code])
	_loaded.clear()
