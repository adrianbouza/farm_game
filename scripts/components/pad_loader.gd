class_name PadLoader
extends RefCounted
## Play-test 11: one item at a time on a pad (a bin dumping, a seed counter
## selling). Standing on the pad, a bar runs round the pad's border; when it
## is full one item goes, and the bar starts again for the next one. Every
## item after the first loads faster while the farmer stands still (down to
## MIN); moving on the pad pauses the bar and loses the speed, and stepping
## off and on again starts from the first, slow load.

const FIRST := 0.55        # seconds for the first item
const FACTOR := 0.72       # each next item takes this share of the one before
const MIN := 0.08

var streak: int = 0
var elapsed: float = 0.0


## The time the item now loading takes.
func load_time() -> float:
	return maxf(MIN, FIRST * pow(FACTOR, streak))


## 0..1 of the item now loading.
func progress() -> float:
	return clampf(elapsed / load_time(), 0.0, 1.0)


func reset() -> void:
	streak = 0
	elapsed = 0.0


## Advances the bar. `still`: the farmer stands still (moving pauses it and
## loses the speed). Returns how many items finished loading this frame.
func step(delta: float, still: bool) -> int:
	if not still:
		streak = 0
		return 0
	elapsed += delta
	var done := 0
	while elapsed >= load_time() and done < 16:
		elapsed -= load_time()
		streak += 1
		done += 1
	return done


## True if `player` counts as standing still on a pad.
static func is_still(player: CharacterBody3D) -> bool:
	return player.velocity.length() < GameState.get_stat("player_speed") * 0.35
