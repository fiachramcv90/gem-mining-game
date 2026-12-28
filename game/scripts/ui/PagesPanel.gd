class_name PagesPanel
extends VBoxContainer
## The Miner's Log's PAGES tab (EP2 phase 5): the crew's pages in order,
## under their bands. A found page is a sheet of paper you read in place; one
## still out there is a dim line, so you always know what is left and where.

const HEIGHT := 440.0

var _count: Label
var _intro: Label
var _scroll: ScrollContainer
var _list: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_count = Label.new()
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_font_size_override("font_size", 18)
	_count.add_theme_color_override("font_color", Palette.UI_GOLD)
	add_child(_count)
	_intro = Label.new()
	_intro.text = (
		"The crew left pages in the rock. Paper marks on your depth rail show"
		+ " how deep, and which side. Pink ones are their rooms."
	)
	_intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro.add_theme_font_size_override("font_size", 13)
	add_child(_intro)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(320, HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)


func open() -> void:
	## Rebuild, scroll to the first page not read yet, and count them read.
	for child in _list.get_children():
		child.free()
	_count.text = "%d of %d pages" % [Story.found_count(), StoryText.PAGES.size()]
	if Story.shard_count() > 0:
		_count.text += "  ·  %d of %d shards" % [Story.shard_count(), StoryText.ROOMS.size()]
	_intro.visible = Story.found_count() == 0
	var edges := GameState.world.band_edges
	var band := -1
	var first_new: Control = null
	for p in StoryText.PAGES:
		if p["band"] != band:
			band = p["band"]
			_list.add_child(
				_small("%s  %d-%d m" % [Readout.BAND_NAMES[band], edges[band], edges[band + 1]])
			)
		if not Story.found.has(p["id"]):
			_list.add_child(_small("Page %d  not found" % p["id"], 0.55))
			continue
		var is_new := not Story.read.has(p["id"])
		var sheet := _sheet(p, is_new)
		_list.add_child(sheet)
		if is_new:
			Story.read[p["id"]] = true
			if first_new == null:
				first_new = sheet
	_scroll.scroll_vertical = 0
	if first_new != null:
		SaveManager.save_now()
		await get_tree().process_frame  # laid out from the next frame on
		if is_instance_valid(first_new):
			_scroll.scroll_vertical = int(first_new.position.y) - 24


func _sheet(p: Dictionary, is_new: bool) -> PanelContainer:
	var sheet := PanelContainer.new()
	# PASS, or a drag that starts on the paper never scrolls the list.
	sheet.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.PAPER
	box.border_color = Palette.UI_GOLD if is_new else Palette.DIGGER_METAL
	box.set_border_width_all(2)
	box.border_width_left = 6
	box.set_content_margin_all(10.0)
	sheet.add_theme_stylebox_override("panel", box)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(words)
	var by := Label.new()
	by.text = "%s, page %d%s" % [p["by"], p["id"], "  NEW" if is_new else ""]
	by.add_theme_font_size_override("font_size", 13)
	by.add_theme_color_override("font_color", Palette.RUST)
	words.add_child(by)
	var text := Label.new()
	text.text = p["text"]
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 16)
	text.add_theme_color_override("font_color", Palette.DARK_TINT)
	words.add_child(text)
	return sheet


func _small(text: String, alpha: float = 1.0) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.modulate = Color(1, 1, 1, alpha)
	return label
