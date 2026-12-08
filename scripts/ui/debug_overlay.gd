extends PanelContainer
## Debug overlay (F1 on desktop, three-finger tap on mobile). Disabled in
## release builds through Config.debug_overlay_enabled.

var _stats: Label


func _ready() -> void:
	visible = false
	theme_type_variation = "DarkPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	_stats = Label.new()
	_stats.add_theme_color_override("font_color", Color.WHITE)
	_stats.add_theme_font_size_override("font_size", 16)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.custom_minimum_size = Vector2(300, 0)
	v.add_child(_stats)
	var grid := GridContainer.new()
	grid.columns = 2 if UiScale.is_phone() else 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	_button(grid, "+$1K", func() -> void: GameState.add_money(1000))
	_button(grid, "+$100K", func() -> void: GameState.add_money(100000))
	_button(grid, "Unlock next", unlock_next)
	_button(grid, "Time x1", func() -> void: Engine.time_scale = 1.0)
	_button(grid, "Time x5", func() -> void: Engine.time_scale = 5.0)
	_button(grid, "Time x20", func() -> void: Engine.time_scale = 20.0)
	_button(grid, "Unlock all", unlock_all)
	_button(grid, "Navmesh", func() -> void: NavigationServer3D.set_debug_enabled(not NavigationServer3D.get_debug_enabled()))
	_button(grid, "Save now", func() -> void: SaveManager.save_game(true))
	_button(grid, "+10 hearts", func() -> void: GameState.add_hearts(10))
	_button(grid, "Finish stage", finish_stage)
	_button(grid, "Fill storage", fill_storage)
	# v5, Section 10.4: a short tone on the Music bus (see AudioManager.play_test_tone).
	_button(grid, "Test sound", func() -> void: AudioManager.play_test_tone()).name = "TestSound"
	# v5, Section 10.2: every string 40% longer with accents, to see what gets cut off.
	_button(grid, "Pseudo-language", func() -> void: Loc.set_pseudo(not Loc.is_pseudo())).name = "PseudoLanguage"


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Unlocks the next pad; with no pad left, completes a stage of the active
## restoration project instead.
static func unlock_next() -> bool:
	# Play-test 3: workers are hired at the Workers Hut (no pads); a full hut
	# gets bigger first.
	var jobs := GameState.open_jobs()
	if not jobs.is_empty():
		if not GameState.hut_has_room():
			GameState.upgrades["bigger_hut"] = GameState.get_upgrade_level(&"bigger_hut") + 1
			GameState.set("_stat_cache", {})
			EventBus.upgrade_bought.emit(&"bigger_hut", GameState.get_upgrade_level(&"bigger_hut"))
		GameState.unlock(jobs[0].id)
		return true
	var ids := GameState.visible_pad_ids()
	if ids.is_empty():
		if finish_stage():
			return true
		# v5: a building stage may wait for an upgrade level (Farm Stand level 3, 5, 7).
		for u in GameState.unlock_order:
			if GameState.is_unlocked(u.id) or u.requires_upgrade.is_empty():
				continue
			if u.prerequisites.any(func(p: StringName) -> bool: return not GameState.is_unlocked(p)):
				continue
			for up in u.requires_upgrade:
				GameState.upgrades[String(up)] = maxi(GameState.get_upgrade_level(StringName(up)), int(u.requires_upgrade[up]))
			GameState.call("_clear_stat_cache") if GameState.has_method("_clear_stat_cache") else GameState.set("_stat_cache", {})
			EventBus.pads_changed.emit()
			if not GameState.visible_pad_ids().is_empty():
				return true
		return false
	GameState.unlock(ids[0])
	return true


static func unlock_all() -> void:
	var guard := 0
	while unlock_next() and guard < 900:
		guard += 1


## Completes the current stage of the first restoration project in progress.
static func finish_stage() -> bool:
	var r := GameState.active_restoration()
	if r == null:
		return false
	for s: RestorationSite in Engine.get_main_loop().get_nodes_in_group("restoration_sites"):
		if s.data == r:
			s.finish_stage()
			return true
	return false


## Tops up the building materials (log, plank, stone, brick) in the built
## hórreos: each material fills the hórreo that holds it, or an empty one.
static func fill_storage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for id: StringName in [&"log", &"plank", &"stone", &"brick"]:
		var h := Horreo.best_for(tree, id)
		while h != null and h.has_space_for(id):
			h.push(id)


func _process(_delta: float) -> void:
	if not visible:
		return
	# Audio lines (v5, Section 10.4): music playing yes/no, playback position,
	# stream length, Music bus volume in dB, last audio event.
	_stats.text = "FPS %d   draw calls %d   time x%d   customers %d\n%s\n%s" % [
		Engine.get_frames_per_second(),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Engine.time_scale),
		get_tree().get_nodes_in_group("customers").size(),
		AudioManager.debug_line(),
		Adaptive.debug_text() + ("\n" + FarmDirector.instance().debug_text() if FarmDirector.instance() != null else "")]


func stats_text() -> String:
	return _stats.text
