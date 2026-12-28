class_name RoomArt
## The crew's four rooms (EP2 phase 5, step 2), each baked once into a sprite
## the size of the room's clear inside. Furniture only: the backwall shows
## through, and CrewRoom draws what moves (lamp, water, shard). Code-drawn
## stand-ins for 02-art-brief.md 3b.

const W := 144
const H := 80
## Where each room's lamp hangs and where its shard lies, in room pixels.
const LAMPS := {1: Vector2(72, 22), 2: Vector2(66, 22), 3: Vector2(34, 22), 4: Vector2(48, 24)}
const SHARDS := {1: Vector2(98, 66), 2: Vector2(121, 40), 3: Vector2(114, 64), 4: Vector2(76, 66)}
const WATER_TOP := 54
const HALO := 84

const BRICKS: Array[Vector2i] = [
	Vector2i(97, 76),
	Vector2i(105, 76),
	Vector2i(113, 76),
	Vector2i(122, 76),
	Vector2i(131, 76),
	Vector2i(101, 72),
	Vector2i(109, 72),
	Vector2i(135, 72),
	Vector2i(104, 68)
]
## The four cuts in the seam: corners, going round.
const CUTS: Array = [
	[Vector2(79, 42), Vector2(86, 39), Vector2(89, 47), Vector2(81, 51)],
	[Vector2(94, 34), Vector2(103, 31), Vector2(105, 40), Vector2(97, 44)],
	[Vector2(113, 33), Vector2(120, 35), Vector2(119, 43), Vector2(112, 42)],
	[Vector2(125, 17), Vector2(136, 15), Vector2(138, 25), Vector2(129, 30)],
]

static var _cache := {}


static func room(band: int) -> ImageTexture:
	if not _cache.has(band):
		var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
		match band:
			1:
				_camp(img)
			2:
				_pump(img)
			3:
				_lift(img)
			4:
				_seam(img)
		_cache[band] = ImageTexture.create_from_image(img)
	return _cache[band]


static func halo() -> ImageTexture:
	## The lamp's pool of light on the backwall: three flat steps, their edges
	## broken by a checker like the sky's bands.
	if not _cache.has("halo"):
		var img := Image.create(HALO, HALO, false, Image.FORMAT_RGBA8)
		for y in range(HALO):
			for x in range(HALO):
				var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * HALO * 0.5)
				r += 1.5 if (x + y) & 1 else 0.0
				var step := int(r < 40.0) + int(r < 28.0) + int(r < 16.0)
				if step > 0:
					img.set_pixel(x, y, Color(Palette.WARM_SHADE, 0.09 * step))
		_cache["halo"] = ImageTexture.create_from_image(img)
	return _cache["halo"]


# --- brushes ----------------------------------------------------------------------


static func _r(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


static func _line(img: Image, a: Vector2, b: Vector2, c: Color, thick: int = 1) -> void:
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / maxi(steps, 1)).round()
		_r(img, int(p.x), int(p.y), thick, thick, c)


static func _disc(img: Image, cx: int, cy: int, radius: float, c: Color, hole: float = 0.0) -> void:
	var n := int(ceil(radius))
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var d := Vector2(x, y).length()
			if d <= radius and d >= hole:
				_r(img, cx + x, cy + y, 1, 1, c)


static func _box(img: Image, x: int, y: int, w: int, h: int, ramp: Array) -> void:
	## A solid thing lit from above: dark outline, body, lit top edge.
	_r(img, x, y, w, h, ramp[0])
	_r(img, x + 1, y + 1, w - 2, h - 2, ramp[1])
	_r(img, x + 1, y + 1, w - 2, 1, ramp[2])


static func _post(img: Image, x: int, top: int, bottom: int) -> void:
	_r(img, x, top, 5, bottom - top, Palette.TIMBER[1])
	_r(img, x, top, 1, bottom - top, Palette.TIMBER[2])
	_r(img, x + 4, top, 1, bottom - top, Palette.TIMBER[0])
	for i in range(3):
		var y := top + 6 + TileArt.hash2(x, i, 5) % maxi(bottom - top - 12, 1)
		_r(img, x + 2, y, 1, 4, Palette.TIMBER[0])


static func _beam(img: Image, x: int, y: int, w: int) -> void:
	_r(img, x, y, w, 5, Palette.TIMBER[1])
	_r(img, x, y, w, 1, Palette.TIMBER[2])
	_r(img, x, y + 4, w, 1, Palette.TIMBER[0])
	for i in range(w / 12):
		_r(img, x + 3 + TileArt.hash2(i, y, 6) % (w - 9), y + 2, 5, 1, Palette.TIMBER[0])


static func _floor(img: Image) -> void:
	## Boards laid on the rock.
	_r(img, 0, H - 3, W, 3, Palette.TIMBER[0])
	for x in range(0, W, 18):
		_r(img, x, H - 3, 17, 2, Palette.TIMBER[1])
		_r(img, x, H - 3, 17, 1, Palette.TIMBER[2])


static func _lamp_hook(img: Image, band: int) -> void:
	var at: Vector2 = LAMPS[band]
	_r(img, int(at.x), 5, 1, int(at.y) - 11, Palette.DIGGER_METAL_DARK)


# --- 1: base camp -----------------------------------------------------------------


static func _camp(img: Image) -> void:
	_beam(img, 0, 0, W)
	_post(img, 44, 5, H - 3)
	_post(img, 101, 5, H - 3)
	_floor(img)
	# Five bunks: three up the left wall, two up the right.
	for i in range(3):
		_bunk(img, 3, 12 + i * 21, 40, i, i == 1)
	for i in range(2):
		_bunk(img, 107, 33 + i * 21, 35, i + 3, i == 1)
	for x in [2, 41, 106, 140]:
		_r(img, x, 12 if x < 50 else 30, 2, H - (15 if x < 50 else 33), Palette.CRATE_DARK)
	# A shelf over the short bunks: tins, a clock stopped.
	_r(img, 108, 24, 30, 2, Palette.CRATE_LIGHT)
	_r(img, 108, 26, 30, 1, Palette.CRATE_DARK)
	for i in range(3):
		_box(img, 110 + i * 7, 17 + i % 2, 6, 7 - i % 2, Palette.TIN)
	_disc(img, 133, 20, 3.5, Palette.CRATE_DARK)
	_disc(img, 133, 20, 2.4, Palette.PAPER)
	_r(img, 133, 18, 1, 3, Palette.DARK_TINT)
	# Washing on a line that sags between the posts.
	for x in range(49, 101):
		var sag := int(round(5.0 * (1.0 - pow((x - 75.0) / 26.0, 2.0))))
		_r(img, x, 26 + sag, 1, 1, Palette.UI_TEXT_DIM)
	var cloth := Palette.CLOTH
	for i in range(4):
		var x: int = [51, 58, 83, 91][i]
		var y := 27 + int(round(5.0 * (1.0 - pow((x - 73.0) / 26.0, 2.0))))
		_r(img, x, y, 5, 8, cloth[i])
		_r(img, x + (4 if i % 2 else 2), y + 6, 4, 3, cloth[i])
		_r(img, x, y, 5, 1, Palette.UI_TEXT)
	# The stove, its pipe, the one good pot.
	_r(img, 57, 5, 4, 45, Palette.DIGGER_METAL_DARK)
	_r(img, 57, 5, 1, 45, Palette.DIGGER_METAL)
	_r(img, 56, 34, 6, 2, Palette.DIGGER_METAL_DARK)
	_r(img, 51, 56, 21, 18, Palette.WALL_CHISEL)
	_r(img, 50, 54, 23, 3, Palette.DIGGER_METAL_DARK)
	_r(img, 50, 54, 23, 1, Palette.DIGGER_METAL)
	_r(img, 55, 61, 12, 8, Palette.DARK_TINT)
	for i in range(4):
		_r(img, 56 + i * 3, 62, 1, 6, Palette.DIGGER_METAL_DARK)
	_r(img, 57, 66, 8, 2, Palette.RUST)
	_r(img, 52, 74, 3, 3, Palette.WALL_CHISEL)
	_r(img, 68, 74, 3, 3, Palette.WALL_CHISEL)
	_r(img, 62, 47, 9, 7, Palette.DIGGER_METAL)
	_r(img, 61, 46, 11, 1, Palette.UI_TEXT)
	_r(img, 70, 48, 1, 6, Palette.DIGGER_METAL_DARK)
	# A table with five mugs, and the lunch-tin-shaped gap where Sol sat.
	_r(img, 75, 60, 14, 2, Palette.CRATE_LIGHT)
	_r(img, 75, 62, 14, 1, Palette.CRATE_DARK)
	_r(img, 76, 63, 2, 14, Palette.CRATE)
	_r(img, 86, 63, 2, 14, Palette.CRATE)
	for i in range(5):
		var x := 75 + i * 3 - (i / 3)
		_r(img, x, 57 - i % 2, 2, 3 + i % 2, cloth[i % 4] if i != 2 else Palette.PAPER)
	# The stash: an open tin on the floor, lined with a rag.
	_box(img, 91, 71, 14, 6, Palette.TIN)
	_r(img, 93, 70, 10, 2, Palette.HEART_DARK)
	_lamp_hook(img, 1)


static func _bunk(img: Image, x: int, y: int, w: int, who: int, made: bool) -> void:
	var cloth: Color = Palette.CLOTH[who % 4]
	_r(img, x, y + 12, w, 3, Palette.CRATE)
	_r(img, x, y + 12, w, 1, Palette.CRATE_LIGHT)
	_r(img, x, y + 14, w, 1, Palette.CRATE_DARK)
	_r(img, x + 1, y + 9, w - 2, 3, Palette.UI_TEXT_DIM)
	_r(img, x + 2, y + 7, 7, 3, Palette.PAPER)
	_r(img, x + 2, y + 9, 7, 1, Palette.DIGGER_METAL)
	if made:
		_r(img, x + 10, y + 8, w - 11, 4, cloth)
		_r(img, x + 10, y + 8, w - 11, 1, Palette.DIGGER_METAL)
	else:  # thrown back, one corner hanging
		_r(img, x + 17, y + 7, w - 19, 5, cloth)
		_r(img, x + 15, y + 9, 3, 3, cloth)
		_r(img, x + w - 12, y + 12, 6, 5, cloth)
		_r(img, x + 17, y + 7, w - 19, 1, Palette.DIGGER_METAL)


# --- 2: the pump room --------------------------------------------------------------


static func _pump(img: Image) -> void:
	_beam(img, 0, 0, W)
	_post(img, 4, 5, H)
	_post(img, 90, 5, H)
	var iron := [Palette.WALL_CHISEL, Palette.DIGGER_METAL_DARK, Palette.DIGGER_METAL]
	# Mains along the roof and down into the water.
	_pipe(img, 9, 11, 81, true)
	_pipe(img, 78, 11, 69, false)
	for x in [24, 50, 74]:
		_r(img, x, 10, 3, 8, Palette.DIGGER_METAL_DARK)
		_r(img, x, 10, 3, 1, Palette.DIGGER_METAL)
	# The pump: bed, cylinder, gauge, and a flywheel as tall as a man.
	_box(img, 12, 68, 60, 12, iron)
	_box(img, 47, 42, 20, 27, iron)
	for y in [47, 53, 59]:
		_r(img, 48, y, 18, 1, Palette.WALL_CHISEL)
	_r(img, 54, 18, 6, 25, Palette.DIGGER_METAL_DARK)
	_r(img, 54, 18, 1, 25, Palette.DIGGER_METAL)
	_disc(img, 57, 38, 5.4, Palette.WALL_CHISEL)
	_disc(img, 57, 38, 4.2, Palette.PAPER)
	_line(img, Vector2(57, 38), Vector2(54, 40), Palette.UI_DANGER)
	for i in range(4):
		var v := Vector2.from_angle(PI * 0.25 * i + 0.3) * 17.0
		_line(img, Vector2(28, 52) - v, Vector2(28, 52) + v, Palette.DIGGER_METAL_DARK, 2)
	_disc(img, 28, 52, 20.0, Palette.WALL_CHISEL, 15.4)
	_disc(img, 28, 52, 19.0, Palette.DIGGER_METAL_DARK, 16.4)
	_disc(img, 28, 52, 19.0, Palette.DIGGER_METAL, 18.0)
	_disc(img, 28, 52, 4.0, Palette.DIGGER_METAL)
	_disc(img, 28, 52, 1.6, Palette.WALL_CHISEL)
	_line(img, Vector2(30, 50), Vector2(47, 46), Palette.DIGGER_METAL, 2)
	for i in range(18):
		var x := 13 + TileArt.hash2(i, 3, 8) % 58
		var y := 50 + TileArt.hash2(i, 4, 8) % 26
		for down in range(4):  # only where there is iron to rust
			if img.get_pixel(x, y + down).a > 0.0:
				_r(img, x, y + down, 1, 1, Palette.RUST)
	# The wall gave way: a hollow behind it, still faintly pink.
	for y in range(18, H):
		var ragged := TileArt.hash2(y / 3, 1, 12) % 5
		var half := int(18.0 * sqrt(maxf(0.0, 1.0 - pow((y - 48.0) / 34.0, 2.0)))) + ragged - 2
		if half > 0:
			_r(img, 120 - half, y, half * 2, 1, Palette.DARK_TINT)
			_r(img, 120 - half, y, 2, 1, Palette.UI_TEXT_DIM)
			_r(img, 118 + half, y, 2, 1, Palette.DIGGER_METAL_DARK)
	_disc(img, 121, 41, 9.0, Palette.HEART_DARK)
	_disc(img, 121, 41, 6.5, Palette.DARK_TINT)
	for i in range(9):
		var a := i * 0.7
		var p := Vector2(121, 41) + Vector2.from_angle(a) * (10.0 + i % 3 * 2.0)
		_r(img, int(p.x), int(p.y), 2, 1, Palette.HEART_DEEP)
	# What's left of the bricks.
	for i in range(9):
		var at: Vector2i = BRICKS[i]
		_box(img, at.x, at.y, 7, 4, [Palette.DIGGER_DARK, Palette.RUST, Palette.WARM_DARK])
	_lamp_hook(img, 2)


static func _pipe(img: Image, x: int, y: int, length: int, flat: bool) -> void:
	for i in range(6):
		var c: Color = Palette.DIGGER_METAL_DARK
		if i == 1:
			c = Palette.DIGGER_METAL
		elif i == 5:
			c = Palette.WALL_CHISEL
		if flat:
			_r(img, x, y + i, length, 1, c)
		else:
			_r(img, x + i, y, 1, length, c)


# --- 3: the fallen lift ------------------------------------------------------------


static func _lift(img: Image) -> void:
	_beam(img, 0, 0, 62)
	_beam(img, 118, 0, 26)
	_post(img, 8, 5, H - 3)
	_post(img, 134, 5, H - 3)
	_floor(img)
	# The shaft it came down: dark, with the guide rails sprung out of true.
	_r(img, 62, 0, 56, 26, Palette.DARK_TINT)
	for i in range(28):
		_r(img, 62 + i * 2, 26, 1, 1 + TileArt.hash2(i, 2, 14) % 5, Palette.DARK_TINT)
	for side in range(2):
		var x: int = [66, 111][side]
		var lean: float = [-7.0, 5.0][side]
		_line(img, Vector2(x, 0), Vector2(x, 24), Palette.DIGGER_METAL_DARK, 3)
		_line(img, Vector2(x, 0), Vector2(x, 24), Palette.DIGGER_METAL)
		_line(img, Vector2(x, 24), Vector2(x + lean, 46), Palette.DIGGER_METAL_DARK, 3)
		_line(img, Vector2(x, 24), Vector2(x + lean, 46), Palette.DIGGER_METAL)
	# The cage, on its corner. Drawn square, then sheared over.
	var cage := Image.create(46, 46, false, Image.FORMAT_RGBA8)
	_r(cage, 0, 0, 46, 5, Palette.DIGGER_METAL_DARK)
	_r(cage, 0, 0, 46, 1, Palette.DIGGER_METAL)
	_r(cage, 0, 40, 46, 6, Palette.DIGGER_METAL_DARK)
	_r(cage, 0, 40, 46, 1, Palette.DIGGER_METAL)
	for x in [0, 15, 30, 43]:
		_r(cage, x, 5, 3, 35, Palette.DIGGER_METAL_DARK)
		_r(cage, x, 5, 1, 35, Palette.DIGGER_METAL)
	for i in range(35):
		_r(cage, 3 + i * 40 / 35, 5 + i, 2, 1, Palette.RUST)
		if i > 20:
			_r(cage, 18 + (i * 5) % 11, 5 + i, 1, 1, Palette.WALL_CHISEL)
	for x in range(1, 45, 3):
		_r(cage, x, 21, 1, 1, Palette.RUST)
	for y in range(46):
		for x in range(46):
			var c := cage.get_pixel(x, y)
			if c.a > 0.0:
				var to := Vector2i(62 + x + (45 - y) / 5, 25 + y + x * 7 / 46)
				if to.y < H - 2:
					_r(img, to.x, to.y, 1, 1, c)
	# Its cable: snapped, and piled where it landed.
	_line(img, Vector2(92, 0), Vector2(90, 14), Palette.UI_TEXT_DIM)
	for i in range(3):
		_line(img, Vector2(90, 14), Vector2(87 + i * 3, 18 + i % 2), Palette.UI_TEXT_DIM)
	for ring in range(5):
		var at := Vector2(46 + ring % 2 * 2, 73 - ring * 2)
		for i in range(90):
			var p := (at + Vector2(cos(i * TAU / 90.0) * 13.0, sin(i * TAU / 90.0) * 3.0)).round()
			var front := sin(i * TAU / 90.0) > -0.2
			_r(img, int(p.x), int(p.y), 1, 1, Palette.UI_TEXT_DIM if front else Palette.TOWER)
	_line(img, Vector2(58, 72), Vector2(68, 76), Palette.UI_TEXT_DIM)
	# The winding wheel, down with it. It leans on the wall like Pike did.
	_disc(img, 22, 60, 14.0, Palette.WALL_CHISEL, 10.4)
	_disc(img, 22, 60, 13.0, Palette.DIGGER_METAL_DARK, 11.4)
	_disc(img, 22, 60, 13.0, Palette.DIGGER_METAL, 12.2)
	for i in range(3):
		var v := Vector2.from_angle(PI / 3.0 * i + 0.2) * 11.0
		_line(img, Vector2(22, 60) - v, Vector2(22, 60) + v, Palette.DIGGER_METAL_DARK)
	_disc(img, 22, 60, 2.4, Palette.RUST)
	# Pike's toolbox, open: the stash.
	_box(img, 106, 70, 18, 7, [Palette.LAVA_CRUST, Palette.RUST, Palette.WARM_DARK])
	_line(img, Vector2(123, 69), Vector2(129, 62), Palette.RUST, 2)
	_r(img, 108, 69, 13, 2, Palette.DARK_TINT)
	_line(img, Vector2(126, 76), Vector2(131, 71), Palette.DIGGER_METAL, 2)
	_lamp_hook(img, 3)


# --- 4: the seam -------------------------------------------------------------------


static func _seam(img: Image) -> void:
	_post(img, 5, 5, H - 1)
	_beam(img, 0, 0, 58)
	_post(img, 44, 5, H - 1)
	# The vein runs up the back wall, thicker as it goes.
	for x in range(56, W):
		var t := (x - 56) / 88.0
		var mid := 58.0 - 34.0 * t + 5.0 * sin(x * 0.17) + 2.0 * sin(x * 0.43)
		var half := 3.0 + 15.0 * t + TileArt.hash2(x / 4, 1, 21) % 4
		for y in range(maxi(0, int(mid - half)), mini(H, int(mid + half))):
			var edge := minf(y - (mid - half), mid + half - y)
			var facet := (x * 2 + y * 3 + TileArt.hash2(x / 7, y / 6, 22) % 11) % 23
			var c := Palette.HEART_DARK
			if edge > 2.0:
				c = Palette.HEART_DEEP
			if edge > 4.0 and facet > 13:
				c = Palette.HEART_DARK
			if edge > 3.0 and facet < 2:
				c = Palette.HEART
			_r(img, x, y, 1, 1, c)
	# Four clean cuts, still lit from inside.
	for cut: Array in CUTS:
		var mid: Vector2 = (cut[0] + cut[1] + cut[2] + cut[3]) / 4.0
		var quad := PackedVector2Array()
		for corner: Vector2 in cut:
			quad.append(mid + (corner - mid) * 1.35)
		for y in range(8, 58):
			for x in range(70, W):
				var at := Vector2(x, y)
				if not Geometry2D.is_point_in_polygon(at, quad):
					continue
				# A socket: outlined, its near faces in shade, the rest glowing.
				var c := Palette.HEART_LIGHT
				if not Geometry2D.is_point_in_polygon(at - Vector2(3, 3), quad):
					c = Palette.HEART
				for step: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					if not Geometry2D.is_point_in_polygon(at + step, quad):
						c = Palette.HEART_DARK
				_r(img, x, y, 1, 1, c)
	# A ladder up to the work, two picks, the cart they never filled.
	for y in range(26, H - 1):
		_r(img, 101 - (y - 26) / 6, y, 2, 1, Palette.TIMBER[2])
		_r(img, 111 - (y - 26) / 6, y, 2, 1, Palette.TIMBER[1])
		if y % 7 == 0:
			_r(img, 102 - (y - 26) / 6, y, 10, 2, Palette.TIMBER[1])
	_pick(img, Vector2(56, 77), Vector2(51, 53))
	_pick(img, Vector2(121, 77), Vector2(129, 54))
	_box(
		img, 14, 56, 28, 15, [Palette.WALL_CHISEL, Palette.DIGGER_METAL_DARK, Palette.DIGGER_METAL]
	)
	_r(img, 16, 56, 24, 2, Palette.DARK_TINT)
	for x in range(18, 40, 7):
		_r(img, x, 60, 1, 9, Palette.WALL_CHISEL)
	for x in [20, 36]:
		_disc(img, x, 74, 4.4, Palette.WALL_CHISEL)
		_disc(img, x, 74, 3.0, Palette.DIGGER_METAL)
		_disc(img, x, 74, 1.2, Palette.WALL_CHISEL)
	_r(img, 0, H - 2, 54, 2, Palette.DIGGER_METAL_DARK)
	_r(img, 0, H - 2, 54, 1, Palette.DIGGER_METAL)
	# Chips of it on the ground, under the last piece.
	for i in range(14):
		var x := 62 + TileArt.hash2(i, 5, 23) % 78
		_r(img, x, H - 1 - i % 3, 2, 1 + i % 2, [Palette.HEART_DEEP, Palette.HEART][i % 2])
	_lamp_hook(img, 4)


static func _pick(img: Image, foot: Vector2, head: Vector2) -> void:
	_line(img, foot, head, Palette.TIMBER[2], 2)
	for i in range(-6, 7):
		_r(img, int(head.x) + i, int(head.y) - 1 + absi(i) / 3, 1, 2, Palette.DIGGER_METAL)
