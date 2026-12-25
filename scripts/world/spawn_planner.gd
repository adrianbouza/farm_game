class_name SpawnPlanner
extends RefCounted
## Works out where customers and vehicles may appear and leave (v4, 8.3):
## at least Config.SPAWN_MARGIN metres beyond anything a camera can show when
## it is clamped at that edge of the farm, at the widest zoom, on the widest
## and the tallest screens the game supports. Pure geometry, so the same code
## is used by the game and by the automated check.

## Screens checked: tallest phone .. widest monitor (width / height).
const ASPECTS := [0.44, 0.5, 0.5625, 0.75, 1.0, 1.3333, 1.7778, 2.4]


## Orthographic height (metres) the camera uses on a screen of `aspect` once
## `zoom_steps` zones are open (the same rule as CameraRig).
static func camera_size(aspect: float, zoom_steps: int) -> float:
	var size := Config.CAMERA_BASE_SIZE + Config.CAMERA_ZOOM_PER_ZONE * mini(zoom_steps, Config.CAMERA_MAX_ZOOM_STEPS)
	if size * aspect < Config.CAMERA_MIN_WIDTH:
		size = Config.CAMERA_MIN_WIDTH / aspect
	return size


## The widest the camera ever gets on that screen (every zone open, plus the
## pull-back of a level-up moment).
## Play-test 24: and the "Camera distance" setting, when the player has the
## camera further away than usual (characters still appear out of sight).
static func max_camera_size(aspect: float) -> float:
	return camera_size(aspect, Config.CAMERA_MAX_ZOOM_STEPS) * (1.0 + Config.CAMERA_PULLBACK) * maxf(1.0, ProfileManager.camera_distance())


## Ground directions of the screen's right and up axes.
static func screen_axes() -> Array:
	var basis := Basis(Vector3.UP, deg_to_rad(Config.CAMERA_YAW_DEG))
	var right := basis.x
	var up := -basis.z
	return [Vector3(right.x, 0, right.z).normalized(), Vector3(up.x, 0, up.z).normalized()]


## Half the visible ground: [along screen right, towards the top, towards the bottom].
## In portrait the farmer sits below the middle, so more ground shows above.
static func half_extents(size: float, aspect: float) -> Array:
	var half_w := size * aspect * 0.5
	var ground_h := size / sin(deg_to_rad(Config.CAMERA_PITCH_DEG))
	var shift := (Config.CAMERA_PORTRAIT_ANCHOR - 0.5) * ground_h if aspect < 1.0 else 0.0
	return [half_w, ground_h * 0.5 + shift, ground_h * 0.5 - shift]


## How far the view reaches from the camera's focus point along `dir`.
static func view_extent(dir: Vector3, size: float, aspect: float) -> float:
	var axes := screen_axes()
	var h := half_extents(size, aspect)
	var along_up := (axes[1] as Vector3).dot(dir)
	return absf((axes[0] as Vector3).dot(dir)) * float(h[0]) + (along_up * float(h[1]) if along_up > 0.0 else -along_up * float(h[2]))


## The largest view_extent over every supported screen at the widest zoom.
static func worst_extent(dir: Vector3) -> float:
	var best := 0.0
	for a: float in ASPECTS:
		best = maxf(best, view_extent(dir, max_camera_size(a), a))
	return best


## Metres between `point` and the nearest ground the camera shows when it
## looks at `focus` (negative = the point is on screen).
static func distance_outside(point: Vector3, focus: Vector3, size: float, aspect: float) -> float:
	var axes := screen_axes()
	var h := half_extents(size, aspect)
	var rel := point - focus
	var x := (axes[0] as Vector3).dot(rel)
	var y := (axes[1] as Vector3).dot(rel)
	var dx := absf(x) - float(h[0])
	var dy := (y - float(h[1])) if y > 0.0 else (-y - float(h[2]))
	if dx <= 0.0 and dy <= 0.0:
		return maxf(dx, dy)
	return Vector2(maxf(dx, 0.0), maxf(dy, 0.0)).length()


## Smallest distance_outside over the four corners of the camera's bounds and
## every supported screen.
static func worst_distance_outside(point: Vector3, bounds: Rect2) -> float:
	var worst := INF
	for corner: Vector2 in [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]:
		# The nearest focus point to `point` inside the bounds is the worst case.
		var focus := Vector3(clampf(point.x, bounds.position.x, bounds.end.x), 0, clampf(point.z, bounds.position.y, bounds.end.y))
		for f: Vector3 in [Vector3(corner.x, 0, corner.y), focus]:
			for a: float in ASPECTS:
				worst = minf(worst, distance_outside(point, f, max_camera_size(a), a))
	return worst


## Points on a road along X (at `road_z`, from `road_from` to `road_to`) where
## characters may appear: [west, east]. A side with no hidden point on the
## road is left out (the caller then uses the other end).
static func road_points(bounds: Rect2, road_z: float, road_from: float, road_to: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var edge := bounds.position.x if side < 0.0 else bounds.end.x
		var x := edge + side * (worst_extent(Vector3(side, 0, 0)) + Config.SPAWN_MARGIN)
		var p := Vector3(x, 0, road_z)
		# Walk further out until every corner of the bounds agrees.
		var guard := 0
		while worst_distance_outside(p, bounds) < Config.SPAWN_MARGIN and guard < 200:
			guard += 1
			p.x += side * 1.0
		if p.x >= road_from + 2.0 and p.x <= road_to - 2.0:
			out.append(p)
	return out
