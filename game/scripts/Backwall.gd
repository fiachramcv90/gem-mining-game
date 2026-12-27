class_name Backwall
extends ColorRect
## EP2 phase 3: the tunnel backwall (see backwall.gdshader). Lives on a
## CanvasLayer below the world; per frame it only hands the shader the
## canvas transform's scale and origin so the pattern is pinned to world
## pixels. No tile layer, no texture, no per-frame CPU pixels.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/backwall.gdshader")
	mat.set_shader_parameter("wall", Palette.BACKWALL)
	mat.set_shader_parameter("chisel", Palette.BACKWALL_CHISEL)
	mat.set_shader_parameter("seam", Palette.BACKWALL_SEAM)
	mat.set_shader_parameter("sky", Palette.SKY_HIGH)
	material = mat


func _process(_delta: float) -> void:
	var mat := material as ShaderMaterial
	var ct := get_viewport().get_canvas_transform()
	mat.set_shader_parameter("view_size", size)
	mat.set_shader_parameter("world_px", ct.get_scale().x)
	mat.set_shader_parameter("world_origin", ct.origin)
