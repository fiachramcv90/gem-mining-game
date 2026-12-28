class_name RadioBanner
extends PanelContainer
## Wren on the radio: her portrait and one line, on the same spot and width
## as the milestone banner but rimmed in radio blue, so the two never read as
## the same voice. The HUD's banner queue decides when it plays.

const WIDTH := Readout.PLATE_W
const FACE_PX := 64.0

var _line: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0.0)
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	var plate := UITheme.text_plate(Palette.RADIO_BLUE, 3)
	plate.content_margin_left = 6.0
	plate.content_margin_bottom = 3.0
	add_theme_stylebox_override("panel", plate)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var face := TextureRect.new()
	face.texture = StoryArt.wren()
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.custom_minimum_size = Vector2(FACE_PX, FACE_PX)
	face.size_flags_vertical = Control.SIZE_SHRINK_END
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face)

	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var who := Label.new()
	who.text = "WREN"
	who.add_theme_font_size_override("font_size", 11)
	who.add_theme_color_override("font_color", Palette.UI_FUEL)
	words.add_child(who)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_size_override("font_size", 16)
	_line.add_theme_color_override("font_color", Palette.UI_TEXT)
	words.add_child(_line)


func show_line(text: String) -> void:
	_line.text = text
	reset_size()


static func hold_secs(text: String) -> float:
	## Time to read it with half an eye on the rock.
	return maxf(2.4, text.length() * 0.075)
