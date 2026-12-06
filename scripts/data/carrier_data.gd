class_name CarrierData
extends Resource
## What a customer carries their shopping in (v4, Section 6): hands, a wicker
## basket, a shopping trolley, a wooden hand cart or a cargo bike. Bigger
## carriers arrive as the Farm Stand levels up.

@export var id: StringName
@export var display_name: String = ""
## 0 = hands ... 4 = cargo bike.
@export var tier: int = 0
@export var items_min: int = 1
@export var items_max: int = 2
## How many different products one order asks for.
@export var types_min: int = 1
@export var types_max: int = 1
## The visible prop the customer pushes or holds (null = bare hands).
@export var prop_scene: PackedScene
## Stand level (the Stand Level upgrade) from which this carrier shows up.
@export var unlock_stand_level: int = 0
## Share of customers once every carrier is unlocked (they add up to 100).
@export var mix_weight: float = 10.0
## Where the prop sits in front of the customer, and whether items pile in it.
@export var prop_offset: Vector3 = Vector3(0, 0, 0.75)
@export var load_offset: Vector3 = Vector3(0, 0.85, 0.5)
@export var pile: bool = false


## Share of customers per carrier at a stand level: the newest unlocked tier
## gets 30%, the rest is split by mix_weight; with everything unlocked the mix
## is simply the weights. Returns carrier -> weight.
static func mix(carriers: Array, stand_level: int) -> Dictionary:
	var open: Array = []
	var all_open := true
	for c: CarrierData in carriers:
		if stand_level >= c.unlock_stand_level:
			open.append(c)
		else:
			all_open = false
	open.sort_custom(func(a: CarrierData, b: CarrierData) -> bool: return a.tier < b.tier)
	var out := {}
	if open.is_empty():
		return out
	if all_open or open.size() == 1:
		for c: CarrierData in open:
			out[c] = c.mix_weight
		return out
	var newest: CarrierData = open[open.size() - 1]
	var rest := 0.0
	for c: CarrierData in open:
		if c != newest:
			rest += c.mix_weight
	for c: CarrierData in open:
		out[c] = 30.0 if c == newest else 70.0 * c.mix_weight / maxf(rest, 0.001)
	return out


static func pick(carriers: Array, stand_level: int) -> CarrierData:
	var weights := mix(carriers, stand_level)
	var total := 0.0
	for c in weights:
		total += float(weights[c])
	var roll := randf() * total
	for c in weights:
		roll -= float(weights[c])
		if roll <= 0.0:
			return c
	return weights.keys()[0] if not weights.is_empty() else null
