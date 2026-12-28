class_name PagePickup
extends Node2D
## One of the crew's pages (EP2 phase 5). Drawn over its rock tile, so your
## light shows it before you dig; once the tile is open (drilled, blasted or
## dug on some earlier run) touching it takes it. Not a gem: no cargo slot,
## no value. Lit only by the digger's light, like the rock (spec §6).

const TAKE_DIST := 14.0

var id := 0
var tile := Vector2i.ZERO
var mine: Mine

var _open := false


func _physics_process(_delta: float) -> void:
	var open := not mine.is_solid(tile)
	if open != _open:
		_open = open
		queue_redraw()
	if _open and mine.player.global_position.distance_to(global_position) < TAKE_DIST:
		Story.find_page(id)
		Juice.page_beat(global_position)
		queue_free()


func _process(_delta: float) -> void:
	if _open:
		queue_redraw()


func _draw() -> void:
	var texture := StoryArt.page()
	var at := (-texture.get_size() * 0.5).floor()
	if _open:
		at.y += sin(Time.get_ticks_msec() * 0.0024) * 1.2
	draw_texture(texture, at)
