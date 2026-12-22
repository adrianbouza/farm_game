class_name MeshKit
extends RefCounted
## Builds low-poly meshes from lists of primitive "parts" and merges each model
## into a single vertex-coloured ArrayMesh sharing one toon material.

enum { BOX, SPHERE, CYLINDER, CAPSULE, DOME, PRISM }

## Play-test 20: two colours of one model in the same plane (a board flush on
## a wall, a patch on a trouser leg) fought for every pixel, and the picture
## flickered as the camera moved. Every colour of a model gets a layer, in
## the order the colours come in its parts (0 for the first, at most
## MAX_LAYER); the toon shader draws a layer LAYER_STEP nearer the camera than
## the one before, so the later colour always wins. The layer travels in the
## vertex colour's alpha (255 - layer).
const MAX_LAYER := 40
const LAYER_STEP := 0.00008

static var _cache: Dictionary = {}
static var _materials: Dictionary = {}
static var _outlined: Array = []       # WeakRef of every material with an outline pass
static var _outlines_on: bool = true


# ---------------------------------------------------------------- part helpers
static func box(size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"t": BOX, "size": size, "p": pos, "c": col, "r": rot}


static func sph(radius: float, pos: Vector3, col: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"t": SPHERE, "radius": radius, "p": pos, "c": col, "s": sc, "r": rot}


## A sphere with fewer faces, for small parts drawn many times (leaves, berries,
## petals): `seg` sides around and half as many rings, against 12 and 6.
static func sph_low(radius: float, pos: Vector3, col: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, seg: int = 6) -> Dictionary:
	return {"t": SPHERE, "radius": radius, "p": pos, "c": col, "s": sc, "r": rot, "seg": seg}


static func dome(radius: float, pos: Vector3, col: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"t": DOME, "radius": radius, "p": pos, "c": col, "s": sc, "r": rot}


static func cyl(r_top: float, r_bottom: float, height: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, sides: int = 12) -> Dictionary:
	return {"t": CYLINDER, "rt": r_top, "rb": r_bottom, "h": height, "p": pos, "c": col, "r": rot, "sides": sides}


## A triangular prism (apex up, the triangle across x, extruded along z), as
## big as `size`: gable ends and other wedges.
static func prism(size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"t": PRISM, "size": size, "p": pos, "c": col, "r": rot}


static func cap(radius: float, height: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"t": CAPSULE, "radius": radius, "h": height, "p": pos, "c": col, "r": rot}


# ---------------------------------------------------------------- materials
## kind: "toon" (outlined), "flat" (no outline, for ground), "sway" (ripe crops),
## "gold" (swaying golden crops)
static func material(kind: String = "toon") -> ShaderMaterial:
	if _materials.has(kind):
		return _materials[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/toon.gdshader")
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# The Compatibility (Web) renderer hands shaders linear vertex colours
		# and a light colour that is PI times larger; compensate so both
		# renderers show the same palette.
		m.set_shader_parameter("vertex_gamma", 1.0)
		m.set_shader_parameter("light_gain", 0.27)
	if kind == "sway" or kind == "gold":
		m.set_shader_parameter("sway", 0.05)
	if kind == "gold":
		m.set_shader_parameter("tint", Color("ffd23f"))
		m.set_shader_parameter("tint_mix", 0.8)
	if kind != "flat":
		var o := ShaderMaterial.new()
		o.shader = load("res://art/shaders/outline.gdshader")
		o.set_shader_parameter("outline_color", Config.COL_OUTLINE)
		if kind == "sway" or kind == "gold":
			o.set_shader_parameter("sway", 0.05)
		m.set_meta("outline", o)
		m.next_pass = o if _outlines_on else null
		_outlined.append(weakref(m))
	_materials[kind] = m
	return m


## Tags parts with a palette slot (1..8, see toon.gdshader): their vertex
## colour is multiplied by that slot's colour of the character material.
static func pal(parts: Array, slot: int) -> Array:
	for part: Dictionary in parts:
		part["pal"] = slot
	return parts


## A toon material of its own for one character; `colors` = slot -> Color.
static func palette_material(colors: Dictionary) -> ShaderMaterial:
	var base := material("toon")
	var m := ShaderMaterial.new()
	m.shader = base.shader
	m.set_shader_parameter("vertex_gamma", base.get_shader_parameter("vertex_gamma"))
	m.set_shader_parameter("light_gain", base.get_shader_parameter("light_gain"))
	m.set_shader_parameter("use_palette", true)
	for slot in colors:
		m.set_shader_parameter("pal_%d" % int(slot), colors[slot])
	m.set_meta("outline", base.get_meta("outline"))
	m.next_pass = base.get_meta("outline") if _outlines_on else null
	_outlined.append(weakref(m))
	return m


## Graphics quality: the outline pass doubles the draw calls, so "Low" drops it.
static func set_outlines(on: bool) -> void:
	_outlines_on = on
	var alive: Array = []
	for ref: WeakRef in _outlined:
		var m := ref.get_ref() as ShaderMaterial
		if m != null:
			m.next_pass = m.get_meta("outline") if on else null
			alive.append(ref)
	_outlined = alive


## Unshaded (optionally translucent) colour for ground markers and overlays.
static func flat_color(col: Color) -> StandardMaterial3D:
	var key := "flat_" + col.to_html()
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = m
	return m


## One plain material for meshes that only cast a shadow and are never seen.
static func shade_material() -> StandardMaterial3D:
	if _materials.has("shade"):
		return _materials["shade"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials["shade"] = m
	return m


# ---------------------------------------------------------------- building
static func build(parts: Array, key: String = "") -> ArrayMesh:
	if key != "" and _cache.has(key):
		return _cache[key]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var layers: Dictionary = {}
	for part: Dictionary in parts:
		var t: int = part["t"]
		# The shape at unit size, and the scale that makes it the part's size.
		var unit := _unit_arrays(part)
		var pv: PackedVector3Array = unit[0]
		var pn: PackedVector3Array = unit[1]
		var pi: PackedInt32Array = unit[2]
		var rot: Vector3 = part.get("r", Vector3.ZERO)
		var basis := Basis.from_euler(rot * (PI / 180.0))
		var sc: Vector3 = part.get("s", Vector3.ONE) * (unit[3] as Vector3)
		# Normals take the inverse scale (a flat side may be 0 thick).
		var inv := Vector3(_inverse(sc.x), _inverse(sc.y), _inverse(sc.z))
		var pos: Vector3 = part["p"]
		var col: Color = part["c"]
		var half_h: float = float(unit[4])
		var pal: float = float(part.get("pal", 0))
		var look := col.to_rgba32() * 16 + int(pal)
		if not layers.has(look):
			layers[look] = mini(layers.size(), MAX_LAYER)
		col.a = 1.0 - float(layers[look]) / 255.0
		var base := verts.size()
		for i in pv.size():
			var v := pv[i]
			var n := pn[i]
			var od: Vector3
			match t:
				BOX, PRISM:
					od = Vector3(signf(v.x), signf(v.y), signf(v.z))
				CYLINDER:
					var radial := Vector3(v.x, 0.0, v.z)
					od = radial.normalized() if radial.length() > 0.0001 else Vector3.ZERO
					if absf(absf(v.y) - half_h) < 0.0001:
						od.y = signf(v.y)
				_:
					od = (n * inv).normalized()
			verts.append(basis * (v * sc) + pos)
			normals.append((basis * (n * inv)).normalized())
			od = basis * od
			uv.append(Vector2(od.x, od.y))
			uv2.append(Vector2(od.z, pal))
			colors.append(col)
		for idx in pi:
			indices.append(base + idx)
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if key != "":
		_cache[key] = mesh
	return mesh


## [vertices, normals, indices, scale, half height of a cylinder before the
## scale] of a part's shape. Making a primitive mesh costs most of a
## millisecond on a real renderer (a farm has thousands of parts), so each
## shape is made once at unit size and scaled: a box, wedge, ball or dome
## by its size, a cylinder by its widest radius and its height. Only a
## capsule (round ends on a straight middle) is kept at its own size.
static var _unit_cache: Dictionary = {}

static func _inverse(x: float) -> float:
	return 1.0 / x if absf(x) > 0.000001 else 1000000.0

static func _unit_arrays(part: Dictionary) -> Array:
	var t := int(part["t"])
	var key: String
	var scale := Vector3.ONE
	var unit := part.duplicate()
	match t:
		BOX:
			key = "B"
			scale = part["size"]
			unit["size"] = Vector3.ONE
		PRISM:
			key = "P%s" % float(part.get("ltr", 0.5))
			scale = part["size"]
			unit["size"] = Vector3.ONE
		SPHERE, DOME:
			key = "S%d|%d" % [t, int(part.get("seg", 12))]
			var r := float(part["radius"])
			scale = Vector3(r, r, r)
			unit["radius"] = 1.0
		CYLINDER:
			var wide := maxf(float(part["rt"]), float(part["rb"]))
			if wide > 0.0 and float(part["h"]) > 0.0:
				unit["rt"] = float(part["rt"]) / wide
				unit["rb"] = float(part["rb"]) / wide
				unit["h"] = 1.0
				scale = Vector3(wide, float(part["h"]), wide)
			key = "C%s|%s|%s|%d" % [unit["rt"], unit["rb"], unit["h"], int(part["sides"])]
		_:
			key = "K%s|%s" % [part["radius"], part["h"]]
	var got: Array
	if _unit_cache.has(key):
		got = _unit_cache[key]
	else:
		var arr := _primitive(unit).get_mesh_arrays()
		got = [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_INDEX]]
		_unit_cache[key] = got
	return [got[0], got[1], got[2], scale, float(unit.get("h", 0.0)) * 0.5]


static func _primitive(part: Dictionary) -> PrimitiveMesh:
	match int(part["t"]):
		BOX:
			var b := BoxMesh.new()
			b.size = part["size"]
			return b
		PRISM:
			var pr := PrismMesh.new()
			pr.size = part["size"]
			# (0 or 1: a right-angled wedge, its tall side on the left or the right)
			pr.left_to_right = float(part.get("ltr", 0.5))
			return pr
		SPHERE, DOME:
			var s := SphereMesh.new()
			s.radius = part["radius"]
			var seg := int(part.get("seg", 12))
			s.radial_segments = seg
			if part["t"] == DOME:
				s.is_hemisphere = true
				s.height = part["radius"]
				s.rings = 4
			else:
				s.height = float(part["radius"]) * 2.0
				s.rings = seg / 2
			return s
		CYLINDER:
			var c := CylinderMesh.new()
			c.top_radius = part["rt"]
			c.bottom_radius = part["rb"]
			c.height = part["h"]
			c.radial_segments = part["sides"]
			c.rings = 0
			return c
		_:
			var k := CapsuleMesh.new()
			k.radius = part["radius"]
			k.height = maxf(part["h"], float(part["radius"]) * 2.0)
			k.radial_segments = 12
			k.rings = 4
			return k


## MeshInstance3D for a list of parts using the shared toon material.
static func instance(parts: Array, key: String = "", material_kind: String = "toon") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build(parts, key)
	mi.material_override = material(material_kind)
	return mi


## A named model from the Models library. To swap in artist-made art, save a
## scene at res://scenes/models/<model_id>.tscn and it is used instead.
static func model(model_id: String, material_kind: String = "toon") -> Node3D:
	var override := "res://scenes/models/%s.tscn" % model_id
	if ResourceLoader.exists(override):
		return (load(override) as PackedScene).instantiate() as Node3D
	return instance(Models.parts(model_id), "model_" + model_id, material_kind)


## A flat rectangle lying on the ground (unshaded, may be translucent).
const GROUND_QUAD_LIFT := 0.03


static func ground_quad(size: Vector2, col: Color, y: float = 0.02) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = flat_color(col)
	# Play-test 14: lifted clear of the ground layers (the farmland and the
	# beds were raised apart, see Ground).
	mi.position.y = y + GROUND_QUAD_LIFT
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func clear_caches() -> void:
	_cache.clear()
	_materials.clear()
	_outlined.clear()
