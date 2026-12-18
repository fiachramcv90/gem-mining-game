class_name LeadCamera
extends Camera2D
## The digger's camera (EP2 phase 1): leads in the direction of travel so
## you see the rock you're heading into, not the shaft you've already dug.
## At 3x zoom in portrait the view is only ~9 tiles wide and ~18 tall; a
## centred camera spends half of that on dug tunnel behind you.
##
## Moves its own local `position` (the lead) and `zoom`. The juice layer's
## shake owns `offset`, so the two never fight. Every number is a named
## @export knob (spec discipline); judge them by thumb on a phone.

## World px of lead per px/s of digger velocity.
@export var lead_per_speed := 0.3
## Lead clamp in world px (x, y). More room vertically: digging is vertical.
@export var lead_max := Vector2(20.0, 52.0)
## Extra lead below while drilling downward: show what's under the bit.
@export var drill_down_lead := 28.0
## How quickly the lead eases toward its target (1/s).
@export var lead_ease := 3.0
## Resting zoom (spec §2's 3x).
@export var base_zoom := 3.0
## Zoom at or above fast_speed: a little wider while flying fast.
@export var fast_zoom := 2.75
## Digger speed (px/s) at which fast_zoom is fully reached.
@export var fast_speed := 150.0
## How quickly zoom eases (1/s). Slower than the lead: zoom pumping is sickly.
@export var zoom_ease := 1.5

var _target_zoom := 3.0


func _ready() -> void:
	zoom = Vector2(base_zoom, base_zoom)
	_target_zoom = base_zoom


static func lead_for(
	velocity: Vector2, drilling_down: bool, per_speed: float, max_lead: Vector2, down_lead: float
) -> Vector2:
	## Pure: the lead offset (world px) for a velocity and drill state.
	var lead := velocity * per_speed
	if drilling_down:
		lead.y += down_lead
	return Vector2(clampf(lead.x, -max_lead.x, max_lead.x), clampf(lead.y, -max_lead.y, max_lead.y))


static func zoom_for(speed: float, rest: float, fast: float, at_speed: float) -> float:
	## Pure: zoom for a digger speed — rest when still, fast at at_speed.
	if at_speed <= 0.0:
		return rest
	return lerpf(rest, fast, clampf(speed / at_speed, 0.0, 1.0))


func track(velocity: Vector2, drilling_down: bool, delta: float) -> void:
	## Called by the Player each physics frame, after it has moved.
	var target := lead_for(velocity, drilling_down, lead_per_speed, lead_max, drill_down_lead)
	position = position.lerp(target, 1.0 - exp(-lead_ease * delta))
	# Reduce-motion keeps the lead (it's information) but holds zoom still.
	if Settings.reduce_motion():
		_target_zoom = base_zoom
	else:
		_target_zoom = zoom_for(velocity.length(), base_zoom, fast_zoom, fast_speed)
	var z := lerpf(zoom.x, _target_zoom, 1.0 - exp(-zoom_ease * delta))
	zoom = Vector2(z, z)


func snap_home() -> void:
	## Respawn / restore: drop the lead and zoom instantly, no swoop.
	position = Vector2.ZERO
	_target_zoom = base_zoom
	zoom = Vector2(base_zoom, base_zoom)
	reset_smoothing()
