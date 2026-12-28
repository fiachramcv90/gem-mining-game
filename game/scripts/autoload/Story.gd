extends Node
## Autoload: The Deep Crew (EP2 phase 5) — which pages are found and read,
## which of Wren's lines have been heard, and the line waiting to be said.
##
## Like the Miner's Log, every line hangs off an event the game already
## signals. Story finds pay nothing, take no cargo slot and survive a lost
## run. The HUD decides WHEN a waiting line plays (never over danger); this
## decides what is waiting.

signal page_found(id: int)

## Wren says which side a page is on from this many rows above it to this
## many below: early enough to act on while falling past...
const NEAR_AHEAD := 6
const NEAR_BEHIND := 2
## ...unless it is this few columns off, and lit: then you can see it.
const NEAR_SEEN := 4.0
## The scanner line waits until the first dig is under way.
const SCANNER_DEPTH := 5

## Page id -> tile, for this world. Not saved: a pure function of the seed.
var page_tiles := {}
## Page id -> true.
var found := {}
var read := {}
## Line id -> true, once it has actually been on screen.
var heard := {}

## Ids of the lines waiting to be said, oldest first.
var _queue: Array[String] = []
## Pages already pointed out on this run.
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
	say("hello")


# --- save (spec §13: defensive, keys only added) --------------------------------


func build_state() -> Dictionary:
	return {
		"pages": PackedInt32Array(found.keys()),
		"read": PackedInt32Array(read.keys()),
		"heard": PackedStringArray(heard.keys()),
		"waiting": PackedStringArray(_queue),
	}


func load_state(state: Dictionary) -> void:
	found = _set_of(state.get("pages"), TYPE_INT)
	read = _set_of(state.get("read"), TYPE_INT)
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
	if StoryText.LINES.has(id) and not heard.has(id) and not _queue.has(id):
		_queue.append(id)


func has_line() -> bool:
	return not _queue.is_empty() or _page_near() != 0


func next_line() -> String:
	## Take the next line to put on screen. Heard from here on. A page going
	## past comes first: everything else can wait.
	var near := _page_near()
	if near != 0:
		_hinted[near] = true
		return StoryText.NEAR % ("left" if page_tiles[near].x < _digger.x else "right")
	if _queue.is_empty():
		return ""
	var id: String = _queue.pop_front()
	heard[id] = true
	return StoryText.LINES[id]


func _on_depth_changed(depth: int) -> void:
	# A line about a band is only true in it: drop one that waited too long.
	# It was never heard, so it comes back next time.
	var here := "band_%d" % Readout.band_index(depth, GameState.world.band_edges)
	_queue = _queue.filter(
		func(id: String) -> bool: return not id.begins_with("band_") or id == here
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
	say(here)


func _on_cargo_sold(value: int) -> void:
	if value > 0:
		say("sold")


func _on_upgrades_changed() -> void:
	# Owned is not just bought.
	say("hoist" if Upgrades.hoist and not _had_hoist else "upgrade")
	_had_hoist = Upgrades.hoist
