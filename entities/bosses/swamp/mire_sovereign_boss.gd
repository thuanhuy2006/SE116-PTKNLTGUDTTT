class_name MireSovereignBoss
extends CharacterBody3D

## Boss Đầm lầy – VUA ĐẦM LẦY (cá sấu hai chân khổng lồ), màn `levels/swamp/swamp_boss.tscn`. Model
## `Swamp_Gator_Boss.glb` (tools/blender/build_swamp_gator.py; clip Idle, Run, Lunge, Pounce, Grab, Stuck, Roar, Spit, Swim,
## Climb, Dive, Hit, Death). Điểm yếu: tuyến họng phát sáng – lộ ra khi há miệng (Gầm / Phun): trúng đạn Súng ×`gland_mult`.
## CẢNH MỞ ĐẦU (~7 s, bấm bất kỳ phím / chạm để bỏ qua) → PHA 1 "Hang Ổ" (100% → `phase2_at`), sân hang `den_center`:
##  - chạy rất nhanh áp sát; CÀO LAO 1–3 nhát (ngồi thụp lấy đà, vuốt sáng cam rồi lao tới);
##  - VỒ: đứng khựng + mắt lóe + gầm gừ, BÓNG boss lớn dần chỗ sẽ rơi → nhảy vồ. Trúng: GHÌ Foxy `grab_time` s (không
##    thoát được – Foxy không cử động, mất máu theo nhịp), cuối cùng hất văng. Trượt: mõm cắm bùn `stuck_time` s (×`stuck_mult`);
##  - thỉnh thoảng GẦM (tuyến họng lộ – Súng).
## CHUYỂN PHA (cảnh ~4 s, không sát thương): gầm, dậm sập nền hang → màn tối → Foxy rơi xuống BÈ trên sông ngầm
## (`SwampBossStage` – bè đứng yên, cảnh hai bờ trôi), camera thấp xuống (`p2_camera_tilt`).
## PHA 2 "Dòng Sông" (`phase2_at` → 1 máu), lặp: BƠI phía bắc (thân dưới nước nhận ×`swim_mult`) xen PHUN (loạt đạn bùn
## thẳng – khiên trên bè chặn) và MƯA BÙN (bắn vòng cung qua khiên, bóng báo chỗ rơi) trong `chase_time` s → TRÈO LÊN BÈ
## (vệt sóng lao tới, bám mép, trèo lên) → đánh trên sàn `deck_time` s (cào lao, quét đuôi) → LẶN xuống → lặp.
## HẾT MÁU: gục ngay (không cảnh kết liễu) – đang trên bè thì đổ nhào xuống sông, rồi chìm hẳn; Búa + Lõi Sự sống hiện trên bè.
## Rơi xuống sông (pha 2): kéo về giữa bè, mất `fall_damage` (không qua Level – không làm lại trận).

signal boss_health_changed(current: float, max_value: float)
signal boss_active_changed(active: bool)
signal defeated
signal vanished

const MODEL := "res://entities/bosses/swamp/Swamp_Gator_Boss.glb"
const QTE := preload("res://entities/bosses/forest/elderroot_boss.gd")
const ENEMY_SFX := preload("res://entities/enemies/enemy_sfx.gd")

enum State { DORMANT, INTRO, CHASE, LUNGE, POUNCE, GRAB, STUCK, ROAR, TRANSITION, SWIM, SPIT, BARRAGE, CLIMB, DECK, DIVE, FINISH, DEAD }

@export var display_name := "Vua Đầm Lầy"
@export var max_hp := 1100.0
@export var model_scale := 1.7
@export var phase2_at := 0.5
@export var stage_path: NodePath
@export_group("Pha 1")
@export var den_center := Vector3.ZERO
@export var den_radius := 20.0
@export var run_speed := 9.6
## nghỉ giữa các đòn: boss đi chậm rình quanh Foxy (giữ cách `stalk_keep` m) – khoảng thở cho người chơi
@export var stalk_speed := 2.6
@export var stalk_keep := 7.0
@export var rest_after_lunge := Vector2(1.6, 2.4)
@export var rest_after_pounce := 2.2
@export var turn_speed := 7.0
@export var lunge_range := 5.6
@export var lunge_windup := 0.75
@export var lunge_dash := 3.6
@export var lunge_damage := 12
@export var lunge_half_angle := 60.0
@export var pounce_min := 7.5
@export var pounce_max := 18.0
@export var pounce_cd := 10.0
@export var pounce_windup := 1.0
@export var pounce_air := 0.55
@export var pounce_radius := 2.6
@export var grab_time := 2.5
@export var grab_tick := 0.5
@export var grab_tick_damage := 5
@export var grab_end_damage := 10
@export var stuck_time := 2.0
@export var stuck_mult := 1.6
@export var roar_cd := 18.0
@export var gland_mult := 2.0
@export_group("Pha 2")
@export var swim_dist := 21.0
@export var swim_side := 9.0
@export var swim_mult := 0.5
@export var chase_time := 15.0
## nghỉ giữa 2 loạt phun / mưa bùn (s)
@export var p2_rest := 3.2
## nửa kích thước sàn bè (x, z) – trèo lên / đánh trên sàn trong phạm vi này
@export var raft_half := Vector2(11.0, 9.0)
@export var spit_count := 3
@export var spit_speed := 19.0
@export var spit_damage := 10
@export var arc_count := 3
@export var arc_damage := 10
@export var arc_radius := 1.8
@export var deck_time := 9.0
@export var tail_radius := 4.2
@export var tail_damage := 12
@export var fall_damage := 8
@export var p2_camera_tilt := -22.0
## Pha 2: tầm Súng ×chừng này (đạn 12 → 24 m, tự ngắm 10 → 20 m, Kameha 13 → 26 m) – boss bơi xa bè
@export var p2_gun_range_mult := 2.0
## Vô Tận bật: họng đang há là điểm yếu với MỌI vũ khí (cốt truyện: chỉ đạn Súng)
@export var gland_any_weapon := false
@export_group("Đấu trường Vô Tận")
## Cảnh xuất hiện ngắn tại sân, chuyển pha không cắt cảnh (`stage_path` = cảnh Boss của sân, có `flood()`)
@export var in_arena := false
## > 0: chỗ đánh pha 2 là đảo tròn bán kính này (0 = bè chữ nhật `raft_half`)
@export var deck_radius := 0.0
## Mặt nước cao hơn `raft_center()` chừng này
@export var water_lift := 0.0

var hp := 1100.0
var state := State.DORMANT
var phase := 1
var _t := 0.0
var _player: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _fx: Node3D
var _stage: Node
var _hit_done := false
var _atk_cd := 1.0
var _pounce_cd_t := 4.0
var _roar_cd_t := 10.0
var _lunges_left := 0
var _lunge_dir := Vector3.FORWARD
var _lunge_clip := "Lunge"
var _key_light: OmniLight3D
var _step_ph := 0.0
var _swim_sfx_t := 0.0
var _charge_sfx := false
const LUNGE_LAUNCH_F := 18.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _shadow: MeshInstance3D
var _grab_tick_t := 0.0
var _gland_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _claw_lights: Array[OmniLight3D] = []
var _intro_done := false
var _intro_id := 0
var _intro_skippable := false
var _phase_id := 0
var _chase_t := 0.0
var _p2_attack_cd := 1.5
var _p2_toggle := false
var _swim_phase := 0.0
var _deck_t := 0.0
var _deck_cd := 0.8
var _cine_cam: Camera3D
var _prev_cam: Camera3D
var _cine_look := Vector3.ZERO
var _title_layer: CanvasLayer
var _qte_layer: CanvasLayer
var _qte_wait := false
var _projectiles: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("boss")
	_rng.randomize()
	collision_layer = 4 | 8
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.6
	cap.height = 6.0
	cs.shape = cap
	cs.position.y = 3.0
	add_child(cs)
	var ha := HurtArea3D.new()
	ha.name = "HurtArea3D"
	ha.collision_layer = 16
	ha.collision_mask = 0
	ha.monitoring = false
	var hcs := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 2.2
	hcap.height = 6.4
	hcs.shape = hcap
	hcs.position.y = 3.2
	ha.add_child(hcs)
	add_child(ha)
	ha.hurt.connect(func(dir: Vector3, dmg: float) -> void: take_hit(dmg, dir))
	_model = (load(MODEL) as PackedScene).instantiate() as Node3D
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip in ["Idle", "Run", "Walk", "Swim", "Grab", "Stuck"]:
		if _anim and _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# vật liệu phát sáng riêng (tuyến họng, mắt) – nhân bản để chỉnh độ sáng theo trạng thái
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for k in m3.mesh.get_surface_count():
			var sm := m3.mesh.surface_get_material(k) as StandardMaterial3D
			if sm == null:
				continue
			if sm.resource_name == "Gland":
				_gland_mat = sm.duplicate() as StandardMaterial3D
				m3.set_surface_override_material(k, _gland_mat)
			elif sm.resource_name == "Eye":
				_eye_mat = sm.duplicate() as StandardMaterial3D
				m3.set_surface_override_material(k, _eye_mat)
	_setup_claw_glow()
	# đèn chiếu riêng cho boss ở pha 2 (sông ngầm tối – giữ hình boss dễ đọc trên nền nước)
	_key_light = OmniLight3D.new()
	_key_light.light_color = Color(1.0, 0.85, 0.65)
	_key_light.light_energy = 0.0
	_key_light.omni_range = 14.0
	_key_light.position = Vector3(0, 6.0, 5.0)
	add_child(_key_light)
	_fx = Node3D.new()
	_fx.name = "FX"
	_fx.top_level = true
	add_child(_fx)
	hp = max_hp
	_model.visible = false
	_stage = get_node_or_null(stage_path)
	_set_gland(0.0)


# ------------------------------------------------------------------ API (BossArena / HUD)

func is_dead() -> bool:
	return state == State.DEAD


func body_radius() -> float:
	return 2.2


func hp_ratio() -> float:
	return hp / max_hp


func handles_intro_camera() -> bool:
	return true


func is_invulnerable() -> bool:
	return state in [State.DORMANT, State.INTRO, State.TRANSITION, State.CLIMB, State.DIVE, State.FINISH, State.DEAD]


func start_fight() -> void:
	if state != State.DORMANT:
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D
	add_to_group("enemy")
	boss_active_changed.emit(true)
	boss_health_changed.emit(hp, max_hp)
	get_tree().call_group("hud", "set_boss_title", display_name)
	get_tree().call_group("hud", "set_boss_stages", phase, 2)
	if in_arena:
		_arena_intro()
	elif not _intro_done:
		_intro_done = true
		_play_intro()
	else:
		_model.visible = true
		_short_roar()


## Foxy chết giữa trận (Level về Menu – dự phòng nếu được gọi): dọn sân, chờ vào lại
func reset_for_retry() -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	_phase_id += 1
	_intro_id += 1
	_release_player()
	_clear_fx()
	_cine_end()
	hp = max_hp * phase2_at if phase >= 2 else max_hp
	_set_state(State.DORMANT)
	remove_from_group("enemy")
	boss_health_changed.emit(hp, max_hp)
	boss_active_changed.emit(false)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if is_invulnerable():
		if state != State.DORMANT and state != State.DEAD:
			_spark(global_position + Vector3.UP * 3.0, Color(0.8, 0.9, 1.0), 6)
			ENEMY_SFX.hit(self, true)
		return
	ENEMY_SFX.hit(self)
	var mult := 1.0
	var gun := gland_any_weapon or (_player != null and StringName(_player.get("current_weapon")) == &"Gun")
	var mouth := state in [State.ROAR, State.SPIT, State.BARRAGE] and _t > 0.25
	if state == State.STUCK:
		mult = stuck_mult
	if state in [State.SWIM, State.SPIT, State.BARRAGE] and not (mouth and gun):
		mult = swim_mult
	if mouth and gun:
		mult = gland_mult
		_spark(_gland_pos(), Color(0.75, 1.0, 0.3), 10)
		get_tree().call_group("hud", "flash_message", "Trúng tuyến họng!", 0.6)
	var nhp := hp - amount * mult
	var p2hp := roundf(max_hp * phase2_at)
	if phase == 1 and nhp <= p2hp:
		hp = p2hp
		boss_health_changed.emit(hp, max_hp)
		_enter_phase2()
		return
	if nhp <= 0.0:
		_start_final()
		return
	hp = nhp
	boss_health_changed.emit(hp, max_hp)
	_flinch(amount * mult >= 20.0)


# ------------------------------------------------------------------ vòng xử lý

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_t += delta
	_update_projectiles(delta)
	var grounded_states := [State.CHASE, State.LUNGE, State.STUCK, State.ROAR, State.DECK, State.GRAB]
	match state:
		State.INTRO, State.TRANSITION, State.FINISH:
			_quiet_player()
		State.CHASE:
			_chase(delta)
		State.LUNGE:
			_lunge_update(delta)
		State.POUNCE:
			_pounce_update()
		State.GRAB:
			_grab_update(delta)
		State.STUCK:
			velocity = Vector3.ZERO
			_set_gland(0.0)
			if _t >= stuck_time:
				_model.rotation = Vector3.ZERO
				_atk_cd = 1.4
				_set_state(State.DECK if phase == 2 else State.CHASE)
		State.ROAR:
			velocity = Vector3.ZERO
			_set_gland(clampf(_t / 0.4, 0.0, 1.0))
			if _t >= 1.8:
				_set_gland(0.0)
				_atk_cd = 1.5
				_set_state(State.CHASE)
		State.SWIM:
			_swim_update(delta)
		State.SPIT:
			_spit_update(delta)
		State.BARRAGE:
			_barrage_update(delta)
		State.DECK:
			_deck_update(delta)
	_sfx_tick(delta)
	if phase == 2 and state != State.DEAD:
		_catch_fall()
	if state in grounded_states:
		if not is_on_floor():
			velocity.y -= 30.0 * delta
		else:
			velocity.y = 0.0
		move_and_slide()


## Tiếng bước chân (Run / Walk: 2 bước mỗi vòng clip, đúng lúc chân chạm đất) + tiếng quẫy nước khi bơi
func _sfx_tick(delta: float) -> void:
	if _anim == null or _anim.current_animation == "":
		return
	var clip := String(_anim.current_animation)
	if clip == "Run" or clip == "Walk":
		var L := _anim.current_animation_length
		var ph := fposmod(_anim.current_animation_position / maxf(L, 0.01), 1.0)
		for foot in [0.25, 0.75]:
			if (_step_ph < foot and ph >= foot) or (_step_ph > ph and (foot > _step_ph or foot <= ph)):
				var run := clip == "Run"
				var on_deck := phase == 2
				Sfx.play_3d(&"footstep_stone", global_position, 4.0 if run else 1.0, 0.08, 0.5 if run else 0.58)
				if run:
					Sfx.play_3d(&"hammer_slam", global_position, -14.0, 0.1, 1.6)
					if _player and _player.global_position.distance_to(global_position) < 12.0:
						_shake(0.05)
				if on_deck:
					Sfx.play_3d(&"plank_creak_break", global_position, -16.0, 0.1, 1.2)
				break
		_step_ph = ph
	elif clip == "Swim":
		_swim_sfx_t -= delta
		if _swim_sfx_t <= 0.0:
			_swim_sfx_t = _rng.randf_range(0.7, 1.1)
			Sfx.play_3d(&"footstep_water", global_position, 2.0, 0.1, 0.55)
	if state == State.STUCK:
		_swim_sfx_t -= delta
		if _swim_sfx_t <= 0.0:
			_swim_sfx_t = _rng.randf_range(0.5, 0.8)
			Sfx.play_3d(&"footstep_water", global_position, 3.0, 0.1, 0.45)


func _set_state(s: State) -> void:
	state = s
	_t = 0.0


func _play(clip: String, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _anim.current_animation == clip and clip in ["Idle", "Run", "Walk", "Swim", "Grab", "Stuck"]:
		_anim.speed_scale = speed
		return
	_anim.speed_scale = speed
	_anim.play(clip, 0.12)


func _clip_len(clip: String) -> float:
	return _anim.get_animation(clip).length if _anim and _anim.has_animation(clip) else 1.0


func _face(to: Vector3, delta: float, spd := -1.0) -> void:
	to.y = 0.0
	if to.length_squared() < 0.01:
		return
	rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), (turn_speed if spd < 0.0 else spd) * delta)


func _to_player() -> Vector3:
	if _player == null:
		return global_basis.z
	var to := _player.global_position - global_position
	to.y = 0.0
	return to


# ------------------------------------------------------------------ PHA 1

func _chase(delta: float) -> void:
	var to := _to_player()
	var d := to.length()
	_face(to, delta)
	_atk_cd -= delta
	_pounce_cd_t -= delta
	_roar_cd_t -= delta
	var facing := rad_to_deg(global_basis.z.angle_to(to.normalized())) if d > 0.1 else 0.0
	if _atk_cd <= 0.0:
		if _roar_cd_t <= 0.0 and d > 6.0:
			_start_roar()
			return
		if _pounce_cd_t <= 0.0 and d >= pounce_min and d <= pounce_max and phase == 1:
			_start_pounce()
			return
		if d < lunge_range and facing < 50.0:
			_start_lunge(_rng.randi_range(1, 3))
			return
	var ahead := global_position + global_basis.z * 0.6 - den_center
	ahead.y = 0.0
	var resting := _atk_cd > 0.0
	var keep := stalk_keep if resting else lunge_range - 1.2
	var spd := stalk_speed if resting else run_speed
	if d > keep and ahead.length() < den_radius - 1.0:
		velocity.x = global_basis.z.x * spd
		velocity.z = global_basis.z.z * spd
		if resting:
			_play("Walk", spd / 2.6)
		else:
			_play("Run", spd / 7.2)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_play("Idle")


func _start_lunge(n: int) -> void:
	_set_state(State.LUNGE)
	_lunges_left = n
	_hit_done = false
	velocity = Vector3.ZERO
	_lunge_clip = "Lunge"
	_charge_sfx = false
	# clip Lunge: lấy đà khung 1–18 (thu vuốt, ngồi thụp), bật khung 18, vuốt trúng khung 21, vung theo 25, đứng lại 42 –
	# tốc độ phát để khung 18 trùng lúc hết `lunge_windup`
	_play(_lunge_clip, (LUNGE_LAUNCH_F - 1.0) / 30.0 / lunge_windup)
	Sfx.play_3d(&"roar_gator", global_position, -6.0, 0.05, 1.4)


func _lunge_update(delta: float) -> void:
	var wt := lunge_windup if _lunges_left > 0 and not _hit_done else 0.0
	var k := clampf(_t / lunge_windup, 0.0, 1.0)
	if not _hit_done:
		# lấy đà: xoay theo Foxy, vuốt sáng cam dần
		_face(_to_player(), delta, turn_speed * 0.8)
		_claw_glow(k)
		velocity.x = 0.0
		velocity.z = 0.0
		if k >= 0.6 and not _charge_sfx:
			_charge_sfx = true
			Sfx.play_3d(&"hammer_charge_tier", global_position, 0.0, 0.05, 0.7)
		if _t < lunge_windup:
			return
		_charge_sfx = false
		_hit_done = true
		_claw_glow(-1.0)
		if _anim:
			_anim.speed_scale = 1.0
		_lunge_dir = global_basis.z
		_from = global_position
		Sfx.play_3d(&"hammer_swing", global_position, 3.0, 0.06, 0.75)
		ENEMY_SFX.act(self, ENEMY_SFX.BITE, 0.6, 0.0)
	# lao tới 0,2 s
	var dash_t := _t - lunge_windup
	if dash_t < 0.2:
		var ok_move := false
		if phase == 1:
			var ahead := global_position + _lunge_dir * 0.6 - den_center
			ahead.y = 0.0
			ok_move = ahead.length() < den_radius
		else:
			ok_move = _deck_can_step(_lunge_dir)
		if ok_move:
			velocity.x = _lunge_dir.x * lunge_dash / 0.2
			velocity.z = _lunge_dir.z * lunge_dash / 0.2
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		if dash_t >= 0.1 and not has_meta("lunge_hit"):
			set_meta("lunge_hit", true)
			_claw_check()
		return
	remove_meta("lunge_hit")
	velocity.x = 0.0
	velocity.z = 0.0
	if _lunges_left > 1:
		if dash_t < 0.3:
			return
		# nhát sau: đổi tay, vào thẳng tư thế thu vuốt (khung 7) – lấy đà ngắn hơn
		_lunges_left -= 1
		_t = lunge_windup * 0.4
		_hit_done = false
		_lunge_clip = "LungeL" if _lunge_clip == "Lunge" else "Lunge"
		if _anim and _anim.has_animation(_lunge_clip):
			_anim.play(_lunge_clip, 0.12)
			_anim.seek(6.0 / 30.0, true)
			_anim.speed_scale = (LUNGE_LAUNCH_F - 7.0) / 30.0 / (lunge_windup * 0.6)
		return
	if dash_t < 0.6:   # vung theo + đứng lại (khung 23 → 41)
		return
	_lunges_left = 0
	_atk_cd = _rng.randf_range(rest_after_lunge.x, rest_after_lunge.y)
	if phase == 2:
		_deck_cd = _atk_cd
	_set_state(State.DECK if phase == 2 else State.CHASE)


func _claw_check() -> void:
	_shake(0.15)
	_dust(global_position + global_basis.z * 3.0, 10)
	if _player == null:
		return
	var to := _player.global_position - global_position
	if absf(to.y) > 2.5:
		return
	to.y = 0.0
	if to.length() <= lunge_range * 0.75 and rad_to_deg(global_basis.z.angle_to(to.normalized())) <= lunge_half_angle:
		_hurt_player(lunge_damage)
		Sfx.play_3d(&"object_cut", _player.global_position, 3.0, 0.08, 0.75)


func _start_pounce() -> void:
	_set_state(State.POUNCE)
	_hit_done = false
	velocity = Vector3.ZERO
	_pounce_cd_t = pounce_cd
	_charge_sfx = false
	_from = global_position
	_play("Pounce", 0.75)
	if _anim:
		_anim.speed_scale = 0.75
	# đứng khựng, mắt lóe, gầm gừ
	if _eye_mat:
		var tw := create_tween()
		tw.tween_property(_eye_mat, "emission_energy_multiplier", 6.0, 0.15)
		tw.tween_property(_eye_mat, "emission_energy_multiplier", 1.6, 0.5)
	Sfx.play_3d(&"roar_gator", global_position, -6.0, 0.03, 1.4)
	_shadow = _shadow_disc(3.2)
	_fx.add_child(_shadow)
	_update_pounce_target()


func _update_pounce_target() -> void:
	if _player == null:
		return
	var tgt := _player.global_position
	var off := tgt - den_center
	off.y = 0.0
	if off.length() > den_radius - 1.0:
		off = off.normalized() * (den_radius - 1.0)
	_to = Vector3(den_center.x + off.x, global_position.y, den_center.z + off.z)
	if _shadow:
		_shadow.global_position = _to + Vector3.UP * 0.12


func _pounce_update() -> void:
	velocity = Vector3.ZERO
	if _t < pounce_windup:
		# bám theo Foxy tới 0,15 s cuối rồi khóa
		if _t < pounce_windup - 0.15:
			_update_pounce_target()
			_face(_to - global_position, get_physics_process_delta_time())
		_shadow_set(_shadow, 0.3 + 0.15 * _t / pounce_windup, 0.4 + 0.2 * _t / pounce_windup)
		return
	var k := (_t - pounce_windup) / pounce_air
	if not _charge_sfx:
		_charge_sfx = true
		Sfx.play_3d(&"jump", global_position, 6.0, 0.05, 0.45)
		Sfx.play_3d(&"fan_swing", global_position, 2.0, 0.05, 0.5)
	if k < 1.0:
		var p := _from.lerp(_to, k)
		p.y = _from.y + sin(PI * k) * 4.5
		global_position = p
		_shadow_set(_shadow, lerpf(0.45, 1.0, k * k), lerpf(0.6, 0.95, k))
		return
	if _hit_done:
		return
	_hit_done = true
	_charge_sfx = false
	global_position = _to
	_free_shadow()
	_shake(0.35)
	_zoom_punch()
	_dust(_to, 24)
	Sfx.play_3d(&"hammer_knockup_slam", _to, 1.0, 0.05, 0.8)
	var q := _player.global_position - _to if _player else Vector3(99, 0, 0)
	if _player and absf(q.y) < 2.2 and Vector2(q.x, q.z).length() <= pounce_radius:
		_start_grab()
	else:
		_set_state(State.STUCK)
		_play("Stuck")
		Sfx.play_3d(&"footstep_water", _to, 6.0, 0.05, 0.4)
		Sfx.play_3d(&"roar_gator", _to, -8.0, 0.05, 1.45)
		_dust(_to + global_basis.z * 2.0, 16)
		get_tree().call_group("hud", "flash_message", "Mõm nó cắm xuống bùn – đánh đi!", 1.6)


func _start_grab() -> void:
	_set_state(State.GRAB)
	Sfx.play_3d(&"armor_break", global_position, 2.0, 0.05, 0.7)
	Sfx.play_3d(&"roar_gator", global_position, -5.0, 0.05, 1.3)
	_grab_tick_t = 0.0
	_play("Grab")
	if _player:
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)
		var to := _player.global_position - global_position
		to.y = 0.0
		if to.length() > 0.1:
			rotation.y = atan2(to.x, to.z)
	get_tree().call_group("hud", "flash_message", "Foxy bị ghì chặt!", 1.4)


func _grab_update(delta: float) -> void:
	velocity = Vector3.ZERO
	if _player:
		# Foxy kẹt dưới móng: đứng yên trước mặt boss
		var pin := global_position + global_basis.z * 2.4
		_player.global_position = Vector3(pin.x, _player.global_position.y, pin.z)
		_player.set("velocity", Vector3.ZERO)
	_grab_tick_t -= delta
	if _grab_tick_t <= 0.0 and _t < grab_time:
		_grab_tick_t = grab_tick
		var h := _player.get_node_or_null("Health") if _player else null
		if h and h.has_method("drain"):
			h.call("drain", grab_tick_damage)
		_shake(0.1)
		Sfx.play_3d(&"object_cut", global_position, -2.0, 0.1, 0.7)
	if _t >= grab_time:
		_release_player()
		_hurt_player(grab_end_damage, global_basis.z)
		_atk_cd = rest_after_pounce
		_set_state(State.CHASE)


func _release_player() -> void:
	if _player and is_instance_valid(_player) and state == State.GRAB:
		_player.set("cinematic_lock", false)


func _start_roar() -> void:
	_set_state(State.ROAR)
	velocity = Vector3.ZERO
	_roar_cd_t = roar_cd
	_play("Roar")
	Sfx.play_3d(&"roar_gator", global_position, 0.0, 0.04, 1.0)
	_shake(0.25)


# ------------------------------------------------------------------ CHUYỂN PHA

func _enter_phase2() -> void:
	_phase_id += 1
	var my := _phase_id
	_release_player()
	_clear_fx()
	_claw_glow(-1.0)
	_set_state(State.TRANSITION)
	phase = 2
	velocity = Vector3.ZERO
	get_tree().call_group("hud", "set_boss_stages", 2, 2)
	if in_arena:
		_arena_phase2(my)
		return
	_cine_begin()
	if _player:
		_player.set("no_fall_damage", int(_player.get("no_fall_damage")) + 1)
	var bp := global_position
	var fwd := global_basis.z
	var side := fwd.cross(Vector3.UP).normalized()
	var fox := _player.global_position if _player else bp + fwd * 8.0
	# 1) loạng choạng rồi gầm – máy quay thấp chếch trước mặt
	_play("Hit")
	_cam_set(bp + fwd * 11.0 + side * 4.0 + Vector3.UP * 1.6, bp + Vector3.UP * 4.5)
	_cam_to(bp + fwd * 9.0 + side * 2.5 + Vector3.UP * 1.2, bp + Vector3.UP * 5.0, 2.0)
	if not await _pwait(0.45, my):
		return
	_play("Roar")
	_set_gland(1.0)
	Sfx.play_3d(&"roar_gator", bp, 0.0, 0.04, 0.85)
	_shake(0.35)
	if not await _pwait(1.5, my):
		return
	_set_gland(0.0)
	# 2) nhảy vọt lên rồi giáng xuống – máy quay lùi ra cao, thấy cả boss lẫn Foxy
	var mid := (bp + fox) * 0.5
	_cam_to(mid + Vector3(0, 15.0, 15.0), mid, 0.9)
	_play("Pounce", 1.1)
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_property(self, "global_position:y", bp.y + 5.5, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", bp.y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if my != _phase_id:
		return
	_shake(0.7)
	_zoom_punch()
	_dust(bp, 36)
	Sfx.play_3d(&"hammer_knockup_slam", bp, 4.0, 0.05, 0.55)
	Sfx.play_3d(&"stone_break", bp, 2.0, 0.05, 0.6)
	# 3) vết nứt lan khắp nền → nền sập thành từng mảng từ chỗ boss ra ngoài
	if _stage and _stage.has_method("crack_floor"):
		_stage.call("crack_floor", bp)
	get_tree().call_group("hud", "flash_message", "Nền hang nứt toác!", 1.6)
	if not await _pwait(0.9, my):
		return
	var collapse_dur := 1.6
	if _stage and _stage.has_method("collapse_den"):
		collapse_dur = float(_stage.call("collapse_den", bp))
	Sfx.play_3d(&"ult_big_explosion", bp, -4.0, 0.05, 0.45)
	for i in 5:
		get_tree().create_timer(0.25 * i).timeout.connect(func() -> void: Sfx.play_3d(&"stone_break", bp, 0.0, 0.1, 0.5 + 0.05 * i))
	_shake(0.5)
	# boss rơi trước (mảng dưới chân sụp đầu tiên) – lao xuống sông phía bắc bè
	_play("Dive", 0.8)
	var water := _swim_point(0.0)
	var drop := create_tween()
	drop.tween_property(self, "global_position", Vector3(bp.x, bp.y - 4.0, bp.z), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(self, "global_position", water + Vector3(0, -1.0, 0), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_callback(func() -> void:
		if my == _phase_id:
			_splash(Vector3(water.x, _raft_center().y, water.z), 30)
			_shake(0.3))
	# máy quay nhìn từ trên xuống lòng hố đang sụp
	_cam_to(mid + Vector3(0, 19.0, 9.0), mid + Vector3(0, -6.0, 0), 1.2)
	var fox_drop := 0.35
	if _stage and _stage.has_method("drop_delay"):
		fox_drop = float(_stage.call("drop_delay", bp, fox))
	if not await _pwait(clampf(fox_drop + 0.25, 0.4, collapse_dur + 0.3), my):
		return
	# 4) mảng dưới chân Foxy sụp – Foxy rơi xuống bè, máy quay rơi theo
	var raft := _raft_center()
	var land := raft + Vector3(0, 0.6, 5.0)
	var start := _player.global_position if _player else fox
	# máy quay nhìn từ trên đầu Foxy xuống: thấy Foxy rơi giữa các mảng đá về phía bè sáng đèn bên dưới
	if _player:
		_player.set("ignore_gravity", true)
	var fall := create_tween()
	fall.tween_method(func(k: float) -> void:
		if not is_instance_valid(_player):
			return
		var p := start.lerp(land, k)
		p.y = lerpf(start.y, land.y, k * k)
		_player.global_position = p
		_player.set("velocity", Vector3(0, -20.0 * k, 0))
		if is_instance_valid(_cine_cam):
			_cine_cam.global_position = p + Vector3(0, 11.0, 2.5)
			_cine_cam.look_at(p + Vector3(0, -4.0, 0.0), Vector3.UP), 0.0, 1.0, 1.15)
	await fall.finished
	if my != _phase_id:
		return
	if _player:
		_player.set("ignore_gravity", false)
		_player.set("velocity", Vector3.ZERO)
		_player.global_position = land
	_splash(land + Vector3(0, -0.3, 0), 16)
	_shake(0.45)
	Sfx.play(&"land", 2.0, 0.03, 0.85)
	var lv := get_tree().current_scene
	if lv and "respawn_position" in lv:
		lv.set("respawn_position", land)
	if _stage and _stage.has_method("start_river"):
		_stage.call("start_river")
	_key_light.light_energy = 2.2
	# 5) bè trôi trên sông ngầm – máy quay thấp sau bè; boss trồi lên phía bắc và gầm
	_cam_set(raft + Vector3(6.0, 5.0, 19.0), raft + Vector3(0, 1.0, -6.0))
	_cam_to(raft + Vector3(0, 9.0, 17.0), raft + Vector3(0, 1.5, -10.0), 2.6)
	global_position = water + Vector3(0, -4.0, 0)
	rotation.y = 0.0
	_play("Swim")
	if not await _pwait(0.9, my):
		return
	var rise := create_tween()
	rise.tween_property(self, "global_position", water, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_splash(Vector3(water.x, raft.y, water.z), 26)
	await rise.finished
	if my != _phase_id:
		return
	_play("Spit", 0.6)
	_set_gland(1.0)
	Sfx.play_3d(&"roar_gator", water, 0.0, 0.04, 0.85)
	_shake(0.25)
	get_tree().call_group("hud", "flash_message", "Pha 2 – Dòng Sông: núp sau khiên, bắn vào họng khi nó há miệng!", 3.0)
	if not await _pwait(1.4, my):
		return
	_set_gland(0.0)
	if _player:
		if _player.has_method("set_camera_tilt"):
			_player.call("set_camera_tilt", p2_camera_tilt, 0.01)
		if _player.has_method("set_camera_zoom"):
			_player.call("set_camera_zoom", 1.4, 0.01)
		_player.set("no_fall_damage", maxi(0, int(_player.get("no_fall_damage")) - 1))
		_player.set("gun_range_mult", p2_gun_range_mult)
	_cine_end()
	_play("Swim")
	# khiên thấp ngang hông – boss to xác bước qua được, không đứng kẹt sau khiên
	for sh in get_tree().get_nodes_in_group("raft_shield"):
		if sh is PhysicsBody3D:
			add_collision_exception_with(sh)
	_chase_t = 0.0
	_p2_attack_cd = 1.5
	_set_state(State.SWIM)


## Chuyển pha trong Đấu trường (~2,5 s): gầm, nhảy ra rìa Bắc, nước dâng quanh đảo – Foxy và camera không bị giữ
func _arena_phase2(my: int) -> void:
	_play("Roar", 1.3)
	_set_gland(1.0)
	Sfx.play_3d(&"roar_gator", global_position, 0.0, 0.04, 0.85)
	_shake(0.35)
	if not await _pwait(0.7, my):
		return
	_set_gland(0.0)
	_stage.call("flood")
	get_tree().call_group("hud", "flash_message", "Nước dâng – núp sau khiên, đánh vào họng khi nó há miệng!", 3.0)
	var from := global_position
	var water := _swim_point(0.0)
	set_meta(&"below_floor", true)
	_face(water - from, 1.0, 99.0)
	_play("Pounce", 1.0)
	var leap := create_tween()
	leap.tween_method(func(k: float) -> void:
		var p := from.lerp(water, k)
		p.y = lerpf(from.y, water.y - 2.0, k) + sin(PI * k) * 5.0
		global_position = p, 0.0, 1.0, 0.95)
	await leap.finished
	if my != _phase_id:
		return
	_splash(Vector3(water.x, _water_y(), water.z), 34)
	_shake(0.45)
	Sfx.play_3d(&"hammer_knockup_slam", water, 0.0, 0.05, 0.7)
	rotation.y = 0.0
	_play("Swim")
	if _player:
		_player.set("gun_range_mult", p2_gun_range_mult)
	for sh in get_tree().get_nodes_in_group("raft_shield"):
		if sh is PhysicsBody3D:
			add_collision_exception_with(sh)
	if not await _pwait(0.7, my):
		return
	_chase_t = 0.0
	_p2_attack_cd = 1.2
	_set_state(State.SWIM)


func _pwait(sec: float, my: int) -> bool:
	await get_tree().create_timer(sec).timeout
	return my == _phase_id and is_inside_tree()


# ------------------------------------------------------------------ PHA 2

func _raft_center() -> Vector3:
	if _stage and _stage.has_method("raft_center"):
		return _stage.call("raft_center")
	return Vector3(0, 0, -220)


func _deck_center() -> Vector3:
	return _raft_center() + Vector3(0, 0.5, 0)


func _swim_point(side: float) -> Vector3:
	var c := _raft_center()
	if deck_radius > 0.0:      # đảo tròn: bơi theo vòng, lúc nào cũng cách mép như nhau
		var a := asin(clampf(side * swim_side / swim_dist, -1.0, 1.0))
		return Vector3(c.x + sin(a) * swim_dist, _water_y() - 1.5, c.z - cos(a) * swim_dist)
	return Vector3(c.x + side * swim_side, c.y - 1.5, c.z - swim_dist)


func _water_y() -> float:
	return _raft_center().y + water_lift


## Mép bắc của chỗ đánh pha 2 tại hoành độ `x`
func _north_edge(x: float) -> float:
	var c := _raft_center()
	if deck_radius > 0.0:
		return c.z - sqrt(maxf(deck_radius * deck_radius - (x - c.x) * (x - c.x), 0.0))
	return c.z - raft_half.y


func _swim_update(delta: float) -> void:
	_chase_t += delta
	_swim_phase += delta * 0.5
	var target := _swim_point(sin(_swim_phase))
	global_position = global_position.lerp(target, clampf(delta * 1.6, 0.0, 1.0))
	_face(_to_player(), delta, 3.0)
	_play("Swim")
	_set_gland(0.0)
	_p2_attack_cd -= delta
	if _chase_t >= chase_time:
		_start_climb()
		return
	if _p2_attack_cd <= 0.0:
		_p2_toggle = not _p2_toggle
		if _p2_toggle:
			_set_state(State.SPIT)
			_play("Spit", 0.8)
		else:
			_set_state(State.BARRAGE)
			_play("Spit", 0.6)
		Sfx.play_3d(&"roar_gator", global_position, -9.0, 0.05, 1.5)


func _spit_update(delta: float) -> void:
	_chase_t += delta
	_face(_to_player(), delta, 3.0)
	_set_gland(clampf(_t / 0.5, 0.0, 1.0))
	# ngóc đầu khỏi mặt nước khi phun
	global_position.y = lerpf(global_position.y, _water_y() - 0.7, clampf(delta * 3.0, 0.0, 1.0))
	if not has_meta("fired") and _t >= 0.8:
		set_meta("fired", true)
		var aim := _player.global_position if _player else _raft_center()
		for i in spit_count:
			var spread := (float(i) - (spit_count - 1) * 0.5) * 1.6
			var tgt := aim + Vector3(spread, 0, 0)
			_spawn_spit(_gland_pos() + Vector3.UP * 0.3, tgt, i * 0.12)
		Sfx.play_3d(&"enemy_spit", global_position, 2.0, 0.05, 0.7)
	if _t >= 1.6:
		remove_meta("fired")
		_set_gland(0.0)
		_p2_attack_cd = p2_rest
		_set_state(State.SWIM)


func _barrage_update(delta: float) -> void:
	_chase_t += delta
	_face(_to_player(), delta, 3.0)
	_set_gland(clampf(_t / 0.5, 0.0, 1.0))
	global_position.y = lerpf(global_position.y, _water_y() - 0.7, clampf(delta * 3.0, 0.0, 1.0))
	if not has_meta("fired") and _t >= 0.9:
		set_meta("fired", true)
		for i in arc_count:
			var p := _player.global_position if _player else _raft_center()
			if i > 0:
				p += Vector3(_rng.randf_range(-3.5, 3.5), 0, _rng.randf_range(-3.0, 3.0))
			p.y = _deck_center().y
			_spawn_mortar(_gland_pos() + Vector3.UP * 0.5, p, 0.95 + i * 0.15)
		Sfx.play_3d(&"enemy_spit", global_position, 2.0, 0.05, 0.6)
	if _t >= 1.8:
		remove_meta("fired")
		_set_gland(0.0)
		_p2_attack_cd = p2_rest + 0.4
		_set_state(State.SWIM)


func _start_climb() -> void:
	_set_state(State.CLIMB)
	_set_gland(0.0)
	var my := _phase_id
	var c := _deck_center()
	# trèo lên ở khe giữa các khiên (không kẹt vào khiên)
	var ex := c.x + (3.25 if global_position.x >= c.x else -3.25)
	var edge_z := _north_edge(ex)
	# 1) lặn sát mặt nước lao tới mép bè – chỉ thấy hàng gai lưng rẽ nước + vệt sóng
	var under := Vector3(ex, c.y - 4.2, edge_z - 3.5)
	var from := global_position
	_play("Swim", 1.6)
	var tw := create_tween()
	tw.tween_property(self, "global_position", Vector3(from.x, c.y - 3.2, from.z), 0.35)
	tw.tween_property(self, "global_position", under, 1.0).set_trans(Tween.TRANS_SINE)
	_wake_trail(from, Vector3(ex, c.y, edge_z - 2.0), 1.35)
	await tw.finished
	if my != _phase_id or state != State.CLIMB:
		return
	# 2) clip Climb (64 khung, 30 fps): chuyển động gốc trong clip đưa thân từ dưới nước lên sàn – đặt boss ở chỗ đứng cuối
	rotation.y = 0.0
	global_position = Vector3(ex, c.y, edge_z + 1.9)
	_play("Climb", 1.0)
	get_tree().call_group("hud", "flash_message", "Nó trèo lên %s – cận chiến!" % ("đảo" if in_arena else "bè"), 1.6)
	var t0 := _t
	var events := [[6.0, "burst"], [13.0, "slam"], [25.0, "haul"], [32.0, "knee"], [40.0, "step"], [50.0, "shake"]]
	var drip := _drip_on()
	for ev in events:
		var wait := float(ev[0]) / 30.0 - (_t - t0)
		if wait > 0.0 and not await _pwait(wait, my):
			_drip_off(drip)
			return
		if state != State.CLIMB:
			_drip_off(drip)
			return
		match String(ev[1]):
			"burst":
				_splash(Vector3(ex, _water_y() + 0.1, edge_z - 1.2), 34)
				Sfx.play_3d(&"water_splash", global_position, 3.0, 0.05, 0.7)
				Sfx.play_3d(&"roar_gator", global_position, -4.0, 0.05, 1.15)
			"slam":
				_shake(0.35)
				Sfx.play_3d(&"wood_break", Vector3(ex, c.y, edge_z), 2.0, 0.05, 0.6)
				_splash(Vector3(ex, c.y, edge_z - 0.5), 18)
				if _stage and _stage.has_method("tilt_raft"):
					_stage.call("tilt_raft", Vector3(-0.09, 0.0, (ex - c.x) * -0.006), 0.18)
			"haul":
				Sfx.play_3d(&"plank_creak_break", global_position, -6.0, 0.05, 0.7)
			"knee":
				_shake(0.15)
				if _stage and _stage.has_method("tilt_raft"):
					_stage.call("tilt_raft", Vector3(-0.05, 0.0, 0.0), 0.3)
			"step":
				_shake(0.2)
				if _stage and _stage.has_method("tilt_raft"):
					_stage.call("tilt_raft", Vector3.ZERO, 0.9)
			"shake":
				_splash(global_position + Vector3.UP * 4.0, 14)
	var rest := _clip_len("Climb") - (_t - t0)
	if rest > 0.0 and not await _pwait(rest, my):
		_drip_off(drip)
		return
	_drip_off(drip)
	if state != State.CLIMB:
		return
	_deck_t = 0.0
	_deck_cd = 1.2
	velocity = Vector3.ZERO
	_set_state(State.DECK)


## nước nhỏ giọt từ thân lúc vừa trèo lên
func _drip_on() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.4, 2.6, 1.0)
	p.direction = Vector3.DOWN
	p.spread = 15.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, -14, 0)
	var sm := SphereMesh.new()
	sm.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	sm.rings = 3
	sm.radius = 0.05
	sm.height = 0.14
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.8, 0.85, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	p.mesh = sm
	p.position = Vector3(0, 4.2, 0)
	add_child(p)
	return p


func _drip_off(p: CPUParticles3D) -> void:
	if not is_instance_valid(p):
		return
	p.emitting = false
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _deck_update(delta: float) -> void:
	_deck_t += delta
	var to := _to_player()
	var d := to.length()
	_face(to, delta)
	_deck_cd -= delta
	if _deck_t >= deck_time:
		_start_dive()
		return
	if _deck_cd <= 0.0:
		if d < tail_radius and _rng.randf() < 0.35:
			_tail_sweep()
			return
		if d < lunge_range:
			_start_lunge(_rng.randi_range(1, 2))
			return
	var spd := run_speed * 0.75 if _deck_cd <= 0.0 else stalk_speed
	if d > (lunge_range - 1.0 if _deck_cd <= 0.0 else stalk_keep) and _deck_can_step(global_basis.z):
		velocity.x = global_basis.z.x * spd
		velocity.z = global_basis.z.z * spd
		if _deck_cd <= 0.0:
			_play("Run", spd / 7.2)
		else:
			_play("Walk", spd / 2.6)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_play("Idle")


## Trên bè: được bước theo hướng `dir` nếu vẫn trong sàn (chừa 1 m mép) hoặc bước đó đưa boss vào gần giữa bè hơn
## (boss vừa trèo lên đứng sát mép thì vẫn tiến vào được, không đứng chờ)
func _deck_can_step(dir: Vector3) -> bool:
	var c := _deck_center()
	var now := global_position - c
	var nxt := now + dir * 0.6
	if deck_radius > 0.0:
		var r := Vector2(nxt.x, nxt.z).length()
		return r < deck_radius - 1.0 or r < Vector2(now.x, now.z).length()
	if absf(nxt.x) < raft_half.x - 1.0 and absf(nxt.z) < raft_half.y - 1.0:
		return true
	return Vector2(nxt.x, nxt.z).length() < Vector2(now.x, now.z).length()


func _tail_sweep() -> void:
	_deck_cd = 2.6
	velocity = Vector3.ZERO
	var my := _phase_id
	# báo: đuôi giơ cao (xoay lưng lại), bụi gom dưới chân
	_play("Roar", 1.4)
	_dust(global_position, 8)
	Sfx.play_3d(&"roar_gator", global_position, -6.0, 0.05, 1.4)
	var tw := create_tween()
	tw.tween_property(self, "rotation:y", rotation.y + PI * 0.35, 0.55).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if my != _phase_id or state != State.DECK:
		return
	var tw2 := create_tween()
	tw2.tween_property(self, "rotation:y", rotation.y - TAU * 0.9, 0.35)
	Sfx.play_3d(&"hammer_swing", global_position, 3.0, 0.05, 0.6)
	await get_tree().create_timer(0.15).timeout
	_shake(0.2)
	if _player and state == State.DECK:
		var q := _player.global_position - global_position
		if absf(q.y) < 2.0 and Vector2(q.x, q.z).length() <= tail_radius:
			_hurt_player(tail_damage, Vector3(q.x, 0, q.z))
			Sfx.play_3d(&"hammer_slam", _player.global_position, -2.0, 0.08, 1.1)


func _start_dive() -> void:
	_set_state(State.DIVE)
	var my := _phase_id
	var c := _deck_center()
	velocity = Vector3.ZERO
	# quay lưng về phía bắc (ra sông), bước tới mép rồi phóng chúi đầu xuống nước – clip Dive mang thân đi tới ~6 m
	_play("Walk", 1.4)
	var ex := clampf(global_position.x, c.x - 6.0, c.x + 6.0)
	var edge := Vector3(ex, c.y, _north_edge(ex) + 2.4)
	var turn := create_tween().set_parallel(true)
	turn.tween_property(self, "rotation:y", PI, 0.45).set_trans(Tween.TRANS_SINE)
	turn.tween_property(self, "global_position", edge, 0.7)
	await turn.finished
	if my != _phase_id or state != State.DIVE:
		return
	_play("Dive", 1.0)
	Sfx.play_3d(&"jump", global_position, 5.0, 0.05, 0.5)
	if not await _pwait(_clip_len("Dive") * 0.62, my):
		return
	var hit := global_position + global_basis.z * 4.5
	_splash(Vector3(hit.x, _water_y(), hit.z), 30)
	Sfx.play_3d(&"water_splash", hit, 3.0, 0.05, 0.6)
	if not await _pwait(_clip_len("Dive") * 0.38, my):
		return
	if state != State.DIVE:
		return
	global_position = Vector3(global_position.x, c.y - 4.0, c.z - raft_half.y - 6.0)
	rotation.y = 0.0
	_play("Swim")
	_chase_t = 0.0
	_p2_attack_cd = 2.5
	_set_state(State.SWIM)


## Rơi xuống sông: kéo về giữa bè, mất chút máu (không qua Level → không làm lại trận)
func _catch_fall() -> void:
	if _player == null or state == State.TRANSITION:
		return
	var c := _raft_center()
	if _player.global_position.y < c.y - 1.2:
		_player.global_position = c + Vector3(0, 1.2, 5.0)
		_player.set("velocity", Vector3.ZERO)
		_splash(c + Vector3(0, 0, 5.0), 14)
		var h := _player.get_node_or_null("Health")
		if h and h.has_method("drain"):
			h.call("drain", fall_damage)
		get_tree().call_group("hud", "flash_message", "Rơi xuống sông!", 1.2)


# ------------------------------------------------------------------ đạn pha 2

## Đạn bùn bay thẳng ngang tầm Foxy – khiên trên bè (group "raft_shield") chặn
func _spawn_spit(from: Vector3, to: Vector3, delay: float) -> void:
	var n := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	n.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.62, 0.15)
	m.emission_enabled = true
	m.emission = Color(0.85, 1.0, 0.2)
	m.emission_energy_multiplier = 0.22 if in_arena else 5.0      # sân sáng hơn hang – để cao thì cháy thành trắng
	_trail(n)
	n.material_override = m
	_fx.add_child(n)
	var start := Vector3(from.x, to.y + 0.8, from.z)
	n.global_position = start
	n.visible = delay <= 0.0
	var dir := Vector3(to.x, to.y + 0.8, to.z) - start
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.BACK
	_projectiles.append({"node": n, "kind": 0, "dir": dir, "delay": delay, "life": 3.0})


## Đạn bùn bắn vòng cung qua khiên: bóng tròn lớn dần chỗ rơi, nổ vùng `arc_radius`
func _spawn_mortar(from: Vector3, to: Vector3, flight: float) -> void:
	var n := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.75
	sm.height = 1.5
	n.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.5, 0.12)
	m.emission_enabled = true
	m.emission = Color(0.8, 1.0, 0.2)
	m.emission_energy_multiplier = 0.22 if in_arena else 4.0
	n.material_override = m
	_trail(n)
	_fx.add_child(n)
	n.global_position = from
	var sh := _shadow_disc(arc_radius)
	_fx.add_child(sh)
	sh.global_position = to + Vector3.UP * 0.3
	_shadow_set(sh, 0.3, 0.45)
	_projectiles.append({"node": n, "kind": 1, "from": from, "to": to, "t": 0.0, "flight": flight, "shadow": sh})


func _update_projectiles(delta: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var P: Dictionary = _projectiles[i]
		var n := P["node"] as MeshInstance3D
		if not is_instance_valid(n):
			_projectiles.remove_at(i)
			continue
		if int(P["kind"]) == 0:
			P["delay"] = float(P["delay"]) - delta
			if float(P["delay"]) > 0.0:
				continue
			n.visible = true
			P["life"] = float(P["life"]) - delta
			var step: Vector3 = (P["dir"] as Vector3) * spit_speed * delta
			var a := n.global_position
			var b := a + step
			var q := PhysicsRayQueryParameters3D.create(a, b)
			q.collision_mask = SwampBossStage.SHIELD_LAYER
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				_splash(hit.position, 8)
				Sfx.play_3d(&"wood_break", hit.position, -4.0, 0.05, 1.3)
				n.queue_free()
				_projectiles.remove_at(i)
				continue
			n.global_position = b
			if _player:
				var pq := _player.global_position + Vector3.UP * 0.9 - b
				if pq.length() < 0.95:
					_hurt_player(spit_damage, P["dir"])
					_splash(b, 8)
					n.queue_free()
					_projectiles.remove_at(i)
					continue
			if float(P["life"]) <= 0.0:
				n.queue_free()
				_projectiles.remove_at(i)
		else:
			P["t"] = float(P["t"]) + delta
			var k := clampf(float(P["t"]) / float(P["flight"]), 0.0, 1.0)
			var from: Vector3 = P["from"]
			var to: Vector3 = P["to"]
			var p := from.lerp(to, k)
			p.y = lerpf(from.y, to.y, k) + sin(PI * k) * 6.0
			n.global_position = p
			var sh := P["shadow"] as MeshInstance3D
			_shadow_set(sh, lerpf(0.3, 1.0, k * k), lerpf(0.45, 0.95, k))
			if k >= 1.0:
				_splash(to, 14)
				Sfx.play_3d(&"enemy_spit", to, 0.0, 0.08, 0.6)
				if _player:
					var q2 := _player.global_position - to
					if absf(q2.y) < 2.0 and Vector2(q2.x, q2.z).length() <= arc_radius:
						_hurt_player(arc_damage, Vector3(q2.x, 0, q2.z))
				Sfx.play_3d(&"hammer_slam", to, -6.0, 0.1, 1.3)
				if is_instance_valid(sh):
					sh.queue_free()
				n.queue_free()
				_projectiles.remove_at(i)


## vệt bùn sáng kéo sau viên đạn (nhìn rõ trên mặt nước tối)
func _trail(n: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = 0.35
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, -3, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radial_segments = 12   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	sm.rings = 6
	sm.radius = 0.18
	sm.height = 0.36
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.75, 1.0, 0.3)
	sm.material = m
	p.mesh = sm
	n.add_child(p)


func _clear_fx() -> void:
	for P in _projectiles:
		for k in ["node", "shadow"]:
			if P.has(k) and is_instance_valid(P[k]):
				(P[k] as Node).queue_free()
	_projectiles.clear()
	_free_shadow()


# ------------------------------------------------------------------ 1 MÁU: cảnh kết liễu (không nguy hiểm, bấm 1 lần)

## Hết máu: hạ ngay (không cảnh kết liễu) – dừng mọi đòn, gục xuống rồi chìm xuống sông
func _start_final() -> void:
	_phase_id += 1
	_release_player()
	_clear_fx()
	_claw_glow(-1.0)
	_set_gland(0.0)
	_title_off()
	_cine_end()
	if Engine.time_scale < 0.99:
		Engine.time_scale = 1.0
	if _player:
		_player.set("cinematic_lock", false)
	_die()


func _input(event: InputEvent) -> void:
	if _intro_skippable and _is_skip_input(event):
		get_viewport().set_input_as_handled()
		_intro_skip()
		return
	if not _qte_wait:
		return
	var ok := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or event.is_action_pressed("attack") \
			or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if not ok:
		return
	get_viewport().set_input_as_handled()
	_qte_wait = false
	_finish_shot()


func _finish_shot() -> void:
	Engine.time_scale = 1.0
	if is_instance_valid(_qte_layer):
		_qte_layer.queue_free()
	if _player and _player.get("animator") is Object:
		var an: Object = _player.get("animator")
		if an.has_method("play_quick_hold"):
			an.call("play_quick_hold", &"attack", 0.05)
	# Foxy nã Súng: tia sáng từ nòng thẳng vào họng
	var src := (_player.global_position if _player else _deck_center()) + Vector3.UP * 1.0
	var dst := _gland_pos()
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.35
	cm.height = src.distance_to(dst)
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.95, 0.6)
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.85, 0.4)
	bm.emission_energy_multiplier = 6.0
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bm
	get_tree().current_scene.add_child(beam)
	beam.global_position = (src + dst) * 0.5
	beam.look_at(dst, Vector3.UP)
	beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	Sfx.play(&"gun_shot", 4.0, 0.02, 0.6)
	_shake(0.5)
	_spark(dst, Color(1.0, 0.9, 0.4), 40)
	var tw := beam.create_tween()
	tw.tween_property(beam, "scale", Vector3(0.05, 1, 0.05), 0.4)
	tw.tween_callback(beam.queue_free)
	await get_tree().create_timer(0.35).timeout
	_cine_end()
	if _player:
		_player.set("cinematic_lock", false)
	_die()


func _die() -> void:
	var on_deck := phase == 2 and state in [State.DECK, State.LUNGE, State.CLIMB, State.DIVE]
	_set_state(State.DEAD)
	velocity = Vector3.ZERO
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	var ha := get_node_or_null("HurtArea3D") as Area3D
	if ha:
		ha.collision_layer = 0
	if _player and _player.has_method("set_camera_tilt"):
		_player.call("set_camera_tilt", 0.0, 2.0)
	if _player:
		_player.set("gun_range_mult", 1.0)
	_set_gland(0.0)
	hp = 0.0
	boss_health_changed.emit(hp, max_hp)
	remove_from_group("enemy")
	_play("Death")
	Sfx.play_3d(&"roar_gator", global_position, 0.0, 0.04, 0.75)
	_shake(0.45)
	_zoom_punch()
	defeated.emit()
	get_tree().create_timer(2.5).timeout.connect(func() -> void: boss_active_changed.emit(false))
	if phase == 2:
		_sink(on_deck)
	else:
		get_tree().create_timer(_clip_len("Death") + 0.6).timeout.connect(_vanish)


## Pha 2: boss gục – đang ở trên bè thì đổ nhào khỏi mép bắc xuống sông – rồi chìm dần giữa bọt nước
func _sink(on_deck: bool) -> void:
	var c := _deck_center()
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	if on_deck:
		var off := Vector3(global_position.x, c.y - 1.2, c.z - raft_half.y - 3.0)
		var tw := create_tween()
		tw.tween_property(self, "global_position", Vector3(global_position.x, c.y + 0.6, c.z - raft_half.y + 0.5), 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(self, "global_position", off, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if _stage and _stage.has_method("tilt_raft"):
			_stage.call("tilt_raft", Vector3(-0.08, 0.0, 0.0), 0.3)
		await tw.finished
		if _stage and _stage.has_method("tilt_raft"):
			_stage.call("tilt_raft", Vector3.ZERO, 1.0)
		_splash(Vector3(off.x, _water_y(), off.z), 36)
		Sfx.play_3d(&"water_splash", off, 4.0, 0.05, 0.5)
		_shake(0.35)
	var water_y := _water_y()
	var at := Vector3(global_position.x, water_y, global_position.z)
	# chìm: bọt nước sủi quanh chỗ chìm, thân tụt hẳn xuống dưới mặt nước
	for i in 6:
		get_tree().create_timer(0.35 * i).timeout.connect(func() -> void:
			if is_inside_tree():
				_splash(at + Vector3(_rng.randf_range(-2.0, 2.0), 0, _rng.randf_range(-2.0, 2.0)), 10))
	var sink := create_tween()
	sink.tween_property(self, "global_position:y", water_y - 9.0, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await sink.finished
	if not is_inside_tree():
		return
	_model.hide()
	_key_light.light_energy = 0.0
	# bệ vũ khí / Lõi Sự sống hiện trên sàn bè
	global_position = c + Vector3(-3.0, 0, -1.0)
	vanished.emit()


func _vanish() -> void:
	if not is_inside_tree():
		return
	_splash(global_position, 26)
	var tw := _model.create_tween()
	tw.tween_property(_model, "position:y", -6.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_model.hide)
	tw.tween_callback(func() -> void: vanished.emit())


# ------------------------------------------------------------------ cảnh mở đầu (~7 s, bỏ qua được) + gầm ngắn khi đánh lại

func _play_intro() -> void:
	_intro_id += 1
	var my := _intro_id
	_set_state(State.INTRO)
	_cine_begin()
	_intro_skippable = true
	var bp := global_position
	var fwd := global_basis.z
	var rs := fwd.cross(Vector3.UP).normalized()
	# 1) hang tối, mặt bùn sủi bọt – boss chưa hiện
	_model.visible = false
	_cam_set(bp + fwd * 14.0 + Vector3.UP * 6.0, bp + Vector3.UP * 0.5)
	_cam_to(bp + fwd * 11.0 + rs * 2.0 + Vector3.UP * 3.0, bp + Vector3.UP * 1.0, 1.8)
	for i in 3:
		get_tree().create_timer(0.4 + i * 0.45).timeout.connect(func() -> void:
			_splash(bp + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2)), 6)
			Sfx.play_3d(&"footstep_water", bp, 2.0, 0.1, 0.5))
	if not await _iwait(2.0, my):
		return
	# 2) trồi khỏi bùn, gầm cận cảnh – bảng tên
	_model.visible = true
	_model.position.y = -4.0
	create_tween().tween_property(_model, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_splash(bp, 30)
	_play("Roar")
	_set_gland(1.0)
	_cam_set(bp + fwd * 8.0 - rs * 2.5 + Vector3.UP * 0.8, bp + Vector3.UP * 5.5)
	if not await _iwait(0.6, my):
		return
	Sfx.play_3d(&"roar_gator", bp, 0.0, 0.04, 1.0)
	_shake(0.4)
	_title_on()
	get_tree().call_group("hud", "flash_message", "Coi chừng cú vồ – bị ghì là không thoát được!", 3.0)
	if not await _iwait(2.4, my):
		return
	if is_instance_valid(_prev_cam) and _player:
		_cam_to(_prev_cam.global_position, _player.global_position, 0.8)
	if not await _iwait(0.8, my):
		return
	_intro_end()


## Cảnh xuất hiện trong Đấu trường (~3 s): camera chơi lia tới, trồi lên khỏi bùn, gầm, camera về rồi đánh
func _arena_intro() -> void:
	_intro_done = true
	_intro_id += 1
	var my := _intro_id
	_set_state(State.INTRO)
	if _player:
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)
		if _player.has_method("focus_camera_on"):
			_player.call("focus_camera_on", global_position + Vector3(0, 2.0, 1.5), 0.7)
	var bp := global_position
	_model.visible = false
	for i in 3:
		get_tree().create_timer(0.1 + i * 0.2).timeout.connect(func() -> void:
			_splash(bp + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2)), 8))
	if not await _iwait(0.7, my):
		return
	_model.visible = true
	_model.position.y = -5.0
	create_tween().tween_property(_model, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_splash(bp, 30)
	_play("Roar", 1.2)
	_set_gland(1.0)
	Sfx.play_3d(&"roar_gator", bp, 0.0, 0.04, 1.0)
	_shake(0.4)
	if not await _iwait(1.5, my):
		return
	for _i in 20:      # camera về tới Foxy rồi mới đánh
		if _player == null or not bool(_player.get("_focusing")):
			break
		if not await _iwait(0.1, my):
			return
	_intro_end()
	if _player:
		_player.set("cinematic_lock", false)


func _iwait(sec: float, my: int) -> bool:
	await get_tree().create_timer(sec).timeout
	if my == _intro_id and state != State.INTRO:
		# cảnh bị ngắt từ ngoài (trạng thái đổi) – dọn camera + bảng tên
		_intro_skippable = false
		_title_off()
		_cine_end()
		_model.visible = true
		_model.position = Vector3.ZERO
	return my == _intro_id and state == State.INTRO


func _is_skip_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	return false


func _intro_skip() -> void:
	_intro_id += 1
	_intro_end()


func _intro_end() -> void:
	_intro_skippable = false
	_title_off()
	_cine_end()
	_model.visible = true
	_model.position = Vector3.ZERO
	_set_gland(0.0)
	_play("Idle")
	_atk_cd = 1.0
	_set_state(State.CHASE)


func _short_roar() -> void:
	_phase_id += 1
	var my := _phase_id
	_set_state(State.TRANSITION)
	_play("Roar")
	Sfx.play_3d(&"roar_gator", global_position, -1.0, 0.04, 1.0)
	_shake(0.2)
	await get_tree().create_timer(1.8).timeout
	if my != _phase_id:
		return
	_atk_cd = 1.0
	_set_state(State.SWIM if phase == 2 else State.CHASE)


# ------------------------------------------------------------------ camera cảnh

func _cine_begin() -> void:
	if is_instance_valid(_cine_cam):
		return
	_prev_cam = get_viewport().get_camera_3d()
	_cine_cam = Camera3D.new()
	_cine_cam.fov = 55.0
	_cine_cam.far = 400.0
	get_tree().current_scene.add_child(_cine_cam)
	if _prev_cam:
		_cine_cam.global_transform = _prev_cam.global_transform
	_cine_cam.make_current()
	if _player:
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)


func _cine_end() -> void:
	if is_instance_valid(_cine_cam):
		if is_instance_valid(_prev_cam):
			_prev_cam.make_current()
		_cine_cam.queue_free()
	_cine_cam = null
	if _player and is_instance_valid(_player) and state != State.GRAB:
		_player.set("cinematic_lock", false)


func _cam_set(pos: Vector3, look: Vector3) -> void:
	if not is_instance_valid(_cine_cam):
		return
	_cine_look = look
	_cine_cam.global_position = pos
	if not pos.is_equal_approx(look):
		_cine_cam.look_at(look, Vector3.UP)


func _cam_to(pos: Vector3, look: Vector3, time: float) -> void:
	if not is_instance_valid(_cine_cam):
		return
	var from_p := _cine_cam.global_position
	var from_l := _cine_look
	var tw := _cine_cam.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(_cine_cam):
			return
		_cine_look = from_l.lerp(look, k)
		_cine_cam.global_position = from_p.lerp(pos, k)
		_cine_cam.look_at(_cine_look, Vector3.UP), 0.0, 1.0, time)


func _quiet_player() -> void:
	var h := _player.get_node_or_null("Health") if _player else null
	if h and h.has_method("grant_quiet_immunity"):
		h.call("grant_quiet_immunity", 0.5)


func _title_on() -> void:
	_title_off()
	_title_layer = CanvasLayer.new()
	_title_layer.layer = 55
	get_tree().current_scene.add_child(_title_layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 0.0
	_title_layer.add_child(box)
	for row in [[display_name.to_upper(), 64, Color(0.75, 0.95, 0.45)], ["Chúa tể đầm lầy", 26, Color(0.95, 0.95, 0.95)]]:
		var l := Label.new()
		l.text = row[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", row[1])
		l.add_theme_color_override("font_color", row[2])
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.03))
		l.add_theme_constant_override("outline_size", 10)
		box.add_child(l)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 120)
	box.add_child(pad)
	box.create_tween().tween_property(box, "modulate:a", 1.0, 0.3)


func _title_off() -> void:
	if is_instance_valid(_title_layer):
		var l := _title_layer
		_title_layer = null
		var tw := l.create_tween()
		tw.tween_property(l.get_child(0), "modulate:a", 0.0, 0.4)
		tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ tiện ích hình / tiếng

func _gland_pos() -> Vector3:
	var sk := _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk and sk.find_bone("Neck") >= 0:
		var t := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Neck"))
		return t.origin + global_basis.z * 0.6 - Vector3.UP * 0.3
	return global_position + Vector3.UP * 5.5 + global_basis.z * 1.8


func _set_gland(k: float) -> void:
	if _gland_mat:
		_gland_mat.emission_energy_multiplier = 0.6 + 5.0 * k


func _setup_claw_glow() -> void:
	var sk := _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	for bn in ["Hand.L", "Hand.R"]:
		if sk.find_bone(bn) < 0:
			continue
		var ba := BoneAttachment3D.new()
		ba.bone_name = bn
		sk.add_child(ba)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.15)
		l.omni_range = 5.0
		l.light_energy = 0.0
		ba.add_child(l)
		_claw_lights.append(l)


func _claw_glow(k: float) -> void:
	for l in _claw_lights:
		l.light_energy = 0.0 if k < 0.0 else lerpf(0.5, 6.0, k)


func _shadow_disc(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2.0, r * 2.0)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.0, 0.0, 0.0, 0.3)
	m.albedo_texture = ElderrootBoss.shadow_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = 2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _shadow_set(mi: MeshInstance3D, sc: float, alpha: float) -> void:
	if not is_instance_valid(mi):
		return
	mi.scale = Vector3(sc, 1.0, sc)
	(mi.material_override as StandardMaterial3D).albedo_color.a = alpha


func _free_shadow() -> void:
	if is_instance_valid(_shadow):
		_shadow.queue_free()
	_shadow = null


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


func _flinch(heavy: bool) -> void:
	_spark(global_position + Vector3.UP * 3.5, Color(0.6, 0.8, 0.4), 6 if not heavy else 14)
	if heavy:
		_shake(0.1)


func _shake(s: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	cam.h_offset = randf_range(-s, s)
	cam.v_offset = randf_range(-s, s)
	var tw := cam.create_tween()
	tw.tween_property(cam, "h_offset", 0.0, 0.25)
	tw.parallel().tween_property(cam, "v_offset", 0.0, 0.25)


func _zoom_punch() -> void:
	if _player == null or not _player.has_method("set_camera_zoom"):
		return
	var z := float(_player.call("get_camera_zoom")) if _player.has_method("get_camera_zoom") else 1.3
	_player.call("set_camera_zoom", z * 0.9, 0.06)
	get_tree().create_timer(0.12).timeout.connect(func() -> void:
		if is_instance_valid(_player):
			_player.call("set_camera_zoom", z, 0.45))


func _particles(at: Vector3, n: int, col: Color, up: float) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(n, 1)
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = up * 0.5
	p.initial_velocity_max = up
	p.gravity = Vector3(0, -12, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.16
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	bm.material = m
	p.mesh = bm
	_fx.add_child(p)
	p.global_position = at + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


func _dust(at: Vector3, n: int) -> void:
	_particles(at, n, Color(0.32, 0.26, 0.16), 4.0)


func _splash(at: Vector3, n: int) -> void:
	_particles(at, n, Color(0.55, 0.7, 0.6), 6.0)
	if n >= 14:
		Sfx.play_3d(&"water_splash", at, -2.0, 0.08, 0.8)


func _spark(at: Vector3, col: Color, n: int) -> void:
	_particles(at, n, col, 5.0)


func _wake_trail(from: Vector3, to: Vector3, time: float) -> void:
	for i in 6:
		var k := float(i) / 5.0
		var p := from.lerp(to, k)
		get_tree().create_timer(time * k).timeout.connect(func() -> void: _splash(Vector3(p.x, _water_y(), p.z), 6))


func _exit_tree() -> void:
	if Engine.time_scale < 0.99:
		Engine.time_scale = 1.0
