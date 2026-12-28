extends Node
## The screenshot tour (tools/capture/capture.sh injects this as an autoload
## into a temp copy of the game — it never ships). Drives the real game
## through a fixed route on a wall-clock timeline and saves the viewport at
## each stop, then a contact sheet of every stop. Reaches into HUD/Player
## internals on purpose: it's a dev camera, not game code.
##
## Timeline is real milliseconds (hit-stop scales game time; this must not).

const SHEET_COLS := 6
const THUMB := Vector2i(220, 440)

## [seconds, method]: each method runs once when the clock passes its time.
var _route := [
	[1.0, "_title"],
	[2.5, "_surface"],
	[3.2, "_hub"],
	[3.9, "_shop"],
	[4.9, "_drilling"],
	[8.5, "_descending"],
	[10.0, "_to_clay"],
	[11.6, "_clay"],
	[11.7, "_to_sandstone"],
	[13.3, "_sandstone"],
	[13.4, "_to_granite"],
	[15.0, "_granite"],
	[15.1, "_to_bedrock"],
	[16.7, "_bedrock"],
	[17.4, "_bedrock_light"],
	[17.5, "_to_lava"],
	[18.9, "_lava"],
	[19.0, "_to_prize"],
	[20.4, "_prize"],
	[20.5, "_to_camp"],
	[22.6, "_camp"],
	[22.7, "_to_pump"],
	[24.8, "_pump"],
	[24.9, "_to_lift"],
	[27.0, "_lift"],
	[27.1, "_to_seam"],
	[29.2, "_seam"],
	[29.3, "_to_seam_outside"],
	[30.8, "_seam_outside"],
	[30.9, "_to_page"],
	[32.0, "_page"],
	[32.1, "_page_found"],
	[35.8, "_wren"],
	[35.9, "_to_home"],
	[37.1, "_home"],
	[37.2, "_to_log"],
	[37.6, "_log"],
	[37.7, "_finish"],
]
var _next := 0
var _t0 := -1
var _shots: Array[String] = []
var _out := ""
var _main: Node
var _hud: Node
var _player: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out = OS.get_environment("CAPTURE_OUT")
	if _out.is_empty():
		_out = OS.get_user_data_dir()
	print("TOUR writing to ", _out)


func _process(_delta: float) -> void:
	if _main == null:
		_main = get_tree().root.get_node_or_null("Main")
		if _main == null:
			return
		_hud = _main.get_node("HUD")
		_player = _main.get_node("Player")
		_t0 = Time.get_ticks_msec()
	var t := (Time.get_ticks_msec() - _t0) / 1000.0
	while _next < _route.size() and t >= float(_route[_next][0]):
		call(_route[_next][1])
		_next += 1


func _snap(name: String) -> void:
	var path := "%s/%02d_%s.png" % [_out, _shots.size() + 1, name]
	get_viewport().get_texture().get_image().save_png(path)
	_shots.append(path)
	print("TOUR snap ", path.get_file())


func _hold(action: String) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if not action.is_empty():
		Input.action_press(action)


func _teleport(depth: int, action: String) -> void:
	_hold("")
	_player.restore_at(Vector2(8.0, depth * 16.0 + 8.0))
	GameState.top_up()
	_main.mine.warm_start()
	_hold(action)


# --- the route -------------------------------------------------------------------


func _title() -> void:
	_snap("title")
	_hud._title._start()


func _surface() -> void:
	_snap("surface")
	_hud.open_hub()


func _hub() -> void:
	_snap("hub")
	_hud._open_shop()


func _shop() -> void:
	_snap("shop")
	_hud._close_shop()
	_hud._close_hub()
	_hold("move_down")


func _drilling() -> void:
	_snap("drilling_cracks")


func _descending() -> void:
	_snap("descending_lead")
	# Deep-dive kit so the teleports can drill every band.
	for track in ["drill", "fuel", "hull"]:
		Upgrades.levels[track] = 4
	GameState.top_up()


func _to_clay() -> void:
	_teleport(80, "move_down")


func _clay() -> void:
	_snap("clay")


func _to_sandstone() -> void:
	_teleport(190, "move_right")


func _sandstone() -> void:
	_snap("sandstone")


func _to_granite() -> void:
	_teleport(350, "move_down")


func _granite() -> void:
	_snap("granite")


func _to_bedrock() -> void:
	_teleport(560, "move_left")


func _bedrock() -> void:
	_snap("bedrock")
	Upgrades.levels["light"] = 3


func _bedrock_light() -> void:
	_snap("bedrock_light3")


func _to_lava() -> void:
	# The nearest molten tile under open rock: stand beside it, lit wide.
	for y in range(470, 690):
		for x in range(-40, 40):
			if _is_kind(x, y, Worldgen.Kind.LAVA) and not _is_kind(x, y - 1, Worldgen.Kind.LAVA):
				_visit(Vector2i(x, y - 3))
				_main.mine.blast(Vector2i(x, y - 3), 2, 1, 3)
				return


func _lava() -> void:
	_snap("lava")


func _to_prize() -> void:
	var found: Variant = null
	for y in range(100, 690, 40):
		found = _main.mine.worldgen.find_scout_target(Vector2i(0, y), 48, Worldgen.PRIZE_TIER)
		if found != null:
			break
	if found == null:
		found = Vector2i(0, 200)
	_visit(found + Vector2i(-3, 0))
	_main.mine.blast(found + Vector2i(-3, 0), 1, 2, 2)
	for track in ["drill", "fuel", "cargo", "hull"]:
		Upgrades.levels[track] = 4
	Upgrades.upgrades_changed.emit()
	_hold("move_right")


func _prize() -> void:
	_snap("prize_maxed_robot")


func _to_room(band: int, dx: int) -> void:
	# Just inside, on the floor, with nothing waiting to be said but the room.
	Story._queue.clear()
	_hud._banner_queue.clear()
	var box: Rect2i = Story.room_boxes[band]
	_visit(Vector2i(box.position.x + dx, box.end.y - 1))


func _to_camp() -> void:
	_hold("")
	Upgrades.levels["light"] = 0
	Story.heard["band_1"] = true
	Story.heard["room_2"] = true
	MinersLog.stats["deepest_depth"] = 300
	_to_room(1, 3)


func _camp() -> void:
	_snap("room_camp")


func _to_pump() -> void:
	_to_room(2, 5)


func _pump() -> void:
	_snap("room_pump")


func _to_lift() -> void:
	Story.heard["at_3"] = true
	_to_room(3, 4)


func _lift() -> void:
	_snap("room_lift")


func _to_seam() -> void:
	_to_room(4, 3)


func _seam() -> void:
	_snap("room_seam")


func _to_seam_outside() -> void:
	Story.take_shard(1)
	var box: Rect2i = Story.room_boxes[4]
	var at := Vector2i(box.position.x + 1, box.position.y - 5)
	_visit(at)
	_main.mine.blast(at, 1, 1, 1)


func _seam_outside() -> void:
	_snap("room_lit_from_outside")


func _to_page() -> void:
	# Beside a buried page, with a few already found for the Log.
	for id in [1, 2, 4]:
		Story.found[id] = true
		Story.read[id] = true
	for id: String in StoryText.LINES:
		Story.heard[id] = id != "page_8"
	Story.heard.erase("page_8")
	Story._queue.clear()
	_hud._banner_queue.clear()
	MinersLog.stats["deepest_depth"] = 300
	var tile: Vector2i = Story.page_tiles[8]
	_visit(tile + Vector2i(-3, 0))
	_main.mine.blast(tile + Vector2i(-3, 0), 1, 1, 2)


func _page() -> void:
	_snap("page_in_rock")


func _page_found() -> void:
	var tile: Vector2i = Story.page_tiles[8]
	_main.mine.blast(tile, 0, 0, 0)
	_visit(tile)


func _wren() -> void:
	_snap("wren")


func _to_log() -> void:
	_hud.open_hub()
	_hud._open_log()


func _log() -> void:
	_snap("log_pages")


func _to_home() -> void:
	_hold("")
	_player.restore_at(Vector2(-20.0, -40.0))
	_main.mine.warm_start()
	GameState.hull = 12.0


func _home() -> void:
	_snap("home_low_hull")


func _is_kind(x: int, y: int, kind: int) -> bool:
	var gen: Worldgen = _main.mine.worldgen
	return Worldgen.kind_of(gen._code_at(x, y, {}, {})) == kind


func _visit(tile: Vector2i) -> void:
	_hold("")
	_player.restore_at(Vector2(tile) * 16.0 + Vector2(8.0, 8.0))
	_main.mine.warm_start()
	GameState.top_up()


func _finish() -> void:
	_hold("")
	_sheet()
	get_tree().quit()


func _sheet() -> void:
	## Every stop at half size on one image — the thing to glance at first.
	var rows := ceili(float(_shots.size()) / SHEET_COLS)
	var sheet := Image.create(SHEET_COLS * THUMB.x, rows * THUMB.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color8(0x2E, 0x22, 0x2F))
	for i in range(_shots.size()):
		var img := Image.load_from_file(_shots[i])
		img.convert(Image.FORMAT_RGBA8)
		img.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_NEAREST)
		var at := Vector2i((i % SHEET_COLS) * THUMB.x, (i / SHEET_COLS) * THUMB.y)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, THUMB), at)
	sheet.save_png(_out + "/sheet.png")
	print("TOUR sheet ", _out + "/sheet.png")
