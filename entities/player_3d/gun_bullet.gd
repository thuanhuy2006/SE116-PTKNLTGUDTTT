class_name GunBullet
extends Area3D

## Đạn tốc độ cao của vũ khí Súng (`GunBullet`):
## - Không phải hitscan tức thời ("bắn không trúng ngay mà bắn ra đạn tốc độ cao thôi").
## - Di chuyển theo vector `direction` với tốc độ `speed` (mặc định ~38 m/s).
## - Nếu súng đang ở trạng thái cường hóa (`is_enhanced == true` khi bật Skill E),
##   đạn phát sáng mạnh hơn và đẩy lùi (`enhanced_push_speed`) mục tiêu trúng đòn.
## - Tương thích với câu đố `WindChimeTotem` (group `"player_bullet"`, tên có `"Bullet"`),
##   `WeaponObstacle` (`Kind.EYE_SWITCH` -> `clear_obstacle()`), và `tail_hittable`.

var caster: Node3D = null
var direction: Vector3 = Vector3.BACK
var speed: float = 42.0
var damage: float = 10.0
var max_distance: float = 30.0
var hit_radius: float = 0.58
## Cột trúng đạn theo độ cao (so với chân Foxy): quái thấp hơn tới `HIT_COLUMN_DOWN` m / cao hơn tới `HIT_COLUMN_UP` m
const HIT_COLUMN_DOWN := 2.0
const HIT_COLUMN_UP := 1.6
var is_enhanced: bool = false
var enhanced_push_speed: float = 16.0
var piercing: bool = false
var passive_swing_id: int = 0
var passive_gain_amount: int = 0

const MAX_BOUNCES: int = 4

var _traveled: float = 0.0
var _hit_ids: Dictionary = {}
var _last_reflector: Node3D = null
var _bounce_count: int = 0
var _reflected_in_step: bool = false
var _is_despawned: bool = false
var _visual_root: Node3D
var _core_mat: StandardMaterial3D
var _trail_mat: StandardMaterial3D


func _ready() -> void:
	if not is_in_group("player_bullet"):
		add_to_group("player_bullet")
	collision_layer = 8
	collision_mask = 25
	monitoring = true
	monitorable = true

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var sph := SphereShape3D.new()
	sph.radius = hit_radius
	cs.shape = sph
	add_child(cs)

	if direction.length_squared() < 0.0001:
		direction = Vector3.BACK
	else:
		direction = direction.normalized()

	_build_visuals()
	_orient_visuals()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var core_color := Color(1.0, 0.45, 0.18) if is_enhanced else Color(1.0, 0.88, 0.32)
	var glow_color := Color(0.25, 0.95, 1.0) if is_enhanced else Color(0.35, 0.88, 1.0)

	_core_mat = StandardMaterial3D.new()
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(core_color.r, core_color.g, core_color.b, 0.96)
	_core_mat.emission_enabled = true
	_core_mat.emission = core_color
	_core_mat.emission_energy_multiplier = 4.2 if is_enhanced else 3.0

	_trail_mat = StandardMaterial3D.new()
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.68 if is_enhanced else 0.50)
	_trail_mat.emission_enabled = true
	_trail_mat.emission = glow_color
	_trail_mat.emission_energy_multiplier = 3.2 if is_enhanced else 2.2

	var r_scale := 1.38 if is_enhanced else 1.08

	# Đầu đạn năng lượng phát sáng rực
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.14 * r_scale
	head_mesh.height = 0.28 * r_scale
	head_mesh.radial_segments = 12
	head_mesh.rings = 6
	var head_mi := MeshInstance3D.new()
	head_mi.mesh = head_mesh
	head_mi.material_override = _core_mat
	head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_mi.position = Vector3(0.0, 0.0, 0.08 * r_scale)
	_visual_root.add_child(head_mi)

	# Mũi nhọn khí động học phía trước
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.01 * r_scale
	tip_mesh.bottom_radius = 0.11 * r_scale
	tip_mesh.height = 0.34 * r_scale
	tip_mesh.radial_segments = 10
	var tip_mi := MeshInstance3D.new()
	tip_mi.mesh = tip_mesh
	tip_mi.material_override = _core_mat
	tip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tip_mi.rotation.x = PI * 0.5
	tip_mi.position = Vector3(0.0, 0.0, 0.22 * r_scale)
	_visual_root.add_child(tip_mi)

	# Đuôi vệt đạn kéo dài theo trục Z cục bộ
	var streak_mesh := CylinderMesh.new()
	streak_mesh.top_radius = 0.015 * r_scale
	streak_mesh.bottom_radius = 0.11 * r_scale
	streak_mesh.height = 1.35 * r_scale
	streak_mesh.radial_segments = 10
	var streak_mi := MeshInstance3D.new()
	streak_mi.mesh = streak_mesh
	streak_mi.material_override = _trail_mat
	streak_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak_mi.rotation.x = PI * 0.5
	streak_mi.position = Vector3(0.0, 0.0, -0.62 * r_scale)
	_visual_root.add_child(streak_mi)

	# Vỏ halo ngoài nhẹ
	var halo_mesh := CylinderMesh.new()
	halo_mesh.top_radius = 0.04 * r_scale
	halo_mesh.bottom_radius = 0.18 * r_scale
	halo_mesh.height = 0.80 * r_scale
	halo_mesh.radial_segments = 10
	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = halo_mesh
	halo_mi.material_override = _trail_mat
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo_mi.rotation.x = PI * 0.5
	halo_mi.position = Vector3(0.0, 0.0, -0.25 * r_scale)
	_visual_root.add_child(halo_mi)

	# Nguồn sáng rọi mặt đất/tường khi viên đạn bay qua
	var bullet_light := OmniLight3D.new()
	bullet_light.name = "BulletLight"
	bullet_light.light_color = Color(1.0, 0.55, 0.22) if is_enhanced else Color(0.28, 0.88, 1.0)
	bullet_light.light_energy = 1.8 if is_enhanced else 1.25
	bullet_light.omni_range = 3.8 if is_enhanced else 2.8
	bullet_light.shadow_enabled = false
	_visual_root.add_child(bullet_light)


func _orient_visuals() -> void:
	if _visual_root == null:
		return
	var flat_dir := Vector3(direction.x, 0.0, direction.z)
	if flat_dir.length_squared() > 0.0001:
		_visual_root.rotation.y = atan2(flat_dir.x, flat_dir.z)


func _Despawn() -> void:
	if _is_despawned:
		return
	_is_despawned = true
	queue_free()


func _physics_process(delta: float) -> void:
	if _is_despawned or is_queued_for_deletion() or not is_inside_tree():
		return
	var step_dist := speed * delta
	if step_dist <= 0.0:
		return

	var prev_pos := global_position
	var next_pos := prev_pos + direction * step_dist
	global_position = next_pos
	_traveled += step_dist

	if _sweep_hits(prev_pos, next_pos):
		if not piercing:
			_Despawn()
			return

	if _traveled >= max_distance:
		_Despawn()


func _sweep_hits(from_pos: Vector3, to_pos: Vector3) -> bool:
	var hit_any := false
	var seg := to_pos - from_pos
	var seg_len := seg.length()
	var steps := maxi(1, int(ceil(seg_len / maxf(hit_radius * 0.75, 0.25))))

	for i in range(1, steps + 1):
		var ratio := float(i) / float(steps)
		var sample_pos := from_pos.lerp(to_pos, ratio)
		_reflected_in_step = false
		if _check_point_hit(sample_pos):
			hit_any = true
			if not piercing:
				return true
		if _reflected_in_step:
			return false

	return hit_any


func _check_point_hit(sample_pos: Vector3) -> bool:
	var hit_anything := false

	# 1. Kiểm tra quái qua helper của Foxy3D (bỏ qua khối đẩy/đụn cát/gương phản xạ thuộc no_gun_auto_aim)
	if caster != null and is_instance_valid(caster) and caster.has_method("find_enemies_in_sphere"):
		# Quét trên mặt phẳng ngang quanh vị trí viên đạn để không trượt quái cao/thấp
		# Dò theo CỘT ĐỨNG quanh đường đạn: quái đứng thấp / cao hơn Foxy (ếch dưới nước khi Foxy trên cầu tàu, quái
		# trên gò) vẫn trúng – trước đây khoảng cách 3D tới tâm cầu làm lệch > 0,9 m độ cao là trượt hẳn.
		var search_pos := Vector3(sample_pos.x, caster.global_position.y + 0.75, sample_pos.z)
		var enemies: Array = caster.call("find_enemies_in_sphere", search_pos, hit_radius + 0.35 + HIT_COLUMN_DOWN)
		for enemy_variant in enemies:
			var enemy := enemy_variant as Node3D
			if enemy == null or not is_instance_valid(enemy):
				continue
			if enemy.is_in_group("no_gun_auto_aim") or enemy.has_method("try_reflect_bullet"):
				continue
			# Kiểm tra khoảng cách ngang thực tế tới tâm viên đạn
			var horiz_dist := Vector2(enemy.global_position.x - sample_pos.x, enemy.global_position.z - sample_pos.z).length()
			if horiz_dist > hit_radius + 0.55:
				continue
			var dy := enemy.global_position.y - caster.global_position.y
			if dy < -HIT_COLUMN_DOWN or dy > HIT_COLUMN_UP:
				continue
			var iid := enemy.get_instance_id()
			if _hit_ids.has(iid):
				continue
			_hit_ids[iid] = true
			_apply_hit_to_target(enemy, sample_pos)
			hit_anything = true
			if not piercing:
				return true

	# 2. Quét vật lý trực tiếp cho gương phản xạ, công tắc câu đố và vật cản chắn đạn
	if is_inside_tree() and get_world_3d() != null:
		var query := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = hit_radius
		query.shape = sph
		query.transform = Transform3D(Basis.IDENTITY, sample_pos)
		query.collision_mask = 25
		query.collide_with_areas = true
		query.collide_with_bodies = true
		var ex: Array[RID] = ForestTerrain.query_exclude().duplicate()
		if caster is CollisionObject3D and is_instance_valid(caster):
			ex.append((caster as CollisionObject3D).get_rid())
		query.exclude = ex
		var hits := get_world_3d().direct_space_state.intersect_shape(query, 16)

		# 2a. Ưu tiên xử lý khối Gương Phản Xạ 90° (DesertReflectorBlock)
		for hit in hits:
			if not hit.has("collider"):
				continue
			var col := hit["collider"] as Node
			if col == null or not is_instance_valid(col):
				continue
			var reflector := _find_reflector_node(col)
			if reflector != null:
				if reflector == _last_reflector:
					continue
				var out_dir: Vector3 = reflector.call("try_reflect_bullet", direction)
				if out_dir != Vector3.ZERO and _bounce_count < MAX_BOUNCES:
					_last_reflector = reflector
					_bounce_count += 1
					global_position = Vector3(reflector.global_position.x, global_position.y, reflector.global_position.z) + out_dir * 0.65
					direction = out_dir.normalized()
					_traveled = 0.0
					_orient_visuals()
					_spawn_reflect_spark(Vector3(reflector.global_position.x, global_position.y, reflector.global_position.z))
					_reflected_in_step = true
					return false
				else:
					# Đạn bắn vào mặt lưng trụ phản xạ (hoặc quá số lần dội tối đa) -> hủy đạn
					_spawn_hit_spark(sample_pos)
					_Despawn()
					return true

		# 2b. Kiểm tra kích hoạt công tắc / bia ngắm câu đố (EYE_SWITCH, WindChimeTotem, PlatePopupTarget...)
		for hit in hits:
			if not hit.has("collider"):
				continue
			var col := hit["collider"] as Node
			if col == null or not is_instance_valid(col):
				continue
			if _try_trigger_puzzle_object(col, sample_pos):
				hit_anything = true
				if not piercing:
					_Despawn()
					return true

		# 2c. Kiểm tra vật cản tĩnh chắn đường đạn (tường đá, DuneShotBlocker, khối đá...)
		for hit in hits:
			if not hit.has("collider"):
				continue
			var col := hit["collider"] as Node
			if col == null or not is_instance_valid(col):
				continue
			if _is_bullet_blocker(col):
				_spawn_hit_spark(sample_pos)
				_Despawn()
				return true

	return hit_anything


func _apply_hit_to_target(enemy: Node3D, impact_pos: Vector3) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return

	# Nếu là WeaponObstacle loại EYE_SWITCH (cần Súng) → mở khóa ngay!
	if enemy.is_in_group("weapon_obstacle") and "kind" in enemy and int(enemy.get("kind")) == 2 and enemy.has_method("clear_obstacle"):
		enemy.call("clear_obstacle")
		_spawn_hit_spark(impact_pos)
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", enemy)
		return

	if enemy.has_method("on_shot"):
		var shot_from := caster.global_position if ("interact_range" in enemy and caster != null and is_instance_valid(caster)) else impact_pos
		enemy.call("on_shot", shot_from)
		_spawn_hit_spark(impact_pos)
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", enemy)
		return

	var push_dir := Vector3(direction.x, 0.0, direction.z)
	if push_dir.length_squared() < 0.0001:
		push_dir = Vector3.BACK
	else:
		push_dir = push_dir.normalized()

	var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
	if hurt != null:
		hurt.take_damage(push_dir, damage)
	elif enemy.has_method("take_damage"):
		enemy.call("take_damage", damage)

	if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
		var hit_from := caster.global_position if (enemy.is_in_group("chest") and caster != null and is_instance_valid(caster)) else impact_pos
		enemy.call("on_tail_hit", hit_from, false)

	# Nếu đang bật trạng thái cường hóa (Skill E) → đẩy lùi mục tiêu trúng đạn!
	if is_enhanced and caster != null and is_instance_valid(caster) and caster.has_method("apply_enemy_displacement"):
		var vel := push_dir * enhanced_push_speed + Vector3(0.0, 1.35, 0.0)
		caster.call("apply_enemy_displacement", enemy, vel, 0.42)

	_spawn_hit_spark(impact_pos)
	if passive_swing_id > 0 and passive_gain_amount > 0 and caster != null and is_instance_valid(caster) and caster.has_method("award_normal_attack_passive"):
		caster.call("award_normal_attack_passive", passive_swing_id, passive_gain_amount)
	if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
		caster.emit_signal("attack_landed", enemy)


func _find_reflector_node(col: Node) -> Node3D:
	var cur := col
	while cur != null:
		if not is_instance_valid(cur) or cur == caster:
			return null
		if cur is Node3D and cur.has_method("try_reflect_bullet"):
			return cur as Node3D
		cur = cur.get_parent()
	return null


func _is_bullet_blocker(col: Node) -> bool:
	if col == null or not is_instance_valid(col) or col == caster:
		return false
	if _find_reflector_node(col) != null:
		return false
	var cur := col
	while cur != null:
		if cur == caster or cur.name == "PlateArea":
			return false
		if cur.is_in_group("bullet_pass_through"):
			return false
		var lower_name := cur.name.to_lower()
		if lower_name.contains("floor") or lower_name.contains("ground") or lower_name.contains("terrain"):
			if not cur.is_in_group("bullet_blocker"):
				return false
		if cur.is_in_group("bullet_blocker") or cur.is_in_group("no_gun_auto_aim"):
			return true
		cur = cur.get_parent()
	return col is StaticBody3D


func _try_trigger_puzzle_object(col: Node, impact_pos: Vector3) -> bool:
	if col != null and col.name == "PlateArea":
		return false
	var cur := col
	while cur != null:
		if not is_instance_valid(cur) or cur == caster:
			return false
		if cur.name == "PlateArea" or cur.is_in_group("no_gun_auto_aim") or cur.has_method("try_reflect_bullet"):
			return false
		var iid := cur.get_instance_id()
		if _hit_ids.has(iid):
			return false
		if cur.is_in_group("weapon_obstacle") and "kind" in cur and int(cur.get("kind")) == 2 and cur.has_method("clear_obstacle"):
			_hit_ids[iid] = true
			cur.call("clear_obstacle")
			_spawn_hit_spark(impact_pos)
			return true
		if cur.is_in_group("wind_chime_totem") and cur.has_method("trigger"):
			_hit_ids[iid] = true
			cur.call("trigger")
			_spawn_hit_spark(impact_pos)
			return true
		if cur.is_in_group("chest") and cur.has_method("on_tail_hit"):
			_hit_ids[iid] = true
			var from_pos := caster.global_position if (caster != null and is_instance_valid(caster)) else impact_pos
			cur.call("on_tail_hit", from_pos, false)
			_spawn_hit_spark(impact_pos)
			return true
		if cur.has_method("on_shot"):
			_hit_ids[iid] = true
			var shot_from := caster.global_position if ("interact_range" in cur and caster != null and is_instance_valid(caster)) else impact_pos
			cur.call("on_shot", shot_from)
			_spawn_hit_spark(impact_pos)
			return true
		cur = cur.get_parent()
	return false


func _spawn_reflect_spark(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := get_parent()
	if host == null:
		return
	var spark := Node3D.new()
	spark.name = "GunBulletReflectSpark"
	host.add_child(spark)
	spark.global_position = pos

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var col := Color(0.25, 0.96, 0.90, 0.92)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 4.2

	var sph := SphereMesh.new()
	sph.radius = 0.28
	sph.height = 0.56
	sph.radial_segments = 10
	sph.rings = 5
	var mi := MeshInstance3D.new()
	mi.mesh = sph
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.add_child(mi)

	var tw := spark.create_tween()
	tw.tween_property(spark, "scale", Vector3.ONE * 1.9, 0.15)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.15)
	tw.tween_callback(spark.queue_free)


func _spawn_hit_spark(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := get_parent()
	if host == null:
		return
	var spark := Node3D.new()
	spark.name = "GunBulletImpact"
	host.add_child(spark)
	spark.global_position = pos

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var col := Color(1.0, 0.45, 0.18, 0.85) if is_enhanced else Color(0.4, 0.92, 1.0, 0.78)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 3.5

	var sph := SphereMesh.new()
	var r := 0.34 if is_enhanced else 0.22
	sph.radius = r
	sph.height = r * 2.0
	sph.radial_segments = 10
	sph.rings = 5
	var mi := MeshInstance3D.new()
	mi.mesh = sph
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.add_child(mi)

	var ring_mat := mat.duplicate() as StandardMaterial3D
	ring_mat.albedo_color = Color(0.55, 0.96, 1.0, 0.78)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = r * 0.65
	ring_mesh.outer_radius = r * 1.15
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_mesh
	ring_mi.material_override = ring_mat
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_mi.rotation.x = PI * 0.5
	spark.add_child(ring_mi)

	var impact_light := OmniLight3D.new()
	impact_light.light_color = Color(col.r, col.g, col.b)
	impact_light.light_energy = 2.6 if is_enhanced else 1.8
	impact_light.omni_range = 3.5
	impact_light.shadow_enabled = false
	spark.add_child(impact_light)

	var tw := spark.create_tween()
	tw.tween_property(spark, "scale", Vector3.ONE * (2.35 if is_enhanced else 1.85), 0.16)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.16)
	tw.parallel().tween_property(ring_mat, "albedo_color:a", 0.0, 0.16)
	tw.parallel().tween_property(impact_light, "light_energy", 0.0, 0.16)
	tw.tween_callback(spark.queue_free)
