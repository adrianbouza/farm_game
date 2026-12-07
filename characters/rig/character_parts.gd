class_name CharacterParts
extends RefCounted
## Primitive-built parts of the modular chibi rig. Every function returns
## MeshKit parts in the local space of the rig node that shows them. White
## parts tagged with a palette slot take that slot's colour from the character
## material; untagged parts keep their own colour (buttons, soles, stripes).

enum { NONE, SKIN, HAIR, TOP, TOP2, BOTTOM, BOOTS, HAT, ACCENT }

const W := Color.WHITE
const SHADE := Color(0.78, 0.78, 0.78)      # darker shade of the slot colour
const DEEP := Color(0.58, 0.58, 0.58)
const INK := Color("3a2616")
const SOLE := Color("4a3a30")
const CREAM := Color("fbf3df")
const METAL := Color("c8c8c8")
const GOLD := Color("f2c94c")

# ---- rig measurements (metres; total height matches the v1 figure)
const HEAD_Y := 1.33
const HEAD_R := 0.33
const SHOULDER_Y := 1.02
const HIP_Y := 0.46
const ARM_LEN := 0.4
const BODY_SCALE := {"round": Vector3(1, 1, 1), "slim": Vector3(0.85, 1, 0.86), "sturdy": Vector3(1.15, 1, 1.08)}
const SHOULDER_X := {"round": 0.34, "slim": 0.3, "sturdy": 0.385}
const HIP_X := {"round": 0.13, "slim": 0.115, "sturdy": 0.15}

## Which sleeves a top has: [length "short"/"rolled"/"long", palette slot].
const SLEEVES := {
	"tshirt": ["short", TOP], "flannel": ["long", TOP], "overalls": ["short", TOP2], "hoodie": ["long", TOP],
	"apron_dress": ["short", TOP], "vest": ["rolled", TOP2], "striped_apron": ["short", TOP2], "rubber_apron": ["rolled", TOP2],
	"flannel_check": ["long", TOP], "work_suit": ["long", TOP], "hivis": ["short", TOP2], "coverall": ["long", TOP],
}


static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _t(parts: Array, slot: int) -> Array:
	return MeshKit.pal(parts, slot)


# ---------------------------------------------------------------- head
static func skull() -> Array:
	var K := MeshKit
	return _t([K.sph(HEAD_R, v(0, 0, 0), W), K.sph(0.07, v(0.32, -0.02, 0), W, v(0.6, 1, 1)), K.sph(0.07, v(-0.32, -0.02, 0), W, v(0.6, 1, 1))], SKIN)


static func hair(style: String, has_hat: bool) -> Array:
	var K := MeshKit
	var cap := [K.dome(0.345, v(0, 0.035, -0.03), W, v(1.02, 1, 1.04), v(-20, 0, 0))]
	var p: Array = []
	match style:
		"short":
			p = cap + [K.sph(0.11, v(0.12, 0.25, 0.2), W, v(1.5, 0.7, 1)), K.sph(0.1, v(-0.14, 0.24, 0.19), W, v(1.4, 0.7, 1))]
		"buzz":
			p = [K.dome(0.337, v(0, 0.02, -0.02), SHADE, v(1, 1, 1.02), v(-16, 0, 0))]
		"curly":
			p = cap.duplicate()
			for a in 8:
				var ang := a * TAU / 8.0
				p.append(K.sph(0.125, v(sin(ang) * 0.27, 0.12, cos(ang) * 0.25 - 0.04), W))
			if not has_hat:
				for a in 5:
					var ang := a * TAU / 5.0 + 0.3
					p.append(K.sph(0.13, v(sin(ang) * 0.15, 0.3, cos(ang) * 0.15 - 0.03), W))
				p.append(K.sph(0.13, v(0, 0.36, -0.03), W))
		"ponytail":
			p = cap + [K.sph(0.11, v(0, 0.2, 0.24), W, v(2.0, 0.7, 1)), K.sph(0.1, v(0, 0.1, -0.36), SHADE),
				K.cap(0.085, 0.36, v(0, -0.1, -0.43), W, v(-22, 0, 0))]
		"bun":
			p = cap + [K.sph(0.11, v(0, 0.2, 0.24), W, v(2.0, 0.7, 1))]
			p.append(K.sph(0.15, v(0, 0.06, -0.37) if has_hat else v(0, 0.36, -0.12), W))
		"long":
			p = cap + [K.sph(0.11, v(0, 0.2, 0.24), W, v(2.2, 0.7, 1)), K.sph(0.33, v(0, -0.17, -0.11), W, v(1.04, 1.12, 0.8)),
				K.box(v(0.5, 0.3, 0.16), v(0, -0.44, -0.2), W)]
	return _t(p, HAIR)


static func hat(style: String) -> Array:
	var K := MeshKit
	var p: Array = []
	match style:
		"straw", "straw_wide":
			var r := 0.54 if style == "straw_wide" else 0.46
			p = [K.cyl(r, r, 0.04, v(0, 0.2, -0.03), W, v(-12, 0, 0), 14), K.cyl(0.23, 0.28, 0.2, v(0, 0.31, -0.06), W, v(-12, 0, 0), 12),
				K.cyl(0.285, 0.285, 0.06, v(0, 0.25, -0.045), DEEP, v(-12, 0, 0), 12)]
		"flower_straw":
			# v5 reward (Every Tile): a straw hat with a flower.
			return _t([K.cyl(0.54, 0.54, 0.04, v(0, 0.2, -0.03), W, v(-12, 0, 0), 14), K.cyl(0.23, 0.28, 0.2, v(0, 0.31, -0.06), W, v(-12, 0, 0), 12),
				K.cyl(0.285, 0.285, 0.06, v(0, 0.25, -0.045), DEEP, v(-12, 0, 0), 12)], HAT) + [K.sph(0.07, v(0.2, 0.33, 0.14), Color("e58ad0")),
				K.sph(0.045, v(0.2, 0.36, 0.17), GOLD), K.sph(0.05, v(0.13, 0.32, 0.2), Color("6baf3c"))]
		"golden_straw":
			# v5 reward (100%): a golden straw hat (it keeps its own colour).
			return [K.cyl(0.5, 0.5, 0.04, v(0, 0.2, -0.03), GOLD, v(-12, 0, 0), 14), K.cyl(0.23, 0.28, 0.2, v(0, 0.31, -0.06), GOLD, v(-12, 0, 0), 12),
				K.cyl(0.285, 0.285, 0.06, v(0, 0.25, -0.045), Color("d9a62e"), v(-12, 0, 0), 12), K.sph(0.04, v(0, 0.43, -0.07), Color("fff3a0"))]
		"conductor":
			# v5 reward (All Aboard): the conductor's cap.
			return [K.cyl(0.33, 0.35, 0.16, v(0, 0.24, 0), Color("34507a"), v(-4, 0, 0), 14), K.cyl(0.36, 0.36, 0.035, v(0, 0.33, 0), Color("2a4163"), v(-4, 0, 0), 14),
				K.cyl(0.355, 0.355, 0.04, v(0, 0.2, 0), GOLD, v(-4, 0, 0), 14), K.box(v(0.34, 0.03, 0.16), v(0, 0.15, 0.36), INK, v(8, 0, 0)),
				K.sph(0.04, v(0, 0.27, 0.34), GOLD)]
		"sun_hat":
			p = [K.cyl(0.34, 0.6, 0.1, v(0, 0.17, -0.03), W, v(-12, 0, 0), 14), K.dome(0.3, v(0, 0.19, -0.04), W, v(1, 0.8, 1), v(-12, 0, 0)),
				K.cyl(0.305, 0.305, 0.05, v(0, 0.22, -0.045), DEEP, v(-12, 0, 0), 12)]
		"cap", "cap_back":
			var s := -1.0 if style == "cap_back" else 1.0
			p = [K.dome(0.35, v(0, 0.05, 0), W, v(1, 1, 1.02)), K.box(v(0.34, 0.035, 0.17), v(0, 0.15, 0.39 * s), SHADE, v(4 * s, 0, 0)),
				K.sph(0.035, v(0, 0.4, 0), SHADE)]
		"bandana":
			p = [K.dome(0.347, v(0, 0.04, -0.02), W, v(1.01, 0.95, 1.03), v(-10, 0, 0)), K.sph(0.07, v(0.05, 0.06, -0.37), SHADE),
				K.box(v(0.07, 0.16, 0.04), v(0.09, -0.04, -0.38), W, v(0, 0, 18)), K.box(v(0.07, 0.13, 0.04), v(-0.02, -0.03, -0.38), W, v(0, 0, -14))]
		"beanie", "pompom":
			p = [K.dome(0.35, v(0, 0.07, -0.01), W, v(1, 1.12, 1.02), v(-6, 0, 0)), K.cyl(0.362, 0.362, 0.1, v(0, 0.1, -0.01), SHADE, v(-6, 0, 0), 14)]
			if style == "pompom":
				p = _t(p, HAT) + [K.sph(0.1, v(0, 0.5, -0.05), CREAM)]
				return p
		"flat_cap":
			p = [K.sph(0.36, v(0, 0.2, 0.02), W, v(1.06, 0.42, 1.2), v(-6, 0, 0)), K.box(v(0.34, 0.035, 0.16), v(0, 0.13, 0.38), SHADE, v(10, 0, 0))]
		"paper_cap":
			return [K.box(v(0.3, 0.17, 0.5), v(0, 0.36, 0), CREAM, v(-6, 0, 0)), K.box(v(0.31, 0.05, 0.51), v(0, 0.31, 0.005), Color("6baf3c"), v(-6, 0, 0))]
		"miner_helmet":
			p = _t([K.dome(0.37, v(0, 0.05, 0), W), K.cyl(0.42, 0.42, 0.04, v(0, 0.09, 0), SHADE, v(0, 0, 0), 14)], HAT)
			return p + [K.cyl(0.08, 0.08, 0.07, v(0, 0.24, 0.35), METAL, v(78, 0, 0), 10), K.cyl(0.06, 0.06, 0.02, v(0, 0.25, 0.39), Color("fff3a0"), v(78, 0, 0), 10)]
		"hard_hat":
			p = [K.dome(0.37, v(0, 0.05, 0), W), K.box(v(0.09, 0.05, 0.62), v(0, 0.41, 0), SHADE), K.box(v(0.5, 0.035, 0.22), v(0, 0.09, 0.36), W, v(8, 0, 0)),
				K.cyl(0.385, 0.385, 0.04, v(0, 0.08, 0), SHADE, v(0, 0, 0), 14)]
	return _t(p, HAT)


static func extras(list: Array) -> Array:
	var K := MeshKit
	var p: Array = []
	if list.has("glasses"):
		for x: float in [-0.125, 0.125]:
			p.append(K.cyl(0.09, 0.09, 0.025, v(x, 0.0, 0.318), INK, v(90, 0, 0), 12))
			p.append(K.cyl(0.066, 0.066, 0.03, v(x, 0.0, 0.322), Color("dff1fb"), v(90, 0, 0), 12))
		p.append(K.box(v(0.08, 0.025, 0.02), v(0, 0.01, 0.33), INK))
		p.append(K.box(v(0.02, 0.025, 0.2), v(0.215, 0.0, 0.22), INK))
		p.append(K.box(v(0.02, 0.025, 0.2), v(-0.215, 0.0, 0.22), INK))
	if list.has("scarf"):
		p += _t([K.cyl(0.2, 0.24, 0.12, v(0, -0.31, 0), W, v(0, 0, 0), 12), K.box(v(0.11, 0.24, 0.05), v(0.1, -0.42, 0.2), SHADE, v(0, 0, 10))], ACCENT)
	return p


## Curved patch on the front of the head that carries the face texture.
static func face_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var nx := 8
	var ny := 6
	var r := HEAD_R * 1.012
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var w := float(j) / ny
			var yaw := lerpf(-0.95, 0.95, u)
			var pitch := lerpf(0.5, -0.62, w)
			var n := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
			verts.append(n * r)
			normals.append(n)
			uvs.append(Vector2(1.0 - u, w))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			indices.append_array(PackedInt32Array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ---------------------------------------------------------------- torso
static func torso(style: String, accessories: Array) -> Array:
	var K := MeshKit
	var base := [K.cap(0.27, 0.62, v(0, 0.76, 0), W)]
	var p: Array = []
	match style:
		"flannel", "flannel_check":
			p = _t(base, TOP)
			var line := INK if style == "flannel_check" else Color(0, 0, 0, 1)
			var rings: Array = []
			for y: float in [0.62, 0.78, 0.94]:
				rings.append(K.cyl(0.274, 0.274, 0.035, v(0, y, 0), DEEP if style == "flannel" else line, v(0, 0, 0), 12))
			for a in 6:
				var ang := a * TAU / 6.0
				rings.append(K.box(v(0.035, 0.42, 0.02), v(sin(ang) * 0.268, 0.78, cos(ang) * 0.268), DEEP if style == "flannel" else line, v(0, rad_to_deg(ang), 0)))
			p += _t(rings, TOP) if style == "flannel" else rings
			p += _t([K.box(v(0.2, 0.06, 0.1), v(0, 1.05, 0.14), SHADE, v(20, 0, 0))], TOP)
			if style == "flannel_check":
				for x: float in [-0.13, 0.13]:
					p.append(K.box(v(0.05, 0.5, 0.03), v(x, 0.82, 0.265), Color("5a3a22"), v(-4, 0, 0)))
					p.append(K.box(v(0.05, 0.5, 0.03), v(x, 0.82, -0.265), Color("5a3a22"), v(4, 0, 0)))
		"overalls":
			p = _t(base, TOP2)
			p += _t([K.cyl(0.287, 0.28, 0.27, v(0, 0.6, 0), W, v(0, 0, 0), 12), K.box(v(0.32, 0.26, 0.05), v(0, 0.84, 0.25), W, v(-4, 0, 0)),
				K.box(v(0.07, 0.3, 0.04), v(0.13, 0.98, 0.2), SHADE, v(-30, 0, 0)), K.box(v(0.07, 0.3, 0.04), v(-0.13, 0.98, 0.2), SHADE, v(-30, 0, 0)),
				K.box(v(0.07, 0.42, 0.04), v(0.13, 0.9, -0.25), SHADE, v(8, 0, 0)), K.box(v(0.07, 0.42, 0.04), v(-0.13, 0.9, -0.25), SHADE, v(8, 0, 0)),
				K.box(v(0.16, 0.1, 0.02), v(0, 0.84, 0.28), SHADE)], TOP)
			p += [K.sph(0.028, v(0.13, 0.94, 0.275), GOLD), K.sph(0.028, v(-0.13, 0.94, 0.275), GOLD)]
		"hoodie":
			p = _t(base + [K.sph(0.2, v(0, 1.04, -0.2), SHADE, v(1.25, 0.8, 1)), K.box(v(0.3, 0.14, 0.04), v(0, 0.66, 0.262), SHADE),
				K.cyl(0.282, 0.282, 0.07, v(0, 0.5, 0), SHADE, v(0, 0, 0), 12)], TOP)
			p += [K.box(v(0.02, 0.14, 0.02), v(0.06, 0.94, 0.27), CREAM), K.box(v(0.02, 0.14, 0.02), v(-0.06, 0.94, 0.27), CREAM)]
		"apron_dress":
			p = _t(base + [K.cyl(0.26, 0.4, 0.3, v(0, 0.52, 0), W, v(0, 0, 0), 12)], TOP)
			p += [K.box(v(0.28, 0.3, 0.04), v(0, 0.84, 0.255), CREAM, v(-4, 0, 0)), K.cyl(0.27, 0.41, 0.3, v(0, 0.52, 0.012), CREAM, v(0, 0, 0), 6),
				K.box(v(0.3, 0.05, 0.05), v(0, 0.68, 0.275), SHADE)]
			p[-1]["pal"] = TOP
		"vest":
			p = _t(base, TOP2)
			p += _t([K.cyl(0.287, 0.287, 0.46, v(0, 0.8, 0), W, v(0, 0, 0), 12)], TOP)
			p += _t([K.box(v(0.09, 0.47, 0.03), v(0, 0.8, 0.28), W)], TOP2)
			p += [K.sph(0.02, v(0.07, 0.72, 0.29), GOLD), K.sph(0.02, v(0.07, 0.86, 0.29), GOLD)]
		"striped_apron":
			p = _t(base, TOP2)
			for i in 5:
				var x := (i - 2) * 0.072
				var stripe := K.box(v(0.072, 0.56, 0.04), v(x, 0.7, 0.262 - absf(x) * 0.22), W if i % 2 == 0 else CREAM, v(-3, 0, 0))
				if i % 2 == 0:
					stripe["pal"] = TOP
				p.append(stripe)
			p += _t([K.box(v(0.05, 0.2, 0.03), v(0.1, 1.0, 0.2), SHADE, v(-30, 0, 0)), K.box(v(0.05, 0.2, 0.03), v(-0.1, 1.0, 0.2), SHADE, v(-30, 0, 0)),
				K.cyl(0.283, 0.283, 0.05, v(0, 0.62, 0), SHADE, v(0, 0, 0), 12)], TOP)
		"rubber_apron":
			p = _t(base, TOP2)
			p += _t([K.box(v(0.4, 0.66, 0.05), v(0, 0.64, 0.25), W, v(-3, 0, 0)), K.box(v(0.05, 0.22, 0.03), v(0.1, 1.0, 0.2), SHADE, v(-30, 0, 0)),
				K.box(v(0.05, 0.22, 0.03), v(-0.1, 1.0, 0.2), SHADE, v(-30, 0, 0)), K.cyl(0.283, 0.283, 0.05, v(0, 0.66, 0), SHADE, v(0, 0, 0), 12)], TOP)
		"work_suit":
			p = _t(base + [K.box(v(0.12, 0.1, 0.03), v(0.11, 0.9, 0.262), SHADE), K.box(v(0.12, 0.1, 0.03), v(-0.11, 0.9, 0.262), SHADE),
				K.box(v(0.22, 0.06, 0.1), v(0, 1.05, 0.14), SHADE, v(20, 0, 0)), K.cyl(0.282, 0.282, 0.06, v(0, 0.52, 0), DEEP, v(0, 0, 0), 12)], TOP)
		"hivis":
			p = _t(base, TOP2)
			p += _t([K.cyl(0.288, 0.288, 0.48, v(0, 0.79, 0), W, v(0, 0, 0), 12)], TOP)
			p += [K.cyl(0.293, 0.293, 0.055, v(0, 0.68, 0), Color("f7f3c8"), v(0, 0, 0), 12), K.cyl(0.293, 0.293, 0.055, v(0, 0.88, 0), Color("f7f3c8"), v(0, 0, 0), 12)]
		"coverall":
			p = _t(base + [K.box(v(0.22, 0.06, 0.1), v(0, 1.05, 0.14), SHADE, v(20, 0, 0)), K.cyl(0.282, 0.282, 0.05, v(0, 0.56, 0), DEEP, v(0, 0, 0), 12)], TOP)
			p += [K.box(v(0.025, 0.4, 0.02), v(0, 0.82, 0.272), METAL),
				# Our own shipping patch: a white disc with a green leaf.
				K.cyl(0.055, 0.055, 0.02, v(0.13, 0.9, 0.262), CREAM, v(90, 0, 0), 10), K.sph(0.03, v(0.13, 0.9, 0.275), Color("6baf3c"), v(1.2, 0.7, 0.3), v(0, 0, 35))]
		_:
			p = _t(base + [K.cyl(0.16, 0.2, 0.05, v(0, 1.06, 0), SHADE, v(0, 0, 0), 10)], TOP)
	if accessories.has("tool_belt"):
		p += [K.cyl(0.292, 0.292, 0.07, v(0, 0.56, 0), Color("6b4a2e"), v(0, 0, 0), 12), K.box(v(0.1, 0.13, 0.07), v(-0.2, 0.52, 0.2), Color("8a5a2b")),
			K.box(v(0.06, 0.06, 0.03), v(0, 0.56, 0.29), GOLD)]
	if accessories.has("name_badge"):
		p += [K.box(v(0.09, 0.06, 0.02), v(-0.11, 0.93, 0.275), CREAM), K.box(v(0.06, 0.012, 0.022), v(-0.11, 0.93, 0.277), INK)]
	return p


## One arm, hanging down from the shoulder pivot.
static func arm(top_style: String, accessories: Array) -> Array:
	var K := MeshKit
	var sleeve: Array = SLEEVES.get(top_style, ["short", TOP])
	var cover := 0.2
	if sleeve[0] == "long":
		cover = ARM_LEN
	elif sleeve[0] == "rolled":
		cover = 0.28
	var p: Array = []
	if cover < ARM_LEN:
		p += _t([K.cap(0.078, ARM_LEN + 0.1, v(0, -ARM_LEN * 0.5, 0), W)], SKIN)
		p += _t([K.cap(0.092, cover + 0.12, v(0, -cover * 0.5 + 0.02, 0), W), K.cyl(0.096, 0.096, 0.04, v(0, -cover, 0), SHADE, v(0, 0, 0), 10)], sleeve[1])
	else:
		p += _t([K.cap(0.09, ARM_LEN + 0.1, v(0, -ARM_LEN * 0.5, 0), W), K.cyl(0.094, 0.094, 0.045, v(0, -ARM_LEN + 0.04, 0), SHADE, v(0, 0, 0), 10)], sleeve[1])
	# Mitten hand.
	p += _t([K.sph(0.105, v(0, -ARM_LEN - 0.03, 0), W, v(0.95, 1.05, 1.05)), K.sph(0.05, v(0, -ARM_LEN - 0.01, 0.09), W)], ACCENT if accessories.has("gloves") else SKIN)
	return p


# ---------------------------------------------------------------- legs
static func hips(style: String) -> Array:
	var K := MeshKit
	if style == "skirt":
		return _t([K.cyl(0.22, 0.38, 0.27, v(0, 0.46, 0), W, v(0, 0, 0), 12), K.cyl(0.38, 0.385, 0.03, v(0, 0.325, 0), SHADE, v(0, 0, 0), 12)], BOTTOM)
	return _t([K.sph(0.26, v(0, 0.5, 0), W, v(1.02, 0.62, 0.96))], BOTTOM)


## One leg below the hip pivot (without the boot).
static func leg(style: String, accessories: Array) -> Array:
	var K := MeshKit
	var p: Array = []
	match style:
		"shorts":
			p = _t([K.cap(0.092, 0.4, v(0, -0.17, 0), W)], SKIN) + _t([K.cap(0.112, 0.3, v(0, -0.08, 0), W), K.cyl(0.116, 0.116, 0.04, v(0, -0.2, 0), SHADE, v(0, 0, 0), 10)], BOTTOM)
		"skirt":
			p = _t([K.cap(0.092, 0.4, v(0, -0.17, 0), W)], SKIN)
		"work_trousers":
			p = _t([K.cap(0.108, 0.4, v(0, -0.17, 0), W), K.box(v(0.13, 0.11, 0.05), v(0, -0.2, 0.09), SHADE)], BOTTOM)
		_:
			p = _t([K.cap(0.104, 0.4, v(0, -0.17, 0), W), K.cyl(0.11, 0.11, 0.05, v(0, -0.27, 0), SHADE, v(0, 0, 0), 10)], BOTTOM)
	if accessories.has("knee_pads"):
		p.append(K.box(v(0.15, 0.12, 0.07), v(0, -0.19, 0.09), Color("3a3a3f")))
	return p


static func boot(style: String) -> Array:
	var K := MeshKit
	var foot_y := -HIP_Y
	match style:
		"rubber", "rubber_tall":
			var h := 0.3 if style == "rubber_tall" else 0.2
			return _t([K.cyl(0.125, 0.115, h, v(0, foot_y + 0.08 + h * 0.5, 0), W, v(0, 0, 0), 10), K.sph(0.13, v(0, foot_y + 0.085, 0.05), W, v(1, 0.66, 1.4)),
				K.cyl(0.133, 0.133, 0.035, v(0, foot_y + 0.08 + h, 0), SHADE, v(0, 0, 0), 10)], BOOTS)
		"sneakers":
			return _t([K.sph(0.125, v(0, foot_y + 0.1, 0.05), W, v(1, 0.62, 1.45))], BOOTS) + [
				K.box(v(0.24, 0.05, 0.36), v(0, foot_y + 0.025, 0.05), CREAM), K.box(v(0.1, 0.02, 0.1), v(0, foot_y + 0.17, 0.08), CREAM)]
	return _t([K.cyl(0.118, 0.118, 0.14, v(0, foot_y + 0.17, 0), W, v(0, 0, 0), 10), K.sph(0.13, v(0, foot_y + 0.1, 0.05), W, v(1, 0.66, 1.42)),
		K.sph(0.09, v(0, foot_y + 0.1, 0.17), SHADE, v(1.1, 0.7, 0.8))], BOOTS) + [K.box(v(0.25, 0.045, 0.38), v(0, foot_y + 0.022, 0.05), SOLE)]
