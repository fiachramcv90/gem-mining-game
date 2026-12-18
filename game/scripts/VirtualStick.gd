class_name VirtualStick
extends Control
## The dynamic, trailing virtual stick — the single most important feel
## detail of 0004, ported behaviour-for-behaviour (spec §2): floating origin
## (appears where the thumb touches), base follows the thumb past the ring so
## reversing thrust is instant, dead zone rescaled so intent eases in from 0.
## Listens on _unhandled_input so HUD buttons win the touch first.
##
## EP2 adds an optional FIXED mode (Settings.stick_fixed, accessibility):
## the base stays anchored low on the screen and a touch anywhere in the
## lower part of the screen steers relative to it — no floating origin, no
## trailing. The floating trailing stick stays the default.

@export var throw_radius := 64.0
## Fraction of the throw radius ignored, then rescaled — no drift, no jump.
@export var dead_zone := 0.16
## The trailing base — must survive into the real game (spec §2).
@export var trailing := true
## Fixed mode: the base's anchor, as a fraction of the viewport (x, y).
@export var fixed_anchor := Vector2(0.5, 0.82)
## Fixed mode: touches above this fraction of the viewport height don't
## grab the stick (leaves the top of the screen to the HUD corners).
@export var fixed_grab_from := 0.45

var _active := false
var _touch_index := -1
var _center := Vector2.ZERO
var _knob := Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and not _active:
			if Settings.stick_fixed:
				var vp := get_viewport_rect().size
				if touch.position.y < vp.y * fixed_grab_from:
					return
				_center = vp * fixed_anchor
			else:
				_center = touch.position
			_active = true
			_touch_index = touch.index
			_knob = touch.position
		elif not touch.pressed and touch.index == _touch_index:
			reset()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active and drag.index == _touch_index:
			_knob = drag.position
			if trailing and not Settings.stick_fixed:
				var off := _knob - _center
				if off.length() > throw_radius:
					_center = _knob - off.normalized() * throw_radius
	queue_redraw()


func reset() -> void:
	_active = false
	_touch_index = -1
	queue_redraw()


func intent() -> Vector2:
	if not _active:
		return Vector2.ZERO
	var raw := (_knob - _center) / throw_radius
	var mag := raw.length()
	if mag < dead_zone:
		return Vector2.ZERO
	var scaled := (mag - dead_zone) / (1.0 - dead_zone)
	return raw.normalized() * minf(scaled, 1.0)


func _draw() -> void:
	if not _active:
		if Settings.stick_fixed and _in_run():
			# The resting base, faint, so a fixed stick can be found by eye.
			var c := get_viewport_rect().size * fixed_anchor
			draw_arc(c, throw_radius, 0, TAU, 32, Color(1, 1, 1, 0.16), 2.0)
		return
	draw_circle(_center, throw_radius, Color(1, 1, 1, 0.07))
	draw_arc(_center, throw_radius, 0, TAU, 32, Color(1, 1, 1, 0.32), 2.0)
	# Fixed mode: the knob is clamped to the ring (the base never chases it).
	var knob := _knob
	if Settings.stick_fixed and (knob - _center).length() > throw_radius:
		knob = _center + (knob - _center).normalized() * throw_radius
	draw_circle(knob, 22.0, Color(1, 1, 1, 0.45))


func _process(_delta: float) -> void:
	# Fixed mode draws its resting base, which must hide behind the title.
	if Settings.stick_fixed:
		queue_redraw()


func _in_run() -> bool:
	return not get_tree().paused
