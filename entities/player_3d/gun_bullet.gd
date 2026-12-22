class_name GunBullet
extends Area3D

## Đạn tốc độ cao của vũ khí Súng (`GunBullet`):
## - Không phải hitscan tức thời ("bắn không trúng ngay mà bắn ra đạn tốc độ cao thôi").
## - Di chuyển theo vector `direction` với tốc độ `speed` (mặc định ~38 m/s).
## - Nếu súng đang ở trạng thái cường hóa (`is_enhanced == true` khi bật Skill E),
##   đạn phát sáng mạnh hơn và đẩy lùi (`enhanced_push_speed`) mục tiêu trúng đòn.
## - Tương thích với câu đố `WindChimeTotem` (group `"player_bullet"`, tên có `"Bullet"`),
##   `WeaponObstacle` (`Kind.EYE_SWITCH` -> `clear_obstacle()`), và `tail_hittable`.

const FxBatch := preload("res://components/perf/fx_batch.gd")

var caster: Node3D = null
var direction: Vector3 = Vector3.BACK
var speed: float = 42.0
var damage: float = 10.0
var max_distance: float = 30.0
## Bay 3D tới mục tiêu trên cao (Foxy3D.spawn_gun_bullet đặt khi nhắm group "gun_air_target"): dò trúng quanh chính viên
## đạn thay vì cột đứng theo độ cao Foxy
var aim_3d: bool = false
var hit_radius: float = 0.58
## Cột trúng đạn theo độ cao (so với chân Foxy): quái thấp hơn tới `HIT_COLUMN_DOWN` m / cao hơn tới `HIT_COLUMN_UP` m
const HIT_COLUMN_DOWN := 2.0
const HIT_COLUMN_UP := 1.6
var is_enhanced: bool = false
## Loại đòn (Vô Tận) ghi lúc bắn: "ult" = phân thân của chiêu R, "dash" = chém lướt; trống = đạn thường / cường hóa.
var hit_kind: String = ""
var enhanced_push_speed: float = 16.0
var piercing: bool = false
var passive_swing_id: int = 0
var passive_gain_amount: int = 0

## Chế độ đạn đại bác tròn bay parabol (Skill E cường hóa Súng)
var is_parabolic: bool = false
var parabola_start: Vector3 = Vector3.ZERO
var parabola_target: Vector3 = Vector3.ZERO
var parabola_flight_time: float = 0.55
var parabola_arc_lift: float = 0.85
var explosion_radius: float = 2.6
var cannonball_push_speed: float = 6.5
var _parabola_elapsed: float = 0.0
var _exploded: bool = false

const MAX_BOUNCES: int = 4

var _traveled: float = 0.0
var _hit_ids: Dictionary = {}
var _last_reflector: Node3D = null
var _bounce_count: int = 0
var _reflected_in_step: bool = false
var _is_despawned: bool = false
var _visual_root: Node3D
var _query: PhysicsShapeQueryParameters3D
## Kết quả dò chung của bước đang bay (`_gather_step`)
var _near_enemies: Array = []
var _near_solid := false
var _near_ambush := false
## Hình viên đạn thường [thường, cường hóa] – 1 mesh 2 bề mặt (lõi, vệt) dùng chung mọi viên
static var _shared_mesh: Array[ArrayMesh] = [null, null]
static var _cannon_core_mesh: SphereMesh = null
static var _cannon_core_mat: StandardMaterial3D = null
static var _cannon_aura_mesh: SphereMesh = null
static var _cannon_aura_mat: StandardMaterial3D = null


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

	if is_parabolic:
		if _cannon_core_mesh == null:
			var bm := SphereMesh.new()
			bm.radius = 0.22
			bm.height = 0.44
			bm.radial_segments = 14
			bm.rings = 8
			_cannon_core_mesh = bm
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.18, 0.16, 0.20, 1.0)
			bmat.metallic = 0.78
			bmat.roughness = 0.32
			bmat.emission_enabled = true
			bmat.emission = Color(1.0, 0.42, 0.12)
			bmat.emission_energy_multiplier = 0.9
			_cannon_core_mat = bmat
			var am := SphereMesh.new()
			am.radius = 0.28
			am.height = 0.56
			am.radial_segments = 12
			am.rings = 6
			_cannon_aura_mesh = am
			var amat := StandardMaterial3D.new()
			amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			amat.albedo_color = Color(1.0, 0.52, 0.18, 0.42)
			amat.emission_enabled = true
			amat.emission = Color(1.0, 0.44, 0.12)
			amat.emission_energy_multiplier = 2.4
			_cannon_aura_mat = amat
		# Đạn tròn đại bác cỡ nhỏ + viền rực cam khi bật Skill E
		var ball := MeshInstance3D.new()
		ball.name = "CannonballCore"
		ball.mesh = _cannon_core_mesh
		ball.material_override = _cannon_core_mat
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(ball)

		var aura := MeshInstance3D.new()
		aura.mesh = _cannon_aura_mesh
		aura.material_override = _cannon_aura_mat
		aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(aura)

		if FxBatch.lights_off(self):
			return
		var c_light := OmniLight3D.new()
		c_light.light_color = Color(1.0, 0.55, 0.20)
		c_light.light_energy = 1.6
		c_light.omni_range = 3.2
		c_light.shadow_enabled = false
		_visual_root.add_child(c_light)
		return

	var core_color := Color(1.0, 0.45, 0.18) if is_enhanced else Color(1.0, 0.88, 0.32)
	var glow_color := Color(0.25, 0.95, 1.0) if is_enhanced else Color(0.35, 0.88, 1.0)

	var mi := MeshInstance3D.new()
	mi.name = "Bullet"
	mi.mesh = _bullet_mesh(is_enhanced, core_color, glow_color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(mi)
	if FxBatch.lights_off(self):
		return

	# Nguồn sáng rọi mặt đất/tường khi viên đạn bay qua
	var bullet_light := OmniLight3D.new()
	bullet_light.name = "BulletLight"
	bullet_light.light_color = Color(1.0, 0.55, 0.22) if is_enhanced else Color(0.28, 0.88, 1.0)
	bullet_light.light_energy = 1.8 if is_enhanced else 1.25
	bullet_light.omni_range = 3.8 if is_enhanced else 2.8
	bullet_light.shadow_enabled = false
	_visual_root.add_child(bullet_light)


## Lõi (đầu tròn + mũi nhọn) và vệt (đuôi dài + vỏ quầng) gộp thành 2 bề mặt, dựng 1 lần – bắn 7–8 viên / giây mà mỗi viên
## tự tạo 4 mesh + 2 vật liệu thì tốn cả lúc tạo lẫn lúc vẽ.
static func _bullet_mesh(enhanced: bool, core_color: Color, glow_color: Color) -> ArrayMesh:
	var slot := 1 if enhanced else 0
	if _shared_mesh[slot] != null:
		return _shared_mesh[slot]
	var core_mat := StandardMaterial3D.new()
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(core_color.r, core_color.g, core_color.b, 0.96)
	core_mat.emission_enabled = true
	core_mat.emission = core_color
	core_mat.emission_energy_multiplier = 4.2 if enhanced else 3.0

	var trail_mat := StandardMaterial3D.new()
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.68 if enhanced else 0.50)
	trail_mat.emission_enabled = true
	trail_mat.emission = glow_color
	trail_mat.emission_energy_multiplier = 3.2 if enhanced else 2.2

	var r_scale := 1.38 if enhanced else 1.08

	var head := SphereMesh.new()
	head.radius = 0.14 * r_scale
	head.height = 0.28 * r_scale
	head.radial_segments = 12
	head.rings = 6
	var lie := Basis(Vector3.RIGHT, PI * 0.5)   # trụ dựng đứng → nằm dọc theo hướng bay (+Z)
	var core := SurfaceTool.new()
	core.append_from(head, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.08 * r_scale)))
	core.append_from(_cone(0.01, 0.11, 0.34, r_scale), 0, Transform3D(lie, Vector3(0.0, 0.0, 0.22 * r_scale)))
	var trail := SurfaceTool.new()
	trail.append_from(_cone(0.015, 0.11, 1.35, r_scale), 0, Transform3D(lie, Vector3(0.0, 0.0, -0.62 * r_scale)))
	trail.append_from(_cone(0.04, 0.18, 0.80, r_scale), 0, Transform3D(lie, Vector3(0.0, 0.0, -0.25 * r_scale)))
	var mesh := core.commit()
	mesh = trail.commit(mesh)
	mesh.surface_set_material(0, core_mat)
	mesh.surface_set_material(1, trail_mat)
	_shared_mesh[slot] = mesh
	return mesh


static func _cone(top: float, bottom: float, height: float, k: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top * k
	m.bottom_radius = bottom * k
	m.height = height * k
	m.radial_segments = 10
	m.rings = 1
	return m


func _orient_visuals() -> void:
	if _visual_root == null:
		return
	var flat_dir := Vector3(direction.x, 0.0, direction.z)
	if flat_dir.length_squared() > 0.0001:
		_visual_root.rotation.y = atan2(flat_dir.x, flat_dir.z)
	if aim_3d:
		_visual_root.rotation.x = -asin(clampf(direction.normalized().y, -1.0, 1.0))


func _Despawn() -> void:
	if _is_despawned:
		return
	_is_despawned = true
	queue_free()


func _physics_process(delta: float) -> void:
	if _is_despawned or is_queued_for_deletion() or not is_inside_tree():
		return

	if is_parabolic:
		_parabola_elapsed += delta
		var u := clampf(_parabola_elapsed / maxf(parabola_flight_time, 0.05), 0.0, 1.0)
		var prev_pos := global_position
		var next_pos := parabola_start.lerp(parabola_target, u)
		next_pos.y += 4.0 * parabola_arc_lift * u * (1.0 - u)
		global_position = next_pos
		if _visual_root != null:
			_visual_root.rotate_x(delta * 10.0)
		if _sweep_hits(prev_pos, next_pos):
			_Despawn()
			return
		if u >= 1.0:
			_explode_cannonball(parabola_target)
			_Despawn()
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
	_gather_step(from_pos.lerp(to_pos, 0.5), seg_len * 0.5)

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


## Dò một lần cho cả quãng bay của bước này (tâm `mid`, nửa dài `half`): quái có thể trúng, có vật cản / công tắc nào gần
## không, có quái phục kích nào đang ẩn không. Các điểm dò dọc đường chỉ xét kỹ khi có thứ để xét – trước đây mỗi điểm
## tự quét lại từ đầu (4 điểm / bước × mọi viên đạn) làm bước vật lý trên điện thoại lên 50–70 ms.
func _gather_step(mid: Vector3, half: float) -> void:
	_near_enemies.clear()
	_near_ambush = false
	var has_caster := caster != null and is_instance_valid(caster)
	if has_caster and caster.has_method("find_enemies_in_sphere"):
		var center := mid if aim_3d else Vector3(mid.x, caster.global_position.y + 0.75, mid.z)
		_near_enemies.assign(caster.call("find_enemies_in_sphere", center, _search_radius() + half))
	for n: Node in get_tree().get_nodes_in_group("ambush"):
		if n.has_method("is_ambush_hidden") and bool(n.call("is_ambush_hidden")):
			_near_ambush = true
			break
	if _query == null:
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = SphereShape3D.new()
		_query.collision_mask = 25
		_query.collide_with_areas = true
		_query.collide_with_bodies = true
	var ex: Array[RID] = ForestTerrain.query_exclude().duplicate()
	if caster is CollisionObject3D and has_caster:
		ex.append((caster as CollisionObject3D).get_rid())
	_query.exclude = ex
	(_query.shape as SphereShape3D).radius = hit_radius + half
	_query.transform = Transform3D(Basis.IDENTITY, mid)
	_near_solid = not get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()
	(_query.shape as SphereShape3D).radius = hit_radius


func _search_radius() -> float:
	return hit_radius + 0.35 + HIT_COLUMN_DOWN


func _check_point_hit(sample_pos: Vector3) -> bool:
	var hit_anything := false

	# 0. Phục kích (12/2026): đạn trúng dấu hiệu quái đang ẩn (gò cát, bọt bùn…) → lôi nó ra, đạn dừng ở đó
	if _near_ambush and not is_parabolic and caster != null and is_instance_valid(caster) and caster.has_method("ambush_probe"):
		var ground_pos := sample_pos if aim_3d else Vector3(sample_pos.x, caster.global_position.y, sample_pos.z)
		if int(caster.call("ambush_probe", &"gun", ground_pos, hit_radius)) > 0:
			_spawn_hit_spark(sample_pos)
			return true

	# 1. Kiểm tra quái qua helper của Foxy3D (bỏ qua khối đẩy/đụn cát/gương phản xạ thuộc no_gun_auto_aim)
	if not _near_enemies.is_empty() and caster != null and is_instance_valid(caster):
		# Quét trên mặt phẳng ngang quanh vị trí viên đạn để không trượt quái cao/thấp
		# Dò theo CỘT ĐỨNG quanh đường đạn: quái đứng thấp / cao hơn Foxy (ếch dưới nước khi Foxy trên cầu tàu, quái
		# trên gò) vẫn trúng – trước đây khoảng cách 3D tới tâm cầu làm lệch > 0,9 m độ cao là trượt hẳn.
		var search_pos := sample_pos if aim_3d else Vector3(sample_pos.x, caster.global_position.y + 0.75, sample_pos.z)
		var search_r := _search_radius()
		if _near_enemies.size() > 1:   # gần điểm dò nhất trước
			_near_enemies = _near_enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e))
			_near_enemies.sort_custom(func(a: Node3D, b: Node3D) -> bool:
				return a.global_position.distance_squared_to(search_pos) < b.global_position.distance_squared_to(search_pos))
		for enemy_variant: Variant in _near_enemies:
			if not is_instance_valid(enemy_variant):
				continue
			var enemy := enemy_variant as Node3D
			# quái to (boss – body_radius > 1.5): trúng theo thân, không chỉ quanh tâm chân (đạn chạm thân trước khi tới tâm)
			var br := float(enemy.call("body_radius")) if enemy.has_method("body_radius") else 0.0
			# Vô Tận: Trụ Hồi Máu / hoa hạt (gun_target) cũng tính theo mép thân
			var big := br > 1.5 or (br > 0.6 and enemy.is_in_group("gun_target") and caster.get("combat_modifier") != null)
			if enemy.global_position.distance_to(search_pos) > search_r + (br + 2.5 if big else 0.0) or (enemy.has_method("is_dead") and enemy.is_dead()):
				continue
			if enemy.is_in_group("no_gun_auto_aim") or enemy.has_method("try_reflect_bullet"):
				continue
			# Kiểm tra khoảng cách ngang thực tế tới tâm viên đạn
			var horiz_dist := Vector2(enemy.global_position.x - sample_pos.x, enemy.global_position.z - sample_pos.z).length()
			if horiz_dist > hit_radius + 0.55 + (br - 0.6 if big else 0.0):
				continue
			var dy := enemy.global_position.y - (sample_pos.y - 0.75 if aim_3d else caster.global_position.y)
			if dy < -(HIT_COLUMN_DOWN + (2.5 if big else 0.0)) or dy > HIT_COLUMN_UP:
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
	if _near_solid and is_inside_tree() and get_world_3d() != null:
		_query.transform = Transform3D(Basis.IDENTITY, sample_pos)
		var hits := get_world_3d().direct_space_state.intersect_shape(_query, 16)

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
	if is_parabolic:
		_explode_cannonball(impact_pos)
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

	var kb_vec := push_dir if is_enhanced else push_dir * 0.25
	# điểm yếu (ForestEnemy._weak_point_struck): chỗ đạn trúng, chỉ có hiệu lực trong khung vật lý này
	enemy.set_meta(&"gun_hit_pos", impact_pos)
	enemy.set_meta(&"gun_hit_frame", Engine.get_physics_frames())
	var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
	if caster != null and is_instance_valid(caster) and caster.has_method("begin_hit_source"):
		caster.call("begin_hit_source", _hit_source_kind(), &"Gun")
	if hurt != null:
		hurt.take_damage(kb_vec, damage)
	elif enemy.has_method("take_damage"):
		enemy.call("take_damage", damage)
	if caster != null and is_instance_valid(caster) and caster.has_method("begin_hit_source"):
		caster.call("end_hit_source")

	if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
		var hit_from := caster.global_position if (enemy.is_in_group("chest") and caster != null and is_instance_valid(caster)) else impact_pos
		enemy.call("on_tail_hit", hit_from, false)

	# Nếu đang bật trạng thái cường hóa (Skill E) → đẩy lùi mục tiêu trúng đạn!
	if is_enhanced and caster != null and is_instance_valid(caster) and caster.has_method("apply_enemy_displacement"):
		var vel := push_dir * enhanced_push_speed + Vector3(0.0, 1.35, 0.0)
		caster.call("apply_enemy_displacement", enemy, vel, 0.42, &"gun")

	_spawn_hit_spark(impact_pos)
	if passive_swing_id > 0 and passive_gain_amount > 0 and caster != null and is_instance_valid(caster) and caster.has_method("award_normal_attack_passive"):
		caster.call("award_normal_attack_passive", passive_swing_id, passive_gain_amount)
	if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
		caster.emit_signal("attack_landed", enemy)


func _hit_source_kind() -> String:
	if hit_kind != "":
		return hit_kind
	return "gun_e" if is_enhanced else "basic"


func _explode_cannonball(pos: Vector3) -> void:
	if _exploded:
		return
	_exploded = true
	if caster != null and is_instance_valid(caster) and caster.has_method("ambush_probe"):
		caster.call("ambush_probe", &"gun", pos, explosion_radius)
	var center := Vector3(pos.x, pos.y, pos.z)

	if caster != null and is_instance_valid(caster) and caster.has_method("find_enemies_in_sphere"):
		var enemies: Array = caster.call("find_enemies_in_sphere_skill" if caster.has_method("find_enemies_in_sphere_skill") else "find_enemies_in_sphere", center, explosion_radius)
		for enemy_variant in enemies:
			var enemy := enemy_variant as Node3D
			if enemy == null or not is_instance_valid(enemy):
				continue
			if enemy.is_in_group("no_gun_auto_aim") or enemy.has_method("try_reflect_bullet"):
				continue
			var push_dir := enemy.global_position - center
			push_dir.y = 0.0
			if push_dir.length_squared() < 0.001:
				push_dir = Vector3(direction.x, 0.0, direction.z)
			push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK

			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if caster != null and is_instance_valid(caster) and caster.has_method("begin_hit_source"):
				caster.call("begin_hit_source", _hit_source_kind(), &"Gun")
			if hurt != null:
				hurt.take_damage(push_dir * 0.45, damage)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", damage)
			if caster != null and is_instance_valid(caster) and caster.has_method("begin_hit_source"):
				caster.call("end_hit_source")

			if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
				enemy.call("on_tail_hit", center, true)

			if caster.has_method("apply_enemy_displacement"):
				caster.call("apply_enemy_displacement", enemy, push_dir * cannonball_push_speed, 0.22, &"gun")
			if passive_swing_id > 0 and passive_gain_amount > 0 and caster.has_method("award_normal_attack_passive"):
				caster.call("award_normal_attack_passive", passive_swing_id, passive_gain_amount)
			if caster.has_signal("attack_landed"):
				caster.emit_signal("attack_landed", enemy)

	_spawn_cannonball_explosion_vfx(center)


func _spawn_cannonball_explosion_vfx(pos: Vector3) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var host := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if host == null:
		return

	var vfx_root := Node3D.new()
	vfx_root.name = "CannonballExplosionVFX"
	host.add_child(vfx_root)
	vfx_root.global_position = pos

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.65
	sm.height = 1.3
	orb.mesh = sm
	var omat := StandardMaterial3D.new()
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(1.0, 0.56, 0.16, 0.90)
	omat.emission_enabled = true
	omat.emission = Color(1.0, 0.44, 0.10)
	omat.emission_energy_multiplier = 3.8
	orb.material_override = omat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx_root.add_child(orb)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.65
	tm.outer_radius = 0.90
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.72, 0.24, 0.85)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.55, 0.14)
	rmat.emission_energy_multiplier = 3.0
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(1.0, 0.25, 1.0)
	vfx_root.add_child(ring)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.18)
	light.light_energy = 4.2
	light.omni_range = 5.5
	light.shadow_enabled = false
	vfx_root.add_child(light)

	var tw := vfx_root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(orb, "scale", Vector3.ONE * (explosion_radius * 1.15), 0.24).set_ease(Tween.EASE_OUT)
	tw.tween_property(omat, "albedo_color:a", 0.0, 0.24)
	tw.tween_property(ring, "scale", Vector3(explosion_radius * 1.1, 0.25, explosion_radius * 1.1), 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 0.28)
	tw.tween_property(light, "light_energy", 0.0, 0.26)
	tw.chain().tween_callback(vfx_root.queue_free)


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
	var col := Color(1.0, 0.45, 0.18, 0.85) if is_enhanced else Color(0.4, 0.92, 1.0, 0.78)
	var r := 0.34 if is_enhanced else 0.22
	var grow := 2.35 if is_enhanced else 1.85
	var fx := FxBatch.of(self)
	var ball := Transform3D(Basis.from_scale(Vector3.ONE * r), pos)
	fx.flash(FxBatch.SPHERE_ADD, ball, ball.scaled_local(Vector3.ONE * grow), col, 0.16)
	var ring := Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * r * 2.3), pos)
	fx.flash(FxBatch.RING_ADD, ring, ring.scaled_local(Vector3.ONE * grow), Color(0.55, 0.96, 1.0, 0.78), 0.16)

	if FxBatch.lights_off(self):
		return
	var impact_light := OmniLight3D.new()
	impact_light.name = "GunBulletImpact"
	impact_light.light_color = Color(col.r, col.g, col.b)
	impact_light.light_energy = 2.6 if is_enhanced else 1.8
	impact_light.omni_range = 3.5
	impact_light.shadow_enabled = false
	host.add_child(impact_light)
	impact_light.global_position = pos
	var tw := impact_light.create_tween()
	tw.tween_property(impact_light, "light_energy", 0.0, 0.16)
	tw.tween_callback(impact_light.queue_free)
