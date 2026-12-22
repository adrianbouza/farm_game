class_name Land
extends Node3D
## Play-test 23: the farm's land. "I want to limit the map at the beginning.
## Right now is too big. You should buy new parcels to amplify the land."
## The map is cut into parcels (rectangles); the farm starts on the home plot
## and the rest is the neighbour's fields, behind boundary stones ("marcos")
## and a wire fence, until a parcel is bought on its pad (the unlock
## "land_<id>"). This node draws the neighbour's ground and that boundary,
## keeps everyone on the farm's side of it and tells the ground, the camera
## and the stand what is owned.
##
## "Mover marcos": the stone on a parcel's edge can be pushed a little way in
## (GameState.marcos): the strip behind it is the farm's from then on and the
## parcel is cheaper to buy.

## id -> {"name": String, "rects": [Rect2], "from": id of the parcel it is
## bought from, "marco": [side, from, to, metres a push], "plots": [[Rect2, kind]]}
@export var parcels: Dictionary = {}
## Sides of the land that no wall closes (the road): a parcel not bought yet
## is fenced along them. Rectangles without area (a line).
@export var open_sides: Array[Rect2] = []

const HOME := &"home"
const PREFIX := "land_"
## How far past the farm's own land the camera looks.
const VIEW_MARGIN := 3.0
## The neighbour's meadow: a little paler and yellower than the farm's grass.
const MEADOW := Color("86ad52")
const MEADOW_2 := Color("7aa34b")
## A marco can be pushed this many times, each push making its parcel this
## much cheaper.
const MARCO_PUSHES := 3
const MARCO_DISCOUNT := 0.1
## How far along the road the farmer walks past the farm's own frontage.
const ROAD_REACH := 3.0
## Seconds between two pushes of a marco (twice that after being caught).
const MARCO_WAIT := 90.0
## ... and after being caught (he is alert by then: that is the wait).
const CAUGHT_WAIT := 30.0
## Caught: this share of the field's price, and never less than the minimum.
const MARCO_FINE := 0.15
const MARCO_FINE_MIN := 5
const EPS := 0.005

signal changed

## The land of the farm that is open (null in a menu).
static var current: Land

var _fence: Node3D
var _ground: Node3D
var _body: StaticBody3D
var _road: StaticBody3D
var _state: String = "-"
var _spots: Node3D
var neighbour: Neighbour


func _enter_tree() -> void:
	current = self
	add_to_group("land")


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	EventBus.pads_changed.connect(refresh)       # a parcel bought, a save loaded, the game reset
	refresh()
	neighbour = Neighbour.new()
	neighbour.name = "NeighbourMan"       # ("Neighbour" is his fields' ground)
	neighbour.land = self
	add_child(neighbour)


func _process(delta: float) -> void:
	if GameState.marco_wait > 0.0:
		GameState.marco_wait = maxf(0.0, GameState.marco_wait - delta)


# ------------------------------------------------------------------ what is owned
static func unlock_id(id: StringName) -> StringName:
	return StringName(PREFIX + String(id))


## True for the home plot, a parcel that is bought, and any parcel of a world
## that sells no land.
static func owns(id: StringName) -> bool:
	if id == HOME:
		return true
	var u := unlock_id(id)
	return not GameState.unlocks.has(u) or GameState.is_unlocked(u)


func rects_of(id: StringName) -> Array:
	return (parcels.get(id, {}) as Dictionary).get("rects", [])


func bounds_of(id: StringName) -> Rect2:
	var out := Rect2()
	for r: Rect2 in rects_of(id):
		out = r if not out.has_area() else out.merge(r)
	return out


func parcel_name(id: StringName) -> String:
	return String((parcels.get(id, {}) as Dictionary).get("name", String(id)))


## How many times the parcel's marco has been pushed in.
func pushes(id: StringName) -> int:
	return clampi(int(GameState.marcos.get(String(id), 0)), 0, MARCO_PUSHES)


## The marco of a parcel: [side, from, to, step] ([] when it has none).
func marco_of(id: StringName) -> Array:
	return (parcels.get(id, {}) as Dictionary).get("marco", [])


## The strip of a parcel that `n` pushes of its marco take.
func strip_rect(id: StringName, n: int) -> Rect2:
	var m := marco_of(id)
	if m.is_empty() or n <= 0:
		return Rect2()
	var b := bounds_of(id)
	var d := float(m[3]) * n
	var a := float(m[1])
	var l := float(m[2]) - a
	match String(m[0]):
		"w":
			return Rect2(b.position.x, a, d, l)
		"e":
			return Rect2(b.end.x - d, a, d, l)
		"n":
			return Rect2(a, b.position.y, l, d)
	return Rect2(a, b.end.y - d, l, d)


## The strip taken so far from a parcel that is still the neighbour's.
func strip(id: StringName) -> Rect2:
	return Rect2() if owns(id) else strip_rect(id, pushes(id))


## Everything the farm owns: its parcels and the strips taken from the others.
func owned_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id: StringName in parcels:
		if owns(id):
			for r: Rect2 in rects_of(id):
				out.append(r)
		elif strip(id).has_area():
			out.append(strip(id))
	return out


## What is still the neighbour's.
func neighbour_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id: StringName in parcels:
		if owns(id):
			continue
		for r: Rect2 in rects_of(id):
			out.append_array(minus(r, strip(id)))
	return out


## `r` without `cut` (up to four rectangles).
static func minus(r: Rect2, cut: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not cut.has_area() or not r.intersects(cut):
		out.append(r)
		return out
	var x0 := maxf(r.position.x, cut.position.x)
	var x1 := minf(r.end.x, cut.end.x)
	if cut.position.x > r.position.x + EPS:
		out.append(Rect2(r.position.x, r.position.y, cut.position.x - r.position.x, r.size.y))
	if cut.end.x < r.end.x - EPS:
		out.append(Rect2(cut.end.x, r.position.y, r.end.x - cut.end.x, r.size.y))
	if cut.position.y > r.position.y + EPS:
		out.append(Rect2(x0, r.position.y, x1 - x0, cut.position.y - r.position.y))
	if cut.end.y < r.end.y - EPS:
		out.append(Rect2(x0, cut.end.y, x1 - x0, r.end.y - cut.end.y))
	return out


## The parts of `r` that are not the neighbour's (the farm's own ground and
## everything outside the parcels). All of it when the farm has no land node.
static func clip(r: Rect2) -> Array[Rect2]:
	var pieces: Array[Rect2] = [r]
	if current == null:
		return pieces
	for n in current.neighbour_rects():
		var next: Array[Rect2] = []
		for p in pieces:
			next.append_array(minus(p, n))
		pieces = next
	return pieces


## False on the neighbour's land.
static func is_owned_at(x: float, z: float) -> bool:
	if current == null:
		return true
	for r in current.neighbour_rects():
		if r.has_point(Vector2(x, z)):
			return false
	return true


## The parcel a point lies on (&"" outside them all).
func parcel_at(x: float, z: float) -> StringName:
	for id: StringName in parcels:
		for r: Rect2 in rects_of(id):
			if r.has_point(Vector2(x, z)):
				return id
	return &""


## The box round the farm's own parcels.
func view_rect() -> Rect2:
	var out := Rect2()
	for id: StringName in parcels:
		if owns(id):
			var b := bounds_of(id)
			out = b if not out.has_area() else out.merge(b)
	return out


## What a parcel costs now: its price less every push of its marco.
static func price(u: UnlockData) -> int:
	var id := StringName(String(u.id).trim_prefix(PREFIX))
	var n := current.pushes(id) if current != null else clampi(int(GameState.marcos.get(String(id), 0)), 0, MARCO_PUSHES)
	return int(round(u.money_cost * (1.0 - MARCO_DISCOUNT * n)))


# ------------------------------------------------------------------ the boundary
## The fence between the farm and the neighbour, as straight runs:
## [along x?, the line's z (or x), from, to].
func runs() -> Array:
	var own := owned_rects()
	var nb := neighbour_rects()
	var xs: Array[float] = []
	var zs: Array[float] = []
	for r in own + nb + open_sides:
		_add(xs, r.position.x)
		_add(xs, r.end.x)
		_add(zs, r.position.y)
		_add(zs, r.end.y)
	xs.sort()
	zs.sort()
	var nx := xs.size() - 1
	var nz := zs.size() - 1
	# 0: outside the parcels, 1: the farm's, 2: the neighbour's
	var grid: Array = []
	for i in nx:
		var col := PackedInt32Array()
		col.resize(nz)
		for j in nz:
			var c := Vector2((xs[i] + xs[i + 1]) * 0.5, (zs[j] + zs[j + 1]) * 0.5)
			var v := 0
			for r in nb:
				if r.has_point(c):
					v = 2
					break
			if v == 0:
				for r in own:
					if r.has_point(c):
						v = 1
						break
			col[j] = v
		grid.append(col)
	var at := func(i: int, j: int) -> int:
		return 0 if i < 0 or j < 0 or i >= nx or j >= nz else int(grid[i][j])
	var edges: Array = []
	for i in nx + 1:
		for j in nz:
			if _fenced(at.call(i - 1, j), at.call(i, j), Vector2(xs[i], zs[j]), Vector2(xs[i], zs[j + 1])):
				edges.append([false, xs[i], zs[j], zs[j + 1]])
	for j in nz + 1:
		for i in nx:
			if _fenced(at.call(i, j - 1), at.call(i, j), Vector2(xs[i], zs[j]), Vector2(xs[i + 1], zs[j])):
				edges.append([true, zs[j], xs[i], xs[i + 1]])
	edges.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return bool(b[0])
		if absf(float(a[1]) - float(b[1])) > EPS:
			return float(a[1]) < float(b[1])
		return float(a[2]) < float(b[2]))
	var out: Array = []
	for e: Array in edges:
		if not out.is_empty():
			var last: Array = out[-1]
			if last[0] == e[0] and absf(float(last[1]) - float(e[1])) < EPS and absf(float(last[3]) - float(e[2])) < EPS:
				last[3] = e[3]
				continue
		out.append(e.duplicate())
	return out


func _add(list: Array[float], v: float) -> void:
	for have in list:
		if absf(have - v) < EPS:
			return
	list.append(v)


## A fence stands between the neighbour's ground and the farm's, and between
## the neighbour's ground and an open side (the road).
func _fenced(a: int, b: int, from: Vector2, to: Vector2) -> bool:
	if (a == 2) == (b == 2):
		return false
	if a == 1 or b == 1:
		return true
	for r in open_sides:
		if r.grow(EPS).has_point(from) and r.grow(EPS).has_point(to):
			return true
	return false


# ------------------------------------------------------------------ drawing
func _key() -> String:
	var out := ""
	for id: StringName in parcels:
		out += "1" if owns(id) else str(pushes(id) + 2)
	return out


## Draws the land again when what the farm owns has changed.
func refresh() -> void:
	var key := _key()
	if key == _state:
		return
	var first := _state == "-"
	_state = key
	_draw()
	changed.emit()
	get_tree().call_group("ground", "redraw")
	if not first:
		var main := get_tree().get_first_node_in_group("main")
		if main != null and main.has_method("rebake_navigation"):
			main.call("rebake_navigation")


func _draw() -> void:
	for n: Node in [_fence, _ground, _body, _road, _spots]:
		if n != null:
			remove_child(n)
			n.queue_free()
	_fence = Node3D.new()
	_fence.name = "Boundary"
	add_child(_fence)
	_body = StaticBody3D.new()
	_body.name = "BoundaryBody"
	add_child(_body)
	var stones := {}
	for run: Array in runs():
		var along: bool = run[0]
		var fixed := float(run[1])
		var from := float(run[2])
		var length := float(run[3]) - from
		var posts := maxi(2, int(round(length / 2.0)) + 1)
		# (the two end stakes are left out: a marco stands there)
		var wire := Fence.wired(ModelsV2.stake_fence(length, posts, PackedInt32Array([0, posts - 1])), "")
		wire.position = Vector3(from, 0, fixed) if along else Vector3(fixed, 0, from)
		wire.rotation_degrees.y = 0.0 if along else -90.0
		_fence.add_child(wire)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length + 0.24, 1.4, 0.24) if along else Vector3(0.24, 1.4, length + 0.24)
		shape.shape = box
		shape.position = Vector3(from + length * 0.5, 0.7, fixed) if along else Vector3(fixed, 0.7, from + length * 0.5)
		_body.add_child(shape)
		for end: float in [from, from + length]:
			var p := Vector2(end, fixed) if along else Vector2(fixed, end)
			stones[Vector2i(int(round(p.x * 20.0)), int(round(p.y * 20.0)))] = p
	var parts: Array = []
	var k := 0
	for key: Vector2i in stones:
		var p: Vector2 = stones[key]
		parts.append_array(ModelsV2.marco(Vector3(p.x, 0, p.y), k))
		k += 1
	if not parts.is_empty():
		_fence.add_child(MeshKit.instance(parts))
	_draw_ground()
	_draw_road_walls()
	_draw_spots()
	_sort_decor()


## The farm's own ornaments (the stand's flower pots, its barrel) wait for the
## ground they stand on; trees, bushes and hay bales are the neighbour's too.
const FARM_DECOR := ["flower_pot", "barrel", "sign"]

func _sort_decor() -> void:
	var decor := get_node_or_null("../Decor")
	if decor == null:
		return
	for c in decor.get_children():
		var n := c as Node3D
		if n != null and FARM_DECOR.has(String(n.get("model_id"))):
			n.visible = is_owned_at(n.position.x, n.position.z)


## The neighbour's fields: meadow, in strips mown at different times, and
## what he grows (a parcel's "plots": kale, maize, potatoes).
const SOIL := Color("7a5536")
const SOIL_D := Color("684529")
const KALE := [Color("5d8f6c"), Color("6c9d76"), Color("4f8061")]
const MAIZE := Color("86ab3f")
const MAIZE_D := Color("6f9636")
const COB := Color("e8c95a")
const POTATO := Color("5f9a48")

func _draw_ground() -> void:
	_ground = Node3D.new()
	_ground.name = "Neighbour"
	add_child(_ground)
	var flat: Array = []
	var solid: Array = []
	for r in neighbour_rects():
		flat.append(_slab(r, 0.012, MEADOW))
		var z := r.position.y + 3.0
		var i := 0
		while z < r.end.y:
			if i % 2 == 0:
				flat.append(_slab(Rect2(r.position.x, z, r.size.x, minf(3.0, r.end.y - z)), 0.02, MEADOW_2))
			z += 3.0
			i += 1
	for id: StringName in parcels:
		if owns(id):
			continue
		var taken := strip(id)
		for plot: Array in (parcels[id] as Dictionary).get("plots", []):
			for piece in minus(plot[0], taken):
				flat.append(_slab(piece, 0.028, SOIL))
				# (solid, so that the neighbour's way goes round his own crops)
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(piece.size.x, 0.6, piece.size.y)
				shape.shape = box
				shape.position = Vector3(piece.get_center().x, 0.3, piece.get_center().y)
				_body.add_child(shape)
			solid.append_array(plot_parts(plot[0], String(plot[1]), taken))
	if not flat.is_empty():
		var mi := MeshKit.instance(flat, "", "flat")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground.add_child(mi)
	if not solid.is_empty():
		_ground.add_child(MeshKit.instance(solid))


## The plants of one of the neighbour's plots (none on a strip taken from him).
static func plot_parts(r: Rect2, kind: String, taken: Rect2) -> Array:
	var K := MeshKit
	var out: Array = []
	var row := 0
	var z := r.position.y + 0.45
	while z < r.end.y - 0.2:
		var x := r.position.x + 0.45 + (0.2 if row % 2 == 1 else 0.0)
		if kind == "patacas":
			# A ridge of earth along the row.
			var ridge := Rect2(r.position.x + 0.15, z - 0.18, r.size.x - 0.3, 0.36)
			if not taken.intersects(ridge):
				out.append(K.box(Vector3(ridge.size.x, 0.12, 0.36), Vector3(ridge.get_center().x, 0.06, z), SOIL_D))
		var k := row * 7
		while x < r.end.x - 0.3:
			if not taken.has_point(Vector2(x, z)):
				var jit := Vector3(0.08 * sin(k * 2.7), 0, 0.08 * cos(k * 1.9))
				var at := Vector3(x, 0, z) + jit
				match kind:
					"berzas":
						# Kale on its tall stalk, as it stands by every Galician house.
						out.append(K.cyl(0.035, 0.045, 0.34, at + Vector3(0, 0.17, 0), Color("a7b98a"), Vector3.ZERO, 5))
						out.append(K.sph_low(0.24, at + Vector3(0, 0.42, 0), KALE[k % 3], Vector3(1.0, 0.62, 1.0), Vector3(0, k * 37.0, 0)))
					"millo":
						var h := 1.25 + 0.3 * fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
						out.append(K.box(Vector3(0.06, h, 0.06), at + Vector3(0, h * 0.5, 0), MAIZE_D))
						out.append(K.box(Vector3(0.5, 0.04, 0.12), at + Vector3(0, h * 0.55, 0), MAIZE, Vector3(0, k * 53.0, 24)))
						out.append(K.box(Vector3(0.44, 0.04, 0.11), at + Vector3(0, h * 0.82, 0), MAIZE, Vector3(0, k * 53.0 + 90.0, -22)))
						if k % 2 == 0:
							out.append(K.box(Vector3(0.09, 0.24, 0.09), at + Vector3(0.07, h * 0.6, 0.03), COB, Vector3(0, 0, -14)))
					_:
						out.append(K.sph_low(0.15, at + Vector3(0, 0.19, 0), POTATO, Vector3(1.0, 0.7, 1.0), Vector3(0, k * 41.0, 0)))
			k += 1
			x += 0.85 if kind != "patacas" else 0.6
		z += 0.85
		row += 1
	return out


func _slab(r: Rect2, top: float, col: Color) -> Dictionary:
	return MeshKit.box(Vector3(r.size.x, 0.02, r.size.y), Vector3(r.get_center().x, top - 0.01, r.get_center().y), col)


## The farmer walks the road in front of the farm's own land only (it leads
## past the neighbour's, and out of the camera's sight).
func road_limits() -> Vector2:
	var out := Vector2(-INF, INF)
	for side in open_sides:
		if side.size.x <= 0.0:
			continue
		var lo := INF
		var hi := -INF
		for r in owned_rects():
			if absf(r.end.y - side.position.y) < EPS and r.end.x > side.position.x and r.position.x < side.end.x:
				lo = minf(lo, r.position.x)
				hi = maxf(hi, r.end.x)
		if lo > side.position.x + EPS and lo < INF:
			out.x = lo - ROAD_REACH
		if hi < side.end.x - EPS and hi > -INF:
			out.y = hi + ROAD_REACH
	return out


func _draw_road_walls() -> void:
	_road = StaticBody3D.new()
	_road.name = "RoadWalls"
	_road.collision_layer = 8
	_road.collision_mask = 0
	add_child(_road)
	if open_sides.is_empty():
		return
	var lim := road_limits()
	var z := open_sides[0].position.y
	for x: float in [lim.x, lim.y]:
		if is_inf(x):
			continue
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 2.0, 12.0)
		shape.shape = box
		shape.position = Vector3(x + (-0.5 if x == lim.x else 0.5), 1.0, z + 5.0)
		_road.add_child(shape)


# ------------------------------------------------------------------ mover marcos
## True when a parcel's marco can be pushed: the field is the neighbour's,
## the farm owns the land on this side of the stone, and it is not as far in
## as it goes.
func marco_open(id: StringName) -> bool:
	var p: Dictionary = parcels.get(id, {})
	return not owns(id) and not marco_of(id).is_empty() and owns(StringName(p.get("from", &""))) and pushes(id) < MARCO_PUSHES


## Where a parcel's marco stands now, and the way it is pushed: [position, into].
func marco_place(id: StringName) -> Array:
	var m := marco_of(id)
	var b := bounds_of(id)
	var d := float(m[3]) * pushes(id)
	var at := float(m[4]) if m.size() > 4 else (float(m[1]) + float(m[2])) * 0.5
	match String(m[0]):
		"w":
			return [Vector3(b.position.x + d, 0, at), Vector3(1, 0, 0)]
		"e":
			return [Vector3(b.end.x - d, 0, at), Vector3(-1, 0, 0)]
		"n":
			return [Vector3(at, 0, b.position.y + d), Vector3(0, 0, 1)]
	return [Vector3(at, 0, b.end.y - d), Vector3(0, 0, -1)]


func _draw_spots() -> void:
	_spots = Node3D.new()
	_spots.name = "Marcos"
	add_child(_spots)
	for id: StringName in parcels:
		if not marco_open(id):
			continue
		var place := marco_place(id)
		var spot := MarcoSpot.new()
		spot.name = "Marco_" + String(id)
		spot.land = self
		spot.parcel = id
		spot.into = place[1]
		spot.position = place[0]
		_spots.add_child(spot)


func spot_of(id: StringName) -> MarcoSpot:
	return _spots.get_node_or_null("Marco_" + String(id)) as MarcoSpot if _spots != null else null


## The neighbour is looking at what happens at `at`.
func watched(at: Vector3) -> bool:
	return neighbour != null and neighbour.sees(at)


## Called by a marco for every frame of a push: true once the neighbour has
## looked at it long enough (he is sure of what he sees: the farmer is caught).
func noticed(at: Vector3, delta: float) -> bool:
	return neighbour != null and neighbour.notice(at, delta)


## The farmer has pushed a parcel's marco to the end (MarcoSpot: the
## neighbour did not catch the push while it lasted). False if it cannot move.
func push(id: StringName, at: Vector3) -> bool:
	if not marco_open(id) or GameState.marco_wait > 0.0:
		return false
	GameState.marcos[String(id)] = pushes(id) + 1
	GameState.marco_wait = MARCO_WAIT
	GameState.bump("marcos_moved")
	Fx.dust(at + Vector3(0, 0.2, 0))
	AudioManager.play("thud", 0.8, -2.0)
	AudioManager.haptic(30)
	var u: UnlockData = GameState.unlocks.get(unlock_id(id))
	if u != null:
		EventBus.banner.emit("Marco moved! %s costs %s now" % [parcel_name(id), GameState.format_money(GameState.remaining_cost(u))])
	_changed()
	return true


## Caught at it: a fine, and the neighbour is alert for a while. He runs to
## his marco, and puts it back a step if it was moved before (Neighbour).
func caught(id: StringName, at: Vector3 = Vector3.INF) -> void:
	var u: UnlockData = GameState.unlocks.get(unlock_id(id))
	var fine := maxi(MARCO_FINE_MIN, int(round((u.money_cost if u != null else 0) * MARCO_FINE)))
	fine = mini(fine, GameState.money)
	if fine > 0:
		GameState.add_money(-fine)
	GameState.marco_wait = CAUGHT_WAIT
	GameState.bump("marcos_caught")
	if neighbour != null:
		neighbour.catch_at(id, at if at != Vector3.INF else marco_place(id)[0])
	AudioManager.play("unhappy", 1.0, -2.0)
	AudioManager.haptic(60)
	EventBus.banner.emit("The neighbour saw you! A fine of %s" % GameState.format_money(fine))
	_changed()


## The neighbour found a marco moved and put it back a step (no fine).
func put_back(id: StringName) -> void:
	if owns(id) or pushes(id) <= 0:
		return
	GameState.marcos[String(id)] = pushes(id) - 1
	EventBus.banner.emit("The neighbour put a marco back: %s" % parcel_name(id))
	_changed()


func _changed() -> void:
	EventBus.pads_changed.emit()
	EventBus.money_changed.emit(GameState.money)
	SaveManager.save_game()
