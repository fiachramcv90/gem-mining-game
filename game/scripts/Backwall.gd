class_name Backwall
extends ColorRect
## EP2: the full-screen quad behind the world (see backwall.gdshader) — the
## tunnel backwall below ground, the sky above it. Per frame it only hands
## the shader the canvas transform, so the picture is pinned to world
## pixels. No tile layer, no per-frame CPU pixels.

## Seconds for the title's dusk to turn to day once play starts.
const DAWN_SECS := 2.5

var _hud: HUD
var _dusk := 1.0


func _ready() -> void:
	# The title and hub pause the tree; the sky behind them must not freeze
	# on a stale transform.
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/backwall.gdshader")
	var decor := PackedColorArray()
	for band in range(5):
		decor.append(Palette.band_dark(band))
		decor.append(Palette.band_mid(band))
		decor.append(Palette.band_light(band))
		decor.append(Palette.band_rim(band))
	mat.set_shader_parameter("decor", decor)
	var ramps := {
		"walls": Palette.BACKWALLS,
		"marks": Palette.BACKWALL_MARKS,
		"mote": Palette.MOTES,
		"timber": Palette.TIMBER,
		"grass_ramp": Palette.GRASS,
		"day_sky": Palette.DAY_SKY,
		"dusk_sky": Palette.DUSK_SKY,
		"day_ridge": Palette.DAY_RIDGES,
		"dusk_ridge": Palette.DUSK_RIDGES,
		"day_cloud": Palette.DAY_CLOUD,
		"dusk_cloud": Palette.DUSK_CLOUD,
		"day_sun": Palette.DAY_SUN,
		"dusk_sun": Palette.DUSK_SUN,
	}
	for key: String in ramps:
		mat.set_shader_parameter(key, PackedColorArray(ramps[key]))
	mat.set_shader_parameter("star", Palette.STAR)
	material = mat


func setup(mine: Mine, hud: HUD) -> void:
	_hud = hud
	mine.share_terrain(material as ShaderMaterial)


func _process(delta: float) -> void:
	var mat := material as ShaderMaterial
	var ct := get_viewport().get_canvas_transform()
	mat.set_shader_parameter("view_size", size)
	mat.set_shader_parameter("world_px", ct.get_scale().x)
	mat.set_shader_parameter("world_origin", ct.origin)
	mat.set_shader_parameter("motion", 0.0 if Settings.reduce_motion() else 1.0)
	var target := 1.0 if _hud == null or _hud.on_title() else 0.0
	# Reduce-motion: the sky just changes, no dissolve or climbing sun.
	var step := 1.0 if Settings.reduce_motion() else delta / DAWN_SECS
	_dusk = move_toward(_dusk, target, step)
	mat.set_shader_parameter("dusk", _dusk)
