class_name HUD
extends CanvasLayer
## The three-pressures HUD (spec §1) + the surface hub — the complete §9
## census: the four core actions (sell · refuel/repair · upgrade · descend)
## + the Miner's Log button + the ♥ Support corner + the 💾 save-safety
## corner — plus the single run-lost outcome screen, the milestone banner,
## the first-descent ghost line, and the tap-to-start screen. Built in
## code, themed by UITheme (§7 feedback #4). The hub opens by flying into
## the GARAGE (feedback #3 — Garage.gd calls open_hub(); the old SURFACE
## HUB button is gone, the census is unchanged). process_mode is ALWAYS so
## hub buttons work while the tree is paused.

## The ghost line's lifecycle (spec §9): armed until the first descent,
## showing until the first dig or the backstop, then done for good —
## "first run" is derived from an empty dug delta, never a save flag.
enum GhostState { ARMED, SHOWING, DONE }

const BANNER_TOP := 136.0
const BANNER_FADE_IN := 0.25
const BANNER_HOLD := 2.2
const BANNER_FADE_OUT := 0.5
## Wren keeps quiet this long after a hit, and below this much hull.
const RADIO_QUIET_MSEC := 2500
const RADIO_MIN_HULL := 0.3

var _readout: Readout
var _hub_panel: Control
var _hub_wallet: Label
var _hub_cargo: Label
var _sell_button: Button
var _shop: UpgradeShop
var _shop_panel: Control
var _save_corner: SaveCorner
var _support_corner: SupportCorner
var _log_screen: MinersLogScreen
var _log_panel: Control
var _lost_panel: Control
var _lost_reason: Label
var _title: TitleScreen

# The milestone banner (spec §8): one terse line, faded in and out over the
# action — never a modal, you may be dodging lava. Queued so simultaneous
# awards read one at a time.
var _banner: Label
var _banner_queue: Array[String] = []
var _banner_playing := false
## Wren's lines (EP2 phase 5) take turns on the same spot. Milestones go
## first; a waiting line holds until nothing is trying to kill you.
var _radio: RadioBanner
var _last_hit_msec := -RADIO_QUIET_MSEC
var _log_button: Button

var _ghost_line: Label
var _ghost_state := GhostState.ARMED
var _ghost_clock := 0.0

## The EP1 in-run consumables corner (spec C3). Main hands it the ToolRunner
## via set_tool_runner() after the scene wires up (HUD's child _ready runs
## before Main's _ready, so _consumables_hud already exists).
var _consumables_hud: ConsumablesHUD

## The shared panel theme (feedback #4), built once.
var _theme: Theme

## Edge detector for the round-trip pulse's bonus warning beep (spec §7:
## the visual pulse is the teacher; audio is additive).
var _fuel_pulsing := false

@onready var stick: VirtualStick = $VirtualStick


func _ready() -> void:
	_theme = UITheme.build()

	# The in-run instrument cluster + depth rail (EP2 phase 4): redraws
	# itself every frame.
	_readout = Readout.new()
	add_child(_readout)

	_hub_panel = _build_hub_panel()
	add_child(_hub_panel)

	_shop = UpgradeShop.new()
	_shop.closed.connect(_close_shop)
	_shop_panel = _center_wrap(_shop)
	add_child(_shop_panel)

	_log_screen = MinersLogScreen.new()
	_log_screen.closed.connect(_close_log)
	_log_panel = _center_wrap(_log_screen)
	add_child(_log_panel)

	_save_corner = SaveCorner.new()
	_save_corner.theme = _theme
	add_child(_save_corner)

	_support_corner = SupportCorner.new()
	_support_corner.theme = _theme
	add_child(_support_corner)

	_lost_panel = _build_lost_panel()
	add_child(_lost_panel)

	_banner = _build_banner()
	add_child(_banner)
	_radio = RadioBanner.new()
	_radio.position = Vector2(Readout.PLATE_POS.x, BANNER_TOP)
	add_child(_radio)

	_ghost_line = _build_ghost_line()
	add_child(_ghost_line)

	# The EP1 consumables corner (spec C3): built before Main wires `tools`.
	_consumables_hud = ConsumablesHUD.new()
	_consumables_hud.theme = _theme
	add_child(_consumables_hud)

	# The tap-to-start screen sits over everything (spec §9): it pauses the
	# tree in its _ready and the game-starting tap releases it.
	_title = TitleScreen.new()
	add_child(_title)

	GameState.run_lost.connect(_on_run_lost)
	GameState.cargo_sold.connect(_on_cargo_sold)
	GameState.tile_dug.connect(_on_first_dig)
	MinersLog.milestone_earned.connect(_on_milestone_earned)
	Story.page_found.connect(_on_page_found)
	Story.shard_found.connect(_on_shard_found)
	GameState.hazard_survived.connect(
		func(_kind: String, _amount: float) -> void: _last_hit_msec = Time.get_ticks_msec()
	)
	# The EP1 post-run compare (spec L5-C): a non-blocking banner on a new
	# best haul, at the surface where banking happens — never a mid-run modal.
	Leaderboard.best_haul_improved.connect(_on_best_haul_improved)


func _process(delta: float) -> void:
	_tick_ghost_line(delta)
	_tick_fuel_warning()
	_play_next_banner()  # a radio line may have been waiting for calm
	# The cluster, rail and gear slots are in-run instruments: hidden while
	# the title, hub, shop, log or run-lost screen owns the player (the
	# title has no backdrop to cover them).
	_readout.visible = is_idle()
	_consumables_hud.visible = is_idle()
	# Mid-line when a tall panel opens: finish it below, not over its tabs.
	var top := is_idle() or _hub_panel.visible
	_radio.position.y = BANNER_TOP if top else get_viewport().get_visible_rect().size.y - 80.0


func set_tool_runner(runner: ToolRunner) -> void:
	## Main hands over the per-scene consumables actuator (spec C3/C4).
	_consumables_hud.tools = runner


func is_idle() -> bool:
	## No screen is claiming the player — the garage doorway may open the hub.
	return (
		not _title.visible
		and not _hub_panel.visible
		and not _shop_panel.visible
		and not _log_panel.visible
		and not _lost_panel.visible
	)


func on_title() -> bool:
	return _title.visible


func _roundtrip_pulse_active() -> bool:
	## The round-trip warning condition (spec §9) — one definition, shared
	## with the gauge that draws the pulse.
	return Readout.roundtrip_pulse_active()


func _tick_fuel_warning() -> void:
	# One beep per crossing into the pulse — the gauge itself keeps pulsing.
	var pulsing := _roundtrip_pulse_active()
	if pulsing and not _fuel_pulsing:
		Sfx.play("warning")
	_fuel_pulsing = pulsing


# --- placeholder surface hub --------------------------------------------------


func _center_wrap(panel: Control) -> Control:
	## True centring at any viewport size: a full-rect CenterContainer that
	## ignores mouse itself (the stick keeps working around the panel).
	## The shared theme rides on the wrap so every panel inherits it.
	var wrap := CenterContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.visible = false
	wrap.theme = _theme
	wrap.add_child(panel)
	return wrap


func _build_hub_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "GARAGE"
	UITheme.style_title(title)
	vbox.add_child(title)

	_hub_wallet = Label.new()
	_hub_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hub_wallet.add_theme_color_override("font_color", Palette.UI_GOLD)
	vbox.add_child(_hub_wallet)

	_hub_cargo = Label.new()
	_hub_cargo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_hub_cargo)

	vbox.add_child(HSeparator.new())

	_sell_button = _hub_action("SELL CARGO", _on_sell)
	vbox.add_child(_sell_button)
	vbox.add_child(_hub_action("REFUEL + REPAIR (free)", _on_refuel))
	vbox.add_child(_hub_action("UPGRADES", _open_shop))
	# The one new button 0012 is allowed (spec §8) — the census is complete.
	_log_button = _hub_action("MINER'S LOG", _open_log)
	vbox.add_child(_log_button)
	vbox.add_child(_hub_action("DESCEND", _close_hub))
	return _center_wrap(panel)


func _hub_action(label: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(0, 48)
	button.pressed.connect(handler)
	button.pressed.connect(func() -> void: Sfx.play("click"))
	return button


func open_hub() -> void:
	## The garage doorway's entry point (feedback #3) — the hub panel itself
	## is the unchanged §9 census.
	_refresh_hub_labels()
	_hub_panel.visible = true
	get_tree().paused = true


func _close_hub() -> void:
	_hub_panel.visible = false
	get_tree().paused = false


func _open_shop() -> void:
	_hub_panel.visible = false
	_shop.refresh()
	_shop_panel.visible = true


func _close_shop() -> void:
	_shop_panel.visible = false
	_refresh_hub_labels()
	_hub_panel.visible = true


func _open_log() -> void:
	_hub_panel.visible = false
	_log_screen.open()
	_log_panel.visible = true


func _close_log() -> void:
	_log_panel.visible = false
	_refresh_hub_labels()
	_hub_panel.visible = true


func _on_sell() -> void:
	GameState.sell_cargo()


func _on_refuel() -> void:
	GameState.refuel_repair()
	_refresh_hub_labels()


func _on_cargo_sold(value: int) -> void:
	## The sell celebration (session-1 device feedback): the ratchet must
	## READ — a "+$" float over a gold pop on the banked total. Grey-box;
	## the full juice pass is spec §7.
	_refresh_hub_labels()
	if value <= 0:
		return
	_flash_banked(value)


func _flash_banked(value: int) -> void:
	var float_label := Label.new()
	float_label.text = "+$%d" % value
	float_label.add_theme_font_size_override("font_size", 22)
	float_label.modulate = Color(1.0, 0.85, 0.3)
	float_label.add_theme_color_override("font_outline_color", Palette.DARK_TINT)
	float_label.add_theme_constant_override("outline_size", 6)
	float_label.position = Vector2(_hub_wallet.size.x * 0.5 - 24.0, -12.0)
	_hub_wallet.add_child(float_label)
	var rise := create_tween()
	rise.set_parallel(true)
	rise.tween_property(float_label, "position:y", -40.0, 1.1)
	rise.tween_property(float_label, "modulate:a", 0.0, 1.1).set_ease(Tween.EASE_IN)
	rise.chain().tween_callback(float_label.queue_free)

	_hub_wallet.pivot_offset = _hub_wallet.size * 0.5
	var pop := create_tween()
	pop.set_parallel(true)
	pop.tween_property(_hub_wallet, "scale", Vector2.ONE, 0.4).from(Vector2(1.4, 1.4))
	pop.tween_property(_hub_wallet, "modulate", Color.WHITE, 0.6).from(Color(1.0, 0.85, 0.3))


func _refresh_hub_labels() -> void:
	_hub_wallet.text = "banked  $%d" % Wallet.money
	var value := GameState.cargo_value()
	_hub_cargo.text = "cargo  %d gems worth $%d" % [GameState.cargo.size(), value]
	_sell_button.text = "SELL CARGO — $%d" % value
	_sell_button.disabled = GameState.cargo.is_empty()
	var unread := Story.unread_count()
	_log_button.text = "MINER'S LOG" + (" · %d NEW" % unread if unread > 0 else "")


# --- the single run-lost outcome (spec §1) ------------------------------------


func _build_lost_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(320, 0)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "RUN LOST"
	UITheme.style_title(title, Palette.UI_DANGER)
	vbox.add_child(title)

	_lost_reason = Label.new()
	_lost_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lost_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lost_reason)

	var detail := Label.new()
	detail.text = "cargo forfeited — wallet and upgrades are safe"
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 12)
	vbox.add_child(detail)

	vbox.add_child(_hub_action("BACK TO THE SURFACE", _dismiss_lost))
	return _center_wrap(panel)


func _on_run_lost(reason: String, _cargo_lost: int) -> void:
	# The death-reason line is permanent UI (spec §9) — the fuel variant
	# ("ran dry below ground — the climb home costs fuel too") closes the
	# round-trip lesson at the one moment it has full attention.
	_lost_reason.text = reason
	_lost_panel.visible = true
	get_tree().paused = true


func _dismiss_lost() -> void:
	_lost_panel.visible = false
	get_tree().paused = false


# --- the milestone banner (spec §8) --------------------------------------------


func _build_banner() -> Label:
	var banner := Label.new()
	# Under the instrument cluster, the cluster's width (clear of the EP1
	# gear slots on the right), on a gold-rimmed plate (EP2 phase 4: plates
	# behind all text — gold on sky was illegible). Offsets, not position
	# (the label is still 0×0 in _ready).
	banner.set_anchors_preset(Control.PRESET_TOP_LEFT)
	banner.offset_left = Readout.PLATE_POS.x
	banner.offset_right = Readout.PLATE_POS.x + Readout.PLATE_W
	banner.offset_top = BANNER_TOP
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 16)
	banner.add_theme_color_override("font_color", Palette.UI_GOLD)
	banner.add_theme_stylebox_override("normal", UITheme.text_plate(Palette.UI_GOLD, 3))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	return banner


func _on_milestone_earned(_id: String, line: String) -> void:
	if line.is_empty():
		return
	_banner_queue.append(line)
	_play_next_banner()


func _play_next_banner() -> void:
	if _banner_playing:
		return
	# Wren gets to finish what she says at the lift; if it turns dangerous she
	# goes quiet, and the banners carry on.
	var hold := Story.mid_confession() and _radio_clear()
	if not _banner_queue.is_empty() and not hold:
		_banner.text = _banner_queue.pop_front()
		_play_banner(_banner, BANNER_HOLD)
	elif _radio_clear() and Story.has_line():
		var line := Story.next_line()
		_radio.show_line(line)
		_play_banner(_radio, RadioBanner.hold_secs(line))
		Sfx.play("radio")


func _play_banner(plate: Control, hold: float) -> void:
	_banner_playing = true
	var t := create_tween()
	t.tween_property(plate, "modulate:a", 1.0, BANNER_FADE_IN)
	t.tween_interval(hold)
	t.tween_property(plate, "modulate:a", 0.0, BANNER_FADE_OUT)
	t.tween_callback(_on_banner_done)


func _radio_clear() -> bool:
	## Nothing is trying to kill you: Wren may talk. At the garage, always.
	if _hub_panel.visible:
		return true
	return (
		is_idle()
		and not _roundtrip_pulse_active()
		and GameState.hull >= RADIO_MIN_HULL * float(Upgrades.hull_capacity())
		and Time.get_ticks_msec() - _last_hit_msec >= RADIO_QUIET_MSEC
	)


func _on_page_found(id: int) -> void:
	_banner_queue.append("PAGE FOUND. It's in %s's writing." % StoryText.page(id)["by"])
	_play_next_banner()


func _on_shard_found(_band: int) -> void:
	_banner_queue.append("SHARD FOUND. %d of %d." % [Story.shard_count(), StoryText.ROOMS.size()])
	_play_next_banner()


func _on_banner_done() -> void:
	_banner_playing = false
	_play_next_banner()


func _on_best_haul_improved(value: int) -> void:
	## Only at the surface (spec L5-C: on the sell/surface screen, never a
	## mid-run modal) — a mid-descent hauler record updates silently and shows
	## on the next surfacing. Reuses the milestone banner + a gold beat.
	if GameState.depth > 0:
		return
	var line := "NEW BEST HAUL  $%d" % value
	if Leaderboard.best_rank() > 0:
		line += "  —  #%d" % Leaderboard.best_rank()
	_banner_queue.append(line)
	_play_next_banner()
	Juice.flash(Palette.UI_GOLD, 0.18)
	Juice.shake(0.25)


# --- the controls ghost line (spec §9) -------------------------------------------


func _build_ghost_line() -> Label:
	var ghost := Label.new()
	ghost.text = "push to fly · hold into rock to dig"
	ghost.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ghost.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ghost.offset_top = 300.0
	ghost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghost.add_theme_font_size_override("font_size", 14)
	ghost.add_theme_stylebox_override("normal", UITheme.text_plate(Palette.UI_PANEL_BORDER, 2))
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1, 1, 1, 0.0)
	return ghost


func _tick_ghost_line(delta: float) -> void:
	## First descent only, derived from an empty dug delta — no flag: the
	## first dig is itself the persisted event that retires the line. The
	## backstop timer catches the player who only ever flies.
	match _ghost_state:
		GhostState.ARMED:
			if GameState.depth > 0:
				if GameState.dug.is_empty():
					_ghost_state = GhostState.SHOWING
					_ghost_clock = 0.0
					create_tween().tween_property(_ghost_line, "modulate:a", 0.6, 0.5)
				else:
					_ghost_state = GhostState.DONE
		GhostState.SHOWING:
			_ghost_clock += delta
			if _ghost_clock >= GameState.economy.ghost_line_backstop_secs:
				_dismiss_ghost_line()
		GhostState.DONE:
			pass


func _on_first_dig(_tile: Vector2i) -> void:
	if _ghost_state == GhostState.SHOWING:
		_dismiss_ghost_line()


func _dismiss_ghost_line() -> void:
	_ghost_state = GhostState.DONE
	create_tween().tween_property(_ghost_line, "modulate:a", 0.0, 0.6)
