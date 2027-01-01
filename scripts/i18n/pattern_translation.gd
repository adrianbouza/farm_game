class_name PatternTranslation
extends Translation
## v5 (10.2): one language. The English text is the key, so a text with no
## translation shows in English and a key is never shown.
##
## Finished sentences ("Old Barn restored!") are matched against templates
## ("%s restored!"): the parts that were filled in are translated on their
## own and put back. That way every Label, Button, tooltip and Label3D is
## translated by Godot's own auto-translation, including texts with numbers.

const MAX_CACHE := 6000
const MAX_DEPTH := 3
const PLACEHOLDER := "%s|%d|%\\.\\df|\\{[a-z_%0-9]+\\}"

var exact: Dictionary = {}
var patterns: Array = []          # [RegEx, translated template, literal length]
## Texts asked for that had no translation (for the missing-key report).
var missing: Dictionary = {}
var _cache: Dictionary = {}
var _placeholder: RegEx


func setup(messages: Dictionary) -> void:
	_placeholder = RegEx.create_from_string(PLACEHOLDER)
	exact.clear()
	patterns.clear()
	_cache.clear()
	for src: String in messages:
		var dst := String(messages[src])
		if dst == "":
			continue
		if _placeholder.search(src) == null:
			exact[src] = dst.replace("%%", "%") if src.contains("%%") else dst
			if src.contains("%%"):
				exact[src.replace("%%", "%")] = exact[src]
			continue
		var built: Array = _compile(src)
		if not built.is_empty():
			patterns.append([built[0], dst, built[1]])
	# The most specific template (the most fixed text) is tried first.
	patterns.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]))


## "%s restored!" -> ^(.+?) restored!$ ; returns [RegEx, literal length] or [].
func _compile(src: String) -> Array:
	var out := "^"
	var literal := 0
	var at := 0
	for m in _placeholder.search_all(src):
		var text := src.substr(at, m.get_start() - at)
		literal += text.strip_edges().length()
		out += _escape(text)
		var ph := m.get_string()
		out += "(-?[0-9][0-9.,]*)" if ph == "%d" or ph.ends_with("f") else "(.+?)"
		at = m.get_end()
	var tail := src.substr(at)
	literal += tail.strip_edges().length()
	out += _escape(tail) + "$"
	if literal < 2:
		return []                 # nothing fixed to recognise it by
	var re := RegEx.new()
	if re.compile("(?s)" + out) != OK:
		return []
	return [re, literal]


static func _escape(text: String) -> String:
	var out := ""
	for ch in text.replace("%%", "%"):
		out += ("\\" + ch) if "\\^$.|?*+()[]{}".contains(ch) else ch
	return out


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.length() < 2:
		return &""
	if exact.has(s):
		return StringName(exact[s])
	if _cache.has(s):
		return StringName(_cache[s])
	var out := _translate(s, 0)
	if _cache.size() > MAX_CACHE:
		_cache.clear()
	_cache[s] = out
	return StringName(out)


func _get_plural_message(src_message: StringName, src_plural_message: StringName, n: int, context: StringName) -> StringName:
	return _get_message(src_message if n == 1 else src_plural_message, context)


## "" when nothing matches (Godot then shows the English text).
func _translate(s: String, depth: int) -> String:
	if exact.has(s):
		return exact[s]
	if depth > MAX_DEPTH or not _has_letter(s):
		return ""
	# Several lines: each one on its own.
	if s.contains("\n"):
		var lines := s.split("\n")
		var any := false
		for i in lines.size():
			var t := _translate(lines[i], depth + 1)
			if t != "":
				lines[i] = t
				any = true
		return "\n".join(lines) if any else ""
	for p: Array in patterns:
		var m := (p[0] as RegEx).search(s)
		if m == null:
			continue
		var dst := String(p[1])
		var result := ""
		var at := 0
		var group := 1
		for ph in _placeholder.search_all(dst):
			result += dst.substr(at, ph.get_start() - at).replace("%%", "%")
			var part := m.get_string(group) if group <= m.get_group_count() else ""
			group += 1
			var sub := _translate(part, depth + 1)
			result += sub if sub != "" else part
			at = ph.get_end()
		result += dst.substr(at).replace("%%", "%")
		return result
	# Play-test 21: a text with spaces round it ("   Cloth" in a list of
	# rows), and lists put together in code ("Harvester, Runner", the strip
	# "Double speed 30 s   Combo x5"): each part on its own.
	var core := s.strip_edges()
	if core != s and core != "":
		var t2 := _translate(core, depth + 1)
		if t2 != "":
			return s.replace(core, t2)
	for sep: String in ["   ", ", "]:
		if not s.contains(sep):
			continue
		var bits := s.split(sep)
		var some := false
		for i in bits.size():
			var t3 := _translate(bits[i], depth + 1)
			if t3 != "":
				bits[i] = t3
				some = true
		if some:
			return sep.join(bits)
	if depth == 0:
		missing[s] = true
	return ""


static func _has_letter(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			return true
	return false
