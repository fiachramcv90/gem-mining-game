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
