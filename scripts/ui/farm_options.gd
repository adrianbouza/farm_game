class_name FarmOptions
extends RefCounted
## Play-test 17: everything the farm could pay for right now or is saving up
## for, as one list (the Farm Journal's first page shows it): the pads in
## view, the upgrades and workers on sale, and the restoration under way.
## Before, the only way to know one's options was to walk the farm and read
## every pad.
##
## An option: {kind ("pad", "upgrade", "hire", "works"), id, title, text,
## icon, costs, ready, short, position}. `costs`: [{icon, have, need}]: what
## it takes, and how much of it is already paid or at hand. `ready`: it can
## be paid in full now. `short`: the money still missing (it sorts the rest).

## At most this many options that are not ready yet (the nearest ones).
const SAVING_MAX := 6


static func list(tree: SceneTree) -> Array:
	var out: Array = []
	if tree == null or GameState.world() == null:
		return out
	out.append_array(_pads(tree))
	out.append_array(_works(tree))
	out.append_array(_upgrades(tree))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["ready"]) != bool(b["ready"]):
			return bool(a["ready"])
		if int(a["short"]) != int(b["short"]):
			return int(a["short"]) < int(b["short"])
		return _price(a) < _price(b))
	return out


## The options that can be paid now, and the nearest of the others.
static func ready(all: Array) -> Array:
	return all.filter(func(o: Dictionary) -> bool: return bool(o["ready"]))


static func saving(all: Array) -> Array:
	return all.filter(func(o: Dictionary) -> bool: return not bool(o["ready"])).slice(0, SAVING_MAX)


## True if a pad or a restoration stage can be paid in full right now (the
## Journal's badge shows a dot; upgrades have the hammer's).
static func any_ready(tree: SceneTree) -> bool:
	for o: Dictionary in _pads(tree) + _works(tree):
		if bool(o["ready"]):
			return true
	return false


## The money an option takes in all (the cheapest of those ready come first).
static func _price(o: Dictionary) -> int:
	for c: Dictionary in o["costs"]:
		if c["icon"] == UiKit.item_icon(&"cash"):
			return int(c["need"])
	return 0


static func _cost(icon: Texture2D, have: int, need: int) -> Dictionary:
	return {"icon": icon, "have": mini(have, need), "need": need}


static func _is_ready(costs: Array) -> bool:
	for c: Dictionary in costs:
		if int(c["have"]) < int(c["need"]):
			return false
	return true


static func _pads(tree: SceneTree) -> Array:
	var out: Array = []
	for pad: Node in tree.get_nodes_in_group("unlock_pads"):
		var p := pad as UnlockPad
		if p == null or p.data == null or not p.is_visible_in_tree() or GameState.is_unlocked(p.data.id):
			continue
		var u: UnlockData = p.data
		var costs: Array = []
		var left := GameState.remaining_cost(u)
		if u.money_cost > 0:
			costs.append(_cost(UiKit.item_icon(&"cash"), u.money_cost - left + mini(GameState.money, left), u.money_cost))
		var hearts_left := GameState.remaining_hearts(u)
		if u.heart_cost > 0:
			costs.append(_cost(UiKit.item_icon(&"heart"), u.heart_cost - hearts_left + mini(GameState.hearts, hearts_left), u.heart_cost))
		for key in u.material_costs:
			var id := StringName(key)
			var need := int(u.material_costs[key])
			var missing := GameState.material_needed(u, id)
			costs.append(_cost(UiKit.item_icon(id), need - missing + mini(GameState.count_materials(id), missing), need))
		var waits := GameState.waiting_for(u)
		out.append({"kind": "pad", "id": u.id, "title": u.display_name, "text": u.description if waits == "" else waits,
			"icon": UnlockPad.icon_for(u), "costs": costs, "ready": waits == "" and _is_ready(costs),
			"short": maxi(0, left - GameState.money) + (100000 if waits != "" else 0), "position": p.global_position})
	return out


static func _works(tree: SceneTree) -> Array:
	var out: Array = []
	for node: Node in tree.get_nodes_in_group("restoration_sites"):
		var site := node as RestorationSite
		if site == null or not site.is_active() or not site.is_visible_in_tree():
			continue
		var costs: Array = []
		var cur := site.current()
		var state := site.state()
		if int(cur.get("money", 0)) > 0:
			var total := int(cur["money"])
			costs.append(_cost(UiKit.item_icon(&"cash"), total - site.money_left() + mini(GameState.money, site.money_left()), total))
		if int(cur.get("hearts", 0)) > 0:
			var total_h := int(cur["hearts"])
			costs.append(_cost(UiKit.item_icon(&"heart"), total_h - site.hearts_left() + mini(GameState.hearts, site.hearts_left()), total_h))
		for key in cur.get("materials", {}):
			var id := StringName(key)
			var need := int(cur["materials"][key])
			var missing := site.needs(id)
			costs.append(_cost(UiKit.item_icon(id), need - missing + mini(GameState.count_materials(id), missing), need))
		var text := site.data.description
		out.append({"kind": "works", "id": site.data.id, "title": site.data.display_name, "text": text,
			"stage": [site.stage(), site.total_stages()],
			"icon": UiKit.item_icon(&"stone"), "costs": costs, "ready": _is_ready(costs), "short": maxi(0, site.money_left() - GameState.money),
			"position": site.global_position})
		if state.is_empty():
			continue
	return out


static func _upgrades(tree: SceneTree) -> Array:
	var out: Array = []
	for st: UpgradeStation in UpgradeStation.open_stations(tree):
		for u in st.upgrades():
			var lvl := GameState.get_upgrade_level(u.id)
			if lvl >= u.max_level or not GameState.upgrade_available(u):
				continue
			var price := GameState.upgrade_cost(u, lvl)
			# (play-test 20: what was paid in before counts)
			var costs: Array = [_cost(UiKit.item_icon(&"cash"), GameState.upgrade_paid(u) + GameState.money, price)]
			var mats := GameState.upgrade_materials(u)
			for key in mats:
				costs.append(_cost(UiKit.item_icon(StringName(key)), GameState.upgrade_delivered(u, StringName(key)) + GameState.count_materials(StringName(key)), int(mats[key])))
			out.append({"kind": "upgrade", "id": u.id, "title": u.display_name, "level": lvl + 1, "text": u.description,
				"icon": u.icon, "costs": costs, "ready": GameState.can_buy_upgrade(u), "short": maxi(0, GameState.upgrade_remaining_cost(u) - GameState.money),
				"position": st.door_position(), "station": st})
		if st.hires:
			for w in GameState.open_jobs():
				var left := GameState.remaining_cost(w)
				var costs2: Array = [_cost(UiKit.item_icon(&"cash"), w.money_cost - left + mini(GameState.money, left), w.money_cost)]
				if w.heart_cost > 0:
					costs2.append(_cost(UiKit.item_icon(&"heart"), GameState.hearts, w.heart_cost))
				out.append({"kind": "hire", "id": w.id, "title": w.display_name, "text": w.description,
					"icon": UpgradeStation.job_icon(w), "costs": costs2, "ready": GameState.can_hire(w), "short": maxi(0, left - GameState.money),
					"position": st.door_position(), "station": st})
	return out
