class_name BossSeedFlower
extends StaticBody3D

## Hoa hạt của boss Elderroot (trạng thái đặc biệt ở mốc máu): mọc lên từ đất, cao ~2 m, nụ phát sáng tím + 6 cánh xòe.
## Kiếm chém (`on_tail_hit` – group `tail_hittable`) `hits` nhát thì đứt (`cut`). `sealed`: mới mọc khép kín nụ, chém
## không đứt tới lần `shoot()` / `bloom()` đầu tiên. `shoot(close_after, spit)` – hoa giật nảy (`spit` thì bắn một hạt
## sáng vọt lên trời); `closing` (mốc 30%) thì sau mỗi lần giật hoa khép nụ `close_time` s – lúc khép chém không đứt
## (nảy tia lửa). Thanh máu nổi trên đầu hoa (xám lại lúc hoa đang khép, không nhận sát thương).

signal cut(flower: Node3D)

@export var hits := 3
@export var closing := false
@export var close_time := 0.3   # 12/2026: 0,6 → 0,3 (Trang: giảm một nửa thời gian hoa không nhận sát thương)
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
var _bar_fill: MeshInstance3D
var _bar_fill_mat: StandardMaterial3D
var _bar_open := true
const BAR_W := 1.7
const ENDLESS_HOOKS := preload("res://data/endless/endless_hooks.gd")
const BAR_H := 0.2


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("boss_flower")
	if ENDLESS_HOOKS.any_weapon():
		add_to_group("gun_target")   # Vô Tận: Súng tự nhắm được hoa đang nở (trong nón trước mặt)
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
	_make_bar()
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
	if _bar_open == closed:
		_update_bar()


## Bung nụ (hết `sealed`) mà không bắn hạt
func bloom() -> void:
	if dead or not sealed:
		return
	sealed = false
	closed = false
	_bud_mat.emission = Color(0.55, 0.15, 0.6)
	var to := create_tween()
	to.tween_method(_set_open, 0.0, 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_update_bar()


func shoot(close_after: bool, spit := true) -> void:
	if dead:
		return
	if sealed:
		# lần bắn đầu: bung nụ (từ giờ chém được)
		bloom()
	var tw := create_tween()
	tw.tween_property(_head, "scale", Vector3.ONE * 1.3, 0.08)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.2)
	_bud_mat.emission = Color(0.85, 0.5, 0.95)
	_flash = 0.15
	if spit:
		_spit_seed()
	if close_after and closing:
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if dead:
				return
			closed = true
			_close_t = close_time
			var tc := create_tween()
			tc.tween_method(_set_open, 1.0, 0.0, 0.15))


## hạt vọt lên trời từ miệng hoa (chỉ là hình)
func _spit_seed() -> void:
	var sd := SeedFlowerModel.seed_node(1.0)
	sd.rotation.x = PI
	add_child(sd)
	sd.global_position = _mouth.global_position
	Sfx.play_3d(&"enemy_spit", _mouth.global_position, -1.0, 0.08, 0.85)
	var t2 := sd.create_tween()
	t2.tween_property(sd, "global_position:y", sd.global_position.y + 16.0, 0.55).set_ease(Tween.EASE_IN)
	t2.tween_callback(sd.queue_free)


func can_highlight() -> bool:
	return not dead


func body_radius() -> float:
	return 0.9


func is_aimable() -> bool:
	return not dead and not closed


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
	Sfx.play_3d(&"object_cut", global_position, -0.5, 0.08, 1.05)
	var tw := create_tween()
	tw.tween_property(_head, "scale", Vector3(1.25, 0.8, 1.25), 0.06)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.15)
	_update_bar()
	if _hp <= 0:
		_wither()


func _wither() -> void:
	dead = true
	if _bar_fill:
		_bar_fill.get_parent().queue_free()
		_bar_fill = null
	remove_from_group("tail_hittable")
	collision_layer = 0
	_spark(Color(0.7, 0.55, 0.85), 26)
	Sfx.play_3d(&"plank_creak_break", global_position, 0.5, 0.06, 1.05)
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


# ---- Thanh máu nổi trên đầu hoa (billboard luôn quay về camera; phần đầy co theo máu, xám lại lúc hoa khép)

func _bar_mat(c: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = prio
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_bar() -> void:
	var bar := Node3D.new()
	bar.name = "HpBar"
	bar.position.y = height + 0.9
	add_child(bar)
	var bg := MeshInstance3D.new()
	var qb := QuadMesh.new()
	qb.size = Vector2(BAR_W + 0.08, BAR_H + 0.08)
	bg.mesh = qb
	bg.material_override = _bar_mat(Color(0.05, 0.02, 0.06, 0.85), 10)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(bg)
	_bar_fill = MeshInstance3D.new()
	_bar_fill.mesh = QuadMesh.new()
	_bar_fill_mat = _bar_mat(Color(0.85, 0.35, 1.0), 11)
	_bar_fill.material_override = _bar_fill_mat
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(_bar_fill)
	_update_bar()


func _update_bar() -> void:
	_bar_open = not closed
	if _bar_fill == null:
		return
	var k := clampf(float(_hp) / float(maxi(hits, 1)), 0.0, 1.0)
	var q := _bar_fill.mesh as QuadMesh
	q.size = Vector2(maxf(BAR_W * k, 0.001), BAR_H)
	# neo mép trái: dịch tâm quad trong không gian billboard (vẫn đúng khi bar xoay theo camera)
	q.center_offset = Vector3(-BAR_W * 0.5 + BAR_W * k * 0.5, 0, 0)
	_bar_fill.visible = k > 0.0
	_bar_fill_mat.albedo_color = Color(0.55, 0.55, 0.6) if closed else Color(0.85, 0.35, 1.0)
