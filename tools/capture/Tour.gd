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
	[17.6, "_finish"],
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
