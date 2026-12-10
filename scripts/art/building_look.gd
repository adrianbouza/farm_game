class_name BuildingLook
extends RefCounted
## Play-test 13: a building is first put up for money alone, as a poor wooden
## hut that already works. Its own upgrades (each asks for materials as well
## as money) rebuild it: at the first level it gets its proper walls and roof,
## and once it is well looked after, flower pots and a pennant.
##
## A building names the upgrades that count (`look_upgrades`); the levels
## bought of them, added up, give its look.

enum { SHACK, BUILT, FINE }

## Levels (added up) that make a building FINE.
const FINE_AT := 4

## Where a model's pennant stands, on its ridge (a model's own footprint is
## not a safe place for pots: a mill's wheel, a hórreo's pads).
const FLAG_AT := {"water_mill": Vector3(0, 3.45, -1.7), "horreo": Vector3(0, 2.75, 0)}

## Weathered boards, darkest to lightest (an old part maps by its brightness).
const BOARDS := [Color("4f3d2c"), Color("6b5139"), Color("866746"), Color("a18259"), Color("b89c72")]
## How much of the old colour shows through the boards (a hint of what it will be).
const HINT := 0.12


## The levels bought of `ids`, added up.
static func levels(ids: PackedStringArray) -> int:
	var n := 0
	for id in ids:
		n += GameState.get_upgrade_level(StringName(id))
	return n


## SHACK, BUILT or FINE (BUILT when nothing counts: the building has no tiers).
static func tier(ids: PackedStringArray) -> int:
	if ids.is_empty():
		return BUILT
	var n := levels(ids)
	return SHACK if n == 0 else (BUILT if n < FINE_AT else FINE)


## Weathered board colour for a part that would be `col`.
static func board(col: Color) -> Color:
	var i := clampi(int(col.get_luminance() * BOARDS.size()), 0, BOARDS.size() - 1)
	return (BOARDS[i] as Color).lerp(col, HINT)


## A model's parts as a wooden shack: every part in weathered boards.
static func shack(parts: Array) -> Array:
	var out: Array = []
	for p: Dictionary in parts:
		var q := p.duplicate()
		q["c"] = board(p["c"])
		out.append(q)
	return out


## The finishing touches round a building whose footprint is `box` (local
## space; the front is +z, the top the ridge): flower pots at the front
## corners and a pennant on a pole beside its east side.
static func fine_parts(box: AABB) -> Array:
	var K := MeshKit
	var p: Array = []
	var front := box.end.z + 0.35
	var flowers := [Color("e8546b"), Color("f2c14e"), Color("b98ae0")]
	var i := 0
	for x: float in [box.position.x + 0.3, box.end.x - 0.3]:
		var at := Vector3(x, 0, front)
		p.append(K.cyl(0.24, 0.18, 0.36, at + Vector3(0, 0.18, 0), Color("b5643c"), Vector3.ZERO, 10))
		p.append(K.sph(0.24, at + Vector3(0, 0.44, 0), Color("4f9a4a"), Vector3(1.0, 0.7, 1.0)))
		for k in 3:
			var a := TAU * k / 3.0 + i
			p.append(K.sph(0.08, at + Vector3(cos(a) * 0.13, 0.55, sin(a) * 0.13), flowers[(k + i) % flowers.size()]))
		i += 1
	var top := box.end.y + 0.6
	p.append_array(flag(Vector3(box.end.x + 0.35, 0, (box.position.z + box.end.z) * 0.5), top))
	return p


## A pennant on a pole `height` tall standing at `at`.
static func flag(at: Vector3, height: float) -> Array:
	return [MeshKit.cyl(0.04, 0.05, height, at + Vector3(0, height * 0.5, 0), Models.WOOD_D, Vector3.ZERO, 6),
		MeshKit.prism(Vector3(0.05, 0.4, 0.7), at + Vector3(0, height - 0.25, 0.35), Color("d94a3d"), Vector3(90, 0, 0))]


## The model `model_id` with look `t` (an artist-made override scene, or a
## model without parts, always looks the same).
static func model(model_id: String, t: int) -> Node3D:
	var parts: Array = Models.parts(model_id)
	if t == BUILT or parts.is_empty() or ResourceLoader.exists("res://scenes/models/%s.tscn" % model_id):
		return MeshKit.model(model_id)
	if t == SHACK:
		parts = shack(parts)
	elif FLAG_AT.has(model_id):
		parts = parts + flag(FLAG_AT[model_id], 1.2)
	return MeshKit.instance(parts, "look_%s_%d" % [model_id, t])


## Dust, confetti and a thud where a building has just been rebuilt.
static func cheer(node: Node3D, height: float) -> void:
	if not node.is_inside_tree() or not node.is_visible_in_tree():
		return
	Fx.dust(node.global_position + Vector3(0, 0.3, 0))
	Fx.confetti(node.global_position + Vector3(0, height, 0))
	AudioManager.play("thud", 0.9, -4.0)
