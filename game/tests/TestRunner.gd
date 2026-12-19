# gdlint: disable=max-public-methods
# (every test_* is public by design: the runner discovers them by name)
extends Node
## Headless unit tests — no plugin, no addon: run the scene, every method
## named test_* runs, failures print, the process exits 1 if any failed.
##
##   godot --headless --path game res://tests/TestRunner.tscn
##
## Runs as a scene (not `-s`) so the project's autoloads exist, which the
## save-migration and settings tests need. Excluded from the web export
## (export_presets.cfg exclude_filter). CI runs it in the build job.

## The digger sits at (5, 5); a shaft-wall cell to its right for the assist.
const WALL := Vector2i(6, 5)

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
	for n in names:
		_current = n
		call(n)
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
	for k in ["stats", "milestones", "nudges", "settings", "consumables"]:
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
