class_name LowPolyMob
extends CharacterBody3D

## Quái 3D Low-Poly dùng cho đấu trường thử nghiệm Foxy3D (3 chủng loại):
## - SLIME_CRAWLER (Bọ Nhầy Nhiễm): nhỏ, đi theo bầy, máu thấp (3 HP), bò nhấp nhô.
## - CRYSTAL_HOPPER (Thỏ Tinh Thể): nhanh, bật nhảy áp sát, máu vừa (6 HP).
## - THORN_BRUTE (Hộ Vệ Gai Khổng Lồ): to xác, chậm, máu trâu (18 HP — chịu nổi 1 lần Ultimate 15 sát thương để test cơ chế còn sống đi tiếp sau Ultimate).

signal died(mob: LowPolyMob)

enum MobType {
	SLIME_CRAWLER = 0,
	CRYSTAL_HOPPER = 1,
	THORN_BRUTE = 2,
}

@export var mob_type: MobType = MobType.SLIME_CRAWLER
@export var max_hp: float = 40.0
@export var speed: float = 3.2
@export var gravity: float = 24.0
@export var detect_radius: float = 35.0
@export var stop_distance: float = 1.15
@export var deal_player_damage: bool = false

var hp: float = 40.0
var _dead: bool = false
var _pending_ultimate_death: bool = false
var _anim_time: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _hurt_stun: float = 0.0
var stun_timer: float = 0.0
var knockdown_timer: float = 0.0
var slow_timer: float = 0.0
var slow_multiplier: float = 0.45
var _last_hit_msec: int = -1000
var _attack_cd: float = 0.0

var _visual_root: Node3D
var _body_pivot: Node3D
var _stun_stars_pivot: Node3D = null
var _slow_ring: MeshInstance3D = null
var _hurt_area: HurtArea3D
var _hp_bar_fill: MeshInstance3D
var _hp_bar_mat: StandardMaterial3D
var _mesh_materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _ears_or_arms: Array[Node3D] = []
var _flash_tween: Tween


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("tail_hittable")
	collision_layer = 4
	collision_mask = 1

	_apply_archetype_stats()
	_build_collision_and_hurtbox()
	_build_low_poly_visual()
	_build_health_bar()
	_update_health_bar()

	# Pha dao động ngẫu nhiên để bầy quái không nhún nhảy trùng hệt nhau
	_anim_time = randf() * TAU


func _apply_archetype_stats() -> void:
	match mob_type:
		MobType.SLIME_CRAWLER:
			max_hp = 30.0
			speed = 3.3
			stop_distance = 1.05
		MobType.CRYSTAL_HOPPER:
			max_hp = 60.0
			speed = 4.6
			stop_distance = 1.15
		MobType.THORN_BRUTE:
			max_hp = 180.0
			speed = 2.2
			stop_distance = 1.45
	hp = max_hp


func _build_collision_and_hurtbox() -> void:
	var radius := 0.42
	var height := 1.1
	match mob_type:
		MobType.SLIME_CRAWLER:
			radius = 0.38
			height = 0.85
		MobType.CRYSTAL_HOPPER:
			radius = 0.42
			height = 1.25
		MobType.THORN_BRUTE:
			radius = 0.65
			height = 1.85

	var body_shape := CollisionShape3D.new()
	body_shape.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	body_shape.shape = cap
	body_shape.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(body_shape)

	_hurt_area = HurtArea3D.new()
	_hurt_area.name = "HurtArea3D"
	_hurt_area.collision_layer = 16
	_hurt_area.collision_mask = 0
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.name = "CollisionShape3D"
	var hurt_sphere := SphereShape3D.new()
	hurt_sphere.radius = radius * 1.35
	hurt_shape.shape = hurt_sphere
	hurt_shape.position = Vector3(0.0, height * 0.5, 0.0)
	_hurt_area.add_child(hurt_shape)
	_hurt_area.hurt.connect(_on_hurt_area_damaged)
	add_child(_hurt_area)


func _build_low_poly_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	_visual_root.add_child(_body_pivot)

	match mob_type:
		MobType.SLIME_CRAWLER:
			_build_slime_crawler_mesh()
		MobType.CRYSTAL_HOPPER:
			_build_crystal_hopper_mesh()
		MobType.THORN_BRUTE:
			_build_thorn_brute_mesh()


func _make_part(
	parent: Node3D,
	part_name: String,
	mesh: Mesh,
	color: Color,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	sc: Vector3 = Vector3.ONE,
	glow: bool = false
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = sc

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.65
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	_mesh_materials.append(mat)
	_base_colors.append(color)

	parent.add_child(mi)
	return mi


func _build_slime_crawler_mesh() -> void:
	# Thân cầu đa giác low-poly
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 0.68
	body_mesh.radial_segments = 7
	body_mesh.rings = 3
	_make_part(_body_pivot, "Body", body_mesh, Color(0.24, 0.68, 0.56), Vector3(0.0, 0.34, 0.0))

	# Gai tinh thể trên lưng
	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.0
	spike_mesh.bottom_radius = 0.11
	spike_mesh.height = 0.32
	spike_mesh.radial_segments = 5
	_make_part(_body_pivot, "BackCrystal", spike_mesh, Color(0.45, 0.95, 0.82), Vector3(0.0, 0.72, -0.05), Vector3(-12.0, 0.0, 0.0), Vector3.ONE, true)

	# 2 sừng nhỏ hai bên
	var horn_mesh := CylinderMesh.new()
	horn_mesh.top_radius = 0.0
	horn_mesh.bottom_radius = 0.06
	horn_mesh.height = 0.22
	horn_mesh.radial_segments = 4
	_make_part(_body_pivot, "HornL", horn_mesh, Color(0.35, 0.88, 0.75), Vector3(-0.2, 0.62, 0.06), Vector3(10.0, 0.0, 24.0), Vector3.ONE, true)
	_make_part(_body_pivot, "HornR", horn_mesh, Color(0.35, 0.88, 0.75), Vector3(0.2, 0.62, 0.06), Vector3(10.0, 0.0, -24.0), Vector3.ONE, true)

	# 2 mắt phát sáng
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.1, 0.1, 0.06)
	_make_part(_body_pivot, "EyeL", eye_mesh, Color(1.0, 0.32, 0.55), Vector3(-0.14, 0.38, 0.36), Vector3.ZERO, Vector3.ONE, true)
	_make_part(_body_pivot, "EyeR", eye_mesh, Color(1.0, 0.32, 0.55), Vector3(0.14, 0.38, 0.36), Vector3.ZERO, Vector3.ONE, true)


func _build_crystal_hopper_mesh() -> void:
	# Thân Thỏ Nhiễm Low-Poly (lấy cảm hứng từ Rabbit trong forest_region)
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 0.86
	body_mesh.radial_segments = 8
	body_mesh.rings = 4
	_make_part(_body_pivot, "Body", body_mesh, Color(0.38, 0.22, 0.52), Vector3(0.0, 0.46, 0.0))

	# Đầu
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.46, 0.4, 0.48)
	_make_part(_body_pivot, "Head", head_mesh, Color(0.44, 0.26, 0.58), Vector3(0.0, 0.88, 0.14))

	# 2 tai dài (xoay vẫy khi nhảy)
	var ear_mesh := BoxMesh.new()
	ear_mesh.size = Vector3(0.12, 0.52, 0.1)
	var ear_l := Node3D.new()
	ear_l.name = "EarLPivot"
	ear_l.position = Vector3(-0.15, 1.06, 0.1)
	_body_pivot.add_child(ear_l)
	_make_part(ear_l, "EarL", ear_mesh, Color(0.52, 0.3, 0.68), Vector3(0.0, 0.24, 0.0), Vector3(-8.0, 0.0, 10.0))
	_ears_or_arms.append(ear_l)

	var ear_r := Node3D.new()
	ear_r.name = "EarRPivot"
	ear_r.position = Vector3(0.15, 1.06, 0.1)
	_body_pivot.add_child(ear_r)
	_make_part(ear_r, "EarR", ear_mesh, Color(0.52, 0.3, 0.68), Vector3(0.0, 0.24, 0.0), Vector3(-8.0, 0.0, -10.0))
	_ears_or_arms.append(ear_r)

	# Tinh thể nhiễm mọc trên lưng
	var crystal_mesh := CylinderMesh.new()
	crystal_mesh.top_radius = 0.0
	crystal_mesh.bottom_radius = 0.15
	crystal_mesh.height = 0.48
	crystal_mesh.radial_segments = 5
	_make_part(_body_pivot, "CrystalMain", crystal_mesh, Color(0.95, 0.28, 0.82), Vector3(0.0, 0.92, -0.22), Vector3(-28.0, 0.0, 0.0), Vector3.ONE, true)

	# Mắt
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.1, 0.08, 0.06)
	_make_part(_body_pivot, "EyeL", eye_mesh, Color(1.0, 0.85, 0.25), Vector3(-0.13, 0.9, 0.38), Vector3.ZERO, Vector3.ONE, true)
	_make_part(_body_pivot, "EyeR", eye_mesh, Color(1.0, 0.85, 0.25), Vector3(0.13, 0.9, 0.38), Vector3.ZERO, Vector3.ONE, true)


func _build_thorn_brute_mesh() -> void:
	# Thân Golem Gai Khổng Lồ Low-Poly
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.62
	torso_mesh.bottom_radius = 0.48
	torso_mesh.height = 1.15
	torso_mesh.radial_segments = 6
	_make_part(_body_pivot, "Torso", torso_mesh, Color(0.32, 0.24, 0.28), Vector3(0.0, 0.72, 0.0))

	# Đầu đá vuông vức
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.56, 0.46, 0.52)
	_make_part(_body_pivot, "Head", head_mesh, Color(0.38, 0.28, 0.32), Vector3(0.0, 1.45, 0.08))

	# 2 mắt cam rực
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.14, 0.08, 0.06)
	_make_part(_body_pivot, "EyeL", eye_mesh, Color(1.0, 0.42, 0.12), Vector3(-0.14, 1.48, 0.35), Vector3.ZERO, Vector3.ONE, true)
	_make_part(_body_pivot, "EyeR", eye_mesh, Color(1.0, 0.42, 0.12), Vector3(0.14, 1.48, 0.35), Vector3.ZERO, Vector3.ONE, true)

	# 2 tay đá khổng lồ vung vẩy
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.32, 0.88, 0.32)
	var arm_l := Node3D.new()
	arm_l.name = "ArmLPivot"
	arm_l.position = Vector3(-0.72, 1.12, 0.0)
	_body_pivot.add_child(arm_l)
	_make_part(arm_l, "ArmL", arm_mesh, Color(0.28, 0.2, 0.24), Vector3(0.0, -0.35, 0.0))
	_ears_or_arms.append(arm_l)

	var arm_r := Node3D.new()
	arm_r.name = "ArmRPivot"
	arm_r.position = Vector3(0.72, 1.12, 0.0)
	_body_pivot.add_child(arm_r)
	_make_part(arm_r, "ArmR", arm_mesh, Color(0.28, 0.2, 0.24), Vector3(0.0, -0.35, 0.0))
	_ears_or_arms.append(arm_r)

	# Cụm 3 gai tinh thể đỏ cam trên vai/lưng
	var thorn_mesh := CylinderMesh.new()
	thorn_mesh.top_radius = 0.0
	thorn_mesh.bottom_radius = 0.16
	thorn_mesh.height = 0.58
	thorn_mesh.radial_segments = 5
	_make_part(_body_pivot, "ThornCenter", thorn_mesh, Color(1.0, 0.35, 0.18), Vector3(0.0, 1.55, -0.32), Vector3(-25.0, 0.0, 0.0), Vector3.ONE, true)
	_make_part(_body_pivot, "ThornL", thorn_mesh, Color(0.95, 0.25, 0.22), Vector3(-0.48, 1.42, -0.15), Vector3(-15.0, 0.0, 28.0), Vector3(0.85, 0.85, 0.85), true)
	_make_part(_body_pivot, "ThornR", thorn_mesh, Color(0.95, 0.25, 0.22), Vector3(0.48, 1.42, -0.15), Vector3(-15.0, 0.0, -28.0), Vector3(0.85, 0.85, 0.85), true)


func _build_health_bar() -> void:
	var bar_y := 1.25
	var bar_w := 0.9
	match mob_type:
		MobType.SLIME_CRAWLER:
			bar_y = 1.15
			bar_w = 0.8
		MobType.CRYSTAL_HOPPER:
			bar_y = 1.65
			bar_w = 0.95
		MobType.THORN_BRUTE:
			bar_y = 2.15
			bar_w = 1.35

	var bar_root := Node3D.new()
	bar_root.name = "HealthBarRoot"
	bar_root.position = Vector3(0.0, bar_y, 0.0)
	add_child(bar_root)

	var bg_mi := MeshInstance3D.new()
	var bg_quad := BoxMesh.new()
	bg_quad.size = Vector3(bar_w + 0.06, 0.11, 0.04)
	bg_mi.mesh = bg_quad
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color(0.08, 0.08, 0.1, 0.9)
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mi.material_override = bg_mat
	bar_root.add_child(bg_mi)

	_hp_bar_fill = MeshInstance3D.new()
	var fill_quad := BoxMesh.new()
	fill_quad.size = Vector3(bar_w, 0.075, 0.05)
	_hp_bar_fill.mesh = fill_quad
	_hp_bar_mat = StandardMaterial3D.new()
	_hp_bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_bar_mat.albedo_color = Color(0.25, 0.92, 0.38)
	_hp_bar_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_mat.billboard_keep_scale = true
	_hp_bar_fill.material_override = _hp_bar_mat
	bar_root.add_child(_hp_bar_fill)


func _update_health_bar() -> void:
	if _hp_bar_fill == null or _hp_bar_mat == null:
		return
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp_bar_fill.visible = ratio > 0.0
	_hp_bar_fill.scale.x = maxf(ratio, 0.001)
	if ratio > 0.55:
		_hp_bar_mat.albedo_color = Color(0.25, 0.92, 0.38)
	elif ratio > 0.25:
		_hp_bar_mat.albedo_color = Color(0.98, 0.78, 0.18)
	else:
		_hp_bar_mat.albedo_color = Color(0.98, 0.22, 0.22)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _pending_ultimate_death or hp <= 0.0:
		_die()
		return

	_anim_time += delta
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_hurt_stun = maxf(_hurt_stun - delta, 0.0)
	stun_timer = maxf(stun_timer - delta, 0.0)
	knockdown_timer = maxf(knockdown_timer - delta, 0.0)
	if stun_timer > 0.0:
		_hurt_stun = maxf(_hurt_stun, stun_timer)
	if _stun_stars_pivot != null:
		_stun_stars_pivot.visible = stun_timer > 0.0
		if stun_timer > 0.0:
			_stun_stars_pivot.rotation.y += 6.5 * delta

	# Làm chậm 1s sau khi bị dính đòn (chỉ trừ dần thời gian làm chậm sau khi hết bị đẩy lùi / choáng)
	if _hurt_stun <= 0.0 and stun_timer <= 0.0 and knockdown_timer <= 0.0:
		slow_timer = maxf(slow_timer - delta, 0.0)
	if _slow_ring != null:
		_slow_ring.visible = slow_timer > 0.0
		if slow_timer > 0.0:
			_slow_ring.rotation.y -= 3.2 * delta

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var player := _find_player()
	var move_dir := Vector3.ZERO
	var dist_to_player := INF

	if player != null and stun_timer <= 0.0 and knockdown_timer <= 0.0:
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		dist_to_player = to_player.length()
		if dist_to_player <= detect_radius and dist_to_player > 0.05:
			var target_yaw := atan2(to_player.x, to_player.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(1.0, 10.0 * delta))
			if dist_to_player > stop_distance:
				move_dir = to_player / dist_to_player

	if _hurt_stun > 0.0 or stun_timer > 0.0 or knockdown_timer > 0.0:
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 18.0 * delta)
		velocity.x = _knockback_vel.x
		velocity.z = _knockback_vel.z
	else:
		var eff_speed := speed * (slow_multiplier if slow_timer > 0.0 else 1.0)
		var desired_vel := move_dir * eff_speed
		# Tách nhẹ khỏi các quái khác để không chồng khít lên nhau khi đông tới 20 con
		var sep := _compute_separation()
		velocity.x = desired_vel.x + sep.x
		velocity.z = desired_vel.z + sep.z

	move_and_slide()
	_animate_procedural(delta, move_dir.length() > 0.1)

	if player != null and dist_to_player <= stop_distance + 0.25 and _attack_cd <= 0.0 and _hurt_stun <= 0.0 and stun_timer <= 0.0:
		_perform_melee_bump(player)


func _compute_separation() -> Vector3:
	var push := Vector3.ZERO
	var min_sep := 0.95 if mob_type != MobType.THORN_BRUTE else 1.35
	for other: Node in get_tree().get_nodes_in_group("enemy"):
		if other == self or not (other is Node3D):
			continue
		var other_3d := other as Node3D
		var diff := global_position - other_3d.global_position
		diff.y = 0.0
		var d := diff.length()
		if d > 0.001 and d < min_sep:
			push += (diff / d) * ((min_sep - d) * 3.5)
	return push


func _animate_procedural(delta: float, is_moving: bool) -> void:
	if _body_pivot == null:
		return
	if knockdown_timer > 0.0:
		# Đang bị đánh ngã nằm rạp xuống mặt đất
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, deg_to_rad(-82.0), minf(1.0, 18.0 * delta))
		_body_pivot.position.y = 0.12
		return
	else:
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.0, minf(1.0, 12.0 * delta))

	var rate := 8.0 if is_moving else 3.0
	var s := sin(_anim_time * rate)
	match mob_type:
		MobType.SLIME_CRAWLER:
			var stretch := 1.0 + s * (0.14 if is_moving else 0.05)
			var squash := 1.0 / sqrt(maxf(stretch, 0.5))
			_body_pivot.scale = Vector3(squash, stretch, squash)
			_body_pivot.position.y = maxf(0.0, s * 0.08) if is_moving else 0.0
		MobType.CRYSTAL_HOPPER:
			var hop := absf(sin(_anim_time * (7.5 if is_moving else 2.5)))
			_body_pivot.position.y = hop * (0.28 if is_moving else 0.04)
			for i in range(_ears_or_arms.size()):
				_ears_or_arms[i].rotation.x = sin(_anim_time * rate + float(i) * 0.6) * 0.25
		MobType.THORN_BRUTE:
			_body_pivot.position.y = absf(s) * (0.08 if is_moving else 0.02)
			_body_pivot.rotation.z = s * (0.06 if is_moving else 0.01)
			for i in range(_ears_or_arms.size()):
				var sign_dir := 1.0 if i == 0 else -1.0
				_ears_or_arms[i].rotation.x = s * sign_dir * (0.45 if is_moving else 0.1)


func _perform_melee_bump(player: Node3D) -> void:
	_attack_cd = 1.6
	var t := create_tween()
	t.tween_property(_body_pivot, "position:z", 0.22, 0.08)
	t.tween_property(_body_pivot, "position:z", 0.0, 0.16)
	if deal_player_damage:
		var h := player.get_node_or_null("Health")
		if h and h.has_method("damage"):
			h.damage_light(5, global_position)


func _find_player() -> Node3D:
	if get_tree() == null:
		return null
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Node3D and is_instance_valid(p):
			return p as Node3D
	return null


func _on_hurt_area_damaged(direction: Vector3, amount: float) -> void:
	_last_hit_msec = Engine.get_physics_frames()
	_apply_damage(amount, direction)


func on_tail_hit(from_pos: Vector3, _from_echo: bool) -> void:
	# Chống tính đúp sát thương trong cùng 1 đòn đánh khi cả Hitbox và on_tail_hit cùng gọi
	if Engine.get_physics_frames() - _last_hit_msec <= 3:
		return
	_last_hit_msec = Engine.get_physics_frames()
	var dir := global_position - from_pos
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		dir = dir.normalized()
	else:
		dir = Vector3.BACK
	var dmg := 10.0
	if not _from_echo and get_tree() != null:
		var p := get_tree().get_first_node_in_group("player")
		if p != null and "attack_damage" in p:
			dmg = float(p.attack_damage)
	_apply_damage(dmg, dir)


func take_damage(amount: float) -> void:
	_apply_damage(amount, Vector3.BACK)


func _apply_damage(amount: float, knock_dir: Vector3) -> void:
	if _dead:
		return

	var pinned_in_ultimate := not is_physics_processing()
	hp = maxf(0.0, hp - maxf(amount, 1.0))
	_update_health_bar()
	_play_hurt_feedback(pinned_in_ultimate)

	if not pinned_in_ultimate:
		var kb_strength := 5.5 if mob_type != MobType.THORN_BRUTE else 2.2
		if knock_dir.length_squared() > 0.001 and _knockback_vel.length() < kb_strength:
			_knockback_vel = knock_dir.normalized() * kb_strength
		_hurt_stun = maxf(_hurt_stun, 0.22)
		if hp <= 0.0:
			_die()
	else:
		# Đang bị khóa cứng trong vùng cầu Ultimate:
		# Đứng im chịu hiệu ứng hurt liên tục; nếu trúng đòn bùng nổ cuối (amount >= 2) hoặc kết thúc Ultimate thì nổ tan
		if hp <= 0.0:
			_pending_ultimate_death = true
			if amount >= 2.0:
				_die()


func on_ultimate_released() -> void:
	if _dead:
		return
	if _pending_ultimate_death or hp <= 0.0:
		_die()


func _play_hurt_feedback(pinned_in_ultimate: bool) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	for mat in _mesh_materials:
		if mat != null:
			mat.albedo_color = Color(1.0, 0.92, 0.92)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.35, 0.25)
			mat.emission_energy_multiplier = 2.4

	_flash_tween = create_tween()
	if _body_pivot != null:
		var jitter := Vector3(randf_range(-0.12, 0.12), randf_range(0.02, 0.14), randf_range(-0.12, 0.12))
		_body_pivot.position = jitter if pinned_in_ultimate else Vector3(0.0, 0.08, 0.0)
		_body_pivot.scale = Vector3(1.22, 0.82, 1.22)
		_flash_tween.tween_property(_body_pivot, "scale", Vector3.ONE, 0.14)
		_flash_tween.parallel().tween_property(_body_pivot, "position", Vector3.ZERO, 0.14)

	_flash_tween.tween_callback(_restore_base_colors)


func _restore_base_colors() -> void:
	for i in range(_mesh_materials.size()):
		var mat := _mesh_materials[i]
		if mat != null and i < _base_colors.size():
			mat.albedo_color = _base_colors[i]
			mat.emission_energy_multiplier = 1.2 if mat.emission_enabled else 0.0


func is_dead() -> bool:
	return _dead


func is_stunned() -> bool:
	return stun_timer > 0.0


func is_knocked_down() -> bool:
	return knockdown_timer > 0.0


func is_slowed() -> bool:
	return slow_timer > 0.0


## Áp dụng hiệu ứng Làm Chậm (Slow) trong `duration` giây sau khi bị dính đòn Búa
func apply_slow(duration: float = 1.0, multiplier: float = 0.45) -> void:
	if _dead or duration <= 0.0:
		return
	slow_timer = maxf(slow_timer, duration)
	slow_multiplier = clampf(multiplier, 0.1, 0.95)
	if _slow_ring == null and _visual_root != null:
		_slow_ring = MeshInstance3D.new()
		_slow_ring.name = "SlowRing"
		var cyl := CylinderMesh.new()
		var r := 0.58 if mob_type != MobType.THORN_BRUTE else 0.85
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 0.06
		cyl.radial_segments = 16
		_slow_ring.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.25, 0.78, 1.0, 0.48)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.72, 1.0)
		mat.emission_energy_multiplier = 2.0
		_slow_ring.material_override = mat
		_slow_ring.position = Vector3(0.0, 0.04, 0.0)
		_visual_root.add_child(_slow_ring)
	if _slow_ring != null:
		_slow_ring.visible = true


## Áp dụng hiệu ứng Choáng (Stun) và Ngã (Knockdown) lên quái
func apply_stun(duration: float, knockdown: bool = false) -> void:
	if _dead or duration <= 0.0:
		return
	stun_timer = maxf(stun_timer, duration)
	_hurt_stun = maxf(_hurt_stun, duration)
	if knockdown:
		knockdown_timer = maxf(knockdown_timer, duration)
		if _body_pivot != null:
			_body_pivot.rotation.x = deg_to_rad(-82.0)

	if _stun_stars_pivot == null and _visual_root != null:
		_stun_stars_pivot = Node3D.new()
		_stun_stars_pivot.name = "StunStarsPivot"
		var star_h := 1.45
		if mob_type == MobType.THORN_BRUTE:
			star_h = 2.45
		elif mob_type == MobType.CRYSTAL_HOPPER:
			star_h = 1.65
		_stun_stars_pivot.position = Vector3(0.0, star_h, 0.0)
		_visual_root.add_child(_stun_stars_pivot)

		var star_mat := StandardMaterial3D.new()
		star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		star_mat.albedo_color = Color(1.0, 0.88, 0.18)
		star_mat.emission_enabled = true
		star_mat.emission = Color(1.0, 0.82, 0.12)
		star_mat.emission_energy_multiplier = 2.2
		var star_mesh := BoxMesh.new()
		star_mesh.size = Vector3(0.14, 0.14, 0.14)
		for i in range(4):
			var ang := TAU * float(i) / 4.0
			var st := MeshInstance3D.new()
			st.mesh = star_mesh
			st.material_override = star_mat
			st.position = Vector3(cos(ang) * 0.45, 0.0, sin(ang) * 0.45)
			st.rotation = Vector3(0.7, ang, 0.7)
			_stun_stars_pivot.add_child(st)
	if _stun_stars_pivot != null:
		_stun_stars_pivot.visible = true


func _die() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("enemy")
	remove_from_group("tail_hittable")
	collision_layer = 0
	collision_mask = 0
	if _hurt_area != null:
		_hurt_area.set_deferred("monitorable", false)
		_hurt_area.set_deferred("monitoring", false)
	if _hp_bar_fill != null and _hp_bar_fill.get_parent() != null:
		(_hp_bar_fill.get_parent() as Node3D).visible = false

	died.emit(self)

	var t := create_tween()
	t.tween_property(_visual_root, "scale", Vector3(1.45, 0.35, 1.45), 0.08)
	t.tween_property(_visual_root, "scale", Vector3(0.02, 0.02, 0.02), 0.16)
	t.tween_callback(queue_free)
