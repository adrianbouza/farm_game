class_name FarmLevel
extends RefCounted
## Play-test 17: the farm's level: one number that always goes up. It counts
## what the farm has done (everything sold, every goal, pad, upgrade and
## restoration), so it needs nothing of its own in the save; only the last
## level celebrated is kept (the counter "farm_level"). A level pays nothing:
## it is a milestone with a name (the names are Galician), so it never moves
## the prices' pacing.

## Points for the things that are not sales (a sale is 1).
const GOAL := 15
const UNLOCK := 10
const UPGRADE := 6
const RESTORATION := 60
## Level n starts at STEP * (n - 1)^2 points: quick at first, then slower.
const STEP := 25
## The name from each level on.
const TITLES := [[1, "Aprendiz"], [3, "Xornaleiro"], [6, "Labrego"], [10, "Caseiro"], [15, "Feirante"], [21, "Mordomo"], [28, "Mestre labrego"], [36, "Señor do pazo"]]


static func points() -> int:
	var n := 0
	for key in GameState.sold_total:
		n += int(GameState.sold_total[key])
	n += GameState.goals_done.size() * GOAL
	for key in GameState.unlocked:
		if GameState.unlocked[key]:
			n += UNLOCK
	for key in GameState.upgrades:
		n += int(GameState.upgrades[key]) * UPGRADE
	for r in GameState.restoration_order:
		if GameState.restoration_done(r.id):
			n += RESTORATION
	return n


static func level_of(pts: int) -> int:
	return int(floor(sqrt(float(maxi(pts, 0)) / STEP))) + 1


static func level() -> int:
	return level_of(points())


## Points at which `lvl` starts.
static func start_of(lvl: int) -> int:
	return STEP * (lvl - 1) * (lvl - 1)


## [points into this level, points this level takes].
static func progress() -> Array:
	var pts := points()
	var lvl := level_of(pts)
	return [pts - start_of(lvl), start_of(lvl + 1) - start_of(lvl)]


static func title(lvl: int = -1) -> String:
	if lvl < 0:
		lvl = level()
	var out := ""
	for t: Array in TITLES:
		if lvl >= int(t[0]):
			out = t[1]
	return out


## The level to celebrate, once: 0 if the farm has not gone up since the last
## time. (A farm loaded from an older save starts at the level it has.)
static func take_level_up() -> int:
	var lvl := level()
	var seen := int(GameState.counters.get("farm_level", 0))
	if seen == 0:
		GameState.counters["farm_level"] = lvl
		return 0
	if lvl <= seen:
		return 0
	GameState.counters["farm_level"] = lvl
	return lvl
