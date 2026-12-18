class_name InputSetup
extends RefCounted
## The digger's movement bindings (EP2 phase 1, controls): four named
## actions — move_left/right/up/down — each bound to WASD, the arrow keys,
## the gamepad d-pad and the gamepad left stick. Registered in code at boot
## (idempotent) rather than hand-serialised into project.godot, so the
## bindings read as a table and lint like everything else. Touch stays the
## primary input (spec §2); these fall out for desktop and controllers.
##
## The ui_* actions are untouched — they keep driving menu focus.

## Analog dead zone for the gamepad stick on every move action.
const DEADZONE := 0.2

## action -> [physical keys], gamepad d-pad button, left-stick axis + sign.
const BINDINGS := {
	"move_left": [[KEY_A, KEY_LEFT], JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0],
	"move_right": [[KEY_D, KEY_RIGHT], JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
	"move_up": [[KEY_W, KEY_UP], JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [[KEY_S, KEY_DOWN], JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
}


static func ensure() -> void:
	## Register the move actions once. Safe to call on every scene boot: an
	## action that already exists is left exactly as it is.
	for action: String in BINDINGS.keys():
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		var b: Array = BINDINGS[action]
		for key: int in b[0]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		var pad := InputEventJoypadButton.new()
		pad.button_index = b[1]
		InputMap.action_add_event(action, pad)
		var axis := InputEventJoypadMotion.new()
		axis.axis = b[2]
		axis.axis_value = b[3]
		InputMap.action_add_event(action, axis)


static func move_vector() -> Vector2:
	## Keyboard/gamepad intent, radially dead-zoned, length <= 1.
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")
