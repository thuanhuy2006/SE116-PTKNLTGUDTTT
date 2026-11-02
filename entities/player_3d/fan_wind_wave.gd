class_name FanWindWave
extends Node3D

## Làn gió trắng mờ (`FanWindWave`) thổi ra phía trước khi dùng Quạt:
## - Dùng cho 2 trường hợp:
##   1. `Knockup_fan` (nhấn giữ chuột trái >= 1s rồi thả ra): Làn gió lớn, mạnh, cuốn mọi quái
##      trên đường đi của nó ra xa, càng bay ra xa càng lan rộng ra và tan dần.
##   2. `Attack_fan3` (đòn đánh thường thứ 3 của Quạt): Cũng tạo làn gió trắng mờ nhìn thấy rõ,
##      lan rộng nhẹ và tan dần nhưng lực cuốn/đẩy nhẹ hơn nhiều so với Hold.

@export var max_distance: float = 10.5
@export var travel_speed: float = 19.5
@export var carry_speed: float = 21.0
@export var base_half_width: float = 1.9
@export var start_width_scale: float = 1.0
@export var end_width_scale: float = 1.85
@export var base_alpha: float = 0.52
@export var damage: float = 1.0
@export var is_heavy_gust: bool = true

var caster: Foxy3D = null
var cast_forward: Vector3 = Vector3.BACK
var traveled_distance: float = 0.0
var elapsed: float = 0.0
var current_width_scale: float = 1.0
var current_alpha: float = 0.52
var swept_enemies_count: int = 0

var _visual_root: Node3D = null
var _materials: Array[StandardMaterial3D] = []
var _material_alpha_weights: Array[float] = []
var _stream_nodes: Array[Node3D] = []
var _damaged_enemies: Dictionary = {}


func _ready() -> void:
	add_to_group("fan_wind_wave")
	current_width_scale = start_width_scale
	current_alpha = base_alpha
	_build_visuals()
	_update_visual_transform(0.0)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "WindVisualRoot"
	add_child(_visual_root)

	# 3 lớp cung gió trắng mờ xếp chồng tạo hình lưỡi gió cuốn về phía trước
	var arc_count := 3
	for i in range(arc_count):
		var ratio := float(i) / float(maxi(1, arc_count - 1))
		var mat := _create_wind_material(lerpf(1.0, 0.62, ratio))

		var arc_holder := Node3D.new()
		arc_holder.name = "WindArc_%d" % i
		arc_holder.position = Vector3(0.0, 0.55 + float(i) * 0.28, -float(i) * 0.26)
		_visual_root.add_child(arc_holder)

		# Ghép 5 mảnh cong tạo thành vòm gió uốn lượn phía trước
		var seg_count := 5
		for s in range(seg_count):
			var u := (float(s) / float(seg_count - 1)) * 2.0 - 1.0 # -1 .. +1
			var seg := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.62, lerpf(0.42, 0.24, absf(u)), 0.14)
			seg.mesh = box
			seg.material_override = mat
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Cong nhẹ về phía sau ở 2 rìa như luồng sóng gió
			var x_pos := u * 0.95
			var z_pos := - (u * u) * 0.48
			seg.position = Vector3(x_pos, sin(u * PI * 0.5) * 0.08, z_pos)
			seg.rotation.y = -u * 0.42
			seg.rotation.z = u * 0.12
			arc_holder.add_child(seg)

	# Các dải lụa gió trắng mờ bay lượn phía sau luồng gió chính
	var stream_count := 5
	for i in range(stream_count):
		var u := (float(i) / float(stream_count - 1)) * 2.0 - 1.0
		var s_mat := _create_wind_material(0.55)
		var stream := MeshInstance3D.new()
		stream.name = "WindStream_%d" % i
		var ribbon := BoxMesh.new()
		ribbon.size = Vector3(0.18, 0.12, 1.35)
		stream.mesh = ribbon
		stream.material_override = s_mat
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stream.position = Vector3(u * 1.1, 0.45 + float(i % 3) * 0.28, -0.55)
		_visual_root.add_child(stream)
		_stream_nodes.append(stream)

	# Lớp bụi gió là là sát mặt đất
	var ground_mat := _create_wind_material(0.45)
	var ground_gust := MeshInstance3D.new()
	ground_gust.name = "GroundGust"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 1.55
	cyl.height = 0.06
	cyl.radial_segments = 20
	ground_gust.mesh = cyl
	ground_gust.material_override = ground_mat
	ground_gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_gust.position = Vector3(0.0, 0.06, -0.15)
	ground_gust.scale = Vector3(1.15, 1.0, 0.65)
	_visual_root.add_child(ground_gust)


func _create_wind_material(alpha_weight: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var a := clampf(base_alpha * alpha_weight, 0.0, 1.0)
	mat.albedo_color = Color(0.94, 0.98, 1.0, a)
	mat.emission_enabled = true
	mat.emission = Color(0.90, 0.96, 1.0)
	mat.emission_energy_multiplier = 1.15
	_materials.append(mat)
	_material_alpha_weights.append(alpha_weight)
	return mat


func _physics_process(delta: float) -> void:
	elapsed += delta
	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	var step := travel_speed * delta
	global_position += fwd * step
	traveled_distance += step

	var progress := clampf(traveled_distance / maxf(max_distance, 0.1), 0.0, 1.0)
	_update_visual_transform(progress)
	_sweep_enemies_along_path(fwd, progress)

	if progress >= 1.0:
		queue_free()


func _update_visual_transform(progress: float) -> void:
	# Càng bay ra xa thì làn gió càng lan rộng ra (scale ngang tăng từ start_width_scale -> end_width_scale)
	current_width_scale = lerpf(start_width_scale, end_width_scale, progress)
	var height_scale := lerpf(start_width_scale * 0.9, end_width_scale * 0.78, progress)
	var depth_scale := lerpf(0.85, 1.30, progress)

	if _visual_root != null:
		_visual_root.scale = Vector3(current_width_scale, height_scale, depth_scale)

	# Dao động các dải gió lượn sóng
	for i in range(_stream_nodes.size()):
		var st := _stream_nodes[i]
		if st != null:
			st.position.y = 0.42 + float(i % 3) * 0.26 + sin(elapsed * 22.0 + float(i) * 1.4) * 0.09

	# Mờ dần và tan biến khi bay về cuối quãng đường
	var fade_ratio := 1.0
	if progress > 0.35:
		fade_ratio = clampf(1.0 - (progress - 0.35) / 0.65, 0.0, 1.0)
	current_alpha = base_alpha * fade_ratio

	for i in range(_materials.size()):
		var mat := _materials[i]
		if mat != null:
			mat.albedo_color.a = clampf(current_alpha * _material_alpha_weights[i], 0.0, 1.0)


func _sweep_enemies_along_path(fwd: Vector3, progress: float) -> void:
	if caster == null or not is_instance_valid(caster):
		return

	# Bán kính quét ngang mở rộng theo độ lan rộng của làn gió
	var width_ratio := current_width_scale / maxf(start_width_scale, 0.1)
	var active_radius := base_half_width * width_ratio
	var enemies := caster.find_enemies_in_sphere(global_position + Vector3.UP * 0.8, active_radius)

	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var eid := enemy.get_instance_id()

		# Cuốn mọi thứ trên đường đi của làn gió về phía trước
		var diff := enemy.global_position - global_position
		diff.y = 0.0
		var lateral := diff - fwd * diff.dot(fwd)
		# Hướng cuốn chính là hướng làn gió bay tới, cộng một chút mở rộng sang hai bên khi gió lan rộng
		var push_dir := (fwd * 0.88 + lateral.normalized() * 0.12).normalized() if lateral.length_squared() > 0.01 else fwd
		var cur_carry := carry_speed * lerpf(1.0, 0.65, progress)
		var vel := push_dir * cur_carry + Vector3(0.0, 1.4 if is_heavy_gust else 0.4, 0.0)
		var stun_t := 0.38 if is_heavy_gust else 0.18

		caster.apply_enemy_displacement(enemy, vel, stun_t)
		swept_enemies_count += 1

		# Gây sát thương đúng 1 lần cho mỗi mục tiêu bị làn gió quét trúng
		if not _damaged_enemies.has(eid):
			_damaged_enemies[eid] = true
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if hurt != null:
				hurt.take_damage(push_dir, damage)
				caster.apply_enemy_displacement(enemy, vel, stun_t)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", damage)
				caster.apply_enemy_displacement(enemy, vel, stun_t)
