class_name OutpostArt
extends RefCounted
## EP2 phase 2: the surface outpost, baked once into a single sprite: a
## corrugated garage under a steel headframe with its winding wheel. Art
## only — Garage.gd owns the doorway trigger, and the doorway here is drawn
## from its DOOR_RECT so the two can't drift apart.

## World rect the sprite covers; its bottom edge is the surface line.
const BOUNDS := Rect2i(-116, -136, 100, 136)
const TOWER_X := -76
const WHEEL_Y := -118
const BEACON := Vector2(-76.0, -132.0)


static func bake() -> ImageTexture:
	var img := Image.create(BOUNDS.size.x, BOUNDS.size.y, false, Image.FORMAT_RGBA8)
	_tower(img)
	_shed(img)
	_yard(img)
	return ImageTexture.create_from_image(img)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(Vector2i(x, y) - BOUNDS.position, Vector2i(w, h)), c)


static func _tower(img: Image) -> void:
	# Two raked legs, cross-braced, over the roof.
	var top := -106
	for y in range(top, -48):
		var spread := 5 + (y - top) * 14 / 58
		_rect(img, TOWER_X - spread, y, 2, 1, Palette.TOWER)
		_rect(img, TOWER_X + spread - 1, y, 2, 1, Palette.TOWER)
	for i in range(4):
		var y0 := top + 2 + i * 14
		var half := 5 + (y0 - top) * 14 / 58
		for s in range(15):
			var dx := -half + s * half * 2 / 14
			_rect(img, TOWER_X + dx, y0 + s, 1, 1, Palette.TOWER_BRACE)
			_rect(img, TOWER_X - dx, y0 + s, 1, 1, Palette.TOWER_BRACE)
		_rect(img, TOWER_X - half, y0, half * 2 + 1, 1, Palette.TOWER)
	_rect(img, TOWER_X - 9, top - 3, 19, 3, Palette.TOWER)
	_rect(img, TOWER_X - 9, top - 3, 19, 1, Palette.TOWER_BRACE)
	# The winding wheel, its cable running down into the shed.
	for a in range(48):
		var v := Vector2.from_angle(a / 48.0 * TAU) * 7.4
		_rect(img, TOWER_X + roundi(v.x), WHEEL_Y + roundi(v.y), 1, 1, Palette.DIGGER_METAL)
	for i in range(-6, 7):
		_rect(img, TOWER_X + i, WHEEL_Y, 1, 1, Palette.DIGGER_METAL_DARK)
		_rect(img, TOWER_X, WHEEL_Y + i, 1, 1, Palette.DIGGER_METAL_DARK)
	_rect(img, TOWER_X + 7, WHEEL_Y, 1, 70, Palette.DIGGER_METAL)
	# Mast for the beacon (Garage blinks the light itself).
	_rect(img, TOWER_X, -130, 1, 5, Palette.TOWER)


static func _shed(img: Image) -> void:
	# Corrugated wall, overhanging roof with a lit edge.
	_rect(img, -98, -48, 68, 48, Palette.SHED)
	for x in range(-97, -30, 3):
		_rect(img, x, -48, 1, 48, Palette.SHED_LIGHT)
	_rect(img, -98, -44, 68, 1, Palette.TOWER)
	for i in range(7):
		_rect(img, -102 + i, -49 - i, 76 - i * 2, 1, Palette.SHED_ROOF)
	_rect(img, -96, -55, 64, 1, Palette.DIGGER_METAL_DARK)
	_rect(img, -102, -48, 76, 1, Palette.DARK_TINT)
	# Rust and a patch: it has been here a while.
	for i in range(16):
		var x := -98 + TileArt.hash2(i, 1, 9) % 68
		var h := 2 + TileArt.hash2(i, 2, 9) % 7
		_rect(img, x, -h, 1, h, Palette.RUST)
	_rect(img, -41, -20, 8, 7, Palette.DIGGER_METAL_DARK)
	_rect(img, -41, -20, 8, 1, Palette.DIGGER_METAL)
	# The doorway: warm light, spilling forward over the floor.
	var door := Rect2i(Garage.DOOR_RECT)
	var x0 := door.position.x
	var y0 := door.position.y
	var w := door.size.x
	_rect(img, x0 - 2, y0 - 2, w + 4, -y0 + 2, Palette.DARK_TINT)
	_rect(img, x0, y0, w, -y0, Palette.WARM)
	_rect(img, x0, y0, w, 3, Palette.WARM_SHADE)
	for i in range(14):
		_rect(img, x0 + (14 - i) / 2 + 2, y0 + 22 + i, w - (14 - i) - 4, 1, Palette.WARM_LIGHT)
	# Inside, in silhouette: shelf, bulb, bench, drums.
	_rect(img, x0 + 4, y0 + 12, 12, 1, Palette.WARM_DARK)
	for i in range(3):
		_rect(img, x0 + 5 + i * 4, y0 + 9 + i % 2, 2, 3 - i % 2, Palette.WARM_DARK)
	_rect(img, x0 + w / 2, y0, 1, 5, Palette.WARM_DARK)
	_rect(img, x0 + w / 2 - 1, y0 + 5, 3, 2, Palette.WARM_LIGHT)
	_rect(img, x0 + w - 13, y0 + 24, 13, 2, Palette.WARM_DARK)
	_rect(img, x0 + w - 11, y0 + 26, 2, 10, Palette.WARM_DARK)
	_rect(img, x0 + w - 3, y0 + 26, 2, 10, Palette.WARM_DARK)
	_rect(img, x0 + 2, y0 + 27, 6, 9, Palette.WARM_DARK)


static func _yard(img: Image) -> void:
	# Fuel tank on the left, crates and a drum on the right.
	_rect(img, -112, -26, 12, 26, Palette.DIGGER_METAL)
	_rect(img, -112, -26, 2, 26, Palette.UI_TEXT)
	_rect(img, -102, -26, 2, 26, Palette.DIGGER_METAL_DARK)
	_rect(img, -112, -18, 12, 2, Palette.DIGGER_METAL_DARK)
	_rect(img, -112, -8, 12, 2, Palette.DIGGER_METAL_DARK)
	_rect(img, -110, -28, 8, 2, Palette.DIGGER_METAL_DARK)
	for box in [Rect2i(-29, -9, 10, 9), Rect2i(-27, -16, 7, 7)]:
		_rect(img, box.position.x, box.position.y, box.size.x, box.size.y, Palette.CRATE_DARK)
		_rect(
			img,
			box.position.x + 1,
			box.position.y + 1,
			box.size.x - 2,
			box.size.y - 2,
			Palette.CRATE
		)
		_rect(img, box.position.x + 1, box.position.y + 1, box.size.x - 2, 1, Palette.CRATE_LIGHT)
		for i in range(box.size.y - 2):
			_rect(img, box.position.x + 1 + i, box.position.y + 1 + i, 1, 1, Palette.CRATE_DARK)
