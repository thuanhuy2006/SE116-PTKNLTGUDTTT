class_name VolcanicMeteorZone
extends Area3D

## Vùng thiên thạch núi lửa rơi định kỳ:
## - Kích hoạt khi Foxy bước vào vùng Area3D.
## - Mỗi chu kỳ hiện vòng cảnh báo đỏ dưới mặt đất trong `telegraph_time` giây trước khi tảng thiên thạch
##   rơi từ trên cao xuống, gây sát thương nổ AOE `blast_radius` nếu không kịp né.

@export var spawn_interval: float = 2.6
@export var telegraph_time: float = 1.25
@export var blast_radius: float = 2.4
@export var damage_amount: int = 15
@export var drop_height: float = 18.0
@export var max_scatter_radius: float = 7.5
@export var terrain_data_path: String = "res://levels/mountain/mountain_region_terrain.res"

var active_meteors: int = 0
var last_impact_count: int = 0
var _timer: float = 0.8
var _terrain_data: Resource = null


func _ready() -> void:
	add_to_group("volcanic_meteor_zone")
	monitoring = true
	monitorable = false
	if ResourceLoader.exists(terrain_data_path):
		_terrain_data = ResourceLoader.load(terrain_data_path)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var p := _get_player_inside()
	if p == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = spawn_interval
		var offset := Vector3(randf_range(-max_scatter_radius, max_scatter_radius), 0.0, randf_range(-max_scatter_radius, max_scatter_radius))
		var target := p.global_position + offset * 0.65
		target.y = _ground_y_at(target.x, target.z, p.global_position.y)
		force_spawn_meteor(target)


func force_spawn_meteor(target_pos: Vector3) -> Node3D:
	active_meteors += 1
	var meteor_root := Node3D.new()
	meteor_root.name = "VolcanicMeteor"
	add_child(meteor_root)
	meteor_root.global_position = target_pos

	# Vòng cảnh báo đỏ dưới đất
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = blast_radius
	cyl.bottom_radius = blast_radius
	cyl.height = 0.06
	cyl.radial_segments = 24
	ring.mesh = cyl
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 0.18, 0.08, 0.42)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.2, 0.05)
	ring_mat.emission_energy_multiplier = 1.8
	ring.material_override = ring_mat
	meteor_root.add_child(ring)

	# Khối thiên thạch rơi từ trên cao
	var rock := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.72
	sph.height = 1.44
	sph.radial_segments = 8
	sph.rings = 4
	rock.mesh = sph
	rock.position = Vector3(0.0, drop_height, 0.0)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.24, 0.14, 0.10)
	rock_mat.emission_enabled = true
	rock_mat.emission = Color(1.0, 0.36, 0.05)
	rock_mat.emission_energy_multiplier = 2.6
	rock.material_override = rock_mat
	meteor_root.add_child(rock)

	var tw := meteor_root.create_tween()
	tw.tween_property(rock, "position:y", 0.4, telegraph_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ring, "scale", Vector3(1.08, 1.0, 1.08), telegraph_time)
	tw.tween_callback(func(): _on_meteor_impact(meteor_root, target_pos, ring, rock))
	Sfx.play_3d(&"fan_wind_wave", target_pos + Vector3.UP * 4.0, -4.0, 0.08, 0.65)
	return meteor_root


func _on_meteor_impact(meteor_root: Node3D, target_pos: Vector3, ring: MeshInstance3D, rock: MeshInstance3D) -> void:
	last_impact_count += 1
	Sfx.play_3d(&"hammer_knockup_slam", target_pos, 0.5, 0.08, 0.78)
	for p_var in get_tree().get_nodes_in_group("player"):
		var p := p_var as Node3D
		if p == null or not is_instance_valid(p):
			continue
		var d := Vector2(p.global_position.x - target_pos.x, p.global_position.z - target_pos.z).length()
		if d <= blast_radius and absf(p.global_position.y - target_pos.y) <= 2.6:
			var health := p.get_node_or_null("Health")
			if health != null and health.has_method("damage"):
				health.call("damage", damage_amount, target_pos)
	if is_instance_valid(ring):
		ring.visible = false
	if is_instance_valid(rock):
		var tw := meteor_root.create_tween()
		tw.tween_property(rock, "scale", Vector3.ONE * 2.1, 0.12)
		tw.tween_property(rock, "scale", Vector3.ZERO, 0.18)
		tw.tween_callback(func():
			active_meteors = maxi(active_meteors - 1, 0)
			if is_instance_valid(meteor_root):
				meteor_root.queue_free()
		)
	else:
		active_meteors = maxi(active_meteors - 1, 0)
		if is_instance_valid(meteor_root):
			meteor_root.queue_free()


func _ground_y_at(x: float, z: float, fallback_y: float) -> float:
	if _terrain_data != null and _terrain_data.has_method("height_at"):
		var h: float = float(_terrain_data.call("height_at", x, z))
		if h > -3.5:
			return h
	return fallback_y


func _get_player_inside() -> Node3D:
	for b in get_overlapping_bodies():
		if b is Node3D and b.is_in_group("player"):
			return b as Node3D
	return null
