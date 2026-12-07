@tool
class_name DesertSandstoneGolem
extends ForestEnemy

## Golem sa thạch (GDD 5.1.4) – Lớn · Có giáp. Chậm, không bị đẩy, không bị ngắt. Gồng hai tay rồi đấm xuống đất
## tạo SÓNG CÁT tỏa vòng ra tới `wave_radius` (vòng đỏ báo trước) – nhảy qua sóng hoặc đứng ngoài tầm là né.
## Giáp (GDD 3.7.4 / 5.1.1): còn giáp (`armor_max`) thì chỉ nhận `armored_mult` sát thương, mỗi đòn mài giáp;
## búa mài giáp gấp `hammer_armor_mult` và luôn đủ sát thương. Hết giáp → tóe đá, nhận đủ sát thương.
## Là điểm yếu của Quạt (không hút / đẩy được) – đổi kiếm hoặc quay lại với búa.

@export var armor_max := 60.0
@export_range(0.0, 1.0) var armored_mult := 0.3
@export var hammer_armor_mult := 3.0
@export var wave_radius := 4.5
@export var wave_time := 0.55
## Chênh cao tối đa (m) giữa Foxy và mặt đất để sóng cát trúng – đang nhảy thì né được
@export var wave_jump_clear := 0.6

## Lúc nắm đấm chạm đất, tính từ đầu đòn (s)
const SLAM_TIME := 0.18

## Màu mảnh vụn / sóng (golem vùng khác đổi)
var debris_color := Color(0.9, 0.75, 0.5)
var wave_color := Color(0.95, 0.8, 0.5, 0.9)
var armor := 0.0
var _slammed := false
var _wave_hit := false
var _wave: MeshInstance3D
var _wave_mat: StandardMaterial3D
var _clang_cd := 0.0


func _init() -> void:
	display_name = "Golem sa thạch"
	model_path = "res://assets/models/enemies/desert/sandstone_golem/sandstone_golem.glb"
	model_scale = 1.1
	size_class = SizeClass.LARGE
	max_hp = 120.0
	damage = 20
	move_speed = 1.7
	turn_speed = 2.2
	attack_range = 3.2
	windup_time = 1.0
	recover_time = 1.4
	detect_radius = 8.0
	leash_radius = 13.0
	patrol_radius = 1.5
	interruptible = false
	knockback_immune = true
	heal_drop_chance = 0.5


func body_radius() -> float:
	return 0.85

func body_height() -> float:
	return 2.2


func attack_anim_time() -> float:
	return 0.6


func _build_visual() -> void:
	var stone := Color(0.72, 0.56, 0.4)
	add_part(box(Vector3(1.4, 1.2, 0.9)), stone, Vector3(0, 1.3, 0))
	add_part(box(Vector3(0.8, 0.6, 0.7)), stone.lightened(0.1), Vector3(0, 2.1, 0.05))
	for s in [-1, 1]:
		add_part(box(Vector3(0.5, 1.1, 0.5)), stone.darkened(0.2), Vector3(0.95 * s, 1.0, 0.1))
		add_part(box(Vector3(0.45, 0.7, 0.45)), stone.darkened(0.25), Vector3(0.35 * s, 0.35, 0))


func _build_fx() -> void:
	_wave = MeshInstance3D.new()
	_wave.name = "SandWave"
	var t := TorusMesh.new()
	t.inner_radius = 0.8
	t.outer_radius = 1.0
	t.rings = 28
	t.ring_segments = 4
	_wave.mesh = t
	_wave_mat = StandardMaterial3D.new()
	_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wave_mat.albedo_color = wave_color
	_wave.material_override = _wave_mat
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.top_level = true
	_wave.visible = false
	add_child(_wave)


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		armor = armor_max


func _physics_process(delta: float) -> void:
	_clang_cd = maxf(_clang_cd - delta, 0.0)
	super(delta)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	if armor > 0.0:
		var hammer: bool = _player != null and _player.get("current_weapon") == &"Hammer"
		armor = maxf(armor - amount * (hammer_armor_mult if hammer else 1.0), 0.0)
		if armor <= 0.0:
			Sfx.play_3d(&"armor_break", global_position, 0.5, 0.05)
			_break_armor()
		elif _clang_cd <= 0.0 and not hammer:
			_clang_cd = 3.0
			get_tree().call_group("hud", "flash_message", "Giáp đá quá cứng – chém liên tục hoặc dùng búa!", 1.6)
	super(amount, hit_dir)


func damage_multiplier(_hit_dir: Vector3) -> float:
	if armor <= 0.0:
		return 1.0
	if _player and _player.get("current_weapon") == &"Hammer":
		return 1.0
	return armored_mult


func _break_armor() -> void:
	_burst(debris_color, 18)
	shake_camera(0.2)
	flash(Color(1.0, 0.9, 0.7), 0.25)
	get_tree().call_group("hud", "flash_message", "Giáp golem đã vỡ!", 1.4)
	if model:
		create_tween().tween_property(model, "scale", Vector3.ONE * model_scale * 0.94, 0.15)


func _windup_start() -> void:
	super()


func _windup_update(delta: float) -> void:
	super(delta)
	# Vòng báo đúng tầm sóng cát
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := wave_radius * (0.35 + 0.65 * k)
	_ring.scale = Vector3(r, 0.05, r)
	body_pivot.position.y = -0.12 * k


func _attack_start() -> void:
	super()
	_slammed = false
	_wave_hit = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _slammed and _state_time >= SLAM_TIME:
		_slammed = true
		_slam_fx()
		_wave.global_position = global_position + Vector3.UP * 0.1
		_wave.scale = Vector3(0.3, 0.3, 0.3)
		_wave.visible = true
		_wave_mat.albedo_color.a = 0.9
	if _slammed:
		var k := clampf((_state_time - SLAM_TIME) / wave_time, 0.0, 1.0)
		var r := lerpf(0.5, wave_radius, k)
		_wave.scale = Vector3(r, 0.6, r)
		_wave_mat.albedo_color.a = 0.9 * (1.0 - k * k)
		if not _wave_hit and _player:
			var d := _player.global_position - _wave.global_position
			var flat := Vector2(d.x, d.z).length()
			if absf(flat - r) < 0.7 and d.y < wave_jump_clear and d.y > -1.5:
				_wave_hit = true
				hurt_player(damage)
		if k >= 1.0:
			_wave.visible = false
			end_attack()
	return Vector3.ZERO


## Nắm đấm chạm đất (lớp con thêm hiệu ứng của nó)
func _slam_fx() -> void:
	shake_camera(0.25)
	_burst(debris_color, 12)


## Golem không có clip Faint / Flee: phát Dissolve (tan thành cát) rồi biến mất
func _purify_model(_hit_dir: Vector3) -> void:
	DesertSandstoneGolem.dissolve(self, 1.2)


static func dissolve(e: ForestEnemy, secs: float) -> void:
	if e.anim and e.anim.has_animation(&"Dissolve"):
		e.anim.speed_scale = e.anim.get_animation(&"Dissolve").length / secs
		e.anim.play(&"Dissolve", 0.08)
	var tw := e.create_tween()
	tw.tween_method(func(v: float) -> void: e.set_tint(Color(1, 0.92, 0.7), sin(v * PI) * 1.2), 0.0, 1.0, secs * 0.6)
	tw.tween_property(e.visual, "scale", Vector3(1.3, 0.05, 1.3), secs * 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		e.purified.emit(e)
		e.queue_free())
