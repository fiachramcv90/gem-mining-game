class_name DarknessOverlay
extends ColorRect
## The darkness renderer (spec §6): a full-screen ColorRect on a CanvasLayer
## between the world and the HUD, running the one reused darkness/glint
## shader (§7). Per frame it only updates a handful of uniforms — light
## centre, GameState.lit_view_radius(), and up to MAX_GLINTS prize glints —
## never CPU pixel work, so the single-threaded web export holds 60 FPS.
##
## The rendering rule IS the dodge mechanic: beyond the lit radius the
## overlay is opaque, so a hazard's tell simply is not drawn (darkness
## scales hit probability, never damage size). Two self-lit exceptions
## pierce the dark by design (spec §6): the prize glint, visible out to
## prize_glint_radius — wider than any lit radius, catchable at the edge of
## vision (the glimpsed-prize hook) — and lava's glow, which cuts the
## overlay open out to lava_glow_radius so Bedrock's headline threat can't
## cheap-shot.
##
## EP2 phase 3: the dark is the palette's plum tint, the soft edge is an
## ordered dither in world pixels, and a headlamp beam shapes the light
## inside the disc (never past it — the disc is the §6 contract). The beam
## eases toward Player.facing so a turn sweeps it instead of snapping.

const MAX_GLINTS := 4
const MAX_LAVA_GLOWS := 8
const MAX_FLARES := 4
## How far a room's lamp spills into the rock around it, in tiles.
const ROOM_SPILL := 2.5

var player: Player
var mine: Mine

## Active EP1 flares (spec C4/EP1-10): each {pos: world Vector2, radius: world
## px, born: sec, dies: sec}. Dropped by the ToolRunner, fade over their life,
## self-remove on expiry — a scarce, placed, temporary reveal.
var _flares: Array[Dictionary] = []

## The headlamp's eased facing (world space, unit length).
var _beam_dir := Vector2(0.0, 1.0)


func _ready() -> void:
	# The world shows behind the title now, and the title pauses the tree: a
	# run resumed at depth must still open in its own darkness (§6).
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/darkness.gdshader")
	material = mat


func _process(delta: float) -> void:
	if player == null or mine == null:
		return
	var mat := material as ShaderMaterial
	var ct := get_viewport().get_canvas_transform()
	var px_per_world := ct.get_scale().x  # camera zoom + stretch scale
	var tile_px := float(GameState.world.tile_px)
	var world := GameState.world

	mat.set_shader_parameter("view_size", size)
	mat.set_shader_parameter("light_pos", ct * player.global_position)
	mat.set_shader_parameter("lit_radius", GameState.lit_view_radius() * tile_px * px_per_world)
	mat.set_shader_parameter("edge_softness", world.darkness_edge_softness * tile_px * px_per_world)
	mat.set_shader_parameter("max_alpha", world.darkness_max_alpha)
	mat.set_shader_parameter("dark_tint", Palette.DARK_TINT)
	mat.set_shader_parameter("world_px", px_per_world)
	mat.set_shader_parameter("world_origin", ct.origin)
	mat.set_shader_parameter("dither_steps", world.darkness_dither_steps)

	# The headlamp beam: ease toward the facing, then hand the shader a
	# screen-space direction (the canvas transform has no rotation, but
	# basis_xform keeps that honest).
	_beam_dir = turn_toward(_beam_dir, player.facing, world.headlamp_turn_rate, delta)
	mat.set_shader_parameter("facing", ct.basis_xform(_beam_dir).normalized())
	mat.set_shader_parameter("cone_cos", cos(deg_to_rad(world.headlamp_half_angle_deg)))
	# The beam's dimming fades in over the first tiles down: no dither
	# across the open sky, where there is no dark to carve.
	var buried := clampf(player.global_position.y / tile_px / 12.0, 0.0, 1.0)
	mat.set_shader_parameter("rear_dim", world.headlamp_rear_dim * buried)
	mat.set_shader_parameter("rear_from", world.headlamp_rear_from)

	# Prize glints within prize_glint_radius of the player, faded out near
	# the edge of that reach. Prizes are singleton-rare, so first-found
	# rather than nearest-sorted is fine for the MAX_GLINTS cap.
	var positions := PackedVector2Array()
	positions.resize(MAX_GLINTS)
	var strengths := PackedFloat32Array()
	strengths.resize(MAX_GLINTS)
	var count := 0
	var glint_reach := world.prize_glint_radius * tile_px  # world px
	for wp in mine.prize_glint_positions():
		if count >= MAX_GLINTS:
			break
		var d: float = (wp - player.global_position).length()
		if d > glint_reach:
			continue
		positions[count] = ct * wp
		strengths[count] = 1.0 - smoothstep(0.75, 1.0, d / glint_reach)
		count += 1
	mat.set_shader_parameter("glint_pos", positions)
	mat.set_shader_parameter("glint_strength", strengths)
	mat.set_shader_parameter("glint_count", count)

	# Lava glow points (the second self-lit exception): the nearest resident
	# lava tiles whose glow disc could touch the screen — half the view
	# diagonal plus the glow radius, all in world px.
	var glow_px := GameState.hazards.lava_glow_radius * tile_px
	var reach := (size * 0.5 / px_per_world).length() + glow_px
	var lava_screen := PackedVector2Array()
	lava_screen.resize(MAX_LAVA_GLOWS)
	var lava_points := mine.lava_glow_points(player.global_position, reach, MAX_LAVA_GLOWS)
	for i in range(lava_points.size()):
		lava_screen[i] = ct * lava_points[i]
	mat.set_shader_parameter("lava_pos", lava_screen)
	mat.set_shader_parameter("lava_count", lava_points.size())
	mat.set_shader_parameter("lava_radius", glow_px * px_per_world)

	_update_flares(mat, ct, px_per_world)
	_update_room(mat, ct, px_per_world)
	_share_lit_area(lava_points, glow_px)


func _share_lit_area(lava_points: Array[Vector2], glow_px: float) -> void:
	## Tell the terrain shaders which pixels this overlay fully covers, so
	## they skip the work there. World px, a tile generous on every circle;
	## purely a saving, the overlay alone decides what is seen (§6).
	var tile_px := float(GameState.world.tile_px)
	var at := player.global_position
	var radius := GameState.lit_view_radius() * tile_px + tile_px
	if GameState.world.darkness_max_alpha < 1.0:
		radius = 1.0e6  # a see-through dark hides nothing
	var reveals := PackedVector3Array()
	for p in lava_points:
		reveals.append(Vector3(p.x, p.y, glow_px + tile_px))
	for f in _flares:
		var pos: Vector2 = f["pos"]
		reveals.append(Vector3(pos.x, pos.y, float(f["radius"]) + tile_px))
	var room := mine.lit_room()
	if room != null:
		var around := CrewRoom.SIZE.length() * 0.5 + (ROOM_SPILL + 1.0) * tile_px
		reveals.append(Vector3(room.centre().x, room.centre().y, around))
	var count := reveals.size()
	reveals.resize(MAX_LAVA_GLOWS + MAX_FLARES + 1)
	for mat in mine.terrain_materials:
		mat.set_shader_parameter("lamp", Vector3(at.x, at.y, radius))
		mat.set_shader_parameter("reveals", reveals)
		mat.set_shader_parameter("reveal_count", count)


static func turn_toward(current: Vector2, target: Vector2, rate: float, delta: float) -> Vector2:
	## Exponential ease of a unit direction toward target (frame-rate
	## independent). A zero target keeps the current facing; the result is
	## always unit length, and a 180° flip still turns (via the slerp).
	if target.length_squared() < 0.0001:
		return current
	var to := target.normalized()
	var from := current.normalized() if current.length_squared() > 0.0001 else to
	var t := 1.0 - exp(-maxf(rate, 0.0) * maxf(delta, 0.0))
	if from.dot(to) < -0.999:
		from = from.rotated(0.01)  # break the antiparallel tie for slerp
	return from.slerp(to, t).normalized()


func add_flare(world_pos: Vector2, radius_tiles: float, duration: float) -> void:
	## The ToolRunner drops a flare here (spec C4/EP1-10). Over MAX_FLARES the
	## oldest is displaced so a fresh drop always lights.
	var now := Time.get_ticks_msec() * 0.001
	var tile_px := float(GameState.world.tile_px)
	if _flares.size() >= MAX_FLARES:
		_flares.pop_front()
	_flares.append(
		{"pos": world_pos, "radius": radius_tiles * tile_px, "born": now, "dies": now + duration}
	)


func _update_room(mat: ShaderMaterial, ct: Transform2D, px_per_world: float) -> void:
	## A crew room's lamp opens the dark over that room and no further. It only
	## ever lights because the digger got there, so it gives nothing away (§6).
	var room := mine.lit_room()
	mat.set_shader_parameter("room_light", 0.0 if room == null else room.light)
	if room != null:
		mat.set_shader_parameter("room_pos", ct * room.centre())
		mat.set_shader_parameter("room_half", CrewRoom.SIZE * 0.5 * px_per_world)
		var spill := ROOM_SPILL * GameState.world.tile_px * px_per_world
		mat.set_shader_parameter("room_spill", spill)


func _update_flares(mat: ShaderMaterial, ct: Transform2D, px_per_world: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var i := 0
	while i < _flares.size():
		if now >= float(_flares[i]["dies"]):
			_flares.remove_at(i)
		else:
			i += 1
	var pos := PackedVector2Array()
	pos.resize(MAX_FLARES)
	var radii := PackedFloat32Array()
	radii.resize(MAX_FLARES)
	var strengths := PackedFloat32Array()
	strengths.resize(MAX_FLARES)
	for j in range(mini(_flares.size(), MAX_FLARES)):
		var f := _flares[j]
		pos[j] = ct * Vector2(f["pos"])
		radii[j] = float(f["radius"]) * px_per_world
		# Quick ignite, hold, then fade over the last ~2s of the flare's life.
		var age := now - float(f["born"])
		var remaining := float(f["dies"]) - now
		strengths[j] = clampf(minf(age * 4.0, remaining * 0.5), 0.0, 1.0)
	mat.set_shader_parameter("flare_pos", pos)
	mat.set_shader_parameter("flare_radius", radii)
	mat.set_shader_parameter("flare_strength", strengths)
	mat.set_shader_parameter("flare_count", mini(_flares.size(), MAX_FLARES))
