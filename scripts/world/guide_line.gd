class_name GuideLine
extends RefCounted
## v5 (7.3): a dotted line on the ground from the farmer to a place, shown for
## a few seconds after "Go" on the overview screen.

const SHOW_S := 6.0


static func draw(main: Node3D, from: Vector3, to: Vector3, seconds: float) -> Node3D:
	for old in main.find_children("GuideLine*", "", false, false):
		old.name = "OldGuideLine"      # the new line keeps the name
		old.queue_free()
	var map := main.get_world_3d().navigation_map
	var a := NavigationServer3D.map_get_closest_point(map, from)
	var b := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, a, b, true)
	if path.size() < 2:
		path = PackedVector3Array([from, to])
	var parts: Array = []
	var carry := 0.0
	for i in range(1, path.size()):
		var seg := path[i] - path[i - 1]
		var length := seg.length()
		var d := carry
		while d < length:
			var p := path[i - 1] + seg * (d / maxf(length, 0.001))
			parts.append(MeshKit.cyl(0.13, 0.13, 0.03, Vector3(p.x, 0.07, p.z), Color("ffd23f"), Vector3.ZERO, 8))
			d += 0.7
		carry = d - length
	if parts.is_empty():
		return null
	var line := MeshKit.instance(parts, "")
	line.name = "GuideLine"
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(line)
	line.global_position = Vector3.ZERO
	var tw := line.create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(line.queue_free)
	return line
