class_name Garage
extends Node2D
## The surface hub as a PLACE (feedback #3): a garage on the surface line
## the digger flies into. Entering the doorway opens the hub panel —
## replacing the old SURFACE HUB button as the trigger and nothing else:
## the §9 census (4 actions + Miner's Log + ♥ + 💾) is untouched, and the
## hub still teaches itself (0013) — the building sits beside the spawn
## point, warm-lit with a GARAGE sign, and is the only structure in view.
##
## Trigger discipline: a simple AABB poll with an arm/disarm latch — the
## doorway re-arms only after the digger leaves it, so closing the hub
## (DESCEND) never instantly reopens it, and the respawn-inside case can't
## fire while the run-lost panel holds the tree paused.

## Doorway interior, world px (tile 16): 2.5 tiles wide, just over 2 tall.
const DOOR_RECT := Rect2(-84.0, -36.0, 40.0, 34.0)

var player: Node2D
var hud: HUD

var _armed := true
var _outpost := OutpostArt.bake()


func _physics_process(_delta: float) -> void:
	if player == null or hud == null:
		return
	var inside := DOOR_RECT.has_point(player.global_position)
	if not inside:
		_armed = true
		return
	if _armed and not get_tree().paused and hud.is_idle():
		_armed = false
		hud.open_hub()
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()  # the doorway lamp pulses


func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001
	draw_texture(_outpost, OutpostArt.BOUNDS.position)
	# The doorway lamp: a slow warm pulse that says "come in".
	var pulse := 0.55 + 0.35 * sin(t * 2.2)
	var lamp := DOOR_RECT.position + Vector2(DOOR_RECT.size.x * 0.5, 0.0)
	var halo := Color(Palette.WARM_LIGHT, pulse * 0.45)
	draw_rect(Rect2(lamp + Vector2(-4.0, 3.0), Vector2(9.0, 6.0)), halo)
	draw_rect(Rect2(lamp + Vector2(-3.0, 2.0), Vector2(7.0, 8.0)), halo)
	# The beacon on the headframe blinks: home, from a long way up.
	if fposmod(t, 1.6) < 0.8 or Settings.reduce_motion():
		draw_rect(Rect2(OutpostArt.BEACON + Vector2(-1, -1), Vector2(3, 3)), Palette.BEACON)
	else:
		draw_rect(Rect2(OutpostArt.BEACON + Vector2(-1, -1), Vector2(3, 3)), Palette.RUST)
	# The sign.
	var board := Rect2(lamp + Vector2(-23, -14), Vector2(46, 11))
	draw_rect(board, Palette.DARK_TINT, true)
	draw_rect(board, Palette.TOWER_BRACE, false, 1.0)
	draw_string(
		ThemeDB.fallback_font,
		lamp + Vector2(-23, -5),
		"GARAGE",
		HORIZONTAL_ALIGNMENT_CENTER,
		46,
		9,
		Palette.UI_GOLD
	)
