class_name TileArt
extends RefCounted
## The §7 sprite painter for things set IN the rock (EP2 phase 2). The rock
## itself is rock.gdshader's; this paints the small pieces the shader lays
## over it, as pixel maps in code on the Resurrect-64 palette: one
## silhouette per gem tier, the prize star, the gas pocket, the cracks of
## unstable rock, and the little motifs (fossils, roots, stalactites).
## Deterministic and cheap: painted once at boot.

const PX := 16

## One silhouette per tier — shape tells the tier before colour does, so a
## stone at the edge of the light reads for colour-blind players too.
## o outline, d deep, l light, g glint. Tiers 1..5, then the prize.
const GEMS: Array = [
	[  # T1 nugget
		"...oooo...",
		".oogllloo.",
		".ogllllddo",
		"olllllddddo",
		"ollllddddo",
		"olllddddo.",
		".oddddddo.",
		"..oooooo..",
	],
	[  # T2 prism
		"....oo....",
		"...ogdo...",
		"..ollldo..",
		".olllldddo",
		".ollllddo.",
		".ollllddo.",
		".ollllddo.",
		".ollllddo.",
		".olllldddo",
		"..olldddo.",
		"...oldo...",
		"....oo....",
	],
	[  # T3 brilliant
		"..oooooooo..",
		".oglllldddo.",
		"ollllllddddo",
		"oooooooooooo",
		"olllllddddo.",
		".olllldddo..",
		"..olllddo...",
		"...olddo....",
		"....oo......",
	],
	[  # T4 cluster
		".....oo.....",
		"....ogdo....",
		"....olldo...",
		".oo.olldo...",
		"oglooldo.oo.",
		"ollooldoogdo",
		"olldolldoldo",
		"olldolldoldo",
		"olddolddoddo",
		".oooooooooo.",
	],
	[  # T5 heart
		"..ooo..ooo..",
		".oglloolldo.",
		"olllllllllddo",
		"ollllllldddo",
		"olllllldddo.",
		".olllldddo..",
		"..ollddo....",
		"...oddo.....",
		"....oo......",
	],
	[  # The prize star
		"......oo......",
		".....oggo.....",
		".....oglo.....",
		"....ogglo.....",
		"..ooogglooo...",
		"oogggggglllloo",
		"ogglllllllddoo",
		"..ooollldoo...",
		"....olldo.....",
		".....oldo.....",
		".....oddo.....",
		"......oo......",
	],
]

## Motifs as ramp indices (1 dark, 2 mid, 3 light), 0/space = nothing.
## Order is the shaders' decal index.
const DECALS: Array = [
	[  # 0 roots, hanging
		"  2   2    2    ",
		"  2   22   2    ",
		"  22   2   12   ",
		"   2   2    2   ",
		"   21  1    2   ",
		"   2   2   12   ",
		"   2   2   1    ",
		"   1    2       ",
		"        1       ",
	],
	[  # 1 stalactites
		" 3222 32222  321",
		" 3221 32221  321",
		"  321  3221   2 ",
		"  321  322    1 ",
		"   2   321      ",
		"   1    21      ",
		"        2       ",
		"        1       ",
	],
	[  # 2 pebbles in the soil
		"",
		"",
		"",
		"    1111        ",
		"   133221       ",
		"   132221       ",
		"    1111   111  ",
		"          13321 ",
		"          12221 ",
		"     111   111  ",
		"    13321       ",
		"    12221       ",
		"     111        ",
	],
	[  # 3 mushrooms, standing
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"    333         ",
		"   33222    33  ",
		"   22221   3322 ",
		"     3     2221 ",
		"     3      3   ",
		"  3  2      3   ",
		" 332 2      2   ",
		"  2  2      2   ",
	],
	[  # 4 rubble, fallen
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"      33        ",
		"     3222    3  ",
		"  3 322221  322 ",
		" 32232221  32221",
	],
	[  # 5 ammonite
		"",
		"",
		"    11111       ",
		"  113333311     ",
		"  133111331     ",
		" 1331222131     ",
		" 1312333131     ",
		" 1312313131     ",
		" 1312133131     ",
		" 1331222331     ",
		"  133111131     ",
		"  113333311     ",
		"    11111       ",
	],
	[  # 6 bones
		"",
		"",
		"",
		"  11            ",
		" 1331           ",
		" 13331      11  ",
		"  133311111133  ",
		"   13333333331  ",
		"    1111111333  ",
		"            11  ",
		"   3 3 3 3      ",
		"   3 3 3 3 3    ",
		"   13131313     ",
	],
	[  # 7 a lost cog
		"",
		"",
		"",
		"     1 11 1     ",
		"    13133131    ",
		"    13333331    ",
		"   1332112331   ",
		"    131  131    ",
		"    131  131    ",
		"   1332112331   ",
		"    12222221    ",
		"    12122121    ",
		"     1 11 1     ",
	],
]

## Freed stones by tier and loose blocks by band, painted once and shared.
static var _gem_textures := {}
static var _rock_textures := {}


static func hash2(x: int, y: int, salt: int) -> int:
	## Small deterministic pixel hash (art only — worldgen has its own).
	var h := (x * 374761393 + y * 668265263 + salt * 2246822519) & 0x7FFFFFFF
	h = (h ^ (h >> 13)) * 1274126177 & 0x7FFFFFFF
	return (h ^ (h >> 16)) & 0x7FFFFFFF


static func stamp(img: Image, at: Vector2i, rows: Array, key: Dictionary) -> void:
	## Paint a pixel map: each character looks up its colour in `key`;
	## characters not in it are left alone.
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			var p := at + Vector2i(x, y)
			if key.has(row[x]) and Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
				img.set_pixelv(p, key[row[x]])


static func rows_size(rows: Array) -> Vector2i:
	var w := 0
	for row: String in rows:
		w = maxi(w, row.length())
	return Vector2i(w, rows.size())


static func gem_key(tier: int) -> Dictionary:
	return {
		"o": Palette.GEM_BED,
		"d": Palette.gem_deep(tier),
		"l": Palette.gem_light(tier),
		"g": Palette.PRIZE_GLINT,
	}


static func paint_gem(img: Image, col: int, tier: int) -> void:
	var rows: Array = GEMS[tier - 1]
	var at := Vector2i(col * PX, 0) + (Vector2i(PX, PX) - rows_size(rows)) / 2
	# Crumbs of the same stone in the rock around it tie a vein together.
	for i in range(5):
		var p := Vector2i(hash2(i, tier, 3) % PX, hash2(tier, i, 7) % PX)
		img.set_pixelv(Vector2i(col * PX, 0) + p, Palette.gem_deep(tier))
	stamp(img, at, rows, gem_key(tier))


static func gem_texture(tier: int) -> ImageTexture:
	## The freed stone, for GemPickup: the same silhouette the tile showed.
	if _gem_textures.has(tier):
		return _gem_textures[tier]
	var rows: Array = GEMS[tier - 1]
	var size := rows_size(rows)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	stamp(img, Vector2i.ZERO, rows, gem_key(tier))
	_gem_textures[tier] = ImageTexture.create_from_image(img)
	return _gem_textures[tier]


static func paint_gas(img: Image, col: int) -> void:
	## The gas tell (spec §5/§7): a cracked vent in the rock, seep glowing
	## inside it. The rising wisps are the shader's; darkness hides both (§6).
	const VENT := [
		"    k      k    ",
		"   kk     kk    ",
		"  kskk   kkk k  ",
		" kksgkkkkkskkk  ",
		"kksggskkksggskk ",
		" kksggggggggskkk",
		"  kkssgggsskkk  ",
		"   kkkkskkkk k  ",
		"  k   kkk    k  ",
	]
	var key := {"k": Palette.GEM_BED, "s": Palette.GAS_SHADE, "g": Palette.GAS_DEEP}
	stamp(img, Vector2i(col * PX, PX - VENT.size()), VENT, key)


static func paint_unstable(img: Image, col: int, band: int) -> void:
	## The cave-in tell (spec §5/§7): rock split clean through by a jagged
	## crack with a pale broken lip — "do not undermine".
	var x := PX / 2 - 1
	var ox := col * PX
	for y in range(PX):
		x = clampi(x + (hash2(3, y, col) % 3 - 1) * (1 + y % 2), 3, PX - 5)
		for i in range(3 if y % 4 != 0 else 2):
			img.set_pixel(ox + x + i, y, Palette.GEM_BED)
		img.set_pixel(ox + x - 1, y, Palette.band_rim(band))
		if y == 5 or y == 11:
			var side := 1 if y == 5 else -1
			for i in range(1, 6):
				var bx := clampi(x + 1 + side * (i + 1), 0, PX - 1)
				img.set_pixel(ox + bx, y + i / 2, Palette.GEM_BED)
				if i % 2 == 0:
					img.set_pixel(ox + bx, y + i / 2 - 1, Palette.band_rim(band))


static func decal_texture() -> ImageTexture:
	var img := Image.create(DECALS.size() * PX, PX, false, Image.FORMAT_R8)
	for i in range(DECALS.size()):
		for y in range(DECALS[i].size()):
			var row: String = DECALS[i][y]
			for x in range(mini(row.length(), PX)):
				img.set_pixel(i * PX + x, y, Color8(row[x].to_int(), 0, 0))
	return ImageTexture.create_from_image(img)


static func falling_rock_texture(band: int) -> ImageTexture:
	## One loose block for CaveInRock: chipped corners, the band's own ramp,
	## the same crack the tile showed.
	if _rock_textures.has(band):
		return _rock_textures[band]
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	for y in range(PX):
		for x in range(PX):
			var edge := mini(mini(x, PX - 1 - x), mini(y, PX - 1 - y))
			var corner := mini(x, PX - 1 - x) + mini(y, PX - 1 - y)
			if corner < 3 or (edge == 0 and hash2(x, y, 5) % 4 == 0):
				continue
			var tone := hash2(x / 3, y / 3, band) % 6
			var c := Palette.band_mid(band)
			if tone <= 1 or y >= PX - 3:
				c = Palette.band_dark(band)
			elif tone == 5 or y <= 1:
				c = Palette.band_light(band)
			img.set_pixel(x, y, Palette.band_deep(band) if edge == 0 else c)
	paint_unstable(img, 0, band)
	_rock_textures[band] = ImageTexture.create_from_image(img)
	return _rock_textures[band]
