@tool
class_name DesertSandstoneGolem
extends ForestEnemy

## Golem sa thạch (GDD 5.1.4) – Lớn · Có giáp. Chậm, không bị đẩy, không bị ngắt. Gồng hai tay rồi đấm xuống đất
## tạo SÓNG CÁT tỏa vòng ra tới `wave_radius` (vòng đỏ báo trước) – nhảy qua sóng hoặc đứng ngoài tầm là né.
## Giáp (GDD 3.7.4 / 5.1.1): còn giáp (`armor_max`) thì chỉ nhận `armored_mult` sát thương, mỗi đòn mài giáp;
## búa mài giáp gấp `hammer_armor_mult` và luôn đủ sát thương. Hết giáp → tóe đá, nhận đủ sát thương.
## Là điểm yếu của Quạt (không hút / đẩy được) – đổi kiếm hoặc quay lại với búa.
## Không có điểm yếu (12/2026: bỏ tinh thể sau lưng) – lớp con (Golem pha lê / dung nham) tự bật điểm yếu riêng.
## NÉM ĐÁ (12/2026, `boulder_throw`): Foxy xa hơn `slam_range` m (trong `throw_range`), hồi `throw_cooldown` s → bứng
## tảng đá ném vòng cung (vòng đỏ chỗ rơi). Quạt phản tảng đá → bay ngược đập vào golem: vỡ `boulder_armor_break`
## phần giáp ("VỠ GIÁP!"); hết giáp thì mất máu + khựng. Golem pha lê / dung nham tắt (có đòn riêng).

@export var armor_max := 60.0
@export_range(0.0, 1.0) var armored_mult := 0.3
@export var hammer_armor_mult := 3.0
@export var wave_radius := 4.5
@export var wave_time := 0.55
## Chênh cao tối đa (m) giữa Foxy và mặt đất để sóng cát trúng – đang nhảy thì né được
@export var wave_jump_clear := 0.6

@export var boulder_throw := true
@export var slam_range := 3.2
@export var throw_range := 10.0
@export var throw_cooldown := 5.0
@export var boulder_damage := 15
@export_range(0.0, 1.0) var boulder_armor_break := 0.34

var armor := 0.0
var _throw_cd := 2.0
var _throwing := false
var _thrown_rock := false
var _rock_target := Vector3.ZERO
var _rock_ring: MeshInstance3D
var _slammed := false
var _wave_hit := false
var _wave: MeshInstance3D
var _wave_mat: StandardMaterial3D
var _clang_cd := 0.0


func _init() -> void:
	role = Role.GUARD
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
	weak_point_radius = 0.0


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
	_wave_mat.albedo_color = Color(0.95, 0.8, 0.5, 0.9)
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
	if boulder_throw and not Engine.is_editor_hint():
		_throw_cd = maxf(_throw_cd - delta, 0.0)
		if state != State.WINDUP and state != State.ATTACK:
			var d := _to_player().length() if _player else 0.0
			attack_range = throw_range if (_throw_cd <= 0.0 and d > slam_range + 0.5) else slam_range
	super(delta)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	if armor > 0.0:
		var hammer: bool = _player != null and _player.get("current_weapon") == &"Hammer"
		armor = maxf(armor - amount * (hammer_armor_mult if hammer else 1.0), 0.0)
		if armor <= 0.0:
			Sfx.play_3d(&"stone_break", global_position, 0.5, 0.05)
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
	_burst(Color(0.85, 0.65, 0.45), 18)
	shake_camera(0.2)
	flash(Color(1.0, 0.9, 0.7), 0.25)
	get_tree().call_group("hud", "flash_message", "Giáp golem đã vỡ!", 1.4)
	if model:
		create_tween().tween_property(model, "scale", Vector3.ONE * model_scale * 0.94, 0.15)


func _windup_start() -> void:
	super()
	var d := _to_player().length() if _player else 0.0
	_throwing = boulder_throw and _throw_cd <= 0.0 and d > slam_range + 0.5
	if _throwing:
		_throw_cd = throw_cooldown
		_ring.visible = false
		if _rock_ring == null:
			_rock_ring = make_ground_ring(1.6)
		_rock_target = _player.global_position
		_rock_ring.visible = true


func _windup_update(delta: float) -> void:
	if _throwing:
		var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
		set_tint(Color(1, 0.15, 0.1), 0.3 + 0.3 * sin(_state_time * 22.0))
		if _player and not windup_locked():
			_rock_target = _player.global_position
			face(_to_player())
		_rock_ring.global_position = _rock_target + Vector3.UP * 0.06
		var r := 1.6 * (0.4 + 0.6 * k)
		_rock_ring.scale = Vector3(r, 0.05, r)
		body_pivot.position.y = 0.08 * k
		return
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
	_thrown_rock = false


## Tiếng đấm đất (golem pha lê / dung nham đổi cao độ)
func slam_pitch() -> float:
	return 1.0

func slam_db() -> float:
	return 0.0


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _throwing:
		if not _thrown_rock and _state_time >= 0.2:
			_thrown_rock = true
			if _rock_ring:
				_rock_ring.visible = false
			ThrownBoulder.launch(self, global_position + Vector3.UP * 2.4, _rock_target, 0.95, boulder_damage)
			Sfx.play_3d(&"hammer_slam", global_position, -6.0, 0.05, 0.8)
		if _state_time >= 0.65:
			end_attack()
		return Vector3.ZERO
	if not _slammed and _state_time >= 0.18:
		_slammed = true
		ENEMY_SFX.act(self, ENEMY_SFX.PUNCH, slam_pitch(), slam_db())
		shake_camera(0.25)
		_burst(Color(0.9, 0.75, 0.5), 12)
		_wave.global_position = global_position + Vector3.UP * 0.1
		_wave.scale = Vector3(0.3, 0.3, 0.3)
		_wave.visible = false   # vành mảnh cũ (khó thấy) – thay bằng sóng cát DustWave + va chạm đất
		EnemyFx.impact(EnemyFx.scene_parent(self), global_position + Vector3.UP * 0.05, 2.2, Color(1.0, 0.85, 0.55), Color(0.86, 0.74, 0.52))
		EnemyFx.DustWave.spawn(EnemyFx.scene_parent(self), global_position + Vector3.UP * 0.1, wave_radius, wave_time, Color(0.88, 0.74, 0.5))
	if _slammed:
		var k := clampf((_state_time - 0.18) / wave_time, 0.0, 1.0)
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


func _set_state(s: State) -> void:
	if _rock_ring and s != State.WINDUP:
		_rock_ring.visible = false
	if s != State.WINDUP and s != State.ATTACK:
		_throwing = false
	super(s)


## Tảng đá Quạt phản về trúng golem
func boulder_returned(dmg: float) -> void:
	if state == State.DEAD or not active:
		return
	shake_camera(0.2)
	_burst(Color(0.85, 0.65, 0.45), 18)
	if armor > 0.0:
		armor = maxf(armor - armor_max * boulder_armor_break, 0.0)
		float_text("VỠ GIÁP!", Color(1.0, 0.8, 0.45), global_position + Vector3.UP * (scaled_height() + 0.6))
		_update_bar()
		if armor <= 0.0:
			Sfx.play_3d(&"stone_break", global_position, 0.5, 0.05)
			_break_armor()
			_release_token()
			_react_stun(1.2)
		return
	take_hit(dmg, Vector3.ZERO)
	_release_token()
	_react_stun(0.8)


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


## Thanh giáp chia ô trên thanh máu (ForestEnemy._bar_layers_update)
func armor_value() -> float:
	return armor


func armor_max_value() -> float:
	return armor_max


## Tảng đá ném vòng cung → rơi gây sát thương trong `RADIUS`. Quạt phản: bay ngược bám theo golem, trúng thì
## `boulder_returned` (vỡ giáp).
class ThrownBoulder:
	extends Node3D

	const RADIUS := 1.6
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var secs := 0.95
	var damage := 15
	var shooter: Node3D
	var deflected := false
	var _t := 0.0
	var _mesh: MeshInstance3D

	static func launch(owner_node: Node3D, a: Vector3, b: Vector3, flight: float, dmg: int) -> ThrownBoulder:
		var g := ThrownBoulder.new()
		g.name = "ThrownBoulder"
		g.shooter = owner_node
		g.from = a
		g.to = b
		g.secs = flight
		g.damage = dmg
		var parent: Node = owner_node.get_tree().current_scene if owner_node.get_tree().current_scene else owner_node.get_parent()
		parent.add_child(g)
		g.global_position = a
		return g

	func _enter_tree() -> void:
		add_to_group("enemy_projectile")

	func _ready() -> void:
		# tảng đá thật (mesh đá) to ~1,3 m + vệt bụi cát kéo theo (trước: quả cầu trơn 0,9 m, khó nhận ra)
		_mesh = EnemyFx.rock_visual(1.3, Color(0.78, 0.62, 0.42))
		add_child(_mesh)
		EnemyFx.dust_trail(self, Color(0.85, 0.72, 0.5), 0.7)

	func fan_deflect(_src: Vector3) -> void:
		if deflected:
			return
		deflected = true
		from = global_position
		secs = 0.55
		_t = 0.0
		load("res://entities/enemies/projectile_deflect.gd").mark(self)

	func _physics_process(delta: float) -> void:
		_t += delta
		if deflected and is_instance_valid(shooter):
			to = shooter.global_position + Vector3.UP * 1.0
		var k := clampf(_t / secs, 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * (1.2 if deflected else 3.2)
		global_position = p
		_mesh.rotation.x += delta * 6.0
		if k < 1.0:
			return
		var host := get_parent()
		if deflected:
			if is_instance_valid(shooter) and shooter.has_method("boulder_returned"):
				shooter.call("boulder_returned", maxf(damage * 2.0, 30.0))
		else:
			for pl in get_tree().get_nodes_in_group("player"):
				var pn := pl as Node3D
				var d := pn.global_position - to
				if absf(d.y) < 1.8 and Vector2(d.x, d.z).length() <= RADIUS:
					var ha := pn.get_node_or_null("HurtArea3D")
					if ha and ha.has_method("take_damage"):
						var dir := Vector3(d.x, 0, d.z)
						ha.take_damage(dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD, float(damage))
					else:
						var h := pn.get_node_or_null("Health")
						if h:
							h.damage(damage, to)
		if not deflected:
			EnemyFx.impact(host, Vector3(to.x, EnemyFx.ground_y(self, to, to.y), to.z), RADIUS, Color(1.0, 0.82, 0.5), Color(0.85, 0.72, 0.5))
			Sfx.play_3d(&"stone_break", to, -4.0, 0.08)
		else:
			ForestEnemy.SUPPORT_FX.burst(host, to + Vector3.UP * 0.3, Color(0.85, 0.7, 0.5), 16, 4.0, 0.22)
		queue_free()
