extends Node
## Autoload: The Deep Crew (EP2 phase 5) — which pages are found and read,
## which of Wren's lines have been heard, and the line waiting to be said.
##
## Like the Miner's Log, every line hangs off an event the game already
## signals. Story finds pay nothing, take no cargo slot and survive a lost
## run. The HUD decides WHEN a waiting line plays (never over danger); this
## decides what is waiting.

signal page_found(id: int)

## Level with a page: within this many rows Wren says which side it's on...
const NEAR_ROWS := 2
## ...unless it is close enough to be on screen already.
const NEAR_SEEN := 4
## A "to your left" that waited longer than this is no longer true.
const NEAR_TTL_MSEC := 3000
## The scanner line waits until the first dig is under way.
const SCANNER_DEPTH := 5

## Page id -> tile, for this world. Not saved: a pure function of the seed.
var page_tiles := {}
## Page id -> true.
var found := {}
var read := {}
## Line id -> true, once it has actually been on screen.
var heard := {}

## Waiting lines, oldest first: {id, text, until} (until 0 = keeps).
var _queue: Array[Dictionary] = []
## Pages already pointed out on this run.
var _hinted := {}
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
	say("hello")


# --- save (spec §13: defensive, keys only added) --------------------------------


func build_state() -> Dictionary:
	return {
		"pages": PackedInt32Array(found.keys()),
		"read": PackedInt32Array(read.keys()),
		"heard": PackedStringArray(heard.keys()),
	}


func load_state(state: Dictionary) -> void:
	found = _set_of(state.get("pages"), TYPE_INT)
	read = _set_of(state.get("read"), TYPE_INT)
	heard = _set_of(state.get("heard"), TYPE_STRING)
	_queue.clear()
	_hinted.clear()
	# Found, but the tab closed before Wren answered.
	for id: int in found:
		say("page_%d" % id)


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


func track(tile: Vector2i) -> void:
	## The digger's tile, every physics frame.
	_digger = tile
	if tile.y <= 0:
		_hinted.clear()
		return
	for id: int in page_tiles:
		if found.has(id) or _hinted.has(id):
			continue
		var off: Vector2i = page_tiles[id] - tile
		if absi(off.y) > NEAR_ROWS:
			continue
		_hinted[id] = true
		if absi(off.x) > NEAR_SEEN:
			(
				_queue
				. append(
					{
						"id": "",
						"text": StoryText.NEAR % ("left" if off.x < 0 else "right"),
						"until": Time.get_ticks_msec() + NEAR_TTL_MSEC,
					}
				)
			)


# --- Wren -----------------------------------------------------------------------


func say(id: String) -> void:
	if heard.has(id) or not StoryText.LINES.has(id):
		return
	for line in _queue:
		if line["id"] == id:
			return
	_queue.append({"id": id, "text": StoryText.LINES[id], "until": 0})


func has_line() -> bool:
	var now := Time.get_ticks_msec()
	while not _queue.is_empty() and 0 < _queue[0]["until"] and _queue[0]["until"] < now:
		_queue.pop_front()
	return not _queue.is_empty()


func next_line() -> String:
	## Take the next line to put on screen. Heard from here on.
	if not has_line():
		return ""
	var line: Dictionary = _queue.pop_front()
	if line["id"] != "":
		heard[line["id"]] = true
	return line["text"]


func _on_depth_changed(depth: int) -> void:
	if depth == 0:
		if unread_count() > 0:
			say("log")
		return
	say("descent")
	if depth >= SCANNER_DEPTH:
		say("scanner")
	# Only the band you're in: a save restored deep must not replay the way
	# down in one go. The rest wait for the next time you pass through.
	say("band_%d" % Readout.band_index(depth, GameState.world.band_edges))


func _on_cargo_sold(value: int) -> void:
	if value > 0:
		say("sold")


func _on_upgrades_changed() -> void:
	say("hoist" if Upgrades.hoist else "upgrade")
