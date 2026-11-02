class_name FanTornado
extends Node3D

## Lốc xoáy của kỹ năng E (Skill_e_fan):
## 1. Ở frame gần cuối của `Skill_e_fan` (khi Foxy quạt tay ra trước), lốc xoáy xuất hiện từ vị trí người chơi
##    với kích thước nhỏ (`initial_scale`), bắn nhanh ra vị trí mục tiêu phía trước (`target_distance`),
##    vừa bay vừa to dần lên kích thước chuẩn và cuốn mọi quái trên đường bay về phía trước.
## 2. Khi tới vị trí mục tiêu (`reached_target_position = true`), lốc xoáy tiếp tục di chuyển ra xa
##    chầm chậm (`slow_drift_speed`) và hút mọi quái trong phạm vi tròn (`pull_radius`) về tâm lốc xoáy suốt 3 giây.

@export var duration: float = 3.0
@export var pull_radius: float = 6.5
@export var pull_speed: float = 11.5
@export var push_from_player_speed: float = 14.5
@export var target_distance: float = 5.5
## Thời gian lốc xoáy bắn nhanh từ người chơi ra vị trí mục tiêu (giây)
@export var launch_duration: float = 0.25
## Kích thước ban đầu khi mới bắn ra từ người chơi (tỉ lệ so với kích thước đầy đủ = 1.0)
@export var initial_scale: float = 0.30
## Tốc độ lốc xoáy trôi chậm về phía trước sau khi đã tới vị trí mục tiêu (m/s)
@export var slow_drift_speed: float = 1.25
@export var tick_interval: float = 0.6
@export var tick_damage: float = 1.0

var caster: Foxy3D = null
var cast_origin: Vector3 = Vector3.ZERO
var cast_forward: Vector3 = Vector3.BACK
var start_position: Vector3 = Vector3.ZERO
var target_position: Vector3 = Vector3.ZERO
var elapsed: float = 0.0
var current_scale_factor: float = 0.30
var reached_target_position: bool = false
var distance_drifted_after_target: float = 0.0
var pulled_enemies_count: int = 0

var _tick_timer: float = 0.0
var _vortex_pivot: Node3D = null
var _ground_ring: MeshInstance3D = null
var _pull_area: Area3D = null


func _ready() -> void:
	add_to_group("fan_tornado")
	current_scale_factor = initial_scale
	scale = Vector3.ONE * current_scale_factor
	_build_area()
	_build_visuals()


func _build_area() -> void:
	_pull_area = Area3D.new()
	_pull_area.name = "PullArea"
	_pull_area.collision_layer = 0
	_pull_area.collision_mask = 25
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = pull_radius
	cyl.height = 3.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.8, 0.0)
	_pull_area.add_child(cs)
	add_child(_pull_area)


func _build_visuals() -> void:
	# Vòng tròn phạm vi hút dưới mặt đất
	_ground_ring = MeshInstance3D.new()
	_ground_ring.name = "GroundRangeRing"
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = pull_radius
	ring_mesh.bottom_radius = pull_radius
	ring_mesh.height = 0.04
	ring_mesh.radial_segments = 32
	_ground_ring.mesh = ring_mesh
	_ground_ring.position = Vector3(0.0, 0.03, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.55, 0.95, 1.0, 0.22)
	_ground_ring.material_override = ring_mat
	add_child(_ground_ring)

	# Thân lốc xoáy nhiều tầng xoay tròn
	_vortex_pivot = Node3D.new()
	_vortex_pivot.name = "VortexPivot"
	add_child(_vortex_pivot)

	var layer_count := 6
	for i in range(layer_count):
		var ratio := float(i) / float(layer_count - 1)
		var layer := MeshInstance3D.new()
		layer.name = "WindLayer_%d" % i
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = lerpf(0.35, 1.55, ratio)
		cyl.top_radius = lerpf(0.55, 2.15, ratio)
		cyl.height = 0.55
		cyl.radial_segments = 14
		layer.mesh = cyl
		layer.position = Vector3(0.0, 0.35 + ratio * 2.8, 0.0)
		layer.rotation.x = deg_to_rad(sin(float(i) * 1.3) * 6.0)
		layer.rotation.z = deg_to_rad(cos(float(i) * 1.7) * 6.0)

		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.78, 0.97, 1.0, lerpf(0.62, 0.30, ratio))
		mat.emission_enabled = true
		mat.emission = Color(0.55, 0.92, 1.0)
		mat.emission_energy_multiplier = 1.4
		layer.material_override = mat
		_vortex_pivot.add_child(layer)


func _physics_process(delta: float) -> void:
	elapsed += delta
	_tick_timer += delta

	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	# Giai đoạn 1: Bắn nhanh từ người chơi ra vị trí mục tiêu, vừa bay vừa to dần
	if elapsed < launch_duration:
		var u := clampf(elapsed / maxf(launch_duration, 0.01), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.5)
		global_position = start_position.lerp(target_position, ease_u)
		current_scale_factor = lerpf(initial_scale, 1.0, ease_u)
		scale = Vector3.ONE * current_scale_factor
	else:
		# Giai đoạn 2: Tới vị trí mục tiêu → đạt kích thước tối đa và di chuyển ra xa chầm chậm
		if not reached_target_position:
			reached_target_position = true
			global_position = target_position
			current_scale_factor = 1.0
			scale = Vector3.ONE
		var drift_step := slow_drift_speed * delta
		global_position += fwd * drift_step
		distance_drifted_after_target += drift_step

	if _vortex_pivot != null:
		_vortex_pivot.rotation.y += 14.0 * delta
		for i in range(_vortex_pivot.get_child_count()):
			var ch := _vortex_pivot.get_child(i) as Node3D
			if ch != null:
				ch.position.x = sin(elapsed * 10.0 + float(i) * 1.1) * 0.12
				ch.position.z = cos(elapsed * 10.0 + float(i) * 1.1) * 0.12

	var deal_tick := false
	if _tick_timer >= tick_interval:
		_tick_timer -= tick_interval
		deal_tick = true

	_pull_enemies(delta, deal_tick)

	if elapsed >= duration:
		set_physics_process(false)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(0.05, 1.3, 0.05), 0.18)
		tw.tween_callback(queue_free)


func _pull_enemies(_delta: float, deal_tick: bool) -> void:
	if caster == null or not is_instance_valid(caster):
		return

	var player_pos := cast_origin
	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	# Gom tất cả quái trong phạm vi tròn `pull_radius` quanh tâm lốc xoáy
	# và cả các quái đứng trên hành lang lốc xoáy bắn qua
	var enemies := caster.find_enemies_in_sphere(global_position, pull_radius)
	var mid_pos := player_pos.lerp(global_position, 0.5)
	var corridor_radius := player_pos.distance_to(global_position) * 0.65 + 2.5
	for e in caster.find_enemies_in_sphere(mid_pos, corridor_radius):
		if not enemies.has(e):
			var rel_p := e.global_position - player_pos
			rel_p.y = 0.0
			var to_t := global_position - e.global_position
			to_t.y = 0.0
			if rel_p.dot(fwd) >= -0.5 and to_t.dot(fwd) >= -0.5:
				enemies.append(e)

	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var enemy_pos := enemy.global_position
		# Khi lốc xoáy đang bắn từ người chơi ra target_position, mục tiêu cuốn về phía target_position / tâm lốc
		var pull_anchor := target_position.lerp(global_position, 0.5) if not reached_target_position else global_position
		var to_tornado := pull_anchor - enemy_pos
		to_tornado.y = 0.0
		var dist_to_tornado := to_tornado.length()

		var from_player := enemy_pos - player_pos
		from_player.y = 0.0
		var is_between_player_and_tornado := from_player.dot(fwd) >= -0.25 and to_tornado.dot(fwd) > 0.15

		var vel := Vector3.ZERO
		if dist_to_tornado > 0.32:
			var dir_to_tornado := to_tornado / dist_to_tornado
			var speed := pull_speed
			if not reached_target_position or is_between_player_and_tornado:
				# Đang bắn ra hoặc quái đứng giữa player và lốc xoáy: cuốn mạnh về phía trước theo lốc xoáy
				var away_from_player := from_player.normalized() if from_player.length_squared() > 0.001 else fwd
				var combined_dir := (dir_to_tornado * 1.45 + away_from_player * 0.55).normalized()
				speed = maxf(pull_speed, push_from_player_speed)
				vel = combined_dir * speed
			else:
				# Xoáy vào tâm vùng tròn (cộng thêm vận tốc trôi chậm của lốc xoáy)
				var tangent := Vector3(-dir_to_tornado.z, 0.0, dir_to_tornado.x)
				var radial_weight := clampf(dist_to_tornado / maxf(pull_radius, 0.5), 0.55, 1.0)
				var swirl_dir := (dir_to_tornado * radial_weight + tangent * 0.24).normalized()
				vel = swirl_dir * speed + fwd * slow_drift_speed
		else:
			# Giữ quái ở tâm lốc xoáy và trôi chậm cùng lốc xoáy
			vel = to_tornado * 5.0 + fwd * slow_drift_speed

		pulled_enemies_count += 1
		caster.apply_enemy_displacement(enemy, vel, 0.22)

		if deal_tick and tick_damage > 0.0:
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if hurt != null:
				hurt.take_damage( Vector3.ZERO, tick_damage)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", tick_damage)
