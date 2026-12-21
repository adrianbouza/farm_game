class_name UiKit
extends RefCounted
## Shared UI helpers for the wood-and-paper farm look: fonts, the theme
## (res://ui/theme/farm_theme.tres holds every style), painted textures and
## small widget factories.

const THEME_PATH := "res://ui/theme/farm_theme.tres"
const TEX_DIR := "res://ui/theme/"
const FONT_PATH := "res://fonts/Baloo2.ttf"

# Palette (mirrors the "Farm" colours of the theme).
const WOOD := Color("c98a4b")
const WOOD_DARK := Color("a86b35")
const PAPER := Color("fff6e3")
const INK := Color("4a2e1a")
const LEAF := Color("6baf3c")
const LEAF_DARK := Color("4f8a2a")
const TOMATO := Color("e0533d")
const MUTED := Color("8a6f55")
const GOLD := Color("ffd23f")
const TEXT_DARK := INK

static var _font: Font
static var _font_regular: Font
static var _textures: Dictionary = {}
static var _theme: Theme


## Room (left, top, right, bottom) taken by notches, rounded corners and the
## home indicator, in canvas units. Zero on desktop.
static func safe_margins(vp: Viewport) -> Vector4:
	if Config.fake_safe_margins != null:
		return Config.fake_safe_margins
	if not OS.has_feature("mobile") or vp == null:
		return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var k := vp.get_visible_rect().size.x / float(win.x)
	var m := Vector4(safe.position.x, safe.position.y, win.x - safe.end.x, win.y - safe.end.y) * k
	return Vector4(maxf(m.x, 0.0), maxf(m.y, 0.0), maxf(m.z, 0.0), maxf(m.w, 0.0))


## Height of the on-screen keyboard in canvas units (0 when hidden).
static func keyboard_height(vp: Viewport) -> float:
	if Config.fake_keyboard_height >= 0.0:
		return Config.fake_keyboard_height
	if vp == null or not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	var h := DisplayServer.virtual_keyboard_get_height()
	var win := DisplayServer.window_get_size()
	if h <= 0 or win.x <= 0:
		return 0.0
	return h * vp.get_visible_rect().size.x / float(win.x)


## Heavy weight: headers, numbers, buttons and world-space text.
static func font() -> Font:
	if _font == null:
		_font = _variation(800)
	return _font


## Regular weight: body text on paper cards.
static func font_regular() -> Font:
	if _font_regular == null:
		_font_regular = _variation(500)
	return _font_regular


static func _variation(weight: int) -> Font:
	var fv := FontVariation.new()
	fv.base_font = load(FONT_PATH)
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return fv


static func theme() -> Theme:
	if _theme == null:
		_theme = load(THEME_PATH) as Theme if ResourceLoader.exists(THEME_PATH) else Theme.new()
	return _theme


## A painted texture from res://ui/theme (see devtools/build_theme.gd).
## Play-test 21: the "FULL" rubber stamp in the game's language (the English
## one where a language has none).
static func stamp_full() -> Texture2D:
	var own := tex("stamp_full_" + Loc.current) if Loc.current != "en" else null
	return own if own != null else tex("stamp_full")


static func tex(file: String) -> Texture2D:
	if _textures.has(file):
		return _textures[file]
	var path := TEX_DIR + file + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_textures[file] = t
	return t


static func badge_disc() -> Texture2D:
	return tex("disc_paper")


static func glow_texture() -> Texture2D:
	return tex("glow")


static func arrow_texture() -> Texture2D:
	return tex("arrow_down")


# ---------------------------------------------------------------- widgets
## Text is never smaller than 16 logical units (v4, Section 2.2).
static func label(text: String, size: int = 20, variation: String = "") -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	l.add_theme_font_size_override("font_size", maxi(size, UiScale.MIN_BODY_TEXT))
	return l


## A label that wraps inside whatever width its container gives it.
static func wrapped(text: String, size: int = 18, variation: String = "", centred: bool = false) -> Label:
	var l := label(text, size, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width a wrapping label asks for one column of letters (very tall).
	l.custom_minimum_size = Vector2(200, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if centred:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func header(text: String, size: int = 30) -> Label:
	return label(text, size, "HeaderLabel")


static func muted(text: String, size: int = 17) -> Label:
	return label(text, size, "MutedLabel")


## Wooden pill button. `kind`: "" (wood), "green" (confirm), "red" (delete),
## "text" (small text-only button).
static func button(text: String, kind: String = "", min_size: Vector2 = Vector2(0, 56), font_size: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	# Every button is at least a thumb: 56 x 56 (v4, Section 2.2).
	b.custom_minimum_size = min_size.max(Vector2(UiScale.MIN_TAP, UiScale.MIN_TAP))
	match kind:
		"green": b.theme_type_variation = "GreenButton"
		"red": b.theme_type_variation = "RedButton"
		"text": b.theme_type_variation = "TextButton"
	b.add_theme_font_size_override("font_size", maxi(font_size, UiScale.MIN_BODY_TEXT))
	juice(b)
	return b


## Play-test 7: a round thumb-sized button with a drawn cross (no font glyph
## needed), for "turn this off".
static func close_button(tip: String = "") -> Button:
	var b := button("", "text", Vector2(UiScale.MIN_TAP, UiScale.MIN_TAP))
	b.tooltip_text = tip
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.draw.connect(func() -> void:
		var c := b.size * 0.5
		var r := 15.0
		b.draw_circle(c, r + 3.0, INK)
		b.draw_circle(c, r, PAPER)
		var d := 6.5
		b.draw_line(c + Vector2(-d, -d), c + Vector2(d, d), INK, 3.5, true)
		b.draw_line(c + Vector2(-d, d), c + Vector2(d, -d), INK, 3.5, true))
	return b


## Lets a button's text wrap between words on a narrow phone, so a long
## translation cannot make its panel wider than the screen; a word is never
## cut in two (the button stays as wide as its longest word). Call again
## when the text or the language changes.
static func wrap_words(b: Button) -> void:
	if not b.has_meta("_wrap_min_w"):
		b.set_meta("_wrap_min_w", b.custom_minimum_size.x)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	var size := b.get_theme_font_size("font_size")
	var longest := 0.0
	for word in b.tr(b.text).split(" ", false):
		longest = maxf(longest, font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var variation: StringName = b.theme_type_variation if b.theme_type_variation != &"" else &"Button"
	var sb := theme().get_stylebox("normal", variation)
	var pad := maxf(sb.get_minimum_size().x if sb != null else 0.0, 24.0)
	b.custom_minimum_size.x = maxf(float(b.get_meta("_wrap_min_w")), ceilf(longest + pad + 4.0))


## A tab of a tab strip: 56 tall, with a 32 x 32 icon and/or a short text.
static func tab_button(text: String, icon: Control = null, min_width: float = 56.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = "TabButton"
	b.add_theme_font_size_override("font_size", 17)
	b.custom_minimum_size = Vector2(maxf(min_width, UiScale.MIN_TAP), UiScale.MIN_TAP)
	if icon == null:
		b.text = text
		return b
	b.tooltip_text = text
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var width := UiScale.MIN_BUTTON_ICON + 24.0
	if text != "":
		var l := label(text, 17, "NumberLabel")
		l.name = "Caption"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		width += font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 8.0
	b.add_child(row)
	# Play-test 3: the caption is translated, so the button follows the row's
	# real width in every language (the guess above is only the English one).
	var fit := func() -> void:
		b.custom_minimum_size.x = maxf(min_width, row.get_combined_minimum_size().x + 18.0)
	row.minimum_size_changed.connect(fit)
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, width)
	return b


## A list that scrolls by finger drag with momentum (v4, Section 2.4):
## vertical by default, or a horizontal strip. Buttons and rows inside let the
## drag through to the list (see touch_scroll).
static func scroll_list(horizontal: bool = false) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if horizontal else ScrollContainer.SCROLL_MODE_AUTO
	s.scroll_deadzone = 10
	touch_scroll(s)
	return s


## Godot's ScrollContainer scrolls by drag (with momentum) on touch screens,
## but a Button under the finger keeps the drag to itself. This makes every
## button and panel added under `node` pass the drag on; a button whose press
## turned into a scroll is cancelled by the engine, so it does not fire.
static func touch_scroll(node: Node) -> void:
	if node.has_meta("_touch_scroll"):
		return
	node.set_meta("_touch_scroll", true)
	node.child_entered_tree.connect(_pass_drag)
	for c in node.get_children():
		_pass_drag(c)


static func _pass_drag(c: Node) -> void:
	if c is Control and not (c is Range or c is LineEdit or c is ScrollContainer):
		if (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	touch_scroll(c)


## Buttons squash to 0.9 while pressed and spring back.
static func juice(b: BaseButton) -> void:
	b.button_down.connect(func() -> void: _squash(b, 0.9, 0.06))
	b.button_up.connect(func() -> void: _squash(b, 1.0, 0.28))


static func _squash(c: Control, to: float, time: float) -> void:
	if not c.is_inside_tree():
		return
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if to < 1.0:
		tw.tween_property(c, "scale", Vector2(to, to), time)
	else:
		tw.tween_property(c, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func panel(variation: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	return p


static func icon_rect(texture: Texture2D, size: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Anti-aliased rounded rectangle texture (used for world-space pills/bubbles).
static func rounded_texture(w: int, h: int, radius: float, color: Color) -> ImageTexture:
	var key := "rr_%d_%d_%d_%s" % [w, h, int(radius), color.to_html()]
	if _textures.has(key):
		return _textures[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var half := Vector2(w, h) * 0.5
	var inner := half - Vector2(radius, radius)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5) - half
			var q := Vector2(maxf(absf(p.x) - inner.x, 0.0), maxf(absf(p.y) - inner.y, 0.0))
			var d := q.length() - radius
			var c := color
			c.a *= clampf(0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


static func stylebox(color: Color, radius: int = 18, shadow: bool = false, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(10)
	sb.anti_aliasing = true
	if border_width > 0:
		sb.border_color = border
		sb.set_border_width_all(border_width)
	if shadow:
		sb.shadow_color = Color(0, 0, 0, 0.22)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
	return sb


## Billboard text for the 3D world, always drawn on top.
static func label3d(text: String, size: int = 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font()
	l.font_size = size
	l.outline_size = int(size * 0.3)
	l.outline_modulate = INK
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 6
	l.outline_render_priority = 5
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


## Ink text for paper labels in the world (no outline).
static func ink_label3d(text: String, size: int = 48) -> Label3D:
	var l := label3d(text, size)
	l.modulate = INK
	l.outline_size = 0
	return l


static func sprite3d(tex: Texture2D, world_height: float, priority: int = 3) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.render_priority = priority
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if tex != null:
		s.pixel_size = world_height / tex.get_height()
	return s


static func item_icon(item_id: StringName) -> Texture2D:
	if item_id == &"heart":
		return tex("heart_patch")      # red-and-white checked patch
	if item_id == &"cash":
		var path := "res://art/icons/%s.png" % item_id
		return load(path) if ResourceLoader.exists(path) else null
	var data: ItemData = GameState.items.get(item_id)
	return data.icon if data != null else null


## Round face emote (happy = yellow smile, unhappy = red frown) for customers.
static func emote_texture(happy: bool) -> ImageTexture:
	var key := "emote_%s" % happy
	if _textures.has(key):
		return _textures[key]
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var face := Color("ffd23f") if happy else Color("ef5350")
	var dark := Color("3a2616")
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var col := Color(0, 0, 0, 0)
			if d < 46.0:
				col = dark if d > 40.0 else face
				col.a = clampf(46.0 - d, 0.0, 1.0)
				# eyes
				for ex: float in [-15.0, 15.0]:
					var e := p - (c + Vector2(ex, -8))
					if happy:
						if e.length() < 6.0:
							col = dark
					else:
						var slant := e.y - signf(ex) * e.x * -0.6
						if absf(e.x) < 9.0 and absf(slant) < 3.5:
							col = dark
				# mouth: arc of a circle
				var mc := c + (Vector2(0, 4) if happy else Vector2(0, 34))
				var md := p.distance_to(mc)
				if absf(md - 18.0) < 3.0 and ((happy and p.y > mc.y + 4.0) or (not happy and p.y < mc.y - 8.0)):
					col = dark
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


static func clear_caches() -> void:
	_textures.clear()
	_theme = null
	_font = null
	_font_regular = null
