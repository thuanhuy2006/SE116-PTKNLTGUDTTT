class_name RedDragonBoss
extends CharacterBody3D

## Boss màn Núi – RỒNG ĐỎ (levels/mountain/mountain_boss.tscn), model `red_dragon.glb` (xuất từ Blender – xem
## C:\Users\ADMIN\Desktop\Blender\Model\Enemy\Dragon.blend). Đầu quay về −Z (đúng hướng "forward" của Godot).
## Mọi clip đứng tại chỗ, code điều khiển vị trí; riêng `ground_takeoff` (+20) và `air_hurt_fall` (−20) có root motion
## trên xương Origin. KHÔNG dùng AnimationPlayer.root_motion_track: xương cánh (upperWing / lowerWing) không nằm dưới
## Origin nên tách Origin ra sẽ kéo giãn cánh. Thay vào đó để clip tự nâng cả bộ xương, Rig giữ ở `_alt_base`, còn
## `_alt` (độ cao gameplay) = `_alt_base` + độ cao xương Origin; hết clip thì chuyển độ cao sang Rig (`_end_clip_motion`).
##
## GIAI ĐOẠN (máu: pha 1 `phase1_hp` 1500 – thanh riêng; pha 2 `phase2_hp` 2500 với các mốc 75 / 50 / 10 %):
## - P1 (dưới đất): tiến / lùi, cào tay phải, đập 2 tay, phun lửa. Mất quá `rage_ratio` máu trong `rage_window` s →
##   QUẠO: đập mạnh 2 tay 2 lần. Tụt xuống 50% → phun lửa NGAY; dưới 50% phun lửa dày hơn.
## - Hết máu pha 1 → P2_ROAR: gầm (`ground_phase2_transition`), sét từ cánh (hiệu ứng) + nhiều sét con giật quanh
##   rồng phạm vi `roar_strike_radius` (vòng đỏ báo trước – phải chạy) → cất cánh.
## - AIR_A (100 → 75%): bay lơ lửng ở `hover_height`, xen kẽ LAO TÁP và PHUN LỬA TRÊN KHÔNG (cách `air_gap_a` s).
## - 75%: đáp xuống, quay về Foxy THỔI GIÓ (thổi văng khỏi sàn = thua, trừ khi nấp sau đá chắn).
## - GROUND_B (75 → 50%): đánh dưới đất như P1 + thổi gió (hồi `wind_cooldown`).
## - 50%: bay lên – AIR_C: như AIR_A nhưng lửa to hơn (`air_fire_scale_c`).
## - 10%: `air_hurt_fall` quỵ ngã xuống đất – DOWNED: hết sức đánh, đứng chờ; Foxy giữ khoảng cách (> `downed_near`)
##   thì phun lửa mỗi `downed_fire_interval` s; Foxy lại gần và đánh nó → SÉT LỚN (đồng quy): lan từ rồng ra toàn
##   sân – đứng ngoài `final_kill_radius` thì sống (máu về 1), còn lại chết. Đá trong `final_kill_radius` nổ vỡ.
## - Hết máu → `ground_death`, phát `defeated`.
## Đá chắn: group "dragon_rock" (DragonRockWall) – mỗi đòn được đá chắn thì hết đòn đá vỡ.
## Trúng đòn: các DragonHitPart gắn vào xương (đầu, cổ, ngực, bụng, hông, đuôi, tay, chân, cánh).
## HUD: `boss_health_changed` / `boss_active_changed` (HudContract).

signal boss_health_changed(current: float, max_value: float)
signal boss_active_changed(active: bool)
signal defeated
signal stage_changed(stage: int)
## Foxy trúng gió không nấp – MountainBossController xử lý văng khỏi sàn (thua)
signal player_blown_off(dir: Vector3)
## Cắt cảnh mở màn: 0 trồi lên, 1 bay qua sân, 2 đáp xuống, 3 xong
signal intro_step(step: int)
## Rồng gọi sét (gầm chuyển pha 2 / sét đồng quy) – MountainBossController làm tối cả màn cho tia sét vàng nổi bật
signal storm_changed(on: bool)

const MODEL := "res://assets/models/enemies/mountain/red_dragon/red_dragon.glb"
const TINT_SHADER := preload("res://assets/shaders/enemy_tint.gdshader")

enum Stage { DORMANT, P1, P2_ROAR, AIR_A, GROUND_B, AIR_C, DOWNED, DEAD }
enum Act { NONE, INTRO, IDLE, CHASE, BACK, RUSH, CLAW, SLAM, FIRE, WIND, ROAR, TAKEOFF, HOVER, AIR_FIRE, DIVE, LAND, FALL, DOWN_WAIT, FINAL, DEATH }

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
## Chống "dắt rồng ra rìa": Foxy đứng ngoài tầm với (ngoài sân của rồng) hoặc rồng bị kẹt ở mép đuổi không tới
## quá `edge_fire_delay` s → phun lửa ngay, bỏ qua hồi chiêu (lặp liên tục chừng nào Foxy còn đứng đó)
@export var edge_fire_delay := 0.8
@export_group("Đấu trường Vô Tận")
## ≠ 0: rồng bay luôn lượn về phía này của Foxy (Bắc – phía xa camera, không che Foxy)
@export var air_side := Vector3.ZERO
## > 0: vùng đỏ báo đòn chỉ vẽ trong vòng tròn này quanh gốc tọa độ (không tràn lên khán đài)
@export var warn_clip_radius := 0.0
## Cảnh bay vào (`fly_in`) nhanh gấp chừng này
@export var fly_in_speed := 1.6
## Lửa mềm (hạt tròn mờ cộng sáng, vàng → đỏ) thay khối cầu cam: camera sân gần hơn, khối cầu thành mảng phẳng che kín
@export var soft_fire := false

@export_group("Di chuyển")
@export var move_speed := 5.0
@export var back_speed := 3.2
@export var turn_speed := 1.8
@export var attack_gap := 0.9
@export var back_chance := 0.3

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
@export var melee_anim_speed := 1.1
## Báo trước thêm (giây) trước cú cào / cú đập đầu: clip vung tay chạy chậm lại cho khớp
@export var melee_extra_warn := 0.25
## Quạo: mất ≥ tỉ lệ máu này trong `rage_window` s → lao nhanh tới sát Foxy (×`rush_speed_mult`) rồi ra đòn bất kỳ
@export var rage_ratio := 0.07
@export var rage_window := 2.0
@export var rage_cooldown := 8.0
@export var rush_speed_mult := 3.2
@export var rush_max_time := 2.5

@export_group("Lửa")
@export var fire_tick_damage := 4
@export var fire_range := 85.0
## Báo trước thêm từng này giây (vùng lửa hiện trên đất → mới phun): clip lấy hơi chạy chậm lại cho khớp
@export var fire_extra_warn := 2.5
@export var fire_half_angle := 24.0
@export var fire_on_ratio := 0.28
@export var fire_off_ratio := 0.86
## tốc độ xoay theo Foxy trong lúc phun (rad/s) – quét lửa
@export var fire_track_speed := 0.5
@export var fire_cooldown_high := 10.0
@export var fire_cooldown_low := 5.0
@export var air_fire_time := 3.0
@export var air_fire_patch_radius := 4.0
@export var air_fire_patch_speed := 6.0
## AIR_C (sau 50%): lửa trên không to hơn
@export var air_fire_scale_c := 1.5

@export_group("Trên không")
@export var air_speed := 8.0
@export var hover_distance := 15.0
@export var air_gap_a := 3.2
@export var air_gap_c := 2.6
@export var dive_speed := 26.0
@export var dive_damage := 12
@export var dive_low := 3.0
@export var bite_radius := 5.0
## TÁP ở frame ~8 của air_dive_bite (≈ 0,29 s)
@export var bite_time := 0.29
@export var climb_speed := 9.0
## Táp xong đáp xuống đất thở dốc bấy nhiêu giây rồi mới bay lên (0 = bay lên ngay như cốt truyện). Vô Tận bật để
## vũ khí cận chiến đánh được rồng ở pha bay.
@export var air_rest_time := 0.0
## Tỉ lệ phun lửa sau một cú táp (phun xong luôn táp); < 0 = xen kẽ ngẫu nhiên như cốt truyện
@export var air_fire_chance := -1.0

@export_group("Gió")
@export var wind_cone_half := 38.0
@export var wind_length := 55.0
@export var wind_blast_ratio := 0.5
@export var wind_cooldown := 14.0
## Vô Tận bật: chưa có tảng đá nào thì lúc lấy hơi đá tự trồi lên gần Foxy cho nấp (cốt truyện: chỉ Búa dựng đá)
@export var wind_natural_rocks := false
## Báo trước thêm (giây) trước khi thổi: lấy hơi lâu hơn
@export var wind_extra_warn := 1.5

@export_group("Sét")
@export var roar_time := 3.4
@export var roar_strike_radius := 18.0
@export var roar_strike_count := 26
@export var roar_strike_damage := 8
@export var strike_radius := 2.2
@export var strike_warn := 0.8

@export_group("Quỵ ngã (10%)")
@export var downed_near := 9.0
@export var downed_fire_interval := 4.0
@export var final_charge := 2.0
@export var final_kill_radius := 7.0
## Sống sót vụ tự bạo (đứng ngoài final_kill_radius) thì máu về 1
@export var final_survive_hp_to_one := true
## Vô Tận: vụ tự nổ trừ theo tỉ lệ máu tối đa – đứng trong / ngoài final_kill_radius; nấp sau đá thì không mất.
## < 0 = như cốt truyện (trong vòng chết ngay, ngoài vòng còn 1 máu, đá không đỡ)
@export var final_near_ratio := -1.0
@export var final_far_ratio := -1.0
@export var final_spread_speed := 22.0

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
var _proxy: DragonHitPart
var _head: Node3D
var _jaw: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
# các điểm dọc 2 cánh (gốc → khuỷu → đầu cánh) cho sét cánh, mỗi phần tử là 1 mảng Node3D
var _wing_chain: Array = []
var _wing_lights: Array[OmniLight3D] = []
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
var _dmg_log: Array[Vector2] = []     # (thời điểm, sát thương)
var _rage_cd := 0.0
var _pending_rage := false
var _force_fire := false
var _half_done := false
var _fire_cd := 4.0
var _stuck_t := 0.0
var _wind_cd := 0.0
var _air_cd := 2.0
var _next_air_dive := true
var _fall_low := false
var _struck := false
var _blocked_rocks: Array = []
var _telegraph: MeshInstance3D
var _fire_fx: CPUParticles3D
var _fire_dir := Vector3.FORWARD
var _fire_ct := 0.0
# thời gian clip của đòn đang ra (giây clip) – đoạn lấy đà chạy chậm để báo trước lâu hơn (_begin_warned / _tick_ct)
var _ct := 0.0
var _ct_hit := 0.0
var _ct_slow := 1.0
var _ct_speed := 1.0
var _patch: Node3D
var _patch_pos := Vector3.ZERO
var _dive_target := Vector3.ZERO
var _dive_from := Vector3.ZERO
var _strikes: Array[Dictionary] = []
var _bolt_t := 0.0
var _final_r := -1.0
var _final_resolved := false
# tự bạo chỉ 1 lần; xong là rồng chết
var _final_started := false
var _final_orb: MeshInstance3D
var _final_shell: MeshInstance3D
var _final_ring: MeshInstance3D
# bức tường sáng vàng (ống trụ hở) lan theo vụ nổ – đứng xa / đứng thấp vẫn thấy rõ
var _final_wall: MeshInstance3D
var _bolt_n := 0
var _downed_fire_t := 0.0
var _downed_hit := false
var _wind_after := Stage.DORMANT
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
	Sfx.play_3d(&"boss_roar", global_position, 2.0, 0.04, 0.8)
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
	Sfx.play_3d(&"boss_roar", land, 2.0, 0.04, 0.8)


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
	_fire_cd = 6.0
	_start_idle(1.0)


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


## Nhận đòn (từ DragonHitPart, hoặc đá trồi trúng thân – part = null)
func _is_endless_proc() -> bool:
	var mod: Node = _player.get("combat_modifier") if _player != null else null
	return mod != null and bool(mod.call("is_processing_proc"))


func take_hit(amount: float, hit_dir: Vector3, part: Node = null) -> void:
	if not _can_be_hit():
		return
	var frame := Engine.get_physics_frames()
	# Vô Tận: đòn phụ của Echo / Trang bị đã lọc mỗi rồng 1 điểm trúng → nhát nào cũng tính, không ăn vào lượt của vũ khí
	if part != null and not _is_endless_proc():
		if frame == _last_hit_frame:
			return   # 1 đòn quét trúng nhiều phần thân cùng lúc → chỉ tính 1
		_last_hit_frame = frame
	if act == Act.ROAR or (act == Act.FINAL and _final_r >= 0.0):
		_spark_at(focus_point(), Color(1.0, 0.9, 0.5), 6)
		return
	_flash = 0.1
	if _tint:
		_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.55))
	var at: Vector3 = (part as Node3D).global_position if part is Node3D else focus_point()
	_spark_at(at, Color(1.0, 0.55, 0.2), 6 if amount < 60.0 else 14)
	_dmg_log.append(Vector2(_clock, amount))
	if stage == Stage.DOWNED and not _final_started and _player and _flat_dist(_player.global_position) <= downed_near:
		_downed_hit = true
	_apply_damage(amount)


# ================================================================== máu / mốc

func _can_be_hit() -> bool:
	return stage != Stage.DORMANT and stage != Stage.DEAD and not (act in [Act.NONE, Act.INTRO, Act.DEATH, Act.FALL])


func _apply_damage(amount: float) -> void:
	var nhp := hp - amount
	# đang cất cánh / đáp (clip nâng hạ độ cao): vẫn trúng đòn nhưng chưa qua mốc chuyển pha – giữ máu ngay trên mốc
	if act == Act.TAKEOFF or act == Act.LAND:
		var thr := -1.0
		match stage:
			Stage.AIR_A: thr = hp_max * 0.75
			Stage.GROUND_B: thr = hp_max * 0.5
			Stage.AIR_C: thr = hp_max * 0.1
		if thr > 0.0 and nhp <= thr:
			hp = minf(hp, thr + 1.0)
			boss_health_changed.emit(hp, hp_max)
			return
	match stage:
		Stage.P1:
			if not _half_done and nhp <= hp_max * 0.5:
				_half_done = true
				_force_fire = true
			if nhp <= 0.0:
				hp = 0.0
				boss_health_changed.emit(hp, hp_max)
				_begin_phase2()
				return
		Stage.AIR_A:
			if nhp <= hp_max * 0.75:
				hp = hp_max * 0.75
				boss_health_changed.emit(hp, hp_max)
				_begin_land()
				return
		Stage.GROUND_B:
			if nhp <= hp_max * 0.5:
				hp = hp_max * 0.5
				boss_health_changed.emit(hp, hp_max)
				_set_stage(Stage.AIR_C)
				_start_takeoff()
				return
		Stage.AIR_C:
			if nhp <= hp_max * 0.1:
				hp = hp_max * 0.1
				boss_health_changed.emit(hp, hp_max)
				_begin_fall()
				return
		Stage.P2_ROAR:
			return
		Stage.DOWNED:
			# hết máu ở mốc 10%: KHÔNG chết ngay – tự bạo trước (xong vụ nổ mới chết)
			if nhp <= 0.0:
				hp = 0.0
				boss_health_changed.emit(hp, hp_max)
				if not _final_started:
					_start_final()
				return
	hp = maxf(nhp, 0.0)
	boss_health_changed.emit(hp, hp_max)
	if hp <= 0.0:
		_die()
		return
	_check_rage()


func _check_rage() -> void:
	if stage != Stage.P1 and stage != Stage.GROUND_B:
		return
	if _rage_cd > 0.0 or _pending_rage:
		return
	var sum := 0.0
	for e in _dmg_log:
		if _clock - e.x <= rage_window:
			sum += e.y
	if sum >= hp_max * rage_ratio:
		_pending_rage = true
		_rage_cd = rage_cooldown
		Sfx.play_3d(&"boss_roar", focus_point(), 0.0, 0.05, 1.1)
		# đang đi / đứng thì quạo ngay
		if act in [Act.IDLE, Act.CHASE, Act.BACK]:
			_ground_decide()


func _begin_phase2() -> void:
	_cancel_attack_fx()
	_set_stage(Stage.P2_ROAR)
	_set_act(Act.ROAR)
	_play("ground_phase2_transition", 0.2, _clip_len("ground_phase2_transition") / roar_time)
	Sfx.play_3d(&"boss_roar", focus_point(), 4.0, 0.0, 0.85)
	storm_changed.emit(true)
	_strikes.clear()
	for i in roar_strike_count:
		var ang := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * roar_strike_radius * model_scale
		var p := global_position + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var at := 0.35 + float(i) / float(roar_strike_count) * (roar_time - 0.7)
		# 1/4 số sét nhắm đúng chỗ Foxy lúc đó (bắt chạy)
		_strikes.append({"pos": p, "at": at, "aim": i % 4 == 3, "ring": null, "done": false})


## Vô Tận: đang đáp dưới đất thở (`air_rest_time`) – qua mốc máu lúc này thì khỏi diễn cảnh đáp / rơi từ trên cao
func _resting_on_ground() -> bool:
	return act == Act.DIVE and _sub == 4 and _alt < 3.0 * model_scale


func _begin_land() -> void:
	var grounded := _resting_on_ground()
	_cancel_attack_fx()
	_set_stage(Stage.GROUND_B)
	if grounded:
		_settle_ground()
		_start_wind()
		return
	_set_act(Act.LAND)
	_sub = 0
	_wind_after = Stage.GROUND_B


func _begin_fall() -> void:
	var grounded := _resting_on_ground()
	_cancel_attack_fx()
	_set_stage(Stage.DOWNED)
	if grounded:
		Sfx.play_3d(&"boss_roar", focus_point(), 2.0, 0.0, 0.7)
		_collapse()
		return
	_set_act(Act.FALL)
	_fall_low = _alt < hover_height * model_scale * 0.8
	_begin_clip_motion(_alt)
	_play("air_hurt_fall", 0.15)
	Sfx.play_3d(&"boss_roar", focus_point(), 2.0, 0.0, 0.7)


func _die() -> void:
	_cancel_attack_fx()
	for n in [_final_orb, _final_shell, _final_ring, _final_wall]:
		if n and is_instance_valid(n):
			(n as Node).queue_free()
	_wing_storm_fx(0.0)
	storm_changed.emit(false)
	_set_act(Act.DEATH)
	_play("ground_death", 0.2)
	_set_parts(false)
	for s in _body_shapes:
		s.disabled = true
	boss_active_changed.emit(false)
	stage = Stage.DEAD
	stage_changed.emit(stage)
	Sfx.play_3d(&"boss_roar", focus_point(), 3.0, 0.0, 0.6)
	defeated.emit()


# ================================================================== vòng xử lý

func _physics_process(delta: float) -> void:
	_clock += delta
	_t += delta
	_rage_cd = maxf(_rage_cd - delta, 0.0)
	_fire_cd = maxf(_fire_cd - delta, 0.0)
	_wind_cd = maxf(_wind_cd - delta, 0.0)
	while _dmg_log.size() > 0 and _clock - _dmg_log[0].x > rage_window:
		_dmg_log.pop_front()
	_apply_root_motion()
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and _tint:
			_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.0))
	var want_parts := _can_be_hit() and visible
	if want_parts != _parts_on:
		_set_parts(want_parts)
	var low := _alt < 3.0 * model_scale and stage != Stage.DEAD
	for s in _body_shapes:
		s.disabled = not low or not visible
	_update_strikes(delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	match act:
		Act.INTRO: _intro_update(delta)
		Act.IDLE: _idle_update(delta)
		Act.CHASE: _chase_update(delta)
		Act.BACK: _back_update(delta)
		Act.RUSH: _rush_update(delta)
		Act.CLAW: _claw_update(delta)
		Act.SLAM: _slam_update(delta)
		Act.FIRE: _fire_update(delta)
		Act.WIND: _wind_update(delta)
		Act.ROAR: _roar_update(delta)
		Act.TAKEOFF: _takeoff_update(delta)
		Act.HOVER: _hover_update(delta)
		Act.AIR_FIRE: _air_fire_update(delta)
		Act.DIVE: _dive_update(delta)
		Act.LAND: _land_update(delta)
		Act.FALL: _fall_update(delta)
		Act.DOWN_WAIT: _down_wait_update(delta)
		Act.FINAL: _final_update(delta)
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
				Sfx.play_3d(&"boss_roar", focus_point(), 3.0, 0.0, 0.9)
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
		_face(_player.global_position, delta)
	if _t >= _wait:
		_ground_decide()


func _ground_decide() -> void:
	if _player == null:
		_start_idle(0.5)
		return
	if stage == Stage.DOWNED:
		_set_act(Act.DOWN_WAIT)
		_play("ground_idle_loop", 0.4, 0.6)
		return
	if _pending_rage:
		_pending_rage = false
		_start_rush()
		return
	if _force_fire:
		_force_fire = false
		_start_fire()
		return
	var d := _flat_dist(_player.global_position)
	if stage == Stage.GROUND_B and _wind_cd <= 0.0 and d < wind_length * 0.55:
		_start_wind()
		return
	if d > claw_range * model_scale and _player_unreachable():
		_start_fire()
		return
	var low_hp := stage == Stage.P1 and hp_ratio() < 0.5 or stage == Stage.GROUND_B
	var fire_chance := 0.45 if low_hp else 0.2
	if d > claw_range * model_scale:
		if _fire_cd <= 0.0 and _rng.randf() < fire_chance:
			_start_fire()
		else:
			_set_act(Act.CHASE)
			_play("ground_walk_loop", 0.25)
		return
	var r := _rng.randf()
	if r < 0.58:
		_start_claw()
	elif r < 0.82:
		_start_slam(1)
	elif _fire_cd <= 0.0:
		_start_fire()
	else:
		_start_claw()


func _after_attack() -> void:
	_cancel_attack_fx()
	_shatter_blocked()
	if stage == Stage.DOWNED:
		_set_act(Act.DOWN_WAIT)
		_play("ground_idle_loop", 0.4, 0.6)
		return
	if _rng.randf() < back_chance:
		_set_act(Act.BACK)
		_wait = _rng.randf_range(1.0, 1.8)
		_play("ground_walk_back_loop", 0.3)
	else:
		_start_idle(attack_gap * _rng.randf_range(0.7, 1.2))


func _chase_update(delta: float) -> void:
	if _player == null:
		return
	_face(_player.global_position, delta)
	var d := _flat_dist(_player.global_position)
	if d <= claw_range * model_scale * 0.9 or _pending_rage:
		_ground_decide()
		return
	if _t > 5.0 and _fire_cd <= 0.0:
		_start_fire()
		return
	# kẹt ở mép sân (bị _clamp_arena giữ lại) mà vẫn chưa tới gần → phun lửa, không chờ hồi chiêu
	var at_edge := _flat(global_position - arena_center).length() >= arena_radius - 0.3
	if _player_unreachable() or at_edge:
		_stuck_t += delta
		if _stuck_t >= edge_fire_delay:
			_stuck_t = 0.0
			_start_fire()
			return
	else:
		_stuck_t = 0.0
	if _facing_error(_player.global_position) < deg_to_rad(40.0):
		_move_flat(_fwd() * move_speed * model_scale * delta)


## Foxy đứng xa tâm sân hơn mức rồng (bị giữ trong arena_radius) với tay tới được
func _player_unreachable() -> bool:
	if _player == null:
		return false
	return _flat(_player.global_position - arena_center).length() > arena_radius + claw_range * model_scale * 0.7


func _start_rush() -> void:
	_set_act(Act.RUSH)
	_play("ground_walk_loop", 0.15, rush_speed_mult * 0.8)
	Sfx.play_3d(&"boss_roar", focus_point(), 1.0, 0.05, 1.15)


func _rush_update(delta: float) -> void:
	if _player == null:
		_start_idle(0.3)
		return
	_face(_player.global_position, delta * 2.5)
	var d := _flat_dist(_player.global_position)
	if d <= claw_range * model_scale * 0.75 or _t >= rush_max_time:
		_anim.speed_scale = 1.0
		_melee_pick()
		return
	if _facing_error(_player.global_position) < deg_to_rad(60.0):
		_move_flat(_fwd() * move_speed * rush_speed_mult * model_scale * delta)
	if fmod(_t, 0.2) < delta:
		_dust_ring(global_position, 3.0 * model_scale)


## Đòn cận chiến ngẫu nhiên (sau cú lao khi quạo)
func _melee_pick() -> void:
	var r := _rng.randf()
	if r < 0.45:
		_start_claw()
	elif r < 0.8:
		_start_slam(1)
	elif _fire_cd <= 0.0:
		_start_fire()
	else:
		_start_claw()


func _back_update(delta: float) -> void:
	if _player:
		_face(_player.global_position, delta)
	_move_flat(-_fwd() * back_speed * model_scale * delta)
	if _t >= _wait:
		_start_idle(0.4)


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


func _start_claw() -> void:
	_set_act(Act.CLAW)
	_struck = false
	var Lc := _clip_len("ground_attack_claw_swipe_r")
	_begin_warned("ground_attack_claw_swipe_r", melee_anim_speed, Lc * claw_hit_ratio, melee_extra_warn)
	_telegraph = _sector_mesh(claw_range * model_scale, claw_half_angle, Color(1, 0.15, 0.1, 0.32))
	_attach_telegraph()


func _claw_update(delta: float) -> void:
	var Lc := _clip_len("ground_attack_claw_swipe_r")
	var ct := _tick_ct(delta)
	if ct < Lc * claw_hit_ratio * 0.75 and _player:
		_face(_player.global_position, delta * 0.6)
	if not _struck and ct >= Lc * claw_hit_ratio:
		_struck = true
		_clear_telegraph()
		_shake(0.12)
		Sfx.play_3d(&"hammer_swing", focus_point(), 1.5, 0.06, 0.72)
		if _player and _in_sector(_player.global_position, claw_range * model_scale, claw_half_angle):
			_hurt_player(claw_damage, _fwd())
	if ct >= Lc:
		_after_attack()


## Đập mạnh 2 tay: 1 clip có 2 lần tay chạm đất (`slam_hit_ratios`) – mỗi lần đều gây sát thương
func _start_slam(_times: int = 1) -> void:
	_set_act(Act.SLAM)
	_sub = 0
	var Lc := _clip_len("ground_attack_double_slam")
	_begin_warned("ground_attack_double_slam", melee_anim_speed, Lc * slam_hit_ratios[0], melee_extra_warn)
	_show_slam_ring()


func _slam_update(delta: float) -> void:
	var Lc := _clip_len("ground_attack_double_slam")
	var ct := _tick_ct(delta)
	var next_hit := slam_hit_ratios[_sub] * Lc if _sub < slam_hit_ratios.size() else INF
	if ct < next_hit - 0.3 and _player:
		_face(_player.global_position, delta * 0.8)
	if _telegraph:
		_move_telegraph_to(_slam_center())
	if ct >= next_hit:
		_sub += 1
		var c := _slam_center()
		_shake(0.3)
		_dust_ring(c, slam_radius * model_scale)
		Sfx.play_3d(&"hammer_slam", c, 1.0, 0.05, 0.7)
		if _player and _flat(_player.global_position - c).length() <= slam_radius * model_scale:
			_hurt_player(slam_damage, _player.global_position - c)
		if _sub >= slam_hit_ratios.size():
			_clear_telegraph()
	if ct >= Lc:
		_sub = 0
		_after_attack()


func _slam_center() -> Vector3:
	return global_position + _fwd() * slam_reach * model_scale


func _show_slam_ring() -> void:
	_clear_telegraph()
	_telegraph = _disc_mesh(slam_radius * model_scale, Color(1, 0.15, 0.1, 0.32))
	_fx.add_child(_telegraph)
	_telegraph.global_position = _slam_center() + Vector3.UP * 0.06


func _start_fire() -> void:
	_set_act(Act.FIRE)
	_stuck_t = 0.0
	var L := _clip_len("ground_attack_fire_breath")
	var on_t := L * fire_on_ratio
	# lấy hơi chậm lại để từ lúc vùng lửa hiện tới lúc phun dài thêm fire_extra_warn giây
	_play("ground_attack_fire_breath", 0.2, on_t / (on_t + fire_extra_warn))
	_fire_ct = 0.0
	var low := stage == Stage.P1 and hp_ratio() < 0.5 or stage == Stage.GROUND_B or stage == Stage.DOWNED
	_fire_cd = fire_cooldown_low if low else fire_cooldown_high
	# vùng lửa vẽ từ MIỆNG rồng (đúng gốc của vùng gây sát thương), gắn vào thân nên xoay theo khi rồng quét lửa
	_telegraph = _sector_mesh(fire_range * model_scale, fire_half_angle, Color(1, 0.35, 0.05, 0.25))
	_attach_telegraph()
	var mouth_local := to_local(_mouth_pos())
	_telegraph.position = Vector3(mouth_local.x, 0.06, mouth_local.z)
	_fire_dir = _fwd()


func _fire_update(delta: float) -> void:
	var L := _clip_len("ground_attack_fire_breath")
	var on_t := L * fire_on_ratio
	# thời gian clip (lấy hơi chạy chậm, phun chạy tốc độ thường)
	var was_before := _fire_ct < on_t
	_fire_ct += delta * (on_t / (on_t + fire_extra_warn) if was_before else 1.0)
	if was_before and _fire_ct >= on_t:
		if _anim:
			_anim.speed_scale = 1.0
		Sfx.play_3d(&"fan_tornado", _mouth_pos(), 2.0, 0.04, 0.65)
	if _player:
		_face(_player.global_position, delta * (fire_track_speed / maxf(turn_speed, 0.01)) if _fire_ct > on_t else delta)
	var on := _fire_ct >= on_t and _fire_ct <= L * fire_off_ratio
	if on:
		var origin := _mouth_pos()
		if _telegraph:
			var ml := to_local(origin)
			_telegraph.position = Vector3(ml.x, 0.06, ml.z)
			_telegraph.material_override.set("shader_parameter/albedo_color" if _telegraph.material_override is ShaderMaterial else "albedo_color", Color(1, 0.45, 0.1, 0.38))
		_fire_dir = _fwd()
		_set_fire_fx(true, origin, _fire_dir + Vector3.DOWN * 0.12, fire_range * model_scale)
		if _player and _in_sector(_player.global_position, fire_range * model_scale, fire_half_angle, origin):
			var rock := _shelter(origin, _player.global_position)
			if rock:
				rock.call("mark_blocked")
				if not _blocked_rocks.has(rock):
					_blocked_rocks.append(rock)
			else:
				BurnStatus.ignite(_player, fire_tick_damage, 0.35, 2.0, 3)
	else:
		_set_fire_fx(false)
		if _fire_ct > L * fire_off_ratio:
			_clear_telegraph()
	if _fire_ct >= L:
		_after_attack()


func _start_wind() -> void:
	_set_act(Act.WIND)
	_struck = false
	_wind_cd = wind_cooldown
	var Lc := _clip_len("ground_attack_wind_blast")
	_begin_warned("ground_attack_wind_blast", 1.0, Lc * wind_blast_ratio, wind_extra_warn)
	_telegraph = _sector_mesh(wind_length * model_scale, wind_cone_half, Color(0.75, 0.9, 1.0, 0.22))
	_attach_telegraph()
	if wind_natural_rocks:
		_raise_shelter("Rồng sắp thổi gió – nấp sau tảng đá!", 4.0 * model_scale)


## Đá trồi lên cho Foxy nấp (gió / vụ tự nổ): giữa Foxy và rồng, lệch sang bên để phải chạy vào; đang sát rồng thì trồi
## phía sau Foxy. Chỗ đó ngoài sân / đè lên thân rồng thì vòng sang hướng khác. Đã có đá cách rồng > `min_dist` thì thôi.
func _raise_shelter(text: String, min_dist: float) -> void:
	if _player == null or get_parent() == null:
		return
	for r in get_tree().get_nodes_in_group("dragon_rock"):
		if is_instance_valid(r) and not bool(r.get("_broken")) and _flat_dist((r as Node3D).global_position) > min_dist:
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
	get_tree().call_group("hud", "flash_message", text, 2.0)


func _wind_update(delta: float) -> void:
	var L := _clip_len("ground_attack_wind_blast")
	var ct := _tick_ct(delta)
	if ct < L * wind_blast_ratio * 0.8 and _player:
		_face(_player.global_position, delta * 1.3)
		# lấy hơi: bụi bị hút về miệng
		if fmod(_t, 0.15) < delta:
			_spark_at(_mouth_pos() + _fwd() * _rng.randf_range(4.0, 9.0) + Vector3(_rng.randf_range(-3, 3), 0.4, _rng.randf_range(-3, 3)), Color(0.85, 0.85, 0.8), 3)
	if not _struck and ct >= L * wind_blast_ratio:
		_struck = true
		_clear_telegraph()
		_shake(0.25)
		Sfx.play_3d(&"fan_tornado", focus_point(), 4.0, 0.0, 0.7)
		_wind_burst_fx()
		if _player and _in_sector(_player.global_position, wind_length * model_scale, wind_cone_half):
			var origin := _mouth_pos()
			var rock := _shelter(origin, _player.global_position)
			if rock:
				rock.call("mark_blocked")
				_blocked_rocks.append(rock)
			else:
				var dir := _flat(_player.global_position - global_position).normalized()
				player_blown_off.emit(dir)
	if ct >= L:
		_after_attack()


# ------------------------------------------------------------------ chuyển pha 2: gầm + sét

func _roar_update(delta: float) -> void:
	if _player:
		_face(_player.global_position, delta * 0.4)
	_bolt_t -= delta
	if _bolt_t <= 0.0:
		_bolt_t = 0.08
		_wing_storm_fx(1.0)
	if _t >= roar_time:
		_wing_storm_fx(0.0)
		_strikes.clear()
		storm_changed.emit(false)
		_set_stage(Stage.AIR_A)
		hp_max = phase2_hp
		hp = hp_max
		boss_health_changed.emit(hp, hp_max)
		_start_takeoff()


func _update_strikes(delta: float) -> void:
	if _strikes.is_empty():
		return
	for s in _strikes:
		if bool(s["done"]):
			continue
		var at: float = s["at"]
		if s["ring"] == null and _t >= at - strike_warn:
			var p: Vector3 = s["pos"]
			if bool(s["aim"]) and _player:
				p = Vector3(_player.global_position.x, global_position.y, _player.global_position.z)
				s["pos"] = p
			var ring := _disc_mesh(strike_radius, Color(1.0, 0.85, 0.2, 0.35))
			_fx.add_child(ring)
			ring.global_position = p + Vector3.UP * 0.07
			s["ring"] = ring
		if _t >= at:
			s["done"] = true
			var p2: Vector3 = s["pos"]
			if s["ring"] != null and is_instance_valid(s["ring"]):
				(s["ring"] as Node).queue_free()
			_bolt(p2 + Vector3(_rng.randf_range(-3, 3), 28.0, _rng.randf_range(-3, 3)), p2, 0.35, Color(1.0, 0.95, 0.7), 0.18)
			_spark_at(p2, Color(1.0, 0.9, 0.4), 8)
			Sfx.play_3d(&"thunder_strike", p2, 0.5, 0.1, 0.95)
			if _player and _flat(_player.global_position - p2).length() <= strike_radius:
				_hurt_player(roar_strike_damage, _player.global_position - p2)


# ------------------------------------------------------------------ cất cánh / đáp / trên không

func _start_takeoff() -> void:
	_set_act(Act.TAKEOFF)
	_begin_clip_motion(_alt)
	_play("ground_takeoff", 0.2)
	Sfx.play_3d(&"fan_wind_wave", focus_point(), 2.0, 0.0, 0.6)


func _takeoff_update(_delta: float) -> void:
	if _t >= _clip_len("ground_takeoff"):
		_end_clip_motion(_alt_base + hover_height * model_scale)
		_play("air_hover_loop", 0.0)
		_set_act(Act.HOVER)
		_air_cd = 1.5


func _hover_update(delta: float) -> void:
	_hover_move(delta)
	if _player:
		_face(_player.global_position, delta)
	_air_cd -= delta
	if _air_cd <= 0.0:
		if _next_air_dive:
			_start_dive()
		else:
			_start_air_fire()
		# xen kẽ, thỉnh thoảng lặp 1 đòn
		if air_fire_chance >= 0.0:
			_next_air_dive = not _next_air_dive or _rng.randf() >= air_fire_chance
		else:
			_next_air_dive = not _next_air_dive if _rng.randf() < 0.75 else _next_air_dive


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
	return (air_gap_c if stage == Stage.AIR_C else air_gap_a) * _rng.randf_range(0.85, 1.25)


func _start_air_fire() -> void:
	_set_act(Act.AIR_FIRE)
	_sub = 0
	_play("air_fire_breath_start", 0.2)
	var fwd := _fwd()
	_patch_pos = Vector3(global_position.x, arena_center.y, global_position.z) + fwd * 6.0 * model_scale
	var sc := air_fire_scale_c if stage == Stage.AIR_C else 1.0
	_patch = _make_fire_patch(air_fire_patch_radius * sc)
	_fx.add_child(_patch)
	_patch.global_position = _patch_pos
	_patch.visible = false


func _air_fire_update(delta: float) -> void:
	_alt = move_toward(_alt, hover_height * model_scale, climb_speed * delta)
	if _player:
		_face(_player.global_position, delta * 0.8)
	var start_len := _clip_len("air_fire_breath_start")
	var sc := air_fire_scale_c if stage == Stage.AIR_C else 1.0
	var dur := air_fire_time * (1.35 if stage == Stage.AIR_C else 1.0)
	if _sub == 0 and _t >= start_len:
		_sub = 1
		_t = 0.0
		_play("air_fire_breath_loop", 0.0)
		Sfx.play_3d(&"fan_tornado", _mouth_pos(), 2.0, 0.04, 0.68)
		if _patch:
			_patch.visible = true
	if _sub == 1:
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
				BurnStatus.ignite(_player, int(fire_tick_damage * (1.25 if stage == Stage.AIR_C else 1.0)), 0.35, 2.0, 3)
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
	_clear_telegraph()
	_telegraph = _disc_mesh(bite_radius * model_scale, Color(1, 0.15, 0.1, 0.32))
	_fx.add_child(_telegraph)
	_telegraph.global_position = _dive_target + Vector3.UP * 0.06
	Sfx.play_3d(&"boss_roar", focus_point(), 0.0, 0.05, 1.2)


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
				_clear_telegraph()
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
		4:   # đuối sức: đáp xuống đứng thở cho cận chiến đánh
			_alt = move_toward(_alt, 0.0, climb_speed * delta)
			if _t >= air_rest_time:
				_sub = 3
				_t = 0.0
				_play("air_climb_loop", 0.2)


func _land_update(delta: float) -> void:
	# 75%: bay về chỗ đáp (trong sân, giữa rồng và Foxy) rồi đáp xuống (ground_takeoff phát ngược)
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
				goal = _player.global_position + away.normalized() * 13.0 * model_scale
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
				_start_wind()


func _fall_update(_delta: float) -> void:
	# clip luôn hạ đủ 20 m: ngã lúc đang bay thấp (giữa cú táp) thì chạm sàn là dừng, không rơi xuyên xuống dưới
	if _t >= _clip_len("air_hurt_fall") or (_fall_low and _alt <= 0.0):
		_collapse()


## Quỵ xuống sàn → DOWN_WAIT
func _collapse() -> void:
	_settle_ground()
	_shake(0.35)
	Sfx.play_3d(&"hammer_knockup_slam", global_position, 1.5, 0.05, 0.70)
	_dust_ring(global_position, 9.0 * model_scale)
	_set_act(Act.DOWN_WAIT)
	_downed_fire_t = 2.5
	_downed_hit = false
	# nằm thêm chút rồi gượng dậy (idle chậm – hết sức)
	_wait = 1.5


func _down_wait_update(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_play("ground_idle_loop", 0.6, 0.6)
		return
	if _player == null:
		return
	_face(_player.global_position, delta * 0.5)
	if _downed_hit:
		_downed_hit = false
		if not _final_started:
			_start_final()
		return
	if _flat_dist(_player.global_position) > downed_near:
		_downed_fire_t -= delta
		if _downed_fire_t <= 0.0:
			_downed_fire_t = downed_fire_interval
			_start_fire()


## TỰ BẠO (mốc 10%): Foxy đánh trúng khi đứng gần (≤ downed_near), hoặc máu về 0. Trong `final_charge` s rồng gầm,
## quanh mình bọc 1 khối cầu sáng vàng + sấm chớp; hết giờ khối cầu co lại rồi nổ lan ra khắp màn, sét đánh khắp nơi.
## Sống sót: chỉ cần đứng ngoài `final_kill_radius` (máu về 1). Xong vụ nổ rồng chết.
func _start_final() -> void:
	_final_started = true
	_cancel_attack_fx()
	_set_act(Act.FINAL)
	_final_r = -1.0
	_final_resolved = false
	_final_orb = MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 1.0
	om.height = 2.0
	_final_orb.mesh = om
	var omat := _glow_mat(Color(1.0, 0.85, 0.3), 4.0)
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.albedo_color = Color(1.0, 0.85, 0.3, 0.55)
	omat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_final_orb.material_override = omat
	_final_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(_final_orb)
	_final_orb.global_position = focus_point()
	_final_orb.scale = Vector3.ONE * 2.0
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.85, 0.35)
	ol.light_energy = 8.0
	ol.omni_range = 30.0 * model_scale
	_final_orb.add_child(ol)
	create_tween().tween_property(_final_orb, "scale", Vector3.ONE * 15.0 * model_scale, final_charge * 0.8) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_play("ground_phase2_transition", 0.2, _clip_len("ground_phase2_transition") / (final_charge + 0.6))
	Sfx.play_3d(&"boss_roar", focus_point(), 5.0, 0.0, 0.75)
	_telegraph = _disc_mesh(final_kill_radius, Color(1.0, 0.95, 0.3, 0.35))
	_fx.add_child(_telegraph)
	_telegraph.global_position = global_position + Vector3.UP * 0.07
	get_tree().call_group("hud", "flash_message", "Rồng TỰ BẠO! Chạy xa và NẤP SAU ĐÁ!", 2.0)
	if wind_natural_rocks and final_far_ratio >= 0.0:
		_raise_shelter("Rồng TỰ BẠO! Chạy xa và NẤP SAU ĐÁ!", final_kill_radius + 1.0)
	storm_changed.emit(true)


func _final_update(delta: float) -> void:
	_bolt_t -= delta
	if _t < final_charge:
		if _bolt_t <= 0.0:
			_bolt_t = 0.08
			_wing_storm_fx(1.3)
			# sấm chớp quanh khối cầu
			if _final_orb:
				var c0 := _final_orb.global_position
				var rr := _final_orb.scale.x
				var d0 := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1)).normalized()
				_bolt(c0 + d0 * rr * 0.3, c0 + d0 * rr * 1.1, 0.35 * model_scale, Color(1.0, 0.95, 0.6), 0.1)
		return
	if _wing_lights.size() > 0 and _wing_lights[0].light_energy > 0.0:
		_wing_storm_fx(0.0)
	if _final_r < 0.0 and _final_orb and is_instance_valid(_final_orb) and _t < final_charge + 0.25:
		# khối cầu co lại trước khi nổ
		_final_orb.scale = _final_orb.scale.lerp(Vector3.ONE * 0.6, 1.0 - exp(-14.0 * delta))
		return
	if _final_r < 0.0:
		# nổ: đá sát rồng vỡ banh
		_final_r = 0.0
		if _final_orb and is_instance_valid(_final_orb):
			_final_orb.queue_free()
		_final_orb = null
		# vỏ cầu sáng nở ra theo vòng nổ
		_final_shell = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		_final_shell.mesh = sm
		var smat := _glow_mat(Color(1.0, 0.9, 0.45), 2.5)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(1.0, 0.9, 0.45, 0.32)
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_final_shell.material_override = smat
		_final_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx.add_child(_final_shell)
		_final_shell.global_position = global_position
		# vòng vàng rực ở mép vụ nổ (lan ra khắp màn)
		_final_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.9
		tm.outer_radius = 1.0
		tm.rings = 64
		tm.ring_segments = 8
		_final_ring.mesh = tm
		_final_ring.material_override = _glow_mat(Color(1.0, 0.82, 0.25), 7.0)
		_final_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx.add_child(_final_ring)
		_final_ring.global_position = global_position + Vector3.UP * 1.0
		_final_wall = MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 1.0
		wm.bottom_radius = 1.0
		wm.height = 1.0
		wm.radial_segments = 64
		wm.cap_top = false
		wm.cap_bottom = false
		_final_wall.mesh = wm
		var wmat := _glow_mat(Color(1.0, 0.85, 0.3), 3.5)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.albedo_color = Color(1.0, 0.85, 0.3, 0.5)
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_final_wall.material_override = wmat
		_final_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx.add_child(_final_wall)
		_final_wall.global_position = global_position + Vector3.UP * 6.0
		# chớp sáng lúc nổ
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.9, 0.55)
		flash.light_energy = 30.0
		flash.omni_range = 120.0
		_fx.add_child(flash)
		flash.global_position = global_position + Vector3.UP * 8.0
		var ftw := flash.create_tween()
		ftw.tween_property(flash, "light_energy", 0.0, 0.9)
		ftw.tween_callback(flash.queue_free)
		_clear_telegraph()
		_shake(0.6)
		Sfx.play_3d(&"armor_break", focus_point(), 6.0, 0.0, 0.6)
		for r in get_tree().get_nodes_in_group("dragon_rock"):
			if _flat_dist((r as Node3D).global_position) <= final_kill_radius + 1.0:
				r.call("shatter")
		_telegraph = _disc_mesh(1.0, Color(1.0, 1.0, 0.85, 0.4))
		_fx.add_child(_telegraph)
		_telegraph.global_position = global_position + Vector3.UP * 0.08
	_final_r += final_spread_speed * delta
	if _telegraph:
		_telegraph.scale = Vector3(_final_r, 1.0, _final_r)
	if _final_shell:
		_final_shell.scale = Vector3(_final_r, _final_r * 0.55, _final_r)
	if _final_wall:
		_final_wall.scale = Vector3(maxf(_final_r, 0.5), 12.0, maxf(_final_r, 0.5))
	if _final_ring:
		# vòng dày dần theo bán kính (mép vụ nổ luôn rõ): tiết diện ~2,5 m
		var th := clampf(4.0 / maxf(_final_r, 1.0), 0.03, 0.6)
		(_final_ring.mesh as TorusMesh).inner_radius = 1.0 - th
		_final_ring.scale = Vector3.ONE * maxf(_final_r, 0.5)
	if _bolt_t <= 0.0:
		_bolt_t = 0.035
		# sét DÀY ĐẶC: dọc vòng nổ + rải khắp màn (chỉ vài tia có đèn – đỡ nặng máy)
		for _i in 2:
			var a := _rng.randf() * TAU
			var p := global_position + Vector3(cos(a), 0, sin(a)) * _final_r
			_bolt_n += 1
			_bolt(p + Vector3(0, 26, 0), p, 0.45, Color(1.0, 0.97, 0.75), 0.14, _bolt_n % 6 == 0)
		for _j in 6:
			var a2 := _rng.randf() * TAU
			var r2 := sqrt(_rng.randf()) * (arena_radius + 30.0)
			var p2 := arena_center + Vector3(cos(a2) * r2, 0.0, sin(a2) * r2)
			_bolt_n += 1
			_bolt(p2 + Vector3(_rng.randf_range(-5, 5), _rng.randf_range(28, 40), _rng.randf_range(-5, 5)), p2, 0.4, Color(1.0, 0.95, 0.7), 0.16, _bolt_n % 6 == 0)
			if _j < 2:
				_spark_at(p2, Color(1.0, 0.9, 0.4), 3)
	if not _final_resolved and _player and _final_r >= _flat_dist(_player.global_position):
		_final_resolved = true
		_resolve_final()
	if _final_r > arena_radius * 2.0 + 20.0:
		_clear_telegraph()
		for n in [_final_shell, _final_ring, _final_wall]:
			if n and is_instance_valid(n):
				(n as Node).queue_free()
		_final_shell = null
		_final_ring = null
		_final_wall = null
		_final_r = -1.0
		_shatter_blocked()
		# tự bạo xong → rồng chết (Foxy chết cùng lúc = đồng quy)
		hp = 0.0
		boss_health_changed.emit(hp, hp_max)
		_die()


func _resolve_final() -> void:
	var d := _flat_dist(_player.global_position)
	var h := _player.get_node_or_null("Health")
	if h == null:
		return
	_bolt(_player.global_position + Vector3(0, 26, 0), _player.global_position + Vector3.UP * 0.5, 0.45, Color(1, 1, 0.85), 0.2)
	if final_near_ratio >= 0.0 and final_far_ratio >= 0.0:
		_resolve_final_ratio(d, h)
		return
	# 12/2026 (Trang): chỉ cần chạy đủ xa (ngoài final_kill_radius) là sống – không cần đá chắn
	if d > final_kill_radius:
		var rock := _shelter(global_position, _player.global_position)
		if rock:
			rock.call("mark_blocked")
			_blocked_rocks.append(rock)
		if final_survive_hp_to_one and int(h.get("hp")) > 1:
			h.set("hp", 1)
			h.emit_signal("changed", 1, int(h.get("max_hp")))
		if _player.has_method("trigger_screen_shake"):
			_player.call("trigger_screen_shake", 0.3, 0.4)
	else:
		_kill_player()


## Vụ nổ trừ theo tỉ lệ máu tối đa, qua đường nhận đòn thường (giáp, giảm sát thương, bất tử của chiêu R vẫn có tác dụng)
func _resolve_final_ratio(d: float, h: Node) -> void:
	var rock := _shelter(global_position, _player.global_position) if d > final_kill_radius else null
	if rock:
		rock.call("mark_blocked")
		_blocked_rocks.append(rock)
	else:
		# bất tử ngắn sau một đòn vừa trúng (cháy…) không giúp thoát vụ nổ; bất tử dài hơn (vừa hồi sinh) thì có
		if float(h.get("_invuln")) <= float(h.get("invulnerable_time")):
			h.set("_invuln", 0.0)
		h.call("damage", ceili(float(h.get("max_hp")) * (final_near_ratio if d <= final_kill_radius else final_far_ratio)), global_position)
	if _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", 0.3, 0.4)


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


func _kill_player() -> void:
	var h: Node = _player.get_node_or_null("Health") if _player else null
	if h == null:
		return
	h.set("immune", false)
	h.set("_invuln", 0.0)
	h.call("damage", 99999, global_position)


func _cancel_attack_fx() -> void:
	_clear_telegraph()
	_set_fire_fx(false)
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
	global_position = _clamp_arena(global_position + _flat(v), arena_radius)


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
			"wing_l": _wing_l = part
			"wing_r": _wing_r = part
	# điểm dọc cánh + đèn chớp ở đầu cánh (sét cánh lúc gầm / sét lớn)
	for side in ["L", "R"]:
		var chain: Array = []
		for bn in ["upperWing." + side, "lowerWing." + side, "wingHand." + side, "wingMiddle4." + side,
				"wingMiddle7." + side + "_end"]:
			if _skel.find_bone(bn) < 0:
				continue
			var wa := BoneAttachment3D.new()
			wa.name = "Att_" + bn.replace(".", "_")
			wa.bone_name = bn
			_skel.add_child(wa)
			chain.append(wa)
		if chain.size() > 0:
			_wing_chain.append(chain)
			var wl := OmniLight3D.new()
			wl.light_color = Color(1.0, 0.88, 0.4)
			wl.light_energy = 0.0
			wl.omni_range = 18.0 * model_scale
			(chain[chain.size() - 1] as Node3D).add_child(wl)
			_wing_lights.append(wl)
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

func _attach_telegraph() -> void:
	if _telegraph == null:
		return
	add_child(_telegraph)
	# sector mesh mở theo +Z → xoay 180° cho khớp hướng mặt rồng (−Z)
	_telegraph.rotation.y = PI
	_telegraph.position = Vector3(0, 0.06, 0)


func _move_telegraph_to(p: Vector3) -> void:
	if _telegraph and _telegraph.top_level == false and _telegraph.get_parent() == _fx:
		_telegraph.global_position = p + Vector3.UP * 0.06


func _clear_telegraph() -> void:
	if _telegraph and is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = null


func _sector_mesh(r: float, half_deg: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for i in n:
		var a0 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i) / n)
		var a1 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i + 1) / n)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)) * r)
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)) * r)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat_mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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


func _set_fire_fx(on: bool, origin := Vector3.ZERO, dir := Vector3.FORWARD, length := 10.0) -> void:
	if not on:
		if _fire_fx:
			_fire_fx.emitting = false
		return
	if _fire_fx == null:
		_fire_fx = CPUParticles3D.new()
		_fire_fx.amount = 320
		_fire_fx.lifetime = 0.9
		_fire_fx.local_coords = false
		_fire_fx.direction = Vector3(0, 0, -1)
		_fire_fx.spread = 20.0
		# lửa phình to dần theo quãng bay (đầu luồng nhỏ, cuối luồng – xa hàng chục mét – thành khối lớn)
		var sc_curve := Curve.new()
		sc_curve.max_value = 3.0
		sc_curve.add_point(Vector2(0.0, 0.35))
		sc_curve.add_point(Vector2(1.0, 3.0))
		_fire_fx.scale_amount_curve = sc_curve
		_fire_fx.gravity = Vector3.ZERO
		_fire_fx.scale_amount_min = 1.0
		_fire_fx.scale_amount_max = 6.0
		var m := SphereMesh.new()
		m.radial_segments = 12   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
		m.rings = 6
		m.radius = 0.4
		m.height = 0.8
		m.material = _glow_mat(Color(1.0, 0.45, 0.08), 3.5)
		_fire_fx.mesh = m
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 0.95, 0.5, 1))
		grad.set_color(1, Color(0.6, 0.08, 0.0, 0))
		_fire_fx.color_ramp = grad
		if soft_fire:
			_soften_fire(_fire_fx)
		_fx.add_child(_fire_fx)
	_fire_fx.global_position = origin
	if dir.length_squared() > 0.0001:
		_fire_fx.look_at(origin + dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.FORWARD)
	var v := length / maxf(_fire_fx.lifetime, 0.1)
	_fire_fx.initial_velocity_min = v * 0.85
	_fire_fx.initial_velocity_max = v * 1.05
	_fire_fx.emitting = true


static var _soft_fire_mat: StandardMaterial3D


static func _soft_fire_material() -> StandardMaterial3D:
	if _soft_fire_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_soft_fire_mat = StandardMaterial3D.new()
		_soft_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_soft_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_soft_fire_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_soft_fire_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_soft_fire_mat.billboard_keep_scale = true
		_soft_fire_mat.vertex_color_use_as_albedo = true
		_soft_fire_mat.albedo_texture = tex
		_soft_fire_mat.disable_receive_shadows = true
	return _soft_fire_mat


static func warm_instanced_materials() -> Array[Material]:
	return [_soft_fire_material(), _glow_mat(Color(1.0, 0.95, 0.7), 6.0)]


func _soften_fire(fx: CPUParticles3D) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.5
	q.material = _soft_fire_material()
	fx.mesh = q
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.amount = 200
	fx.spread = 13.0
	fx.scale_amount_min = 0.6
	fx.scale_amount_max = 1.5
	fx.angle_max = 360.0
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.45, 0.75))
	g.set_color(1, Color(0.35, 0.03, 0.0, 0.0))
	g.add_point(0.35, Color(1.0, 0.42, 0.08, 0.55))
	g.add_point(0.75, Color(0.75, 0.12, 0.02, 0.35))
	fx.color_ramp = g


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
	if soft_fire:
		_soften_fire(p)
		p.amount = 70
		p.spread = 20.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.4
	root.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.15)
	l.light_energy = 2.0
	l.omni_range = r * 2.5
	l.position.y = 1.0
	root.add_child(l)
	return root


static var _bolt_box: BoxMesh
var _bolt_mats := {}


## Tia sét răng cưa từ `a` tới `b` (các đoạn hộp mảnh phát sáng) + chớp sáng
func _bolt(a: Vector3, b: Vector3, width: float, col: Color, life: float, with_light := true) -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	_fx.add_child(root)
	var segs := 9
	var prev := a
	if not _bolt_mats.has(col):
		_bolt_mats[col] = _glow_mat(col, 6.0)
	if _bolt_box == null:
		_bolt_box = BoxMesh.new()
	# cả tia = 1 MultiMesh dùng chung khối hộp đơn vị (trước đây mỗi khúc một mesh mới: gầm gọi sét ~70 mesh / nhịp, web khựng 0,1–0,25 s)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _bolt_box
	mm.instance_count = segs
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _bolt_mats[col]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	mmi.global_transform = Transform3D.IDENTITY
	var side := (b - a).cross(Vector3.RIGHT if absf((b - a).normalized().x) < 0.9 else Vector3.FORWARD).normalized()
	var side2 := (b - a).cross(side).normalized()
	for i in range(1, segs + 1):
		var k := float(i) / segs
		var p := a.lerp(b, k)
		if i < segs:
			var j := (b - a).length() * 0.06
			p += side * _rng.randf_range(-j, j) + side2 * _rng.randf_range(-j, j)
		var seg := p - prev
		var bas := Basis.IDENTITY
		if seg.length_squared() > 0.0001:
			bas = Basis.looking_at(seg, Vector3.UP if absf(seg.normalized().y) < 0.95 else Vector3.RIGHT)
		mm.set_instance_transform(i - 1, Transform3D(bas * Basis.from_scale(Vector3(width, width, seg.length())), (prev + p) * 0.5))
		prev = p
	var tw := root.create_tween()
	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.85, 0.35)
		l.light_energy = 9.0
		l.omni_range = 22.0
		root.add_child(l)
		l.global_position = b + Vector3.UP
		tw.tween_property(l, "light_energy", 0.0, life)
	else:
		tw.tween_interval(life)
	tw.tween_callback(root.queue_free)


## Sét tỏa ra từ 2 cánh (kiểu rồng gọi bão): chạy dọc xương cánh, bắn tỏa ra ngoài / lên trời, thỉnh thoảng giật
## xuống đất cạnh rồng; đầu cánh chớp sáng. strength 0 = tắt đèn cánh.
func _wing_storm_fx(strength: float) -> void:
	for wl in _wing_lights:
		wl.light_energy = _rng.randf_range(4.0, 11.0) * strength
	if strength <= 0.0:
		return
	var col := Color(1.0, 0.92, 0.5)
	var w := 0.4 * model_scale * strength
	var center := global_position + Vector3.UP * (_alt + 4.0 * model_scale)
	for chain in _wing_chain:
		var pts: Array = chain
		# chạy dọc cánh (gốc → đầu cánh)
		for i in range(pts.size() - 1):
			if _rng.randf() < 0.7:
				_bolt((pts[i] as Node3D).global_position, (pts[i + 1] as Node3D).global_position, w * 0.8, col, 0.12)
		# tỏa ra ngoài + lên trời từ 1 điểm ngẫu nhiên trên cánh
		var from: Vector3 = (pts[_rng.randi_range(0, pts.size() - 1)] as Node3D).global_position
		var out := _flat(from - center)
		out = out.normalized() if out.length() > 0.1 else _fwd()
		var reach := _rng.randf_range(8.0, 15.0) * model_scale * strength
		var to := from + out * reach + Vector3.UP * _rng.randf_range(5.0, 14.0) * model_scale
		to += Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
		_bolt(from, to, w, col, 0.2)
		# giật xuống đất quanh rồng
		if _rng.randf() < 0.3:
			var tip: Vector3 = (pts[pts.size() - 1] as Node3D).global_position
			var g := tip + out * _rng.randf_range(3.0, 8.0) * model_scale
			g.y = arena_center.y
			_bolt(tip, g, w, col, 0.18)
			_spark_at(g, col, 4)


func _wind_burst_fx() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = 90
	p.lifetime = 1.0
	p.local_coords = false
	p.direction = Vector3(0, 0, -1)
	p.spread = wind_cone_half
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 40.0
	p.gravity = Vector3.ZERO
	var m := BoxMesh.new()
	m.size = Vector3(0.08, 0.08, 1.6)
	m.material = _glow_mat(Color(0.85, 0.95, 1.0), 1.5)
	p.mesh = m
	_fx.add_child(p)
	p.global_position = _mouth_pos()
	p.look_at(p.global_position + _fwd(), Vector3.UP)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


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
