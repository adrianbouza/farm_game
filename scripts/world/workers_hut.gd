class_name WorkersHut
extends Prop
## Play-test 3: the Workers Hut. Every Bigger Hut level makes room for more
## workers, and the hut shows it: a lean-to with a log pile, a second one, a
## bunk room at the back, a chimney, a lantern and flower box, a flag.

## Per level: model, position, yaw, collider size (zero = no collider).
const PIECES := [
	["hut_lean_to", Vector3(-1.55, 0, 0.05), 0.0, Vector3(0.95, 1.2, 1.75)],
	["hut_lean_to_e", Vector3(1.55, 0, 0.05), 0.0, Vector3(0.95, 1.2, 1.75)],
	["hut_bunk", Vector3(0, 0, -1.5), 0.0, Vector3(2.0, 1.3, 1.0)],
	["hut_chimney", Vector3(-0.55, 1.7, -0.45), 0.0, Vector3.ZERO],
	["hut_lantern", Vector3(-0.75, 1.15, 1.0), 0.0, Vector3.ZERO],
	["hut_flag", Vector3(0.0, 2.35, 0.0), 0.0, Vector3.ZERO],
]

var _shown: int = 0


func _ready() -> void:
	super._ready()
	_grow(false)
	EventBus.upgrade_bought.connect(func(id: StringName, _l: int) -> void:
		if id == &"bigger_hut":
			_grow(true))


## Adds the pieces of every level owned that are not there yet.
func _grow(animate: bool) -> void:
	var level := mini(GameState.get_upgrade_level(&"bigger_hut"), PIECES.size())
	var solid := false
	while _shown < level:
		var p: Array = PIECES[_shown]
		_shown += 1
		var piece := Node3D.new()
		piece.name = "Level%d" % _shown
		piece.position = p[1]
		piece.rotation_degrees.y = p[2]
		piece.add_child(MeshKit.model(p[0]))
		var size: Vector3 = p[3]
		if size != Vector3.ZERO:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = size
			shape.shape = box
			shape.position.y = size.y * 0.5
			body.add_child(shape)
			piece.add_child(body)
			solid = true
		add_child(piece)
		if animate:
			piece.scale = Vector3.ONE * 0.01
			var tw := piece.create_tween()
			tw.tween_property(piece, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Fx.dust(global_position + piece.position + Vector3(0, 0.3, 0))
			Fx.confetti(global_position + Vector3(0, 2.2, 0))
	if solid and animate:
		var main := GameState.world()
		if main != null and main.has_method("rebake_navigation"):
			main.call("rebake_navigation")
