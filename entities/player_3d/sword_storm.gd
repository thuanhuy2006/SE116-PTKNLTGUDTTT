class_name SwordStorm
extends Node3D

## Bão Kiếm (Sword Storm) dùng cho Skill E của Foxy khi cầm Kiếm:
## 1. Khi bắt đầu bấm E (`EXPAND_AND_ORBIT`):
##    - Hàng loạt kiếm xuất hiện sát quanh người chơi rồi tản ra thành vòng tròn 3 tầng (phủ kín xung quanh).
##    - Kiếm quay liên tục quanh người chơi; mỗi cây kiếm khi đâm qua quái sẽ gây 1 lần sát thương cơ bản của kiếm
##      (quay vòng tiếp theo đâm qua lại gây sát thương tiếp).
## 2. Khi nhả phím E và animation `Skill_e_sword2` chạy tới frame đưa kiếm lên (`ASCEND_AND_PLUNGE`):
##    - Toàn bộ kiếm bay vút lên cao phía trên người chơi rồi lao xuống cắm thành 1 vòng tròn quanh người chơi.
##    - Thứ tự bay lên / đâm xuống lệch nhịp không đều (kiểu 1, 3, 5, 7, 9... rồi 2, 4, 6, 8, 10...).
##    - Khi đâm xuống gây 1 lần sát thương cơ bản của kiếm.
## 3. Khi tất cả kiếm đã cắm xuống tạo thành vòng tròn (`EXPLODED` → `FINISHED`):
##    - Tất cả kiếm đồng loạt phát nổ, gây thêm 1 lần sát thương bằng x3 sát thương cơ bản của kiếm.

const SWORD_SCENE := preload("res://assets/models/weapon/sword/legendsword.tscn")
const STORM_CIRCLE_SHADER: Shader = preload("res://assets/shaders/sword_storm_circle.gdshader")
const FIREBALL_SHADER: Shader = preload("res://assets/shaders/explosion_fireball.gdshader")
const SLASH_SFX_IDS: Array[StringName] = [&"sword_slash_1", &"sword_slash_2", &"sword_slash_3"]

enum Phase {
	EXPAND_AND_ORBIT,
	ASCEND_AND_PLUNGE,
	EXPLODED,
	FINISHED,
}

var caster: Node3D = null
var base_sword_damage: float = 10.0
## Hệ số sát thương mỗi cây kiếm bay vòng của Skill E (giảm 1 nửa = 0.5x)
var orbit_sword_damage_multiplier: float = 0.5

## Cấu hình số tầng và số kiếm mỗi tầng (3 tầng × 10 kiếm = 30 kiếm phủ kín)
var layer_count: int = 3
var swords_per_layer: int = 10
var layer_radii: Array[float] = [2.25, 2.80, 3.35]
var layer_heights: Array[float] = [0.42, 0.92, 1.42]

## Tốc độ tản ra và xoay vòng khi giữ E
var expand_duration: float = 0.28
var orbit_angular_speed: float = 8.2
var sword_stab_radius: float = 0.68

## Cấu hình bay lên, đâm xuống lệch nhịp và phát nổ khi nhả E
var ascend_duration: float = 0.24
var plunge_single_duration: float = 0.16
var stagger_step_delay: float = 0.016
var impact_ring_radius: float = 2.85
var pre_explode_delay: float = 0.14
var explosion_fade_duration: float = 0.24
var explosion_damage_multiplier: float = 3.0

var phase: Phase = Phase.EXPAND_AND_ORBIT
var orbit_stab_count: int = 0
var last_orbit_stab_damage: float = 0.0
var plunge_damage_dealt: bool = false
var explosion_damage_dealt: bool = false
var last_plunge_damage: float = 0.0
var last_explosion_damage: float = 0.0
var impaled_count: int = 0
## Thứ tự kiếm cắm xuống đất (1-based: 1, 3, 5, 7, 9... rồi 2, 4, 6, 8, 10...)
var plunge_order_indices: Array[int] = []

var _elapsed: float = 0.0
var _orbit_angle: float = 0.0
var _orbit_sfx_timer: float = 0.52
var _orbit_sfx_idx: int = 1
var _plunge_elapsed: float = 0.0
var _all_impaled_time: float = -1.0
var _explode_elapsed: float = 0.0

var _swords: Array[Node3D] = []
var _sword_layer: Array[int] = []
var _sword_base_angles: Array[float] = []
## Mỗi thanh kiếm lưu tập hợp instance_id của quái đang bị mũi kiếm xuyên qua (để 1 lần đâm qua = 1 sát thương)
var _sword_touching: Array[Dictionary] = []

var _ascend_start_pos: Array[Vector3] = []
var _apex_pos: Array[Vector3] = []
var _landing_pos: Array[Vector3] = []
var _stagger_delay: Array[float] = []
var _sword_impaled: Array[bool] = []

var _plunge_hit_enemies: Dictionary = {}
var _explosion_hit_enemies: Dictionary = {}

var _shared_sword_mesh: Mesh = null
var _shared_sword_transform: Transform3D = Transform3D.IDENTITY
var _blade_glow_mat: StandardMaterial3D = null
var _wing_trail_mat: StandardMaterial3D = null
var _ground_circle_mesh: MeshInstance3D = null
var _ground_circle_mat: ShaderMaterial = null
var _storm_light: OmniLight3D = null
var _explosion_ring_mesh: MeshInstance3D = null
var _explosion_ring_mat: StandardMaterial3D = null
var _explosion_dome_mesh: MeshInstance3D = null
var _explosion_dome_mat: ShaderMaterial = null
var _explosion_torus_mesh: MeshInstance3D = null
var _explosion_torus_mat: StandardMaterial3D = null
var _explosion_light: OmniLight3D = null
var _explosion_shards: Array[Dictionary] = []


func _ready() -> void:
	_extract_sword_mesh()
	_build_ground_circle()
	_build_swords()


func _exit_tree() -> void:
	Sfx.stop_loop(&"sword_storm_loop")


func is_finished() -> bool:
	return phase == Phase.FINISHED


func get_total_sword_count() -> int:
	return _swords.size()


func _extract_sword_mesh() -> void:
	if SWORD_SCENE != null:
		var inst := SWORD_SCENE.instantiate()
		var children := inst.find_children("*", "MeshInstance3D", true, false)
		if not children.is_empty():
			var mi := children[0] as MeshInstance3D
			if mi != null and mi.mesh != null:
				_shared_sword_mesh = mi.mesh
				_shared_sword_transform = mi.transform
		inst.free()


func _build_ground_circle() -> void:
	_ground_circle_mat = ShaderMaterial.new()
	_ground_circle_mat.shader = STORM_CIRCLE_SHADER
	_ground_circle_mat.set_shader_parameter("primary_color", Color(0.10, 0.86, 0.98, 1.0))
	_ground_circle_mat.set_shader_parameter("core_color", Color(0.90, 1.0, 1.0, 1.0))
	_ground_circle_mat.set_shader_parameter("backdrop_color", Color(0.02, 0.14, 0.24, 0.74))
	_ground_circle_mat.set_shader_parameter("spin_speed", 1.25)
	_ground_circle_mat.set_shader_parameter("fade_alpha", 0.96)
	_ground_circle_mat.set_shader_parameter("intensity", 1.22)

	var plane := PlaneMesh.new()
	var d := impact_ring_radius * 2.55
	plane.size = Vector2(d, d)
	_ground_circle_mesh = MeshInstance3D.new()
	_ground_circle_mesh.name = "SwordStormGroundCircle"
	_ground_circle_mesh.mesh = plane
	_ground_circle_mesh.material_override = _ground_circle_mat
	_ground_circle_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_circle_mesh.position = Vector3(0.0, 0.035, 0.0)
	_ground_circle_mesh.scale = Vector3.ONE * 0.25
	add_child(_ground_circle_mesh)

	_storm_light = OmniLight3D.new()
	_storm_light.name = "SwordStormLight"
	_storm_light.light_color = Color(0.28, 0.92, 1.0)
	_storm_light.light_energy = 3.2
	_storm_light.omni_range = impact_ring_radius * 2.6
	_storm_light.shadow_enabled = false
	_storm_light.position = Vector3(0.0, 1.4, 0.0)
	add_child(_storm_light)


func _build_swords() -> void:
	_blade_glow_mat = StandardMaterial3D.new()
	_blade_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blade_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_blade_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blade_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blade_glow_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.68)
	_blade_glow_mat.emission_enabled = true
	_blade_glow_mat.emission = Color(1.0, 0.70, 0.18)
	_blade_glow_mat.emission_energy_multiplier = 3.0

	_wing_trail_mat = StandardMaterial3D.new()
	_wing_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wing_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_wing_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wing_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wing_trail_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.52)
	_wing_trail_mat.emission_enabled = true
	_wing_trail_mat.emission = Color(1.0, 0.76, 0.24)
	_wing_trail_mat.emission_energy_multiplier = 3.2

	var glow_cyl := CylinderMesh.new()
	glow_cyl.top_radius = 0.015
	glow_cyl.bottom_radius = 0.075
	glow_cyl.height = 1.72
	glow_cyl.radial_segments = 6

	# Vệt khí kiếm nhọn vuốt dài theo lưỡi kiếm
	var wake_mesh := PrismMesh.new()
	wake_mesh.size = Vector3(0.28, 1.45, 0.02)

	var fallback_blade := BoxMesh.new()
	fallback_blade.size = Vector3(0.12, 1.75, 0.04)

	var total := maxi(1, layer_count) * maxi(2, swords_per_layer)
	for i in range(total):
		var l_idx := i / maxi(2, swords_per_layer)
		var idx_in_l := i % maxi(2, swords_per_layer)
		var step_angle := TAU / float(maxi(2, swords_per_layer))
		# Lệch góc giữa các tầng để 3 tầng kiếm đan kín mọi khoảng trống
		var base_ang := step_angle * float(idx_in_l) + step_angle * (float(l_idx) / float(maxi(1, layer_count)))

		var pivot := Node3D.new()
		pivot.name = "StormSword_%d" % (i + 1)
		add_child(pivot)

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _shared_sword_mesh != null:
			mesh_inst.mesh = _shared_sword_mesh
			# Trong legendsword.tscn, lưỡi kiếm hướng theo trục +Y (từ 0 tới ~2.05m)
			mesh_inst.transform = Transform3D(_shared_sword_transform.basis.scaled(Vector3(0.88, 0.88, 0.88)), Vector3(0.0, -0.75, 0.0))
		else:
			mesh_inst.mesh = fallback_blade
			mesh_inst.material_override = _blade_glow_mat
		pivot.add_child(mesh_inst)

		var glow_inst := MeshInstance3D.new()
		glow_inst.mesh = glow_cyl
		glow_inst.material_override = _blade_glow_mat
		glow_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_inst.position = Vector3(0.0, 0.15, 0.0)
		pivot.add_child(glow_inst)

		var wake_inst := MeshInstance3D.new()
		wake_inst.mesh = wake_mesh
		wake_inst.material_override = _wing_trail_mat
		wake_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake_inst.position = Vector3(0.0, -0.05, 0.0)
		pivot.add_child(wake_inst)

		# Đặt vị trí ban đầu sát quanh người chơi (tản ra khi bắt đầu)
		var init_r := 0.30
		var init_y := 0.75 + float(l_idx) * 0.18
		pivot.position = Vector3(cos(base_ang) * init_r, init_y, sin(base_ang) * init_r)
		_orient_blade_along(pivot, Vector3(cos(base_ang), 0.25, sin(base_ang)).normalized())

		_swords.append(pivot)
		_sword_layer.append(l_idx)
		_sword_base_angles.append(base_ang)
		_sword_touching.append({})
		_ascend_start_pos.append(pivot.position)
		_apex_pos.append(Vector3.ZERO)
		_landing_pos.append(Vector3.ZERO)
		_stagger_delay.append(0.0)
		_sword_impaled.append(false)


## Xoay node kiếm sao cho trục +Y (mũi kiếm) hướng theo `tip_dir`
func _orient_blade_along(sword_node: Node3D, tip_dir: Vector3) -> void:
	var y_axis := tip_dir.normalized() if tip_dir.length_squared() > 0.0001 else Vector3.DOWN
	var ref := Vector3.UP if absf(y_axis.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	var x_axis := y_axis.cross(ref).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	sword_node.basis = Basis(x_axis, y_axis, z_axis)


## Kích hoạt giai đoạn 2: kiếm bay vút lên cao rồi lao xuống không đều (1, 3, 5, 7, 9... rồi 2, 4, 6, 8, 10...)
func trigger_ascend_and_plunge() -> void:
	if phase != Phase.EXPAND_AND_ORBIT:
		return
	phase = Phase.ASCEND_AND_PLUNGE
	_plunge_elapsed = 0.0
	_all_impaled_time = -1.0
	impaled_count = 0
	plunge_order_indices.clear()
	_plunge_hit_enemies.clear()
	# Tiếng "vụt" một nhịp vút lên trời kiểu phim tu tiên khi toàn bộ kiếm bay lên
	Sfx.play_3d(&"sword_ascend_whoosh", global_position, 1.0, 0.03, 1.0)

	if caster != null and is_instance_valid(caster):
		if caster.has_method("project_to_ground"):
			global_position = caster.call("project_to_ground", caster.global_position)
		else:
			global_position = caster.global_position

	var total := _swords.size()
	var odd_count := int(ceil(float(total) * 0.5))

	for i in range(total):
		_ascend_start_pos[i] = _swords[i].position
		_sword_impaled[i] = false

		# Góc cắm xuống tạo thành 1 vòng tròn đều quanh người chơi
		var ring_ang := TAU * float(i) / float(maxi(1, total))
		var apex_r := impact_ring_radius * 0.48
		var apex_h := 5.2 + float(i % 3) * 0.55
		_apex_pos[i] = Vector3(cos(ring_ang) * apex_r, apex_h, sin(ring_ang) * apex_r)
		# Mũi kiếm hướng xuống (-Y), gốc pivot nằm ở y = 0.72 để mũi kiếm cắm ngập xuống mặt đất (y = 0)
		_landing_pos[i] = Vector3(cos(ring_ang) * impact_ring_radius, 0.72, sin(ring_ang) * impact_ring_radius)

		# Thứ tự không đều: các kiếm lẻ (1, 3, 5, 7, 9...) lao xuống trước, sau đó tới các kiếm chẵn (2, 4, 6, 8, 10...)
		var order_rank: int = (i / 2) if (i % 2 == 0) else (odd_count + (i / 2))
		_stagger_delay[i] = float(order_rank) * stagger_step_delay


func _physics_process(delta: float) -> void:
	_elapsed += delta

	match phase:
		Phase.EXPAND_AND_ORBIT:
			_update_expand_and_orbit(delta)
		Phase.ASCEND_AND_PLUNGE:
			_update_ascend_and_plunge(delta)
		Phase.EXPLODED:
			_update_explosion_fade(delta)
		Phase.FINISHED:
			queue_free()


func _update_expand_and_orbit(delta: float) -> void:
	if caster != null and is_instance_valid(caster):
		if caster.has_method("project_to_ground"):
			global_position = caster.call("project_to_ground", caster.global_position)
		else:
			global_position = caster.global_position

	_orbit_angle += orbit_angular_speed * delta
	# Khi giữ E lâu: phát từng nhịp lướt kiếm rời rạc (mỗi ~0.52s 1 tiếng, không xếp chồng)
	_orbit_sfx_timer -= delta
	if _orbit_sfx_timer <= 0.0:
		_orbit_sfx_timer = 0.52
		var slash_id: StringName = SLASH_SFX_IDS[_orbit_sfx_idx % SLASH_SFX_IDS.size()]
		_orbit_sfx_idx += 1
		Sfx.play_3d(slash_id, global_position, -2.5, 0.05, 0.96)
	var expand_t := clampf(_elapsed / maxf(expand_duration, 0.01), 0.0, 1.0)
	var expand_ease := 1.0 - pow(1.0 - expand_t, 3.0)
	if _ground_circle_mesh != null:
		var gs := lerpf(0.25, 1.0 + 0.05 * sin(_elapsed * 6.0), expand_ease)
		_ground_circle_mesh.scale = Vector3(gs, 1.0, gs)
	if _storm_light != null:
		_storm_light.light_energy = 3.2 + 0.8 * sin(_elapsed * 8.0)

	for i in range(_swords.size()):
		var l_idx := _sword_layer[i]
		var target_r := layer_radii[clampi(l_idx, 0, layer_radii.size() - 1)]
		var target_h := layer_heights[clampi(l_idx, 0, layer_heights.size() - 1)]
		# Mỗi tầng xoay lệch vận tốc nhẹ để tạo hiệu ứng bão kiếm dày đặc
		var layer_speed_mult := 1.0 + float(l_idx) * 0.08
		var cur_ang := _sword_base_angles[i] + _orbit_angle * layer_speed_mult
		var cur_r := lerpf(0.32, target_r, expand_ease)
		var cur_y := lerpf(0.75, target_h, expand_ease) + sin(_elapsed * 6.5 + float(i) * 0.6) * 0.06

		var pos := Vector3(cos(cur_ang) * cur_r, cur_y, sin(cur_ang) * cur_r)
		_swords[i].position = pos

		# Lúc mới xuất hiện hướng mũi kiếm phóng từ tâm ra ngoài; khi nhập vòng tròn thì hướng mũi kiếm theo chiều quay tiếp tuyến
		var radial_dir := Vector3(cos(cur_ang), 0.15, sin(cur_ang)).normalized()
		var tangent_dir := Vector3(-sin(cur_ang), 0.0, cos(cur_ang)).normalized()
		var blade_dir := radial_dir.lerp(tangent_dir, expand_ease).normalized()
		_orient_blade_along(_swords[i], blade_dir)

	_check_orbit_sword_stabs()


## Mỗi cây kiếm đâm qua quái 1 lần thì gây 1 lần sát thương; quay vòng tiếp theo đâm qua lại gây sát thương tiếp
func _check_orbit_sword_stabs() -> void:
	var enemies := _find_nearby_enemies(4.8)
	if enemies.is_empty():
		for i in range(_sword_touching.size()):
			_sword_touching[i].clear()
		return

	var valid_ids: Dictionary = {}
	for e in enemies:
		if e != null and is_instance_valid(e):
			valid_ids[e.get_instance_id()] = e

	for i in range(_swords.size()):
		var sword_world := global_position + _swords[i].position
		var sword_tip := sword_world + _swords[i].basis.y * 0.72
		var touching: Dictionary = _sword_touching[i]

		# Xóa các quái đã chết/không còn hợp lệ
		for old_id in touching.keys():
			if not valid_ids.has(old_id):
				touching.erase(old_id)

		for eid in valid_ids:
			var enemy: Node3D = valid_ids[eid]
			var epos := enemy.global_position
			var d_center := Vector2(sword_world.x - epos.x, sword_world.z - epos.z).length()
			var d_tip := Vector2(sword_tip.x - epos.x, sword_tip.z - epos.z).length()
			var dist := minf(d_center, d_tip)

			if dist <= sword_stab_radius:
				if not touching.has(eid):
					touching[eid] = true
					var stab_dmg := base_sword_damage * orbit_sword_damage_multiplier
					last_orbit_stab_damage = stab_dmg
					_deal_damage_to_enemy(enemy, stab_dmg, Vector3.ZERO)
					orbit_stab_count += 1
			elif dist > sword_stab_radius * 1.22:
				touching.erase(eid)


func _update_ascend_and_plunge(delta: float) -> void:
	_plunge_elapsed += delta
	var total := _swords.size()

	for i in range(total):
		var delay := _stagger_delay[i]
		var t_asc_start := delay * 0.35
		var t_asc_end := t_asc_start + ascend_duration
		var t_plunge_end := t_asc_end + plunge_single_duration

		if _plunge_elapsed <= t_asc_start:
			# Đợi nhịp bay lên của thanh kiếm này
			_swords[i].position = _ascend_start_pos[i]
		elif _plunge_elapsed < t_asc_end:
			# Bay vút lên cao phía trên người chơi
			var u := clampf((_plunge_elapsed - t_asc_start) / maxf(ascend_duration, 0.01), 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			_swords[i].position = _ascend_start_pos[i].lerp(_apex_pos[i], ease_u)
			# Khi bay lên mũi kiếm hướng lên trời, gần đỉnh thì chúc mũi xuống chuẩn bị đâm
			var up_dir := Vector3.UP.lerp(Vector3.DOWN, clampf((u - 0.65) / 0.35, 0.0, 1.0)).normalized()
			_orient_blade_along(_swords[i], up_dir)
		elif _plunge_elapsed < t_plunge_end:
			# Lao vút từ đỉnh cao xuống vị trí vòng tròn dưới đất
			var v := clampf((_plunge_elapsed - t_asc_end) / maxf(plunge_single_duration, 0.01), 0.0, 1.0)
			var ease_v := v * v
			_swords[i].position = _apex_pos[i].lerp(_landing_pos[i], ease_v)
			var plunge_dir := (_landing_pos[i] - _apex_pos[i]).normalized()
			_orient_blade_along(_swords[i], plunge_dir)
		else:
			# Đã cắm thẳng xuống mặt đất tạo thành vòng tròn
			_swords[i].position = _landing_pos[i]
			var outward := Vector3(_landing_pos[i].x, 0.0, _landing_pos[i].z).normalized()
			var impale_dir := (Vector3.DOWN + outward * 0.12).normalized()
			_orient_blade_along(_swords[i], impale_dir)

			if not _sword_impaled[i]:
				_sword_impaled[i] = true
				impaled_count += 1
				plunge_order_indices.append(i + 1)
				_on_single_sword_impaled(i)

	if impaled_count >= total:
		if _all_impaled_time < 0.0:
			_all_impaled_time = _plunge_elapsed
			# Đảm bảo nếu quái đứng trong vòng tròn kiếm cắm xuống thì nhận đúng 1 lần sát thương đâm xuống
			_apply_plunge_ring_damage()
		elif _plunge_elapsed - _all_impaled_time >= pre_explode_delay:
			_trigger_ring_explosion()


func _on_single_sword_impaled(sword_idx: int) -> void:
	# Hiệu ứng tia chớp và vòng xung kích tại điểm từng thanh kiếm cắm xuống đất
	if sword_idx >= 0 and sword_idx < _landing_pos.size() and is_inside_tree():
		var land_local := Vector3(_landing_pos[sword_idx].x, 0.05, _landing_pos[sword_idx].z)
		if impaled_count == 1:
			# Một tiếng lao xuống cắm đất gọn gàng (không xếp chồng)
			Sfx.play_3d(&"sword_getsuga", global_position, -0.5, 0.04, 1.15)
		var spark := Node3D.new()
		spark.position = land_local
		add_child(spark)

		var smat := StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.0, 0.82, 0.30, 0.86)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.72, 0.18)
		smat.emission_energy_multiplier = 4.0

		var ring := TorusMesh.new()
		ring.inner_radius = 0.22
		ring.outer_radius = 0.36
		ring.rings = 14
		ring.ring_segments = 6
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = ring
		ring_mi.material_override = smat
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.add_child(ring_mi)

		var pillar := CylinderMesh.new()
		pillar.top_radius = 0.02
		pillar.bottom_radius = 0.16
		pillar.height = 1.65
		pillar.radial_segments = 8
		var pillar_mi := MeshInstance3D.new()
		pillar_mi.mesh = pillar
		pillar_mi.material_override = smat
		pillar_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pillar_mi.position = Vector3(0.0, 0.82, 0.0)
		spark.add_child(pillar_mi)

		var tw := spark.create_tween()
		tw.tween_property(spark, "scale", Vector3(2.1, 1.35, 2.1), 0.18)
		tw.parallel().tween_property(smat, "albedo_color:a", 0.0, 0.18)
		tw.tween_callback(spark.queue_free)

	# Khi kiếm đâm xuống đất: gây 1 lần sát thương cơ bản của kiếm cho quái trong vùng vòng tròn kiếm
	_apply_plunge_ring_damage()


func _apply_plunge_ring_damage() -> void:
	var enemies := _find_nearby_enemies(impact_ring_radius + 1.65)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var eid := enemy.get_instance_id()
		if _plunge_hit_enemies.has(eid):
			continue
		_plunge_hit_enemies[eid] = true
		plunge_damage_dealt = true
		last_plunge_damage = base_sword_damage
		_deal_damage_to_enemy(enemy, base_sword_damage, Vector3.ZERO)


## Khi tất cả kiếm đã cắm xuống thành 1 vòng tròn → đồng loạt phát nổ gây x3 sát thương cơ bản của kiếm
func _trigger_ring_explosion() -> void:
	if phase == Phase.EXPLODED or phase == Phase.FINISHED:
		return
	phase = Phase.EXPLODED
	_explode_elapsed = 0.0
	explosion_damage_dealt = true
	Sfx.stop_loop(&"sword_storm_loop")
	Sfx.play_3d(&"sword_storm_explode", global_position, 1.0, 0.04)
	var explode_dmg := base_sword_damage * explosion_damage_multiplier
	last_explosion_damage = explode_dmg

	# Tạo hiệu ứng vòng sóng nổ mở rộng
	_explosion_ring_mat = StandardMaterial3D.new()
	_explosion_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_explosion_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_explosion_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_explosion_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_explosion_ring_mat.albedo_color = Color(1.0, 0.48, 0.10, 0.42)
	_explosion_ring_mat.emission_enabled = true
	_explosion_ring_mat.emission = Color(1.0, 0.42, 0.08)
	_explosion_ring_mat.emission_energy_multiplier = 1.5

	var cyl := CylinderMesh.new()
	cyl.top_radius = impact_ring_radius + 0.4
	cyl.bottom_radius = impact_ring_radius + 0.6
	cyl.height = 2.4
	cyl.radial_segments = 32
	cyl.cap_top = false
	cyl.cap_bottom = false

	_explosion_ring_mesh = MeshInstance3D.new()
	_explosion_ring_mesh.name = "ExplosionShockwave"
	_explosion_ring_mesh.mesh = cyl
	_explosion_ring_mesh.material_override = _explosion_ring_mat
	_explosion_ring_mesh.position = Vector3(0.0, 1.2, 0.0)
	add_child(_explosion_ring_mesh)

	if _blade_glow_mat != null:
		_blade_glow_mat.albedo_color = Color(1.0, 0.45, 0.12, 0.95)
		_blade_glow_mat.emission = Color(1.0, 0.40, 0.10)
		_blade_glow_mat.emission_energy_multiplier = 5.0

	if _ground_circle_mat != null:
		_ground_circle_mat.set_shader_parameter("primary_color", Color(1.0, 0.42, 0.10, 1.0))
		_ground_circle_mat.set_shader_parameter("intensity", 1.35)

	# Quả cầu lửa năng lượng bùng nổ ở tâm vòng tròn kiếm
	_explosion_dome_mat = ShaderMaterial.new()
	_explosion_dome_mat.shader = FIREBALL_SHADER
	_explosion_dome_mat.set_shader_parameter("inner_color", Color(1.0, 0.96, 0.72, 1.0))
	_explosion_dome_mat.set_shader_parameter("mid_color", Color(1.0, 0.56, 0.14, 1.0))
	_explosion_dome_mat.set_shader_parameter("rim_color", Color(0.95, 0.20, 0.05, 1.0))
	_explosion_dome_mat.set_shader_parameter("progress", 0.0)
	_explosion_dome_mat.set_shader_parameter("noise_seed", 3.1)

	var dome_sph := SphereMesh.new()
	dome_sph.radius = 1.0
	dome_sph.height = 2.0
	dome_sph.radial_segments = 24
	dome_sph.rings = 14
	_explosion_dome_mesh = MeshInstance3D.new()
	_explosion_dome_mesh.name = "ExplosionFireballDome"
	_explosion_dome_mesh.mesh = dome_sph
	_explosion_dome_mesh.material_override = _explosion_dome_mat
	_explosion_dome_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_explosion_dome_mesh.position = Vector3(0.0, 0.65, 0.0)
	_explosion_dome_mesh.scale = Vector3.ONE * 0.6
	add_child(_explosion_dome_mesh)

	# Vòng sóng xung kích quét sát mặt đất
	_explosion_torus_mat = _explosion_ring_mat.duplicate() as StandardMaterial3D
	_explosion_torus_mat.albedo_color = Color(1.0, 0.68, 0.18, 0.68)
	_explosion_torus_mat.emission = Color(1.0, 0.52, 0.12)
	_explosion_torus_mat.emission_energy_multiplier = 1.8
	var torus := TorusMesh.new()
	torus.inner_radius = impact_ring_radius * 0.68
	torus.outer_radius = impact_ring_radius * 0.98
	torus.rings = 28
	torus.ring_segments = 10
	_explosion_torus_mesh = MeshInstance3D.new()
	_explosion_torus_mesh.name = "ExplosionGroundTorus"
	_explosion_torus_mesh.mesh = torus
	_explosion_torus_mesh.material_override = _explosion_torus_mat
	_explosion_torus_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_explosion_torus_mesh.position = Vector3(0.0, 0.12, 0.0)
	add_child(_explosion_torus_mesh)

	# Tia mảnh kiếm năng lượng bắn văng tỏa tròn ra ngoài
	_explosion_shards.clear()
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.18, 0.95, 0.04)
	for s_idx in range(12):
		var ang := TAU * float(s_idx) / 12.0
		var dir := Vector3(cos(ang), 0.35 + float(s_idx % 3) * 0.14, sin(ang)).normalized()
		var shard := MeshInstance3D.new()
		shard.mesh = shard_mesh
		shard.material_override = _explosion_torus_mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = Vector3(cos(ang) * impact_ring_radius * 0.45, 0.55, sin(ang) * impact_ring_radius * 0.45)
		_orient_blade_along(shard, dir)
		add_child(shard)
		_explosion_shards.append({"node": shard, "dir": dir, "start": shard.position})

	# Ánh sáng nổ vàng cam rọi xung quanh
	_explosion_light = OmniLight3D.new()
	_explosion_light.light_color = Color(1.0, 0.62, 0.18)
	_explosion_light.light_energy = 3.6
	_explosion_light.omni_range = impact_ring_radius * 3.8
	_explosion_light.shadow_enabled = false
	_explosion_light.position = Vector3(0.0, 1.5, 0.0)
	add_child(_explosion_light)

	var enemies := _find_nearby_enemies(impact_ring_radius + 2.1)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var eid := enemy.get_instance_id()
		if _explosion_hit_enemies.has(eid):
			continue
		_explosion_hit_enemies[eid] = true
		var diff := enemy.global_position - global_position
		diff.y = 0.0
		var knock_dir := diff.normalized() if diff.length_squared() > 0.001 else Vector3.BACK
		_deal_damage_to_enemy(enemy, explode_dmg, knock_dir)


func _update_explosion_fade(delta: float) -> void:
	_explode_elapsed += delta
	var t := clampf(_explode_elapsed / maxf(explosion_fade_duration, 0.01), 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - t, 3.0)
	if _explosion_ring_mesh != null:
		var s := 1.0 + ease_t * 0.60
		_explosion_ring_mesh.scale = Vector3(s, 1.0 + ease_t * 0.85, s)
	if _explosion_ring_mat != null:
		_explosion_ring_mat.albedo_color.a = 0.42 * (1.0 - t)
	if _explosion_dome_mesh != null:
		var ds := lerpf(0.55, impact_ring_radius * 1.12, ease_t)
		_explosion_dome_mesh.scale = Vector3(ds, ds * 0.78, ds)
	if _explosion_dome_mat != null:
		_explosion_dome_mat.set_shader_parameter("progress", t)
	if _explosion_torus_mesh != null:
		var ts := lerpf(0.75, 1.85, ease_t)
		_explosion_torus_mesh.scale = Vector3(ts, 1.0, ts)
	if _explosion_torus_mat != null:
		_explosion_torus_mat.albedo_color.a = 0.94 * (1.0 - t)
	if _ground_circle_mat != null:
		_ground_circle_mat.set_shader_parameter("fade_alpha", 0.92 * (1.0 - t))
	if _explosion_light != null:
		_explosion_light.light_energy = 3.6 * (1.0 - t)
	if _storm_light != null:
		_storm_light.light_energy = 3.2 * (1.0 - t)
	for sh in _explosion_shards:
		var node := sh.get("node") as MeshInstance3D
		if node != null and is_instance_valid(node):
			var d: Vector3 = sh.get("dir", Vector3.UP)
			var p0: Vector3 = sh.get("start", Vector3.ZERO)
			node.position = p0 + d * (impact_ring_radius * 1.65 * ease_t)
			node.scale = Vector3.ONE * maxf(0.05, 1.0 - t * 0.85)
	for sw in _swords:
		sw.scale = Vector3.ONE * maxf(0.01, 1.0 - t * 0.95)
	if t >= 1.0:
		phase = Phase.FINISHED
		queue_free()


func _find_nearby_enemies(radius: float) -> Array[Node3D]:
	if caster != null and is_instance_valid(caster) and caster.has_method("find_enemies_in_sphere"):
		if caster.has_method("find_enemies_in_sphere_skill"):
			return caster.call("find_enemies_in_sphere_skill", global_position + Vector3.UP * 0.8, radius, true)
		return caster.call("find_enemies_in_sphere", global_position + Vector3.UP * 0.8, radius)
	var result: Array[Node3D] = []
	if get_tree() == null:
		return result
	for group_name in ["enemy", "tail_hittable"]:
		for n in get_tree().get_nodes_in_group(group_name):
			if n is Node3D and is_instance_valid(n) and n != caster:
				var n3 := n as Node3D
				if Vector2(n3.global_position.x - global_position.x, n3.global_position.z - global_position.z).length() <= radius:
					if not result.has(n3):
						result.append(n3)
	return result


func _deal_damage_to_enemy(enemy: Node3D, amount: float, knock_dir: Vector3) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
	if hurt != null:
		hurt.take_damage(knock_dir, amount)
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", hurt)
	elif enemy.has_method("take_damage"):
		enemy.call("take_damage", amount)
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", enemy)
	elif enemy.has_method("on_tail_hit"):
		enemy.call("on_tail_hit", global_position, false)
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", enemy)
