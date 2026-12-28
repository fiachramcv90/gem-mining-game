# gdlint: disable=max-public-methods
# (every test_* is public by design: the runner discovers them by name)
extends Node
## Headless unit tests — no plugin, no addon: run the scene, every method
## named test_* runs, failures print, the process exits 1 if any failed.
##
##   godot --headless --path game res://tests/TestRunner.tscn
##
## The scene's script is StoryTests.gd, which extends this one, so both files'
## tests run together.
##
## Runs as a scene (not `-s`) so the project's autoloads exist, which the
## save-migration and settings tests need. Excluded from the web export
## (export_presets.cfg exclude_filter). CI runs it in the build job.

## The digger sits at (5, 5); a shaft-wall cell to its right for the assist.
const WALL := Vector2i(6, 5)
## The master palette (spec §7) — the same list tools/art/snap.py snaps to.
const RESURRECT_64 := (
	"2e222f 3e3546 625565 966c6c ab947a 694f62 7f708a 9babb2 c7dcd0 ffffff "
	+ "6e2727 b33831 ea4f36 f57d4a ae2334 e83b3b fb6b1d f79617 f9c22b 7a3045 "
	+ "9e4539 cd683d e6904e fbb954 4c3e24 676633 a2a947 d5e04b fbff86 165a4c "
	+ "239063 1ebc73 91db69 cddf6c 313638 374e4a 547e64 92a984 b2ba90 0b5e65 "
	+ "0b8a8f 0eaf9b 30e1b9 8ff8e2 323353 484a77 4d65b4 4d9be6 8fd3ff 45293f "
	+ "6b3e75 905ea9 a884f3 eaaded 753c54 a24b6f cf657f ed8099 831c5d c32454 "
	+ "f04f78 f68181 fca790 fdcbb0"
)

const TEST_SAVE := "user://test_save.dat"

var _failures: Array[String] = []
var _current := ""
var _checks := 0


func _ready() -> void:
	var names: Array[String] = []
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			names.append(n)
	names.sort()
	# Never the player's own save: the suite may run on a machine they play on.
	SaveManager.save_path = TEST_SAVE
	var clean := SaveManager.build_envelope()
	for n in names:
		_current = n
		await call(n)  # most are plain functions; a few wait for a frame
		_tidy(clean)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(TEST_SAVE)
	var status := "PASS" if _failures.is_empty() else "FAIL"
	print(
		(
			"tests: %s — %d tests, %d checks, %d failures"
			% [status, names.size(), _checks, _failures.size()]
		)
	)
	for f in _failures:
		print("  FAILED ", f)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _tidy(clean: Dictionary) -> void:
	## After every test, here rather than in the test: a script error aborts
	## a test before its own last lines.
	for child in get_children():
		child.free()
	get_tree().paused = false
	Juice._pool.clear()
	SaveManager.apply_envelope(clean.duplicate(true))
	Leaderboard.scores_dirty = false
	Story.page_tiles = {}
	Story.room_boxes = {}


func _check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures.append("%s: %s" % [_current, what])


func _check_eq(got: Variant, want: Variant, what: String) -> void:
	_check(got == want, "%s (got %s, want %s)" % [what, str(got), str(want)])


# --- drill targeting (Player.pick_drill_target) ---------------------------------


func _pick(
	intent: Vector2,
	solid: Array,
	current := Player.NO_CELL,
	cdir := Vector2i.ZERO,
	wall_right := true
) -> Array:
	# `solid` = drillable rock; WALL = solid but undrillable (shaft wall).
	var drillable := func(c: Vector2i) -> bool: return solid.has(c)
	var wall := WALL if wall_right else Player.NO_CELL
	var blocked := func(c: Vector2i) -> bool: return solid.has(c) or c == wall
	return Player.pick_drill_target(
		Vector2i(5, 5), intent, current, cdir, cos(deg_to_rad(60.0)), 0.3, drillable, blocked
	)


func test_drill_dominant_axis() -> void:
	var all := [Vector2i(5, 6), Vector2i(6, 5), Vector2i(4, 5), Vector2i(5, 4)]
	_check_eq(_pick(Vector2(0, 1), all)[0], Vector2i(5, 6), "straight down digs below")
	_check_eq(_pick(Vector2(0.9, 0.3), all)[0], Vector2i(6, 5), "mostly right digs right")
	_check_eq(_pick(Vector2(-0.2, -0.9), all)[0], Vector2i(5, 4), "mostly up digs above")


func test_drill_lock_holds_near_diagonal() -> void:
	# Drilling down; the thumb drifts to slightly-more-right-than-down. The
	# old rule flipped to the right cell (and restarted the drill).
	var all := [Vector2i(5, 6), Vector2i(6, 5)]
	var r := _pick(Vector2(0.75, 0.66), all, Vector2i(5, 6), Vector2i(0, 1))
	_check_eq(r[0], Vector2i(5, 6), "lock keeps the cell below inside the cone")
	_check_eq(r[1], Vector2i(0, 1), "lock keeps the axis")


func test_drill_lock_releases_outside_cone() -> void:
	var all := [Vector2i(5, 6), Vector2i(6, 5)]
	var r := _pick(Vector2(1, 0.2), all, Vector2i(5, 6), Vector2i(0, 1))
	_check_eq(r[0], Vector2i(6, 5), "pushing well past the cone retargets")


func test_drill_lock_tolerates_one_column_offset() -> void:
	# The digger's centre crossed into the next column while the snap pulls
	# it back over the target: the target is still in front.
	var all := [Vector2i(4, 6)]
	var r := _pick(Vector2(0, 1), all, Vector2i(4, 6), Vector2i(0, 1))
	_check_eq(r[0], Vector2i(4, 6), "target one column off stays locked")


func test_drill_lock_drops_dug_target() -> void:
	var r := _pick(Vector2(0, 1), [Vector2i(5, 6)], Vector2i(4, 6), Vector2i(0, 1))
	_check_eq(r[0], Vector2i(5, 6), "a target that is no longer solid is dropped")


func test_drill_assist_uses_minor_axis() -> void:
	# Pushing mostly right into the shaft wall while leaning down onto rock.
	var r := _pick(Vector2(0.8, 0.5), [Vector2i(5, 6)])
	_check_eq(r[0], Vector2i(5, 6), "blocked by the wall: assist drills below")
	var weak := _pick(Vector2(0.95, 0.2), [Vector2i(5, 6)])
	_check_eq(weak[0], Player.NO_CELL, "a faint lean does not trigger the assist")


func test_drill_assist_never_snags_flight() -> void:
	# Flying right along a tunnel floor (open air ahead), thumb a bit low:
	# must stay flight, not catch on the floor.
	var r := _pick(Vector2(0.8, 0.5), [Vector2i(5, 6)], Player.NO_CELL, Vector2i.ZERO, false)
	_check_eq(r[0], Player.NO_CELL, "open air ahead: no assist")


func test_drill_nothing_solid() -> void:
	_check_eq(_pick(Vector2(0, 1), [])[0], Player.NO_CELL, "open air: no target")


func test_drill_lock_sideways_needs_same_row() -> void:
	# Drilling right, then the digger falls a row: nothing snaps it back up,
	# so the stale target (now diagonal-above) must be dropped.
	var all := [Vector2i(6, 4), Vector2i(6, 5)]
	var r := _pick(Vector2(1, 0.1), all, Vector2i(6, 4), Vector2i(1, 0))
	_check_eq(r[0], Vector2i(6, 5), "a row change retargets to the cell beside")


# --- column snap (Player.aligned_velocity) ---------------------------------------


func test_align_never_touches_vertical_velocity() -> void:
	# Review of PR #83: drilling sideways used to clamp velocity.y, stopping
	# a fall mid-air and skipping fall damage. It must leave vel untouched.
	var falling := Vector2(10, 144.7)
	var got := Player.aligned_velocity(
		falling, Vector2(100, 90), Vector2i(7, 5), Vector2i(1, 0), 16.0, 10.0, 60.0
	)
	_check_eq(got, falling, "sideways drilling: velocity unchanged")


func test_align_snaps_column_when_drilling_down() -> void:
	# Column 6 centre = 104; digger at x 100 -> +4 px * gain 10 = +40 px/s.
	var got := Player.aligned_velocity(
		Vector2(-80, 50), Vector2(100, 90), Vector2i(6, 6), Vector2i(0, 1), 16.0, 10.0, 60.0
	)
	_check(is_equal_approx(got.x, 40.0), "x eases toward the column (got %s)" % str(got))
	_check_eq(got.y, 50.0, "y untouched")
	var far := Player.aligned_velocity(
		Vector2.ZERO, Vector2(80, 90), Vector2i(6, 6), Vector2i(0, 1), 16.0, 10.0, 60.0
	)
	_check_eq(far.x, 60.0, "correction capped at max speed")


# --- hit-stop (Juice) --------------------------------------------------------------


func test_hitstop_always_restores_time_scale() -> void:
	Juice.hitstop(0.001)
	_check(Engine.time_scale < 1.0, "hit-stop slows time")
	OS.delay_msec(5)
	Juice._tick_hitstop()
	_check_eq(Engine.time_scale, 1.0, "time scale restored once the stop ends")
	Juice.hitstop(0.0)
	_check_eq(Engine.time_scale, 1.0, "a zero-length stop does nothing")


# --- camera lead (LeadCamera, pure parts) ---------------------------------------


func test_camera_lead_follows_and_clamps() -> void:
	var m := Vector2(20, 52)
	var cases := [
		[Vector2.ZERO, false, Vector2.ZERO, "still: no lead"],
		[Vector2(0, 100), false, Vector2(0, 30), "descending leads down"],
		[Vector2(500, -500), false, Vector2(20, -52), "clamped to lead_max"],
		[Vector2.ZERO, true, Vector2(0, 28), "drilling down adds the bias"],
	]
	for c in cases:
		var got := LeadCamera.lead_for(c[0], c[1], 0.3, m, 28.0)
		_check(got.is_equal_approx(c[2]), "%s (got %s)" % [c[3], str(got)])


func test_camera_zoom_curve() -> void:
	_check_eq(LeadCamera.zoom_for(0.0, 3.0, 2.75, 150.0), 3.0, "rest zoom when still")
	_check_eq(LeadCamera.zoom_for(300.0, 3.0, 2.75, 150.0), 2.75, "fast zoom at speed")
	_check(is_equal_approx(LeadCamera.zoom_for(75.0, 3.0, 2.75, 150.0), 2.875), "halfway")


# --- input bindings ---------------------------------------------------------------


func test_input_actions_registered_once() -> void:
	InputSetup.ensure()
	InputSetup.ensure()
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		_check(InputMap.has_action(a), "%s exists" % a)
		# 2 keys (WASD + arrow) + d-pad + stick axis; a second ensure adds none.
		_check_eq(InputMap.action_get_events(a).size(), 4, "%s event count" % a)


# --- settings (EP2 stick mode, defensive load) -----------------------------------


func test_settings_stick_mode_loads_defensively() -> void:
	var was_motion := Settings.motion_mode
	var was_stick := Settings.stick_fixed
	Settings.load_state({})
	_check_eq(Settings.stick_fixed, false, "missing key -> floating")
	Settings.load_state({"stick_fixed": true})
	_check_eq(Settings.stick_fixed, true, "saved true -> fixed")
	Settings.load_state({"stick_fixed": "yes"})
	_check_eq(Settings.stick_fixed, false, "mistyped -> floating")
	Settings.load_state({"motion_mode": was_motion, "stick_fixed": was_stick})


# --- save migration chain (spec §13: pure, add-keys-only) ------------------------


func test_migrate_v1_to_current() -> void:
	var v1 := {
		"save_version": 1,
		"world_seed": 1234,
		"world": {"dug": {}, "collected": PackedInt32Array()},
		"wallet": 50,
		"upgrades": {"drill": 1, "fuel": 0, "cargo": 0, "hull": 0, "light": 0, "hoist": false},
	}
	var out: Dictionary = SaveManager._migrate(v1)
	_check_eq(int(out.get("save_version", 0)), SaveManager.SAVE_VERSION, "reaches current")
	_check_eq(out.get("world_seed"), 1234, "seed untouched")
	_check_eq(out.get("wallet"), 50, "wallet untouched")
	for k in ["stats", "milestones", "nudges", "settings", "consumables", "story"]:
		_check(out.get(k) is Dictionary, "%s added" % k)
	_check(out.has("run"), "run key present")
	_check_eq(out.get("best_haul"), 0, "best_haul starts at 0")
	_check(not str(out.get("device_id", "")).is_empty(), "device_id minted")
	_check(str(out.get("nickname", "")).begins_with("Prospector-"), "default nickname")


func test_migrate_current_is_identity() -> void:
	var cur := {"save_version": SaveManager.SAVE_VERSION, "world_seed": 7, "wallet": 3}
	var out: Dictionary = SaveManager._migrate(cur.duplicate(true))
	_check_eq(out, cur, "a current save passes through unchanged")


func test_migrate_unknown_version_is_corrupt() -> void:
	_check_eq(SaveManager._migrate({"save_version": 0, "world_seed": 1}), {}, "v0 -> corrupt")


# --- EP2 phase 3: the headlamp ------------------------------------------------------


func test_headlamp_turn_eases_and_stays_unit() -> void:
	var down := Vector2(0, 1)
	_check_eq(
		DarknessOverlay.turn_toward(down, Vector2.ZERO, 9.0, 0.1), down, "zero target keeps facing"
	)
	var step := DarknessOverlay.turn_toward(down, Vector2(1, 0), 9.0, 1.0 / 60.0)
	_check(step.x > 0.0 and step.y > step.x, "one frame turns partway (%s)" % str(step))
	_check(is_equal_approx(step.length(), 1.0), "result is unit length")
	var settled := DarknessOverlay.turn_toward(down, Vector2(3, 0), 9.0, 5.0)
	_check(settled.distance_to(Vector2(1, 0)) < 0.01, "long dt settles on the target")
	var flip := DarknessOverlay.turn_toward(down, Vector2(0, -1), 9.0, 0.1)
	_check(flip.distance_to(down) > 0.05, "a 180° flip still turns")


# --- EP2 phase 4: the instrument cluster ---------------------------------------------


func test_readout_home_line() -> void:
	_check_eq(Readout.home_frac(0, 80.0, 0.7, 1.0), 0.0, "no home line at the surface")
	_check(is_equal_approx(Readout.home_frac(40, 80.0, 0.7, 1.0), 0.35), "40 tiles × 0.7 / 80")
	_check(is_equal_approx(Readout.home_frac(40, 80.0, 0.7, 0.5), 0.175), "the hoist halves it")
	_check_eq(Readout.home_frac(500, 80.0, 0.7, 1.0), 1.0, "a climb past the tank pins to the end")


func test_readout_fuel_segments() -> void:
	_check_eq(Readout.lit_segments(0.0, 20), 0, "empty is empty")
	_check_eq(Readout.lit_segments(0.001, 20), 1, "any fuel lights a segment")
	_check_eq(Readout.lit_segments(0.5, 20), 10, "half")
	_check_eq(Readout.lit_segments(1.0, 20), 20, "full")


func test_readout_hull_plates() -> void:
	var fills := Readout.plate_fills(100.0, 100.0, 5)
	_check_eq(Array(fills), [1.0, 1.0, 1.0, 1.0, 1.0], "full hull, five full plates")
	fills = Readout.plate_fills(50.0, 100.0, 5)
	_check(is_equal_approx(fills[2], 0.5) and fills[3] == 0.0, "half hull: 2.5 plates")
	_check_eq(Array(Readout.plate_fills(0.0, 100.0, 5)), [0.0, 0.0, 0.0, 0.0, 0.0], "no hull")


func test_readout_pip_grid_fits_every_cargo_tier() -> void:
	var w := Readout.pip_width()
	var g := Readout.pip_grid(12, w)
	_check_eq([g["size"], g["rows"]], [Readout.PIP_MAX, 1], "12 slots: one row of full-size pips")
	for slots in [20, 32, 50, 75]:
		g = Readout.pip_grid(slots, w)
		var width := int(g["per_row"]) * (float(g["size"]) + Readout.PIP_GAP) - Readout.PIP_GAP
		_check(int(g["rows"]) <= Readout.PIP_ROWS_MAX, "%d slots fit the rows" % slots)
		_check(width <= w and int(g["per_row"]) * int(g["rows"]) >= slots, "%d slots fit" % slots)


func test_readout_depth_rail_and_bands() -> void:
	var edges := PackedInt32Array([0, 40, 120, 260, 450, 700])
	_check_eq(Readout.band_index(0, edges), 0, "surface is topsoil")
	_check_eq(Readout.band_index(40, edges), 1, "an edge belongs to the band below")
	_check_eq(Readout.band_index(312, edges), 3, "312 m is granite")
	_check_eq(Readout.band_index(9999, edges), 4, "past the bottom stays bedrock")
	_check(is_equal_approx(Readout.rail_frac(350, 700), 0.5), "rail halfway")
	_check_eq(Readout.rail_frac(900, 700), 1.0, "rail pins at the bottom")


func test_readout_money_text() -> void:
	_check_eq(Readout.money_text(0), "$0", "zero")
	_check_eq(Readout.money_text(999), "$999", "no separator under 1000")
	_check_eq(Readout.money_text(1240), "$1,240", "thousands")
	_check_eq(Readout.money_text(1234567), "$1,234,567", "millions")
	_check_eq(Readout.money_text(-5), "-$5", "negative")


func test_ui_strings_only_use_glyphs_the_font_has() -> void:
	# Pixelify Sans has no arrows or stars, and the engine font is not
	# reachable as a fallback once it is the project font: a missing glyph
	# draws as a box on the web. Scan every quoted string in scripts and
	# scenes, whole lines (comments too: a false alarm beats a miss).
	var font := load("res://fonts/PixelifySans.ttf") as Font
	var missing := {}
	var quoted := RegEx.create_from_string('"((?:[^"\\\\]|\\\\.)*)"')
	for path in _text_files("res://"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			for m in quoted.search_all(line):
				for ch in m.get_string(1):
					if ch.unicode_at(0) > 127 and not font.has_char(ch.unicode_at(0)):
						missing[ch] = path
	_check(missing.is_empty(), "every UI glyph is in Pixelify Sans (missing: %s)" % str(missing))


func _text_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in ["gd", "tscn", "tres"]:
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "addons":
			out.append_array(_text_files(dir.path_join(d)))
	return out


# --- world art (EP2 phase 2) ------------------------------------------------------


func test_terrain_map_wraps_and_uploads_once() -> void:
	var map := TerrainMap.new(Mine.WALL_COLUMN)
	_check_eq(map.column_at(Vector2i(3, 3)), Mine.WALL_COLUMN, "unwritten tiles read as wall")
	map.put(Vector2i(-1, -1), 7)
	_check_eq(map.column_at(Vector2i(-1, -1)), 7, "negative tiles wrap")
	_check_eq(
		map.column_at(Vector2i(TerrainMap.SIZE - 1, TerrainMap.SIZE - 1)), 7, "same wrapped slot"
	)
	_check(map.flush(), "a changed tile uploads")
	_check(not map.flush(), "nothing changed: no upload")
	map.put(Vector2i(-1, -1), 7)
	_check(not map.flush(), "writing the same value is not a change")


func test_terrain_map_covers_the_resident_window() -> void:
	# Two resident tiles must never share a slot, or edges would lie. The
	# widest window: the view (at the fastest zoom-out) plus the margin ring.
	var cfg := GameState.world
	var view := Vector2(440.0, 880.0) / 2.75
	var chunk_px := float(cfg.chunk_size * cfg.tile_px)
	var chunks := int(ceil(maxf(view.x, view.y) / chunk_px)) + 1 + 2 * cfg.resident_margin
	_check(chunks * cfg.chunk_size <= TerrainMap.SIZE, "%d chunks fit the map" % chunks)


func test_every_way_of_opening_a_tile_updates_the_shader_map() -> void:
	var mine := _test_mine()

	# Cracked rock over plain rock, so the cave-in has something to drop.
	var undermined := Vector2i.ZERO
	var chunk := Vector2i.ZERO
	for cy in range(9, 20):
		chunk = Vector2i(0, cy)
		mine._generate_chunk(chunk)
		undermined = _find(mine, chunk, Worldgen.Kind.UNSTABLE, Vector2i.DOWN)
		if undermined != Vector2i.MAX:
			break
	_check(undermined != Vector2i.MAX, "the test mine has a cave-in to trigger")
	_check_map_agrees(mine, chunk, "a generated chunk")
	_check(mine.terrain.flush(), "a generated chunk uploads")

	mine.dig(undermined + Vector2i.DOWN)
	_check(not mine.is_solid(undermined + Vector2i.DOWN), "dig opened its tile")
	_check(not mine.is_solid(undermined), "the cave-in opened the tile above")
	_check_map_agrees(mine, chunk, "dig and cave-in")

	var blasted := _find(mine, chunk, Worldgen.Kind.ROCK)
	mine._blast_tile(blasted)
	_check(not mine.is_solid(blasted), "the blast opened its tile")
	_check_map_agrees(mine, chunk, "blast")

	var tunnelled := _find(mine, chunk, Worldgen.Kind.ROCK)
	mine._prize_tiles[tunnelled] = true
	_check(mine.tunnel_clear(tunnelled), "the scout opened its tile")
	_check(not mine._prize_tiles.has(tunnelled), "an opened tile keeps no prize glint")
	_check_map_agrees(mine, chunk, "tunnel")

	# Uploaded as the frame is drawn, so tools and a pausing death both count.
	_check(
		RenderingServer.frame_pre_draw.is_connected(mine.terrain.flush),
		"changes upload before every draw"
	)

	# Leaving and coming back rebuilds the same map from the deltas.
	mine._free_chunk(chunk)
	mine._generate_chunk(chunk)
	_check_map_agrees(mine, chunk, "a revisited chunk")


func _test_mine() -> Mine:
	var mine := preload("res://scenes/Mine.tscn").instantiate() as Mine
	add_child(mine)
	mine.setup(Worldgen.new(GameState.world, GameState.hazards, 1234))
	return mine


func _find(mine: Mine, chunk: Vector2i, kind: int, over := Vector2i.ZERO) -> Vector2i:
	## First tile of a kind in the chunk; with `over`, one whose neighbour
	## that way is plain rock. Vector2i.MAX if there is none.
	var cs := GameState.world.chunk_size
	for y in range(cs - 1):
		for x in range(cs):
			var tile := chunk * cs + Vector2i(x, y)
			if Worldgen.kind_of(mine.code_at(tile)) != kind:
				continue
			var next := Worldgen.kind_of(mine.code_at(tile + over))
			if over == Vector2i.ZERO or next == Worldgen.Kind.ROCK:
				return tile
	return Vector2i.MAX


func _check_map_agrees(mine: Mine, chunk: Vector2i, what: String) -> void:
	var cs := GameState.world.chunk_size
	var wrong := 0
	for y in range(cs):
		for x in range(cs):
			var tile := chunk * cs + Vector2i(x, y)
			var want := TerrainMap.AIR
			if mine.is_solid(tile):
				want = mine._atlas_for_code(mine.code_at(tile)).x
			wrong += int(mine.terrain.column_at(tile) != want)
	_check_eq(wrong, 0, "%s: tiles the shaders see wrongly" % what)


func test_terrain_shaders_compile_and_match_the_code() -> void:
	# A shader that fails to compile only logs, and has no uniforms.
	for file: String in ["rock", "backwall", "darkness"]:
		var shader := load("res://shaders/%s.gdshader" % file) as Shader
		_check(not shader.get_shader_uniform_list().is_empty(), "%s.gdshader compiles" % file)
	# The numbers the shaders and the scripts each have to spell out.
	var inc := FileAccess.get_file_as_string("res://shaders/terrain.gdshaderinc")
	for line: String in [
		"const int AIR = %d;" % TerrainMap.AIR,
		"const int WALL = %d;" % Mine.WALL_COLUMN,
		"const int LAVA = %d;" % Mine.LAVA_COLUMN,
		"texelFetch(tile_map, t & ivec2(%d), 0)" % TerrainMap.MASK,
		"texelFetch(noise_tex, w & ivec2(%d), 0)" % (TerrainMap.NOISE_SIZE - 1),
		(
			"uniform vec3 reveals[%d];"
			% (DarknessOverlay.MAX_LAVA_GLOWS + DarknessOverlay.MAX_FLARES + 1)
		),
	]:
		_check(inc.contains(line), "terrain.gdshaderinc has: %s" % line)


func _boot_deep_save() -> Node:
	## The whole scene, booted from a save made deep down with every upgrade
	## and a tool equipped.
	var saved := SaveManager.build_envelope()
	saved["world_seed"] = 1234
	saved["upgrades"] = {"drill": 4, "fuel": 4, "cargo": 4, "hull": 4, "light": 3}
	saved["run"] = {"pos_x": 8.0, "pos_y": 4808.0, "fuel": 50.0, "hull": 50.0, "cargo": []}
	saved["consumables"] = {
		"unlocked": {"dynamite": true}, "stock": {"dynamite": 2}, "loadout": ["dynamite"]
	}
	saved["nudges"] = {}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_buffer(var_to_bytes(saved))
	f.close()
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	return main


func test_a_reloaded_game_opens_right() -> void:
	var main := _boot_deep_save()
	var player := main.get_node("Player") as Player
	_check_eq(Upgrades.levels["drill"], 4, "the save loaded")
	_check(GameState.depth > 0, "the run resumed at depth")
	_check(Loadout.has_equipped_gear(), "with gear equipped")
	for front: bool in [false, true]:
		var shown := player._body_front if front else player._body_side
		_check(
			shown.get_image().get_data() == RobotArt.body_image(front, Upgrades.levels).get_data(),
			"the robot wears its upgrades after a load (front: %s)" % front
		)
	_check(
		Upgrades.upgrades_changed.is_connected(player.rebuild_art), "buying an upgrade repaints it"
	)

	# Behind the title: gear hidden, its one-shot nudge unspent, and the
	# darkness and backwall still running although the tree is paused (§6).
	var hud := main.get_node("HUD") as HUD
	_check(hud.on_title() and get_tree().paused, "the title is up")
	hud._process(0.0)
	hud._consumables_hud._process(0.0)
	_check(not hud._consumables_hud.visible, "gear slots stay off the title")
	_check(not Nudges.hud_gear_shown, "the gear nudge waits for the run")
	for path: String in ["DarknessLayer/Darkness", "BackwallLayer/Backwall"]:
		_check(main.get_node(path).can_process(), "%s runs behind the title" % path)


func test_shaders_never_skip_what_the_darkness_shows() -> void:
	# The terrain shaders skip pixels they are told the overlay covers. Every
	# circle the overlay opens (lamp, lava, flare) must be inside a circle the
	# shaders draw, or a hazard could go missing (§6).
	var main := _boot_deep_save()
	var darkness := main.get_node("DarknessLayer/Darkness") as DarknessOverlay
	var mine := main.get_node("Mine") as Mine
	var at := (main.get_node("Player") as Player).global_position
	mine._chunk_lava = {GameState.chunk_of(Vector2i(0, 300)): [at + Vector2(40.0, 60.0)]}
	darkness.add_flare(at + Vector2(-50.0, 90.0), 5.0, 10.0)
	darkness._process(0.0)

	var overlay := darkness.material as ShaderMaterial
	var origin: Vector2 = overlay.get_shader_parameter("world_origin")
	var px: float = overlay.get_shader_parameter("world_px")
	var opened: Array[Vector3] = []
	for kind: String in ["lava", "flare"]:
		var count: int = overlay.get_shader_parameter(kind + "_count")
		_check_eq(count, 1, "the overlay opens the %s" % kind)
		var centres: PackedVector2Array = overlay.get_shader_parameter(kind + "_pos")
		var radius: Variant = overlay.get_shader_parameter(kind + "_radius")
		var r: float = radius[0] if radius is PackedFloat32Array else radius
		var world := (centres[0] - origin) / px
		opened.append(Vector3(world.x, world.y, r / px))
	var lit: float = overlay.get_shader_parameter("lit_radius") / px

	_check_eq(mine.terrain_materials.size(), 2, "rock and backwall both hear about it")
	for mat in mine.terrain_materials:
		var shared: Variant = mat.get_shader_parameter("lamp")
		_check(shared is Vector3, "the lit area reaches the shader")
		if not shared is Vector3:
			continue
		var lamp: Vector3 = shared
		_check(Vector2(lamp.x, lamp.y).distance_to(at) < 0.5, "the lamp is on the digger")
		_check(lamp.z >= lit, "the whole lit disc is drawn")
		_check(lamp.z < lit * 2.0, "and the far dark is skipped")
		var reveals: PackedVector3Array = mat.get_shader_parameter("reveals")
		var drawn: int = mat.get_shader_parameter("reveal_count")
		for hole in opened:
			var covered := false
			for i in range(drawn):
				var gap := Vector2(reveals[i].x - hole.x, reveals[i].y - hole.y).length()
				covered = covered or gap + hole.z <= reveals[i].z + 0.01
			_check(covered, "a glow at %s is drawn" % hole)


func test_every_gem_tier_has_its_own_silhouette() -> void:
	var seen := {}
	for tier in range(1, Worldgen.PRIZE_TIER + 1):
		var rows: Array = TileArt.GEMS[tier - 1]
		var shape := ""
		for row: String in rows:
			for ch in row:
				shape += "." if ch == "." else "#"
			shape += "/"
		_check(not seen.has(shape), "tier %d has its own shape" % tier)
		seen[shape] = true
		var size := TileArt.rows_size(rows)
		_check(size.x <= TileArt.PX and size.y <= TileArt.PX, "tier %d fits its tile" % tier)


func test_painted_sprites_stay_on_the_palette() -> void:
	var img := Image.create(24 * TileArt.PX, TileArt.PX, false, Image.FORMAT_RGBA8)
	for tier in range(1, Worldgen.PRIZE_TIER + 1):
		TileArt.paint_gem(img, 9 + tier, tier)
	TileArt.paint_gas(img, 17)
	TileArt.paint_unstable(img, 21, 3)
	var maxed := {"drill": 4, "fuel": 4, "cargo": 4, "hull": 4, "light": 3}
	var images: Array[Image] = [
		img,
		RobotArt.body_image(false, maxed),
		RobotArt.body_image(true, maxed),
		RobotArt.bit_image(4, 0),
		OutpostArt.bake().get_image(),
		TileArt.falling_rock_texture(3).get_image(),
		StoryArt.wren().get_image(),
		StoryArt.page().get_image(),
	]
	var stray := {}
	for i in range(images.size()):
		for y in range(images[i].get_height()):
			for x in range(images[i].get_width()):
				var c := images[i].get_pixel(x, y)
				if c.a > 0.0 and not RESURRECT_64.contains(c.to_html(false)):
					stray[c.to_html(false)] = i
	_check(stray.is_empty(), "every painted pixel is a Resurrect-64 swatch (stray: %s)" % stray)


func test_upgrades_show_on_the_robot() -> void:
	var base := {"drill": 0, "fuel": 0, "cargo": 0, "hull": 0, "light": 0}
	for front: bool in [false, true]:
		for track: String in ["fuel", "cargo", "hull", "light"]:
			var before := RobotArt.body_image(front, base).get_data()
			for level in range(1, Upgrades.max_level(track) + 1):
				var levels := base.duplicate()
				levels[track] = level
				var after := RobotArt.body_image(front, levels).get_data()
				_check(
					after != before,
					"%s level %d looks different (front: %s)" % [track, level, front]
				)
				before = after
	var bits := {}
	for level in range(5):
		bits[RobotArt.bit_image(level, 0).get_data()] = true
	_check_eq(bits.size(), 5, "a different bit for every drill level")
