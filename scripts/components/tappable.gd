class_name Tappable
extends Area3D
## Marks an object as tappable. A quick tap on it opens the info card; the
## card's content is the dictionary returned by `provider` (see InfoCard).

const LAYER := 16     # physics layer 5 "tappable"

var provider: Callable
## Play-test 3: a tap runs this instead of opening the info card (the door
## mat and the building of an upgrade station open its panel).
var on_tap: Callable
## Play-test 7: a box round other tappables (a room you walk into) lets a tap
## through to what stands inside while this returns true; it answers a tap
## only when nothing inside was hit.
var pass_through: Callable


func passes_through() -> bool:
	return pass_through.is_valid() and bool(pass_through.call())


static func attach(to: Node3D, size: Vector3, p_provider: Callable, offset: Vector3 = Vector3.ZERO) -> Tappable:
	var t := Tappable.new()
	t.name = "Tappable"
	t.provider = p_provider
	t.collision_layer = LAYER
	t.collision_mask = 0
	t.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset + Vector3(0, size.y * 0.5, 0)
	t.add_child(shape)
	to.add_child(t)
	return t


func info() -> Dictionary:
	return provider.call() if provider.is_valid() else {}


func focus_position() -> Vector3:
	return global_position


# ---------------------------------------------------------------- card helpers
static func row(label: String, value: Variant) -> Dictionary:
	return {"label": label, "value": str(value)}


static func bar(label: String, current: int, maximum: int, icon: Texture2D = null) -> Dictionary:
	return {"label": label, "bar": [current, maximum], "icon": icon}


static func seconds(v: float) -> String:
	if v >= 60.0:
		return "%d:%02d" % [int(v) / 60, int(v) % 60]
	return ("%d s" % int(round(v))) if is_equal_approx(v, round(v)) else ("%.1f s" % v)


static func item_name(id: StringName) -> String:
	var d: ItemData = GameState.items.get(id)
	return d.display_name if d != null else String(id)


## Names of the helpers whose job touches `node`.
static func helpers_for(node: Node) -> String:
	var names: Array = []
	for h in node.get_tree().get_nodes_in_group("helpers"):
		if (h as Node3D).is_visible_in_tree() and h.call("serves", node):
			names.append(h.call("role_name"))
	return ", ".join(names) if not names.is_empty() else "none"      # i18n
