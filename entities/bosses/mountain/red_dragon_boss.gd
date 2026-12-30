class_name RedDragonBoss
extends CharacterBody3D

## Boss màn Núi – RỒNG ĐỎ (levels/mountain/mountain_boss.tscn), model `red_dragon.glb` (xuất từ Blender – xem
## C:\Users\ADMIN\Desktop\Blender\Model\Enemy\Dragon.blend). Đầu quay về −Z (đúng hướng "forward" của Godot).
## Mọi clip đứng tại chỗ, code điều khiển vị trí; riêng `ground_takeoff` (+20) và `air_hurt_fall` (−20) có root motion
## trên xương Origin. KHÔNG dùng AnimationPlayer.root_motion_track: xương cánh (upperWing / lowerWing) không nằm dưới
## Origin nên tách Origin ra sẽ kéo giãn cánh. Thay vào đó để clip tự nâng cả bộ xương, Rig giữ ở `_alt_base`, còn
## `_alt` (độ cao gameplay) = `_alt_base` + độ cao xương Origin; hết clip thì chuyển độ cao sang Rig (`_end_clip_motion`).
##
## GIAI ĐOẠN (máu `phase1_hp` / `phase2_hp` đặt trong scene, mỗi pha 1 thanh riêng):
## - P1 (dưới đất): VÒNG LẶP CỐ ĐỊNH, không ngẫu nhiên (12/2026). Mở màn: phun lửa → thở dốc. Trên 50% máu: `LOOP_HIGH` = chồm cào →
##   đập 2 tay → QUẬT ĐUÔI xoay vòng (né bằng NHẢY) → nhảy lùi + phun lửa → thở dốc. Đúng 50%: nhảy lùi PHUN LỬA QUÉT RỘNG → thở dốc, rồi `LOOP_LOW`.
##   Chồm cào: từ xa ≤ `lunge_trigger` m phóng tới `lunge_dist` m trong `lunge_dash` s, hướng khóa lúc bật – chạy thẳng không thoát,
##   phải lướt ngang. Nhảy lùi = sắp phun lửa, áp sát = sắp cào.
## - Hết máu pha 1 → P2_ROAR: khựng `stagger_time` s, rơi bình máu, rồi cất cánh ngay; thanh máu đầy lại lúc bay lên.
## - Pha 2 xen kẽ THEO NHỊP CỐ ĐỊNH, không theo máu: AIR = `AIR_LOOP` (lao táp → phun lửa trên không → lao táp) → đáp xuống →
##   GROUND = `LOOP_GROUND` (mưa thiên thạch `DragonMeteorRain` → chồm cào → đập → phun lửa → thở dốc) → bay lên lại, lặp tới khi hết máu.
##   Máu ≤ 50% (`_rage`): lửa trên không to hơn (`air_fire_scale_c`), nghỉ giữa đòn ngắn hơn. Thổi gió đã bỏ.
## - Hết máu pha 2 → DYING: cắt cảnh rồng tự chết (đang bay thì rơi xuống → gượng dậy ngửa cổ gầm → đổ gục, tàn lửa bay lên), không gây
##   sát thương; `dying_started` / `dying_step` cho MountainBossController quay camera; xong mới phát `defeated`. Đã bỏ quỵ ngã 10% + tự bạo (12/2026).
## - SÚNG: chỉ lúc rồng bay (`gun_air_open`) mới ngắm xa theo con trỏ; rồng dưới đất thì Súng như mọi màn khác (tầm 12 m, đạn bay ngang).
## - Hết máu → `ground_death`, phát `defeated`.
## Đá chắn: group "dragon_rock" (DragonRockWall) – mỗi đòn được đá chắn thì hết đòn đá vỡ.
## Trúng đòn: các DragonHitPart gắn vào xương (đầu, cổ, ngực, bụng, hông, đuôi, tay, chân, cánh).
## HUD: `boss_health_changed` / `boss_active_changed` (HudContract).

signal boss_health_changed(current: float, max_value: float)
signal boss_active_changed(active: bool)
signal defeated
signal stage_changed(stage: int)
## Cắt cảnh mở màn: 0 trồi lên, 1 bay qua sân, 2 đáp xuống, 3 xong
signal intro_step(step: int)
## Hết máu: bắt đầu cảnh chết (`from_air` = đang ở trên trời, sẽ rơi xuống `land`)
signal dying_started(from_air: bool, land: Vector3)
## 1 = đang gượng dậy gầm, 2 = đổ gục
signal dying_step(step: int)
## Pha phun lửa đầu tiên ở Phase 1 – MountainBossController chạy cutscene ngắn Foxy tự dựng tường đá chắn lửa
signal first_fire_demo_started
## Rồng bắt đầu hít hơi phun lửa ở pha 1 (lần thứ `count` trong trận, từ 1) – controller nhắc người chơi dựng đá
signal fire_charging(count: int)

const MODEL := "res://assets/models/enemies/mountain/red_dragon/red_dragon.glb"
const FLAME_SHADER := preload("res://assets/shaders/dragon_flame.gdshader")
const ENEMY_SFX := preload("res://entities/enemies/enemy_sfx.gd")
const FLAME_NOISE := preload("res://assets/textures/wind_noise_16_6.png")
const TAIL_BEND := preload("res://entities/bosses/mountain/dragon_tail_bend.gd")
const METEOR_RAIN := preload("res://entities/bosses/mountain/dragon_meteor_rain.gd")
const LOOP_HIGH: Array[StringName] = [&"lunge", &"slam", &"tail", &"fire", &"pant"]
const LOOP_LOW: Array[StringName] = [&"lunge", &"lunge", &"tail", &"slam", &"fire", &"pant"]
const LOOP_GROUND: Array[StringName] = [&"meteor", &"lunge", &"slam", &"fire", &"pant", &"takeoff"]
const AIR_LOOP: Array[StringName] = [&"dive", &"air_fire", &"dive"]
const TINT_SHADER := preload("res://assets/shaders/enemy_tint.gdshader")

enum Stage { DORMANT, P1, P2_ROAR, AIR, GROUND, DYING, DEAD }
enum Act { NONE, INTRO, IDLE, CHASE, HOP, PANT, CLAW, SLAM, TAIL, FIRE, METEOR, STAGGER, TAKEOFF, HOVER, AIR_FIRE, DIVE, LAND, DYING, DEATH }

@export var display_name := "Hỏa Long – Chúa Tể Đỉnh Núi"
@export var phase1_hp := 1500.0
@export var phase2_hp := 2500.0
## Phóng to model (1 = đúng kích thước Blender: dài ~32 m, sải cánh ~47 m, đầu cao ~3,6 m). Mọi tầm đánh nhân theo.
@export var model_scale := 1.0
## Độ cao bay chuẩn (đơn vị model – nhân `model_scale`). Thấp hơn thì cánh / đuôi xuyên đất.
@export var hover_height := 20.0
@export var arena_center := Vector3.ZERO
## Rồng (tâm thân) không đi ra xa tâm sàn quá bán kính này
@export var arena_radius := 22.0
## Lúc chồm / cào được với ra xa hơn `arena_radius` chừng này (m) – Foxy đứng lì sát rìa vẫn bị với tới
@export var melee_overreach := 4.0

@export_group("Đấu trường Vô Tận")
## ≠ 0: rồng bay luôn lượn về phía này của Foxy (Bắc – phía xa camera, không che Foxy)
@export var air_side := Vector3.ZERO
## > 0: vệt lửa trên đất chỉ vẽ trong vòng tròn này quanh gốc tọa độ (không tràn lên khán đài)
@export var warn_clip_radius := 0.0
## Cảnh bay vào (`fly_in`) nhanh gấp chừng này
@export var fly_in_speed := 1.6
## Cỡ khối lửa: camera sân gần hơn, lửa cỡ cốt truyện che kín màn hình
@export var fire_fx_scale := 1.0
## Táp xong đáp xuống đất thở dốc bấy nhiêu giây (0 = bay lên ngay như cốt truyện) để vũ khí cận chiến đánh được
@export var air_rest_time := 0.0
## Rồng tụ lửa mà chưa có tảng đá nào thì đá tự trồi lên gần Foxy cho nấp (cốt truyện: chỉ Búa dựng đá)
@export var fire_natural_rocks := false
## Hết máu là gục luôn (~1,5 s), không có cảnh gượng dậy gầm
@export var quick_death := false

@export_group("Di chuyển")
@export var move_speed := 6.5
@export var turn_speed := 1.8
## xoay người khi đánh dưới đất (rad/s)
@export var ground_turn_speed := 2.6
## nghỉ ngắn giữa 2 đòn trong vòng lặp (s) – chỗ để đánh là lúc thở dốc
@export var step_gap := 0.2
@export var pant_time_high := 2.5
@export var pant_time_low := 2.0
@export var stagger_time := 0.5

@export_group("Cào / đập")
@export var claw_damage := 10
## Tầm cào tính từ tâm rồng (tay phải với tới ~5,9 m ở giữa cú quét – đo từ clip ground_attack_claw_swipe_r)
@export var claw_range := 6.8
@export var claw_half_angle := 70.0
## thời điểm móng vuốt quét qua (tỉ lệ clip: tay phải hạ từ trên cao xuống ~0,58 s / 1,62 s)
@export var claw_hit_ratio := 0.36
@export var slam_damage := 15
## tâm cú đập cách thân rồng về phía trước (2 bàn tay chạm đất ở z ≈ −3,3, x ≈ ±2,6)
@export var slam_reach := 3.6
@export var slam_radius := 4.0
## 2 lần tay chạm đất trong clip ground_attack_double_slam (~0,60 s và ~1,15 s / 2,46 s)
@export var slam_hit_ratios := PackedFloat32Array([0.245, 0.47])
## tốc độ phát clip cào / đập (>1 = đánh nhanh hơn)
## Từ lúc vung tay tới lúc móng quét / tay chạm đất (s)
@export var claw_windup := 0.9
@export var slam_windup := 1.1
@export var lunge_windup := 1.0
@export var lunge_trigger := 16.0
@export var lunge_dist := 16.0
@export var lunge_dash := 0.5
@export var lunge_damage := 12
## quạt trúng của cú chồm hẹp hơn cào thường – lướt sang ngang là thoát
@export var lunge_half_angle := 45.0
## cào / đập thường cũng bước tới chừng này (m) – chỉ lùi thôi không thoát
@export var melee_step := 5.0
## đuổi quá lâu mà chưa đủ gần thì chồm luôn (s)
@export var chase_max := 2.2

@export_group("Quật đuôi")
@export var tail_damage := 14
## vểnh đuôi + vặn người lấy đà (s) rồi xoay đủ 1 vòng trong `tail_spin` s
@export var tail_windup := 1.05
@export var tail_spin := 0.85
@export var tail_recover := 0.45
## đuôi quét tới xa chừng này (m, tính từ tâm rồng)
@export var tail_range := 18.0
## Foxy còn xa hơn mức này thì đi tới đã
@export var tail_trigger := 13.0
## chân Foxy cao hơn mặt sàn chừng này là đuôi lướt qua bên dưới
@export var tail_clear := 0.9

@export_group("Nhảy lùi / thiên thạch")
@export var hop_dist := 12.0
@export var hop_time := 0.75
@export var hop_height := 2.4
## Foxy đã xa hơn mức này thì phun lửa luôn, khỏi nhảy lùi
@export var hop_if_closer := 15.0
@export var meteor_cast := 1.5
@export var meteor_waves := 3
@export var meteor_damage := 12
@export var meteor_floor_radius := 45.0
@export var meteor_radius := 5.0

@export_group("Lửa")
@export var fire_tick_damage := 4
@export var fire_range := 85.0
## Báo trước thêm từng này giây (vùng lửa hiện trên đất → mới phun): clip lấy hơi chạy chậm lại cho khớp
@export var fire_extra_warn := 1.9
## như trên, từ 50% máu pha 1 trở đi (clip lấy hơi ~1,1 s → tổng ~3 s / ~2,5 s: đủ đổi sang Búa dựng đá)
@export var fire_extra_warn_low := 1.4
## lần phun lửa có cắt cảnh dạy dựng đá: báo lâu hơn
@export var fire_demo_warn := 1.9
@export var fire_half_angle := 24.0
@export var fire_on_ratio := 0.28
@export var fire_off_ratio := 0.86
## tốc độ xoay theo Foxy trong lúc phun (rad/s) – quét lửa
@export var fire_track_speed := 0.5
## dưới 50% máu pha 1 trở đi: quét nhanh hơn
@export var fire_track_speed_low := 0.85
## và quét RỘNG: luồng lửa vung từ lệch bên này sang lệch bên kia Foxy chừng này độ
@export var fire_sweep_deg := 30.0
@export var air_fire_time := 3.0
@export var air_fire_patch_radius := 4.0
@export var air_fire_patch_speed := 6.0
## pha 2, máu ≤ 50%: lửa trên không to hơn
@export var air_fire_scale_c := 1.5

@export_group("Trên không")
@export var air_speed := 8.0
@export var hover_distance := 15.0
@export var air_gap_a := 1.2
@export var air_gap_c := 1.0
@export var dive_speed := 26.0
@export var dive_damage := 12
@export var dive_low := 3.0
@export var bite_radius := 5.0
## TÁP ở frame ~8 của air_dive_bite (≈ 0,29 s)
@export var bite_time := 0.29
@export var climb_speed := 9.0

@export_group("Bình máu hết pha 1")
@export var heal_orb_amount := 30

@export_group("Cảnh chết")
@export var dying_lie := 0.6       # rơi xuống nằm im (s)
@export var dying_rear := 1.9      # gượng dậy, ngửa cổ gầm
@export var dying_end := 2.0       # đổ gục rồi nằm im tới khi hết cảnh

var stage: Stage = Stage.DORMANT
var act: Act = Act.NONE
var hp := 0.0
var hp_max := 0.0

var _player: Node3D
var _model: Node3D
var _rig: Node3D
var _anim: AnimationPlayer
var _clips: Dictionary = {}   # tên clip gốc (Blender) → tên trong AnimationPlayer
var _skel: Skeleton3D
var _tint: ShaderMaterial
var _flash := 0.0
var _fx: Node3D
var _parts: Array[DragonHitPart] = []
var _parts_on := false
var _gun_air := false
var _proxy: DragonHitPart
var _head: Node3D
var _jaw: Node3D
var _hand_l: Node3D
var _hand_r: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _body_shapes: Array[CollisionShape3D] = []
var _rng := RandomNumberGenerator.new()

var _alt := 0.0
var _rm_ok := false
var _origin_idx := -1
var _origin_rest_y := 0.0
var _clip_motion := false
var _alt_base := 0.0
var _t := 0.0
var _sub := 0
var _wait := 0.0
var _clock := 0.0
var _last_hit_frame := -1
var _half_done := false
var _steps: Array[StringName] = []    # các đòn còn lại của vòng lặp hiện tại
var _want: StringName = &""           # đòn đang đuổi tới để ra
var _windup := 1.0
var _reach := 0.0                     # quãng phóng tối đa của đòn đang ra
var _dash_len := 1.0
var _dash_from := Vector3.INF
var _dash_to := Vector3.ZERO
var _lunging := false
var _hop_meteor := false
var _tail: SkeletonModifier3D
var _tail_side := 1.0
var _tail_yaw := 0.0
var _tail_prev := INF
var _tail_seen := 0
var _meteor_seen := 0
var _tail_dust: CPUParticles3D
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _rain: DragonMeteorRain
var _fire_count := 0
var _fire_warn := 1.3
var _refill_t := -1.0                 # đang bơm đầy thanh máu pha 2 (s đã qua), −1 = không
var _split_fx: CPUParticles3D
var _pitch_tw: Tween
var _air_cd := 2.0
var _air_steps: Array[StringName] = []   # các đòn còn lại của lượt bay này; hết thì đáp xuống
var _rage := false                       # pha 2, máu ≤ 50%
var _sweep := 0.0                        # góc lệch hiện tại của cú phun lửa quét rộng (rad)
var _sweep_side := 1.0
var _flame_t := 0.0                      # đếm tới lần phát tiếng phun lửa kế tiếp
var _struck := false
var _blocked_rocks: Array = []
var _fire_fx: CPUParticles3D
var _mouth_charge: Node3D
var _mouth_orb: MeshInstance3D
var _mouth_embers: CPUParticles3D
var _mouth_light: OmniLight3D
var _fire_dir := Vector3.FORWARD
var _fire_ct := 0.0
var _fire_demo_done := false
var _claw_cue_done := false
# thời gian clip của đòn đang ra (giây clip) – đoạn lấy đà chạy chậm để báo trước lâu hơn (_begin_warned / _tick_ct)
var _ct := 0.0
var _ct_hit := 0.0
var _ct_slow := 1.0
var _ct_speed := 1.0
var _patch: Node3D
var _patch_pos := Vector3.ZERO
var _dive_target := Vector3.ZERO
var _dive_from := Vector3.ZERO
var _die_v := 0.0
var _die_hp0 := 0.0
var _die_embers: CPUParticles3D
var _intro_emerge := Vector3.ZERO
var _intro_land := Vector3.ZERO
var _intro_k := 1.0


func _ready() -> void:
	add_to_group("boss")
	add_to_group("red_dragon")
	# chiêu E / giữ E của Súng, Kiếm vươn tới rồng trên cao (Foxy3D.find_enemies_in_sphere_skill)
	add_to_group("air_skill_target")
	# không chặn đạn của Foxy (đạn trúng các DragonHitPart)
	add_to_group("bullet_pass_through")
	collision_layer = 4 | 8
	collision_mask = 0
	_rng.randomize()
	_build_body_shapes()
	_fx = Node3D.new()
	_fx.name = "FX"
	_fx.top_level = true
	add_child(_fx)
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	var ps := load(MODEL) as PackedScene
	if ps:
		_model = ps.instantiate() as Node3D
		_model.name = "Model"
		_model.scale = Vector3.ONE * model_scale
		_rig.add_child(_model)
		_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var sk := _model.find_children("*", "Skeleton3D", true, false)
		_skel = sk[0] as Skeleton3D if sk.size() > 0 else null
		_tint = ShaderMaterial.new()
		_tint.shader = TINT_SHADER
		for m in _model.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_overlay = _tint
	_setup_anim()
	if _skel:
		_skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
		_tail = TAIL_BEND.new()
		_tail.name = "TailBend"
		_tail.active = false
		_skel.add_child(_tail)
		_tail.call("setup", _skel)
		_warm_particles.call_deferred()
	_build_parts()
	hp_max = phase1_hp
	hp = hp_max
	# arena_center = tâm sàn đấu (builder đặt gốc tọa độ) – KHÔNG lấy vị trí đứng của rồng (đáp lệch về bắc 12 m)
	visible = false


# ================================================================== API (controller / test)

func is_dead() -> bool:
	return stage == Stage.DEAD


func is_airborne() -> bool:
	return _alt > 3.0 * model_scale


func altitude() -> float:
	return _alt


func hp_ratio() -> float:
	return hp / maxf(hp_max, 1.0)


## Điểm camera / súng nên nhìn vào (ngực rồng)
func focus_point() -> Vector3:
	return global_position + Vector3.UP * (_alt + 3.0 * model_scale)


func head_position() -> Vector3:
	return _head.global_position if _head else focus_point()


## Cắt cảnh mở màn: rồng trồi lên từ dưới mép sân ở `emerge`, bay lên, bay qua sân rồi đáp xuống `land`.
## Phát `intro_step` từng bước để controller điều camera. Xong thì đứng chờ `start_fight()`.
func play_intro(emerge: Vector3, land: Vector3) -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_intro_emerge = emerge
	_intro_land = land
	global_position = Vector3(emerge.x, arena_center.y, emerge.z)
	_alt = -14.0 * model_scale
	visible = true
	_face_instant(land)
	_set_act(Act.INTRO)
	_sub = 0
	_play("air_climb_loop", 0.0)
	Sfx.play_3d(&"roar_dragon", global_position, 0.0, 0.04, 1.0)
	intro_step.emit(0)


## Cảnh xuất hiện trong Đấu trường: đang bay sẵn ở `from`, lao vào rồi đáp xuống `land` (phát `intro_step` 2, 3)
func fly_in(from: Vector3, land: Vector3) -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_intro_land = land
	_intro_k = fly_in_speed
	set_meta(&"ignore_bounds", true)
	global_position = Vector3(from.x, arena_center.y, from.z)
	_alt = hover_height * model_scale
	visible = true
	_face_instant(land)
	_set_act(Act.INTRO)
	_sub = 1
	_play("air_hover_loop", 0.0)
	Sfx.play_3d(&"roar_dragon", land, 0.0, 0.04, 1.0)


## Bỏ qua cắt cảnh (đánh lại sau khi thua): đứng sẵn ở `land`
func skip_intro(land: Vector3) -> void:
	global_position = Vector3(land.x, arena_center.y, land.z)
	_end_clip_motion(0.0)
	visible = true
	_set_act(Act.NONE)
	_play("ground_idle_loop", 0.0)


func start_fight() -> void:
	if stage != Stage.DORMANT:
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D
	visible = true
	_set_stage(Stage.P1)
	hp_max = phase1_hp
	hp = hp_max
	boss_active_changed.emit(true)
	boss_health_changed.emit(hp, hp_max)
	_steps = [&"fire", &"pant"]   # mở màn luôn là phun lửa (cắt cảnh dạy dựng đá)
	_start_idle(0.8)


## Foxy3D.find_enemies_in_sphere_skill: vùng chiêu (tâm `center`, bán kính `radius`) có nằm dưới / trên phần thân nào
## theo mặt phẳng XZ không (bỏ qua độ cao). Có → trả về 1 điểm trúng ảo cố định (đặt ngay tâm chiêu, cao bằng phần thân
## đó) để mỗi chiêu chỉ tính rồng là 1 mục tiêu.
## Điểm trúng duy nhất cho chiêu kỹ năng (Foxy3D.find_enemies_in_sphere_skill): vùng đòn phải CHẠM thân (3D) – proxy đặt
## ở mép phần thân gần nhất. `column` = true (Bão Kiếm): chỉ xét mặt phẳng XZ, vươn lên rồng trên cao.
func skill_proxy(center: Vector3, radius: float, column := false) -> Node3D:
	if not _parts_on or _proxy == null:
		return null
	var best: DragonHitPart = null
	var best_d := INF
	for part in _parts:
		var p := part.global_position
		var d := Vector2(center.x, center.z).distance_to(Vector2(p.x, p.z)) if column else center.distance_to(p)
		if d <= radius + part.radius and d < best_d:
			best = part
			best_d = d
	if best == null:
		return null
	var bp := best.global_position
	if column:
		_proxy.global_position = Vector3(center.x, bp.y, center.z)
	else:
		_proxy.global_position = bp + (center - bp).limit_length(best.radius)
	return _proxy


## DragonRockWall gọi khi trồi lên: đá có đè lên thân rồng (đang ở dưới đất) không
func rock_overlaps(pos: Vector3, half_w: float) -> bool:
	if stage == Stage.DORMANT or stage == Stage.DEAD or is_airborne():
		return false
	var p2 := Vector2(pos.x, pos.z)
	if p2.distance_to(Vector2(global_position.x, global_position.z)) < 3.0 * model_scale + half_w * 0.5:
		return true
	for part in _parts:
		if part.global_position.y - global_position.y > 3.0:
			continue
		if p2.distance_to(Vector2(part.global_position.x, part.global_position.z)) < part.radius + half_w * 0.6:
			return true
	return false


## Rồng đang ở trên trời → mở ngắm Súng (và sóng kiếm…) theo con trỏ vào thân rồng, tầm xa. Dưới đất thì tắt: Súng như mọi màn khác.
func gun_air_open() -> bool:
	return act in [Act.TAKEOFF, Act.HOVER, Act.AIR_FIRE, Act.DIVE, Act.LAND]


func _is_endless_proc() -> bool:
	var mod: Node = _player.get("combat_modifier") if _player != null else null
	return mod != null and bool(mod.call("is_processing_proc"))


## Nhận đòn (từ DragonHitPart, hoặc đá trồi trúng thân – part = null)
func take_hit(amount: float, hit_dir: Vector3, part: Node = null) -> void:
	if not _can_be_hit():
		return
	var frame := Engine.get_physics_frames()
	# Vô Tận: đòn phụ của Echo / Trang bị đã lọc mỗi rồng 1 điểm trúng → nhát nào cũng tính, không ăn vào lượt của vũ khí
	if part != null and not _is_endless_proc():
		if frame == _last_hit_frame:
			return   # 1 đòn quét trúng nhiều phần thân cùng lúc → chỉ tính 1
		_last_hit_frame = frame
	if act == Act.STAGGER or _refill_t >= 0.0:
		_spark_at(focus_point(), Color(1.0, 0.9, 0.5), 6)
		ENEMY_SFX.hit(self, true)
		return
	ENEMY_SFX.hit(self)
	_flash = 0.1
	if _tint:
		_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.55))
	var at: Vector3 = (part as Node3D).global_position if part is Node3D else focus_point()
	_spark_at(at, Color(1.0, 0.55, 0.2), 6 if amount < 60.0 else 14)
	_apply_damage(amount)


# ================================================================== máu / mốc

func _can_be_hit() -> bool:
	return stage != Stage.DORMANT and stage != Stage.DYING and stage != Stage.DEAD and not (act in [Act.NONE, Act.INTRO, Act.DYING, Act.DEATH])


func _apply_damage(amount: float) -> void:
	var nhp := hp - amount
	match stage:
		Stage.P1:
			if not _half_done and nhp <= hp_max * 0.5:
				_half_done = true
				_steps = [&"fire", &"pant"]
				# một đòn qua cả mốc 50% lẫn hết máu: lệnh hoãn này sẽ đè lên cú khuỵu chuyển pha, rồng kẹt bất tử
				if nhp > 0.0 and act in [Act.IDLE, Act.CHASE, Act.PANT]:
					_start_idle.call_deferred(0.1)
			if nhp <= 0.0:
				hp = 0.0
				boss_health_changed.emit(hp, hp_max)
				_begin_phase2()
				return
		Stage.AIR, Stage.GROUND:
			_rage = _rage or nhp <= hp_max * 0.5
			if nhp <= 0.0:
				hp = 0.0
				boss_health_changed.emit(hp, hp_max)
				_begin_dying()
				return
		Stage.P2_ROAR:
			return
	hp = maxf(nhp, 0.0)
	boss_health_changed.emit(hp, hp_max)


func _begin_phase2() -> void:
	_cancel_attack_fx()
	_shatter_blocked()
	_steps.clear()
	_end_clip_motion(0.0)
	_set_stage(Stage.P2_ROAR)
	_set_act(Act.STAGGER)
	_play("ground_death", 0.15, 1.3)   # khuỵu xuống một nhịp rồi bật lên trời
	Sfx.play_3d(&"armor_break", focus_point(), 1.0, 0.0, 0.7)
	_shake(0.25)
	_drop_heal_orb()


## Bình máu thưởng khi xong pha 1: nằm lại tới khi nhặt, giữa rồng và Foxy, tránh dòng dung nham
func _drop_heal_orb() -> void:
	if heal_orb_amount <= 0 or _player == null or get_parent() == null:
		return
	var to := _flat(_player.global_position - global_position)
	var dir := to.normalized() if to.length() > 0.5 else _fwd()
	var pos := Vector3.ZERO
	# thử lần lượt các chỗ quanh đường nối rồng – Foxy, lấy chỗ đầu tiên không có dung nham
	for i in 35:
		var a: float = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0][i % 7]
		var d: float = maxf(to.length() * 0.6, 9.0) + [0.0, -4.0, 4.0, -7.0, 8.0][floori(i / 7.0)]
		pos = _clamp_arena(global_position + dir.rotated(Vector3.UP, deg_to_rad(a)) * maxf(d, 6.0), arena_radius)
		pos.y = arena_center.y + 0.2
		if not LavaFlow.any_covers(get_tree(), pos, 1.5):
			break
	var hpk := HealthPickup.new()
	hpk.name = "BossHealOrb"
	hpk.add_to_group(&"boss_heal_orb")
	hpk.flat_heal_amount = heal_orb_amount
	hpk.lifetime = 0.0
	hpk.scale = Vector3.ONE * 2.2
	get_parent().add_child(hpk)
	hpk.global_position = pos


func _begin_land() -> void:
	_cancel_attack_fx()
	_steps.clear()
	_set_stage(Stage.GROUND)
	_set_act(Act.LAND)
	_sub = 0


## Hết máu pha 2 → cảnh chết. Foxy đang dở chiêu cuối (R) thì chờ xong chiêu rồi mới bắt đầu (chiêu có camera / cắt cảnh riêng).
func _begin_dying() -> void:
	_cancel_attack_fx()
	_shatter_blocked()
	_steps.clear()
	_air_steps.clear()
	_end_clip_motion(maxf(_alt, 0.0))
	_set_stage(Stage.DYING)
	_set_act(Act.DYING)
	_sub = -1
	_set_parts(false)
	if _alt > 1.0:
		_play("air_hurt_fall", 0.12, 0.6)
	else:
		_play("ground_death", 0.15, 1.2)
	_shake(0.3)
	Sfx.play_3d(&"armor_break", focus_point(), 1.0, 0.0, 0.7)


func _player_in_ultimate() -> bool:
	var fsm: Variant = _player.get("fsm") if _player else null
	return fsm != null and fsm.current_state is Node and String((fsm.current_state as Node).name).to_lower() == "ultimate"


func _dying_update(delta: float) -> void:
	match _sub:
		-1:
			if _anim and _t > 0.7:
				_anim.speed_scale = 0.0
			if _t < 0.25 or (not quick_death and _player_in_ultimate() and _t < 12.0):
				return
			_t = 0.0
			_die_v = 0.0
			_dash_from = global_position
			_dash_to = _clamp_arena(global_position, arena_radius + 6.0)
			_dash_to.y = arena_center.y
			var air := _alt > 1.0
			dying_started.emit(air, _dash_to)
			if air:
				_sub = 0
				_play("air_hurt_fall", 0.15)
				_anim.seek(1.5, true)
				Sfx.play_3d(&"roar_dragon", focus_point(), 0.0, 0.0, 0.8)
			elif quick_death:
				_sub = 3
				_struck = false
				_play("air_hurt_fall", 0.3)
				_anim.seek(3.0, false)
			else:
				_dying_rear()
		0:   # quẫy 0,5 s rồi rơi thẳng xuống (tự tính độ cao – rồng có thể đang bay thấp lúc lao táp)
			if _t > 0.5:
				_die_v += 45.0 * delta
				_alt = maxf(_alt - _die_v * delta, 0.0)
				global_position = global_position.lerp(_dash_to, 1.0 - exp(-4.0 * delta))
				if _anim.current_animation_position < 2.3:
					_anim.seek(2.3, true)
				elif _anim.current_animation_position > 2.95:
					_anim.speed_scale = 0.0
			if _alt <= 0.0:
				global_position = _dash_to
				_sub = 1
				_t = 0.0
				_anim.speed_scale = 1.0
				_anim.seek(3.0, true)
				_dying_impact(1.0)
		1:   # nằm bẹp
			if quick_death:
				_die()
			elif _t >= dying_lie:
				_dying_rear()
		2:   # gượng dậy, ngửa cổ gầm, lửa tắt dần trong họng
			_set_mouth_charge_fx(true, clampf(sin(clampf(_t / dying_rear, 0.0, 1.0) * PI), 0.0, 1.0) * 0.7)
			if fmod(_t, 0.4) < delta:
				_smoke_puff()
			if _t >= dying_rear:
				_set_mouth_charge_fx(false)
				_sub = 3
				_t = 0.0
				_struck = false
				_play("air_hurt_fall", 0.3)      # tư thế nằm bẹp ở cuối clip (Rig tự bù độ cao xương Origin)
				_anim.seek(3.0, false)
				dying_step.emit(2)
		3:   # đổ gục
			if not _struck and _t >= 0.28:
				_struck = true
				_dying_impact(0.8)
				_smoke_puff()
			if _tint:   # tàn lửa trong người lóe lần cuối rồi tắt
				_tint.set_shader_parameter("tint", Color(1.0, 0.35, 0.08, 0.35 * maxf(0.0, 1.0 - _t / 1.2)))
			if _t >= (0.6 if quick_death else dying_end):
				_die()


func _dying_rear() -> void:
	_sub = 2
	_t = 0.0
	_play("ground_death", 0.45, 0.85)
	_anim.seek(0.75, false)
	Sfx.play_3d(&"roar_dragon", focus_point(), 1.0, 0.0, 0.7)
	if _die_embers == null:
		_die_embers = _death_embers()
	_die_embers.global_position = global_position + Vector3.UP * 1.5
	_die_embers.rotation.y = rotation.y
	_die_embers.emitting = true
	dying_step.emit(1)


func _dying_impact(k: float) -> void:
	_shake(0.35 * k)
	Sfx.play_3d(&"hammer_knockup_slam", global_position, 1.5, 0.05, 0.7)
	_dust_ring(global_position, 11.0 * k * model_scale)
	_dust_ring(global_position + _fwd() * 4.0, 7.0 * k * model_scale)


## Tàn lửa rời khỏi thân rồng bay lên
func _death_embers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 130
	p.lifetime = 2.2
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(2.4, 1.2, 6.5)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, 1.2, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.1
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.42
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = preload("res://entities/enemies/support_fx.gd").texture(&"dot")
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	g.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	p.color_ramp = g
	p.add_to_group("xray_ignore")
	_fx.add_child(p)
	return p


## Chết hẳn: cảnh chết xong gọi vào đây (hoặc gọi thẳng – test) → nằm bẹp, báo `defeated`
func _die() -> void:
	if stage == Stage.DEAD:
		return
	_cancel_attack_fx()
	if act != Act.DYING:
		_end_clip_motion(0.0)
		_play("air_hurt_fall", 0.2)
		if _anim:
			_anim.seek(3.0, false)
	_set_act(Act.DEATH)
	if _die_embers:
		_die_embers.emitting = false
	if _tint:
		_tint.set_shader_parameter("tint", Color(0, 0, 0, 0))
	_set_parts(false)
	for s in _body_shapes:
		s.disabled = true
	boss_active_changed.emit(false)
	stage = Stage.DEAD
	stage_changed.emit(stage)
	defeated.emit()


# ================================================================== vòng xử lý

func _physics_process(delta: float) -> void:
	_clock += delta
	_t += delta
	_apply_root_motion()
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and _tint:
			_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.0))
	var want_parts := _can_be_hit() and visible
	if want_parts != _parts_on:
		_set_parts(want_parts)
	if gun_air_open() != _gun_air:
		_gun_air = not _gun_air
		for part in _parts:
			if _gun_air:
				part.add_to_group("gun_air_target")
			else:
				part.remove_from_group("gun_air_target")
	var low := _alt < 3.0 * model_scale and stage != Stage.DEAD
	for s in _body_shapes:
		s.disabled = not low or not visible
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	match act:
		Act.INTRO: _intro_update(delta)
		Act.IDLE: _idle_update(delta)
		Act.CHASE: _chase_update(delta)
		Act.HOP: _hop_update(delta)
		Act.PANT: _pant_update(delta)
		Act.CLAW: _claw_update(delta)
		Act.SLAM: _slam_update(delta)
		Act.TAIL: _tail_update(delta)
		Act.FIRE: _fire_update(delta)
		Act.METEOR: _meteor_update(delta)
		Act.STAGGER: _stagger_update(delta)
		Act.TAKEOFF: _takeoff_update(delta)
		Act.HOVER: _hover_update(delta)
		Act.AIR_FIRE: _air_fire_update(delta)
		Act.DIVE: _dive_update(delta)
		Act.LAND: _land_update(delta)
		Act.DYING: _dying_update(delta)
	# Rig bù độ lệch xương Origin của clip đang phát (kể cả lúc trộn sang clip khác sau khi cất cánh / đáp / ngã)
	# → thân rồng luôn ở đúng độ cao gameplay `_alt`, không tụt xuống đất / chui lên khi đổi clip
	_rig.position.y = _alt - _origin_off()


## Trong clip cất cánh / đáp / ngã: độ cao gameplay theo xương Origin (Rig đứng yên ở `_alt_base`)
func _apply_root_motion() -> void:
	if not _clip_motion or not _rm_ok or _skel == null:
		return
	# clip nâng / hạ đúng 20 m (đơn vị model); bay thấp hơn (`hover_height` < 20) thì rút theo tỉ lệ
	_alt = _alt_base + _origin_off() * hover_height / 20.0


## Độ lệch độ cao hiện tại của xương Origin (đã nhân model_scale)
func _origin_off() -> float:
	if not _rm_ok or _skel == null:
		return 0.0
	return (_skel.get_bone_pose_position(_origin_idx).y - _origin_rest_y) * model_scale


func _begin_clip_motion(base: float) -> void:
	_alt_base = base
	_clip_motion = _rm_ok


## Hết clip: chốt độ cao vào Rig, xương Origin về 0 ở clip tiếp theo (phát với blend 0 để không giật)
func _end_clip_motion(final_alt: float) -> void:
	_clip_motion = false
	_alt = final_alt
	_rig.position.y = final_alt - _origin_off()


# ------------------------------------------------------------------ cắt cảnh

func _intro_update(delta: float) -> void:
	var H := hover_height * model_scale
	match _sub:
		0:   # trồi lên từ dưới mép sân, bay vọt lên
			_alt = move_toward(_alt, H, 11.0 * delta)
			if _alt >= H - 0.01:
				_sub = 1
				_t = 0.0
				_play("air_hover_loop", 0.3)
				intro_step.emit(1)
		1:   # bay qua sân tới chỗ đáp
			_face(_player.global_position if _player else _intro_land, delta)
			var to := _intro_land - global_position
			to.y = 0.0
			var step := air_speed * 1.2 * _intro_k * _intro_k * delta
			if to.length() <= step:
				global_position = Vector3(_intro_land.x, global_position.y, _intro_land.z)
				remove_meta(&"ignore_bounds")
				if _t > 1.0 / _intro_k:
					_sub = 2
					_t = 0.0
					_begin_clip_motion(_alt - hover_height * model_scale)
					_play_back("ground_takeoff")
					_anim.speed_scale = _intro_k
					intro_step.emit(2)
			else:
				global_position += to.normalized() * step
		2:   # đáp xuống (ground_takeoff phát ngược – root motion hạ độ cao)
			if _player:
				_face(_player.global_position, delta)
			if _t >= _clip_len("ground_takeoff") / _intro_k:
				_settle_ground()
				_play("ground_idle_loop", 0.25)
				Sfx.play_3d(&"roar_dragon", focus_point(), 1.0, 0.0, 1.0)
				_sub = 3
				_t = 0.0
		3:
			if _t > 0.8 / _intro_k:
				_sub = 4
				intro_step.emit(3)


# ------------------------------------------------------------------ dưới đất

func _start_idle(wait: float) -> void:
	_set_act(Act.IDLE)
	_wait = wait
	_play("ground_idle_loop", 0.25)


func _idle_update(delta: float) -> void:
	if _player:
		_gface(_player.global_position, delta)
	if _t >= _wait:
		_ground_decide()


func _ground_decide() -> void:
	if _player == null:
		_start_idle(0.5)
		return
	if _steps.is_empty():
		_steps.assign(LOOP_GROUND if stage == Stage.GROUND else (LOOP_LOW if _half_done else LOOP_HIGH))
	var step: StringName = _steps.pop_front()
	match step:
		&"lunge", &"claw", &"slam", &"tail":
			_want = step
			if _in_reach(step):
				_start_melee(step)
			else:
				_set_act(Act.CHASE)
				_play("ground_walk_loop", 0.2, 1.3)
		&"fire":
			if _flat_dist(_player.global_position) < hop_if_closer * model_scale and _fire_count > 0:
				_start_hop()
			else:
				_start_fire()
		&"takeoff":
			_set_stage(Stage.AIR)
			_start_takeoff()
		&"meteor":   # nhảy lùi trước: rồng đứng đè lên Foxy thì không thấy vòng báo mà né
			if _flat_dist(_player.global_position) < hop_if_closer * model_scale:
				_start_hop(true)
			else:
				_start_meteor()
		_:
			_start_pant()


## Xoay người theo tốc độ đánh dưới đất
func _gface(p: Vector3, delta: float, k := 1.0) -> void:
	_face(p, delta * k * ground_turn_speed / maxf(turn_speed, 0.01))


## Đã đủ gần để ra đòn `step` chưa (tính cả quãng phóng / bước tới của đòn đó)
func _in_reach(step: StringName) -> bool:
	var d := _flat_dist(_player.global_position)
	if step == &"tail":
		return d <= tail_trigger * model_scale
	var r := lunge_trigger if step == &"lunge" else claw_range * 0.7 + melee_step
	return d <= r * model_scale and _facing_error(_player.global_position) < deg_to_rad(35.0)


func _start_melee(step: StringName) -> void:
	match step:
		&"slam":
			_start_slam()
		&"tail":
			_start_tail()
		&"claw":
			_start_claw(false)
		_:
			_start_claw(true)


func _after_attack() -> void:
	_cancel_attack_fx()
	_shatter_blocked()
	_start_idle(step_gap)


func _chase_update(delta: float) -> void:
	if _player == null:
		return
	_gface(_player.global_position, delta)
	if _in_reach(_want):
		_start_melee(_want)
		return
	# đuổi mãi không tới (Foxy chạy vòng / đứng sát rìa) → chồm luôn từ xa
	if _t >= chase_max and _facing_error(_player.global_position) < deg_to_rad(35.0):
		_start_claw(true)
		return
	if _facing_error(_player.global_position) < deg_to_rad(50.0):
		_move_flat(_fwd() * move_speed * model_scale * delta)


## Phóng / bước tới trong `_dash_len` giây cuối trước khi ra đòn: hướng và đích khóa lúc bật
func _dash_update() -> void:
	var t0 := _windup - _dash_len
	if _t < t0 or _player == null:
		return
	if _dash_from == Vector3.INF:
		_dash_from = global_position
		var d := _flat_dist(_player.global_position)
		var n := clampf(d - 4.0 * model_scale + (2.5 if _lunging else 0.8), 0.0, _reach * model_scale)
		_dash_to = _clamp_arena(global_position + _fwd() * n, arena_radius + melee_overreach)
		if _lunging:
			_pitch_to(-0.05, 0.12)
			Sfx.play_3d(&"dash", global_position, 3.0, 0.04, 0.55)
			_dust_ring(global_position, 4.0 * model_scale)
	var k := clampf((_t - t0) / _dash_len, 0.0, 1.0)
	global_position = _dash_from.lerp(_dash_to, 1.0 - pow(1.0 - k, 2.0))
	if _lunging and fmod(_t, 0.1) < get_physics_process_delta_time():
		_dust_ring(global_position, 2.6 * model_scale)


# ------------------------------------------------------------------ nhảy lùi / thở dốc / thiên thạch

## Nhảy lùi (vỗ cánh) ra xa Foxy – báo hiệu sắp ra chiêu tầm xa (phun lửa / mưa thiên thạch). Sau lưng hết sân thì lách chéo sang chỗ còn trống.
func _start_hop(then_meteor := false) -> void:
	_set_act(Act.HOP)
	_hop_meteor = then_meteor
	_hop_from = global_position
	var away := _flat(global_position - _player.global_position)
	away = away.normalized() if away.length() > 0.5 else -_fwd()
	var best := -1.0
	for a: float in [0.0, 50.0, -50.0, 95.0, -95.0]:
		var p := _clamp_arena(global_position + away.rotated(Vector3.UP, deg_to_rad(a)) * hop_dist * model_scale, arena_radius - 3.0)
		var sc := _flat(p - _player.global_position).length() - absf(a) * 0.02
		if sc > best:
			best = sc
			_hop_to = p
	_play("air_hover_loop", 0.12, 1.8)
	Sfx.play_3d(&"fan_wind_wave", focus_point(), 0.0, 0.05, 0.7)
	_dust_ring(global_position, 5.0 * model_scale)


func _hop_update(delta: float) -> void:
	var k := clampf(_t / hop_time, 0.0, 1.0)
	global_position = _hop_from.lerp(_hop_to, smoothstep(0.0, 1.0, k))
	_alt = sin(k * PI) * hop_height * model_scale
	_gface(_player.global_position, delta, 1.5)
	if k >= 1.0:
		_alt = 0.0
		_dust_ring(global_position, 5.0 * model_scale)
		_shake(0.12)
		Sfx.play_3d(&"hammer_slam", global_position, -4.0, 0.05, 0.75)
		if _hop_meteor:
			_start_meteor()
		else:
			_start_fire()


## Thở dốc: cúi đầu, hông xẹp, khói phả ra miệng – khoảng để người chơi phản công
func _start_pant() -> void:
	_set_act(Act.PANT)
	_wait = pant_time_low if _half_done else pant_time_high
	_play("ground_death", 0.35, 1.4)


func _pant_update(delta: float) -> void:
	# giữ tư thế cúi đầu của clip ngã (0,55–0,85 s), phập phồng theo nhịp thở
	if _t > 0.5 and _anim:
		_anim.speed_scale = 0.0
		_anim.seek(0.7 + 0.13 * sin(_t * 5.0), true)
	if fmod(_t, 0.55) < delta:
		_smoke_puff()
	if _t >= _wait:
		_start_idle(step_gap)


func _smoke_puff() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0      # hạt chưa tới lượt bị vẽ thành chấm đen → bung cả 6 hạt một lúc
	p.amount = 6
	p.lifetime = 1.0
	p.direction = (_fwd() + Vector3.UP * 0.5).normalized()
	p.spread = 18.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, 1.5, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.8
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.9
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = preload("res://entities/enemies/support_fx.gd").texture(&"dot")
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(0.75, 0.68, 0.64, 0.55))
	g.set_color(1, Color(0.4, 0.36, 0.35, 0.0))
	p.color_ramp = g
	_fx.add_child(p)
	p.global_position = _mouth_pos() + _fwd() * 0.8
	p.emitting = true
	get_tree().create_timer(1.8).timeout.connect(p.queue_free)


## Mưa thiên thạch: ngửa đầu phun lửa lên trời `meteor_cast` s rồi đứng yên chờ hết mưa
func _start_meteor() -> void:
	_set_act(Act.METEOR)
	_sub = 0
	_play("ground_attack_wind_blast", 0.2, 0.9)
	Sfx.play_3d(&"roar_dragon", _mouth_pos(), 0.0, 0.03, 0.85)
	_meteor_seen += 1
	if not quick_death:
		get_tree().call_group("hud", "flash_message", "Mưa thiên thạch! Đá không đỡ được – chạy khỏi vòng đỏ!", 3.0)
	elif _meteor_seen == 1:   # Vô Tận: nhắc ngắn, một lần
		get_tree().call_group("hud", "flash_message", "Mưa thiên thạch – chạy khỏi vòng đỏ!", 2.0)


func _meteor_update(delta: float) -> void:
	if _sub == 0:
		if _t >= 0.65:
			if _anim:
				_anim.speed_scale = 0.02      # giữ đầu ngửa
			var up := (Vector3.UP + _fwd() * 0.28).normalized()
			_set_fire_fx(true, _mouth_pos(), up, 46.0 * model_scale)
		if _t >= meteor_cast:
			_sub = 1
			_set_fire_fx(false)
			_play("ground_idle_loop", 0.4)
			_rain = METEOR_RAIN.new()
			_rain.boss = self
			_rain.player = _player
			_rain.center = arena_center
			_rain.floor_r = meteor_floor_radius
			_rain.radius = meteor_radius
			_rain.waves = meteor_waves
			_rain.damage = meteor_damage
			_fx.add_child(_rain)
		return
	_gface(_player.global_position, delta, 0.5)
	if _rain == null or not is_instance_valid(_rain) or _rain.is_done():
		_stop_rain()
		_start_idle(0.05)


func _stop_rain() -> void:
	if _rain and is_instance_valid(_rain):
		_rain.queue_free()
	_rain = null


## Hết máu pha 1: khuỵu một nhịp rồi bay thẳng lên trời
func _stagger_update(_delta: float) -> void:
	if _t < stagger_time:
		return
	_set_stage(Stage.AIR)
	hp_max = phase2_hp
	hp = hp_max
	_refill_t = 0.0
	_start_takeoff()


## Ngả cả thân (rad): + ngửa ra sau, − chồm tới
func _pitch_to(a: float, sec: float) -> void:
	if _pitch_tw:
		_pitch_tw.kill()
	_pitch_tw = create_tween()
	_pitch_tw.tween_property(_rig, "rotation:x", a, sec)


## Bắt đầu clip đòn đánh: tới mốc ra đòn `hit_ct` (giây clip) chậm thêm `extra` giây so với tốc độ `speed`
func _begin_warned(clip: String, speed: float, hit_ct: float, extra: float) -> void:
	_ct = 0.0
	_ct_hit = hit_ct
	_ct_speed = speed
	_ct_slow = hit_ct / (hit_ct / maxf(speed, 0.01) + extra) if hit_ct > 0.0 else speed
	_play(clip, 0.12, _ct_slow)


func _tick_ct(delta: float) -> float:
	var before := _ct < _ct_hit
	_ct += delta * (_ct_slow if before else _ct_speed)
	if before and _ct >= _ct_hit and _anim:
		_anim.speed_scale = _ct_speed
	return _ct


func _start_claw(lunge := false) -> void:
	_set_act(Act.CLAW)
	_struck = false
	_claw_cue_done = false
	_lunging = lunge
	_dash_from = Vector3.INF
	_reach = lunge_dist if lunge else melee_step
	_dash_len = lunge_dash if lunge else 0.35
	_windup = lunge_windup if lunge else claw_windup
	var hit := _clip_len("ground_attack_claw_swipe_r") * claw_hit_ratio
	_begin_warned("ground_attack_claw_swipe_r", 1.0, hit, _windup - hit)
	if lunge:   # rướn người lấy đà
		_pitch_to(0.07, _windup - _dash_len - 0.05)
		Sfx.play_3d(&"roar_dragon", focus_point(), -3.0, 0.05, 1.3)


func _claw_update(delta: float) -> void:
	var Lc := _clip_len("ground_attack_claw_swipe_r")
	var ct := _tick_ct(delta)
	if _dash_from == Vector3.INF and not _struck and _player:
		_gface(_player.global_position, delta)
	# 1 nhịp vung tay báo hiệu rõ (chớp nhẹ ở móng vuốt tay phải lúc giơ cao)
	if not _claw_cue_done and ct >= Lc * 0.14:
		_claw_cue_done = true
		_claw_windup_cue(_hand_r)
	if not _struck:
		_dash_update()
	if not _struck and ct >= Lc * claw_hit_ratio:
		_struck = true
		_pitch_to(0.0, 0.3)
		_shake(0.2 if _lunging else 0.12)
		Sfx.play_3d(&"hammer_swing", focus_point(), 1.5, 0.06, 0.72)
		if _player and _in_sector(_player.global_position, claw_range * model_scale, lunge_half_angle if _lunging else claw_half_angle):
			_hurt_player(lunge_damage if _lunging else claw_damage, _fwd())
	if ct >= Lc * 0.78:
		_after_attack()


## Đập mạnh 2 tay: 1 clip có 2 lần tay chạm đất (`slam_hit_ratios`) – mỗi lần đều gây sát thương
func _start_slam() -> void:
	_set_act(Act.SLAM)
	_sub = 0
	_claw_cue_done = false
	_lunging = false
	_dash_from = Vector3.INF
	_reach = melee_step
	_dash_len = 0.35
	_windup = slam_windup
	var hit := _clip_len("ground_attack_double_slam") * slam_hit_ratios[0]
	_begin_warned("ground_attack_double_slam", 1.0, hit, _windup - hit)


func _slam_update(delta: float) -> void:
	var Lc := _clip_len("ground_attack_double_slam")
	var ct := _tick_ct(delta)
	var next_hit := slam_hit_ratios[_sub] * Lc if _sub < slam_hit_ratios.size() else INF
	if (_dash_from == Vector3.INF or _sub == 1) and ct < next_hit - 0.15 and _player:
		_gface(_player.global_position, delta, 0.8)
	if _sub == 0:
		_dash_update()
	if not _claw_cue_done and ct >= Lc * 0.08:
		_claw_cue_done = true
		_claw_windup_cue(_hand_l)
		_claw_windup_cue(_hand_r)
	if ct >= next_hit:
		_sub += 1
		var c := _slam_center()
		_shake(0.3)
		_dust_ring(c, slam_radius * model_scale)
		Sfx.play_3d(&"hammer_slam", c, 1.0, 0.05, 0.7)
		if _player and _flat(_player.global_position - c).length() <= slam_radius * model_scale:
			_hurt_player(slam_damage, _player.global_position - c)
	if ct >= Lc * 0.8:
		_sub = 0
		_after_attack()


func _slam_center() -> Vector3:
	return global_position + _fwd() * slam_reach * model_scale


## QUẬT ĐUÔI: vểnh đuôi, vặn người sang một bên → xoay trọn 1 vòng, đuôi quét sát đất quanh rồng tới `tail_range` m.
## Né bằng NHẢY (đuôi lướt qua dưới chân) hoặc chạy ra ngoài tầm. Đá Búa bị quét trúng thì vỡ – không chắn được đòn này.
func _start_tail() -> void:
	_set_act(Act.TAIL)
	_sub = 0
	_struck = false
	_tail_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_tail_prev = INF
	if _tail:
		_tail.set("yaw", 0.0)
		_tail.set("drop", 0.0)
		_tail.set("lift", 0.0)
		_tail.active = true
	_play("ground_idle_loop", 0.2)
	_pitch_to(-0.07, tail_windup * 0.6)      # chúi người trước, hông + đuôi nhấc lên
	Sfx.play_3d(&"roar_dragon", focus_point(), -4.0, 0.04, 1.35)
	_tail_seen += 1
	if _tail_seen <= 2:
		get_tree().call_group("hud", "flash_message", "Rồng quật đuôi – NHẢY lên để né!", 1.8)


func _tail_update(delta: float) -> void:
	var s := _tail_side
	match _sub:
		0:   # lấy đà
			var k := clampf(_t / tail_windup, 0.0, 1.0)
			if k < 0.55 and _player:
				_gface(_player.global_position, delta)
				_tail_yaw = rotation.y
			else:
				rotation.y = _tail_yaw - s * 0.55 * smoothstep(0.55, 1.0, k)
			_tail_pose(-s * 0.9 * smoothstep(0.1, 0.9, k), 0.0, 0.75 * smoothstep(0.0, 0.6, k) * (1.0 - smoothstep(0.85, 1.0, k)))
			if k >= 1.0:
				_sub = 1
				_t = 0.0
				_pitch_to(0.0, 0.2)
				_play("ground_walk_loop", 0.1, 2.6)
				Sfx.play_3d(&"dash", focus_point(), 4.0, 0.04, 0.5)
				Sfx.play_3d(&"hammer_swing", focus_point(), 3.0, 0.04, 0.55)
				_set_tail_dust(true)
		1:   # xoay 1 vòng
			var k := clampf(_t / tail_spin, 0.0, 1.0)
			var e := lerpf(k, smoothstep(0.0, 1.0, k), 0.6)
			rotation.y = _tail_yaw + s * lerpf(-0.55, TAU, e)
			_tail_pose(-s * lerpf(0.9, 1.25, sin(k * PI)), smoothstep(0.0, 0.12, k), 0.0)
			_tail_sweep(s)
			if k >= 1.0:
				_sub = 2
				_t = 0.0
				rotation.y = wrapf(_tail_yaw, -PI, PI)
				_set_tail_dust(false)
				_play("ground_idle_loop", 0.25)
		2:   # đuôi văng theo đà rồi về chỗ
			var k := clampf(_t / tail_recover, 0.0, 1.0)
			_tail_pose(s * lerpf(-0.9, 0.0, k) + s * 0.45 * sin(k * PI), 1.0 - smoothstep(0.3, 1.0, k), 0.0)
			if k >= 1.0:
				_after_attack()


func _tail_pose(yaw: float, drop: float, lift: float) -> void:
	if _tail:
		_tail.set("yaw", yaw)
		_tail.set("drop", drop)
		_tail.set("lift", lift)


## Hướng (rad) của đoạn đuôi ở cách tâm rồng `d` m; INF nếu đuôi không tới đó
func _tail_angle_at(d: float) -> float:
	var pts: PackedVector3Array = _tail.get("points") if _tail else PackedVector3Array()
	for i in range(1, pts.size()):
		var a := _flat(pts[i - 1] - global_position)
		var b := _flat(pts[i] - global_position)
		if (i == 1 and d <= a.length()) or (a.length() <= d and d <= b.length()):
			var p := a if i == 1 and d <= a.length() else a.lerp(b, inverse_lerp(a.length(), b.length(), d))
			return atan2(p.x, p.z)
	return INF


## Đuôi quét nhanh (cả chục độ mỗi bước) → xét cung vừa quét qua từ bước trước, không xét khoảng cách tức thời
func _tail_sweep(s: float) -> void:
	var pts: PackedVector3Array = _tail.get("points") if _tail else PackedVector3Array()
	if pts.size() > 10 and _tail_dust:
		_tail_dust.global_position = pts[10] * Vector3(1, 0, 1) + Vector3.UP * (arena_center.y + 0.4)
	for rock in get_tree().get_nodes_in_group("dragon_rock"):
		var rd := _flat((rock as Node3D).global_position - global_position)
		if rd.length() > tail_range * model_scale:
			continue
		var ra := _tail_angle_at(rd.length())
		if ra != INF and absf(wrapf(atan2(rd.x, rd.z) - ra, -PI, PI)) < 0.35 and rock.has_method("shatter"):
			rock.call("shatter")
	if _player == null:
		return
	var to := _flat(_player.global_position - global_position)
	var now := _tail_angle_at(to.length())
	var prev := _tail_prev
	_tail_prev = now
	if _struck or now == INF or prev == INF or to.length() > tail_range * model_scale:
		return
	var pa := atan2(to.x, to.z)
	var arc := wrapf((now - prev) * s, -PI, PI)                      # cung vừa quét (theo chiều xoay)
	var at := wrapf((pa - prev) * s, -PI, PI)                        # Foxy nằm đâu trên cung đó
	var pad := 0.6 / maxf(to.length(), 1.0)
	if at < -pad or at > arc + pad or arc <= 0.0:
		return
	if _player.global_position.y - arena_center.y > tail_clear:
		return
	_struck = true
	_shake(0.3)
	Sfx.play_3d(&"hammer_slam", _player.global_position, 0.0, 0.05, 1.1)
	_hurt_player(tail_damage, to.normalized() + Vector3.UP.cross(to.normalized()) * s)


func _set_tail_dust(on: bool) -> void:
	if _tail_dust == null:
		if not on:
			return
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 170
		p.lifetime = 0.7
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 2.8
		p.direction = Vector3.UP
		p.spread = 60.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.5
		p.gravity = Vector3(0, 0.5, 0)
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.4
		var q := QuadMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = preload("res://entities/enemies/support_fx.gd").texture(&"dot")
		q.material = m
		p.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(0.72, 0.62, 0.55, 0.6))
		g.set_color(1, Color(0.5, 0.43, 0.4, 0.0))
		p.color_ramp = g
		_fx.add_child(p)
		_tail_dust = p
	_tail_dust.emitting = on


## Chạy bụi một lượt dưới sàn lúc vào màn: hạt kích hoạt lần đầu bị vẽ thành chấm đen đặc, chạy trước thì lúc đánh không còn
func _warm_particles() -> void:
	_die_embers = _death_embers()
	_die_embers.global_position = arena_center + Vector3.DOWN * 25.0
	_die_embers.emitting = true
	_set_tail_dust(true)
	_tail_dust.global_position = arena_center + Vector3.DOWN * 25.0
	await get_tree().create_timer(1.0).timeout
	if act != Act.TAIL:
		_set_tail_dust(false)
	await get_tree().create_timer(1.6).timeout
	if act != Act.DYING:
		_die_embers.emitting = false


func _start_fire() -> void:
	_set_act(Act.FIRE)
	_fire_count += 1
	var demo := not _fire_demo_done and stage == Stage.P1
	_fire_warn = fire_demo_warn if demo else (fire_extra_warn_low if _half_done else fire_extra_warn)
	var L := _clip_len("ground_attack_fire_breath")
	var on_t := L * fire_on_ratio
	# lấy hơi chậm lại và tụ lửa quanh miệng trong _fire_warn giây (không vẽ đường đỏ trên đất)
	_play("ground_attack_fire_breath", 0.2, on_t / (on_t + _fire_warn))
	_fire_ct = 0.0
	_fire_dir = _fwd()
	_sweep = 0.0
	_sweep_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_set_mouth_charge_fx(true, 0.0)
	Sfx.play_3d(&"roar_dragon", _mouth_pos(), -3.0, 0.05, 1.2)
	if demo:
		_fire_demo_done = true
		first_fire_demo_started.emit()
	elif stage == Stage.P1:
		fire_charging.emit(_fire_count)
	if fire_natural_rocks:
		_raise_shelter()


## Đá trồi lên cho Foxy nấp lửa: giữa Foxy và rồng, lệch sang bên để phải chạy vào; đang sát rồng thì trồi phía sau Foxy.
## Chỗ đó ngoài sân / đè lên thân rồng thì vòng sang hướng khác. Đã có đá cách rồng đủ xa thì thôi.
func _raise_shelter() -> void:
	if _player == null or get_parent() == null:
		return
	for r in get_tree().get_nodes_in_group("dragon_rock"):
		if is_instance_valid(r) and not bool(r.get("_broken")) and _flat_dist((r as Node3D).global_position) > 4.0 * model_scale:
			return
	var away := _flat(_player.global_position - global_position)
	var d := away.length()
	away = away / d if d > 0.5 else _fwd()
	var near := 13.0 * model_scale
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var pos := _clamp_arena(global_position + away * near, arena_radius - 3.0)
	var found := false
	for dist: float in [maxf(d - 2.5, near), near]:
		for off: float in [2.5 / dist, -2.5 / dist, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
			var p := global_position + away.rotated(Vector3.UP, off * side) * dist
			if _flat(p - arena_center).length() <= arena_radius + 4.0 and not rock_overlaps(p, 2.0):
				pos = p
				found = true
				break
		if found:
			break
	pos.y = arena_center.y
	DragonRockWall.spawn(get_parent(), pos, _flat(global_position - pos), _player)
	if _fire_count <= 2:
		get_tree().call_group("hud", "flash_message", "Rồng tụ lửa – nấp sau tảng đá!", 2.0)


func _fire_update(delta: float) -> void:
	var L := _clip_len("ground_attack_fire_breath")
	var on_t := L * fire_on_ratio
	# thời gian clip (lấy hơi chạy chậm + tụ lửa quanh miệng, phun chạy tốc độ thường)
	var was_before := _fire_ct < on_t
	_fire_ct += delta * (on_t / (on_t + _fire_warn) if was_before else 1.0)
	if _fire_ct < on_t:
		_set_mouth_charge_fx(true, clampf(_fire_ct / maxf(on_t, 0.01), 0.0, 1.0))
	if was_before and _fire_ct >= on_t:
		_set_mouth_charge_fx(false)
		if _anim:
			_anim.speed_scale = 1.0
		_flame_t = 0.0
	if _player:
		var wide := _half_done
		var track := fire_track_speed_low if wide else fire_track_speed
		rotation.y -= _sweep
		_face(_player.global_position, delta * ((track if _fire_ct > on_t else ground_turn_speed) / maxf(turn_speed, 0.01)))
		if wide:   # quét rộng: nghiêng sang một bên lúc sắp phun rồi vung qua Foxy sang bên kia
			var a := deg_to_rad(fire_sweep_deg) * _sweep_side
			_sweep = a * smoothstep(0.6, 1.0, _fire_ct / on_t) if _fire_ct < on_t \
				else lerpf(a, -a, clampf((_fire_ct - on_t) / (L * fire_off_ratio - on_t), 0.0, 1.0))
			rotation.y += _sweep
	var on := _fire_ct >= on_t and _fire_ct <= L * fire_off_ratio
	if on:
		_flame_sfx(delta)
		var origin := _mouth_pos()
		_fire_dir = _fwd()
		var rock: Node3D = null
		if _player and _in_sector(_player.global_position, fire_range * model_scale, fire_half_angle, origin):
			rock = _shelter(origin, _player.global_position) as Node3D
			if rock:
				rock.call("mark_blocked")
				if not _blocked_rocks.has(rock):
					_blocked_rocks.append(rock)
			else:
				BurnStatus.scorch(_player, fire_tick_damage, 0.35)
		# đá chắn: luồng lửa dừng ở mặt đá rồi tách sang hai bên
		var length := _flat(rock.global_position - origin).length() + 0.5 if rock else fire_range * model_scale
		_set_split_fx(rock, origin)
		_set_fire_fx(true, origin, _fire_dir + Vector3.DOWN * (0.12 if rock == null else 1.0 / maxf(length, 6.0)), length)
	else:
		_set_fire_fx(false)
	if _fire_ct >= L:
		_after_attack()


# ------------------------------------------------------------------ cất cánh / đáp / trên không

func _start_takeoff() -> void:
	_set_act(Act.TAKEOFF)
	_begin_clip_motion(_alt)
	_play("ground_takeoff", 0.2)
	Sfx.play_3d(&"fan_wind_wave", focus_point(), 2.0, 0.0, 0.6)
	ENEMY_SFX.act(self, ENEMY_SFX.FLAP, 0.6, 0.0)


func _takeoff_update(delta: float) -> void:
	if _refill_t >= 0.0:   # thanh máu pha 2 đầy dần trong lúc bay lên (miễn sát thương)
		_refill_t += delta
		var k := clampf(_refill_t / (_clip_len("ground_takeoff") * 0.9), 0.0, 1.0)
		boss_health_changed.emit(hp_max * k, hp_max)
		if k >= 1.0:
			_refill_t = -1.0
	if _t >= _clip_len("ground_takeoff"):
		_end_clip_motion(_alt_base + hover_height * model_scale)
		_play("air_hover_loop", 0.0)
		_set_act(Act.HOVER)
		_air_cd = 0.8
		_air_steps.assign(AIR_LOOP)


func _hover_update(delta: float) -> void:
	_hover_move(delta)
	if _player:
		_face(_player.global_position, delta)
	_air_cd -= delta
	if _air_cd <= 0.0:
		if _air_steps.is_empty():
			_begin_land()
		elif _air_steps.pop_front() == &"dive":
			_start_dive()
		else:
			_start_air_fire()


func _hover_move(delta: float) -> void:
	var H := hover_height * model_scale
	_alt = move_toward(_alt, H, climb_speed * delta)
	if _player == null:
		return
	var away := _flat(global_position - _player.global_position)
	if away.length() < 0.5:
		away = -_fwd()
	if air_side != Vector3.ZERO:
		away = air_side
	var goal := _player.global_position + away.normalized() * hover_distance * model_scale
	goal = _clamp_arena(goal, arena_radius + 4.0)
	var to := _flat(goal - global_position)
	var step := air_speed * model_scale * delta
	if to.length() > step:
		global_position += to.normalized() * step
	else:
		global_position += to


func _air_gap() -> float:
	if _air_steps.is_empty():   # xong lượt bay → đáp ngay
		return 0.6
	return air_gap_c if _rage else air_gap_a


func _start_air_fire() -> void:
	_set_act(Act.AIR_FIRE)
	_sub = 0
	_play("air_fire_breath_start", 0.2)
	var fwd := _fwd()
	_patch_pos = Vector3(global_position.x, arena_center.y, global_position.z) + fwd * 6.0 * model_scale
	var sc := air_fire_scale_c if _rage else 1.0
	_patch = _make_fire_patch(air_fire_patch_radius * sc)
	_fx.add_child(_patch)
	_patch.global_position = _patch_pos
	_patch.visible = false


## Tiếng phun lửa dài ~2,4 s: còn đang phun thì phát gối đầu
func _flame_sfx(delta: float) -> void:
	_flame_t -= delta
	if _flame_t <= 0.0:
		_flame_t = 1.8
		Sfx.play_3d(ENEMY_SFX.FIRE, _mouth_pos(), 0.0, 0.04, 0.8)


func _air_fire_update(delta: float) -> void:
	_alt = move_toward(_alt, hover_height * model_scale, climb_speed * delta)
	if _player:
		_face(_player.global_position, delta * 0.8)
	var start_len := _clip_len("air_fire_breath_start")
	var sc := air_fire_scale_c if _rage else 1.0
	var dur := air_fire_time * (1.35 if _rage else 1.0)
	if _sub == 0:
		_set_mouth_charge_fx(true, clampf(_t / maxf(start_len, 0.01), 0.0, 1.0))
	if _sub == 0 and _t >= start_len:
		_set_mouth_charge_fx(false)
		_sub = 1
		_t = 0.0
		_play("air_fire_breath_loop", 0.0)
		_flame_t = 0.0
		if _patch:
			_patch.visible = true
	if _sub == 1:
		if dur - _t > 0.6:
			_flame_sfx(delta)
		# vệt lửa trên đất bò dần về phía Foxy
		if _player:
			var to := _flat(_player.global_position - _patch_pos)
			var step := air_fire_patch_speed * delta
			_patch_pos += to.normalized() * minf(step, to.length())
		if _patch:
			_patch.global_position = _patch_pos + Vector3.UP * 0.05
		var mouth := _mouth_pos()
		_set_fire_fx(true, mouth, (_patch_pos - mouth).normalized(), mouth.distance_to(_patch_pos))
		if _player and _flat(_player.global_position - _patch_pos).length() <= air_fire_patch_radius * sc:
			var rock := _shelter(Vector3(global_position.x, 0, global_position.z), _player.global_position)
			if rock:
				rock.call("mark_blocked")
				if not _blocked_rocks.has(rock):
					_blocked_rocks.append(rock)
			else:
				BurnStatus.scorch(_player, int(fire_tick_damage * (1.25 if _rage else 1.0)), 0.35)
		if _t >= dur:
			_cancel_attack_fx()
			_shatter_blocked()
			_play("air_hover_loop", 0.3)
			_set_act(Act.HOVER)
			_air_cd = _air_gap()


func _start_dive() -> void:
	if _player == null:
		_set_act(Act.HOVER)
		return
	_set_act(Act.DIVE)
	_sub = 0
	_play("air_dive_start", 0.2)
	_dive_target = Vector3(_player.global_position.x, arena_center.y, _player.global_position.z)
	Sfx.play_3d(&"roar_dragon", focus_point(), -3.0, 0.05, 1.3)


func _dive_update(delta: float) -> void:
	var low := dive_low * model_scale
	match _sub:
		0:   # lấy đà – khóa mục tiêu
			_face(_dive_target, delta * 2.0)
			if _t >= _clip_len("air_dive_start"):
				_sub = 1
				_t = 0.0
				_dive_from = Vector3(global_position.x, _alt, global_position.z)
				_play("air_dive_loop", 0.1)
		1:   # lao xuống: dừng trước điểm táp sao cho đầu chạm đúng vòng đỏ
			_face(_dive_target, delta)
			var head_off := _flat(head_position() - global_position).length()
			var dir := _flat(_dive_target - global_position)
			var dist := dir.length() - head_off
			var step := dive_speed * model_scale * delta
			if dist > 0.2:
				global_position += dir.normalized() * minf(step, dist)
			# hạ độ cao tỉ lệ theo quãng đường còn lại
			var total := maxf(Vector2(_dive_from.x - _dive_target.x, _dive_from.z - _dive_target.z).length() - head_off, 0.5)
			var k := clampf(1.0 - maxf(dist, 0.0) / total, 0.0, 1.0)
			_alt = lerpf(_dive_from.y, low, k)
			if dist <= 0.2 or _t > 3.0:
				_sub = 2
				_t = 0.0
				_struck = false
				_play("air_dive_bite", 0.1)
		2:   # TÁP
			if not _struck and _t >= bite_time:
				_struck = true
				_shake(0.2)
				Sfx.play_3d(&"hammer_slam", head_position(), 1.0, 0.05, 1.3)
				if _player and _flat(_player.global_position - head_position()).length() <= bite_radius * model_scale \
						and absf(_player.global_position.y - global_position.y) < 4.0:
					_hurt_player(dive_damage, _fwd())
			if _t >= _clip_len("air_dive_bite"):
				_sub = 4 if air_rest_time > 0.0 else 3
				_t = 0.0
				if _sub == 4:
					_play("ground_idle_loop", 0.35, 0.7)
				else:
					_play("air_climb_loop", 0.2)
		3:   # bay lên lại hover_height
			_alt = move_toward(_alt, hover_height * model_scale, climb_speed * model_scale * delta)
			global_position += -_fwd() * air_speed * 0.4 * model_scale * delta
			global_position = _clamp_arena(global_position, arena_radius + 4.0)
			if _alt >= hover_height * model_scale - 0.05:
				_play("air_hover_loop", 0.25)
				_set_act(Act.HOVER)
				_air_cd = _air_gap()
		4:   # đuối sức: đáp xuống đứng thở cho cận chiến đánh; hết lượt bay thì ở lại dưới đất luôn
			_alt = move_toward(_alt, 0.0, climb_speed * delta)
			if _t >= air_rest_time:
				if _air_steps.is_empty():
					_alt = 0.0
					_set_stage(Stage.GROUND)
					_begin_ground_loop()
				else:
					_sub = 3
					_t = 0.0
					_play("air_climb_loop", 0.2)


## Vừa xuống đất ở pha 2 → mưa thiên thạch mở đầu lượt đánh dưới đất
func _begin_ground_loop() -> void:
	_steps.assign(LOOP_GROUND)
	_steps.pop_front()
	_start_meteor()


func _land_update(delta: float) -> void:
	# hết lượt bay: bay về chỗ đáp (trong sân, giữa rồng và Foxy) rồi đáp xuống (ground_takeoff phát ngược)
	match _sub:
		0:
			_alt = move_toward(_alt, hover_height * model_scale, climb_speed * delta)
			var goal := global_position
			if _player:
				var away := _flat(global_position - _player.global_position)
				if away.length() < 0.5:
					away = -_fwd()
				if air_side != Vector3.ZERO:
					away = air_side
				goal = _player.global_position + away.normalized() * 17.0 * model_scale
			goal = _clamp_arena(goal, arena_radius)
			var to := _flat(goal - global_position)
			var step := air_speed * 1.3 * model_scale * delta
			if _player:
				_face(_player.global_position, delta)
			if to.length() > step:
				global_position += to.normalized() * step
			elif absf(_alt - hover_height * model_scale) < 0.1:
				global_position += to
				_sub = 1
				_t = 0.0
				_begin_clip_motion(_alt - hover_height * model_scale)
				_play_back("ground_takeoff")
		1:
			if _player:
				_face(_player.global_position, delta)
			if _t >= _clip_len("ground_takeoff"):
				_settle_ground()
				_shake(0.25)
				Sfx.play_3d(&"hammer_slam", global_position, 1.0, 0.05, 0.72)
				_begin_ground_loop()


# ================================================================== tiện ích chiến đấu

## Tảng đá nằm giữa `from` và `to` (XZ) – null nếu không có
func _shelter(from: Vector3, to: Vector3) -> Node:
	for r in get_tree().get_nodes_in_group("dragon_rock"):
		if r.has_method("shelters") and bool(r.call("shelters", from, to)):
			return r
	return null


func _shatter_blocked() -> void:
	for r in _blocked_rocks:
		if is_instance_valid(r):
			r.call("shatter")
	_blocked_rocks.clear()


func _in_sector(p: Vector3, r: float, half_deg: float, origin: Variant = null) -> bool:
	var o: Vector3 = origin if origin is Vector3 else global_position
	var to := _flat(p - o)
	if to.length() > r:
		return false
	if to.length() < 1.5:
		return true
	return rad_to_deg(_fwd().angle_to(to.normalized())) <= half_deg


func _hurt_player(amount: int, push := Vector3.ZERO) -> void:
	if _player == null:
		return
	var ha := _player.get_node_or_null("HurtArea3D")
	var dir := _flat(push) if push.length_squared() > 0.01 else _flat(_player.global_position - global_position)
	if ha and ha.has_method("take_damage"):
		ha.call("take_damage", dir.normalized() if dir.length() > 0.01 else _fwd(), float(amount))
	else:
		var h := _player.get_node_or_null("Health")
		if h:
			h.call("damage", amount, global_position)


func _cancel_attack_fx() -> void:
	_set_fire_fx(false)
	_set_mouth_charge_fx(false)
	_stop_rain()
	if _tail:
		_tail.active = false
	if _tail_dust:
		_tail_dust.emitting = false
	if absf(_rig.rotation.x) > 0.001:
		_pitch_to(0.0, 0.2)
	if _patch and is_instance_valid(_patch):
		_patch.queue_free()
	_patch = null


# ================================================================== di chuyển / hướng

func _fwd() -> Vector3:
	var f := -global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _flat_dist(p: Vector3) -> float:
	return _flat(p - global_position).length()


func _facing_error(p: Vector3) -> float:
	var to := _flat(p - global_position)
	if to.length_squared() < 0.01:
		return 0.0
	return _fwd().angle_to(to.normalized())


func _face(p: Vector3, delta: float) -> void:
	var to := _flat(p - global_position)
	if to.length_squared() < 0.01:
		return
	var target := atan2(-to.x, -to.z)
	rotation.y = rotate_toward(rotation.y, target, turn_speed * delta)


func _face_instant(p: Vector3) -> void:
	var to := _flat(p - global_position)
	if to.length_squared() > 0.01:
		rotation.y = atan2(-to.x, -to.z)


func _move_flat(v: Vector3) -> void:
	# đang ở ngoài arena_radius (vừa chồm ra rìa) thì không kéo giật về, chỉ không cho đi ra xa thêm
	global_position = _clamp_arena(global_position + _flat(v), maxf(arena_radius, _flat(global_position - arena_center).length()))


func _clamp_arena(p: Vector3, r: float) -> Vector3:
	var off := _flat(p - arena_center)
	if off.length() > r:
		off = off.normalized() * r
	return Vector3(arena_center.x + off.x, p.y, arena_center.z + off.z)


func _mouth_pos() -> Vector3:
	if _jaw:
		return _jaw.global_position
	return head_position()


## Hết clip đáp / ngã: chốt độ cao về mặt đất (sai số root motion)
func _settle_ground() -> void:
	_end_clip_motion(0.0)


# ================================================================== trạng thái / hoạt ảnh

func _set_stage(s: Stage) -> void:
	stage = s
	stage_changed.emit(s)


func _set_act(a: Act) -> void:
	act = a
	_t = 0.0


func _setup_anim() -> void:
	if _anim == null:
		return
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	# Godot import (use_name_suffixes) bỏ hậu tố "_loop" khỏi tên clip và tự bật loop: "ground_walk_loop" → "ground_walk".
	# Code gọi tên gốc trong Blender → tra bảng `_clips` ra tên thật (có hoặc không có _loop đều được).
	for n in _anim.get_animation_list():
		var real := String(n)
		var bare := real.get_slice("/", real.get_slice_count("/") - 1)
		_clips[bare] = real
		if bare.ends_with("_loop"):
			_clips[bare.trim_suffix("_loop")] = real
		else:
			_clips[bare + "_loop"] = real
	for logical in ["ground_idle_loop", "ground_walk_loop", "ground_walk_back_loop", "air_hover_loop", "air_climb_loop",
			"air_fire_breath_loop", "air_dive_loop"]:
		if _clips.has(logical):
			_anim.get_animation(_clips[logical]).loop_mode = Animation.LOOP_LINEAR
		else:
			push_warning("RedDragonBoss: thiếu clip " + logical)
	# root motion: track vị trí của xương Origin (ground_takeoff +20, air_hurt_fall −20)
	var a: Animation = _anim.get_animation(_clips["ground_takeoff"]) if _clips.has("ground_takeoff") else null
	if a:
		for i in a.get_track_count():
			var path := String(a.track_get_path(i))
			if path.ends_with(":Origin") and a.track_get_type(i) == Animation.TYPE_POSITION_3D:
				_rm_ok = true
				break
	if _rm_ok and _skel:
		_origin_idx = _skel.find_bone("Origin")
		if _origin_idx >= 0:
			_origin_rest_y = _skel.get_bone_rest(_origin_idx).origin.y
	_rm_ok = _rm_ok and _origin_idx >= 0
	if not _rm_ok:
		push_warning("RedDragonBoss: không tìm thấy track Origin – cất cánh / rơi không dùng root motion")


func _clip(clip: String) -> String:
	return String(_clips.get(clip, ""))


func _play(clip: String, blend := 0.2, speed := 1.0) -> void:
	var c := _clip(clip)
	if _anim == null or c == "":
		return
	_anim.speed_scale = speed
	if _anim.current_animation == c and _anim.get_animation(c).loop_mode != Animation.LOOP_NONE:
		return
	_anim.play(c, blend)
	if blend <= 0.0:
		_anim.advance(0.0)   # áp tư thế ngay khung này (khớp với lúc chuyển độ cao sang Rig)


func _play_restart(clip: String, speed := 1.0) -> void:
	var c := _clip(clip)
	if _anim == null or c == "":
		return
	_anim.speed_scale = speed
	_anim.play(c, 0.1)
	_anim.seek(0.0, true)


func _play_back(clip: String) -> void:
	var c := _clip(clip)
	if _anim == null or c == "":
		return
	_anim.speed_scale = 1.0
	# blend 0: clip phát ngược bắt đầu với Origin ở +20 – trộn sẽ làm rồng hụt xuống 1 nhịp
	_anim.play_backwards(c, 0.0)
	_anim.advance(0.0)


func _clip_len(clip: String) -> float:
	var c := _clip(clip)
	if _anim and c != "":
		return _anim.get_animation(c).length
	return 1.0


# ================================================================== dựng thân / điểm trúng

func _build_body_shapes() -> void:
	# chỉ 1 khối trụ quanh mình rồng (đầu / cổ / đuôi chuyển động theo hoạt ảnh – không chặn, tránh Foxy bị kẹt)
	# – chỉ bật khi rồng ở dưới đất
	var cs := CollisionShape3D.new()
	var cap := CylinderShape3D.new()
	cap.radius = 2.6 * model_scale
	cap.height = 5.0 * model_scale
	cs.shape = cap
	cs.position = Vector3(0, 2.5, 1.0) * model_scale
	add_child(cs)
	_body_shapes.append(cs)


func _build_parts() -> void:
	if _skel == null:
		push_warning("RedDragonBoss: model không có Skeleton3D")
		return
	# [tên, xương, bán kính (m model), hệ số sát thương]
	var defs := [
		["head", "head", 1.8, 1.2], ["neck", "neck3", 1.6, 1.0], ["chest", "chest", 2.4, 1.0],
		["belly", "spine2", 2.4, 1.0], ["pelvis", "pelvis", 2.2, 1.0], ["tail_a", "tail3", 1.4, 0.8],
		["tail_b", "tail7", 1.1, 0.8], ["hand_l", "hand.L", 1.2, 1.0], ["hand_r", "hand.R", 1.2, 1.0],
		["foot_l", "foot.L", 1.2, 1.0], ["foot_r", "foot.R", 1.2, 1.0], ["wing_l", "wingHand.L", 1.6, 0.7],
		["wing_r", "wingHand.R", 1.6, 0.7],
	]
	for d in defs:
		var bone: String = d[1]
		if _skel.find_bone(bone) < 0:
			continue
		var ba := BoneAttachment3D.new()
		ba.name = "Att_" + String(d[0])
		ba.bone_name = bone
		_skel.add_child(ba)
		var part := DragonHitPart.new()
		part.name = "Hit_" + String(d[0])
		part.boss = self
		part.part_name = StringName(d[0])
		part.radius = float(d[2]) * model_scale
		part.damage_mult = float(d[3])
		ba.add_child(part)
		_parts.append(part)
		match String(d[0]):
			"head": _head = part
			"hand_l": _hand_l = part
			"hand_r": _hand_r = part
			"wing_l": _wing_l = part
			"wing_r": _wing_r = part
	_proxy = DragonHitPart.new()
	_proxy.name = "SkillProxy"
	_proxy.is_proxy = true
	_proxy.boss = self
	_proxy.part_name = &"skill"
	_proxy.radius = 0.5
	_proxy.top_level = true
	add_child(_proxy)
	if _skel.find_bone("jaw") >= 0:
		var bj := BoneAttachment3D.new()
		bj.name = "Att_jaw"
		bj.bone_name = "jaw"
		_skel.add_child(bj)
		_jaw = bj


func _set_parts(on: bool) -> void:
	_parts_on = on
	for p in _parts:
		p.set_active(on)
	if _proxy:
		_proxy.set_active(on)


# ================================================================== hiệu ứng

func _disc_mesh(r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.04
	cm.radial_segments = 40
	mi.mesh = cm
	mi.material_override = _flat_mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


const CLIP_SHADER := preload("res://assets/shaders/flat_warn_clip.gdshader")


func _flat_mat(col: Color) -> Material:
	if warn_clip_radius > 0.0:
		var sm := ShaderMaterial.new()
		sm.shader = CLIP_SHADER
		sm.set_shader_parameter("albedo_color", col)
		sm.set_shader_parameter("clip_radius", warn_clip_radius)
		return sm
	return _plain_mat(col)


func _plain_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


static func _glow_mat(col: Color, energy := 3.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	return mat


func _set_mouth_charge_fx(on: bool, progress := 0.0) -> void:
	if not on:
		if _mouth_charge and is_instance_valid(_mouth_charge):
			_mouth_charge.visible = false
		if _mouth_embers and is_instance_valid(_mouth_embers):
			_mouth_embers.emitting = false
		if _mouth_light and is_instance_valid(_mouth_light):
			_mouth_light.light_energy = 0.0
		return
	if _mouth_charge == null or not is_instance_valid(_mouth_charge):
		_mouth_charge = Node3D.new()
		_mouth_charge.name = "MouthFireCharge"
		_fx.add_child(_mouth_charge)
		# Quả cầu lõi lửa tụ dần trong miệng rồng
		_mouth_orb = MeshInstance3D.new()
		var om := QuadMesh.new()   # quầng lửa mềm quay về camera
		om.size = Vector2.ONE * 3.0
		_mouth_orb.mesh = om
		var omat := StandardMaterial3D.new()
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		omat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		omat.billboard_keep_scale = true
		omat.albedo_texture = preload("res://entities/enemies/support_fx.gd").texture(&"dot")
		omat.albedo_color = Color(1.0, 0.62, 0.2)
		_mouth_orb.material_override = omat
		_mouth_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mouth_charge.add_child(_mouth_orb)
		# Tàn lửa hút xoáy vào miệng rồng
		_mouth_embers = CPUParticles3D.new()
		_mouth_embers.amount = 72
		_mouth_embers.lifetime = 0.55
		_mouth_embers.local_coords = true
		_mouth_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_mouth_embers.emission_sphere_radius = 2.8 * model_scale
		_mouth_embers.direction = Vector3.ZERO
		_mouth_embers.spread = 180.0
		_mouth_embers.gravity = Vector3.ZERO
		_mouth_embers.initial_velocity_min = 0.0
		_mouth_embers.initial_velocity_max = 0.5
		_mouth_embers.radial_accel_min = -18.0 * model_scale
		_mouth_embers.radial_accel_max = -12.0 * model_scale
		_mouth_embers.scale_amount_min = 0.5
		_mouth_embers.scale_amount_max = 1.4
		var em := QuadMesh.new()
		em.size = Vector2.ONE * 0.34
		var emat := StandardMaterial3D.new()
		emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		emat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		emat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		emat.vertex_color_use_as_albedo = true
		emat.albedo_texture = preload("res://entities/enemies/support_fx.gd").texture(&"dot")
		em.material = emat
		_mouth_embers.mesh = em
		var egrad := Gradient.new()
		egrad.set_color(0, Color(1.0, 0.35, 0.05, 0.0))
		egrad.add_point(0.25, Color(1.0, 0.6, 0.12, 1.0))
		egrad.set_color(1, Color(1.0, 0.96, 0.65, 1.0))
		_mouth_embers.color_ramp = egrad
		_mouth_charge.add_child(_mouth_embers)
		# Ánh sáng cam rực hắt ra từ miệng khi tụ lửa
		_mouth_light = OmniLight3D.new()
		_mouth_light.light_color = Color(1.0, 0.52, 0.12)
		_mouth_light.omni_range = 16.0 * model_scale
		_mouth_charge.add_child(_mouth_light)
	_mouth_charge.visible = true
	_mouth_charge.global_position = _mouth_pos() + _fwd() * (0.45 * model_scale)
	var k := clampf(progress, 0.0, 1.0)
	var pulse := 1.0 + sin(_clock * 22.0) * 0.12
	if _mouth_orb:
		_mouth_orb.scale = Vector3.ONE * lerpf(0.25, 1.55, k) * model_scale * pulse
	if _mouth_embers:
		_mouth_embers.emitting = true
	if _mouth_light:
		_mouth_light.light_energy = lerpf(1.5, 10.5, k) * pulse


## Nhịp chớp báo hiệu trên móng vuốt khi rồng giơ tay lấy đà cào / đập (thay cho vệt đỏ dưới đất)
func _claw_windup_cue(hand: Node3D) -> void:
	var at := hand.global_position if hand and is_instance_valid(hand) else focus_point() + _fwd() * (2.5 * model_scale)
	_spark_at(at, Color(1.0, 0.82, 0.35), 10)
	var glint := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55 * model_scale
	sm.height = 1.1 * model_scale
	glint.mesh = sm
	var gmat := _glow_mat(Color(1.0, 0.88, 0.45), 4.0)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(1.0, 0.88, 0.45, 0.75)
	glint.material_override = gmat
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(glint)
	glint.global_position = at
	var tw := glint.create_tween()
	tw.tween_property(glint, "scale", Vector3.ONE * 1.9, 0.16).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(gmat, "albedo_color:a", 0.0, 0.24)
	tw.tween_callback(glint.queue_free)


static func _flame_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLAME_SHADER
	m.set_shader_parameter("noise", FLAME_NOISE)
	return m


## ShaderWarmup: bản vẽ nhiều thể hiện (hạt) của lửa phun và vệt lửa trên đất
static func warm_instanced_materials() -> Array[Material]:
	return [_flame_material(), _glow_mat(Color(1.0, 0.5, 0.1), 3.0)]


func _flame_particles(n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3(0, 0, -1)
	p.gravity = Vector3(0, 3.0, 0)
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = _flame_material()
	p.mesh = q
	p.add_to_group("xray_ignore")
	_fx.add_child(p)
	return p


func _set_fire_fx(on: bool, origin := Vector3.ZERO, dir := Vector3.FORWARD, length := 10.0) -> void:
	if not on:
		if _fire_fx:
			_fire_fx.emitting = false
		_set_split_fx(null, Vector3.ZERO)
		return
	if _fire_fx == null:
		_fire_fx = _flame_particles(260, 0.9)
		_fire_fx.spread = 15.0
		# lửa phình to dần theo quãng bay (đầu luồng nhỏ, cuối luồng thành khối lớn)
		var sc := Curve.new()
		sc.max_value = 3.0
		sc.add_point(Vector2(0.0, 0.3))
		sc.add_point(Vector2(1.0, 3.0))
		_fire_fx.scale_amount_curve = sc
		_fire_fx.scale_amount_min = 2.2 * fire_fx_scale
		_fire_fx.scale_amount_max = 3.8 * fire_fx_scale
	_fire_fx.global_position = origin
	_fire_fx.spread = 7.0 if length < 25.0 and _split_fx and _split_fx.emitting else 15.0
	if dir.length_squared() > 0.0001:
		_fire_fx.look_at(origin + dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.FORWARD)
	# tốc độ lửa cố định – đường ngắn (đập vào đá, phun xuống đất) thì hạt sống ngắn lại
	var v := maxf(length / 0.9, 42.0)
	_fire_fx.lifetime = clampf(length / v, 0.2, 0.9)
	_fire_fx.initial_velocity_min = v * 0.85
	_fire_fx.initial_velocity_max = v * 1.05
	_fire_fx.emitting = true


## Lửa đập vào mặt đá `rock` rồi tóe sang hai bên + lên trên (null = tắt)
func _set_split_fx(rock: Node3D, origin: Vector3) -> void:
	if rock == null:
		if _split_fx:
			_split_fx.emitting = false
		return
	if _split_fx == null:
		_split_fx = _flame_particles(110, 0.55)
		_split_fx.spread = 78.0
		_split_fx.flatness = 0.35
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.5))
		sc.add_point(Vector2(1.0, 1.0))
		_split_fx.scale_amount_curve = sc
		_split_fx.scale_amount_min = 1.4 * fire_fx_scale
		_split_fx.scale_amount_max = 2.8 * fire_fx_scale
		_split_fx.initial_velocity_min = 9.0
		_split_fx.initial_velocity_max = 20.0
		_split_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_split_fx.emission_box_extents = Vector3(1.8, 1.4, 0.2)
	var back := _flat(origin - rock.global_position).normalized()
	_split_fx.global_position = rock.global_position + back * 1.4 + Vector3.UP * 2.2
	_split_fx.look_at(_split_fx.global_position + back, Vector3.UP)
	_split_fx.emitting = true


func _make_fire_patch(r: float) -> Node3D:
	var root := Node3D.new()
	var disc := _disc_mesh(r, Color(1.0, 0.4, 0.05, 0.45))
	root.add_child(disc)
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r * 0.8
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, 2, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var m := SphereMesh.new()
	m.radial_segments = 12   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	m.rings = 6
	m.radius = 0.3
	m.height = 0.6
	m.material = _glow_mat(Color(1.0, 0.5, 0.1), 3.0)
	p.mesh = m
	if fire_fx_scale < 1.0:   # camera sân gần: khối cầu thành chấm tròn phẳng → dùng cùng ngọn lửa với luồng phun
		var q := QuadMesh.new()
		q.material = _flame_material()
		p.mesh = q
		p.amount = 20
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.5
		p.scale_amount_min = 2.0 * fire_fx_scale
		p.scale_amount_max = 3.4 * fire_fx_scale
		p.angular_velocity_max = 120.0
	root.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.15)
	l.light_energy = 2.0
	l.omni_range = r * 2.5
	l.position.y = 1.0
	root.add_child(l)
	return root


func _dust_ring(at: Vector3, r: float) -> void:
	var ring := _disc_mesh(1.0, Color(0.55, 0.5, 0.45, 0.5))
	ring.material_override = _plain_mat(Color(0.55, 0.5, 0.45, 0.5))      # vòng bụi mờ dần (tween alpha)
	_fx.add_child(ring)
	ring.global_position = Vector3(at.x, arena_center.y + 0.08, at.z)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(r, 1, r), 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring.material_override, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(ring.queue_free)


func _spark_at(at: Vector3, color: Color, n: int) -> void:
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
	p.initial_velocity_max = 8.0
	p.gravity = Vector3(0, -9, 0)
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.16
	m.material = _glow_mat(color, 2.0)
	p.mesh = m
	_fx.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _shake(s: float) -> void:
	if _player and _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", s, 0.25)
