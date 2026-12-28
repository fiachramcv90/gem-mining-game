class_name Readout
extends Control
## The in-run instrument cluster (EP2 phase 4) — the three pressures of
## spec §1 on one plate, top-left (the EP1 gear slots own the top-right):
##
## - FUEL: a segmented gauge with the HOME LINE — the fuel the climb home
##   costs from this depth (the same estimate the §9 round-trip pulse
##   uses). The pulse itself is unchanged: the gauge flashes danger/gold
##   when what's left nears that cost.
## - HULL: a row of plates, each a fifth of capacity; a part-spent plate
##   shows its fill, and the plates go red near the end.
## - CARGO: one pip per slot, filled with the colour of the gem in it.
## - MONEY: the banked wallet, gold on the plate.
##
## Plus the DEPTH RAIL down the right edge: the mine's bands to scale in
## their mid tones, a gold marker with the depth in metres and the band
## name. Every piece of text sits on a plate (feedback: gold on sky was
## illegible). Drawn with plain draw calls every frame — no nodes per pip.
## The layout maths are pure statics so the tests can pin them.

const PLATE_POS := Vector2(10.0, 10.0)
const PLATE_W := 320.0
const PAD := 10.0
const LABEL_W := 40.0
const FUEL_SEGMENTS := 20
const HULL_PLATES := 5
const PIP_MAX := 10.0
const PIP_MIN := 4.0
const PIP_GAP := 2.0
const PIP_ROWS_MAX := 3
const RAIL_TOP := 212.0
const RAIL_H := 440.0
const RAIL_W := 22.0
const RAIL_RIGHT := 10.0
const BAND_NAMES := ["TOPSOIL", "CLAY", "SANDSTONE", "GRANITE", "BEDROCK"]
const SHADOW := Color(0.106, 0.078, 0.125, 0.6)

var _font: Font
var _bold: FontVariation


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_bold = FontVariation.new()
	_bold.base_font = _font
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	_bold.variation_opentype = {wght: 700}


func _process(_delta: float) -> void:
	queue_redraw()


# --- pure layout maths (unit-tested) -------------------------------------------


static func home_frac(depth: int, fuel_cap: float, per_tile: float, ascent_factor: float) -> float:
	## Where the home line sits on the gauge: the estimated climb-home fuel
	## as a fraction of capacity (spec §9's round-trip estimate). 0 at the
	## surface; clamped so a cost beyond the tank pins the line to the end.
	if depth <= 0 or fuel_cap <= 0.0:
		return 0.0
	return clampf(float(depth) * per_tile * ascent_factor / fuel_cap, 0.0, 1.0)


static func lit_segments(frac: float, segments: int) -> int:
	## Segments shown lit for a fill fraction. Any fuel at all lights one
	## segment — an empty-looking gauge must mean empty.
	if frac <= 0.0:
		return 0
	return clampi(ceili(frac * segments - 0.001), 1, segments)


static func plate_fills(hull: float, cap: float, plates: int) -> PackedFloat32Array:
	## Each plate's fill in [0, 1]: the hull split evenly across the plates,
	## filled left to right.
	var out := PackedFloat32Array()
	out.resize(plates)
	if cap <= 0.0 or plates <= 0:
		return out
	var per := cap / float(plates)
	for i in range(plates):
		out[i] = clampf((hull - per * i) / per, 0.0, 1.0)
	return out


static func pip_width() -> float:
	## The width the cargo pips get on the plate (right of the row labels).
	return PLATE_W - PAD * 2.0 - LABEL_W


static func pip_grid(slots: int, width: float) -> Dictionary:
	## Fit `slots` cargo pips into `width`: the biggest pip size (PIP_MAX
	## down to PIP_MIN) whose grid needs at most PIP_ROWS_MAX rows.
	## Returns {size, per_row, rows}.
	var n := maxi(slots, 1)
	var size := PIP_MAX
	while true:
		var per_row := maxi(1, int((width + PIP_GAP) / (size + PIP_GAP)))
		var rows := ceili(float(n) / float(per_row))
		if rows <= PIP_ROWS_MAX or size <= PIP_MIN:
			return {"size": size, "per_row": per_row, "rows": rows}
		size -= 1.0
	return {}


static func rail_frac(depth: int, bottom: int) -> float:
	## The marker's position down the rail: 0 at the surface, 1 at the
	## designed bottom (deeper pins to the end).
	if bottom <= 0:
		return 0.0
	return clampf(float(depth) / float(bottom), 0.0, 1.0)


static func band_index(depth: int, edges: PackedInt32Array) -> int:
	## Which band a depth sits in, by the worldgen band edges
	## ([0, 40, 120, ...]); the last band holds everything past its edge.
	var bands := edges.size() - 1
	for i in range(bands):
		if depth < edges[i + 1]:
			return i
	return maxi(bands - 1, 0)


static func money_text(value: int) -> String:
	## "$1,240": thousands separated so a big wallet reads at a glance.
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-$" if value < 0 else "$") + digits + out


# --- drawing --------------------------------------------------------------------


func _draw() -> void:
	var eco := GameState.economy
	var fuel_cap := float(Upgrades.fuel_capacity())
	var slots := Upgrades.cargo_slots()
	var pips := pip_grid(slots, pip_width())
	var pip_h := float(pips["rows"]) * (float(pips["size"]) + PIP_GAP) - PIP_GAP
	var plate_h := PAD + 16.0 + 14.0 + 12.0 + 12.0 + pip_h + PAD
	var origin := PLATE_POS
	_plate(Rect2(origin, Vector2(PLATE_W, plate_h)))

	var x0 := origin.x + PAD
	var y := origin.y + PAD

	# Row 1: FUEL gauge + home line, money on the right.
	var money := money_text(Wallet.money)
	var money_w := _bold.get_string_size(money, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_label(Vector2(x0, y + 12.0), "FUEL", Palette.DIGGER_METAL)
	var gauge := Rect2(
		Vector2(x0 + LABEL_W, y), Vector2(PLATE_W - PAD * 3.0 - LABEL_W - money_w, 16.0)
	)
	var home := home_frac(
		GameState.depth, fuel_cap, eco.fuel_ascent_per_tile, Upgrades.ascent_factor()
	)
	_fuel_gauge(gauge, GameState.fuel / fuel_cap, home)
	draw_string(
		_bold,
		Vector2(origin.x + PLATE_W - PAD - money_w, y + 15.0),
		money,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		20,
		Palette.UI_GOLD
	)

	# Row 2: HULL plates, CARGO count on the right.
	y += 16.0 + 14.0
	_label(Vector2(x0, y + 10.0), "HULL", Palette.DIGGER_METAL)
	_hull_plates(Vector2(x0 + LABEL_W, y), GameState.hull, float(Upgrades.hull_capacity()))
	var full := GameState.cargo.size() >= slots
	var cargo_text := "HOLD FULL" if full else "CARGO %d/%d" % [GameState.cargo.size(), slots]
	var cargo_w := _font.get_string_size(cargo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(
		_font,
		Vector2(origin.x + PLATE_W - PAD - cargo_w, y + 10.0),
		cargo_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		12,
		Palette.UI_GOLD if full else Palette.UI_TEXT
	)

	# Row 3: the cargo pips, gem-coloured.
	y += 12.0 + 12.0
	_cargo_pips(Vector2(x0 + LABEL_W, y), slots, pips)

	_depth_rail()


func _plate(rect: Rect2) -> void:
	draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), SHADOW, true)
	draw_rect(rect, Color(Palette.DARK_TINT, 0.92), true)
	draw_rect(rect, Palette.UI_PANEL_BORDER, false, 2.0)
	draw_rect(rect.grow(-2.0), Palette.DARK_TINT, false, 2.0)


func _label(pos: Vector2, text: String, color: Color) -> void:
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)


func _fuel_gauge(rect: Rect2, frac: float, home: float) -> void:
	draw_rect(rect, Palette.DARK_TINT, true)
	draw_rect(rect, Palette.UI_BUTTON_BG, false, 2.0)
	var lit := lit_segments(frac, FUEL_SEGMENTS)
	var color := Palette.UI_FUEL
	var shine := Palette.SKY_LOW
	if roundtrip_pulse_active():
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		color = Palette.UI_DANGER.lerp(Palette.PRIZE_DEEP, pulse)
		shine = color.lightened(0.3)
	var inner := rect.grow(-3.0)
	var seg_w := (inner.size.x - (FUEL_SEGMENTS - 1) * 2.0) / FUEL_SEGMENTS
	for i in range(lit):
		var seg := Rect2(
			inner.position + Vector2(i * (seg_w + 2.0), 0.0), Vector2(seg_w, inner.size.y)
		)
		draw_rect(seg, color, true)
		draw_rect(Rect2(seg.position, Vector2(seg_w, 2.0)), shine, true)
	if home > 0.0:
		var hx := inner.position.x + inner.size.x * home
		draw_rect(
			Rect2(Vector2(hx - 1.5, rect.position.y - 5.0), Vector2(3.0, rect.size.y + 10.0)),
			Palette.UI_GOLD,
			true
		)
		var by := rect.end.y + 3.0
		draw_colored_polygon(
			PackedVector2Array(
				[
					Vector2(hx - 4.0, by + 3.0),
					Vector2(hx, by),
					Vector2(hx + 4.0, by + 3.0),
					Vector2(hx + 4.0, by + 8.0),
					Vector2(hx - 4.0, by + 8.0)
				]
			),
			Palette.UI_GOLD
		)


static func roundtrip_pulse_active() -> bool:
	## The round-trip warning condition (spec §9): remaining fuel approaches
	## the estimated ascent cost from the current depth.
	if GameState.depth <= 0:
		return false
	var eco := GameState.economy
	var ascent_cost := GameState.depth * eco.fuel_ascent_per_tile * Upgrades.ascent_factor()
	return GameState.fuel < ascent_cost * eco.roundtrip_pulse_threshold


func _hull_plates(pos: Vector2, hull: float, cap: float) -> void:
	var fills := plate_fills(hull, cap, HULL_PLATES)
	var low := cap > 0.0 and hull / cap <= 0.2
	var metal := Palette.UI_DANGER if low else Palette.DIGGER_METAL
	var shine := Palette.UI_DANGER.lightened(0.3) if low else Palette.UI_TEXT
	for i in range(HULL_PLATES):
		var r := Rect2(pos + Vector2(i * 19.0, 0.0), Vector2(16.0, 12.0))
		draw_rect(r, Palette.UI_BUTTON_BG, true)
		if fills[i] > 0.0:
			var fr := Rect2(r.position, Vector2(r.size.x * fills[i], r.size.y))
			draw_rect(fr, metal if fills[i] >= 1.0 else Palette.DIGGER_METAL_DARK, true)
			draw_rect(Rect2(fr.position, Vector2(fr.size.x, 2.0)), shine, true)
		draw_rect(
			Rect2(r.position + Vector2(0, r.size.y - 2.0), Vector2(r.size.x, 2.0)),
			Palette.DARK_TINT,
			true
		)


func _cargo_pips(pos: Vector2, slots: int, grid: Dictionary) -> void:
	var size := float(grid["size"])
	var per_row := int(grid["per_row"])
	var held := GameState.cargo
	for i in range(slots):
		var cell := Vector2((i % per_row) * (size + PIP_GAP), (i / per_row) * (size + PIP_GAP))
		var r := Rect2(pos + cell, Vector2(size, size))
		if i < held.size():
			draw_rect(r, Palette.gem_deep(held[i]), true)
			if size > 5.0:
				draw_rect(r.grow(-2.0), Palette.gem_light(held[i]), true)
		else:
			draw_rect(r.grow(-1.0), Palette.UI_BUTTON_BG, false, 2.0)


static func paper_mark_rect(mark: Vector2i, frame: Rect2, bottom: int, nearest: bool) -> Rect2:
	## One of Story.rail_marks on the rail: at its depth, on the half that is
	## its side of the digger. Scraps, so close pages stay separate marks and
	## don't pass for band lines; the nearest page is a whole sheet.
	var col := frame.grow(-5.0)
	var y := roundf(col.position.y + col.size.y * rail_frac(mark.y, bottom))
	var size := Vector2(9.0, 9.0) if nearest else Vector2(6.0, 5.0)
	var x := frame.position.x + 1.0 if mark.x < 0 else frame.end.x - 1.0 - size.x
	return Rect2(Vector2(x, y - floorf(size.y * 0.5)), size)


func _paper_marks(frame: Rect2, bottom: int) -> void:
	var marks := Story.rail_marks()
	marks.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool:
			return absi(a.y - GameState.depth) < absi(b.y - GameState.depth)
	)
	for i in range(marks.size() - 1, -1, -1):  # the nearest on top
		var r := paper_mark_rect(marks[i], frame, bottom, i == 0)
		draw_rect(r, Palette.DARK_TINT, true)
		draw_rect(r.grow(-1.0), Palette.PAPER, true)
		if i == 0:
			for line in [3.0, 5.0]:
				draw_rect(
					Rect2(r.position + Vector2(2.0, line), Vector2(5.0, 1.0)), Palette.UI_TEXT_DIM
				)


func _room_marks(frame: Rect2, bottom: int) -> void:
	## The crew's rooms: a small pink stone, over the paper.
	for mark in Story.room_marks():
		var r := paper_mark_rect(mark, frame, bottom, true)
		for i in range(5):
			var row := Rect2(r.position + Vector2(4 - i, i), Vector2(i * 2 + 1, 9 - i * 2))
			draw_rect(row, Palette.HEART_DARK, true)
		for i in range(4):
			var row := Rect2(r.position + Vector2(4 - i, i + 1), Vector2(i * 2 + 1, 7 - i * 2))
			draw_rect(row, Palette.HEART if i < 3 else Palette.HEART_LIGHT, true)


func _depth_rail() -> void:
	var world := GameState.world
	var edges := world.band_edges
	var bottom := world.designed_bottom_depth
	# The viewport, not our own rect: a Control added to a CanvasLayer at
	# runtime stays 0×0 until the first resize (the TitleScreen lesson).
	var view_w := get_viewport_rect().size.x
	var frame := Rect2(Vector2(view_w - RAIL_RIGHT - RAIL_W, RAIL_TOP), Vector2(RAIL_W, RAIL_H))
	_plate(frame)
	var col := frame.grow(-5.0)
	for i in range(edges.size() - 1):
		var a := col.position.y + col.size.y * rail_frac(edges[i], bottom)
		var b := col.position.y + col.size.y * rail_frac(edges[i + 1], bottom)
		draw_rect(
			Rect2(Vector2(col.position.x, a), Vector2(col.size.x, b - a)), Palette.band_mid(i), true
		)
		if i > 0:
			draw_rect(
				Rect2(Vector2(col.position.x, a - 1.0), Vector2(col.size.x, 2.0)),
				Palette.UI_TEXT,
				true
			)

	_paper_marks(frame, bottom)
	_room_marks(frame, bottom)

	var depth := maxi(GameState.depth, 0)
	var my := col.position.y + col.size.y * rail_frac(depth, bottom)
	var tip := Vector2(frame.position.x - 3.0, my)
	draw_colored_polygon(
		PackedVector2Array([tip, tip + Vector2(-8.0, -6.0), tip + Vector2(-8.0, 6.0)]),
		Palette.UI_GOLD
	)
	var text := "%d m" % depth
	var tw := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var tag := Rect2(Vector2(tip.x - 8.0 - tw - 14.0, my - 11.0), Vector2(tw + 14.0, 22.0))
	draw_rect(tag, Palette.DARK_TINT, true)
	draw_rect(tag, Palette.UI_GOLD, false, 2.0)
	draw_string(
		_bold,
		tag.position + Vector2(7.0, 16.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		14,
		Palette.UI_GOLD
	)
	if depth > 0:
		var band: String = BAND_NAMES[clampi(band_index(depth, edges), 0, BAND_NAMES.size() - 1)]
		var bw := _font.get_string_size(band, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var btag := Rect2(Vector2(tag.end.x - bw - 10.0, tag.end.y + 3.0), Vector2(bw + 10.0, 17.0))
		draw_rect(btag, Color(Palette.DARK_TINT, 0.9), true)
		draw_string(
			_font,
			btag.position + Vector2(5.0, 13.0),
			band,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Palette.DIGGER_METAL
		)
