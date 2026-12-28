# gdlint: disable=max-public-methods
extends "res://tests/TestRunner.gd"
## The Deep Crew's tests (EP2 phase 5). Same rules as TestRunner.gd, in their
## own file; TestRunner.tscn runs both.

const PINNED_PAGES := (
	"{ 1: (-7, 6), 2: (6, 17), 3: (-6, 24), 4: (-13, 53), 5: (-8, 69), 6: (-12, 96), "
	+ "7: (-9, 144), 8: (12, 185), 9: (-9, 226), 10: (9, 285), 11: (-7, 340), "
	+ "12: (-16, 402), 13: (9, 463), 14: (7, 593) }"
)
const PINNED_ROOMS := (
	"{ 1: [P: (6, 67), S: (9, 5)], 2: [P: (-14, 174), S: (9, 5)], "
	+ "3: [P: (-18, 326), S: (9, 5)], 4: [P: (-22, 605), S: (9, 5)] }"
)


func test_one_tile_matches_its_whole_chunk() -> void:
	# StoryPlaces picks sites tile by tile; chunk_cells is what gets built.
	var gen := Worldgen.new(GameState.world, GameState.hazards, 1234)
	var cs := GameState.world.chunk_size
	var wrong := 0
	for chunk: Vector2i in [Vector2i(0, 0), Vector2i(-1, 5), Vector2i(0, 18)]:
		var cells := gen.chunk_cells(chunk)
		for y in range(cs):
			for x in range(cs):
				var tile := chunk * cs + Vector2i(x, y)
				wrong += int(gen.tile_code(tile) != cells.get(tile, 0))
	_check_eq(wrong, 0, "tiles that differ")


func test_pages_lie_where_they_can_be_found() -> void:
	var edges := GameState.world.band_edges
	var bad := 0
	for world_seed in range(1, 121):
		var gen := Worldgen.new(GameState.world, GameState.hazards, world_seed * 7919)
		var tiles := StoryPlaces.page_tiles(gen)
		var used := {}
		for p in StoryText.PAGES:
			var tile: Vector2i = tiles[p["id"]]
			used[tile] = true
			var reach: Array = StoryPlaces.REACH[p["band"]]
			var fine: bool = (
				_is_safe_rock(gen, tile)
				and tile.y >= edges[p["band"]] + StoryPlaces.MARGIN
				and tile.y <= edges[p["band"] + 1] - StoryPlaces.MARGIN
				and absi(tile.x) >= reach[0]
				and absi(tile.x) <= reach[1]
			)
			bad += int(not fine)
		bad += int(used.size() != StoryText.PAGES.size())
	_check_eq(bad, 0, "badly placed pages over 120 mines")
	# Pinned: players are digging for these. A change here moves the unfound
	# pages in every mine out there.
	var pinned := Worldgen.new(GameState.world, GameState.hazards, 1234)
	_check_eq(str(StoryPlaces.page_tiles(pinned)), PINNED_PAGES, "mine 1234's pages")


func _is_safe_rock(gen: Worldgen, tile: Vector2i) -> bool:
	# Spelled out here, not asked of StoryPlaces: this is what it must do.
	if gen.tile_code(tile) != Worldgen.make_code(Worldgen.Kind.ROCK, gen.band_index(tile.y)):
		return false
	var hazards := [Worldgen.Kind.GAS, Worldgen.Kind.UNSTABLE, Worldgen.Kind.LAVA]
	for i in range(9):
		var next := tile + Vector2i(i % 3 - 1, i / 3 - 1)
		if Worldgen.kind_of(gen.tile_code(next)) in hazards:
			return false
	return true


func test_story_text_fits_and_is_complete() -> void:
	for i in range(StoryText.PAGES.size()):
		var p := StoryText.PAGES[i]
		_check_eq(p["id"], i + 1, "pages are in order")
		_check(p["text"].split(" ").size() <= 45, "page %d fits a phone screen" % p["id"])
		_check(StoryText.LINES.has("page_%d" % p["id"]), "Wren answers page %d" % p["id"])
	for band in range(1, 5):
		_check(StoryText.LINES.has("band_%d" % band), "Wren has a line for band %d" % band)
	for id: String in StoryText.LINES:
		var line: String = StoryText.LINES[id]
		if id.begins_with("room_"):
			line = line % [888, "off to your right"]
		_check(line.length() <= 56, "%s fits the banner" % id)
		_check(RadioBanner.hold_secs(line) <= 4.5, "%s does not outstay" % id)


func test_story_saves_and_loads_defensively() -> void:
	Story.load_state({})
	Story.find_page(3)
	Story.find_page(3)
	Story.next_line()
	Story.read[3] = true
	var state: Dictionary = bytes_to_var(var_to_bytes(Story.build_state()))
	Story.load_state({})
	_check_eq(Story.found_count(), 0, "an empty story has no pages")
	Story.load_state(state)
	_check(Story.found.has(3) and Story.read.has(3), "pages found and read come back")
	_check(Story.heard.has("page_3"), "and what Wren has said")
	_check(not Story.has_line(), "so she does not say it again")
	Story.load_state({"pages": [4, "x", null], "read": 9, "heard": {"hello": true}})
	_check_eq(Story.found.keys(), [4], "junk is dropped")
	_check(Story.read.is_empty() and Story.heard.is_empty(), "mistyped fields start empty")
	_check(not Story.has_line(), "and nobody is waiting to speak")
	# The tab closed before she got a word in.
	Story.say("sold")
	Story.say("hoist")
	Story.load_state(bytes_to_var(var_to_bytes(Story.build_state())))
	_check_eq(Story.next_line(), StoryText.LINES["sold"], "a waiting line still waits")
	_check_eq(Story.next_line(), StoryText.LINES["hoist"], "all of them, in order")


func test_story_progress_saves_itself() -> void:
	# No save_now() here: finding and reading must each write the file.
	Story.load_state({})
	Story.find_page(4)
	Story.load_state({})
	_check(SaveManager.load_game(), "the save loads")
	_check(Story.found.has(4), "finding a page saved it")
	var log_screen := MinersLogScreen.new()
	add_child(log_screen)
	log_screen.open()
	Story.load_state({})
	SaveManager.load_game()
	_check(Story.read.has(4), "reading a page saved it")


func test_a_full_v5_save_keeps_everything() -> void:
	var mask := PackedByteArray()
	mask.resize(GameState.world.chunk_size * GameState.world.chunk_size / 8)
	mask[3] = 0b1010
	var v5 := {
		"save_version": 5,
		"world_seed": 4242,
		"world": {"dug": {Vector2i(0, 2): mask}, "collected": PackedInt32Array([3, 70, -4, 71])},
		"wallet": 1234,
		"upgrades": {"drill": 3, "fuel": 2, "cargo": 4, "hull": 1, "light": 2, "hoist": true},
		"run": {"pos_x": 8.0, "pos_y": 1608.0, "fuel": 44.0, "hull": 33.0, "cargo": [1, 5]},
		"stats": {"deepest_depth": 333, "tiles_dug": 999, "money_banked": 5000},
		"milestones": {"survival_gas": true},
		"nudges": {"loadout_shown": true, "a2hs_dismissed": 1},
		"settings": {"motion_mode": Settings.Motion.AUTO, "stick_fixed": true},
		"best_haul": 777,
		"device_id": "test-device",
		"nickname": "Digger",
		"consumables": {"unlocked": {"dynamite": true}, "stock": {"dynamite": 2}, "loadout": []},
	}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_buffer(var_to_bytes(v5))
	f.close()
	_check(SaveManager.load_game(), "it loads")
	var now := SaveManager.build_envelope()
	for key: String in ["world_seed", "world", "wallet", "upgrades", "best_haul"]:
		_check_eq(now[key], v5[key], "%s kept" % key)
	for key: String in ["device_id", "nickname", "settings"]:
		_check_eq(now[key], v5[key], "%s kept" % key)
	for part: String in ["stats", "milestones", "nudges"]:
		for key: String in v5[part]:
			_check_eq(now[part][key], v5[part][key], "%s.%s kept" % [part, key])
	_check(Loadout.build_state()["unlocked"].has("dynamite"), "tools kept")
	_check_eq(SaveManager.consume_run_position(), Vector2(8.0, 1608.0), "the run's place kept")
	_check_eq([GameState.fuel, GameState.hull], [44.0, 33.0], "its fuel and hull kept")
	_check_eq(GameState.cargo, [1, 5] as Array[int], "its cargo kept")
	_check(Story.found.is_empty() and Story.heard.is_empty(), "and the story starts fresh")
	var ahead := {"save_version": 5, "world_seed": 1, "story": {"pages": [2]}}
	_check_eq(SaveManager._migrate(ahead)["story"], {"pages": [2]}, "a story is not overwritten")


func test_a_page_is_taken_once_its_rock_is_open() -> void:
	var main := _boot_deep_save()
	get_tree().paused = false
	var mine := main.get_node("Mine") as Mine
	var player := main.get_node("Player") as Player
	_check_eq(Story.page_tiles.size(), StoryText.PAGES.size(), "the mine has its pages")
	player.global_position = Vector2(-72.0, 4808.0)
	player._report_depth()
	_check_eq(Story._digger, Vector2i(-5, 300), "the story knows where the digger is")
	var tile: Vector2i = Story.page_tiles[10]
	var chunk := GameState.chunk_of(tile)
	if mine._chunk_codes.has(chunk):
		mine._free_chunk(chunk)
	mine._generate_chunk(chunk)
	var page := _page_in(mine, 10)
	_check(page != null, "the page is there with its chunk")
	if page == null:
		return
	var cargo := GameState.cargo.size()
	var hud := main.get_node("HUD") as HUD
	hud._banner_queue.clear()
	hud._banner_playing = true  # hold the banner: what is queued stays put
	player.global_position = mine.world_center(tile)
	page._physics_process(0.016)
	_check(not Story.found.has(10), "not through solid rock")
	mine._blast_tile(tile)
	player.global_position = mine.world_center(tile) + Vector2(40.0, 0.0)
	page._physics_process(0.016)
	_check(not Story.found.has(10), "not from across the tunnel")
	player.global_position = mine.world_center(tile)
	page._physics_process(0.016)
	_check(Story.found.has(10), "touching it takes it, even after dynamite")
	_check_eq(GameState.cargo.size(), cargo, "it takes no cargo slot")
	var by: String = StoryText.page(10)["by"]
	_check(str(hud._banner_queue).contains(by), "the banner says whose page it is")
	GameState.lose_run("test")
	_check(Story.found.has(10), "a lost run keeps it")
	page.free()
	mine._free_chunk(chunk)
	mine._generate_chunk(chunk)
	_check(_page_in(mine, 10) == null, "a found page never comes back")
	# An old tunnel already runs through the next page's tile.
	var other: Vector2i = Story.page_tiles[11]
	GameState.mark_dug(other)
	mine._generate_chunk(GameState.chunk_of(other))
	page = _page_in(mine, 11)
	player.global_position = mine.world_center(other)
	page._physics_process(0.016)
	_check(Story.found.has(11), "a page in an old tunnel is lying there to take")


func _page_in(mine: Mine, id: int) -> PagePickup:
	for child in mine.pickups_root.get_children():
		if child is PagePickup and child.id == id and not child.is_queued_for_deletion():
			return child
	return null


func test_wren_speaks_once_and_only_when_it_is_true() -> void:
	Story.load_state({})
	GameState.depth_changed.emit(3)
	GameState.depth_changed.emit(4)
	_check_eq(Story.next_line(), StoryText.LINES["descent"], "a line per event")
	_check_eq(Story.next_line(), "", "and only one")
	# A save restored deep skips what you did not just pass through.
	Story.load_state({"heard": ["descent", "scanner"]})
	GameState.depth_changed.emit(300)
	_check_eq(Story.next_line(), StoryText.LINES["band_3"], "the band you are in")
	_check(not Story.has_line(), "not the ones above it")
	# A line about a band goes with the band, unheard, and comes back with it.
	Story.load_state({"heard": ["descent", "scanner"]})
	GameState.depth_changed.emit(460)
	GameState.depth_changed.emit(300)
	GameState.depth_changed.emit(0)
	_check(not Story.has_line(), "nothing about the deep at the garage")
	GameState.depth_changed.emit(460)
	_check_eq(Story.next_line(), StoryText.LINES["band_4"], "said on the next visit")


func test_every_event_has_its_line() -> void:
	var events := {
		"lost": func() -> void: GameState.run_lost.emit("test", 0),
		"fall": func() -> void: GameState.hazard_survived.emit(GameState.HAZARD_FALL, 1.0),
		"gas": func() -> void: GameState.hazard_survived.emit(GameState.HAZARD_GAS, 1.0),
		"cavein": func() -> void: GameState.hazard_survived.emit(GameState.HAZARD_CAVEIN, 1.0),
		"lava": func() -> void: GameState.hazard_survived.emit(GameState.HAZARD_LAVA, 1.0),
		"sold": func() -> void: GameState.cargo_sold.emit(5),
		"prize": func() -> void: GameState.prizes_banked.emit(1),
		"scanner": func() -> void: GameState.depth_changed.emit(Story.SCANNER_DEPTH),
	}
	for id: String in events:
		Story.load_state({"heard": ["descent"]})
		events[id].call()
		_check_eq(Story.next_line(), StoryText.LINES[id], "%s is answered" % id)
	Story.load_state({"pages": [1], "heard": ["page_1"]})
	GameState.depth_changed.emit(0)
	_check_eq(Story.next_line(), StoryText.LINES["log"], "home with a page to read")


func test_the_hoist_line_is_for_buying_the_hoist() -> void:
	Story.load_state({})
	Upgrades.upgrades_changed.emit()
	_check_eq(Story.next_line(), StoryText.LINES["upgrade"], "an upgrade")
	Upgrades.hoist = true
	Upgrades.upgrades_changed.emit()
	_check_eq(Story.next_line(), StoryText.LINES["hoist"], "the hoist")
	# An old save that has owned it for ages buys something else.
	var saved := SaveManager.build_envelope()
	saved["story"] = {}
	SaveManager.apply_envelope(saved)
	Upgrades.upgrades_changed.emit()
	_check_eq(Story.next_line(), StoryText.LINES["upgrade"], "owned is not just bought")


func test_the_last_page_is_thanked_for() -> void:
	Story.load_state({})
	for p in StoryText.PAGES:
		_check(not Story._queue.has("all_pages"), "not before page %d" % p["id"])
		Story.find_page(p["id"])
	_check(Story._queue.has("all_pages"), "all of them: thank you")
	Story.load_state(Story.build_state())
	_check(Story._queue.has("all_pages"), "even if the tab closed first")


func test_wren_points_out_a_page_going_past() -> void:
	# Not before she has said what the paper is.
	Story.load_state({})
	Story.page_tiles = {5: Vector2i(-9, 80)}
	Story.track(Vector2i(0, 80))
	_check(not Story.has_line(), "no hints before the scanner line")
	Story.load_state({"heard": ["scanner"]})
	Story.page_tiles = {5: Vector2i(-9, 80)}
	Story.track(Vector2i(0, 60))
	_check(not Story.has_line(), "nothing from twenty tiles off")
	Story.track(Vector2i(0, 75))
	_check(Story.has_line(), "a little early, to act on it")
	Story.track(Vector2i(0, 90))
	_check(not Story.has_line(), "gone past before she could speak: not said")
	Story.say("sold")
	Story.track(Vector2i(0, 80))
	_check_eq(Story.next_line(), StoryText.NEAR % "left", "but not used up; ahead of the rest")
	_check_eq(Story.next_line(), StoryText.LINES["sold"], "once a run")
	Story.track(Vector2i(0, 0))
	Story.track(Vector2i(-20, 80))
	_check_eq(Story.next_line(), StoryText.NEAR % "right", "next run, from the other side")
	# Close by: no need, unless the dark hides it.
	Story.load_state({"heard": ["scanner"]})
	Story.page_tiles = {13: Vector2i(-3, 600)}
	Story.track(Vector2i(0, 600))
	GameState.depth = 0
	_check(not Story.has_line(), "three tiles off in the light")
	GameState.depth = 600
	_check(Story.has_line(), "three tiles off in the dark")


func test_a_first_descent_hears_about_pages() -> void:
	# The opening lines play back to back while the digger drops past Topsoil's
	# pages. Played out on a clock, straight down with the starter drill: a line
	# holds the banner until it is read.
	var eco := GameState.economy
	var tile_secs := GameState.world.baseline_hardness[0] * eco.dig_constant / eco.drill_power[0]
	for world_seed: int in [11, 1234, 98765]:
		Story.load_state({})
		Story.page_tiles = StoryPlaces.page_tiles(
			Worldgen.new(GameState.world, GameState.hazards, world_seed)
		)
		Story.say("hello")
		var order: Array[String] = []
		var clock := 0.0
		var free_at := 0.0
		for y in range(1, 41):
			GameState.set_depth(y)
			Story.track(Vector2i(0, y))
			clock += tile_secs
			if clock >= free_at and Story.has_line():
				order.append(Story.next_line())
				free_at = clock + 0.75 + RadioBanner.hold_secs(order[-1])
		var told := 0
		for id: int in [1, 2, 3]:
			var in_sight := absi(Story.page_tiles[id].x) <= int(Story.NEAR_SEEN)
			told += int(Story._hinted.has(id) or in_sight)
		_check_eq(
			order.slice(1, 3),
			[StoryText.LINES["descent"], StoryText.LINES["scanner"]] as Array[String],
			"mine %d: she explains before she points" % world_seed
		)
		_check(told >= 2, "mine %d: %d pages pointed out or in sight" % [world_seed, told])


func test_rail_marks_unfound_pages() -> void:
	Story.load_state({})
	Story.page_tiles = {1: Vector2i(-6, 12), 2: Vector2i(7, 20), 4: Vector2i(9, 60)}
	Story._digger = Vector2i(0, 5)
	MinersLog.stats["deepest_depth"] = 5
	_check(Story.rail_marks().is_empty(), "no marks before Wren explains them")
	Story.heard["scanner"] = true
	var topsoil: Array[Vector2i] = [Vector2i(-1, 12), Vector2i(1, 20)]
	_check_eq(Story.rail_marks(), topsoil, "side and depth, in the bands reached")
	MinersLog.stats["deepest_depth"] = 40
	_check_eq(Story.rail_marks().size(), 3, "a new band brings its marks")
	Story.found[1] = true
	_check_eq(Story.rail_marks().size(), 2, "a found page loses its mark")
	# On the rail: the right half, and three Topsoil pages stay three marks.
	var frame := Rect2(400.0, Readout.RAIL_TOP, Readout.RAIL_W, Readout.RAIL_H)
	var mid := frame.get_center().x
	var left := Readout.paper_mark_rect(Vector2i(-1, 300), frame, 700, true)
	var right := Readout.paper_mark_rect(Vector2i(1, 300), frame, 700, false)
	_check(left.position.x >= frame.position.x and left.end.x <= mid, "left is left")
	_check(right.position.x >= mid and right.end.x <= frame.end.x, "right is right")
	var hidden := 0
	for world_seed in range(1, 121):
		var tiles := StoryPlaces.page_tiles(
			Worldgen.new(GameState.world, GameState.hazards, world_seed)
		)
		for id: int in [2, 3]:
			var above := Readout.paper_mark_rect(Vector2i(1, tiles[id - 1].y), frame, 700, false)
			var below := Readout.paper_mark_rect(Vector2i(1, tiles[id].y), frame, 700, false)
			hidden += int(below.position.y < above.end.y - 2.0)
	_check_eq(hidden, 0, "marks overlapping by more than their outlines")


func test_the_radio_waits_for_calm() -> void:
	var main := _boot_deep_save()
	var hud := main.get_node("HUD") as HUD
	hud._process(0.0)
	_check(not Story.heard.has("hello"), "nothing over the title")
	hud._title._start()
	GameState.set_depth(10)
	GameState.top_up()
	hud._last_hit_msec = -HUD.RADIO_QUIET_MSEC
	_check(hud._radio_clear(), "a calm run")
	GameState.apply_hazard_damage(1.0, GameState.HAZARD_FALL)
	_check(not hud._radio_clear(), "not right after a hit")
	hud._last_hit_msec = -HUD.RADIO_QUIET_MSEC
	GameState.hull = float(Upgrades.hull_capacity()) * 0.2
	_check(not hud._radio_clear(), "not on a failing hull")
	GameState.top_up()
	GameState.set_depth(600)
	GameState.fuel = 200.0
	_check(not hud._radio_clear(), "not over the fuel warning")
	hud.open_hub()
	_check(hud._radio_clear(), "but always at the garage")
	hud._banner_queue.clear()  # milestones from the trip here go first
	hud._banner_playing = false
	hud._process(0.0)
	_check(Story.heard.has("hello"), "then the waiting line plays")
	_check(hud._banner_playing, "one at a time")


func test_the_log_opens_on_a_new_page() -> void:
	var main := _boot_deep_save()
	var hud := main.get_node("HUD") as HUD
	hud.open_hub()
	_check_eq(hud._log_button.text, "MINER'S LOG", "nothing new")
	hud._open_log()
	_check(hud._log_screen._stats_panel.visible, "the log opens on the stats")
	hud._close_log()
	Story.find_page(7)
	hud.open_hub()
	_check(hud._log_button.text.contains("1 NEW"), "the button says there is one")
	hud._open_log()
	_check(hud._log_screen._pages_panel.visible, "straight to the pages")
	_check_eq(Story.unread_count(), 0, "and it counts as read")
	hud._process(0.0)
	_check(hud._radio.position.y > HUD.BANNER_TOP, "Wren moves off the log's tabs")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(hud._log_screen._pages_panel._scroll.scroll_vertical > 0, "scrolled to the new page")


func test_a_lost_run_starts_the_next_one_clean() -> void:
	# Out of fuel at 300 m, while level with a page: every way it happens has
	# to leave the digger, the tank and Wren at the surface at once.
	var main := _boot_deep_save()
	var player := main.get_node("Player") as Player
	main.get_node("HUD")._title._start()
	Story.load_state({"heard": StoryText.LINES.keys()})
	Story.page_tiles = {10: Vector2i(9, 300)}
	player._report_depth()
	_check(Story.has_line(), "level with a page")
	GameState.top_up()
	player._account_fuel()
	var full := GameState.fuel
	for step in range(3):
		player.global_position.y += 16.0
		player._account_fuel()
	var spent := 3.0 * GameState.economy.fuel_descent_per_tile
	_check(absf(full - GameState.fuel - spent) < 0.01, "each tile down is charged once")
	GameState.fuel = 0.1
	player.global_position.y += 16.0
	player._account_fuel()
	_check(get_tree().paused, "the run is lost")
	_check_eq(GameState.depth, 0, "at the surface")
	_check(not Story.has_line(), "no page to point out up here")
	player._account_fuel()
	_check_eq(GameState.fuel, float(Upgrades.fuel_capacity()), "with a full tank")
	# Killed by the mine instead, between two of the digger's own steps.
	player.restore_at(Vector2(8.0, 4808.0))
	_check(Story.has_line(), "level with it again")
	GameState.apply_hazard_damage(9999.0, GameState.HAZARD_GAS)
	_check(not Story.has_line(), "and gone at once")


# --- the rooms and their shards (step 2) ------------------------------------------


func test_rooms_fit_every_mine_and_cost_it_nothing() -> void:
	var hazards := [Worldgen.Kind.GAS, Worldgen.Kind.UNSTABLE, Worldgen.Kind.LAVA]
	var gems := [Worldgen.Kind.GEM, Worldgen.Kind.PRIZE]
	var edges := GameState.world.band_edges
	var bad := {}
	for i in range(1, 61):
		var gen := Worldgen.new(GameState.world, GameState.hazards, i * 7919)
		var pages := StoryPlaces.page_tiles(gen)
		var boxes := StoryPlaces.room_boxes(gen, pages)
		_check_eq(boxes.keys(), [1, 2, 3, 4], "a room in every band but the first")
		for band: int in boxes:
			var box: Rect2i = boxes[band]
			if box.position.y < edges[band] + 8 or box.end.y > edges[band + 1] - 8:
				bad["not plainly in its band"] = i
			if absi(box.get_center().x) < 9 or absi(box.get_center().x) > 18:
				bad["too near or too far"] = i
			for tile: Vector2i in pages.values():
				if box.grow(1).has_point(tile):
					bad["a page in the way"] = i
			# Lava shines through rock: none may reach an unlit room (spec §6).
			var glow := GameState.hazards.lava_glow_radius
			for y in range(box.position.y - 9, box.end.y + 9):
				for x in range(box.position.x - 9, box.end.x + 9):
					var spot := Vector2(x + 0.5, y + 0.5)
					var near := spot.clamp(Vector2(box.position), Vector2(box.end))
					if spot.distance_to(near) < glow and gen.has_lava(Vector2i(x, y)):
						bad["lit up by lava"] = i
			var area := box.grow(1)
			var cells := {}
			for y in range(area.position.y - 1, area.end.y + 1):
				for x in range(area.position.x - 1, area.end.x + 1):
					var code := gen.tile_code(Vector2i(x, y))
					if Worldgen.kind_of(code) != Worldgen.Kind.AIR:
						cells[Vector2i(x, y)] = code
			var was := cells.duplicate()
			StoryPlaces.carve(cells, box, area.grow(1))
			for y in range(area.position.y - 1, area.end.y + 1):
				for x in range(area.position.x - 1, area.end.x + 1):
					var tile := Vector2i(x, y)
					var before := Worldgen.kind_of(was.get(tile, 0))
					var after := Worldgen.kind_of(cells.get(tile, 0))
					if before in gems and was[tile] != cells.get(tile, 0):
						bad["a gem lost"] = i
					if box.has_point(tile):
						if after != Worldgen.Kind.AIR:
							bad["not clear inside"] = i
					elif area.has_point(tile):
						if after in hazards:
							bad["a hazard in the walls"] = i
						if y == box.end.y and x >= box.position.x and x < box.end.x:
							if after == Worldgen.Kind.AIR:
								bad["a hole in the floor"] = i
						if (before == Worldgen.Kind.AIR) != (after == Worldgen.Kind.AIR):
							bad["a wall opened or shut"] = i
					elif was.get(tile, 0) != cells.get(tile, 0):
						bad["changed rock it should not"] = i
	_check_eq(bad, {}, "what went wrong, and in which mine")
	# If a mine ever offered no clean spot, a gem in the way would stay put.
	var gem := {Vector2i(2, 2): Worldgen.make_code(Worldgen.Kind.GEM, 3)}
	StoryPlaces.carve(gem, Rect2i(0, 0, 9, 5), Rect2i(0, 0, 32, 32))
	_check_eq(gem.size(), 1, "a gem is never carved away")
	# Drowned in lava, a mine still gets a sound room, if not a dark one.
	var hot := GameState.hazards.duplicate() as HazardConfig
	hot.lava_encounter_rate = 0.3  # two and a half times the real one
	var choked := 0
	for i in range(1, 9):
		var gen := Worldgen.new(GameState.world, hot, i * 7919)
		var seam: Rect2i = StoryPlaces.room_boxes(gen, {})[4]
		choked += int(StoryPlaces._lava_near(gen, seam, 6))
		_check(not StoryPlaces._lava_near(gen, seam, 1), "hot mine %d: none at the walls" % i)
		_check(StoryPlaces._room_fits(gen, seam, {}, {}), "hot mine %d: sound" % i)
	_check(choked > 0, "and some really had no better spot")
	# Pinned, like the pages: moving a room breaks a mine someone is playing.
	var pinned := Worldgen.new(GameState.world, GameState.hazards, 1234)
	var spots := StoryPlaces.room_boxes(pinned, StoryPlaces.page_tiles(pinned))
	_check_eq(str(spots), PINNED_ROOMS, "mine 1234's rooms")


func test_a_room_is_there_whichever_chunks_it_spans() -> void:
	var main := _boot_deep_save()
	var mine := main.get_node("Mine") as Mine
	var cs := GameState.world.chunk_size
	for band: int in Story.room_boxes:
		var box: Rect2i = Story.room_boxes[band]
		var chunks := {}
		for corner: Vector2i in [
			box.position, box.end - Vector2i.ONE, Vector2i(box.end.x - 1, box.position.y)
		]:
			chunks[GameState.chunk_of(corner)] = true
		chunks[GameState.chunk_of(Vector2i(box.position.x, box.end.y - 1))] = true
		for chunk: Vector2i in chunks:
			if mine._chunk_codes.has(chunk):
				mine._free_chunk(chunk)
			mine._generate_chunk(chunk)
		var solid := 0
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				solid += int(mine.is_solid(Vector2i(x, y)))
				solid += int(mine.rock.get_cell_source_id(Vector2i(x, y)) != -1)
		_check_eq(solid, 0, "room %d is open (chunks of %d)" % [band, cs])
		_check(_room_in(mine, band) != null, "room %d has its furniture" % band)
		for chunk: Vector2i in chunks:
			mine._free_chunk(chunk)
		_check(_room_in(mine, band) == null, "room %d goes with its chunk" % band)


func _room_in(mine: Mine, band: int) -> CrewRoom:
	for room: CrewRoom in mine.rooms_root.get_children():
		if room.band == band and not room.is_queued_for_deletion():
			return room
	return null


func _put_in_room(main: Node, band: int) -> CrewRoom:
	## The room resident, the digger far from it, nothing said or found.
	var mine := main.get_node("Mine") as Mine
	Story.load_state({})
	var chunk := GameState.chunk_of(Story.room_boxes[band].get_center())
	if mine._chunk_codes.has(chunk):
		mine._free_chunk(chunk)
	mine._generate_chunk(chunk)
	return _room_in(mine, band)


func test_a_lamp_lights_only_when_you_get_there() -> void:
	var main := _boot_deep_save()
	var mine := main.get_node("Mine") as Mine
	var player := main.get_node("Player") as Player
	var dark := main.get_node("DarknessLayer/Darkness") as DarknessOverlay
	var mat := dark.material as ShaderMaterial
	var room := _put_in_room(main, 1)
	# Just outside, against the wall: it must give nothing away (spec §6).
	player.global_position = room.to_global(Vector2(-6.0, 40.0))
	room._physics_process(0.016)
	room._process(5.0)
	dark._process(0.016)
	_check(mine.lit_room() == null, "dark until you're in")
	_check_eq(mat.get_shader_parameter("room_light"), 0.0, "and the dark stays shut over it")
	var cs := GameState.world.chunk_size
	_check(cs > 0 and not Story.rooms.has(1), "not found from outside")
	player.global_position = room.to_global(Vector2(20.0, 40.0))
	room._physics_process(0.016)
	room._process(0.1)
	_check(room.light > 0.0 and room.light < 1.0, "it catches, rather than snapping on")
	room._process(5.0)
	dark._process(0.016)
	_check(mine.lit_room() == room, "lit")
	_check_eq(mat.get_shader_parameter("room_light"), 1.0, "the dark opens")
	var ct := dark.get_viewport().get_canvas_transform()
	var where: Vector2 = mat.get_shader_parameter("room_pos")
	_check(where.is_equal_approx(ct * room.centre()), "over that room")
	var shown: PackedVector3Array = mine.terrain_materials[0].get_shader_parameter("reveals")
	var slots := DarknessOverlay.MAX_LAVA_GLOWS + DarknessOverlay.MAX_FLARES + 1
	_check_eq(shown.size(), slots, "with a slot of its own")
	var count: int = mine.terrain_materials[0].get_shader_parameter("reveal_count")
	var covered := false
	for i in range(count):
		var gap := Vector2(shown[i].x, shown[i].y).distance_to(room.to_global(Vector2.ZERO))
		covered = covered or gap + DarknessOverlay.ROOM_SPILL * 16.0 <= shown[i].z
	_check(covered, "and the rock is drawn out to its corners")
	# Nothing here saved by hand: it must still be lit tomorrow.
	Story.load_state({})
	SaveManager.load_game()
	_check(Story.rooms.has(1), "saved as it lit")
	var chunk := GameState.chunk_of(Story.room_boxes[1].get_center())
	mine._free_chunk(chunk)
	mine._generate_chunk(chunk)
	_check_eq(_room_in(mine, 1).light, 1.0, "still lit when you come back")


func test_a_shard_is_kept_and_costs_nothing() -> void:
	var main := _boot_deep_save()
	var mine := main.get_node("Mine") as Mine
	var player := main.get_node("Player") as Player
	var hud := main.get_node("HUD") as HUD
	var room := _put_in_room(main, 4)
	hud._banner_queue.clear()
	hud._banner_playing = true
	var before := [GameState.cargo.size(), Wallet.money]
	player.global_position = room.to_global(RoomArt.SHARDS[4] + Vector2(-30.0, 0.0))
	room._physics_process(0.016)
	_check(not Story.shards.has(4), "not from across the room")
	player.global_position = room.to_global(RoomArt.SHARDS[4])
	room._physics_process(0.016)
	room._physics_process(0.016)
	_check(Story.shards.has(4), "touching it takes it")
	_check_eq(hud._banner_queue, ["SHARD FOUND. 1 of 4."] as Array[String], "said once")
	_check_eq([GameState.cargo.size(), Wallet.money], before, "no cargo slot, no money")
	Story.load_state({})
	SaveManager.load_game()
	_check(Story.shards.has(4), "saved as it was taken")
	GameState.lose_run("test")
	_check(Story.shards.has(4), "a lost run keeps it")
	_check(mine.lit_room() != null or Story.rooms.has(4), "and the lamp")
	# Every shard can be reached without digging: clear air, inside its room.
	for band: int in RoomArt.SHARDS:
		var inside := Rect2(Vector2(8, 8), CrewRoom.SIZE - Vector2(16, 16))
		_check(inside.has_point(RoomArt.SHARDS[band]), "shard %d is in reach" % band)


func test_wren_gives_a_rooms_depth_and_side() -> void:
	Story.load_state({"heard": ["descent", "scanner", "band_2"]})
	Story.room_boxes = {2: Rect2i(-16, 180, 9, 5)}
	Story.track(Vector2i(0, 125))
	_check(Story.room_marks().is_empty(), "no mark before she says so")
	Story.track(Vector2i(0, 182))
	_check(not Story.has_line(), "and no hint about a room she hasn't mentioned")
	Story.track(Vector2i(0, 125))
	GameState.depth_changed.emit(125)
	_check_eq(Story.next_line(), "The pump room's at 182 m, off to your left.", "where it is")
	_check_eq(Story.room_marks(), [Vector2i(-1, 182)] as Array[Vector2i], "then the rail has it")
	_check(not Story.has_line(), "once")
	Story.track(Vector2i(0, 170))
	_check(not Story.has_line(), "nothing from ten tiles above")
	Story.track(Vector2i(0, 176))
	_check_eq(Story.next_line(), "The pump room. Off to your left.", "level with it")
	_check(not Story.has_line(), "once a run")
	Story.track(Vector2i(0, 0))
	Story.track(Vector2i(-30, 182))
	_check_eq(Story.next_line(), "The pump room. Off to your right.", "again next run")
	Story.track(Vector2i(0, 0))
	Story.track(Vector2i(-12, 182))
	_check(not Story.has_line(), "not when you're standing in it")
	Story.take_shard(2)
	Story._queue.clear()
	Story.track(Vector2i(0, 182))
	_check(not Story.has_line() and Story.room_marks().is_empty(), "done with once it's empty")
	# Straight below, above, and heading home before she got to it.
	var spots := [
		[Vector2i(-12, 130), "straight down"],
		[Vector2i(-12, 200), "right above"],
		[Vector2i(-30, 130), "your right"],
	]
	for spot: Array in spots:
		Story.load_state({"heard": ["descent", "scanner", "band_2"]})
		Story.track(spot[0])
		GameState.depth_changed.emit(spot[0].y)
		_check(Story.next_line().contains(spot[1]), spot[1])
	Story.load_state({"heard": ["descent", "scanner", "band_2"]})
	GameState.depth_changed.emit(130)
	GameState.depth_changed.emit(300)
	_check(not Story._queue.has("room_2"), "not said from another band")
	Story.load_state({"heard": ["descent", "scanner", "band_2"], "rooms": [2]})
	GameState.depth_changed.emit(130)
	_check(not Story.has_line(), "nor once you've been there")
	_check_eq(Story.room_marks().size(), 1, "though its shard still shows on the rail")
	Story.track(Vector2i(0, 182))
	_check_eq(Story.next_line(), "The pump room. Off to your left.", "and is still pointed out")
	# In before she has finished saying where it is.
	Story.load_state({"heard": ["descent", "scanner", "band_2"], "waiting": ["room_2"]})
	Story.enter_room(2)
	_check_eq(Story._queue, ["at_2"] as Array[String], "no directions once you're there")


func test_the_confession_is_whole_and_makes_sense() -> void:
	var said := func(ids: Array) -> Array:
		return ids.map(func(id: String) -> String: return StoryText.LINES[id])
	var hear := func() -> Array:
		var out := []
		while not Story._queue.is_empty():
			out.append(Story.next_line())
		return out
	# She told you they never called, so now she can own up.
	Story.load_state({"heard": ["band_1", "scanner"], "waiting": ["sold"]})
	Story.page_tiles = {11: Vector2i(-9, 300)}
	Story.track(Vector2i(0, 300))
	Story.enter_room(3)
	_hint_first(hear, said)
	# Someone who dug past Clay before the radio existed never heard the lie.
	Story.load_state({})
	Story.enter_room(3)
	_check_eq(hear.call(), said.call(["at_3", "call_late", "gate", "sol"]), "so it's told as news")
	GameState.depth_changed.emit(60)
	_check(not Story._queue.has("band_1"), "and she can't go back to the lie")
	# Leaving half way, for home: the rest is still owed, and still said.
	Story.load_state({"heard": ["band_1"]})
	Story.enter_room(3)
	Story.next_line()
	Story.next_line()
	GameState.depth_changed.emit(0)
	Story.load_state(bytes_to_var(var_to_bytes(Story.build_state())))
	_check_eq(hear.call(), said.call(["gate", "sol"]), "the rest, even after the tab closed")
	# Another room, half way: she finishes first.
	Story.load_state({"heard": ["band_1", "at_3", "call"]})
	Story.enter_room(3)
	Story.enter_room(1)
	_check_eq(hear.call(), said.call(["gate", "sol", "at_1"]), "then the other room")
	Story.load_state({"heard": ["band_1", "call"]})
	Story.enter_room(3)
	_check_eq(hear.call(), said.call(["gate", "sol"]), "no asking for a minute half way")
	# Leaving before it starts: all of it, in order, on the way back in.
	Story.load_state({"heard": ["band_1"]})
	Story.enter_room(3)
	GameState.depth_changed.emit(200)
	_check(not Story._queue.has("at_3"), "that's Pike's lift: not from up here")
	Story._queue.erase("band_2")
	Story.enter_room(3)
	_check_eq(hear.call().slice(0, 4), said.call(["at_3", "call", "gate", "sol"]), "in order, once")


func test_a_banner_waits_for_the_confession() -> void:
	var main := _boot_deep_save()
	var hud := main.get_node("HUD") as HUD
	hud._title._start()
	hud._last_hit_msec = -100000
	Story.load_state({"heard": ["band_1", "at_3"], "rooms": [3]})
	Story.page_tiles = {}
	GameState.top_up()
	hud._banner_queue.clear()
	hud._banner_playing = false
	Story.enter_room(3)
	hud._play_next_banner()
	_check(Story.heard.has("call"), "she starts")
	Story.take_shard(3)  # a banner, while she is still talking
	hud._on_banner_done()
	_check(Story.heard.has("gate"), "she goes on")
	hud._on_banner_done()
	_check(Story.heard.has("sol"), "to the end")
	_check_eq(hud._banner_queue.size(), 1, "with the shard's banner still waiting")
	hud._on_banner_done()
	_check(hud._banner_queue.is_empty(), "then it plays")
	# Unless something is trying to kill you: then the banner needn't wait.
	Story.load_state({"heard": ["band_1", "at_3", "call"]})
	Story.enter_room(3)
	hud._banner_queue.append("X")
	hud._last_hit_msec = Time.get_ticks_msec()
	hud._on_banner_done()
	_check(hud._banner_queue.is_empty() and Story.mid_confession(), "she waits, it doesn't")


func _hint_first(hear: Callable, said: Callable) -> void:
	# A page is level with the lift: it may be pointed out, but not in between.
	var heard: Array = hear.call()
	heard.erase(StoryText.NEAR % "left")
	_check_eq(heard, said.call(["at_3", "call", "gate", "sol", "sold"]), "ahead of small talk")
	Story.load_state({"heard": ["band_1", "scanner", "at_3"]})
	Story.enter_room(3)
	var first: Array = [Story.next_line(), Story.next_line(), Story.next_line()]
	_check_eq(first, said.call(["call", "gate", "sol"]), "never interrupted")
	_check_eq(Story.next_line(), StoryText.NEAR % "left", "then the page")


func test_the_fifth_shard_waits_for_junos_sum() -> void:
	for page_first: bool in [true, false]:
		Story.load_state({})
		if page_first:
			Story.find_page(14)
		for band: int in [4, 2, 1, 3]:
			_check(not Story._queue.has("five"), "not with %d shards" % Story.shard_count())
			Story.take_shard(band)
			Story.take_shard(band)
			_check(Story._queue.has("shard_%d" % Story.shard_count()), "each is remarked on")
		if not page_first:
			_check(not Story._queue.has("fifth"), "not before Juno's page")
			Story.find_page(14)
		var at := Story._queue.find("five")
		_check(at > Story._queue.find("page_14"), "after she has answered the page")
		_check_eq(Story._queue.slice(at), ["five", "fifth"] as Array[String], "then the sum")
	Story.load_state({"shards": [1, 9, "x"], "rooms": 4})
	_check_eq(Story.shard_count(), 1, "junk in a save is not a shard")
	_check(Story.rooms.is_empty(), "or a room")
