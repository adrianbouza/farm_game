class_name HudIconButton
extends Button
## Rounded square HUD button with a vector-drawn icon (gear / upgrade / close).

var kind: String = "gear"
var color: Color = UiKit.PURPLE


func _init(p_kind: String = "gear", p_color: Color = UiKit.PURPLE, p_size: float = 64.0) -> void:
	kind = p_kind
	color = p_color
	custom_minimum_size = Vector2(p_size, p_size)
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var c := color
		if state == "hover":
			c = color.lightened(0.1)
		elif state == "pressed":
			c = color.darkened(0.12)
		var sb := UiKit.stylebox(c, 16)
		sb.border_color = color.darkened(0.3)
		sb.border_width_bottom = 5
		sb.set_content_margin_all(0)
		add_theme_stylebox_override(state, sb)


func _draw() -> void:
	var c := size * 0.5 + Vector2(0, -2)
	var white := Color.WHITE
	var u := size.x / 64.0
	match kind:
		"gear":
			for i in 8:
				draw_set_transform(c, i * TAU / 8.0, Vector2.ONE)
				draw_rect(Rect2(-4.5 * u, -19 * u, 9 * u, 10 * u), white)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(c, 14 * u, white)
			draw_circle(c, 6 * u, color.darkened(0.05))
		"upgrade":
			# little person: round head, rounded shoulders
			draw_circle(c + Vector2(-10, -13) * u, 6.5 * u, white)
			draw_circle(c + Vector2(-10, 5) * u, 8.5 * u, white)
			draw_rect(Rect2(c + Vector2(-18.5, 5) * u, Vector2(17, 12) * u), white)
			# up arrow
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(14, -20) * u, c + Vector2(25, -5) * u, c + Vector2(18, -5) * u,
				c + Vector2(18, 17) * u, c + Vector2(10, 17) * u, c + Vector2(10, -5) * u, c + Vector2(3, -5) * u]), white)
		"close":
			draw_line(c + Vector2(-10, -10) * u, c + Vector2(10, 10) * u, white, 6 * u, true)
			draw_line(c + Vector2(-10, 10) * u, c + Vector2(10, -10) * u, white, 6 * u, true)
