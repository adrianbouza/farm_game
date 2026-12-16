class_name BuildLapse
extends Node3D
## Play-test 20: a building goes up as a time-lapse. Paid for, it was simply
## there (popping out of nothing, or stretching up from a flat copy of
## itself); only the Old Barn was built piece by piece. Now everything that is
## built or rebuilt goes up course by course from the ground: a few of its
## parts at a time, the lowest first, each dropping into place with a thud,
## while what stood there before (the ruin, the old look) goes the same way,
## from the ground up, as the new walls take its place. The ruin is the
## foundation: the first stones of the new building are laid among its own.
##
## The real building is hidden while its copy goes up, and shown the moment
## the last part is down. Only the looks wait: walls block, pads work and
## stats count from the moment it is paid.

## Seconds between two courses, and how many a building is cut into.
const STEP := 0.17
const MIN_STEPS := 6
const MAX_STEPS := 16
## Parts in a course, when the building is big enough to choose.
const PER_STEP := 9
## How far a course drops, and how long it takes.
const DROP := 1.0
const DROP_TIME := 0.28
const NODE_NAME := "BuildLapse"

## How many are going up now (the tests and the picture tools wait for 0).
static var running: int = 0
## False: nothing is played, the building simply stands (picture tools).
static var enabled: bool = true

var _new: Array = []      # per course: its parts
var _old: Array = []      # per course: the MeshInstance3D of what stood there (or null)
var _hide: Array = []
var _done: Callable
var _step: int = 0
var _t: float = 0.0
var _height: float = 2.5
var _finished: bool = false
var _quiet: bool = false


## Plays `new_parts` (MeshKit parts in `host`'s space) going up on `host`.
## `old_parts`: what stood there, taken away course by course (`old_offset`
## moves them: a building that grew has another middle). `hide`: the nodes of
## the real building, hidden until the end. `done` runs when the last course
## is down (at once when nothing is played). Returns the lapse, or null.
static func play(host: Node3D, new_parts: Array, old_parts: Array = [], hide: Array = [], done: Callable = Callable(),
		old_offset: Vector3 = Vector3.ZERO) -> BuildLapse:
	stop(host)
	if not enabled or host == null or not host.is_inside_tree() or not host.is_visible_in_tree() or new_parts.is_empty():
		if done.is_valid():
			done.call()
		return null
	var lapse := BuildLapse.new()
	lapse.name = NODE_NAME
	lapse._hide = hide
	lapse._done = done
	lapse._prepare(new_parts, old_parts, old_offset)
	host.add_child(lapse)
	return lapse


## Ends the lapse on `host` now, if one is playing (the building stands).
static func stop(host: Node3D) -> void:
	if host == null:
		return
	var old := host.get_node_or_null(NODE_NAME) as BuildLapse
	if old != null:
		old.finish(true)


## True while `host` is going up.
static func playing(host: Node3D) -> bool:
	return host != null and host.get_node_or_null(NODE_NAME) != null


## The lowest point of a part, near enough: courses go by it.
static func bottom(part: Dictionary) -> float:
	var p: Vector3 = part["p"]
	var half := 0.0
	match int(part["t"]):
		MeshKit.BOX, MeshKit.PRISM:
			half = (part["size"] as Vector3).y * 0.5
		MeshKit.CYLINDER, MeshKit.CAPSULE:
			half = float(part.get("h", 0.0)) * 0.5
		MeshKit.DOME:
			half = 0.0      # (a dome stands on its own middle)
		_:
			half = float(part.get("radius", 0.0)) * (part.get("s", Vector3.ONE) as Vector3).y
	# (a part laid on its side or leaning reaches lower than its own height says)
	var r: Vector3 = part.get("r", Vector3.ZERO)
	if absf(r.x) > 20.0 or absf(r.z) > 20.0:
		half *= 0.5
	return p.y - half


## How much room a part takes, near enough (cubic metres).
static func bulk(part: Dictionary) -> float:
	var s: Vector3 = part.get("s", Vector3.ONE)
	var k := absf(s.x * s.y * s.z)
	match int(part["t"]):
		MeshKit.BOX:
			var b: Vector3 = part["size"]
			return b.x * b.y * b.z * k
		MeshKit.PRISM:
			var b: Vector3 = part["size"]
			return b.x * b.y * b.z * 0.5 * k
		MeshKit.CYLINDER, MeshKit.CAPSULE:
			var r := float(part.get("radius", maxf(float(part.get("rt", 0.0)), float(part.get("rb", 0.0)))))
			return PI * r * r * float(part.get("h", 0.0)) * k
		_:
			var r := float(part.get("radius", 0.0))
			return 4.2 * r * r * r * k


## `parts` in `count` courses, the lowest first (every course has a part
## while there are enough).
static func courses(parts: Array, count: int) -> Array:
	var sorted: Array = parts.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ba := snappedf(bottom(a), 0.05)
		var bb := snappedf(bottom(b), 0.05)
		if not is_equal_approx(ba, bb):
			return ba < bb
		var pa: Vector3 = a["p"]
		var pb: Vector3 = b["p"]
		return pa.x + pa.z * 0.37 < pb.x + pb.z * 0.37)
	var out: Array = []
	var per := float(sorted.size()) / maxf(count, 1.0)
	var cursor := 0.0
	for i in count:
		var from := int(round(cursor))
		cursor += per
		var to := mini(int(round(cursor)), sorted.size()) if i < count - 1 else sorted.size()
		out.append(sorted.slice(from, to) if to > from else [])
	return out


## How many courses a building of `n` parts goes up in.
static func step_count(n: int) -> int:
	return clampi(int(ceil(n / float(PER_STEP))), mini(MIN_STEPS, maxi(n, 1)), MAX_STEPS)


func _prepare(new_parts: Array, old_parts: Array, old_offset: Vector3) -> void:
	var n := step_count(new_parts.size())
	_new = courses(new_parts, n)
	for part: Dictionary in new_parts:
		_height = maxf(_height, (part["p"] as Vector3).y)
	_height = minf(_height, 6.0)
	if old_parts.is_empty():
		return
	# What stood there goes in fewer courses than the new walls come in: it
	# is gone by the time they are two thirds up.
	var m := maxi(1, int(ceil(n * 0.66)))
	for batch: Array in courses(old_parts, m):
		if batch.is_empty():
			_old.append(null)
			continue
		var mi := MeshKit.instance(batch)
		mi.position = old_offset
		add_child(mi)
		_old.append(mi)


func _ready() -> void:
	running += 1
	for n: Variant in _hide:
		if is_instance_valid(n) and n is Node3D:
			(n as Node3D).visible = false
	_quiet = not is_visible_in_tree()
	Fx.dust(global_position + Vector3(0, 0.3, 0))
	_lay()


func _process(delta: float) -> void:
	if _finished:
		return
	_t += delta
	while _t >= STEP and not _finished:
		_t -= STEP
		if _step < _new.size():
			_lay()
		elif _t >= 0.0:
			# (one more beat, for the last course to land)
			finish()


## The next course drops into place; what stood in its way goes.
func _lay() -> void:
	if _step < _old.size() and _old[_step] != null:
		var gone: MeshInstance3D = _old[_step]
		_old[_step] = null
		var tw := gone.create_tween()
		tw.tween_property(gone, "scale", Vector3(1.0, 0.02, 1.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(gone.queue_free)
	var batch: Array = _new[_step]
	_step += 1
	if batch.is_empty():
		return
	var mi := MeshKit.instance(batch)
	mi.position.y = DROP
	add_child(mi)
	var drop := mi.create_tween()
	drop.tween_property(mi, "position:y", 0.0, DROP_TIME).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if not _quiet:
		AudioManager.play("thud", 0.75 + 0.35 * float(_step) / maxf(_new.size(), 1.0), -7.0)
		if _step % 4 == 0:
			Fx.dust(global_position + Vector3(0, 0.2, 0))


## The building stands: the copy goes, the real one shows.
func finish(early: bool = false) -> void:
	if _finished:
		return
	_finished = true
	running = maxi(0, running - 1)
	for n: Variant in _hide:
		if is_instance_valid(n) and n is Node3D:
			(n as Node3D).visible = true
	if not early and not _quiet and is_inside_tree():
		Fx.confetti(global_position + Vector3(0, _height * 0.8, 0))
		AudioManager.play("thud", 0.9, -4.0)
	var done := _done
	_done = Callable()
	# Out of the tree at once: a new lapse may take the name.
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()
	if done.is_valid():
		done.call()


func _exit_tree() -> void:
	# (its building was freed, or the farm closed, while it went up)
	if not _finished:
		_finished = true
		running = maxi(0, running - 1)
