class_name Player
extends CharacterBody2D
## The digger. Ports the 0004 prototype's validated feel (spec §2): virtual
## stick intent -> floaty jetpack-in-dirt thrust, and hold-to-drill into the
## cell the stick presses against, over
## time = hardness * dig_constant / drill_power (the §3 drill-time contract).
## Collision (move_and_slide against the TileMapLayer) holds the digger
## against undug rock until the cell breaks — no separate dig button.

## Sentinel for "no drill target".
const NO_CELL := Vector2i(-9999, -9999)

# Floaty feel knobs (0004's constants, rescaled from the prototype's 44 px
# grey-box cell to the real 16 px tile).
@export var thrust := 550.0
@export var gravity_accel := 73.0
@export var glide_damp := 4.0
@export var max_speed := 190.0
## Intent magnitude below which we neither steer nor drill.
@export var intent_threshold := 0.15

## The Hoist's TIME half (spec §4: "ascent fuel & time ×0.5" — the fuel half
## is Upgrades.ascent_factor). A thrust-and-speed assist applied only while
## thrusting upward below the surface WITH the Hoist owned: 1.9 lifts the
## floaty climb's terminal speed (thrust−gravity)/damp from ~119 to ~243
## px/s — ascent time ~×0.5 — while non-owners keep the 0004 feel constants
## bit-for-bit (this multiplies by 1.0 for them).
@export var hoist_ascent_boost := 1.9

# Drill-control knobs (EP2 phase 1 — controls; judge by thumb on a phone).
## Axis lock: once a cell is being drilled the stick may wander this many
## degrees off that axis before the target changes. Stops a wobbling thumb
## near a diagonal from flipping cells and restarting the drill.
@export var drill_lock_deg := 60.0
## Drill assist: when the stick's main axis is BLOCKED by something
## undrillable (the shaft wall, lava), drill along the minor axis instead if
## the stick leans that way at least this much (0..1 of full throw). Open
## air never triggers it — skimming a tunnel floor stays pure flight.
@export var drill_assist_min := 0.3
## Soft column snap while drilling up/down: px/s of sideways correction per
## px of offset from the target column's centre, capped at align_max_speed.
## Never applied to vertical velocity — gravity, falls and the §5 brace
## rule stay untouched (no row snap when drilling sideways).
@export var align_gain := 10.0
@export var align_max_speed := 60.0

var mine: Mine
var stick: VirtualStick
var spawn_position := Vector2.ZERO

var facing := Vector2(0.0, 1.0)

var _drill_cell := NO_CELL
## Axis the current target was chosen along (orthogonal unit), or ZERO.
var _drill_dir := Vector2i.ZERO
var _drill_progress := 0.0
var _prev_y_tiles := 0.0

# Robot motion state (spec §7: motion = tweens + code, no hand frames).
## Vertical squash factor, tweened on landing (1 = rest).
var _squash := 1.0
## Drill-spin phase; advances only while drilling.
var _spin := 0.0
var _drilling := false
var _last_intent := Vector2.ZERO

# The sprites, rebuilt per upgrade, and which way the hull is turned.
var _body_side: ImageTexture
var _body_front: ImageTexture
var _bits: Array[ImageTexture] = []
var _front := true
var _flip := false

# Fall tracking (spec §5): anchor y where the drop began, whether an upward
# thrust-brace was held at any point during it.
var _falling := false
var _braced := false
var _fall_start_y := 0.0

## Rock chips kicked back off the bit while drilling (one small continuous
## emitter, capped by particle_cap — outside Juice's burst pool).
var _chips: CPUParticles2D

@onready var cam: LeadCamera = $Camera2D


func _ready() -> void:
	add_to_group("digger")
	InputSetup.ensure()
	_chips = CPUParticles2D.new()
	_chips.emitting = false
	_chips.amount = clampi(6, 1, maxi(1, GameState.world.particle_cap))
	_chips.lifetime = 0.35
	_chips.spread = 55.0
	_chips.gravity = Vector2(0, 240)
	_chips.initial_velocity_min = 25.0
	_chips.initial_velocity_max = 55.0
	_chips.scale_amount_min = 1.0
	_chips.scale_amount_max = 1.6
	add_child(_chips)
	rebuild_art()
	Upgrades.upgrades_changed.connect(rebuild_art)


func respawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	_prev_y_tiles = spawn_position.y / tile_px()
	_falling = false
	_reset_drill()
	if stick != null:
		stick.reset()
	cam.snap_home()
	_report_depth()


func restore_at(pos: Vector2) -> void:
	## Mid-run restore (spec §13 `run`): place the digger where the snapshot
	## left off, stationary — velocity zeroed and fall tracking cleared, so
	## a restore can never land as a mid-fall hit.
	global_position = pos
	velocity = Vector2.ZERO
	_prev_y_tiles = pos.y / tile_px()
	_falling = false
	_reset_drill()
	cam.snap_home()
	_report_depth()


func _report_depth() -> void:
	var depth := int(floor(maxf(0.0, _prev_y_tiles)))
	GameState.set_depth(depth)
	Story.track(Vector2i(int(floor(global_position.x / tile_px())), depth))


func tile_px() -> float:
	return float(GameState.world.tile_px)


func _physics_process(delta: float) -> void:
	var intent := _current_intent()
	_last_intent = intent
	if intent.length() > intent_threshold:
		facing = intent.normalized()
	if _drilling:
		_spin += delta * 26.0
	Sfx.set_thrust(intent.length())

	# Floaty (spec §2): thrust in the stick direction, light gravity,
	# slight glide damping — descent and the self-powered climb home are
	# one continuous flying verb. The Hoist's ascent assist rides the same
	# verb: more thrust and headroom on the climb, no new movement mode.
	var boost := 1.0
	if Upgrades.hoist and intent.y < -intent_threshold and global_position.y > 0.0:
		boost = hoist_ascent_boost
	velocity += intent * thrust * boost * delta
	velocity.y += gravity_accel * delta
	velocity -= velocity * glide_damp * delta
	velocity = velocity.limit_length(max_speed * boost)
	_align_to_drill()
	move_and_slide()

	_track_fall(intent)
	_do_dig(intent, delta)
	_update_chips()
	_account_fuel()
	cam.track(velocity, _drilling and _drill_dir.y > 0, delta)
	queue_redraw()


func _current_intent() -> Vector2:
	# Keyboard/gamepad fall out free (spec §2) and override touch. WASD,
	# arrows, d-pad and left stick all feed the move_* actions (InputSetup).
	var kb := InputSetup.move_vector()
	if kb.length() > 0.1:
		return kb.limit_length(1.0)
	if stick != null:
		return stick.intent()
	return Vector2.ZERO


# --- falls (spec §5, Act I): drill into a cave and drop -----------------------


func _track_fall(intent: Vector2) -> void:
	## Distance-based fall damage: a fall runs from the y where support was
	## lost to the landing. Thrusting up mid-fall is the brace; fully
	## arresting the drop (velocity turns upward) escapes it damage-free.
	## Runs AFTER move_and_slide so landings are read from this frame's
	## collisions (a landing zeroes velocity.y — the landed check must win).
	var landed := false
	for i in range(get_slide_collision_count()):
		if get_slide_collision(i).get_normal().y < -0.7:
			landed = true
	if _falling:
		if intent.y < -intent_threshold:
			_braced = true
		if landed:
			var tiles := (global_position.y - _fall_start_y) / tile_px()
			_play_land_squash(tiles)
			# Hazards live in the mine (spec §5) — landing on the surface
			# ground (depth 0) is safe, so hub bounces never chip the hull.
			if global_position.y > 0.0:
				GameState.apply_fall_damage(tiles, _braced)
			_falling = false
		elif velocity.y <= 0.0:
			_falling = false
	elif not landed and velocity.y / tile_px() > GameState.hazards.fall_min_speed_tiles:
		_falling = true
		_braced = false
		_fall_start_y = global_position.y


# --- hold-to-drill ------------------------------------------------------------


func _do_dig(intent: Vector2, delta: float) -> void:
	_drilling = false
	if mine == null or intent.length() < intent_threshold:
		_reset_drill()
		return
	var picked := pick_drill_target(
		_tile_of(global_position),
		intent,
		_drill_cell,
		_drill_dir,
		cos(deg_to_rad(drill_lock_deg)),
		drill_assist_min,
		mine.is_breakable,
		mine.is_solid
	)
	var target: Vector2i = picked[0]
	if target == NO_CELL:
		_reset_drill()
		return
	if target != _drill_cell:
		_drill_cell = target
		_drill_progress = 0.0
	_drill_dir = picked[1]
	_drilling = true
	var need := drill_time_for(target)
	_drill_progress += delta
	if _drill_progress >= need:
		mine.dig(target)
		# Hover-while-drilling fuel (spec §4), charged per tile dug.
		if target.y >= 0:
			GameState.drain_fuel(GameState.economy.fuel_hover_per_tile)
		_reset_drill()


static func pick_drill_target(
	pc: Vector2i,
	intent: Vector2,
	current: Vector2i,
	current_dir: Vector2i,
	lock_cos: float,
	assist_min: float,
	breakable: Callable,
	blocked: Callable
) -> Array:
	## Pure: which cell the stick is drilling, as [cell, axis] — or
	## [NO_CELL, ZERO]. pc is the digger's tile; intent the stick vector.
	## 1. Lock: keep the current target while the stick stays within the
	##    lock cone of its axis and the cell is still in front of the digger
	##    (one step along the axis; drilling up/down it may be one column
	##    off — the column snap is pulling the digger onto it; drilling
	##    sideways it must be the same row — nothing pulls vertically).
	## 2. Otherwise the dominant axis (the 0004 rule).
	## 3. Assist: if that cell is solid but undrillable (wall, lava), the
	##    minor axis, provided the stick leans that way at least assist_min.
	##    Never into open air: flying along a floor must not snag on it.
	if current != NO_CELL and current_dir != Vector2i.ZERO and intent != Vector2.ZERO:
		var along := intent.normalized().dot(Vector2(current_dir))
		if along >= lock_cos and _in_front(pc, current, current_dir) and breakable.call(current):
			return [current, current_dir]
	var major := Vector2i.ZERO
	var minor := Vector2i.ZERO
	if absf(intent.x) >= absf(intent.y):
		major = Vector2i(int(signf(intent.x)), 0)
		if absf(intent.y) >= assist_min:
			minor = Vector2i(0, int(signf(intent.y)))
	else:
		major = Vector2i(0, int(signf(intent.y)))
		if absf(intent.x) >= assist_min:
			minor = Vector2i(int(signf(intent.x)), 0)
	if major != Vector2i.ZERO and breakable.call(pc + major):
		return [pc + major, major]
	if minor != Vector2i.ZERO and blocked.call(pc + major) and breakable.call(pc + minor):
		return [pc + minor, minor]
	return [NO_CELL, Vector2i.ZERO]


static func _in_front(pc: Vector2i, cell: Vector2i, dir: Vector2i) -> bool:
	var off := cell - pc
	if dir.x != 0:
		return off.x == dir.x and off.y == 0
	return off.y == dir.y and absi(off.x) <= 1


func _align_to_drill() -> void:
	if not _drilling:
		return
	velocity = aligned_velocity(
		velocity, global_position, _drill_cell, _drill_dir, tile_px(), align_gain, align_max_speed
	)


static func aligned_velocity(
	vel: Vector2,
	pos: Vector2,
	cell: Vector2i,
	dir: Vector2i,
	px: float,
	gain: float,
	max_speed: float
) -> Vector2:
	## Pure: the soft column snap. While drilling up or down, steer x onto
	## the target column's centre so the digger never hangs between two
	## columns and the next push digs the cell you meant (overrides sideways
	## thrust only while the axis lock holds — push past the cone and you
	## are free). Drilling sideways returns vel UNCHANGED: snapping y would
	## replace gravity, stopping falls and skipping fall damage (§5).
	if dir.y == 0:
		return vel
	var centre_x := (float(cell.x) + 0.5) * px
	return Vector2(clampf((centre_x - pos.x) * gain, -max_speed, max_speed), vel.y)


func _update_chips() -> void:
	## Chips in the band's colour fly back off the bit while it bites.
	if not _drilling or mine == null:
		_chips.emitting = false
		return
	var band := mine.worldgen.band_index(maxi(0, _drill_cell.y))
	_chips.color = Palette.band_light(band)
	_chips.position = Vector2(_drill_dir) * 7.0
	_chips.direction = -Vector2(_drill_dir)
	_chips.emitting = true


func drill_time_for(tile: Vector2i) -> float:
	## The reconciled drill-time contract (spec §3):
	## effective_drill_time = hardness * dig_constant / drill_power.
	return mine.hardness(tile) * GameState.economy.dig_constant / Upgrades.drill_power()


func _reset_drill() -> void:
	_drill_cell = NO_CELL
	_drill_dir = Vector2i.ZERO
	_drill_progress = 0.0


func _tile_of(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / tile_px())), int(floor(pos.y / tile_px())))


# --- fuel: the round-trip budget (spec §1/§4) ---------------------------------


func _account_fuel() -> void:
	var y_tiles := global_position.y / tile_px()
	# Only movement below the surface line (y=0) burns fuel; descent and
	# ascent are charged per tile at their asymmetric rates.
	var below_now := maxf(0.0, y_tiles)
	var below_prev := maxf(0.0, _prev_y_tiles)
	var eco := GameState.economy
	# Before charging, not after: running dry respawns the digger right here,
	# and the next tank must not pay for the climb out of the lost run.
	_prev_y_tiles = y_tiles
	if below_now > below_prev:
		GameState.drain_fuel((below_now - below_prev) * eco.fuel_descent_per_tile)
	elif below_prev > below_now:
		GameState.drain_fuel(
			(below_prev - below_now) * eco.fuel_ascent_per_tile * Upgrades.ascent_factor()
		)
	_report_depth()


# --- the digger robot (feedback #6, spec §7) -----------------------------------
# A small robot with a drill, on screen 100% of the time — drawn in
# immediate mode from the Palette, animated by code (hover bob, thruster
# flame, spinning drill, landing squash tween): near-zero hand-drawn frames.


func _play_land_squash(tiles_fallen: float) -> void:
	## Landing squash-and-recover, scaled a little by how far we dropped.
	if tiles_fallen < 0.5:
		return
	_squash = maxf(0.55, 0.8 - tiles_fallen * 0.03)
	var t := create_tween()
	t.tween_property(self, "_squash", 1.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(
		Tween.EASE_OUT
	)


func _draw() -> void:
	var px := tile_px()
	# Drill target: the rock itself cracks as the bit works (EP2 phase 1),
	# with the progress ring kept as the exact read of time left (spec §2).
	if mine != null and mine.is_breakable(_drill_cell):
		var center := Vector2(_drill_cell) * px + Vector2(px, px) * 0.5 - global_position
		draw_rect(
			Rect2(center - Vector2(px, px) * 0.5, Vector2(px, px)), Color(1, 1, 1, 0.08), true
		)
		var need := drill_time_for(_drill_cell)
		if need > 0.0:
			var frac := clampf(_drill_progress / need, 0.0, 1.0)
			_draw_cracks(center, frac)
			var ring := Palette.UI_GOLD
			ring.a = 0.85
			draw_arc(center, px * 0.42, -PI / 2, -PI / 2 + TAU * frac, 20, ring, 1.5)
	_draw_robot()


func _draw_cracks(center: Vector2, frac: float) -> void:
	## Break stages drawn on the target cell: rays from the bit's point that
	## lengthen and multiply as progress climbs (2 rays at first touch, 6
	## near the break). Deterministic per cell (hash of its coords), so a
	## cell you come back to cracks the same way.
	var px := tile_px()
	var band := mine.worldgen.band_index(maxi(0, _drill_cell.y))
	var col := Palette.band_dark(band).darkened(0.55)
	var h := hash(_drill_cell)
	var rays := 2 + int(frac * 4.0)
	for i in range(mini(rays, 6)):
		var bits := (h >> (i * 4)) & 15
		var a := float(bits) / 16.0 * TAU + float(i) * 1.1
		var reach := px * 0.5 * clampf(frac * 1.4 - float(i) * 0.1, 0.15, 0.98)
		var d := Vector2.from_angle(a)
		var kink := Vector2.from_angle(a + (0.5 if bits & 1 else -0.5))
		var p1 := center + d * reach * 0.5
		var p2 := p1 + kink * reach * 0.5
		draw_polyline(PackedVector2Array([center, p1, p2]), col, 1.0)


func _draw_robot() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var thrusting := _last_intent.length() > intent_threshold
	# Hover bob: gentle at idle, tighter under thrust; in thirds of an art
	# pixel (one screen pixel at zoom 3) so the sprite never shimmers.
	var bob := Vector2(0.0, snappedf(sin(t * 3.2) * (1.2 if not thrusting else 0.5), 1.0 / 3.0))
	# Landing squash: wider and shorter, recovering elastically.
	var squash_scale := Vector2(1.0 + (1.0 - _squash) * 0.6, _squash)

	# Thruster flame (under the body, before the squash transform so it
	# stretches with the hull): flickers, longer under thrust. (Floating
	# motion mode never reports a floor, so the flame keys off intent.)
	if thrusting:
		var flame_len := 3.0 + sin(t * 31.0) * 1.2 + _last_intent.length() * 3.0
		var base_y := bob.y + 6.0 * _squash
		draw_colored_polygon(
			PackedVector2Array(
				[
					Vector2(-2.5, base_y),
					Vector2(2.5, base_y),
					Vector2(0.0, base_y + flame_len),
				]
			),
			Palette.FLAME_MID
		)
		draw_colored_polygon(
			PackedVector2Array(
				[
					Vector2(-1.2, base_y),
					Vector2(1.2, base_y),
					Vector2(0.0, base_y + flame_len * 0.55),
				]
			),
			Palette.FLAME_HOT
		)

	# Digging up or down the robot turns to face you; sideways it flips.
	if absf(facing.y) > absf(facing.x) * 1.2:
		_front = true
	elif absf(facing.x) > absf(facing.y) * 1.2:
		_front = false
		_flip = facing.x < 0.0

	# The bit points along facing, behind the hull; its grooves step while
	# drilling so it reads as spinning — code motion, not frames.
	var jab := absf(sin(_spin * 2.0)) * 1.2 if _drilling else 0.0
	draw_set_transform(bob + facing * (4.0 + jab), facing.angle(), squash_scale)
	var bit: ImageTexture = _bits[int(_spin * 1.5) % _bits.size()]
	draw_texture(bit, Vector2(0.0, -4.5))

	var mirror := Vector2(-1.0 if _flip and not _front else 1.0, 1.0)
	draw_set_transform(bob, 0.0, squash_scale * mirror)
	draw_texture(_body_front if _front else _body_side, -RobotArt.SIZE * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_damage(bob, t)


func _draw_damage(bob: Vector2, t: float) -> void:
	## Under 30% hull the machine shows it: smoke off the dome, a spark now
	## and then. Same threshold for everyone, no gauge needed.
	var frac := GameState.hull / maxf(1.0, float(Upgrades.hull_capacity()))
	if frac >= 0.3:
		return
	var still := Settings.reduce_motion()
	if still:
		t = 0.0  # the smoke hangs in place, and nothing sparks
	for i in range(3):
		var rise := fposmod(t * 0.9 + i / 3.0, 1.0)
		var drift := sin(t * 2.0 + i * 2.1) * 1.5
		var at := bob + Vector2(-3.0 + drift, -8.0 - rise * 9.0)
		var puff := 2.0 if rise > 0.4 else 1.0
		draw_rect(
			Rect2(at.floor(), Vector2(puff, puff)), Color(Palette.UI_TEXT_DIM, 0.9 - rise * 0.7)
		)
	if not still and fposmod(t * 3.7, 1.0) < 0.18:
		var side := 5.0 if fposmod(t, 2.0) < 1.0 else -6.0
		draw_rect(Rect2(bob + Vector2(side, 1.0), Vector2.ONE), Palette.PRIZE_GLINT)


func rebuild_art() -> void:
	## Upgrades show on the machine (RobotArt). Runs when one lands, and from
	## Main after a load: loading sets the levels without a signal.
	_body_side = ImageTexture.create_from_image(RobotArt.body_image(false, Upgrades.levels))
	_body_front = ImageTexture.create_from_image(RobotArt.body_image(true, Upgrades.levels))
	_bits.clear()
	for frame in range(RobotArt.BIT_FRAMES):
		_bits.append(
			ImageTexture.create_from_image(RobotArt.bit_image(Upgrades.levels["drill"], frame))
		)
