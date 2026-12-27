class_name RobotArt
extends RefCounted
## EP2 phase 2: the digger, painted as pixel maps in code from the "Parts
## kit" board, and rebuilt when an upgrade lands so the shop shows up on the
## machine: the bit changes metal with Drill, a tank grows on its back with
## Fuel, crates stack on top with Cargo, armour bolts on with Hull, and the
## lamp grows with Light. Same one-tile footprint; the hitbox never moves.

const SIZE := Vector2(24, 24)
## Where the hull's top-left sits in the texture; the texture's centre is
## the digger's origin.
const HULL_AT := Vector2i(5, 5)

const SIDE: Array = [
	"...DDDDDDD...",
	"..DGGGGWGD...",
	"..DGGGGGGD...",
	".DDDDDDDDDDD.",
	"DYYYYYYYYYYYD",
	"DYWYYSYYYYYYD",
	"DYYYYSYYYYLYD",
	"DYYYYSYYYYLYD",
	"DOOOOSOOOOOOD",
	"DOOOOSOOOOOOD",
	".DDDDDDDDDDD.",
	".DmMmDDDmMmD.",
	".DMDMD.DMDMD.",
	"..DDD...DDD..",
]
## Digging up or down it turns to face you, pods out to the sides.
const FRONT: Array = [
	"....DDDDDD....",
	"...DGGGGWGD...",
	"..DGGGGGGGGD..",
	".DDDDDDDDDDDD.",
	"DmDYYYYYYYYDmD",
	"DMDYWYYYYWYDMD",
	"DMDYYYSSYYYDMD",
	"DmDLYYSSYYLDmD",
	".DDOOOSSOOODD.",
	"..DOOOOOOOOD..",
	"...DDDDDDDD...",
	"....DmMMmD....",
]

const BIT_LEN := 7
const BIT_FRAMES := 3
## Groove colour per Drill level.
const BIT_TIERS: Array = [
	Palette.DIGGER_METAL_DARK,
	Color8(0x4D, 0x9B, 0xE6),
	Color8(0x30, 0xE1, 0xB9),
	Color8(0xA8, 0x84, 0xF3),
	Color8(0xF9, 0xC2, 0x2B),
]


static func body_image(front: bool, levels: Dictionary) -> Image:
	var img := Image.create(int(SIZE.x), int(SIZE.y), false, Image.FORMAT_RGBA8)
	var at := HULL_AT if not front else HULL_AT + Vector2i(0, 1)
	var hull: int = levels.get("hull", 0)
	if front:
		_add_tank_tops(img, at, levels.get("fuel", 0))
		_add_rack(img, at + Vector2i(7, 0), levels.get("cargo", 0), true)
	else:
		_add_tank(img, at + Vector2i(0, 10), levels.get("fuel", 0))
		_add_rack(img, at + Vector2i(9, 3), levels.get("cargo", 0), false)
	var key := {
		"D": Palette.DIGGER_DARK,
		"Y": Palette.DIGGER_BODY,
		"O": Palette.DIGGER_SHADE,
		"M": Palette.DIGGER_METAL,
		"m": Palette.DIGGER_METAL_DARK,
		"G": Palette.DIGGER_GLASS,
		"W": Palette.PRIZE_GLINT,
		"L": Palette.PRIZE_GLINT if levels.get("light", 0) > 0 else Palette.DIGGER_SHADE,
		# The seam between hull plates only shows once there are plates.
		"S": Palette.DIGGER_DARK if hull > 0 else Palette.DIGGER_BODY,
	}
	TileArt.stamp(img, at, FRONT if front else SIDE, key)
	_add_lamp(img, at, levels.get("light", 0), front)
	if hull > 0:
		_add_armour(img, at, hull, front)
	return img


static func bit_image(level: int, frame: int) -> Image:
	## The drill bit, pointing right: a cone whose grooves step along it
	## frame by frame, so it spins.
	var img := Image.create(BIT_LEN + 2, 9, false, Image.FORMAT_RGBA8)
	var groove: Color = BIT_TIERS[clampi(level, 0, BIT_TIERS.size() - 1)]
	for x in range(BIT_LEN + 2):
		var half := 3 if x < 2 else maxi(0, 3 - (x - 1) / 2)
		for y in range(-half, half + 1):
			var c := Palette.DIGGER_METAL
			if x < 2:
				c = Palette.DIGGER_DARK if x == 0 else Palette.DIGGER_METAL_DARK
			elif posmod(x + y + frame, BIT_FRAMES) == 0:
				c = groove
			elif y == -half:
				c = Palette.UI_TEXT
			img.set_pixel(x, 4 + y, c)
	return img


static func _add_tank(img: Image, foot: Vector2i, level: int) -> void:
	if level <= 0:
		return
	var h := 3 + 2 * mini(level, 3)
	img.fill_rect(Rect2i(foot - Vector2i(3, h), Vector2i(4, h)), Palette.DIGGER_DARK)
	img.fill_rect(Rect2i(foot - Vector2i(2, h - 1), Vector2i(2, h - 2)), Palette.DIGGER_METAL)
	img.fill_rect(Rect2i(foot - Vector2i(1, h - 1), Vector2i(1, h - 2)), Palette.DIGGER_METAL_DARK)
	if level >= 4:
		img.fill_rect(Rect2i(foot - Vector2i(2, h - 3), Vector2i(2, 1)), Palette.UI_FUEL)


static func _add_tank_tops(img: Image, at: Vector2i, level: int) -> void:
	## Seen from the front the tanks stand up behind the shoulders, a pixel
	## taller per Fuel level.
	if level <= 0:
		return
	for side in range(2):
		var x := at.x + (0 if side == 0 else 12)
		var top := at.y + 3 - level
		img.fill_rect(Rect2i(x, top, 2, level + 1), Palette.DIGGER_DARK)
		img.fill_rect(Rect2i(x + 1 - side, top + 1, 1, level), Palette.DIGGER_METAL)
		if level >= 4:
			img.set_pixel(x + 1 - side, top + 2, Palette.UI_FUEL)


static func _add_lamp(img: Image, at: Vector2i, level: int, front: bool) -> void:
	## Level 1 lights the lamp (the "L" pixels); each level after adds a row.
	var rows := [5, 6] if front else [5, 8]
	for i in range(mini(level - 1, rows.size())):
		img.set_pixelv(at + Vector2i(10, rows[i]), Palette.PRIZE_GLINT)
		if front:
			img.set_pixelv(at + Vector2i(3, rows[i]), Palette.PRIZE_GLINT)


static func _add_rack(img: Image, foot: Vector2i, level: int, front: bool) -> void:
	if level <= 0:
		return
	var w := 6 if front else 3 + mini(level, 2)
	var h := 1 + level
	var left := foot.x - (w / 2 if front else w - 3)
	var r := Rect2i(left, foot.y - h, w, h)
	img.fill_rect(r, Palette.CRATE_DARK)
	img.fill_rect(Rect2i(r.position, Vector2i(w, 1)), Palette.CRATE_LIGHT)
	img.fill_rect(Rect2i(r.position + Vector2i(1, 1), Vector2i(w - 2, h - 1)), Palette.CRATE)
	if h >= 4:  # a second crate on the first
		img.fill_rect(Rect2i(r.position + Vector2i(0, h / 2), Vector2i(w, 1)), Palette.CRATE_DARK)


static func _add_armour(img: Image, at: Vector2i, level: int, front: bool) -> void:
	# Rivets first, then steel along the skirt, then the shoulders.
	var right := 10 if front else 11
	var left := 3 if front else 1
	for p in [Vector2i(left, 8), Vector2i(right, 8)]:
		img.set_pixelv(at + p, Palette.PRIZE_GLINT)
	if level >= 2:
		img.fill_rect(
			Rect2i(at + Vector2i(left, 9), Vector2i(right - left + 1, 1)), Palette.DIGGER_METAL
		)
	if level >= 3:
		for p in [Vector2i(left, 4), Vector2i(right, 4)]:
			img.set_pixelv(at + p, Palette.DIGGER_METAL)
	if level >= 4:
		img.fill_rect(
			Rect2i(at + Vector2i(left, 4), Vector2i(right - left + 1, 1)), Palette.DIGGER_METAL
		)
