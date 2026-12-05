extends Node
## Builds vehicle orders from what the farm can make right now. Sizes follow
## the measured production rate of each product (GameState.production).


## Returns {item_id (String): count}; empty when nothing suitable can be made.
func generate(v: VehicleData) -> Dictionary:
	var pool: Array[StringName] = []
	for id in GameState.makeable_items():
		var d: ItemData = GameState.items[id]
		if not v.allowed_items.is_empty():
			if not v.allowed_items.has(id):
				continue
		elif not v.allowed_categories.is_empty() and not v.allowed_categories.has(d.category):
			continue
		pool.append(id)
	if pool.is_empty():
		return {}
	pool.shuffle()
	var n := mini(randi_range(v.slots_min, v.slots_max), pool.size())
	var out := {}
	for i in n:
		var id := pool[i]
		# A player who focuses on the order should fill it in about 60% of the time limit.
		var want := GameState.production_rate(id) * v.time_limit_s * Config.ORDER_TARGET_FILL
		var lo := float(v.items_min)
		var hi := float(v.items_max)
		if not v.per_slot:
			lo = ceil(lo / n)
			hi = floor(hi / n)
		out[String(id)] = int(clampf(round(want), lo, maxf(lo, hi)))
	return out


## Shelf value of a set of items: {item_id: count}.
func value_of(items: Dictionary) -> int:
	var total := 0
	for key in items:
		total += GameState.price_of(StringName(key)) * int(items[key])
	return total
