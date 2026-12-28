class_name StoryPlaces
## Where the crew's pages lie: a pure function of the world seed, laid over
## the generated mine without changing a tile of it, so an existing mine gets
## its pages too. If the rock there is already dug, the page is simply lying
## in the tunnel.

## Tiles from the centre line, [nearest, farthest], per band. Far enough to be
## a detour, near enough that a side tunnel from the rail's mark finds it:
## light at the bottom is under three tiles.
const REACH: Array = [[4, 9], [5, 13], [6, 16], [6, 18], [6, 18]]
## Clear of the band's edges, so a page is plainly in one band.
const MARGIN := 6
const TRIES := 96
## Pages per band. Written out, not counted from StoryText: a page added later
## must get its own spot, not move the ones players are already digging for.
const SLOTS: Array[int] = [3, 3, 3, 3, 2]
const SALT := 0x57524E21

## Clear space inside a room, in tiles: about one phone screen wide.
const ROOM_SIZE := Vector2i(9, 5)
## Band -> the depths its room may lie between. The seam stops well short of
## the floor, where the Heart will be.
const ROOM_DEPTHS := {1: [60, 100], 2: [150, 235], 3: [290, 425], 4: [590, 665]}
## Columns from the centre line to the room's middle.
const ROOM_REACH: Array[int] = [9, 18]
const ROOM_TRIES := 400
## A cave may already open into the walls or roof this much; never the floor.
const ROOM_HOLES := 3


static func page_tiles(gen: Worldgen) -> Dictionary:
	## Page id -> tile. Each band is cut into one slice per page, so pages
	## come roughly in order as you go down, with a gap between them.
	var out := {}
	var edges := gen.config.band_edges
	for band in range(edges.size() - 1):
		var ids: Array[int] = []
		for p in StoryText.PAGES:
			if p["band"] == band:
				ids.append(p["id"])
		var top := edges[band] + MARGIN
		var slice := (edges[band + 1] - MARGIN - top) / SLOTS[band]
		for i in range(ids.size()):
			out[ids[i]] = _site(gen, ids[i], band, top + slice * i, slice / 2)
	return out


static func _site(gen: Worldgen, id: int, band: int, top: int, height: int) -> Vector2i:
	var tile := Vector2i.ZERO
	for attempt in range(TRIES):
		var h := _hash(id, attempt, gen.world_seed ^ SALT)
		var near: int = REACH[band][0]
		var out: int = near + (h >> 1) % (int(REACH[band][1]) - near + 1)
		tile = Vector2i(out if h & 1 else -out, top + (h >> 9) % height)
		if _is_good(gen, tile):
			break
	return tile


static func _hash(id: int, attempt: int, salt: int) -> int:
	## 32-bit avalanche mix, frozen like Worldgen's: changing it would move the
	## unfound pages in every existing mine.
	var h := salt & 0xFFFFFFFF
	h = (h ^ (id * 0x85EBCA6B)) & 0xFFFFFFFF
	h = ((h << 13) | (h >> 19)) & 0xFFFFFFFF
	h = (h ^ (attempt * 0xC2B2AE35)) & 0xFFFFFFFF
	h = (h * 0x27D4EB2F) & 0xFFFFFFFF
	return h ^ (h >> 15)


static func _is_good(gen: Worldgen, tile: Vector2i) -> bool:
	## Plain rock, with nothing dangerous touching it: a page is never bait.
	if Worldgen.kind_of(gen.tile_code(tile)) != Worldgen.Kind.ROCK:
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var kind := Worldgen.kind_of(gen.tile_code(tile + Vector2i(dx, dy)))
			if kind in [Worldgen.Kind.LAVA, Worldgen.Kind.GAS, Worldgen.Kind.UNSTABLE]:
				return false
	return true


# --- the crew's rooms (step 2) --------------------------------------------------


static func room_boxes(gen: Worldgen, pages: Dictionary) -> Dictionary:
	## Band -> the clear inside of its room, in tiles. As frozen as the pages:
	## moving one would leave a hole in a mine someone is playing.
	var out := {}
	for band: int in ROOM_DEPTHS:
		var kinds := {}
		var top: int = ROOM_DEPTHS[band][0]
		var rows: int = ROOM_DEPTHS[band][1] - ROOM_SIZE.y - top + 1
		var box := Rect2i()
		for attempt in range(ROOM_TRIES):
			var h := _hash(100 + band, attempt, gen.world_seed ^ SALT)
			var x: int = ROOM_REACH[0] + (h >> 1) % (ROOM_REACH[1] - ROOM_REACH[0] + 1)
			x = x if h & 1 else -x
			box = Rect2i(Vector2i(x - ROOM_SIZE.x / 2, top + (h >> 9) % rows), ROOM_SIZE)
			if _room_fits(gen, box, pages, kinds):
				break
		out[band] = box
	return out


static func _room_fits(gen: Worldgen, box: Rect2i, pages: Dictionary, kinds: Dictionary) -> bool:
	## No gem to lose, no lava at the walls, a floor to stand on, and no page
	## in or against it.
	for tile: Vector2i in pages.values():
		if box.grow(2).has_point(tile):
			return false
	var holes := 0
	var around := box.grow(1)
	for y in range(around.position.y, around.end.y):
		for x in range(around.position.x, around.end.x):
			var tile := Vector2i(x, y)
			if not kinds.has(tile):
				kinds[tile] = Worldgen.kind_of(gen.tile_code(tile))
			var kind: int = kinds[tile]
			var inside := box.has_point(tile)
			if kind == Worldgen.Kind.LAVA or kind == Worldgen.Kind.PRIZE:
				return false
			if inside and kind == Worldgen.Kind.GEM:
				return false
			if kind == Worldgen.Kind.AIR and not inside:
				holes += 1
				if y == box.end.y or holes > ROOM_HOLES:
					return false
	return true


static func carve(cells: Dictionary, box: Rect2i, chunk: Rect2i) -> void:
	## Open a room in one chunk's freshly generated tiles, and take the gas and
	## cracked rock out of its walls. Never touches a gem.
	var part := box.grow(1).intersection(chunk)
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			var tile := Vector2i(x, y)
			var code: int = cells.get(tile, 0)
			var kind := Worldgen.kind_of(code)
			if kind in [Worldgen.Kind.AIR, Worldgen.Kind.GEM, Worldgen.Kind.PRIZE]:
				continue
			if box.has_point(tile):
				cells.erase(tile)
			elif kind in [Worldgen.Kind.GAS, Worldgen.Kind.UNSTABLE]:
				cells[tile] = Worldgen.make_code(Worldgen.Kind.ROCK, Worldgen.aux_of(code))
