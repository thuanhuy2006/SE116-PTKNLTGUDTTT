class_name HammerShockwaveChain
extends Node3D

## Chuỗi nổ hình tròn tiến về phía trước của kỹ năng E khi cầm Búa (`Skill_e_hammer`):
## - Khi búa đập xuống đất, tạo ra chuỗi `explosion_count` (mặc định 7) vụ nổ hình tròn
##   lần lượt tiến về phía trước mặt người chơi.
## - Càng nổ về sau càng to dần; vụ nổ cuối cùng to gấp `final_scale_ratio` (mặc định 1.5 lần)
##   so với vụ nổ đầu tiên.
## - Mỗi vụ nổ hình tròn đều gây sát thương và đẩy lùi các quái nằm trong phạm vi nổ của nó.

@export var explosion_count: int = 7
@export var first_explosion_distance: float = 1.6
@export var step_distance: float = 1.45
@export var step_interval: float = 0.08
@export var base_radius: float = 1.6
@export var final_scale_ratio: float = 1.5
@export var pushback_speed: float = 13.5
@export var damage_per_explosion: float = 3.0
@export var visual_fade_duration: float = 0.32

var caster: Foxy3D = null
var cast_origin: Vector3 = Vector3.ZERO
var cast_forward: Vector3 = Vector3.BACK

var spawned_count: int = 0
var spawned_radii: Array[float] = []
var spawned_scales: Array[float] = []
var spawned_positions: Array[Vector3] = []
var total_pushback_hits: int = 0

var _elapsed: float = 0.0
var _next_spawn_time: float = 0.0
var _finish_timer: float = 0.0
var _active_visuals: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("hammer_shockwave_chain")
	# Kích hoạt ngay vụ nổ hình tròn đầu tiên tại điểm búa đập xuống
	_spawn_next_explosion()
	_next_spawn_time = step_interval


func is_finished() -> bool:
	return spawned_count >= explosion_count and _active_visuals.is_empty()


func _physics_process(delta: float) -> void:
	_elapsed += delta

	while spawned_count < explosion_count and _elapsed >= _next_spawn_time:
		_spawn_next_explosion()
		_next_spawn_time += step_interval

	_update_visuals(delta)

	if spawned_count >= explosion_count and _active_visuals.is_empty():
		_finish_timer += delta
		if _finish_timer >= 0.05:
			queue_free()


func _spawn_next_explosion() -> void:
	if spawned_count >= explosion_count:
		return

	var idx := spawned_count
	spawned_count += 1

	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	var ratio := float(idx) / float(maxi(1, explosion_count - 1))
	# Càng nổ càng to, cái cuối to gấp 1.5 lần cái đầu
	var scale_mult := lerpf(1.0, final_scale_ratio, ratio)
	var radius_k := base_radius * scale_mult
	var dist := first_explosion_distance + float(idx) * step_distance
	var world_pos := Vector3(
		cast_origin.x + fwd.x * dist,
		cast_origin.y,
		cast_origin.z + fwd.z * dist
	)

	spawned_scales.append(scale_mult)
	spawned_radii.append(radius_k)
	spawned_positions.append(world_pos)

	_create_explosion_visual(idx, world_pos, radius_k, scale_mult)
	_apply_explosion_hit_and_pushback(world_pos, radius_k, fwd)


func _create_explosion_visual(idx: int, world_pos: Vector3, radius_k: float, scale_mult: float) -> void:
	var holder := Node3D.new()
	holder.name = "CircularBlast_%d" % (idx + 1)
	holder.top_level = true
	add_child(holder)
	holder.global_position = world_pos

	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.58, 0.14, 0.85)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.45, 0.10)
	ring_mat.emission_energy_multiplier = 3.2

	# Đĩa tròn dưới mặt đất thể hiện rõ phạm vi nổ hình tròn
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = radius_k
	disc_mesh.bottom_radius = radius_k
	disc_mesh.height = 0.08
	disc_mesh.radial_segments = 24
	var disc := MeshInstance3D.new()
	disc.mesh = disc_mesh
	disc.material_override = ring_mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(0.0, 0.05, 0.0)
	holder.add_child(disc)

	# Cột sóng nổ hình trụ tròn bốc lên từ vòng tròn
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar_mat.albedo_color = Color(1.0, 0.38, 0.10, 0.68)
	pillar_mat.emission_enabled = true
	pillar_mat.emission = Color(1.0, 0.35, 0.08)
	pillar_mat.emission_energy_multiplier = 3.8

	var cyl := CylinderMesh.new()
	cyl.top_radius = radius_k * 0.72
	cyl.bottom_radius = radius_k
	cyl.height = 1.45 * scale_mult
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	var pillar := MeshInstance3D.new()
	pillar.mesh = cyl
	pillar.material_override = pillar_mat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.position = Vector3(0.0, cyl.height * 0.5, 0.0)
	holder.add_child(pillar)

	_active_visuals.append({
		"node": holder,
		"ring_mat": ring_mat,
		"pillar_mat": pillar_mat,
		"pillar": pillar,
		"age": 0.0,
	})


func _update_visuals(delta: float) -> void:
	var i := _active_visuals.size() - 1
	while i >= 0:
		var item: Dictionary = _active_visuals[i]
		var age := float(item["age"]) + delta
		item["age"] = age
		var t := clampf(age / maxf(visual_fade_duration, 0.05), 0.0, 1.0)
		var node := item["node"] as Node3D
		var ring_mat := item["ring_mat"] as StandardMaterial3D
		var pillar_mat := item["pillar_mat"] as StandardMaterial3D
		var pillar := item["pillar"] as Node3D

		if pillar != null:
			pillar.scale = Vector3(1.0 + t * 0.22, 1.0 + t * 0.55, 1.0 + t * 0.22)
		if ring_mat != null:
			ring_mat.albedo_color.a = 0.85 * (1.0 - t)
		if pillar_mat != null:
			pillar_mat.albedo_color.a = 0.68 * (1.0 - t)

		if t >= 1.0:
			if node != null and is_instance_valid(node):
				node.queue_free()
			_active_visuals.remove_at(i)
		i -= 1


func _apply_explosion_hit_and_pushback(center: Vector3, radius_k: float, fwd: Vector3) -> void:
	if caster == null or not is_instance_valid(caster):
		return

	var enemies := caster.find_enemies_in_sphere(center + Vector3.UP * 0.6, radius_k)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var diff := enemy.global_position - center
		diff.y = 0.0
		var radial_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		# Đẩy lùi quái về phía trước theo hướng chuỗi nổ tiến tới kết hợp văng ra khỏi tâm nổ
		var push_dir := (fwd * 0.78 + radial_dir * 0.22).normalized()
		var vel := push_dir * pushback_speed + Vector3(0.0, 1.6, 0.0)

		caster.apply_enemy_displacement(enemy, vel, 0.38)
		total_pushback_hits += 1

		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, damage_per_explosion)
			caster.apply_enemy_displacement(enemy, vel, 0.38)
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", damage_per_explosion)
			caster.apply_enemy_displacement(enemy, vel, 0.38)
		caster.apply_enemy_slow(enemy)
