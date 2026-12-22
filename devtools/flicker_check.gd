extends Node
## Finds what flickers: two surfaces of different colours lying in the same
## plane, one over the other (z-fighting). The graphics card cannot tell which
## is in front, and its answer changes pixel by pixel as the camera moves. A
## desktop card often hides it; a phone does not.
##
##   godot --headless --path . res://devtools/flicker_check.tscn -- --test [--open] [--stage=N] [--verbose]
##
## --open builds everything (every unlock, every restoration); --stage=N sets
## every building upgrade to level N first. With no flag it runs the states
## in STATES one after the other. Exit code 1 when something fights.
##
## scan() is also called by the tests (tests/playtest20_tests.gd).

## Two parallel faces fight when their depths, as the camera sees them, are
## closer than this (metres). The toon shader's colour layers count
## (MeshKit.LAYER_STEP: a later colour of a model is drawn a hair nearer).
const FIGHT := 0.00004
## Overlaps smaller than this (m2: a hand's breadth square) are not worth a line.
const MIN_AREA := 0.03
## How many faces the last scan looked at (0: the meshes could not be read).
static var last_count: int = 0
## (play-test 23: "--small" is a farm on its home plot, the neighbour's fields
## round it; "--small --land=a,b" one that has bought those parcels and moved
## every marco it can; the others own the whole map, as they were written)
const STATES := [[], ["--small"], ["--small", "--land=pendello,souto,cortina"], ["--open"], ["--open", "--stage=1"], ["--open", "--stage=2"], ["--open", "--stage=99"]]


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var states: Array = STATES
	if args.has("--open") or args.has("--small") or args.any(func(a: String) -> bool: return a.begins_with("--stage=")):
		states = [Array(args)]
	var failed := 0
	for state: Array in states:
		GameState.load_world()
		SaveManager.current_slot = 1
		SaveManager.delete_slot(1)
		GameState.land_all = not state.has("--small")
		GameState.reset_state()
		GameState.flags["coach_done"] = true
		for a: String in state:
			if a.begins_with("--land="):
				for id: String in a.trim_prefix("--land=").split(","):
					GameState.unlock(StringName("land_" + id))
				for u in GameState.unlock_order:
					if u.kind == &"land" and not GameState.is_unlocked(u.id):
						GameState.marcos[String(u.id).trim_prefix("land_")] = 2
		if state.has("--open"):
			for u in GameState.unlock_order:
				GameState.unlock(u.id)
			for r in GameState.restoration_order:
				GameState.complete_restoration(r.id)
		for a: String in state:
			if a.begins_with("--stage="):
				for u in GameState.upgrade_order:
					GameState.upgrades[String(u.id)] = mini(int(a.trim_prefix("--stage=")), u.max_level)
				GameState.set("_stat_cache", {})
		var main: Node3D = (load("res://worlds/green_valley/map.tscn") as PackedScene).instantiate()
		add_child(main)
		for i in 20:
			await get_tree().physics_frame
		var found := scan(main)
		print("flicker check %s: %d faces, %d pairs of surfaces fight" % [" ".join(state) if not state.is_empty() else "(new farm)", last_count, found.size()])
		for f: Dictionary in found.slice(0, 400 if args.has("--verbose") else 40):
			print("  FAIL  %s" % f["text"])
		failed += found.size()
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit(1 if failed > 0 else 0)


## Every pair of surfaces under `root` that fight. One line per pair of
## nodes: {text, a, b, at, area}.
static func scan(root: Node) -> Array:
	var tris: Array = []      # [world a, b, c, normal, plane distance, look, node, tilt to the view, layer lift]
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		# (play-test 23: a character's shadow twin is never drawn, it only casts)
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		_collect(mi, tris)
	last_count = tris.size()
	# Faces in one plane share a bucket: the normal to a hundredth, the plane's
	# distance to a centimetre (and the next centimetre, for faces near an edge).
	var buckets: Dictionary = {}
	for i in tris.size():
		var t: Array = tris[i]
		var nq := Vector3i(((t[3] as Vector3) * 100.0).round())
		var dq := int(floor(float(t[4]) / 0.01))
		for k in [dq, dq + 1]:
			var key := "%d,%d,%d,%d" % [nq.x, nq.y, nq.z, k]
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(i)
	var pairs: Dictionary = {}
	for key: String in buckets:
		var ids: Array = buckets[key]
		if ids.size() < 2:
			continue
		# In the plane: sweep along one axis.
		var n0: Vector3 = tris[ids[0]][3]
		var ux := n0.cross(Vector3.RIGHT if absf(n0.x) < 0.9 else Vector3.UP).normalized()
		var uy := n0.cross(ux)
		var items: Array = []
		for id in ids:
			var t: Array = tris[id]
			var pa := Vector2((t[0] as Vector3).dot(ux), (t[0] as Vector3).dot(uy))
			var pb := Vector2((t[1] as Vector3).dot(ux), (t[1] as Vector3).dot(uy))
			var pc := Vector2((t[2] as Vector3).dot(ux), (t[2] as Vector3).dot(uy))
			var lo := Vector2(minf(pa.x, minf(pb.x, pc.x)), minf(pa.y, minf(pb.y, pc.y)))
			var hi := Vector2(maxf(pa.x, maxf(pb.x, pc.x)), maxf(pa.y, maxf(pb.y, pc.y)))
			items.append([lo.x, hi.x, lo.y, hi.y, PackedVector2Array([pa, pb, pc]), id])
		items.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for i in items.size():
			var a: Array = items[i]
			var ta: Array = tris[a[5]]
			for j in range(i + 1, items.size()):
				var b: Array = items[j]
				if float(b[0]) >= float(a[1]) - 0.001:
					break
				if float(b[2]) >= float(a[3]) - 0.001 or float(a[2]) >= float(b[3]) - 0.001:
					continue
				var tb: Array = tris[b[5]]
				if ta[5] == tb[5] or (ta[3] as Vector3).dot(tb[3]) < 0.9995:
					continue
				# (a plane moved along its normal moves in depth by that over
				# the cosine of its tilt to the view)
				# (measured between the two faces themselves: far from the
				# origin the planes' distances are not exact enough)
				var apart := (ta[3] as Vector3).dot((ta[0] as Vector3) - (tb[0] as Vector3))
				var depth_gap := apart / maxf(float(ta[7]), 0.02) + float(ta[8]) - float(tb[8])
				if absf(depth_gap) > FIGHT:
					continue
				var area := 0.0
				for poly: PackedVector2Array in Geometry2D.intersect_polygons(a[4], b[4]):
					area += absf(_area(poly))
				if area < 0.0004:
					continue
				var na: Node = ta[6]
				var nb: Node = tb[6]
				var pk := "%d|%d" % [mini(na.get_instance_id(), nb.get_instance_id()), maxi(na.get_instance_id(), nb.get_instance_id())]
				if not pairs.has(pk):
					pairs[pk] = {"a": na, "b": nb, "area": 0.0, "at": ((ta[0] as Vector3) + (ta[1] as Vector3) + (ta[2] as Vector3)) / 3.0, "n": ta[3], "ca": ta[5], "cb": tb[5]}
				(pairs[pk] as Dictionary)["area"] = float(pairs[pk]["area"]) + area
	var out: Array = []
	for pk: String in pairs:
		var p: Dictionary = pairs[pk]
		if float(p["area"]) < MIN_AREA:
			continue
		var at: Vector3 = p["at"]
		p["text"] = "%s and %s lie in one plane at (%.2f, %.3f, %.2f), facing %s, over %.3f m2 (%s on %s)" % [
			_path(p["a"]), _path(p["b"]) if p["a"] != p["b"] else "itself", at.x, at.y, at.z, (p["n"] as Vector3).snappedf(0.01), float(p["area"]), p["ca"], p["cb"]]
		out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["area"]) > float(b["area"]))
	return out


static func _path(n: Node) -> String:
	var parts: Array = []
	var at := n
	while at != null and parts.size() < 4:
		parts.push_front(String(at.name))
		at = at.get_parent()
	return "/".join(parts)


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


## What a surface looks like, as far as fighting goes: its material and colour.
static func _look(mi: MeshInstance3D, surface: int) -> Array:
	var mat: Material = mi.material_override
	if mat == null:
		mat = mi.get_surface_override_material(surface)
	if mat == null:
		mat = mi.mesh.surface_get_material(surface)
	var kind := "none"
	var albedo := Color.WHITE
	var by_vertex := true
	var both_sides := false
	if mat is ShaderMaterial:
		kind = String((mat as ShaderMaterial).shader.resource_path.get_file().get_basename())
	elif mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		kind = "flat" if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else "lit"
		albedo = bm.albedo_color
		by_vertex = bm.vertex_color_use_as_albedo
		both_sides = bm.cull_mode == BaseMaterial3D.CULL_DISABLED
		if bm.no_depth_test:
			kind = ""
	return [kind, albedo, by_vertex, both_sides]


static func _collect(mi: MeshInstance3D, tris: Array) -> void:
	var xf := mi.global_transform
	# The camera never turns: only the faces turned towards it are ever seen.
	var to_camera := (Basis(Vector3.UP, deg_to_rad(Config.CAMERA_YAW_DEG)) * Basis(Vector3.RIGHT, -deg_to_rad(Config.CAMERA_PITCH_DEG))).z
	for s in mi.mesh.get_surface_count():
		var look := _look(mi, s)
		if look[0] == "" or look[0] == "outline":
			continue
		var arrays := mi.mesh.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := idx.size() if not idx.is_empty() else verts.size()
		var k := 0
		while k + 2 < count:
			var i0 := idx[k] if not idx.is_empty() else k
			var i1 := idx[k + 1] if not idx.is_empty() else k + 1
			var i2 := idx[k + 2] if not idx.is_empty() else k + 2
			k += 3
			var a := xf * verts[i0]
			var b := xf * verts[i1]
			var c := xf * verts[i2]
			# (Godot's front faces wind clockwise)
			var cross := (c - a).cross(b - a)
			var area := cross.length() * 0.5
			if area < 0.0004:
				continue
			var n := cross.normalized()
			var col: Color = look[1]
			var lift := 0.0
			if bool(look[2]) and i0 < cols.size():
				if look[0] == "toon":
					lift = roundf((1.0 - cols[i0].a) * 255.0) * MeshKit.LAYER_STEP
					col = Color(cols[i0].r, cols[i0].g, cols[i0].b)
				else:
					col = col * cols[i0]
			var ck := "%s %s" % [look[0], col.to_html(col.a < 0.999)]
			var tilt := n.dot(to_camera)
			if tilt > 0.02:
				tris.append([a, b, c, n, n.dot(a), ck, mi, tilt, lift])
			elif bool(look[3]) and tilt < -0.02:
				tris.append([a, c, b, -n, -n.dot(a), ck, mi, -tilt, lift])
