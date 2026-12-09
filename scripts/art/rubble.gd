class_name Rubble
## Play-test 6: Galician rubble masonry (cachotería). Field stones of every size
## laid without courses (each column of stones has its own joints, so no line
## runs along the wall), dark joints showing between them, and moss on the
## ledges of the lower stones and in a ragged band at the foot. Every stone
## building's walls use it (the farm's boundary walls are StoneWall).
##
## Neighbouring columns stand out from the wall by different amounts (2 cm
## apart), so the stones that overlap never share a face and do not flicker.

const STONES := [Color("b4ad9f"), Color("9d968a"), Color("c2baa9"), Color("8e887d"), Color("aa9d86"), Color("857f75"), Color("b8a78c"), Color("a3a29a")]
const JOINT := Color("5f5a52")
const MOSS := [Color("5f8f3c"), Color("78a648"), Color("4e7d34"), Color("8db35a")]


## The stones of one wall face. `along_x`: the face runs along x at z = `fixed`
## (else along z at x = `fixed`), from `a0` to `a1` and from `y0` to `y1`;
## `out` is the side it looks to (+1 or -1 on the other axis). `moss` scales
## how mossy it is (0 = none).
static func face(along_x: bool, a0: float, a1: float, fixed: float, y0: float, y1: float, salt: int,
		out: float = 1.0, moss: float = 1.0) -> Array:
	var K := MeshKit
	var p: Array = []
	if a1 - a0 < 0.1 or y1 - y0 < 0.1:
		return p
	var x := a0
	var k := 0
	while x < a1 - 0.03:
		var w := minf(0.26 + 0.52 * rnd(salt, 1, k), a1 - x)
		if a1 - (x + w) < 0.22:
			w = a1 - x          # no sliver of a stone at the end
		var proud := 0.045 + 0.02 * float(k % 2)
		var y := y0
		var j := 0
		var first := 0.12 + 0.24 * rnd(salt, 2, k)     # every column starts at its own height
		while y < y1 - 0.03:
			var sh := first if j == 0 else 0.16 + 0.38 * rnd(salt + 3, k, j)
			sh = minf(sh, y1 - y)
			if y1 - (y + sh) < 0.13:
				sh = y1 - y
			var sw := w + 0.02 + 0.07 * rnd(salt + 5, k, j)
			var u := x + w * 0.5 + (rnd(salt + 7, k, j) - 0.5) * 0.05
			var tilt := (rnd(salt + 13, k, j) - 0.5) * 12.0
			var col: Color = STONES[int(rnd(salt + 17, k, j) * STONES.size()) % STONES.size()]
			var cy := y + sh * 0.5
			var depth := proud + 0.012 * float(j % 2) * float(k % 2 == 0)
			if along_x:
				p.append(K.box(Vector3(sw - 0.05, sh - 0.045, depth), Vector3(u, cy, fixed + out * depth * 0.5), col, Vector3(0, 0, tilt)))
			else:
				p.append(K.box(Vector3(depth, sh - 0.045, sw - 0.05), Vector3(fixed + out * depth * 0.5, cy, u), col, Vector3(tilt, 0, 0)))
			# Moss on the ledge of a stone: often low down, now and then higher up.
			var low := 1.0 - clampf((cy - y0) / 1.8, 0.0, 1.0)
			if moss > 0.0 and rnd(salt + 19, k, j) < moss * (0.14 + 0.5 * low):
				var m: Color = MOSS[int(rnd(salt + 23, k, j) * MOSS.size()) % MOSS.size()]
				var mw := (sw - 0.1) * (0.45 + 0.45 * rnd(salt + 29, k, j))
				var mu := u + (rnd(salt + 31, k, j) - 0.5) * (sw - mw) * 0.6
				var my := y + sh - 0.045
				var mh := 0.1 + 0.1 * rnd(salt + 37, k, j)
				if along_x:
					p.append(K.sph(0.5, Vector3(mu, my, fixed + out * (depth + 0.01)), m, Vector3(mw, mh, 0.12)))
				else:
					p.append(K.sph(0.5, Vector3(fixed + out * (depth + 0.01), my, mu), m, Vector3(0.12, mh, mw)))
			# ... and now and then a patch creeping over a low stone's face.
			elif moss > 0.0 and low > 0.4 and rnd(salt + 59, k, j) < moss * 0.18:
				var m3: Color = MOSS[int(rnd(salt + 61, k, j) * MOSS.size()) % MOSS.size()]
				var pw := (sw - 0.1) * (0.35 + 0.35 * rnd(salt + 67, k, j))
				var ph := (sh - 0.06) * (0.4 + 0.4 * rnd(salt + 71, k, j))
				if along_x:
					p.append(K.sph(0.5, Vector3(u, cy - sh * 0.15, fixed + out * (depth + 0.01)), m3, Vector3(pw, ph, 0.06)))
				else:
					p.append(K.sph(0.5, Vector3(fixed + out * (depth + 0.01), cy - sh * 0.15, u), m3, Vector3(0.06, ph, pw)))
			y += sh
			j += 1
		x += w
		k += 1
	# A ragged band of moss and grass along the foot of the wall.
	if moss > 0.0 and y0 < 0.05:
		var f := a0
		var i := 0
		while f < a1 - 0.1:
			var fw := minf(0.3 + 0.55 * rnd(salt + 41, 0, i), a1 - f)
			if rnd(salt + 43, 0, i) < 0.8 * moss:
				var m2: Color = MOSS[int(rnd(salt + 47, 0, i) * MOSS.size()) % MOSS.size()]
				var fh := 0.16 + 0.2 * rnd(salt + 53, 0, i)
				var at := f + fw * 0.5
				if along_x:
					p.append(K.sph(0.5, Vector3(at, 0.02, fixed + out * 0.07), m2, Vector3(fw, fh * 2.0, 0.12)))
				else:
					p.append(K.sph(0.5, Vector3(fixed + out * 0.07, 0.02, at), m2, Vector3(0.12, fh * 2.0, fw)))
			f += fw
			i += 1
	return p


## Dressed granite corner stones (quoins), long and short in turn, `h` high
## from `y0`, at the corner (x, z) of a wall whose faces look to `sx` and `sz`.
static func quoins(x: float, z: float, sx: float, sz: float, y0: float, h: float, col: Color = ModelsV2.GRANITE_L) -> Array:
	var p: Array = []
	var rows := maxi(2, int(round(h / 0.38)))
	var rh := h / rows
	for r in rows:
		var lx := 0.52 if r % 2 == 0 else 0.3
		var lz := 0.3 if r % 2 == 0 else 0.52
		p.append(MeshKit.box(Vector3(lx, rh - 0.04, lz), Vector3(x - sx * (lx * 0.5 - 0.09), y0 + rh * (r + 0.5), z - sz * (lz * 0.5 - 0.09)), col))
	return p


## A stable pseudo-random number in [0, 1) (the same wall always looks the same).
static func rnd(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	return float(absi(h) % 10007) / 10007.0
