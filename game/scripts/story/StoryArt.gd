class_name StoryArt
## Code-drawn stand-ins for the Deep Crew art brief (02-art-brief.md, 3a and
## 3c). Swap in generated PNGs here if the owner makes any.

## Wren, 59, at the radio. 32x32.
const WREN := [
	"....................kkkk........",
	"...................kkhhkk.......",
	".............kkkkkkkHHhhkk......",
	"...........kkGGGGGkkHhhhhk......",
	"..........kGGhhhhhGGkhhhhk......",
	".........kGhHHHHHHhhGkhhkk......",
	"........kGHHhhhhhhhhhGkkk.......",
	".......khGhhddhhhhhhhGkk........",
	".......kGhddhhhhhhdhhhGk........",
	".......khdhsssssSShdhhhk........",
	"......khhhsssssssSShdhhhk.......",
	"......khhhssssssssSSkkkkk.......",
	"......khdddsssdddsSkkGGkk.......",
	"......ksssssssssssskmmgGk.......",
	"......ksskwsssskwskGggggGk......",
	"......ksskssSssksSkGggggGk......",
	"......ksSsSsSsSsSskGggygGk......",
	".......ssssSSssssskGggggGk......",
	".......sccssssssccskGggGk.......",
	"........ssssssssssSkkGGkk.......",
	"........ssrsssrsmmkSkkkk........",
	".........ssrrrsskkkkk...........",
	"..........ssSSSSkkkk............",
	"...........sSSSSSSkkk...........",
	".........JkjSSSSSSjjjkk.........",
	".......kkJJjjwwjjjjjDjjkk.......",
	".....kkkJJJJJwwjjjjjDDDjkkk.....",
	".....kjJjJJJJJjjjjjjDDDDDDk.....",
	"....kkJjjJJJJkjjjjjjjDDDDDkk....",
	"....kjjjjjJJJJjjjjjjjDDDDDDk....",
	"...kkjjjjjjjJkjjjjjjjDDDDDDkk...",
	"...kjjjjjjjjjJjjjjjjjDDDDDDDk...",
]
const WREN_KEY := {
	"k": Palette.DARK_TINT,
	"h": Palette.DIGGER_METAL,
	"H": Palette.UI_TEXT,
	"d": Palette.UI_TEXT_DIM,
	"s": Palette.WARM_LIGHT,
	"S": Palette.SKIN_SHADE,
	"c": Palette.SKIN_BLUSH,
	"g": Palette.UI_BUTTON_BG,
	"G": Palette.UI_PANEL_BORDER,
	"m": Palette.DIGGER_METAL,
	"j": Palette.RADIO_BLUE,
	"J": Palette.UI_FUEL,
	"D": Palette.UI_BUTTON_HOVER,
	"w": Color.WHITE,
	"r": Palette.RUST,
	"y": Palette.WARM,
}

## A torn page, writing on it, a tea stain.
const PAGE := [
	"  kkkkkkkkk ",
	" kwwwwwwwwkk",
	" kwllllwwwcc",
	" kwwwwwwwwwk",
	" kwlllllllwk",
	" kwwwwwwwwwk",
	" kwllllllwwk",
	"kwwwwwwwwwk ",
	"kwlllllwbbk ",
	"kwwwwwwwbbk ",
	"kkwllllwwwk ",
	" kkwwwwwkkk ",
	"  kkkkkkk   ",
]
const PAGE_KEY := {
	"k": Palette.DARK_TINT,
	"w": Palette.PAPER,
	"l": Palette.UI_TEXT_DIM,
	"c": Palette.DIGGER_METAL,
	"b": Palette.CRATE_LIGHT,
}

static var _cache := {}


static func wren() -> ImageTexture:
	return _texture("wren", WREN, WREN_KEY)


static func page() -> ImageTexture:
	return _texture("page", PAGE, PAGE_KEY)


static func _texture(name: String, rows: Array, key: Dictionary) -> ImageTexture:
	if not _cache.has(name):
		var size := TileArt.rows_size(rows)
		var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		TileArt.stamp(img, Vector2i.ZERO, rows, key)
		_cache[name] = ImageTexture.create_from_image(img)
	return _cache[name]
