class_name AppearanceData
extends Resource
## The look of a player or customer: one option per slot of the modular rig.
## Colours are indices into the palettes below. A CharacterRig applies it.

const BODIES := ["round", "slim", "sturdy"]
const SKIN_TONES := ["ffe2cc", "f8d0ae", "eebf94", "dba878", "c48a5a", "a66f43", "80502f", "5e3a22"]
const FACE_COUNT := 6
const HAIRS := ["short", "curly", "ponytail", "bun", "long", "buzz", "bald"]
const HAIR_COLORS := ["2b2118", "5a3a22", "8a5a2b", "c98a3a", "e8c66a", "b5462a", "8c8c8c", "f1ede4"]
const HATS := ["none", "straw", "cap", "bandana", "beanie", "sun_hat"]
const TOPS := ["tshirt", "flannel", "overalls", "hoodie", "apron_dress"]
const BOTTOMS := ["jeans", "shorts", "skirt", "work_trousers"]
const BOOTS := ["rubber", "work", "sneakers"]
const EXTRAS := ["none", "scarf", "glasses", "freckles"]
## Clothing palette (tops, bottoms, hats): 12 colours.
const CLOTH_COLORS := ["e5533d", "f28c28", "f2c94c", "6baf3c", "2f9e8f", "4a90d9", "3b5aa8", "8a63c9", "e86a9a", "f4ecd8", "8a6f55", "4a4f5a"]
const BOOT_COLORS := ["6b4a2e", "3a3a3f", "d9a62e", "c0392b", "2f6f9e", "f1ede4"]

const NAMES := {
	"round": "Round", "slim": "Slim", "sturdy": "Sturdy",
	"short": "Short", "curly": "Curly", "ponytail": "Ponytail", "bun": "Bun", "long": "Long", "buzz": "Buzz", "bald": "Bald",
	"none": "None", "straw": "Straw hat", "cap": "Cap", "bandana": "Bandana", "beanie": "Beanie", "sun_hat": "Sun hat",
	"tshirt": "T-shirt", "flannel": "Flannel shirt", "overalls": "Overalls", "hoodie": "Hoodie", "apron_dress": "Apron dress",
	"jeans": "Jeans", "shorts": "Shorts", "skirt": "Skirt", "work_trousers": "Work trousers",
	"rubber": "Rubber boots", "work": "Work boots", "sneakers": "Sneakers",
	"scarf": "Neck scarf", "glasses": "Glasses", "freckles": "Freckles",
}

## Ready-made farmers (the first one is the default look).
const PRESETS := [
	{"name": "Maruxa", "body": "round", "skin": 1, "face": 0, "hair": "short", "hair_color": 2, "hat": "straw", "hat_color": 2, "top": "overalls", "top_color": 5, "bottom": "jeans", "bottom_color": 6, "boots": "work", "boots_color": 0, "extra": "none"},
	{"name": "Uxía", "body": "slim", "skin": 5, "face": 1, "hair": "bun", "hair_color": 0, "hat": "none", "hat_color": 0, "top": "apron_dress", "top_color": 8, "bottom": "skirt", "bottom_color": 7, "boots": "rubber", "boots_color": 2, "extra": "none"},
	{"name": "Xoán", "body": "sturdy", "skin": 2, "face": 2, "hair": "buzz", "hair_color": 1, "hat": "cap", "hat_color": 0, "top": "flannel", "top_color": 0, "bottom": "work_trousers", "bottom_color": 10, "boots": "work", "boots_color": 1, "extra": "none"},
	{"name": "Sabela", "body": "round", "skin": 3, "face": 3, "hair": "curly", "hair_color": 5, "hat": "bandana", "hat_color": 3, "top": "tshirt", "top_color": 2, "bottom": "shorts", "bottom_color": 4, "boots": "sneakers", "boots_color": 5, "extra": "freckles"},
	{"name": "Brais", "body": "slim", "skin": 7, "face": 4, "hair": "short", "hair_color": 0, "hat": "beanie", "hat_color": 1, "top": "hoodie", "top_color": 4, "bottom": "jeans", "bottom_color": 11, "boots": "sneakers", "boots_color": 3, "extra": "glasses"},
	{"name": "Antía", "body": "sturdy", "skin": 0, "face": 5, "hair": "long", "hair_color": 4, "hat": "sun_hat", "hat_color": 9, "top": "tshirt", "top_color": 3, "bottom": "skirt", "bottom_color": 0, "boots": "rubber", "boots_color": 4, "extra": "scarf"},
]

@export var body: String = "round"
@export var skin: int = 1
@export var face: int = 0
@export var hair: String = "short"
@export var hair_color: int = 2
@export var hat: String = "none"
@export var hat_color: int = 2
@export var top: String = "tshirt"
@export var top_color: int = 5
@export var bottom: String = "jeans"
@export var bottom_color: int = 6
@export var boots: String = "work"
@export var boots_color: int = 0
@export var extra: String = "none"

const _KEYS := ["body", "skin", "face", "hair", "hair_color", "hat", "hat_color", "top", "top_color", "bottom", "bottom_color", "boots", "boots_color", "extra"]


## v5 (8.5): hats that are rewards. hat id -> cosmetic id (Achievements.has_cosmetic).
const REWARD_HATS := {"flower_straw": "flower_straw", "conductor": "conductor", "golden_straw": "golden_straw"}


static func earned_hats() -> Array:
	var out: Array = []
	for hat: String in REWARD_HATS:
		if GameState.flags.has("cosmetic_" + String(REWARD_HATS[hat])):
			out.append(hat)
	return out


## Every value a slot may hold in a save (reward hats included, earned or not).
static func all_options(slot: String) -> Array:
	if slot == "hat":
		return HATS + REWARD_HATS.keys()
	return options(slot)


## Options of a slot ("body" -> BODIES ...). Empty for colour/index slots.
static func options(slot: String) -> Array:
	match slot:
		"body": return BODIES
		"hair": return HAIRS
		"hat": return HATS + earned_hats()
		"top": return TOPS
		"bottom": return BOTTOMS
		"boots": return BOOTS
		"extra": return EXTRAS
	return []


## Number of choices of an index slot ("skin", "face", "top_color" ...).
static func count(slot: String) -> int:
	match slot:
		"skin": return SKIN_TONES.size()
		"face": return FACE_COUNT
		"hair_color": return HAIR_COLORS.size()
		"hat_color", "top_color", "bottom_color": return CLOTH_COLORS.size()
		"boots_color": return BOOT_COLORS.size()
	return options(slot).size()


## Play-test 14: the farmer's name on their card: a ready-made farmer's name
## when the look is one of them, else "Farmer".
static func farmer_name(d: Dictionary) -> String:
	if String(d.get("name", "")) != "":
		return String(d["name"])
	var look := from_dict(d)
	for i in PRESETS.size():
		if preset(i).equals(look):
			return String(PRESETS[i]["name"])
	return "Farmer"


static func option_name(id: String) -> String:
	return NAMES.get(id, id.capitalize())


func to_dict() -> Dictionary:
	var d := {}
	for k: String in _KEYS:
		d[k] = get(k)
	return d


## Builds a valid look from saved data; anything missing or unknown falls back
## to the default preset.
static func from_dict(d: Dictionary) -> AppearanceData:
	var a := AppearanceData.new()
	var base: Dictionary = PRESETS[0]
	for k: String in _KEYS:
		var v: Variant = d.get(k, base[k])
		var opts := all_options(k)
		if not opts.is_empty():
			a.set(k, String(v) if typeof(v) == TYPE_STRING and opts.has(String(v)) else base[k])
		else:
			var n := int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else int(base[k])
			a.set(k, clampi(n, 0, count(k) - 1))
	return a


static func preset(index: int) -> AppearanceData:
	return from_dict(PRESETS[posmod(index, PRESETS.size())])


func copy() -> AppearanceData:
	return from_dict(to_dict())


func equals(other: AppearanceData) -> bool:
	return other != null and to_dict() == other.to_dict()


## A random look. Customers and helpers pass their own generator so the result
## can be repeated from a seed.
static func random(rng: RandomNumberGenerator = null) -> AppearanceData:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var a := AppearanceData.new()
	for k: String in _KEYS:
		var opts := (HATS if k == "hat" else options(k))
		if not opts.is_empty():
			a.set(k, opts[rng.randi() % opts.size()])
		else:
			a.set(k, rng.randi() % count(k))
	# Hats and extras are the exception, not the rule.
	if rng.randf() < 0.45:
		a.hat = "none"
	if rng.randf() < 0.5:
		a.extra = "none"
	return a


func skin_color() -> Color:
	return Color(SKIN_TONES[clampi(skin, 0, SKIN_TONES.size() - 1)])


func hair_tint() -> Color:
	return Color(HAIR_COLORS[clampi(hair_color, 0, HAIR_COLORS.size() - 1)])


static func cloth(index: int) -> Color:
	return Color(CLOTH_COLORS[clampi(index, 0, CLOTH_COLORS.size() - 1)])


static func boot(index: int) -> Color:
	return Color(BOOT_COLORS[clampi(index, 0, BOOT_COLORS.size() - 1)])
