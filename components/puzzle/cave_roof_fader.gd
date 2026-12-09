class_name CaveRoofFader
extends Node3D

## Smoothly fades the cave roof canopy & gate lintel visuals when the player enters the cave
## so top-down gameplay remains clear while blending seamlessly from outside.

const FADE_TERRAIN_SHADER_PATH := "res://assets/shaders/desert_terrain_fade.gdshader"
const TERRAIN_MAT_PATH := "res://assets/materials/desert_v3_terrain_material.tres"

@export var roof_mesh_path: NodePath = NodePath("RoofMesh")
@export var extra_fade_paths: Array[NodePath] = []
@export var fade_shader_path: String = FADE_TERRAIN_SHADER_PATH
@export var terrain_mat_path: String = TERRAIN_MAT_PATH
@export var cave_bounds_min: Vector3 = Vector3(-92.5, -1.0, -83.5)
@export var cave_bounds_max: Vector3 = Vector3(-79.5, 6.5, -68.8)
@export var min_alpha: float = 0.08
@export var fade_speed: float = 4.2

var current_fade: float = 1.0

var _roof_mesh: MeshInstance3D
var _opaque_roof_mat: ShaderMaterial
var _fade_roof_mat: ShaderMaterial
var _extra_entries: Array[Dictionary] = []
var _applied_opaque: bool = true


func _ready() -> void:
	if not is_in_group(&"cave_roof_fader"):
		add_to_group(&"cave_roof_fader")
	_roof_mesh = get_node_or_null(roof_mesh_path) as MeshInstance3D
	if _roof_mesh != null:
		if _roof_mesh.material_override is ShaderMaterial:
			_opaque_roof_mat = _roof_mesh.material_override as ShaderMaterial
		else:
			_opaque_roof_mat = ResourceLoader.load(terrain_mat_path) as ShaderMaterial
		if _opaque_roof_mat != null:
			_fade_roof_mat = _opaque_roof_mat.duplicate() as ShaderMaterial
			var fade_shader := ResourceLoader.load(fade_shader_path) as Shader
			if fade_shader != null and _fade_roof_mat != null:
				_fade_roof_mat.shader = fade_shader
				_fade_roof_mat.set_shader_parameter(&"fade_alpha", 1.0)

	_collect_extra_entries()
	current_fade = 1.0
	_apply_fade(current_fade, true)


func _collect_extra_entries() -> void:
	_extra_entries.clear()
	for np in extra_fade_paths:
		var node := get_node_or_null(np)
		if node == null:
			continue
		var mi := node as MeshInstance3D
		if mi == null:
			mi = node.get_node_or_null("Mesh") as MeshInstance3D
		if mi == null:
			continue
		var orig_mat: Material = mi.material_override
		if orig_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			orig_mat = mi.mesh.surface_get_material(0)
		var fade_mat: StandardMaterial3D = null
		var base_a := 1.0
		if orig_mat is StandardMaterial3D:
			var dup := (orig_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			base_a = dup.albedo_color.a
			fade_mat = dup
		_extra_entries.append({
			"mi": mi,
			"opaque_mat": orig_mat,
			"fade_mat": fade_mat,
			"base_alpha": base_a,
		})


func is_player_inside_cave() -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	for p_var in get_tree().get_nodes_in_group(&"player"):
		var p := p_var as Node3D
		if p == null or not is_instance_valid(p):
			continue
		var pos := p.global_position
		if pos.x >= cave_bounds_min.x and pos.x <= cave_bounds_max.x \
		and pos.y >= cave_bounds_min.y and pos.y <= cave_bounds_max.y \
		and pos.z >= cave_bounds_min.z and pos.z <= cave_bounds_max.z:
			return true
	return false


func _process(delta: float) -> void:
	var target := min_alpha if is_player_inside_cave() else 1.0
	current_fade = move_toward(current_fade, target, fade_speed * delta)
	_apply_fade(current_fade, false)


func _apply_fade(alpha: float, force: bool = false) -> void:
	var want_opaque := alpha >= 0.995
	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if alpha >= 0.75 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var has_global_occ := is_inside_tree() and get_tree() != null and not get_tree().get_nodes_in_group(&"camera_occlusion_controller").is_empty()

	if has_global_occ:
		_applied_opaque = want_opaque
		return

	if _roof_mesh != null and is_instance_valid(_roof_mesh):
		if want_opaque:
			if force or not _applied_opaque:
				if _opaque_roof_mat != null:
					_roof_mesh.material_override = _opaque_roof_mat
			_roof_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			if force or _applied_opaque:
				if _fade_roof_mat != null:
					_roof_mesh.material_override = _fade_roof_mat
			if _fade_roof_mat != null:
				_fade_roof_mat.set_shader_parameter(&"fade_alpha", alpha)
			_roof_mesh.cast_shadow = shadow_mode

	for entry in _extra_entries:
		var mi := entry["mi"] as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			continue
		var fmat := entry["fade_mat"] as StandardMaterial3D
		if want_opaque:
			if force or not _applied_opaque:
				mi.material_override = entry["opaque_mat"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			if fmat != null:
				if force or _applied_opaque:
					mi.material_override = fmat
				var col := fmat.albedo_color
				col.a = float(entry["base_alpha"]) * alpha
				fmat.albedo_color = col
			mi.cast_shadow = shadow_mode

	_applied_opaque = want_opaque
