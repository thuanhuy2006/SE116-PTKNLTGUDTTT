@tool
extends Node3D

## Gắn shader màu lá xanh anime + đung đưa nhẹ cho model cây Trê / Trê2 / Trê3.

const CANOPY_SHADER := preload("res://assets/shaders/anime_tree_canopy.gdshader")

@export var color_top: Color = Color(0.29, 0.60, 0.22, 1.0)
@export var color_bottom: Color = Color(0.11, 0.31, 0.10, 1.0)
@export var color_alt_top: Color = Color(0.33, 0.64, 0.24, 1.0)
@export var color_alt_bottom: Color = Color(0.13, 0.34, 0.11, 1.0)
@export var height_min: float = 6.0
@export var height_max: float = 46.0
@export_range(0.0, 1.5, 0.02) var wind_strength: float = 0.28
@export_range(0.1, 6.0, 0.05) var wind_speed: float = 1.6
@export_range(0.0, 0.8, 0.02) var flutter_strength: float = 0.12
@export_range(0.5, 10.0, 0.1) var flutter_speed: float = 3.6

static var _cached_mats: Dictionary = {}


func _ready() -> void:
	_apply_canopy_shader()


func _apply_canopy_shader() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if not mi.name.to_lower().contains("canopy"):
			continue
		for surf_idx in mi.mesh.get_surface_count():
			var orig_mat := mi.get_active_material(surf_idx)
			var tex: Texture2D = null
			if orig_mat is StandardMaterial3D:
				tex = (orig_mat as StandardMaterial3D).albedo_texture
			var tex_key := tex.resource_path if tex != null else "none"
			var cache_key := "%s|%s|%s|%.2f" % [tex_key, color_top.to_html(false), color_alt_top.to_html(false), height_max]
			var mat: ShaderMaterial = _cached_mats.get(cache_key)
			if mat == null:
				mat = ShaderMaterial.new()
				mat.shader = CANOPY_SHADER
				if tex != null:
					mat.set_shader_parameter("albedo_texture", tex)
				mat.set_shader_parameter("color_top", color_top)
				mat.set_shader_parameter("color_bottom", color_bottom)
				mat.set_shader_parameter("color_alt_top", color_alt_top)
				mat.set_shader_parameter("color_alt_bottom", color_alt_bottom)
				mat.set_shader_parameter("height_min", height_min)
				mat.set_shader_parameter("height_max", height_max)
				mat.set_shader_parameter("wind_strength", wind_strength)
				mat.set_shader_parameter("wind_speed", wind_speed)
				mat.set_shader_parameter("flutter_strength", flutter_strength)
				mat.set_shader_parameter("flutter_speed", flutter_speed)
				_cached_mats[cache_key] = mat
			mi.set_surface_override_material(surf_idx, mat)
