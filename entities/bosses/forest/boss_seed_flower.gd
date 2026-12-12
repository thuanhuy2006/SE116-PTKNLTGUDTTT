class_name BossSeedFlower
extends StaticBody3D

## Hoa hạt của boss Elderroot (trạng thái đặc biệt ở mốc máu): mọc lên từ đất, cao ~2 m, nụ phát sáng tím + 6 cánh xòe.
## Kiếm chém (`on_tail_hit` – group `tail_hittable`) `hits` nhát thì đứt (`cut`). `sealed`: mới mọc khép kín nụ, chém
## không đứt tới lần `shoot()` đầu tiên. `shoot(close_after)` – hoa giật nảy,
## bắn một hạt sáng vọt lên trời; `closing` (mốc 30%) thì sau mỗi lần bắn hoa khép nụ `close_time` s – lúc khép
## chém không đứt (nảy tia lửa).

signal cut(flower: Node3D)

@export var hits := 3
@export var closing := false
@export var close_time := 0.6
@export var height := 3.2
## Mới mọc: khép kín nụ, chém không đứt (nảy tia lửa) tới lần bắn hạt đầu tiên – không cho chém hoa trong lúc boss
## còn đang gầm / chờ trước loạt hạt đầu
@export var sealed := false

var dead := false
var closed := false
var _hp := 3
var _head: Node3D
var _crown: MeshInstance3D
var _poses: Array = []
var _bud_mat: StandardMaterial3D
var _mouth: Node3D
var _close_t := 0.0
var _flash := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("boss_flower")
	collision_layer = 1
	collision_mask = 0
	_hp = hits
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 3.0
	cs.shape = cyl
	cs.position.y = 1.5
	add_child(cs)
	# Hình: SeedFlowerModel (thân xoắn, rễ tỏa, đầu hoa nhiều tầng cánh + miệng răng, xúc tu móc)
	var m: Dictionary = SeedFlowerModel.build(height)
	add_child(m.root)
	_head = m.head
	_crown = m.crown
	_poses = m.poses
	_bud_mat = m.mouth_mat
	_mouth = m.mouth
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.4, 0.85)
	light.light_energy = 0.5
	light.omni_range = 4.0
	light.position.y = height * 0.9
	add_child(light)
	_set_open(1.0)
	if sealed:
		closed = true
		_set_open(0.0)
		_bud_mat.emission = Color(0.25, 0.08, 0.3)
	# mọc lên từ đất
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 1 = xòe hẳn, 0 = khép kín che miệng (cánh dựng lên, xúc tu quặp vào)
## (đầu hoa dựng sẵn vài tư thế – chọn tư thế gần nhất; đổi mesh thì đặt lại vật liệu miệng của bông này)
func _set_open(k: float) -> void:
	var m: Mesh = _poses[clampi(roundi(k * float(_poses.size() - 1)), 0, _poses.size() - 1)]
	if _crown.mesh != m:
		_crown.mesh = m
		_crown.set_surface_override_material(2, _bud_mat)


func _process(delta: float) -> void:
	if dead:
		return
	if _close_t > 0.0:
		_close_t -= delta
		if _close_t <= 0.0 and not sealed:
			closed = false
			var tw := create_tween()
			tw.tween_method(_set_open, 0.0, 1.0, 0.2)
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_bud_mat.emission = Color(0.55, 0.15, 0.6)
	# đầu hoa lắc lư nhẹ
	_head.rotation.z = sin(Time.get_ticks_msec() * 0.0015 + position.x) * 0.06


func shoot(close_after: bool) -> void:
	if dead:
		return
	if sealed:
		# lần bắn đầu: bung nụ (từ giờ chém được)
		sealed = false
		closed = false
		_bud_mat.emission = Color(0.55, 0.15, 0.6)
		var to := create_tween()
		to.tween_method(_set_open, 0.0, 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := create_tween()
	tw.tween_property(_head, "scale", Vector3.ONE * 1.3, 0.08)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.2)
	# hạt vọt lên trời từ miệng hoa
	_bud_mat.emission = Color(0.85, 0.5, 0.95)
	_flash = 0.15
	var sd := SeedFlowerModel.seed_node(1.0)
	sd.rotation.x = PI
	add_child(sd)
	sd.global_position = _mouth.global_position
	var t2 := sd.create_tween()
	t2.tween_property(sd, "global_position:y", sd.global_position.y + 16.0, 0.55).set_ease(Tween.EASE_IN)
	t2.tween_callback(sd.queue_free)
	if close_after and closing:
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if dead:
				return
			closed = true
			_close_t = close_time
			var tc := create_tween()
			tc.tween_method(_set_open, 1.0, 0.0, 0.15))


func can_highlight() -> bool:
	return not dead


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if dead:
		return
	if closed:
		_spark(Color(0.8, 0.9, 1.0), 6)
		return
	_hp -= 1
	_flash = 0.12
	_bud_mat.emission = Color(1, 1, 1)
	_spark(Color(0.75, 0.6, 0.85), 8)
	var tw := create_tween()
	tw.tween_property(_head, "scale", Vector3(1.25, 0.8, 1.25), 0.06)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.15)
	if _hp <= 0:
		_wither()


func _wither() -> void:
	dead = true
	remove_from_group("tail_hittable")
	collision_layer = 0
	_spark(Color(0.7, 0.55, 0.85), 26)
	cut.emit(self)
	var tw := create_tween()
	tw.tween_property(_head, "position:y", height * 0.3, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation:z", 0.6, 0.4)
	tw.tween_property(self, "scale", Vector3(1, 0.05, 1), 0.5)
	tw.tween_callback(queue_free)


func _spark(color: Color, n: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9, 0)
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.1
	m.material = _spark_mat(color)
	p.mesh = m
	p.position = Vector3(0, height * 0.88, 0)
	add_child(p)
	p.emitting = true


static func _spark_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


## Vật liệu tia lửa (CPUParticles3D – biến thể instancing) để ShaderWarmup vẽ trước
static func warm_instanced_materials() -> Array[Material]:
	return [_spark_mat(Color.WHITE)]
