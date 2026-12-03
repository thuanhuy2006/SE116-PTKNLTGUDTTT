class_name ElderrootBoss
extends CharacterBody3D

## Boss Rừng rậm – Elderroot, Hộ vệ Cổ thụ bị thực thể ngoài hành tinh chiếm lõi (màn boss levels/forest/forest_boss.tscn).
## Model `Elderroot_Boss.glb` (cao ~5,3 m, quay mặt +Z; clip Spawn_Intro, Idle, Walk, Attack_Claw, Skill1_RootEruption,
## Skill2_ThornBarrage, Skill3_EchoRoar, Hit, Death). Không chia giai đoạn:
## - Đòn thường: CÀO (Foxy ở gần, hình quạt đỏ báo trước `claw_windup` s) và RỄ TRỒI (vệt tím chạy về phía Foxy rồi
##   rễ đâm lên dọc vệt).
## - Mốc máu `thresholds` (70% / 30%): sát thương bị chặn đúng tại mốc → gầm, khoác vỏ sáng (không nhận sát thương,
##   đánh vào nảy tia lửa), mọc 3 bông hoa (`BossSeedFlower`) ở `flower_points`. Hoa bắn hạt lên trời; cứ
##   `seed_interval` s hạt rơi xuống `seed_count` vòng (vòng báo trước `seed_warn` s, `seed_targeted` vòng rơi đúng chỗ
##   Foxy). Chém đứt cả 3 hoa → vỏ vỡ, boss quỵ `stun_time` s, nhận ×`stun_mult` sát thương.
##   Mốc 30% khó hơn: hạt dày + nhanh hơn, hoa khép nụ 1 s sau mỗi lần bắn (không chém được), chỗ hạt rơi mọc mầm
##   gai 3 s (đứng vào bị chậm), boss vẫn gọi rễ trồi mỗi `shield_root_every` s.
## - Sau mốc 30%: đánh nhanh hơn (`enrage_speed`), cào xong hay nối rễ trồi.
## Chết giữa trận: BossArena gọi `reset_for_retry()` – giữ mốc đã qua (máu về đúng mốc), đang ở trạng thái đặc biệt thì
## lần sau vào lại trạng thái đó.
## HUD: phát `boss_health_changed` / `boss_active_changed` (HudContract nối vào GameHud).

signal boss_health_changed(current: float, max_value: float)
signal boss_active_changed(active: bool)
signal shield_started(index: int)
signal shield_broken(index: int)
signal defeated
## chìm hẳn xuống đất sau khi gục (BossArena đợi để thả vũ khí thưởng ở chỗ đó)
signal vanished

const MODEL := "res://entities/bosses/Eldeross/Elderroot_Boss.glb"
const ROOT_VFX := "res://entities/bosses/Eldeross/VFX_RootEruption.glb"
const BARK_TEX := "res://assets/textures/tree_bark_painted.png"
## Phóng to model (model gốc cao ~5,3 m → ~8,5 m)
const MODEL_SCALE := 1.6
const TINT_SHADER := preload("res://assets/shaders/enemy_tint.gdshader")

enum State { DORMANT, INTRO, CHASE, CLAW, ROOT, ROAR, SHIELD, STUN, DEAD, LEAP }

@export var display_name := "Elderroot – Hộ vệ Cổ thụ"
@export var max_hp := 900.0
@export var thresholds := PackedFloat32Array([0.7, 0.3])
@export var move_speed := 3.4
@export var turn_speed := 4.0
## tốc độ đi ứng với clip Walk phát ×1 (để bước chân khớp tốc độ, không trượt)
@export var walk_anim_ref := 2.6
@export_group("Đòn thường")
@export var claw_damage := 15
## Tầm cào tính từ vị trí boss SAU cú nhào tới (tay với tới ~4,3 m ở 0,73 s của clip Attack_Claw)
@export var claw_range := 4.6
## Boss nhào tới thêm từng này mét trong lúc vung tay (hình quạt báo = claw_range + claw_lunge)
@export var claw_lunge := 1.4
@export var claw_half_angle := 55.0
@export var claw_windup := 0.73
@export var root_damage := 12
@export var root_windup := 1.0
@export var root_length := 15.0
@export var root_width := 1.8
@export var attack_gap := 0.7
## xác suất cào 2 nhát liên tiếp (nhát 2 xoay theo Foxy ≤ `combo_turn` độ, báo ngắn hơn); sau mốc 30% dùng số thứ 2
@export var combo_chance := PackedFloat32Array([0.35, 0.6])
@export var combo_turn := 45.0
@export var combo_windup_scale := 0.75
@export_group("Nhảy đập (áp sát)")
## Foxy đứng xa hơn `leap_min_dist` quá `leap_far_time` s → boss nhảy tới đập xuống (vòng đỏ báo chỗ rơi)
@export var leap_min_dist := 9.0
@export var leap_far_time := 2.5
@export var leap_cooldown := 7.0
@export var leap_windup := 0.65
@export var leap_air := 0.7
@export var leap_height := 5.0
@export var leap_radius := 4.2
@export var leap_damage := 15
@export var leap_recover := 1.0
@export_group("Cảm giác đánh")
## sát thương ≥ mức này (búa, đòn trong lúc quỵ) → boss khựng + văng nhiều vỏ gỗ + đứng hình
@export var heavy_hit := 20.0
@export var hitstop_heavy := 0.06
## chết: phát clip Death xong chờ `vanish_delay` s rồi chìm xuống đất trong `vanish_time` s và biến mất (hết va chạm)
@export var vanish_delay := 0.6
@export var vanish_time := 1.6
@export var root_cooldown := 4.5
## rễ đã trồi còn đứng trên sân `root_linger` s: Foxy chạm (chân thấp hơn `root_clear` m so với mặt đất) mất
## `root_touch_damage`, bị hất ngang khỏi vệt rễ; nhảy qua thì không sao
@export var root_linger := 2.5
@export var root_touch_damage := 8
@export var root_clear := 1.15
## rễ trồi lên hết cỡ (~2 m) rồi lún xuống chừng này m, nằm lại cao ~1,1 m
@export var root_settle := 0.9
@export var enrage_speed := 1.15
@export_group("Trạng thái đặc biệt")
@export var flower_points := PackedVector3Array()
@export var flower_hits := PackedInt32Array([6, 7])
@export var seed_interval := PackedFloat32Array([2.6, 1.6])
@export var seed_count := PackedInt32Array([3, 5])
@export var seed_targeted := PackedInt32Array([1, 2])
@export var seed_warn := PackedFloat32Array([1.2, 0.9])
@export var seed_damage := PackedInt32Array([10, 12])
@export var seed_radius := 2.8
## Số hạt rơi cùng lúc trong mỗi vùng
@export var seeds_per_zone := PackedInt32Array([3, 4])
@export var stun_time := PackedFloat32Array([5.0, 6.0])
@export var stun_mult := 1.5
@export var shield_root_every := 6.0
## Tâm + bán kính sàn đấu (điểm rơi hạt ngẫu nhiên nằm trong đây)
@export var arena_center := Vector3.ZERO
@export var arena_radius := 13.0
## boss không đi / nhào ra xa tâm sàn quá bán kính này (chừa khe ≥ 3 m tới mép / cổng – Foxy không bị ép kẹt)
@export var move_radius := 11.0
## bán kính vỏ khiên (Foxy bị đẩy ra ngoài, không đứng lọt vào trong vỏ)
@export var shell_radius := 4.9

var hp := 900.0
var state := State.DORMANT
var shield_index := -1
var _next_th := 0
var _pending_shield := -1
var _t := 0.0
var _atk_cd := 1.5
var _root_cd := 2.0
var _seed_t := 0.0
var _shield_root_t := 0.0
var _chain_root := false
var _hit_done := false
var _intro_done := false
var _player: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _tint: ShaderMaterial
var _flash := 0.0
var _flowers: Array[Node3D] = []
var _fx: Node3D
var _cone: MeshInstance3D
var _lanes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _core_mat: StandardMaterial3D
var _root_mesh: Mesh
var _root_mats: Dictionary = {}
var _rig: Node3D            # bọc model: co giãn lấy đà / khựng khi trúng đòn (không đụng tư thế của _model)
var _step_t := 0.0
var _step_side := 1.0
var _far_t := 0.0
var _leap_cd := 4.0
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_ring: MeshInstance3D
var _combo := false
var _want_combo := false
var _windup_mult := 1.0
var _stop_t := 0.0
var _stop_speed := 1.0
var _home := Vector3.ZERO     # chỗ đứng ban đầu – vào trạng thái đặc biệt thì nhảy lùi về đây
var _hop := false
const HOP_TIME := 0.7


func _ready() -> void:
	add_to_group("boss")
	# lớp 3 (quái) + lớp 4 (value 8 – Foxy có quét) → Foxy không đi xuyên / chui vào thân boss
	collision_layer = 4 | 8
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 2.3
	cap.height = 8.0
	cs.shape = cap
	cs.position.y = 4.0
	add_child(cs)
	var ha := HurtArea3D.new()
	ha.name = "HurtArea3D"
	ha.collision_layer = 16
	ha.collision_mask = 0
	ha.monitoring = false
	var hcs := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 2.8
	hcap.height = 7.4
	hcs.shape = hcap
	hcs.position.y = 3.7
	ha.add_child(hcs)
	add_child(ha)
	ha.hurt.connect(func(dir: Vector3, dmg: float) -> void: take_hit(dmg, dir))
	var ps := load(MODEL) as PackedScene
	_model = ps.instantiate() as Node3D
	_model.name = "Model"
	_model.scale = Vector3.ONE * MODEL_SCALE
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_rig.add_child(_model)
	_dress_model()
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_tint = ShaderMaterial.new()
	_tint.shader = TINT_SHADER
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = _tint
	_fx = Node3D.new()
	_fx.name = "FX"
	_fx.top_level = true
	add_child(_fx)
	hp = max_hp
	_model.visible = false
	_rng.randomize()
	if arena_center == Vector3.ZERO:
		arena_center = global_position
	_home = global_position


# ------------------------------------------------------------------ API cho BossArena / test

func is_dead() -> bool:
	return state == State.DEAD


func body_radius() -> float:
	return 2.5


func is_invulnerable() -> bool:
	return state in [State.DORMANT, State.INTRO, State.ROAR, State.SHIELD, State.DEAD]


func hp_ratio() -> float:
	return hp / max_hp


## Bắt đầu trận (lần đầu có màn trồi lên; đánh lại sau khi chết thì gầm ngắn)
func start_fight() -> void:
	if state != State.DORMANT:
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D
	add_to_group("enemy")
	_model.visible = true
	boss_active_changed.emit(true)
	boss_health_changed.emit(hp, max_hp)
	if not _intro_done:
		_intro_done = true
		_set_state(State.INTRO)
		_play("Spawn_Intro")
		Sfx.play_3d(&"boss_roar", global_position, 0.5, 0.04, 0.92)
	elif _pending_shield >= 0:
		var idx := _pending_shield
		_pending_shield = -1
		_enter_shield(idx)
	else:
		_set_state(State.CHASE)


## Foxy chết / rơi giữa trận: dọn sân, giữ mốc đã qua, chờ vào lại
func reset_for_retry() -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	if state in [State.ROAR, State.SHIELD]:
		_pending_shield = shield_index
	_clear_fx()
	_clear_flowers()
	_shell_clear()
	shield_index = -1
	_set_tint_shield(false)
	get_tree().call_group("hud", "set_boss_shield", false)
	hp = max_hp * (thresholds[_next_th - 1] if _next_th > 0 else 1.0)
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_rig.scale = Vector3.ONE
	_rig.rotation = Vector3.ZERO
	_far_t = 0.0
	_leap_cd = 4.0
	_set_state(State.DORMANT)
	_play("Idle")
	remove_from_group("enemy")
	boss_health_changed.emit(hp, max_hp)
	boss_active_changed.emit(false)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or state == State.DORMANT or state == State.INTRO:
		return
	if state == State.ROAR or state == State.SHIELD:
		_spark(Color(0.6, 1.0, 1.0), 6)
		_shake(0.05)
		Sfx.play_3d(&"hit_armor", global_position, 0.0, 0.06)
		return
	Sfx.play_3d(&"hit_enemy", global_position, 0.0, 0.08)
	var mult := stun_mult if state == State.STUN else 1.0
	var nhp := hp - amount * mult
	if _next_th < thresholds.size() and nhp <= max_hp * thresholds[_next_th]:
		hp = max_hp * thresholds[_next_th]
		_next_th += 1
		boss_health_changed.emit(hp, max_hp)
		_enter_shield(_next_th - 1)
		return
	hp = maxf(nhp, 0.0)
	boss_health_changed.emit(hp, max_hp)
	_flash = 0.12
	_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.6))
	var heavy := amount * mult >= heavy_hit
	_wood_chips(hit_dir, 14 if heavy else 5)
	_flinch(hit_dir, heavy)
	if heavy:
		_hitstop(hitstop_heavy)
	_shake(0.12 if heavy else 0.05)
	if hp <= 0.0:
		_die()


# ------------------------------------------------------------------ vòng xử lý

func _physics_process(delta: float) -> void:
	if _stop_t > 0.0:
		_stop_t -= delta
		if _stop_t <= 0.0 and _anim:
			_anim.speed_scale = _stop_speed
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_set_tint_shield(state == State.ROAR or state == State.SHIELD)
	if state == State.SHIELD or state == State.ROAR:
		var k := 0.25 + 0.12 * sin(Time.get_ticks_msec() * 0.006)
		if _flash <= 0.0:
			_tint.set_shader_parameter("tint", Color(0.45, 0.95, 1.0, k))
	_update_lanes(delta)
	if state == State.ROAR or state == State.SHIELD:
		_shell_push()
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_t += delta
	var sp := enrage_speed if _enraged() else 1.0
	match state:
		State.INTRO:
			if _t >= _clip_len("Spawn_Intro"):
				_set_state(State.CHASE)
		State.CHASE:
			_atk_cd -= delta * sp
			_root_cd -= delta * sp
			_chase(delta * sp)
		State.CLAW:
			_claw_update(sp)
		State.ROOT:
			_root_update(sp)
		State.LEAP:
			_leap_update(sp)
		State.ROAR:
			var hop_t := HOP_TIME if _hop else 0.0
			if _hop and _t < HOP_TIME:
				velocity = Vector3.ZERO
				var k := _t / HOP_TIME
				var hp3 := _leap_from.lerp(_leap_to, k)
				hp3.y = _leap_from.y + sin(PI * k) * 3.0
				global_position = hp3
			elif _hop and _shell == null:
				global_position = _leap_to
				var tw2 := _rig.create_tween()
				tw2.tween_property(_rig, "scale", Vector3(1.12, 0.85, 1.12), 0.06)
				tw2.tween_property(_rig, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
				_dust_ring(global_position, 5.5, 0.45)
				_dust_puff(global_position, 16)
				_roar_start()
			if _t >= 2.4 + hop_t:
				_set_state(State.SHIELD)
				_seed_t = 0.8
				_shield_root_t = shield_root_every
				_play("Idle", 0.35)
				# gù xuống, co mình trong vỏ (đứng yên tới khi vỏ vỡ)
				var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_property(_model, "rotation:x", 0.42, 0.6)
				tw.parallel().tween_property(_model, "position", Vector3(0, -1.3, -0.9), 0.6)
		State.SHIELD:
			_shield_update(delta)
		State.STUN:
			if _t >= stun_time[mini(shield_index, stun_time.size() - 1)]:
				_model.rotation = Vector3.ZERO
				_model.position = Vector3.ZERO
				_rig.scale = Vector3.ONE
				shield_index = -1
				_far_t = 0.0
				_leap_cd = 2.0
				_atk_cd = 0.6
				_set_state(State.CHASE)
	var airborne := (state == State.LEAP and _t >= leap_windup / sp) or (state == State.ROAR and _hop and _t < HOP_TIME)
	if not airborne:
		move_and_slide()


func _enraged() -> bool:
	return _next_th >= thresholds.size() and shield_index < 0


func _chase(delta: float) -> void:
	if _player == null:
		return
	var to := _player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	_face(to, delta)
	var spd := move_speed * (enrage_speed if _enraged() else 1.0)
	var nxt := global_position + global_basis.z * 0.6 - arena_center
	nxt.y = 0.0
	if d > claw_range + claw_lunge - 1.6 and nxt.length() < move_radius:
		velocity = global_basis.z * spd
		var aspd := spd / walk_anim_ref
		_play("Walk", aspd)
		_footsteps(delta, aspd)
	else:
		_play("Idle")
	# Foxy đứng xa quá lâu → nhảy tới đập (không để thả diều mãi)
	_leap_cd -= delta
	_far_t = _far_t + delta if d > leap_min_dist else 0.0
	if _far_t >= leap_far_time and _leap_cd <= 0.0 and _atk_cd <= 0.0:
		_start_leap()
		return
	if _atk_cd > 0.0:
		return
	var facing := rad_to_deg(global_basis.z.angle_to(to.normalized())) if d > 0.1 else 0.0
	if d < claw_range + claw_lunge - 0.4 and facing < 45.0:
		_start_claw()
	elif _root_cd <= 0.0 and d > 2.5:
		_start_root(2 if _enraged() else 1)


func _face(to: Vector3, delta: float) -> void:
	if to.length_squared() < 0.01:
		return
	var want := atan2(to.x, to.z)
	rotation.y = rotate_toward(rotation.y, want, turn_speed * delta)


# ---- Cào

func _start_claw(combo := false) -> void:
	_set_state(State.CLAW)
	_hit_done = false
	_combo = combo
	_windup_mult = combo_windup_scale if combo else 1.0
	var sp := enrage_speed if _enraged() else 1.0
	if combo:
		# nhát 2: xoay theo Foxy (tối đa combo_turn độ), phát clip từ giữa để tay vung tới sớm hơn
		if _player:
			var to := _player.global_position - global_position
			to.y = 0.0
			if to.length_squared() > 0.01:
				var want := atan2(to.x, to.z)
				var diff := wrapf(want - rotation.y, -PI, PI)
				rotation.y += clampf(diff, -deg_to_rad(combo_turn), deg_to_rad(combo_turn))
		_play("Attack_Claw", sp)
		if _anim:
			_anim.seek(claw_windup * (1.0 - combo_windup_scale), true)
	else:
		_play("Attack_Claw", sp)
	# lấy đà: co người lại rồi bung ra đúng lúc vung
	var wt := claw_windup * _windup_mult / sp
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(1.07, 0.92, 1.07), wt * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rig, "scale", Vector3(0.95, 1.07, 0.95), wt * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_rig, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# hình quạt cố định trên đất (không trôi theo cú nhào): phủ đúng vùng tay vung tới sau khi nhào
	_cone = _sector_mesh(claw_range + claw_lunge, claw_half_angle, Color(1.0, 0.15, 0.1, 0.35))
	_cone.top_level = true
	add_child(_cone)
	_cone.global_transform = Transform3D(global_basis, global_position + Vector3(0, 0.06, 0))


func _claw_update(sp: float) -> void:
	var wt := claw_windup * _windup_mult / sp
	if not _hit_done:
		if _cone:
			var k := clampf(_t / wt, 0.0, 1.0)
			(_cone.material_override as StandardMaterial3D).albedo_color.a = 0.2 + 0.4 * k
		# nhào tới trong 45% cuối của lúc vung tay
		var ahead := global_position + global_basis.z * 0.5 - arena_center
		ahead.y = 0.0
		if _t >= wt * 0.55 and ahead.length() < move_radius + 1.0:
			velocity = global_basis.z * (claw_lunge / (wt * 0.45))
		if _t >= wt:
			_hit_done = true
			if _cone:
				_cone.queue_free()
				_cone = null
			# chạm: đứng hình ngắn, rung, sóng bụi chỗ tay đập
			_want_combo = not _combo and _rng.randf() < combo_chance[1 if _enraged() else 0]
			_hitstop(0.07)
			_shake(0.18)
			var hand := global_position + global_basis.z * (claw_range * 0.8)
			Sfx.play_3d(&"hammer_swing", hand, 0.5, 0.06, 0.78)
			_dust_ring(hand, 3.2, 0.35)
			_dust_puff(hand, 14)
			if _player:
				var to := _player.global_position - global_position
				if absf(to.y) < 2.2:
					to.y = 0.0
					if to.length() <= claw_range and rad_to_deg(global_basis.z.angle_to(to.normalized())) <= claw_half_angle:
						_hurt_player(claw_damage)
	elif _want_combo and _t >= wt + 0.5 and _player \
			and _player.global_position.distance_to(global_position) < claw_range + claw_lunge + 1.5:
		_start_claw(true)
	elif _t >= (_clip_len("Attack_Claw") - (claw_windup * (1.0 - _windup_mult))) / sp + 0.1:
		_atk_cd = attack_gap
		if _enraged() and _rng.randf() < 0.5:
			_start_root(2)
		else:
			_set_state(State.CHASE)


# ---- Nhảy đập (áp sát khi Foxy đứng xa)

func _start_leap() -> void:
	_set_state(State.LEAP)
	_hit_done = false
	_far_t = 0.0
	_leap_cd = leap_cooldown * (0.7 if _enraged() else 1.0)
	_leap_from = global_position
	var to := _player.global_position - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.1 else global_basis.z
	# rơi sát trước mặt Foxy (thân boss không đè lên Foxy), giữ trong sàn đấu
	var tgt := _player.global_position - dir * 2.8
	var off := tgt - arena_center
	off.y = 0.0
	if off.length() > move_radius:
		off = off.normalized() * move_radius
	_leap_to = Vector3(arena_center.x + off.x, global_position.y, arena_center.z + off.z)
	rotation.y = atan2(dir.x, dir.z)
	_leap_ring = _ring_mesh(leap_radius, Color(1.0, 0.15, 0.1, 0.25))
	_fx.add_child(_leap_ring)
	_leap_ring.global_position = _leap_to + Vector3.UP * 0.07
	_play("Idle", 0.4)
	# ngồi thụp lấy đà
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(1.12, 0.8, 1.12), leap_windup).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dust_puff(global_position, 8)


func _leap_update(sp: float) -> void:
	var wt := leap_windup / sp
	var at := leap_air / sp
	velocity = Vector3.ZERO
	if _t < wt:
		if _leap_ring:
			(_leap_ring.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.35 * (_t / wt)
		return
	if _t < wt + at:
		if _rig.scale.y < 0.9:
			var tw := _rig.create_tween()
			tw.tween_property(_rig, "scale", Vector3(0.9, 1.15, 0.9), 0.12)
			if _anim:
				_anim.speed_scale = 0.0
		var k := (_t - wt) / at
		var p := _leap_from.lerp(_leap_to, k)
		p.y = _leap_from.y + sin(PI * k) * leap_height
		global_position = p
		if _leap_ring:
			(_leap_ring.material_override as StandardMaterial3D).albedo_color.a = 0.6 + 0.3 * sin(_t * 30.0)
		return
	if not _hit_done:
		_hit_done = true
		global_position = _leap_to
		if is_instance_valid(_leap_ring):
			_leap_ring.queue_free()
		_leap_ring = null
		if _anim:
			_anim.speed_scale = 1.0
		_play("Skill1_RootEruption", 1.4)
		var tw := _rig.create_tween()
		tw.tween_property(_rig, "scale", Vector3(1.15, 0.82, 1.15), 0.06)
		tw.tween_property(_rig, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_hitstop(0.08)
		_shake(0.35)
		Sfx.play_3d(&"hammer_knockup_slam", _leap_to, 1.0, 0.05, 0.78)
		_dust_ring(_leap_to, leap_radius + 1.5, 0.5)
		_dust_puff(_leap_to, 24)
		if _player:
			var q := _player.global_position - _leap_to
			if absf(q.y) < 2.2 and Vector2(q.x, q.z).length() <= leap_radius:
				_hurt_player(leap_damage)
		return
	# đáp xong đứng thở – khoảng hở để Foxy phản công
	if _t >= wt + at + leap_recover / sp:
		_atk_cd = attack_gap * 0.5
		_set_state(State.CHASE)


# ---- Rễ trồi

func _start_root(n: int) -> void:
	_set_state(State.ROOT)
	_hit_done = false
	_play("Skill1_RootEruption", enrage_speed if _enraged() else 1.0)
	cast_roots(n)


## Gọi `n` vệt rễ về phía Foxy (dùng cả lúc đang ở trạng thái đặc biệt)
func cast_roots(n: int) -> void:
	if _player == null:
		return
	var to := _player.global_position - global_position
	to.y = 0.0
	if to.length_squared() < 0.01:
		to = global_basis.z
	var base := to.normalized()
	for i in n:
		var ang := 0.0 if n == 1 else deg_to_rad(-18.0 + 36.0 * float(i) / float(n - 1))
		var dir := base.rotated(Vector3.UP, ang)
		var origin := global_position + dir * 2.3
		origin.y = global_position.y
		var lane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(root_width, 1.0)
		lane.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.65, 0.2, 1.0, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = Color(0.6, 0.2, 1.0)
		lane.material_override = mat
		_fx.add_child(lane)
		lane.global_position = origin + Vector3.UP * 0.06
		lane.rotation.y = atan2(dir.x, dir.z)
		_lanes.append({"mesh": lane, "mat": mat, "origin": origin, "dir": dir, "t": 0.0, "erupted": 0.0, "hit": false, "spikes": []})


func _root_update(sp: float) -> void:
	if _t >= maxf(root_windup / sp + 0.9, _clip_len("Skill1_RootEruption") / sp):
		_root_cd = root_cooldown
		_atk_cd = attack_gap
		_set_state(State.CHASE)


func _update_lanes(delta: float) -> void:
	var sp := enrage_speed if _enraged() else 1.0
	var wt := root_windup / sp
	for i in range(_lanes.size() - 1, -1, -1):
		var L: Dictionary = _lanes[i]
		L["t"] = float(L["t"]) + delta
		var t: float = L["t"]
		var lane: MeshInstance3D = L["mesh"]
		var dir: Vector3 = L["dir"]
		var origin: Vector3 = L["origin"]
		if t < wt:
			var g := clampf(t / (wt * 0.7), 0.0, 1.0) * root_length
			lane.scale = Vector3(1, 1, maxf(g, 0.01))
			lane.global_position = origin + dir * g * 0.5 + Vector3.UP * 0.06
			(L["mat"] as StandardMaterial3D).albedo_color.a = 0.3 + 0.3 * clampf(t / wt, 0.0, 1.0)
			continue
		# rễ đâm lên lần lượt dọc vệt (~30 m/s)
		var reach := minf((t - wt) * 30.0, root_length)
		var done: float = L["erupted"]
		if done <= 0.0 and reach > 0.0:
			Sfx.play_3d(&"hammer_shockwave", origin + dir * 3.0, 0.5, 0.07, 0.82)
		while done < reach:
			done += 1.5
			var p := origin + dir * done
			_spike(p, L)
			if not L["hit"] and _player:
				var q := _player.global_position - p
				if absf(q.y) < 2.0 and Vector2(q.x, q.z).length() < root_width * 0.5 + 0.6:
					L["hit"] = true
					_hurt_player(root_damage)
		L["erupted"] = done
		lane.visible = false
		# rễ đứng trên sân: chạm vào (không nhảy qua) thì mất máu
		if _player and done > 0.0 and t < wt + root_linger:
			var q := _player.global_position - origin
			var along := q.dot(dir)
			var side := q - dir * along
			side.y = 0.0
			var feet := _player.global_position.y - origin.y
			if along > -0.6 and along < minf(done, root_length) + 0.6 and side.length() < root_width * 0.5 + 0.45 and feet < root_clear:
				var push := side.normalized() if side.length() > 0.05 else dir.cross(Vector3.UP).normalized()
				_hurt_player(root_touch_damage, push)
		if t > wt + root_linger:
			for s in L["spikes"]:
				if is_instance_valid(s):
					var tw := (s as Node3D).create_tween()
					tw.tween_property(s, "position:y", (s as Node3D).position.y - 1.6, 0.35)
					tw.tween_callback((s as Node3D).queue_free)
			lane.queue_free()
			_lanes.remove_at(i)


func _spike(p: Vector3, L: Dictionary) -> void:
	var s := Node3D.new()
	_fx.add_child(s)
	s.global_position = p + Vector3.DOWN * 2.4
	s.rotation.y = _rng.randf() * TAU
	var mi := MeshInstance3D.new()
	mi.mesh = _root_mesh
	for k in _root_mesh.get_surface_count():
		var nm := _root_mesh.surface_get_material(k).resource_name if _root_mesh.surface_get_material(k) else ""
		if _root_mats.has(nm):
			mi.set_surface_override_material(k, _root_mats[nm])
	mi.scale = Vector3.ONE * _rng.randf_range(0.85, 1.1)
	s.add_child(mi)
	var tw := s.create_tween()
	tw.tween_property(s, "global_position:y", p.y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# đâm lên cao rồi lún bớt, nằm lại thành hàng rễ thấp (~1,1 m) – nhảy qua được
	tw.tween_property(s, "global_position:y", p.y - root_settle, 0.3).set_delay(0.3).set_trans(Tween.TRANS_SINE)
	(L["spikes"] as Array).append(s)


## Phủ vật liệu theo phong cách game lên model boss (model gốc chỉ có màu trơn): vỏ cây = texture vỏ sơn tay
## (chiếu 3 mặt theo model), rêu / lá theo bảng màu rừng, lõi ngực tím phát sáng (thực thể ngoài hành tinh);
## chuẩn bị luôn mesh + vật liệu cho rễ trồi (VFX_RootEruption.glb)
func _dress_model() -> void:
	var tex := load(BARK_TEX) as Texture2D
	var mats := {}
	mats["Bark"] = _bark_mat(tex, Color(0.82, 0.66, 0.55))
	mats["BarkDark"] = _bark_mat(tex, Color(0.46, 0.36, 0.32))
	mats["Moss"] = _bark_mat(tex, Color(0.5, 0.78, 0.38))
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.33, 0.58, 0.3)
	leaves.roughness = 0.85
	mats["Leaves"] = leaves
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.88, 0.62, 0.22)
	gold.roughness = 0.85
	mats["LeavesGold"] = gold
	var thorn := StandardMaterial3D.new()
	thorn.albedo_color = Color(0.84, 0.76, 0.64)
	thorn.roughness = 0.5
	mats["Thorn"] = thorn
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(0.8, 0.35, 1.0)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(0.7, 0.2, 1.0)
	_core_mat.emission_energy_multiplier = 2.6
	mats["EchoGlow"] = _core_mat
	var mush := StandardMaterial3D.new()
	mush.albedo_color = Color(0.85, 0.45, 1.0)
	mush.emission_enabled = true
	mush.emission = Color(0.75, 0.25, 1.0)
	mush.emission_energy_multiplier = 1.8
	mats["MushGlow"] = mush
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(k)
			if sm and mats.has(sm.resource_name):
				mi.set_surface_override_material(k, mats[sm.resource_name])
	# rễ trồi
	var vfx := (load(ROOT_VFX) as PackedScene).instantiate()
	var rm := vfx.find_children("*", "MeshInstance3D", true, false)
	if rm.size() > 0:
		# bỏ mảng đá xám ở chân cụm rễ (surface "Stone") – chỉ giữ rễ
		var src := (rm[0] as MeshInstance3D).mesh
		var am := ArrayMesh.new()
		for k in src.get_surface_count():
			var sm := src.surface_get_material(k)
			if sm and sm.resource_name == "Stone":
				continue
			am.add_surface_from_arrays(src.surface_get_primitive_type(k), src.surface_get_arrays(k))
			am.surface_set_material(am.get_surface_count() - 1, sm)
		_root_mesh = am
	vfx.free()
	var tip := StandardMaterial3D.new()
	tip.albedo_color = Color(0.75, 0.35, 0.95)
	tip.emission_enabled = true
	tip.emission = Color(0.6, 0.2, 1.0)
	tip.emission_energy_multiplier = 1.4
	_root_mats = {"Bark": mats["Bark"], "Moss": mats["Moss"], "Thorn": tip}


func _bark_mat(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.8
	m.roughness = 0.9
	return m


# ---- Trạng thái đặc biệt: gầm → vỏ sáng + 3 hoa bắn hạt

func _enter_shield(idx: int) -> void:
	shield_index = idx
	_clear_lanes()
	if _cone:
		_cone.queue_free()
		_cone = null
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_rig.scale = Vector3.ONE
	if is_instance_valid(_leap_ring):
		_leap_ring.queue_free()
	_leap_ring = null
	if _anim:
		_anim.speed_scale = 1.0
	_set_state(State.ROAR)
	_set_tint_shield(true)
	_spawn_flowers(idx)
	# nhảy lùi về chỗ đứng ban đầu (giữa sàn, xa mép / cổng) rồi mới gầm + khoác vỏ
	var to_home := _home - global_position
	to_home.y = 0.0
	_hop = to_home.length() > 1.0
	if _hop:
		_leap_from = global_position
		_leap_to = Vector3(_home.x, global_position.y, _home.z)
		_play("Idle", 0.4)
		var tw := _rig.create_tween()
		tw.tween_property(_rig, "scale", Vector3(0.92, 1.1, 0.92), 0.12)
	else:
		_roar_start()
	shield_started.emit(idx)
	get_tree().call_group("hud", "set_boss_shield", true)
	get_tree().call_group("hud", "flash_message", "Elderroot khoác vỏ cứng – chém đứt 3 bông hoa!", 2.6)
	if _flowers.size() > 0:
		var c := Vector3.ZERO
		for f in _flowers:
			c += f.global_position
		CameraFocus.show(self, c / _flowers.size() + Vector3.UP * 1.5, 0.9)


func _roar_start() -> void:
	_play("Skill3_EchoRoar")
	Sfx.play_3d(&"boss_roar", global_position, 1.0, 0.04)
	_shake(0.25)
	_shell_on()


## Vỏ khiên là vật cản thật với Foxy: đứng trong bán kính vỏ (đang nở dần) thì bị đẩy ra mép ngoài
func _shell_push() -> void:
	if _shell == null or _player == null or not is_instance_valid(_player):
		return
	var r := shell_radius * _shell.scale.x + 0.45
	var q := _player.global_position - global_position
	q.y = 0.0
	if absf(_player.global_position.y - global_position.y) > 5.0 or q.length() >= r:
		return
	var out := q.normalized() if q.length() > 0.05 else (arena_center - global_position).normalized()
	if out.length_squared() < 0.01:
		out = Vector3.BACK
	var np := global_position + out * r
	_player.global_position = Vector3(np.x, _player.global_position.y, np.z)


func _spawn_flowers(idx: int) -> void:
	_clear_flowers()
	for p in flower_points:
		var f := BossSeedFlower.new()
		f.hits = flower_hits[mini(idx, flower_hits.size() - 1)]
		f.closing = idx >= 1
		f.sealed = true   # khép nụ, chém không đứt tới loạt hạt đầu tiên
		get_parent().add_child(f)
		f.global_position = p
		f.cut.connect(_on_flower_cut)
		_flowers.append(f)


func _on_flower_cut(_f: Node3D) -> void:
	var alive := 0
	for f in _flowers:
		if is_instance_valid(f) and not bool(f.get("dead")):
			alive += 1
	_shake(0.1)
	if alive == 0 and state in [State.SHIELD, State.ROAR]:
		Sfx.play_3d(&"armor_break", global_position, 1.0, 0.04)
		_break_shield()


func _shield_update(delta: float) -> void:
	_seed_t -= delta
	if _seed_t <= 0.0:
		_seed_t = seed_interval[mini(shield_index, seed_interval.size() - 1)]
		_volley()
	_update_shell(delta)
	if shield_index >= 1:
		_shield_root_t -= delta
		if _shield_root_t <= 0.0:
			_shield_root_t = shield_root_every
			_play("Skill1_RootEruption")
			cast_roots(1)


func _volley() -> void:
	var idx := mini(shield_index, seed_count.size() - 1)
	var n := seed_count[idx]
	var aimed := seed_targeted[idx]
	var warn := seed_warn[idx]
	var alive: Array[Node3D] = []
	for f in _flowers:
		if is_instance_valid(f) and not bool(f.get("dead")):
			alive.append(f)
			f.call("shoot", shield_index >= 1)
	if alive.is_empty():
		return
	var spots: Array[Vector3] = []
	for i in n:
		var p: Vector3
		if i < aimed and _player:
			p = _player.global_position
			if i > 0:
				p += Vector3(_rng.randf_range(-3.5, 3.5), 0, _rng.randf_range(-3.5, 3.5))
		else:
			p = _random_floor_point(spots)
		p.y = arena_center.y
		spots.append(p)
		var s := SeedStrike.new()
		s.warn = warn
		s.radius = seed_radius
		s.damage = seed_damage[idx]
		s.sprout = shield_index >= 1
		s.seeds = seeds_per_zone[mini(idx, seeds_per_zone.size() - 1)]
		s.boss = self
		_fx.add_child(s)
		s.global_position = p
	_play("Skill2_ThornBarrage")


func _random_floor_point(avoid: Array[Vector3]) -> Vector3:
	for k in 12:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * arena_radius
		var p := arena_center + Vector3(cos(a) * r, 0, sin(a) * r)
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 3.0:
			continue
		var ok := true
		for q in avoid:
			if p.distance_to(q) < seed_radius * 1.6:
				ok = false
				break
		if ok:
			return p
	return arena_center + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))


# ---- Vỏ miễn nhiễm: vòm sáng bao quanh boss + dây năng lượng nối 3 hoa vào lõi ngực + vòng ấn dưới đất

var _shell: Node3D
var _shell_mat: StandardMaterial3D
var _tethers: Array = []   # [flower, MeshInstance3D]


func _core_pos() -> Vector3:
	return global_position + Vector3.UP * 3.6 + global_basis.z * 0.6


func _shell_on() -> void:
	_shell_clear()
	_shell = Node3D.new()
	_shell.name = "Shell"
	add_child(_shell)
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = Color(0.55, 0.9, 1.0, 0.16)
	_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shell_mat.emission_enabled = true
	_shell_mat.emission = Color(0.4, 0.85, 1.0)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 4.6
	sm.height = 7.6
	sm.radial_segments = 20
	sm.rings = 10
	dome.mesh = sm
	dome.material_override = _shell_mat
	dome.position.y = 2.6
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.add_child(dome)
	# lưới lục giác mờ: vài vòng sáng quấn quanh vòm
	var line := StandardMaterial3D.new()
	line.albedo_color = Color(0.6, 0.95, 1.0, 0.55)
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.emission_enabled = true
	line.emission = Color(0.5, 0.9, 1.0)
	for i in 3:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 4.45 - i * 0.6
		tm.outer_radius = 4.55 - i * 0.6
		tm.rings = 32
		r.mesh = tm
		r.material_override = line
		r.position.y = 0.3 + i * 2.4
		r.scale = Vector3(1, 0.4, 1)
		_shell.add_child(r)
	# vòng ấn dưới đất
	var g := MeshInstance3D.new()
	var gt := TorusMesh.new()
	gt.inner_radius = 4.9
	gt.outer_radius = 5.25
	gt.rings = 40
	g.mesh = gt
	g.material_override = line
	g.position.y = 0.05
	g.scale = Vector3(1, 0.08, 1)
	_shell.add_child(g)
	_shell.scale = Vector3.ONE * 0.2
	create_tween().tween_property(_shell, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# dây năng lượng hoa → lõi
	var tm2 := StandardMaterial3D.new()
	tm2.albedo_color = Color(0.75, 0.5, 1.0, 0.7)
	tm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm2.emission_enabled = true
	tm2.emission = Color(0.65, 0.35, 1.0)
	tm2.emission_energy_multiplier = 1.6
	for f in _flowers:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 1.0
		cm.radial_segments = 6
		b.mesh = cm
		b.material_override = tm2
		b.top_level = true
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_tethers.append([f, b])


func _update_shell(_delta: float) -> void:
	if _shell == null:
		return
	_shell.rotation.y += _delta * 0.4
	if _shell_mat:
		_shell_mat.albedo_color.a = 0.13 + 0.06 * sin(Time.get_ticks_msec() * 0.005)
	var core := _core_pos()
	for i in range(_tethers.size() - 1, -1, -1):
		var f: Node3D = _tethers[i][0]
		var b: MeshInstance3D = _tethers[i][1]
		if not is_instance_valid(f) or bool(f.get("dead")):
			# dây đứt: co về phía lõi rồi tan
			if is_instance_valid(b):
				b.queue_free()
			_tethers.remove_at(i)
			continue
		var a := f.global_position + Vector3.UP * 2.9
		var d := core - a
		var w := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.012 + i)
		b.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(w, d.length(), w)), (a + core) * 0.5)


func _shell_break() -> void:
	if _shell:
		var sh := _shell
		_shell = null
		var tw := sh.create_tween()
		tw.tween_property(sh, "scale", Vector3.ONE * 1.35, 0.25)
		tw.parallel().tween_property(_shell_mat, "albedo_color:a", 0.0, 0.25)
		tw.tween_callback(sh.queue_free)
	for t in _tethers:
		if is_instance_valid(t[1]):
			(t[1] as Node).queue_free()
	_tethers.clear()


func _shell_clear() -> void:
	if _shell:
		_shell.queue_free()
		_shell = null
	for t in _tethers:
		if is_instance_valid(t[1]):
			(t[1] as Node).queue_free()
	_tethers.clear()


func _break_shield() -> void:
	var idx := shield_index
	_clear_seeds()
	_clear_lanes()
	_set_tint_shield(false)
	_shell_break()
	_set_state(State.STUN)
	_play("Hit")
	# quỵ xuống: hạ thấp, lùi người lại (không đổ người đè lên Foxy phía trước)
	var tw := create_tween()
	tw.tween_property(_model, "rotation:x", 0.12, 0.4).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(_model, "position", Vector3(0, -1.0, -0.8), 0.4)
	_spark(Color(0.5, 1.0, 0.9), 24)
	_shake(0.3)
	shield_broken.emit(idx)
	get_tree().call_group("hud", "set_boss_shield", false)
	get_tree().call_group("hud", "flash_message", "Vỏ vỡ – Elderroot quỵ xuống! Tấn công lõi!", 2.2)


func _die() -> void:
	_set_state(State.DEAD)
	_shell_clear()
	_clear_fx()
	_clear_flowers()
	remove_from_group("enemy")
	_set_tint_shield(false)
	_play("Death")
	Sfx.play_3d(&"boss_roar", global_position, 1.0, 0.04, 0.78)
	# lõi tím (thực thể ngoài hành tinh) tan → xanh lục của Lõi Sự sống
	if _core_mat:
		var tw := create_tween()
		tw.tween_property(_core_mat, "emission", Color(0.3, 1.0, 0.45), 1.5)
		tw.parallel().tween_property(_core_mat, "albedo_color", Color(0.5, 1.0, 0.6), 1.5)
	_spark(Color(0.7, 0.3, 1.0), 40)
	_shake(0.4)
	defeated.emit()
	get_tree().create_timer(2.5).timeout.connect(func() -> void: boss_active_changed.emit(false))
	# gục xong thì chìm xuống đất rồi biến mất – không chắn lối
	get_tree().create_timer(_clip_len("Death") + vanish_delay).timeout.connect(_vanish)


func _vanish() -> void:
	if not is_inside_tree():
		return
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	var ha := get_node_or_null("HurtArea3D") as Area3D
	if ha:
		ha.collision_layer = 0
	_dust_puff(global_position, 26)
	_dust_ring(global_position, 6.0, 0.8)
	_shake(0.12)
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "position:y", -9.0, vanish_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_rig, "scale", Vector3(1.1, 0.4, 1.1), vanish_time)
	tw.tween_callback(_rig.hide)
	tw.tween_callback(vanished.emit)


# ------------------------------------------------------------------ cảm giác đánh

## Bước chân: mỗi bước rung camera rất nhẹ (khi Foxy ở gần) + phụt bụi ở chân
func _footsteps(delta: float, aspd: float) -> void:
	_step_t -= delta * aspd
	if _step_t > 0.0:
		return
	_step_t = _clip_len("Walk") * 0.5
	_step_side = -_step_side
	var foot := global_position + global_basis.x * (1.2 * _step_side) + global_basis.z * 0.6
	_dust_puff(foot, 5)
	if _player and _player.global_position.distance_to(global_position) < 14.0:
		_shake(0.035)


## Đứng hình ngắn (dừng AnimationPlayer của boss)
func _hitstop(t: float) -> void:
	if _anim == null:
		return
	if _stop_t <= 0.0:
		_stop_speed = _anim.speed_scale
	_anim.speed_scale = 0.0
	_stop_t = maxf(_stop_t, t)


## Khựng khi trúng đòn: ngả nhẹ theo hướng đòn (đòn nặng ngả nhiều hơn)
func _flinch(hit_dir: Vector3, heavy: bool) -> void:
	var d := hit_dir
	d.y = 0.0
	if d.length_squared() < 0.001:
		d = -global_basis.z
	var local := global_basis.inverse() * d.normalized()
	var a := 0.09 if heavy else 0.035
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "rotation", Vector3(local.z * a, 0, -local.x * a), 0.05)
	tw.tween_property(_rig, "rotation", Vector3.ZERO, 0.25 if heavy else 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Mảnh vỏ gỗ văng theo hướng đòn
func _wood_chips(hit_dir: Vector3, n: int) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = 0.7
	var d := hit_dir
	d.y = 0.0
	p.direction = (d.normalized() if d.length_squared() > 0.001 else Vector3.BACK) + Vector3.UP * 0.8
	p.spread = 45.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -14, 0)
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var m := BoxMesh.new()
	m.size = Vector3(0.34, 0.08, 0.18)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.28, 0.17)
	m.material = mat
	p.mesh = m
	_fx.add_child(p)
	p.global_position = global_position + Vector3.UP * 3.4 - (d.normalized() if d.length_squared() > 0.001 else -global_basis.z) * 1.8
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


## Phụt bụi đất
func _dust_puff(at: Vector3, n: int) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = n
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -1.5, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var m := SphereMesh.new()
	m.radius = 0.25
	m.height = 0.5
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.47, 0.36, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	_fx.add_child(p)
	p.global_position = at + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)


## Vòng sóng bụi loang ra trên mặt đất
func _dust_ring(at: Vector3, r: float, time: float) -> void:
	if not is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.7
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.8, 0.64, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	_fx.add_child(mi)
	mi.global_position = at + Vector3.UP * 0.15
	mi.scale = Vector3(0.3, 0.2, 0.3)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(r, 0.35, r), time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, time)
	tw.tween_callback(mi.queue_free)


func _ring_mesh(r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	cm.radial_segments = 40
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	return mi


# ------------------------------------------------------------------ tiện ích

func _set_state(s: State) -> void:
	state = s
	_t = 0.0


func _play(clip: String, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _anim.current_animation == clip and clip in ["Idle", "Walk"]:
		_anim.speed_scale = speed
		return
	_anim.speed_scale = speed
	_anim.play(clip, 0.15)
	if clip in ["Idle", "Walk"]:
		var a := _anim.get_animation(clip)
		a.loop_mode = Animation.LOOP_LINEAR


func _clip_len(clip: String) -> float:
	if _anim and _anim.has_animation(clip):
		return _anim.get_animation(clip).length
	return 1.0


func _set_tint_shield(on: bool) -> void:
	_tint.set_shader_parameter("tint", Color(0.45, 0.95, 1.0, 0.3) if on else Color(1, 1, 1, 0.0))


func _hurt_player(amount: int, push := Vector3.ZERO) -> void:
	if _player == null:
		return
	var ha := _player.get_node_or_null("HurtArea3D")
	var dir := push if push.length_squared() > 0.01 else _player.global_position - global_position
	dir.y = 0.0
	if ha and ha.has_method("take_damage"):
		ha.take_damage(dir.normalized() if dir.length() > 0.01 else global_basis.z, float(amount))
	else:
		var h := _player.get_node_or_null("Health")
		if h:
			h.damage(amount, global_position)


func _shake(s: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	cam.h_offset = randf_range(-s, s)
	cam.v_offset = randf_range(-s, s)
	var tw := cam.create_tween()
	tw.tween_property(cam, "h_offset", 0.0, 0.25)
	tw.parallel().tween_property(cam, "v_offset", 0.0, 0.25)


func _spark(color: Color, n: int) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9, 0)
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	_fx.add_child(p)
	p.global_position = global_position + Vector3.UP * 4.6 + global_basis.z * 1.3
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _sector_mesh(r: float, half_deg: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for i in n:
		var a0 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i) / n)
		var a1 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i + 1) / n)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)) * r)
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)) * r)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi


func _clear_lanes() -> void:
	for L in _lanes:
		if is_instance_valid(L["mesh"]):
			(L["mesh"] as Node).queue_free()
		for s in L["spikes"]:
			if is_instance_valid(s):
				(s as Node).queue_free()
	_lanes.clear()


func _clear_seeds() -> void:
	for c in _fx.get_children():
		if c is SeedStrike:
			c.queue_free()


func _clear_fx() -> void:
	_clear_lanes()
	_clear_seeds()
	if _cone:
		_cone.queue_free()
		_cone = null
	if is_instance_valid(_leap_ring):
		_leap_ring.queue_free()
	_leap_ring = null


func _clear_flowers() -> void:
	for f in _flowers:
		if is_instance_valid(f):
			f.queue_free()
	_flowers.clear()


func flowers() -> Array[Node3D]:
	return _flowers


## Một vùng hạt rơi: vòng báo bán kính `radius` trên đất (viền + lõi đầy dần) + `seeds` hạt rơi từ trên cao xuống
## các điểm trong vùng gần như cùng lúc (lệch ≤ 0,12 s), hạt đầu chạm đất đúng lúc hết `warn`. Foxy trong vùng lúc
## đó → `damage`. `sprout` (mốc 30%) → 2 mầm gai 3 s làm chậm chỗ hạt rơi.
class SeedStrike extends Node3D:
	var warn := 1.2
	var radius := 2.8
	var damage := 10
	var sprout := false
	var seeds := 3
	var boss: Node
	var _t := 0.0
	var _fill: MeshInstance3D
	var _seed_nodes: Array[Node3D] = []
	var _offsets: Array[Vector3] = []
	var _delays: Array[float] = []
	var _landed := 0
	var _hit_done := false
	const DROP := 14.0

	func _ready() -> void:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = radius - 0.14
		tm.outer_radius = radius
		tm.rings = 32
		ring.mesh = tm
		ring.scale = Vector3(1, 0.15, 1)
		ring.position.y = 0.06
		ring.material_override = _mat(Color(1.0, 0.45, 0.15, 0.9))
		add_child(ring)
		_fill = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.02
		cm.radial_segments = 32
		_fill.mesh = cm
		_fill.material_override = _mat(Color(1.0, 0.35, 0.1, 0.3))
		_fill.position.y = 0.05
		_fill.scale = Vector3(0.05, 1, 0.05)
		add_child(_fill)
		# nhiều hạt rơi gần như cùng lúc ở các điểm khác nhau trong vùng
		for i in seeds:
			var off := Vector3.ZERO
			if i > 0:
				var a := TAU * float(i) / float(seeds - 1) + randf_range(-0.4, 0.4)
				off = Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.4, 0.75)
			var sd := SeedFlowerModel.seed_node(1.3)
			sd.position = off + Vector3.UP * DROP
			sd.rotation.y = randf() * TAU
			add_child(sd)
			_seed_nodes.append(sd)
			_offsets.append(off)
			_delays.append(0.0 if i == 0 else randf_range(0.0, 0.12))

	func _mat(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		return m

	func _process(delta: float) -> void:
		_t += delta
		_fill.scale = Vector3.ONE * clampf(_t / warn, 0.05, 1.0)
		_fill.scale.y = 1.0
		_check_hit()
		for i in _seed_nodes.size():
			var sd := _seed_nodes[i]
			if not sd.visible:
				continue
			var k := clampf((_t - _delays[i]) / warn, 0.0, 1.0)
			sd.position.y = DROP * (1.0 - k * k)
			if k >= 1.0:
				sd.visible = false
				_landed += 1
				_burst(_offsets[i])
				_fill.visible = false
				if sprout and i < 2:
					var sp := ThornSprout.new()
					get_parent().add_child(sp)
					sp.global_position = global_position + _offsets[i]
		if _landed >= _seed_nodes.size():
			set_process(false)
			var tw := create_tween()
			tw.tween_interval(0.35)
			tw.tween_callback(queue_free)

	## Hạt trúng Foxy khi loạt hạt rơi QUA thân Foxy (không chỉ lúc chạm đất): Foxy trong vùng, đáy loạt hạt đang
	## ở giữa chân − 0,5 m và đầu (chân + `BODY_H`) – đứng dưới đất thì trúng lúc hạt sắp chạm đất, nhảy lên thì trúng
	## sớm hơn (hạt đập vào người trên không)
	const BODY_H := 1.4

	func _check_hit() -> void:
		if _hit_done or boss == null or not is_instance_valid(boss):
			return
		var pl: Variant = boss.get("_player")
		if not (pl is Node3D) or not is_instance_valid(pl):
			return
		var front := INF
		for sd in _seed_nodes:
			if sd.visible:
				front = minf(front, sd.position.y)
		if front == INF:
			return
		var q: Vector3 = (pl as Node3D).global_position - global_position
		var feet := q.y
		if Vector2(q.x, q.z).length() <= radius and front <= feet + BODY_H and front >= feet - 0.5:
			_hit_done = true
			boss.call("_hurt_player", damage, Vector3(q.x, 0, q.z))

	func _burst(at: Vector3) -> void:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 18
		p.lifetime = 0.5
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 5.0
		var m := SphereMesh.new()
		m.radius = 0.08
		m.height = 0.16
		m.material = _mat(Color(1.0, 0.7, 0.3, 1.0))
		p.mesh = m
		p.position = at + Vector3(0, 0.2, 0)
		add_child(p)
		p.emitting = true


## Mầm gai (mốc 30%): mọc ở chỗ hạt rơi, 3 s; Foxy đứng trong bán kính 1,4 m bị chậm 50%
class ThornSprout extends Node3D:
	var life := 3.0
	var radius := 1.4
	var _t := 0.0

	func _ready() -> void:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.5, 0.2)
		var tip := StandardMaterial3D.new()
		tip.albedo_color = Color(0.7, 0.3, 0.9)
		tip.emission_enabled = true
		tip.emission = Color(0.6, 0.2, 0.9)
		for i in 7:
			var c := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.12
			cm.height = 0.7
			cm.radial_segments = 5
			c.mesh = cm
			c.material_override = tip if i % 2 == 0 else mat
			var a := TAU * i / 7.0
			c.position = Vector3(cos(a) * 0.8, 0.35, sin(a) * 0.8) * (0.5 + 0.5 * float(i % 3) / 2.0)
			c.rotation = Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4)
			add_child(c)
		scale = Vector3.ONE * 0.05
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)

	func _process(delta: float) -> void:
		_t += delta
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and p.has_method("apply_player_slow"):
			var q := p.global_position - global_position
			if absf(q.y) < 1.5 and Vector2(q.x, q.z).length() < radius:
				p.call("apply_player_slow", 0.5, 0.25)
		if _t >= life:
			set_process(false)
			var tw := create_tween()
			tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25)
			tw.tween_callback(queue_free)
