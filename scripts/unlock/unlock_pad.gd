class_name UnlockPad
extends Node3D
## Glowing pad on the ground. Standing on it drains money (and/or pulls the
## listed materials from the stack). Partial payment is kept. When fully paid
## it calls GameState.unlock(id), which reveals the target node.

@export var unlock_id: StringName
@export var footprint: Vector2 = Vector2(3, 3)
## Play-test 22: the tile's side as a share of the common tile's (a seed's pad
## lies on its counter's mat in the Seed Hut, which is a little smaller).
@export var tile_scale: float = 1.0
## Build-site look (soil mound) for unlocks that cost materials.
@export var site_style: bool = false

const ROPE := Color("e6c98f")
## Where the info badges float, behind the spot the player stands on.
## Play-test 3: no signpost any more, only small badges (see Badge).
const SIGNPOST := Vector3(0.0, 0.0, -1.05)

var data: UnlockData

var _root: Node3D
var _area: Area3D
var _price: Badge
var _tag: Node3D
var _title: Label3D
var _badges: Dictionary = {}     # item_id -> Badge
var _heart_badge: Badge
var _heart_timer: float = 0.0
var _shown: bool = false
var _done: bool = false
var _stand_time: float = 0.0
var _pay_accum: float = 0.0
var _bill_timer: float = 0.0
var _mat_timer: float = 0.0
var _tween: Tween
var _tap: Tappable
var ring: ProgressRing
## Play-test 10: the progress bar along the border (lit while the farmer is on the pad).
var border: PadBorder
## Play-test 15: the pad's look (a tile with an icon and the price on it).
var tile: PadTile
var _icon_tex: Texture2D
var _glow_t: float = 0.0
var _mat_streak: int = 0
## Shown, but waiting for an upgrade level (GameState.waiting_for): it takes nothing yet.
var _locked: bool = false


func _ready() -> void:
	add_to_group("unlock_pads")
	data = GameState.unlocks.get(unlock_id)
	if data == null or GameState.is_unlocked(unlock_id):
		queue_free()
		return
	_build()
	EventBus.pads_changed.connect(_refresh_visibility)
	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_labels())
	_root.visible = false
	_root.scale = Vector3.ONE * 0.01
	_refresh_visibility()


func _build() -> void:
	_root = Node3D.new()
	add_child(_root)
	# Play-test 15: a tile with a big icon of what it unlocks and its price
	# printed on it (PadTile). Build sites (anything that costs materials)
	# are sand on orange.
	var orange := site_style or not data.material_costs.is_empty()
	tile = PadTile.make(footprint, "site" if orange else "buy")
	tile.scale = Vector3(tile_scale, 1.0, tile_scale)
	_root.add_child(tile)
	border = PadBorder.make(PadTile.STANDARD)
	border.name = "Border"
	border.scale = Vector3(tile_scale, 1.0, tile_scale)
	_root.add_child(border)
	tile.border = border
	# The ring's logic stays (how near the wallet is to the price); the tile
	# shows it, glowing when it can be paid.
	ring = ProgressRing.new()
	ring.radius = 0.95
	ring.draw = false
	ring.progress = -1.0
	_root.add_child(ring)
	_icon_tex = tile_icon_for(data)

	# Name and small badges (price, hearts, materials) stacked over the pad.
	# Everything shares one anchor and is laid out with screen-space pixel
	# offsets so it stacks cleanly at any angle.
	_tag = Node3D.new()
	_tag.position = SIGNPOST + Vector3(0, 1.3, 0)
	_root.add_child(_tag)
	var rows := 0.0     # height used so far, in label pixels
	if data.money_cost > 0:
		# (play-test 15: the price is printed on the tile; this badge keeps
		# the text for the cards and the tests, but is not shown)
		_price = Badge.new()
		_price.name = "Price"
		_price.set_icon(UiKit.item_icon(&"cash"))
		_price.visible = false
		_tag.add_child(_price)
	if data.heart_cost > 0:
		_heart_badge = Badge.new()
		_heart_badge.set_icon(UiKit.item_icon(&"heart"))
		_heart_badge.set_pixel_offset(Vector2(0, rows))
		_tag.add_child(_heart_badge)
		rows += 58.0
	# One badge per required material.
	var ids: Array = data.material_costs.keys()
	for i in ids.size():
		var badge := Badge.new()
		badge.set_icon(UiKit.item_icon(StringName(ids[i])))
		badge.set_pixel_offset(Vector2(0, rows))
		_tag.add_child(badge)
		_badges[StringName(ids[i])] = badge
		rows += 58.0
	_title = UiKit.label3d(data.display_name, 34)
	_title.name = "Title"
	# Just above the top badge (badges sit Badge.LIFT lower than their anchor).
	_title.offset = Vector2(0, rows - 58.0 + 25.0 + Badge.LIFT / 0.006 + 23.0)
	_tag.add_child(_title)
	# Play-test 15: the name and the other badges float just past the tile's
	# far edge (the price is printed on the tile).
	var up := tile.screen_up()
	var reach := PadTile.SIDE * 0.5 * (absf(up.x) + absf(up.z))
	_tag.position = up * (reach * 0.55) + Vector3(0, 0.9, 0)
	if rows == 0.0:
		_title.offset = Vector2(0, Badge.LIFT / 0.006 - 10.0)

	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.0
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	_area.add_child(shape)
	add_child(_area)
	_tap = Tappable.attach(self, Vector3(maxf(footprint.x, 1.6), 1.2, maxf(footprint.y, 1.6)), _info)
	_refresh_labels()


## Rope laid around a rectangle on the ground, with small wooden pegs at the
## corners (shared by pads, restoration sites and order slots).
static func rope_outline(size: Vector2, color: Color = ROPE) -> MeshInstance3D:
	var K := MeshKit
	var parts: Array = []
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var dark := color.darkened(0.22)
	for edge: Array in [[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)],
			[Vector3(hx, 0, hz), Vector3(-hx, 0, hz)], [Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]]:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var length := a.distance_to(b)
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var twists := maxi(2, int(round(length / 0.34)))
		for i in twists:
			var mid := a.lerp(b, (i + 0.5) / twists) + Vector3(0, 0.07, 0)
			var seg := length / twists + 0.01
			parts.append(K.box(Vector3(seg, 0.07, 0.08) if along_x else Vector3(0.08, 0.07, seg), mid, color if i % 2 == 0 else dark))
	for corner: Vector3 in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]:
		parts.append(K.cyl(0.06, 0.08, 0.3, corner + Vector3(0, 0.15, 0), Config.COL_WOOD_DARK, Vector3.ZERO, 8))
		parts.append(K.cyl(0.09, 0.09, 0.05, corner + Vector3(0, 0.3, 0), Config.COL_WOOD, Vector3.ZERO, 8))
	var outline := K.instance(parts, "rope_%s_%s" % [size, color.to_html(false)])
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return outline


## Play-test 5: the build-site look. The materials the pad asks for wait,
## neatly stacked, in the corners on the left and the right of the screen
## (turned to the corner and outside the progress ring; the badges float over
## the top corner and "unlock" lies in the bottom one), and a small orange
## survey flag stands on the top peg. It replaces a soil heap that spilled over the rope and
## covered the mat.
static func site_props(size: Vector2, materials: Array = []) -> MeshInstance3D:
	var kinds: Array = []
	for m in materials:
		if String(m) in ["plank", "stone", "brick", "log"] and not kinds.has(String(m)):
			kinds.append(String(m))
	for fallback: String in ["plank", "stone"]:
		if kinds.size() < 2 and not kinds.has(fallback):
			kinds.append(fallback)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var parts: Array = []
	# The camera looks north-west: (-x, +z) is the left corner on screen and
	# (+x, -z) the right one. 0.36 m in from the rope, long side across the corner.
	var corners := [[Vector3(-hx + 0.36, 0, hz - 0.36), -45.0], [Vector3(hx - 0.36, 0, -hz + 0.36), -45.0]]
	for k in 2:
		parts.append_array(_prop(kinds[k], corners[k][0], corners[k][1]))
	# The survey flag on the top peg (the peg's top is 0.3 m up).
	var peg := Vector3(-hx, 0, -hz)
	parts.append(MeshKit.cyl(0.022, 0.026, 0.62, peg + Vector3(0, 0.6, 0), Models.WOOD_D, Vector3.ZERO, 6))
	parts.append(MeshKit.box(Vector3(0.26, 0.15, 0.02), peg + Vector3(0.14, 0.82, 0), Config.COL_SITE))
	parts.append(MeshKit.box(Vector3(0.06, 0.15, 0.022), peg + Vector3(0.27, 0.82, 0), Config.COL_SITE.darkened(0.15)))
	var mi := MeshKit.instance(parts, "site_props_%s_%s" % [size, "_".join(kinds)])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## One neat stack of `kind`, centred on `at`, its long side across the corner.
static func _prop(kind: String, at: Vector3, yaw: float) -> Array:
	var K := MeshKit
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var out: Array = []
	var put := func(size: Vector3, local: Vector3, col: Color, turn: float = 0.0) -> void:
		out.append(K.box(size, at + basis * local, col, Vector3(0, yaw + turn, 0)))
	match kind:
		"plank":
			# Two runners, then three layers of two boards, the top one askew.
			for z: float in [-0.12, 0.12]:
				put.call(Vector3(0.56, 0.06, 0.07), Vector3(0, 0.03, z), Models.WOOD_D)
			for layer in 4:
				for z: float in [-0.085, 0.085]:
					var col: Color = Models.WOOD_L if (layer + int(z > 0.0)) % 2 == 0 else Models.WOOD
					put.call(Vector3(0.64, 0.055, 0.15), Vector3(0, 0.088 + layer * 0.06, z), col, 7.0 if layer == 3 else 0.0)
		"stone":
			# Three dressed granite blocks, one on top, turned a little.
			# A low heap of dressed granite blocks: four on the ground, two on top.
			var tones: Array = [ModelsV2.GRANITE[3], ModelsV2.HORREO_GRANITE_D, ModelsV2.GRANITE[1], ModelsV2.GRANITE[3]]
			var k := 0
			for x: float in [-0.13, 0.13]:
				for z: float in [-0.12, 0.12]:
					put.call(Vector3(0.24, 0.15, 0.22), Vector3(x, 0.075, z), tones[k], (k % 2) * 8.0 - 4.0)
					k += 1
			put.call(Vector3(0.24, 0.14, 0.2), Vector3(-0.06, 0.22, -0.05), ModelsV2.GRANITE[0], 10.0)
			put.call(Vector3(0.2, 0.13, 0.18), Vector3(0.1, 0.215, 0.1), ModelsV2.GRANITE[1], -14.0)
		"brick":
			# A small pallet of bricks, three courses.
			put.call(Vector3(0.56, 0.06, 0.34), Vector3(0, 0.03, 0), Models.WOOD_D)
			for course in 3:
				for x: float in [-0.135, 0.135]:
					for z: float in [-0.08, 0.08]:
						put.call(Vector3(0.25, 0.08, 0.14), Vector3(x, 0.105 + course * 0.085, z), Models.BRICK if (course + int(x > 0.0)) % 2 == 0 else Models.BRICK.darkened(0.1))
		"log":
			# Three logs in a little pyramid.
			for i in 2:
				out.append(K.cyl(0.08, 0.08, 0.5, at + basis * Vector3(0, 0.08, -0.09 + i * 0.18), Models.WOOD_D, Vector3(0, yaw, 90), 8))
			out.append(K.cyl(0.08, 0.08, 0.5, at + basis * Vector3(0, 0.23, 0), Models.WOOD, Vector3(0, yaw, 90), 8))
	return out


## 0..1: how much of the money price the player could pay right now.
func affordability() -> float:
	if data == null or data.money_cost <= 0:
		return 1.0
	# (play-test 23: against the price asked now: a parcel is cheaper by its marcos)
	var price := maxi(1, GameState.money_price(data))
	return clampf(float(price - GameState.remaining_cost(data) + GameState.money) / price, 0.0, 1.0)


func _refresh_labels() -> void:
	if data == null or _done:
		return
	if ring != null:
		ring.set_progress(affordability() if Config.engagement.progress_rings and data.money_cost > 0 else -1.0)
	if _price != null:
		var remaining := GameState.remaining_cost(data)
		var wait := GameState.waiting_for(data)
		if wait != "":
			# Locked: say what it waits for instead of the price.
			_price.set_text(wait)
			_price.set_ink(Color("b0554f"))
		else:
			_price.set_text(GameState.format_money(remaining))
			_price.set_ink(UiKit.TEXT_DARK if GameState.money > 0 or remaining == 0 else Color("b0554f"))
	if _heart_badge != null:
		_heart_badge.set_text("%d/%d" % [data.heart_cost - GameState.remaining_hearts(data), data.heart_cost])
	for id in _badges:
		var need := int(data.material_costs[String(id)])
		var have := GameState.material_delivered(data, id)
		(_badges[id] as Badge).set_text("%d/%d" % [mini(have, need), need])
	_refresh_tile()


## Play-test 15: the tile shows the price (or what it waits for) under the icon.
func _refresh_tile() -> void:
	if tile == null:
		return
	var wait := GameState.waiting_for(data)
	var red := Color("b0554f")
	if wait != "":
		tile.set_caption(wait, red)
	elif data.money_cost > 0:
		var remaining := GameState.remaining_cost(data)
		tile.set_caption(GameState.format_money(remaining), UiKit.TEXT_DARK if GameState.money > 0 or remaining == 0 else red, UiKit.item_icon(&"cash"))
	else:
		tile.set_caption(tr("Unlock"))
	if _icon_tex == null:
		_icon_tex = tile_icon_for(data)
	tile.set_icon(_icon_tex, wait != "")
	tile.ready_pulse = wait == "" and ring != null and ring.mood() == "glow"


## Play-test 22: a pad that hires a worker shows a person, whatever the job
## (it showed the job's thing: a watering can, a crate, a sack; next to the
## pads that buy things, it read as one more thing to buy). The lists that
## name the workers one by one keep the job's picture (`icon_for`).
static func tile_icon_for(d: UnlockData) -> Texture2D:
	# (play-test 26: a building's stage shows the house and the arrow, as the
	# pads that pay a building's upgrade do; the Farm Stand's showed a sign)
	if d.kind == &"stage":
		return UpgradePad.BUILDING_ICON
	return UpgradePad.WORKER_ICON if d.kind == &"worker" else icon_for(d)


## What stands for an unlock: the crop of a farm block, the item of a shelf or
## a seed counter, the tool of a worker, the building or animal it adds.
static func icon_for(d: UnlockData) -> Texture2D:
	var id := String(d.id)
	var art := func(name: String) -> Texture2D:
		var path := "res://art/icons/%s.png" % name
		return load(path) if ResourceLoader.exists(path) else null
	if d.kind == &"seeds":
		return UiKit.item_icon(StringName("seed_" + id.trim_prefix("seeds_")))
	if d.kind == &"worker":
		var job := UpgradeStation.job_icon(d)
		if job != null:
			return job
	if id.begins_with("horreo"):
		return art.call("pad_horreo")
	for animal: String in ["chicken", "cow", "pig", "sheep"]:
		if id.begins_with(animal + "_"):
			return art.call("pad_" + animal)
	if id.begins_with("stand_"):
		return art.call("up_sign")
	if d.kind == &"land":
		return art.call("pad_land")
	if id.begins_with("farmhouse_"):
		return art.call("restore_farmhouse")
	var named := {"seed_hut": "pad_seed_shed", "helper_hut": "up_hut", "stone_mill": "pad_mill", "house_kitchen": "pad_kitchen",
		"bakery": "pad_bakery", "loading_bay": "pad_pickup", "delivery_van": "pad_van", "gate_woodlot": "log", "gate_quarry": "stone",
		"sauce_kitchen": "sauce", "house_bakehouse": "bread", "caldo_pot": "caldo", "house_caldo_room": "caldo", "hay_baler": "hay",
		"dairy": "cheese", "loom": "cloth"}
	if named.has(id):
		var t: Texture2D = art.call(named[id])
		if t != null:
			return t
	var main := GameState.world()
	var node: Node = main.get_node_or_null(d.target_node) if main != null and not d.target_node.is_empty() else null
	if node is Field:
		var f := node as Field
		var crop: CropData = GameState.crops.get(f.crop)
		if crop != null and crop.item != null:
			return crop.item.icon
	if node is Shelf and (node as Shelf).item != null:
		return (node as Shelf).item.icon
	if node is ProcessingBuilding:
		for r: RecipeData in (node as ProcessingBuilding).recipes:
			if r.output != null:
				return r.output.icon
	return art.call("up_tools")


func is_shown() -> bool:
	return _shown and not _done


## Shown but waiting for an upgrade level: it takes no money yet.
func is_locked() -> bool:
	return _locked


func _refresh_visibility() -> void:
	if _done:
		return
	if GameState.is_unlocked(unlock_id):   # unlocked from elsewhere (debug overlay)
		_done = true
		queue_free()
		return
	var buyable := GameState.visible_pad_ids().has(unlock_id)
	var waiting := not buyable and GameState.waiting_for(data) != ""
	_locked = waiting
	_area.monitoring = buyable
	_refresh_labels()
	var should := buyable or waiting
	if should == _shown:
		return
	_shown = should
	_tap.collision_layer = Tappable.LAYER if should else 0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if should:
		_root.visible = true
		_tween.tween_property(_root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_root, "scale", Vector3.ONE * 0.01, 0.2)
		_tween.tween_callback(func() -> void: _root.visible = false)


## Play-test 3: with "Pad labels" off the name shows only while the farmer is near
## (the badges do the same on their own).
func _process(_delta: float) -> void:
	if _title == null or not _shown:
		return
	_title.visible = Badge.label_shown(global_position)


## 0..1: how much of the whole price (money, hearts and every material) is paid.
func paid_fraction() -> float:
	if data == null:
		return 0.0
	var parts := 0.0
	var paid := 0.0
	if data.money_cost > 0:
		parts += 1.0
		paid += 1.0 - float(GameState.remaining_cost(data)) / maxi(1, GameState.money_price(data))
	if data.heart_cost > 0:
		parts += 1.0
		paid += 1.0 - float(GameState.remaining_hearts(data)) / data.heart_cost
	for key in data.material_costs:
		var need := int(data.material_costs[key])
		if need > 0:
			parts += 1.0
			paid += minf(1.0, float(GameState.material_delivered(data, StringName(key))) / need)
	return paid / parts if parts > 0.0 else 1.0


## True if the farmer stands on this pad (it may still be arming).
func player_on() -> bool:
	return border != null and border.active


func _physics_process(delta: float) -> void:
	if not _shown or _done or _locked:
		if border != null:
			border.show_state(false, false, 0.0)
		return
	var player: Player = null
	for b in _area.get_overlapping_bodies():
		if b is Player:
			player = b
	if player == null:
		_stand_time = 0.0
		_pay_accum = 0.0
		_mat_streak = 0
		border.show_state(false, false, 0.0)
		return
	var armed := _stand_time >= Config.UNLOCK_STAND_DELAY
	# (red when nothing more can go in: no money left and no material carried)
	var broke := armed and GameState.remaining_cost(data) > 0 and GameState.money <= 0 and data.material_costs.is_empty()
	border.show_state(true, armed, paid_fraction(), broke)
	# Walking across the pad does not count as standing on it.
	if not armed:
		if player.velocity.length() < GameState.get_stat("player_speed") * 0.5:
			_stand_time += delta
		return
	_drain_money(delta, player)
	_drain_hearts(delta)
	_pull_materials(delta, player)
	if GameState.is_paid_up(data):
		border.show_state(true, true, 1.0)
		_complete()


func _drain_money(delta: float, player: Player) -> void:
	if GameState.remaining_cost(data) <= 0 or GameState.money <= 0:
		return
	var rate := maxf(data.money_cost / Config.UNLOCK_DRAIN_SECONDS, Config.UNLOCK_MIN_DRAIN_RATE)
	_pay_accum += rate * delta
	var amount := int(_pay_accum)
	if amount <= 0:
		return
	_pay_accum -= amount
	var paid := GameState.pay_into(data, amount)
	if paid <= 0:
		return
	_bill_timer -= delta
	if _bill_timer <= 0.0:
		_bill_timer = 0.07
		Fx.fly_item(Pool.CASH, player.global_position + Vector3(0, 1.1, 0), global_position + Vector3(0, 0.25, 0))
		AudioManager.play("cash", 1.3, -10.0)
	_refresh_labels()


func _drain_hearts(delta: float) -> void:
	if GameState.remaining_hearts(data) <= 0 or GameState.hearts <= 0:
		return
	_heart_timer += delta
	if _heart_timer >= 0.15:
		_heart_timer = 0.0
		if GameState.pay_hearts_into(data, 1) > 0:
			AudioManager.play("pop", 1.5, -6.0)
			_refresh_labels()


func _info() -> Dictionary:
	var rows: Array = []
	if data.money_cost > 0:
		rows.append(Tappable.bar("Price", GameState.money_price(data) - GameState.remaining_cost(data), GameState.money_price(data), UiKit.item_icon(&"cash")))
	if data.heart_cost > 0:
		rows.append(Tappable.bar("Hearts", data.heart_cost - GameState.remaining_hearts(data), data.heart_cost, UiKit.item_icon(&"heart")))
	for key in data.material_costs:
		var id := StringName(key)
		rows.append(Tappable.bar(Tappable.item_name(id), GameState.material_delivered(data, id), int(data.material_costs[key]), UiKit.item_icon(id)))
	var wait := GameState.waiting_for(data)
	if wait != "":
		rows.append(Tappable.row("Needs", wait))
	# Review of December 2026: a material the farm cannot make yet.
	for key in data.material_costs:
		var maker := GameState.maker_to_build(StringName(key))
		if maker != "" and GameState.material_needed(data, StringName(key)) > 0:
			rows.append(Tappable.row("First", maker))
			break
	# (play-test 17: how to pay is a line of its own under the costs; as a
	# "How" row its words were squeezed three to a line)
	rows.append({"note": "Stand on the pad to pay. Walking across spends nothing." if not GameState.is_god_mode() else "Stand on the pad to pay (God mode supplies everything)"})
	return {"title": data.display_name, "description": data.description if data.description != "" else "Unlocks: %s." % data.display_name, "rows": rows}


func _pull_materials(delta: float, player: Player) -> void:
	if data.material_costs.is_empty():
		return
	var god := GameState.is_god_mode()
	var interval := Config.GOD_MODE_DROP_INTERVAL if god else Config.DROP_INTERVAL * TransferZone.speed_up(_mat_streak)
	_mat_timer += delta
	var guard := 0
	while _mat_timer >= interval and guard < 32:
		guard += 1
		var id := player.stack.pop_matching(func(x: StringName) -> bool: return GameState.material_needed(data, x) > 0)
		var from := player.stack.last_pop_position
		if id == &"" and god:
			# God mode: whatever is still missing comes out of thin air.
			for key in data.material_costs:
				if GameState.material_needed(data, StringName(key)) > 0:
					id = StringName(key)
					from = player.global_position + Vector3(0, 1.4, 0)
					break
		if id == &"":
			break
		_mat_timer -= interval
		_mat_streak += 1
		GameState.deliver_material(data, id)
		Fx.fly_item(id, from, global_position + Vector3(0, 0.3, 0))
		AudioManager.play("thud", 1.1, -6.0)
		_refresh_labels()
	_mat_timer = minf(_mat_timer, interval)


func _complete() -> void:
	_done = true
	_area.monitoring = false
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "scale", Vector3.ONE * 0.01, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_callback(queue_free)
	GameState.unlock(unlock_id)
