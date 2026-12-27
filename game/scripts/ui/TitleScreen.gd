class_name TitleScreen
extends Control
## The tap-to-start screen (spec §9): title + tap prompt + the silent-switch
## caption (first session only, nudges.audio_hint_shown) + the quiet
## ♥ Support link (spec §15). The screen shows every boot because the
## game-starting tap IS the Web Audio unlock gesture (§11) — the caption is
## dismissed by the act of starting, no interaction of its own. The tree
## stays paused underneath, so nothing gates play beyond the one tap the
## platform needs anyway.

## The §16 debug-overlay toggle: N quick taps in the top-left corner square
## of the title screen (nowhere near the start-tap habit, never a census
## item, invisible to anyone who doesn't know it). Corner taps never start
## the game; constants not knobs — debug plumbing, like Garage.DOOR_RECT.
const DEBUG_CORNER_PX := 56.0
const DEBUG_TOGGLE_TAPS := 5
const DEBUG_TAP_WINDOW_SECS := 1.5

var _caption: Label
var _support: Button
var _motion: Button
var _stick: Button
var _debug_taps := 0
var _debug_last_tap := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.build()

	# A top-level Control added to a CanvasLayer at runtime is NOT auto-sized
	# to the viewport until the first resize fires — and the title is the one
	# screen shown AT BOOT, inside that zero-size window. A zero-size root
	# renders its centred content jammed into the top-left corner (cut off)
	# and, worse, gives the tap-to-start gesture a zero-area target, so the
	# game can't be started at all. Drive our own rect from the viewport and
	# keep it synced, rather than trusting anchors to deliver a size.
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)

	# No backdrop: the live world is the title picture — the outpost at dusk
	# (Backwall turns it to day once play starts), or wherever a restored run
	# left off. Text carries its own outline or plate over it.
	var stack := VBoxContainer.new()
	stack.anchor_right = 1.0
	stack.offset_top = 76.0
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 2)
	add_child(stack)
	stack.add_child(_logo())
	var tagline := Label.new()
	tagline.text = "DIG DEEP · GET HOME"
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 16)
	tagline.add_theme_color_override("font_color", Palette.WARM_LIGHT)
	tagline.add_theme_color_override("font_outline_color", Palette.DARK_TINT)
	tagline.add_theme_constant_override("outline_size", 6)
	stack.add_child(tagline)

	# The prompt sits low, over the ground, on the same plate as the HUD.
	var low := CenterContainer.new()
	low.anchor_right = 1.0
	low.anchor_top = 0.7
	low.anchor_bottom = 0.7
	low.offset_bottom = 90.0
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(low)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UITheme.text_plate(Palette.UI_GOLD, 3))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	low.add_child(plate)
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(vbox)

	var prompt := Label.new()
	prompt.text = "tap to start"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.custom_minimum_size = Vector2(210, 0)
	prompt.add_theme_font_size_override("font_size", 24)
	prompt.add_theme_color_override("font_color", Palette.UI_GOLD)
	vbox.add_child(prompt)

	# The 🔊 caption (spec §9) — plain text: the fallback font has no emoji
	# glyph, and the words carry the nudge.
	_caption = Label.new()
	_caption.text = "flip your phone off silent for sound"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 12)
	_caption.visible = false
	vbox.add_child(_caption)

	# The ♥ Support link (spec §15): quiet, cornered, never a modal.
	# Explicit anchors AND offsets: correct whatever size the parent has at
	# this moment (the session-5 layout lesson, applied to corners too).
	_support = Button.new()
	_support.text = "also on itch.io"
	_support.custom_minimum_size = Vector2(150, 44)
	_corner_layout(_support, true)
	_support.pressed.connect(_on_support)
	add_child(_support)

	# The §7 reduce-motion/shake toggle's settings surface: quiet, cornered,
	# outside the closed hub census; honours prefers-reduced-motion on auto
	# and persists via the save's `settings` key (save_version 3).
	_motion = Button.new()
	_motion.custom_minimum_size = Vector2(170, 44)
	_corner_layout(_motion, false)
	_motion.pressed.connect(_on_motion_toggle)
	add_child(_motion)
	# The EP2 stick-mode toggle sits just above it, same quiet styling.
	_stick = Button.new()
	_stick.custom_minimum_size = Vector2(170, 44)
	_corner_layout(_stick, false, 1)
	_stick.pressed.connect(_on_stick_toggle)
	add_child(_stick)
	_refresh_motion_label()
	Settings.settings_changed.connect(_refresh_motion_label)

	get_tree().paused = true


func _logo() -> Label:
	var title := Label.new()
	title.text = "GEM MINER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_opentype = {"wght": 700}
	title.add_theme_font_override("font", bold)
	title.add_theme_font_size_override("font_size", 62)
	title.add_theme_color_override("font_color", Palette.UI_GOLD)
	title.add_theme_color_override("font_outline_color", Palette.DIGGER_DARK)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Palette.WARM_DARK)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 5)
	return title


func _corner_layout(button: Button, right: bool, row: int = 0) -> void:
	## Pin a corner button to the bottom edge with a 12 px margin, via
	## explicit anchors + offsets (never position-after-preset). `row`
	## stacks buttons upward from the bottom, 48 px apart.
	var w := button.custom_minimum_size.x
	button.anchor_left = 1.0 if right else 0.0
	button.anchor_right = 1.0 if right else 0.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = -12.0 - w if right else 12.0
	button.offset_right = -12.0 if right else 12.0 + w
	button.offset_top = -56.0 - 48.0 * row
	button.offset_bottom = -12.0 - 48.0 * row


func _fit_to_viewport() -> void:
	# TOP_LEFT-anchored (the default) so this explicit rect is authoritative;
	# the full-rect children then fill the real viewport size.
	var rect := get_viewport().get_visible_rect()
	position = Vector2.ZERO
	size = rect.size


func _process(_delta: float) -> void:
	# Evaluated per frame while visible: the save (and with it
	# nudges.audio_hint_shown) loads in Main._ready, AFTER this _ready.
	if visible:
		_caption.visible = not Nudges.audio_hint_shown


func _gui_input(event: InputEvent) -> void:
	# Mouse arrives as a touch too (emulate_touch_from_mouse) — one path.
	if event is InputEventScreenTouch and event.pressed:
		if _handle_debug_tap(event.position):
			return
		_start()


func _handle_debug_tap(pos: Vector2) -> bool:
	## Taps inside the hidden corner square count toward the overlay toggle
	## instead of starting the game (a dead-zone tap is harmless; a player
	## taps the middle of the screen).
	if pos.x > DEBUG_CORNER_PX or pos.y > DEBUG_CORNER_PX:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - _debug_last_tap > DEBUG_TAP_WINDOW_SECS:
		_debug_taps = 0
	_debug_last_tap = now
	_debug_taps += 1
	if _debug_taps >= DEBUG_TOGGLE_TAPS:
		_debug_taps = 0
		DebugOverlay.toggle()
	return true


func _start() -> void:
	if not visible:
		return
	visible = false
	Nudges.mark_audio_hint_shown()
	SaveManager.save_now()
	# This tap IS the Web Audio unlock gesture (spec §11) — the sound layer
	# starts its loops here and nowhere earlier.
	Sfx.unlock()
	get_tree().paused = false


func _on_motion_toggle() -> void:
	Settings.cycle_motion()
	SaveManager.save_now()


func _on_stick_toggle() -> void:
	Settings.toggle_stick()
	SaveManager.save_now()


func _refresh_motion_label() -> void:
	_motion.text = Settings.motion_label()
	_stick.text = Settings.stick_label()


func _on_support() -> void:
	var url: String = GameState.economy.support_url
	if url.is_empty():
		_support.text = "itch.io — coming soon"
		return
	OS.shell_open(url)
