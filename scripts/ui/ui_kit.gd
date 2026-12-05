class_name UiKit
extends RefCounted
## Shared UI helpers: the rounded font, generated textures, style boxes.

const TEXT_DARK := Color("4a3323")
const GREEN := Color("5cc85a")
const GREEN_DARK := Color("3f9e45")
const PURPLE := Color("a678e8")
const RED := Color("ef5350")
const CARD := Color("fffdf6")

static var _font: Font
static var _textures: Dictionary = {}
static var _theme: Theme


static func font() -> Font:
	if _font == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://fonts/Fredoka.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		_font = fv
	return _font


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
	l.outline_modulate = Config.COL_OUTLINE
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 6
	l.outline_render_priority = 5
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	if item_id == &"cash" or item_id == &"heart":
		var path := "res://art/icons/%s.png" % item_id
		return load(path) if ResourceLoader.exists(path) else null
	var data: ItemData = GameState.items.get(item_id)
	return data.icon if data != null else null


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 22
	t.set_color("font_color", "Label", TEXT_DARK)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var col := GREEN
		if state == "hover":
			col = GREEN.lightened(0.08)
		elif state == "pressed":
			col = GREEN_DARK
		elif state == "disabled":
			col = Color("c9c5ba")
		var sb := stylebox(col, 14)
		sb.border_color = col.darkened(0.25)
		sb.border_width_bottom = 4
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		if state == "focus":
			sb = StyleBoxFlat.new()
			sb.draw_center = false
		t.set_stylebox(state, "Button", sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("8d887c"))
	t.set_stylebox("panel", "PanelContainer", stylebox(CARD, 26, true))
	_theme = t
	return t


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
