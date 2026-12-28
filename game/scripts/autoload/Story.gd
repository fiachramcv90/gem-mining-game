extends Node
## Autoload: The Deep Crew (EP2 phase 5) — which pages are found and read,
## which of Wren's lines have been heard, and the line waiting to be said.
##
## Like the Miner's Log, every line hangs off an event the game already
## signals. Story finds pay nothing, take no cargo slot and survive a lost
## run. The HUD decides WHEN a waiting line plays (never over danger); this
## decides what is waiting.

signal page_found(id: int)
signal room_entered(band: int)
signal shard_found(band: int)

## Wren says which side a page is on from this many rows above it to this
## many below: early enough to act on while falling past...
const NEAR_AHEAD := 6
const NEAR_BEHIND := 2
## ...unless it is this few columns off, and lit: then you can see it.
const NEAR_SEEN := 4.0
## Never interrupted: what Wren has to say at the fallen lift.
const CONFESSION: Array[String] = ["call", "call_late", "gate", "sol"]
## The scanner line waits until the first dig is under way.
const SCANNER_DEPTH := 5

## Page id -> tile, for this world. Not saved: a pure function of the seed.
var page_tiles := {}
## Band -> its room's clear inside, in tiles. The same.
var room_boxes := {}
## Page id -> true.
var found := {}
var read := {}
## Band -> true: rooms whose lamp is lit, and shards taken.
var rooms := {}
var shards := {}
## Line id -> true, once it has actually been on screen.
var heard := {}

## Ids of the lines waiting to be said, oldest first.
var _queue: Array[String] = []
## Pages and rooms already pointed out on this run: id, or -band.
var _hinted := {}
var _had_hoist := false
var _digger := Vector2i.ZERO


func _ready() -> void:
	GameState.depth_changed.connect(_on_depth_changed)
	GameState.run_lost.connect(func(_reason: String, _lost: int) -> void: say("lost"))
	GameState.hazard_survived.connect(func(kind: String, _amount: float) -> void: say(kind))
	GameState.cargo_sold.connect(_on_cargo_sold)
	GameState.prizes_banked.connect(func(_count: int) -> void: say("prize"))
	Upgrades.upgrades_changed.connect(_on_upgrades_changed)


func begin(gen: Worldgen) -> void:
	## Main, once per scene, after the save is loaded.
	page_tiles = StoryPlaces.page_tiles(gen)
	room_boxes = StoryPlaces.room_boxes(gen, page_tiles)
	say("hello")


# --- save (spec §13: defensive, keys only added) --------------------------------


func build_state() -> Dictionary:
	return {
		"pages": PackedInt32Array(found.keys()),
		"read": PackedInt32Array(read.keys()),
		"rooms": PackedInt32Array(rooms.keys()),
		"shards": PackedInt32Array(shards.keys()),
		"heard": PackedStringArray(heard.keys()),
		"waiting": PackedStringArray(_queue),
	}


func load_state(state: Dictionary) -> void:
	found = _set_of(state.get("pages"), TYPE_INT)
	read = _set_of(state.get("read"), TYPE_INT)
	rooms = _set_of(state.get("rooms"), TYPE_INT)
	shards = _set_of(state.get("shards"), TYPE_INT)
	heard = _set_of(state.get("heard"), TYPE_STRING)
	_queue.clear()
	_hinted.clear()
	# The tab closed before Wren could say these.
	for id: String in _set_of(state.get("waiting"), TYPE_STRING):
		say(id)
	_had_hoist = Upgrades.hoist


static func _set_of(list: Variant, type: int) -> Dictionary:
	var out := {}
	if list is PackedInt32Array or list is PackedStringArray or list is Array:
		for item: Variant in list:
			if typeof(item) == type:
				out[item] = true
	return out


# --- pages ----------------------------------------------------------------------


func find_page(id: int) -> void:
	if found.has(id):
		return
	found[id] = true
	say("page_%d" % id)
	if found_count() == StoryText.PAGES.size():
		say("all_pages")
	_say_if_fifth()
	page_found.emit(id)


func found_count() -> int:
	var n := 0
	for p in StoryText.PAGES:
		if found.has(p["id"]):
			n += 1
	return n


func unread_count() -> int:
	var n := 0
	for p in StoryText.PAGES:
		if found.has(p["id"]) and not read.has(p["id"]):
			n += 1
	return n


func rail_marks() -> Array[Vector2i]:
	## Unfound pages for the depth rail, in the bands reached so far:
	## x = which side of the digger (-1 or 1), y = depth.
	var out: Array[Vector2i] = []
	if not heard.has("scanner"):
		return out  # the marks appear as Wren mentions them
	var deepest := maxi(int(MinersLog.stats["deepest_depth"]), GameState.depth)
	for p in StoryText.PAGES:
		if found.has(p["id"]) or not page_tiles.has(p["id"]):
			continue
		if deepest >= GameState.world.band_edges[p["band"]]:
			var tile: Vector2i = page_tiles[p["id"]]
			out.append(Vector2i(-1 if tile.x < _digger.x else 1, tile.y))
	return out


# --- the rooms and their shards ---------------------------------------------------


func enter_room(band: int) -> void:
	## The digger is inside: its lamp lights, for good, and Wren sees it too.
	# A line she never got to finish starts again on the way back in.
	var lines: Array[String] = ["at_%d" % band]
	_queue.erase("room_%d" % band)  # no directions to where you're standing
	if band == 3:
		if heard.has("call") or heard.has("call_late"):
			lines.clear()  # she's past asking for a minute
		# "I lied to you" only means something to someone she told.
		lines.append("call" if heard.has("band_1") else "call_late")
		lines.append_array(["gate", "sol"])
	_say_next(lines)
	if rooms.has(band):
		return
	rooms[band] = true
	room_entered.emit(band)


func take_shard(band: int) -> void:
	if shards.has(band):
		return
	shards[band] = true
	say("shard_%d" % shard_count())
	_say_if_fifth()
	shard_found.emit(band)


func shard_count() -> int:
	var n := 0
	for band: int in StoryText.ROOMS:
		n += int(shards.has(band))
	return n


func _say_if_fifth() -> void:
	## Juno's sum, once you have both halves of it.
	if found.has(14) and shard_count() == StoryText.ROOMS.size():
		say("five")
		say("fifth")


func room_marks() -> Array[Vector2i]:
	## Rooms on the depth rail, like rail_marks: from when Wren gives the depth
	## (or you walk in unannounced) until the shard is taken.
	var out: Array[Vector2i] = []
	for band: int in room_boxes:
		if not shards.has(band) and _is_marked(band):
			var mid: Vector2i = room_boxes[band].get_center()
			out.append(Vector2i(-1 if mid.x < _digger.x else 1, mid.y))
	return out


func _is_marked(band: int) -> bool:
	return heard.has("room_%d" % band) or rooms.has(band)


func _room_near() -> int:
	## The room to point out as you draw level with it, or 0.
	for band: int in room_boxes:
		var box: Rect2i = room_boxes[band]
		if shards.has(band) or _hinted.has(-band) or not _is_marked(band):
			continue
		var level := _digger.y >= box.position.y - NEAR_AHEAD and _digger.y < box.end.y
		if level and (_digger.x < box.position.x or _digger.x >= box.end.x):
			return band
	return 0


func _where(box: Rect2i) -> String:
	if _digger.x < box.position.x:
		return "off to your right"
	if _digger.x >= box.end.x:
		return "off to your left"
	return "straight down" if _digger.y < box.position.y else "right above you"


func track(tile: Vector2i) -> void:
	## The digger's tile, every physics frame.
	_digger = tile
	if tile.y <= 0:
		_hinted.clear()


func _page_near() -> int:
	## The page worth pointing out from here, or 0. Asked at the moment Wren
	## could speak, so the answer is never stale and never used up unheard.
	if _digger.y <= 0 or not heard.has("scanner"):
		return 0  # at home, or she hasn't said yet what the paper is
	var seen := minf(NEAR_SEEN, GameState.lit_view_radius())
	for id: int in page_tiles:
		var off: Vector2i = page_tiles[id] - _digger
		if found.has(id) or _hinted.has(id) or absf(off.x) <= seen:
			continue
		if off.y >= -NEAR_BEHIND and off.y <= NEAR_AHEAD:
			return id
	return 0


# --- Wren -----------------------------------------------------------------------


func say(id: String) -> void:
	if _is_new(id) and not _queue.has(id):
		_queue.append(id)


func _say_next(ids: Array[String]) -> void:
	## Together and in order, ahead of everything already waiting but the rest
	## of what she started to say at the lift.
	var fresh := ids.filter(_is_new)
	_queue = _queue.filter(func(id: String) -> bool: return not fresh.has(id))
	var at := 0
	while at < _queue.size() and _queue[at] in CONFESSION:
		at += 1
	for i in range(fresh.size()):
		_queue.insert(at + i, fresh[i])


func _is_new(id: String) -> bool:
	if id == "band_1" and (heard.has("call_late") or _queue.has("call_late")):
		return false  # she has owned up: she can't go back to the old story
	return StoryText.LINES.has(id) and not heard.has(id)


func mid_confession() -> bool:
	## Started, not finished: nothing else may take the banner.
	return not _queue.is_empty() and _queue[0] in ["gate", "sol"]


func _may_hint() -> bool:
	## Hints go first, except over the one thing she has to get out whole.
	return _queue.is_empty() or not _queue[0] in CONFESSION


func has_line() -> bool:
	return not _queue.is_empty() or _page_near() != 0 or _room_near() != 0


func next_line() -> String:
	## Take the next line to put on screen. Heard from here on. A page going
	## past comes first: everything else can wait.
	var room := _room_near() if _may_hint() else 0
	if room != 0:
		_hinted[-room] = true
		var side := "right" if _digger.x < room_boxes[room].position.x else "left"
		return StoryText.NEAR_ROOM % [StoryText.ROOMS[room], side]
	var near := _page_near() if _may_hint() else 0
	if near != 0:
		_hinted[near] = true
		return StoryText.NEAR % ("left" if page_tiles[near].x < _digger.x else "right")
	if _queue.is_empty():
		return ""
	var id: String = _queue.pop_front()
	heard[id] = true
	if id.begins_with("room_"):
		var box: Rect2i = room_boxes[int(id)]
		return StoryText.LINES[id] % [box.get_center().y, _where(box)]
	return StoryText.LINES[id]


func _on_depth_changed(depth: int) -> void:
	# A line about a place is only true in its band: drop one that waited too
	# long. It was never heard, so it comes back next time.
	var band := Readout.band_index(depth, GameState.world.band_edges)
	_queue = _queue.filter(
		func(id: String) -> bool:
			return not id.get_slice("_", 0) in ["band", "room", "at"] or int(id) == band
	)
	if depth == 0:
		if unread_count() > 0:
			say("log")
		return
	say("descent")
	if depth >= SCANNER_DEPTH:
		say("scanner")
	# Only the band you're in: a save restored deep must not replay the way
	# down in one go. The rest wait for the next time you pass through.
	say("band_%d" % band)
	if room_boxes.has(band) and not rooms.has(band):
		say("room_%d" % band)


func _on_cargo_sold(value: int) -> void:
	if value > 0:
		say("sold")


func _on_upgrades_changed() -> void:
	# Owned is not just bought.
	say("hoist" if Upgrades.hoist and not _had_hoist else "upgrade")
	_had_hoist = Upgrades.hoist
