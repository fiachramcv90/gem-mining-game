class_name TerrainMap
extends RefCounted
## EP2 phase 2: what the terrain shaders know about the world. One small
## R8 texture holds the resident window's tiles — one byte per tile, the
## tile's atlas column, AIR for dug/open — wrapped toroidally (tile & MASK),
## so it follows the player down the mine without ever growing or shifting.
## rock.gdshader reads a pixel's neighbours from it to carve edges;
## backwall.gdshader reads it for contact shadows.
##
## This replaces the "edge layer + backwall layer" of the original plan:
## no extra TileMapLayers, no extra cells in the §12 window. Cost: SIZE²
## bytes, twice (CPU copy + texture), constant with depth.

## Must be a power of two and wider than the resident window (4×4 chunks of
## 32 tiles = 128 at most). The shaders mask with SIZE - 1 (terrain.gdshaderinc).
const SIZE := 256
const MASK := SIZE - 1
## "Nothing here" — never a real atlas column.
const AIR := 255
## Side of the tiling value-noise lattice the shaders sample.
const NOISE_SIZE := 128

var texture: ImageTexture

var _bytes := PackedByteArray()
var _dirty := false


func _init(fill: int) -> void:
	_bytes.resize(SIZE * SIZE)
	_bytes.fill(fill)
	texture = ImageTexture.create_from_image(_image())


func column_at(tile: Vector2i) -> int:
	return _bytes[_index(tile)]


func put(tile: Vector2i, column: int) -> void:
	var i := _index(tile)
	if _bytes[i] != column:
		_bytes[i] = column
		_dirty = true


func put_block(origin: Vector2i, side: int, columns: PackedByteArray) -> void:
	## A whole generated chunk at once (row-major, side × side).
	for y in range(side):
		var to := ((origin.y + y) & MASK) * SIZE
		var from := y * side
		for x in range(side):
			_bytes[to + ((origin.x + x) & MASK)] = columns[from + x]
	_dirty = true


func flush() -> bool:
	## Upload at most once per frame, and only when a tile changed.
	if not _dirty:
		return false
	_dirty = false
	texture.update(_image())
	return true


static func noise_texture() -> ImageTexture:
	## The lattice for value noise: random bytes the GPU's linear filter
	## interpolates for free. Fixed seed: the rock looks the same each boot.
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x47454D
	var bytes := PackedByteArray()
	bytes.resize(NOISE_SIZE * NOISE_SIZE)
	for i in range(bytes.size()):
		bytes[i] = rng.randi() & 0xFF
	return ImageTexture.create_from_image(
		Image.create_from_data(NOISE_SIZE, NOISE_SIZE, false, Image.FORMAT_R8, bytes)
	)


func _index(tile: Vector2i) -> int:
	return (tile.y & MASK) * SIZE + (tile.x & MASK)


func _image() -> Image:
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, _bytes)
