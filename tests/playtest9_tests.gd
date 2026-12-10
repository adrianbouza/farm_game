extends RefCounted
## Play-test 9: eucalyptus in the Woodlot, the tutorial's first customer comes
## quickly, the crop picture on a block's sign is whole, and the pads' texts are
## translated ("Stand Level 3", "Unlock").
## Called by tests/v5_tests.gd (also with --v5); `--p9` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _first_customer()
	await _signs()
	_trees()
	_translations()


func _stand() -> FarmStand:
	return t.get_tree().get_first_node_in_group("farm_stand") as FarmStand


func _first_customer() -> void:
	print("\n[play-test 9] the tutorial's first customer comes quickly")
	await t._fresh(1.0, true, false)
	GameState.unlock(&"block_1")
	await t._sim(0.5)
	var stand := _stand()
	var shelf := t._node("World/FarmStand/ShelfCarrot") as Shelf
	for k in 3:
		shelf.push(&"carrot")
	await t._sim(0.2)
	var c: Customer = null
	for n: Node in t.get_tree().get_nodes_in_group("customers"):
		c = n as Customer
	t.check(c != null, "stocking the table brings the first customer")
	if c == null:
		return
	var from := c.global_position.distance_to(stand.global_position)
	t.check(from < 16.0, "they start on the road by the market's door (%.1f m from the stand)" % from)
	t.check(c.speed > Config.CUSTOMER_SPEED * 1.3, "and walk briskly (%.1f m/s)" % c.speed)
	var waited := 0.0
	while c.state != Customer.State.IN_QUEUE and waited < 40.0 and is_instance_valid(c):
		await t._sim(0.5)
		waited += 0.5
	t.check(is_instance_valid(c) and c.state == Customer.State.IN_QUEUE and waited <= 15.0,
		"from stocking the table to waiting at the till takes %.1f s (at most 15)" % waited)


func _signs() -> void:
	print("\n[play-test 9] the crop picture on a block's sign is whole")
	await t._fresh(1.0)
	var f := t._node("World/Fields/Block1") as Field
	var icon := f.get("_sign_icon") as Sprite3D
	t.check(icon != null and icon.billboard == BaseMaterial3D.BILLBOARD_DISABLED,
		"it is painted flat on the board (turned to the camera its top went into the board)")
	t.check(icon != null and icon.position.z > 0.035 and icon.position.y + Field.SIGN_ICON * 0.5 < 1.65,
		"in front of the board and under its top rail")
	t.check(not tr_tip("block").contains("first seed"), "the block tip no longer says the first seed sets the crop")


func tr_tip(id: String) -> String:
	return String((TipCard.TIPS[id] as Array)[1])


func _trees() -> void:
	print("\n[play-test 9] the Woodlot's trees are eucalyptus")
	var parts: Array = Models.parts("wood_tree")
	var top := 0.0
	var pale := false
	for p: Dictionary in parts:
		var pos: Vector3 = p.get("p", Vector3.ZERO)
		top = maxf(top, pos.y)
		var col: Color = p.get("c", Color.BLACK)
		if col.v > 0.8 and col.s < 0.2:
			pale = true
	t.check(top > 3.5 and pale, "tall (leaves up to %.1f m), with a pale trunk" % top)


func _translations() -> void:
	print("\n[play-test 9] the pads' texts are translated")
	var u := UnlockData.new()
	u.id = &"pt9_test"
	u.requires_upgrade = {"stand_level": 3}
	var was := TranslationServer.get_locale()
	Loc.set_language("es", false)
	var wait := GameState.waiting_for(u)
	var hint := TranslationServer.translate("Unlock")
	Loc.set_language(was, false)
	t.check(wait == "Nivel del puesto 3", "a pad waiting for an upgrade says so in Spanish (%s)" % wait)
	t.check(hint == "Desbloquear", "the word on the pads is translated (%s)" % hint)
	t.check(GameState.waiting_for(u) == "Stand Level 3", "and in English: Stand Level 3")
