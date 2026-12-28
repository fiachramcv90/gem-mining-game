class_name CrewRoom
extends Node2D
## One of the crew's four rooms (EP2 phase 5, step 2). Its lamp lights the
## first time the digger gets inside, and stays lit for good; its shard is
## taken by touch, like a page. Mine frees and respawns it with its chunk.

const SIZE := Vector2(RoomArt.W, RoomArt.H)
const TAKE_DIST := 16.0
const LAMP_SECS := 0.9

var band := 1
var mine: Mine
## 0 = dark, 1 = the lamp is fully up. Darkness opens the room by this.
var light := 0.0

var _water: Node2D
var _inside := false


func _ready() -> void:
	light = 1.0 if Story.rooms.has(band) else 0.0
	if band == 2:
		# In front of the digger, so it wades.
		_water = Node2D.new()
		_water.z_index = 1
		_water.draw.connect(_draw_water)
		add_child(_water)


func centre() -> Vector2:
	return global_position + SIZE * 0.5


func _physics_process(_delta: float) -> void:
	var at := to_local(mine.player.global_position)
	if not Rect2(Vector2.ZERO, SIZE).has_point(at):
		_inside = false
		return
	if not _inside:
		_inside = true
		if not Story.rooms.has(band):
			Juice.lamp_beat(to_global(RoomArt.LAMPS[band]))
		Story.enter_room(band)
	if not Story.shards.has(band) and at.distance_to(RoomArt.SHARDS[band]) < TAKE_DIST:
		Juice.shard_beat(to_global(RoomArt.SHARDS[band]))
		Story.take_shard(band)


func _process(delta: float) -> void:
	if Story.rooms.has(band):
		light = move_toward(light, 1.0, delta / LAMP_SECS)
	queue_redraw()
	if _water != null:
		_water.queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec() * 0.001
	var still := Settings.reduce_motion()
	var lamp: Vector2 = RoomArt.LAMPS[band]
	if light > 0.0:
		var glow := light if still else light * (0.9 + 0.1 * sin(now * 7.0) * sin(now * 2.3))
		draw_texture(RoomArt.halo(), lamp - Vector2.ONE * RoomArt.HALO * 0.5, Color(1, 1, 1, glow))
	draw_texture(RoomArt.room(band), Vector2.ZERO)
	_draw_lamp(lamp)
	if not Story.shards.has(band):
		var at: Vector2 = RoomArt.SHARDS[band]
		if not still:
			at.y += sin(now * 2.0) * 1.6
		var pulse := 0.5 if still else 0.5 + 0.5 * sin(now * 3.0)
		for i in range(8):
			var ray := Vector2.from_angle(i * TAU / 8.0)
			var from := at + ray * (8.0 + pulse * 2.0)
			draw_rect(Rect2(from.floor(), Vector2.ONE * (2 - i % 2)), Palette.HEART_LIGHT)
		draw_texture(StoryArt.shard(band), (at - Vector2(6, 6)).floor())


func _draw_lamp(at: Vector2) -> void:
	var lit := light > 0.0
	var o := at.floor()
	draw_rect(Rect2(o + Vector2(-3, -5), Vector2(7, 2)), Palette.DIGGER_METAL_DARK)
	draw_rect(Rect2(o + Vector2(-2, -6), Vector2(5, 1)), Palette.DIGGER_METAL)
	draw_rect(Rect2(o + Vector2(-2, -3), Vector2(5, 6)), Palette.WARM if lit else Palette.DARK_TINT)
	draw_rect(Rect2(o + Vector2(-3, 3), Vector2(7, 2)), Palette.DIGGER_METAL_DARK)
	if lit:
		draw_rect(Rect2(o + Vector2(-1, -2), Vector2(3, 4)), Palette.WARM_LIGHT)
		draw_rect(Rect2(o + Vector2(0, -1), Vector2(1, 2)), Color.WHITE)
	draw_rect(Rect2(o + Vector2(-3, -3), Vector2(1, 6)), Palette.DIGGER_METAL_DARK)
	draw_rect(Rect2(o + Vector2(3, -3), Vector2(1, 6)), Palette.DIGGER_METAL_DARK)


func _draw_water() -> void:
	## Half flooded, and drifting the wrong way: in, toward the hollow.
	var top := float(RoomArt.WATER_TOP)
	var body := Color(Palette.WATER, 0.45)
	_water.draw_rect(Rect2(0, top, SIZE.x, SIZE.y - top), body)
	_water.draw_rect(Rect2(0, top, SIZE.x, 1), Palette.WATER_LIGHT)
	var drift := 0.0 if Settings.reduce_motion() else Time.get_ticks_msec() * 0.009
	for i in range(11):
		var y := top + 3.0 + float(i * 7 % 23)
		var x := fposmod(i * 37.0 + drift * (1.0 + i % 3 * 0.4), SIZE.x)
		var w := minf(4.0 + i % 4 * 2.0, SIZE.x - x)
		_water.draw_rect(Rect2(floorf(x), y, w, 1), Color(Palette.WATER_LIGHT, 0.5))
