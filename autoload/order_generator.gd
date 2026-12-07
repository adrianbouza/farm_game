extends Node
## Builds vehicle orders from what the farm can make right now. Sizes follow
## the measured production rate of each product (GameState.production).


const ORDER_MATERIALS: Array[StringName] = [&"log", &"plank", &"stone", &"brick"]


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
	# v5: logs, planks, stone and bricks can be ordered too (there is no lumber
	# truck any more), but only one line of an order, and never the first:
	# building materials are worth more on a restoration site.
	var goods: Array[StringName] = []
	var materials: Array[StringName] = []
	for id in pool:
		if (GameState.items[id] as ItemData).category == &"material" and v.allowed_items.is_empty():
			if ORDER_MATERIALS.has(id):
				materials.append(id)
		else:
			goods.append(id)
	if goods.is_empty():
		return {}
	pool = goods
	if not materials.is_empty() and goods.size() >= 1 and v.slots_max > 1:
		pool.insert(1, materials[0])
	var n := mini(randi_range(v.slots_min, v.slots_max), pool.size())
	var out := {}
	for i in n:
		var id := pool[i]
		# A player who focuses on the order should fill it in about 60% of the time limit.
		var want := GameState.production_rate(id) * v.time_limit_s * Config.ORDER_TARGET_FILL
		# v5 (4.3): the Busy level makes orders smaller or bigger.
		var size := Adaptive.lever("order_size")
		want *= size
		var lo := float(v.items_min) * size
		var hi := float(v.items_max) * size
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
