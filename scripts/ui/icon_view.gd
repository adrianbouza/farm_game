class_name IconView
extends Control
## Shows one of the hand-drawn UiIcons inside a layout.

var kind: String = "sack"


func _init(p_kind: String = "sack", p_size: float = 40.0) -> void:
	kind = p_kind
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	UiIcons.draw(self, kind, size * 0.5, minf(size.x, size.y))
