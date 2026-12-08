@tool
class_name SandstoneGolemBoss
extends ForestEnemy

## Boss Lăng Mộ Pharaoh: Vệ Thần Sa Thạch (sử dụng sandstone_golem.glb).
## Chiến đấu 2 giai đoạn với đòn đập đất AoE và đòn lao húc ở Phase 2.

signal hp_changed(current_hp: float, max_hp_value: float)
signal phase_changed(phase: int)

@export var charge_speed := 11.5
@export var charge_distance := 9.0

var boss_phase: int = 1
var _attack_count: int = 0
var _is_charge_attack: bool = false
var _slam_dealt: bool = false
var _charge_dir: Vector3 = Vector3.LEFT
var _charge_travel: float = 0.0
var _charge_line: MeshInstance3D
var _phase_aura: OmniLight3D


func _init() -> void:
	display_name = "Vệ Thần Sa Thạch"
	weapon_reactions = false   # boss có cơ chế riêng
	add_to_group("boss")
	size_class = SizeClass.ELITE
	model_path = "res://assets/models/enemies/desert/sandstone_golem/sandstone_golem.glb"
	model_scale = 2.1
	model_offset = Vector3.ZERO
	max_hp = 80.0
	damage = 3
	move_speed = 3.6
	turn_speed = 7.5
	detect_radius = 60.0
	leash_radius = 65.0
	leash_time = 10.0
	attack_range = 4.0
	windup_time = 0.72
	recover_time = 0.95
	patrol_radius = 0.0
	interruptible = false
	knockback_immune = true
	start_active = false
	sleep_distance = 0.0
	heal_drop_chance = 0.0


func body_radius() -> float:
	return 1.35


func body_height() -> float:
	return 3.2


func attack_anim_time() -> float:
	return 0.65


func _aoe_radius() -> float:
	return 4.4 if boss_phase == 1 else 5.5


func _build_fx() -> void:
	_charge_line = MeshInstance3D.new()
	_charge_line.name = "BossChargeLine"
	_charge_line.mesh = box(Vector3(1.6, 0.03, 1.0))
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.albedo_color = Color(1.0, 0.25, 0.12, 0.55)
	_charge_line.material_override = lm
	_charge_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge_line.visible = false
	add_child(_charge_line)

	_phase_aura = OmniLight3D.new()
	_phase_aura.name = "Phase2Aura"
	_phase_aura.position = Vector3(0.0, 2.2, 0.0)
	_phase_aura.light_color = Color(1.0, 0.32, 0.12)
	_phase_aura.light_energy = 0.0
	_phase_aura.omni_range = 7.5
	_phase_aura.visible = false
	add_child(_phase_aura)


func set_dormant_in_tomb(tomb_pos: Vector3) -> void:
	global_position = tomb_pos
	home = Vector3(5.0, 0.0, 0.0)
	hp = max_hp
	boss_phase = 1
	move_speed = 3.6
	recover_time = 0.95
	windup_time = 0.72
	face(Vector3.LEFT)
	_facing = _target_facing
	if visual != null:
		visual.rotation.y = _facing
	set_active(false)


func awaken_visual_step(emerge_pos: Vector3, step_out_pos: Vector3, time_scale: float = 1.0) -> void:
	var ts := maxf(time_scale, 0.02)
	collision_layer = 0
	if _hurt_area != null:
		_hurt_area.collision_layer = 0
	set_physics_process(false)
	active = false
	visible = true
	if _bar != null:
		_bar.visible = false
	global_position = emerge_pos
	home = step_out_pos
	face(Vector3.LEFT)
	_facing = _target_facing
	if visual != null:
		visual.rotation.y = _facing
		visual.scale = Vector3.ONE * 0.75
	if anim != null and anim.has_animation(&"Alert"):
		anim.speed_scale = 1.0
		anim.play(&"Alert", 0.08)

	var rise_pos := emerge_pos + Vector3(0.0, 1.35, 0.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", rise_pos, 0.52 * ts).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if visual != null:
		tw.parallel().tween_property(visual, "scale", Vector3.ONE, 0.45 * ts).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if anim != null and anim.has_animation(&"Move"):
			anim.play(&"Move", 0.08)
	)
	tw.tween_property(self, "global_position", step_out_pos, 0.85 * ts).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	if anim != null and anim.has_animation(&"Alert"):
		anim.play(&"Alert", 0.08)
	_burst(Color(0.95, 0.75, 0.35), 14)
	Sfx.play_3d(&"boss_roar", global_position, 0.8, 0.04, 0.85)
	shake_camera(0.18)


func begin_combat() -> void:
	home = Vector3(5.0, 0.0, 0.0)
	set_active(true)
	if _bar != null:
		# Đã có Boss HP Bar riêng trên HUD
		_bar.visible = false
	_player = _find_player()
	_set_state(State.CHASE)
	hp_changed.emit(hp, max_hp)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	super.take_hit(amount, hit_dir)
	hp_changed.emit(maxf(hp, 0.0), max_hp)
	if state != State.DEAD and boss_phase < 2 and hp <= max_hp * 0.5:
		boss_phase = 2
		move_speed = 5.4
		windup_time = 0.55
		recover_time = 0.62
		if _phase_aura != null:
			_phase_aura.visible = true
			_phase_aura.light_energy = 2.6
		flash(Color(1.0, 0.38, 0.14), 0.35)
		play_once(&"Alert", 0.45)
		Sfx.play_3d(&"boss_roar", global_position, 1.0, 0.04, 0.84)
		phase_changed.emit(2)
		get_tree().call_group("hud", "flash_message", "Vệ Thần Sa Thạch nổi giận — Giai đoạn 2!", 2.2)


func _update_bar() -> void:
	super._update_bar()
	if _bar != null:
		# Ẩn thanh nhỏ trên đầu khi dùng Boss HP Bar chuyên dụng
		_bar.visible = false


func _windup_start() -> void:
	_attack_count += 1
	var dist := _to_player().length()
	_is_charge_attack = (boss_phase >= 2 and (_attack_count % 2 == 0) and dist > 4.2)
	super._windup_start()
	if _is_charge_attack:
		_ring.visible = false
		if _charge_line != null:
			_charge_line.visible = true
	else:
		_ring.visible = true
		_ring_mat.albedo_color = Color(1.0, 0.35, 0.1, 0.85) if boss_phase >= 2 else Color(1.0, 0.55, 0.12, 0.85)


func _windup_update(delta: float) -> void:
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if _player != null:
		face(_to_player())
	if _is_charge_attack:
		set_tint(Color(1.0, 0.22, 0.1), 0.45 + 0.4 * sin(_state_time * 32.0))
		_charge_dir = forward()
		if _charge_line != null:
			var len_m := charge_distance * k
			_charge_line.scale = Vector3(1.0, 1.0, maxf(len_m, 0.2))
			_charge_line.global_position = global_position + _charge_dir * (len_m * 0.5 + 1.0) + Vector3.UP * 0.08
			_charge_line.rotation.y = _facing
	else:
		var r := _aoe_radius() * k + 0.35
		_ring.scale = Vector3(r, 0.06, r)
		set_tint(Color(1.0, 0.45, 0.12), 0.4 + 0.35 * sin(_state_time * 26.0))


func _attack_start() -> void:
	super._attack_start()
	if _charge_line != null:
		_charge_line.visible = false
	_slam_dealt = false
	_charge_travel = 0.0


func _attack_update(delta: float) -> Vector3:
	if _is_charge_attack:
		if _charge_travel < charge_distance and _ground_ahead(_charge_dir):
			var step_v := _charge_dir * charge_speed
			velocity.x = step_v.x
			velocity.z = step_v.z
			_charge_travel += charge_speed * delta
			if not _slam_dealt and try_hit_player(2.3, damage):
				_slam_dealt = true
			if is_on_wall() and _state_time > 0.12:
				Sfx.play_3d(&"hammer_slam", global_position, 0.8, 0.06, 0.80)
				_set_state(State.STUN)
				return Vector3.ZERO
			return step_v
		end_attack()
		return Vector3.ZERO

	velocity.x = 0.0
	velocity.z = 0.0
	if not _slam_dealt and _state_time >= 0.20:
		_slam_dealt = true
		_spawn_slam_wave()
		Sfx.play_3d(&"hammer_knockup_slam", global_position, 1.0, 0.05, 0.78)
		try_hit_player(_aoe_radius(), damage)
		shake_camera(0.24)
	if _state_time >= attack_anim_time():
		end_attack()
	return Vector3.ZERO


func _spawn_slam_wave() -> void:
	if not is_inside_tree():
		return
	var wave := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	wave.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.65, 0.18, 0.9)
	wave.material_override = mat
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(wave)
	wave.global_position = global_position + Vector3(0.0, 0.10, 0.0)
	wave.scale = Vector3(0.4, 0.15, 0.4)
	var target_r := _aoe_radius()
	var tw := wave.create_tween().set_parallel()
	tw.tween_property(wave, "scale", Vector3(target_r, 0.15, target_r), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(wave.queue_free)
	_burst(Color(0.92, 0.72, 0.38), 10)


func _purify_model(_hit_dir: Vector3) -> void:
	if _phase_aura != null:
		_phase_aura.visible = false
	if anim != null and anim.has_animation(&"Dissolve"):
		anim.speed_scale = 1.0
		anim.play(&"Dissolve", 0.08)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: set_tint(Color(1.0, 0.85, 0.42), sin(v * PI) * 1.1), 0.0, 1.0, 0.9)
	tw.tween_property(visual, "scale", Vector3.ONE * 0.05, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free()
	)


## Boss: giữ cỡ đã chỉnh tay, không nhận hệ số to thêm của quái tinh anh.
func size_boost() -> float:
	return 1.0
