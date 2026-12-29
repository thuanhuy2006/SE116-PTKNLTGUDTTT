class_name ElderrootBoss
extends CharacterBody3D

## Boss Rừng rậm – Elderroot, kẻ xâm lược ngoài hành tinh chiếm Cổ thụ Mẹ, hút sinh khí khu rừng (và sức mạnh của Sylph) (màn boss levels/forest/forest_boss.tscn).
## Model `Elderroot_Boss.glb` (cao ~5,3 m, quay mặt +Z; clip Spawn_Intro, Idle, Walk, Attack_Claw, Skill1_RootEruption,
## Skill2_ThornBarrage, Skill3_EchoRoar, Hit, Death). Không chia giai đoạn:
## 12/2026 (rework, 2 pha – xem "REWORK" cuối file): CẢNH MỞ ĐẦU (~9 s, bấm bất kỳ phím / chạm để bỏ qua; đánh lại
## chỉ gầm 2 s) → PHA 1 "Kẻ Gác Cổng" (100% → 50%): cào (1–2 nhát), nhảy đập (bóng boss lớn dần chỗ rơi, trượt → kẹt tay),
## GỌI HOA HẠT (tối đa `flower_max`, chém hoa để dừng hạt hoặc bỏ mặc mà đánh boss) → CHUYỂN PHA (50%, cảnh 3–4 s, không
## sát thương): nhảy về mép bắc (`wall_point`), gầm, ô nhiễm tím lan ra sân, hoa héo → PHA 2 "Rễ Trỗi Dậy" (50% → 1 máu):
## đứng cắm rễ tại chỗ, RỄ TRỒI (tay cắm xuống đất, gò đất chạy trước, rễ đâm lên sau, `erupt_speed` m/s – không vạch báo),
## DẬM RỄ khi Foxy áp sát lâu (nhấc chân + thân sáng tím, không vòng báo); sau mỗi `erupts_per_rest` lần rễ trồi thì kiệt sức
## `exhausted_time` s (lõi sáng, ×`exposed_mult`) → 1 MÁU: dừng mọi đòn, CẢNH KẾT LIỄU (chỉ là cảnh – Foxy bất tử, bấm 1 lần).
## Bỏ: Hút Sinh Khí, tường gai + đợt rễ, pha vỏ + 3 hoa, nổi điên 30%, sơ hở do cào trượt, mưa hạt từ ngực boss.
## (Mô tả cũ bên dưới giữ để tham khảo các hàm còn dùng lại.)
## 12/2026 (Trang) – 3 pha (CŨ):
## - PHA 1 (900 → 2/3 máu): chỉ CÀO, NHẢY ĐẬP và MƯA HẠT (mỗi lần 1 đợt hạt rồi đổi đòn, hồi `volley_cooldown` s).
## - MỐC 2/3 (`thresholds[0]`): boss nhảy về `wall_point` (sát vách núi phía bắc), dựng TƯỜNG GAI tím quanh mình
##   (không nhận sát thương, Foxy bị đẩy ra ngoài), rồi gọi RỄ TRỒI `wall_waves` đợt (mỗi đợt 2–4 vệt chạy từ mép sân,
##   hướng bất kỳ, đan chéo qua chỗ Foxy), cách nhau `wall_wave_gap` s; đợt cuối là RỄ XOÁY toả từ boss quét 1 vòng
##   theo chiều kim đồng hồ. Xong thì tường gai sụp, boss xuống
##   sân đánh tiếp với đủ bộ đòn (cào, nhảy đập, mưa hạt, rễ trồi, dậm rễ).
## - MỐC 1 MÁU (`thresholds[1]` = 0 → chặn ở 1 máu): boss nhảy về giữa sân, khoác vỏ, mọc 3 bông hoa (có thanh máu);
##   boss chỉ MƯA HẠT liên tục (hoa bắn hạt, cứ `seed_interval[0]` s một đợt). Chém đứt cả 3 hoa → vỏ vỡ, boss gầm
##   (clip Spawn_Intro) → CẢNH KẾT LIỄU: camera lại gần boss, Sylph "đây là cơ hội", camera ra sau lưng Foxy (tư thế cuối
##   clip Dash), biểu tượng chuột trái nhấp nháy; người chơi bấm → Foxy chém lướt, vệt chém bay trúng boss, camera
##   tập trung vào cảnh boss gục.
## - Rễ trồi: báo `root_windup` (0,4 s), dài `root_length` (30 m), đâm lên `root_speed` m/s, đứng `root_linger` (0,5 s) rồi sụp.
## - Từ sau mốc 2/3: DẬM RỄ – Foxy đứng sau lưng boss ≥ `stomp_back_time` s → vòng tím báo `stomp_windup` s rồi rễ
##   đâm lên quanh thân boss, hất Foxy ra (chặn kiểu đứng sau lưng chém mãi).
## - SƠ HỞ (phản công): nhảy đập trượt Foxy → tay kẹt dưới đất `leap_stuck_time` s; cào trượt `claw_miss_to_stagger`
##   nhát liền → loạng choạng `claw_stagger_time` s. Trong lúc sơ hở lõi ngực nhấp nháy sáng – nhận ×`exposed_mult`.
## - Sau mốc 30%: đánh nhanh hơn (`enrage_speed`), cào xong thỉnh thoảng nối 1 vệt rễ trồi.
## - Còn `drain_at` máu: HÚT SINH KHÍ (1 lần) – gầm, rễ trói, hút máu Foxy xuống `drain_to_hp`; chậm thời gian + zoom,
##   Sylph (bong bóng) bật KHIÊN GIÓ: hất boss lùi + choáng `drain_stun` s, Foxy miễn mọi sát thương tới khi boss chết.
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
const ENEMY_SFX := preload("res://entities/enemies/enemy_sfx.gd")
## preload để ShaderWarmup quét được (hoa / hạt chỉ được gọi qua class_name)
const _FLOWER_SCRIPT := preload("res://entities/bosses/forest/boss_seed_flower.gd")
const _FLOWER_MODEL_SCRIPT := preload("res://entities/bosses/forest/seed_flower_model.gd")

enum State { DORMANT, INTRO, CHASE, CLAW, ROOT, ROAR, SHIELD, STUN, DEAD, LEAP, STOMP, DRAIN, EXPOSED, VOLLEY, WALL, FINISH, TRANSITION, PLANT, SUMMON, ERUPT }

@export var display_name := "Elderroot – Kẻ Xâm Lược"
@export var max_hp := 900.0
## [mốc chuyển pha 2, mốc cảnh kết liễu (0 → chặn ở 1 máu)]
@export var thresholds := PackedFloat32Array([0.5, 0.0])
@export_group("Rework 2 pha")
## Pha 1 – Gọi Hoa Hạt: tối đa từng này hoa cùng lúc; mỗi lần gọi 1–2 hoa; chỉ gọi lại khi không còn hoa nào
@export var flower_max := 2
## hồi chiêu sau khi bông hoa cuối bị chém (s)
@export var flower_summon_cd := 16.0
## lần gọi hoa đầu tiên sau khi vào trận (s)
@export var flower_first_delay := 6.0
## mỗi hoa bắn 1 loạt hạt vào chỗ Foxy cứ chừng này giây
@export var flower_fire_interval := 3.2
@export var flower_summon_hits := 3
## Pha 2 – Rễ Trồi: báo bằng điệu bộ `erupt_windup` s, gò đất chạy `erupt_speed` m/s, rễ đâm lên sau gò `erupt_lag` m
@export var erupt_windup := 0.85
@export var erupt_speed := 16.0
@export var erupt_lag := 1.6
@export var erupt_length := 30.0
## giãn cách giữa 2 lần rễ trồi (s) – khoảng thở
@export var erupt_gap := 1.6
## sau chừng này lần rễ trồi thì kiệt sức `exhausted_time` s
@export var erupts_per_rest := 3
@export var exhausted_time := 3.0
## Dậm Rễ pha 2: Foxy đứng trong `stomp_range` quá chừng này giây
@export var stomp_near_time := 1.2
## Cảnh mở đầu: lời Sylph (data/dialogue/forest.json)
@export var intro_line := "forest.boss_intro"
@export var phase2_banner := "Pha 2 – Rễ Trỗi Dậy"
## Cào: phát đoạn lấy đà chậm lại (×) cho dễ đọc + vuốt sáng cam đỏ dần tới lúc vung
@export var claw_tell_slow := 0.7
@export_group("")
@export var move_speed := 3.4
@export var turn_speed := 5.5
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
## 12/2026 (Trang): rễ trồi nhanh hơn + xa gấp đôi (cũ: báo 1,0 s, dài 15 m, chạy 30 m/s)
@export var root_windup := 0.8
@export var root_length := 30.0
## tốc độ rễ đâm lên dọc vệt (m/s)
@export var root_speed := 90.0
@export var root_width := 1.8
@export var attack_gap := 0.7
## MƯA HẠT (đòn thường): hồi chiêu (s), chỉ dùng khi Foxy cách xa hơn `volley_min_dist` m
@export var volley_cooldown := 7.0
@export var volley_min_dist := 3.0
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
@export var root_linger := 0.8
@export var root_touch_damage := 8
## (12/2026, Trang: hình rễ cao 2 m nhưng va chạm chỉ tính 1 m – Foxy nhảy cao hơn chừng này là qua, kể cả lúc rễ mới đâm lên)
@export var root_clear := 1.0
## rễ đâm lên cao `root_peak` m (đỉnh rễ so với mặt đất) rồi lún xuống nằm lại cao `root_rest` m
## (12/2026, Trang: hình đỉnh 2 m, nằm lại 0,8 m; va chạm theo `root_clear`)
@export var root_peak := 2.0
@export var root_rest := 0.8
@export var enrage_speed := 1.1
## sau mốc 30%: cào xong có xác suất này nối 1 vệt rễ trồi
@export var enrage_root_chance := 0.5
@export_group("Sơ hở sau đòn trượt")
## nhận sát thương ×này trong lúc sơ hở (lõi lộ ra)
@export var exposed_mult := 2.0
## nhảy đập trượt Foxy → tay kẹt dưới đất chừng này giây
@export var leap_stuck_time := 1.5
## cào trượt liền chừng này nhát → loạng choạng
@export var claw_miss_to_stagger := 2
@export var claw_stagger_time := 1.3
## bong bóng Sylph lần đầu boss sơ hở (id trong data/dialogue/forest.json; once – mỗi lượt chơi 1 lần)
@export var exposed_line := "forest.boss_exposed"
@export_group("Dậm Rễ (từ sau vỏ 70%)")
## Foxy trong `stomp_range` m và: đứng lệch khỏi hướng mặt boss > `stomp_back_angle` độ `stomp_back_time` s,
## HOẶC boss ăn ≥ `stomp_hits` đòn trong `stomp_hit_window` s (đứng sát chém liên tục) → dậm
@export var stomp_range := 6.5
@export var stomp_back_angle := 100.0
@export var stomp_back_time := 0.5
@export var stomp_hits := 4
@export var stomp_hit_window := 3.0
@export var stomp_windup := 1.2
@export var stomp_radius := 5.6
@export var stomp_damage := 12
@export var stomp_cooldown := 5.0
@export_group("Hút Sinh Khí (giai đoạn cuối)")
## còn tỉ lệ máu này (sau mốc cuối) → tung Hút Sinh Khí 1 lần; 0 = tắt
@export var drain_at := 0.15
## máu Foxy còn lại sau khi bị hút (không bao giờ hút chết)
@export var drain_to_hp := 10
@export var drain_time := 3.2
## số nhịp hút (mỗi nhịp mất một phần máu, chớp màn, rung – nhịp sau mạnh hơn)
@export var drain_pulses := 6
@export var drain_stun := 2.5
## khung thoại (bong bóng) của Sylph lúc bật khiên – id trong data/dialogue/forest.json
@export var drain_line := "forest.boss_drain_sylph"
@export var shield_line := "forest.boss_wind_shield"
@export_group("Trạng thái đặc biệt")
## vỡ vỏ (cả 2 mốc) → rơi 1 bình máu hồi chừng này máu
@export var heal_orb_amount := 30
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
## sau mốc 30%: hồi rễ trồi nhân hệ số này (gọi thường hơn, mỗi lần vẫn 1 vệt)
@export var enrage_root_cd := 0.45
## thời gian gầm khoác vỏ (s) – trước 2,4
@export var roar_time := 1.7
## Tâm + bán kính sàn đấu (điểm rơi hạt ngẫu nhiên nằm trong đây)
@export var arena_center := Vector3.ZERO
## bật: tâm sàn = chỗ boss đứng lúc vào scene (bỏ qua `arena_center`)
@export var arena_center_from_boss := true
## Trận trong Đấu trường Vô Tận: cảnh xuất hiện ngắn tại sân, chuyển pha và gục không cắt cảnh, rễ dừng ở mép sân
@export var in_arena := false
## Pha 2 trời tối tới mức nào (1 = tối hẳn như trảng rừng)
@export_range(0.0, 1.0) var dark_strength := 1.0
## bán kính sàn: mọi vệt rễ (trừ rễ xoáy) là dây cung của vòng này – xuất phát trên vòng, đâm thẳng tới mép bên kia
@export var arena_radius := 13.0
## boss không đi / nhào ra xa tâm sàn quá bán kính này (chừa khe ≥ 3 m tới mép / cổng – Foxy không bị ép kẹt)
@export var move_radius := 11.0
## bán kính vỏ khiên (Foxy bị đẩy ra ngoài, không đứng lọt vào trong vỏ)
@export var shell_radius := 4.9
@export_group("Pha tường gai (mốc 2/3)")
## chỗ boss nhảy về dựng tường gai (toạ độ thế giới)
@export var wall_point := Vector3(0, 0, -12)
@export var wall_radius := 5.2
## số đợt rễ trồi thường (mỗi đợt ngẫu nhiên `wall_lanes_min`–`wall_lanes_max` vệt), cách nhau `wall_wave_gap` s; đợt cuối là RỄ XOÁY:
## `swirl_lanes` vệt toả ra từ boss lần lượt quét theo chiều kim đồng hồ, bắt đầu từ bên phải
@export var wall_waves := 8
@export var wall_wave_gap := 1.75
## số vệt rễ mỗi đợt (ngẫu nhiên trong khoảng)
@export var wall_lanes_min := 2
@export var wall_lanes_max := 3
@export var swirl_lanes := 24
@export var swirl_step := 0.1
@export var wall_first_delay := 1.5
@export_group("Pha hoa (mốc 1 máu)")
## hạ 3 hoa → boss gầm rồi choáng chừng này giây
@export var final_stun := 3.0
## số vòng hạt rơi mỗi đợt mưa hạt trong pha hoa (đòn thường dùng seed_count[0])
@export var final_seed_count := 6
## cảnh kết liễu – camera lúc Foxy chuẩn bị ra đòn (sau lưng Foxy). Chỉnh trực tiếp lúc đang chạy: bấm F5 vào cảnh,
## mở Remote (cây scene khi chạy) → Elderroot → đổi số, camera đổi theo ngay.
## lùi ra sau Foxy (m)
@export var finish_cam_back := 2.6
## cao so với chân Foxy (m)
@export var finish_cam_height := 0.9
## lệch sang phải Foxy (m, âm = sang trái) – Foxy nằm góc dưới trái khung khi số dương
@export var finish_cam_side := 1.2
## điểm camera nhìn: độ cao trên thân boss (m, tính từ chân boss)
@export var finish_cam_look_height := 3.4
## góc nhìn (độ, nhỏ = zoom vào)
@export var finish_cam_fov := 60.0
## thời gian boss giơ tay (slow motion) tới 90% tư thế; cảnh đầu (camera vào boss) dài `finish_raise_shot` s
@export var finish_raise_time := 2.6
@export var finish_raise_shot := 1.8
## số nhịp khựng nhỏ sau cú khựng chính, khoảng cách + độ dài mỗi nhịp (giây thật)
@export var finish_hit_pulses := 4
@export var finish_pulse_gap := 0.07
@export var finish_pulse_hold := 0.06
## Sylph dạt sang trái Foxy bao nhiêu m, lùi ra sau bao nhiêu m
@export var finish_sylph_side := 4.0
@export var finish_sylph_back := 1.5

var hp := 900.0
var state := State.DORMANT
var shield_index := -1
var _next_th := 0
var _pending_shield := -1
var _t := 0.0
var _atk_cd := 1.5
var _root_cd := 2.0
var _seed_t := 0.0
var _volley_cd := 5.0
var _roared := false
var _wall: Array[Node3D] = []
var _wall_r := 0.0
var _wall_wave := 0
var _wall_t := 0.0
var _stun_roar := false
var _chain_root := false
var _hit_done := false
var _intro_done := false
var _player: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _tint: ShaderMaterial
var _flash := 0.0
var _grunt_ms := 0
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
var _stun_len := 5.0
var _back_t := 0.0
var _stomp_cd := 0.0
var _stomp_ring: MeshInstance3D
var _clock := 0.0
var _claw_miss := 0
var _exposed_len := 1.0
var _exposed_ring: MeshInstance3D
var _hit_times: Array[float] = []
var _drain_done := false
var _drain_from := 0
var _drain_beam: MeshInstance3D
var _drain_burst := false
var _slowmo := false
var _wind: Node3D          # khiên gió quanh Foxy (giai đoạn cuối)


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
	if arena_center_from_boss:
		arena_center = global_position
	_home = global_position
	_prewarm_flowers()


## Hoa hạt / hạt rơi chỉ sinh ra giữa trận (mốc 70% / 30%): dựng sẵn hình (giữ tĩnh trong SeedFlowerModel) + 1 bông mẫu
## ẩn dưới boss để ShaderWarmup vẽ trước vật liệu và CameraOcclusionController dựng sẵn bản mờ (group `fade_warm`).
## Trước 12/2026 trên điện thoại: 3 hoa mọc khựng ~210 ms, loạt hạt đầu ~300 ms, hoa che Foxy lần đầu ~150 ms.
func _prewarm_flowers() -> void:
	var probe := BossSeedFlower.new()
	var h: float = probe.height
	probe.free()
	var holder := Node3D.new()
	holder.name = "FlowerWarm"
	holder.visible = false
	add_child(holder)
	var m: Dictionary = SeedFlowerModel.build(h)
	holder.add_child(m.root)
	holder.add_child(SeedFlowerModel.seed_node(1.0))
	holder.add_child(SeedFlowerModel.seed_node(1.3))
	for mi: Node in holder.find_children("*", "MeshInstance3D", true, false):
		mi.add_to_group(&"fade_warm")


## Vật liệu tia bụi / mảnh vụn (CPUParticles3D – vẽ theo instancing, biến thể shader riêng) để ShaderWarmup vẽ trước
static func warm_instanced_materials() -> Array[Material]:
	return [_chip_mat(), _dust_mat(), _spark_mat(Color.WHITE), _leaf_mat(), SeedStrike._mat(Color.WHITE)]


static func _chip_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.28, 0.17)
	return mat


static func _dust_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.47, 0.36, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


static func _spark_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


static func _leaf_mat() -> StandardMaterial3D:
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.55, 0.95, 0.6)
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return lm


# ------------------------------------------------------------------ API cho BossArena / test

func is_dead() -> bool:
	return state == State.DEAD


func body_radius() -> float:
	return 2.5


func is_invulnerable() -> bool:
	return state in [State.DORMANT, State.INTRO, State.ROAR, State.SHIELD, State.DEAD, State.DRAIN, State.WALL, State.FINISH, State.TRANSITION]


func hp_ratio() -> float:
	return hp / max_hp


## BossArena: boss tự lo camera lúc vào trận (cảnh mở đầu) – sàn đấu không lia camera tới boss nữa
func handles_intro_camera() -> bool:
	return true


## Bắt đầu trận (lần đầu có màn trồi lên; đánh lại sau khi chết thì gầm ngắn)
func start_fight() -> void:
	if state != State.DORMANT:
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D
	add_to_group("enemy")
	boss_active_changed.emit(true)
	boss_health_changed.emit(hp, max_hp)
	get_tree().call_group("hud", "set_boss_title", display_name.split("–")[0].strip_edges())
	get_tree().call_group("hud", "set_boss_stages", 2 if _next_th >= 1 else 1, 2)
	_summon_cd = flower_first_delay
	if not _intro_done:
		_intro_done = true
		if in_arena:
			_arena_intro()
		else:
			_play_intro()
	elif _next_th >= 2:
		_model.visible = true
		_start_final()
	else:
		_model.visible = true
		_short_roar()


## Foxy chết / rơi giữa trận: dọn sân, giữ mốc đã qua, chờ vào lại
func reset_for_retry() -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	_phase_id += 1
	_intro_id += 1
	_intro_skippable = false
	_title_off()
	_claw_glow(-1.0)
	_stomp_tips_off()
	_finish_cleanup(true)
	_cine_end()
	_wall_clear()
	_stun_roar = false
	_clear_fx()
	_clear_flowers()
	_shell_clear()
	_drain_cleanup()
	_exposed_clear()
	_wind_off(false)
	_drain_done = false
	_claw_miss = 0
	_near_t = 0.0
	_erupt_count = 0
	_back_t = 0.0
	_stomp_cd = 0.0
	shield_index = -1
	_set_tint_shield(false)
	get_tree().call_group("hud", "set_boss_shield", false)
	hp = _th_hp(_next_th - 1) if _next_th > 0 else max_hp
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
	if state == State.FINISH:
		return
	if state == State.ROAR or state == State.SHIELD or state == State.DRAIN or state == State.WALL or state == State.TRANSITION:
		_spark(Color(0.6, 1.0, 1.0), 6)
		_shake(0.05)
		ENEMY_SFX.hit(self, true)
		return
	ENEMY_SFX.hit(self)
	_hit_times.append(_clock)
	var mult := stun_mult if state == State.STUN else (exposed_mult if state == State.EXPOSED else 1.0)
	if state == State.EXPOSED:
		_spark_at(_core_pos(), Color(0.9, 0.6, 1.0), 10)
	var nhp := hp - amount * mult
	if _next_th < thresholds.size() and nhp <= _th_hp(_next_th):
		hp = _th_hp(_next_th)
		_next_th += 1
		boss_health_changed.emit(hp, max_hp)
		if _next_th == 1:
			_enter_phase2()
		else:
			_start_final()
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
		if hp > 0.0 and Time.get_ticks_msec() >= _grunt_ms:   # Búa đánh liên tục: 2,5 s mới gầm đau một lần
			_grunt_ms = Time.get_ticks_msec() + 2500
			ENEMY_SFX.act(self, ENEMY_SFX.ROAR_ELDERROOT, 1.2, -4.0)
	_shake(0.12 if heavy else 0.05)
	if hp <= 0.0:
		_die()


## Máu tại mốc `i` (làm tròn; mốc 0 → chặn ở 1 máu)
func _th_hp(i: int) -> float:
	return maxf(roundf(max_hp * thresholds[i]), 1.0)


# ------------------------------------------------------------------ vòng xử lý

func _physics_process(delta: float) -> void:
	if _stop_t > 0.0:
		_stop_t -= delta
		if _stop_t <= 0.0 and _anim:
			_anim.speed_scale = _stop_speed
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_set_tint_shield(state == State.ROAR or state == State.SHIELD or state == State.WALL)
	if state == State.SHIELD or state == State.ROAR or state == State.WALL:
		var k := 0.25 + 0.12 * sin(Time.get_ticks_msec() * 0.006)
		if _flash <= 0.0:
			_tint.set_shader_parameter("tint", Color(0.45, 0.95, 1.0, k))
	_update_lanes(delta)
	if state == State.ROAR or state == State.SHIELD or state == State.WALL:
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
	_clock += delta
	var sp := enrage_speed if _enraged() else 1.0
	match state:
		State.INTRO, State.TRANSITION:
			velocity = Vector3.ZERO
			var hi := _player_health()
			if hi and hi.has_method("grant_quiet_immunity"):
				hi.call("grant_quiet_immunity", 0.5)
		State.PLANT:
			_plant_update(delta)
		State.SUMMON:
			_summon_update()
		State.ERUPT:
			_erupt_update()
		State.CHASE:
			_atk_cd -= delta * sp
			_root_cd -= delta * sp
			_volley_cd -= delta * sp
			_summon_cd -= delta * sp
			_chase(delta * sp)
		State.CLAW:
			_claw_update(sp)
		State.ROOT:
			_root_update(sp)
		State.VOLLEY:
			_volley_update(sp)
		State.LEAP:
			_leap_update(sp)
		State.STOMP:
			_stomp_update(sp)
		State.EXPOSED:
			_exposed_update(delta)
		State.DRAIN:
			_drain_update(delta)
		State.ROAR:
			var hop_t := HOP_TIME if _hop else 0.0
			# 12/2026: hoa khép nụ chỉ còn một nửa thời gian cũ (cũ: hết gầm + 0,5 s)
			if _t >= (hop_t + roar_time + 0.5) * 0.5:
				_bloom_flowers()
			if _hop and _t < HOP_TIME:
				velocity = Vector3.ZERO
				var k := _t / HOP_TIME
				var hp3 := _leap_from.lerp(_leap_to, k)
				hp3.y = _leap_from.y + sin(PI * k) * 3.0
				global_position = hp3
			elif _hop and not _roared:
				global_position = _leap_to
				var tw2 := _rig.create_tween()
				tw2.tween_property(_rig, "scale", Vector3(1.12, 0.85, 1.12), 0.06)
				tw2.tween_property(_rig, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
				_dust_ring(global_position, 5.5, 0.45)
				_dust_puff(global_position, 16)
				_roar_start()
			if _t >= roar_time + hop_t and shield_index == 0:
				_set_state(State.WALL)
				_wall_wave = 0
				_wall_t = wall_first_delay
				_play("Idle")
			elif _t >= roar_time + hop_t:
				_set_state(State.SHIELD)
				_bloom_flowers()
				_seed_t = 0.5
				_play("Idle", 0.35)
				# gù xuống, co mình trong vỏ (đứng yên tới khi vỏ vỡ)
				var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_property(_model, "rotation:x", 0.42, 0.6)
				tw.parallel().tween_property(_model, "position", Vector3(0, -1.3, -0.9), 0.6)
		State.SHIELD:
			_shield_update(delta)
		State.WALL:
			_wall_update(delta)
		State.FINISH:
			# Foxy bất tử suốt cảnh kết liễu (kể cả lúc chờ người chơi bấm)
			var hh := _player_health()
			if hh and hh.has_method("grant_quiet_immunity"):
				hh.call("grant_quiet_immunity", 0.5)
			_finish_sway(delta)
		State.STUN:
			if _stun_roar and _t >= _clip_len("Spawn_Intro"):
				# gầm xong → quỵ xuống choáng
				_stun_roar = false
				_play("Hit")
				var tws := create_tween()
				tws.tween_property(_model, "rotation:x", 0.12, 0.4).set_trans(Tween.TRANS_BACK)
				tws.parallel().tween_property(_model, "position", Vector3(0, -1.0, -0.8), 0.4)
			if _t >= _stun_len:
				_model.rotation = Vector3.ZERO
				_model.position = Vector3.ZERO
				_rig.scale = Vector3.ONE
				shield_index = -1
				_far_t = 0.0
				_leap_cd = 2.0
				_atk_cd = 0.6
				_set_state(State.CHASE)
	_update_wind(delta)
	_flowers_tick(delta)
	_zoom_tick(delta)
	var airborne := (state == State.LEAP and _t >= leap_windup / sp) or (state == State.ROAR and _hop and _t < HOP_TIME) \
			or state == State.TRANSITION
	if not airborne:
		move_and_slide()


## Rework 2 pha: bỏ nổi điên
func _enraged() -> bool:
	return false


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
	# Dậm Rễ: Foxy núp sau lưng quá lâu (từ sau vỏ 70%)
	_stomp_cd -= delta
	if _next_th >= 1 and d < stomp_range and d > 0.1:
		var off := rad_to_deg(global_basis.z.angle_to(to.normalized()))
		_back_t = _back_t + delta if off > stomp_back_angle else maxf(_back_t - delta, 0.0)
		if _stomp_cd <= 0.0 and (_back_t >= stomp_back_time or _recent_hits() >= stomp_hits):
			_start_stomp()
			return
	else:
		_back_t = maxf(_back_t - delta, 0.0)
	if _atk_cd > 0.0:
		return
	var facing := rad_to_deg(global_basis.z.angle_to(to.normalized())) if d > 0.1 else 0.0
	# Gọi Hoa Hạt ưu tiên khi đã hồi (là chiêu đứng tại chỗ – Foxy đứng gần cũng gọi)
	if _summon_ready():
		_start_summon()
	elif d < claw_range + claw_lunge - 0.4 and facing < 45.0:
		_start_claw()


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
		_play("Attack_Claw", sp * 0.85)
		if _anim:
			_anim.seek(claw_windup * (1.0 - combo_windup_scale), true)
	else:
		_play("Attack_Claw", sp * claw_tell_slow)
	_claw_glow(0.0)
	# lấy đà: co người lại, ngả ra sau giơ vuốt, rồi bung ra đúng lúc vung
	var wt := claw_windup * _windup_mult / (sp * _claw_tell())
	var tb := create_tween()
	tb.tween_property(_model, "rotation:x", -0.16, wt * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tb.tween_property(_model, "rotation:x", 0.12, wt * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tb.tween_property(_model, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(1.07, 0.92, 1.07), wt * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rig, "scale", Vector3(0.95, 1.07, 0.95), wt * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_rig, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Rework 12/2026: không vẽ hình quạt đỏ – báo bằng điệu bộ (co người lấy đà, giơ vuốt) của clip Attack_Claw


func _claw_update(sp: float) -> void:
	var wt := claw_windup * _windup_mult / (sp * _claw_tell())
	if not _hit_done:
		_claw_glow(clampf(_t / wt, 0.0, 1.0))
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
			_claw_glow(-1.0)
			if _anim:
				_anim.speed_scale = sp
			if _cone:
				_cone.queue_free()
				_cone = null
			# chạm: đứng hình ngắn, rung, sóng bụi chỗ tay đập
			_want_combo = not _combo and _rng.randf() < combo_chance[1 if _enraged() else 0]
			_hitstop(0.07)
			_shake(0.18)
			var hand := global_position + global_basis.z * (claw_range * 0.8)
			Sfx.play_3d(&"hammer_swing", hand, 3.5, 0.06, 0.78)
			_dust_ring(hand, 3.2, 0.35)
			_dust_puff(hand, 14)
			if _player:
				var to := _player.global_position - global_position
				if absf(to.y) < 2.2:
					to.y = 0.0
					if to.length() <= claw_range and rad_to_deg(global_basis.z.angle_to(to.normalized())) <= claw_half_angle:
						_hurt_player(claw_damage)
						_claw_miss = 0
					else:
						_claw_miss += 1
				else:
					_claw_miss += 1
	elif _want_combo and _t >= wt + 0.5 and _player \
			and _player.global_position.distance_to(global_position) < claw_range + claw_lunge + 1.5:
		_start_claw(true)
	elif _t >= (_clip_len("Attack_Claw") - (claw_windup * (1.0 - _windup_mult))) / sp + 0.1:
		_atk_cd = attack_gap
		_claw_miss = 0
		_set_state(State.CHASE)


# ---- Nhảy đập (áp sát khi Foxy đứng xa)

func _start_leap() -> void:
	_set_state(State.LEAP)
	_hit_done = false
	_far_t = 0.0
	_leap_cd = leap_cooldown * (0.85 if _enraged() else 1.0)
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
	# báo bằng BÓNG của boss trên chỗ rơi (lớn dần, đậm dần) – không vòng đỏ
	_leap_ring = _shadow_disc(leap_radius)
	_fx.add_child(_leap_ring)
	_leap_ring.global_position = _leap_to + Vector3.UP * 0.2
	_shadow_set(_leap_ring, 0.35, 0.35)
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
			_shadow_set(_leap_ring, 0.35 + 0.1 * (_t / wt), 0.35 + 0.15 * (_t / wt))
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
			_shadow_set(_leap_ring, lerpf(0.45, 1.0, k * k), lerpf(0.5, 0.85, k))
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
		_zoom_punch()
		Sfx.play_3d(&"hammer_knockup_slam", _leap_to, 1.0, 0.05, 0.78)
		_dust_ring(_leap_to, leap_radius + 1.5, 0.5)
		_dust_puff(_leap_to, 24)
		if _player:
			var q := _player.global_position - _leap_to
			if absf(q.y) < 2.2 and Vector2(q.x, q.z).length() <= leap_radius:
				_hurt_player(leap_damage)
			else:
				# trượt → tay cắm xuống đất, kẹt lại – cơ hội phản công
				_start_exposed(leap_stuck_time, true)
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
		var ang := 0.0 if n == 1 else deg_to_rad(-25.0 + 50.0 * float(i) / float(n - 1))
		var dir := base.rotated(Vector3.UP, ang)
		_chord_lane(global_position, dir)


## Một vệt rễ trồi từ `origin` theo `dir`, dài `length` m (`delay` s sau mới bắt đầu báo)
func _add_lane(origin: Vector3, dir: Vector3, length: float, delay := 0.0) -> void:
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
	_lanes.append({"mesh": lane, "mat": mat, "origin": origin, "dir": dir, "t": -delay, "erupted": 0.0, "hit": false, "spikes": [], "len": length})


func _root_update(sp: float) -> void:
	if _t >= maxf(root_windup / sp + 0.9, _clip_len("Skill1_RootEruption") / sp):
		_root_cd = root_cooldown * (enrage_root_cd if _enraged() else 1.0)
		_atk_cd = attack_gap
		_set_state(State.CHASE)


func _update_lanes(delta: float) -> void:
	var sp := enrage_speed if _enraged() else 1.0
	var wt := root_windup / sp
	for i in range(_lanes.size() - 1, -1, -1):
		var L: Dictionary = _lanes[i]
		L["t"] = float(L["t"]) + delta
		var t: float = L["t"]
		if L.get("bulge", false):
			if _update_bulge(L):
				_lanes.remove_at(i)
			continue
		var lane: MeshInstance3D = L["mesh"]
		var dir: Vector3 = L["dir"]
		var origin: Vector3 = L["origin"]
		var rlen: float = L.get("len", root_length)
		if t < wt:
			var g := clampf(t / (wt * 0.7), 0.0, 1.0) * rlen
			lane.scale = Vector3(1, 1, maxf(g, 0.01))
			lane.global_position = origin + dir * g * 0.5 + Vector3.UP * 0.06
			(L["mat"] as StandardMaterial3D).albedo_color.a = 0.3 + 0.3 * clampf(t / wt, 0.0, 1.0)
			continue
		# rễ đâm lên lần lượt dọc vệt (~30 m/s)
		var reach := minf((t - wt) * root_speed, rlen)
		var done: float = L["erupted"]
		if done <= 0.0 and reach > 0.0:
			Sfx.play_3d(&"hammer_shockwave", origin + dir * 3.0, 3.5, 0.07, 0.82)
		while done < reach:
			var p := origin + dir * clampf(done + 0.3, 0.3, maxf(rlen - 0.3, 0.3))
			done += 1.5
			_spike(p, L)
			if not L["hit"] and _player:
				var q := _player.global_position - p
				if q.y > -0.5 and q.y < root_clear and Vector2(q.x, q.z).length() < root_width * 0.5 + 0.6:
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
			if along > -0.6 and along < minf(done, rlen) + 0.6 and side.length() < root_width * 0.5 + 0.45 and feet < root_clear:
				var push := side.normalized() if side.length() > 0.05 else dir.cross(Vector3.UP).normalized()
				_hurt_player(root_touch_damage, push)
		if t > wt + root_linger:
			for s in L["spikes"]:
				if is_instance_valid(s):
					var tw := (s as Node3D).create_tween()
					tw.tween_property(s, "position:y", (s as Node3D).position.y - 1.6, 0.18)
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
	# đỉnh mesh rễ (theo AABB) → đặt sao cho đỉnh rễ cao đúng `root_peak` rồi lún xuống còn `root_rest`
	var top := _root_mesh.get_aabb().end.y * mi.scale.y
	s.global_position.y = p.y - top - 0.3
	var tw := s.create_tween()
	tw.tween_property(s, "global_position:y", p.y + root_peak - top, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "global_position:y", p.y + root_rest - top, 0.3).set_delay(0.3).set_trans(Tween.TRANS_SINE)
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
	_exposed_clear()
	shield_index = idx
	_clear_lanes()
	_clear_seeds()   # mưa hạt (đòn thường) đang rơi thì tắt – lúc khoác vỏ không có đòn nào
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
	_roared = false
	if idx >= 1:
		_spawn_flowers(idx)
	# mốc 2/3: nhảy về `wall_point` dựng tường gai; mốc 1 máu: nhảy về chỗ đứng ban đầu (giữa sàn) rồi khoác vỏ
	var target := wall_point if idx == 0 else _home
	var to_home := target - global_position
	to_home.y = 0.0
	_hop = to_home.length() > 1.0
	if _hop:
		_leap_from = global_position
		_leap_to = Vector3(target.x, global_position.y, target.z)
		_play("Idle", 0.4)
		var tw := _rig.create_tween()
		tw.tween_property(_rig, "scale", Vector3(0.92, 1.1, 0.92), 0.12)
	else:
		_roar_start()
	shield_started.emit(idx)
	get_tree().call_group("hud", "set_boss_shield", true)
	if idx == 0:
		get_tree().call_group("hud", "flash_message", "Elderroot dựng tường gai – né rễ trồi!", 2.6)
	else:
		get_tree().call_group("hud", "flash_message", "Elderroot khoác vỏ cứng – chém đứt 3 bông hoa!", 2.6)
	if _flowers.size() > 0:
		var c := Vector3.ZERO
		for f in _flowers:
			c += f.global_position
		CameraFocus.show(self, c / _flowers.size() + Vector3.UP * 1.5, 0.9)


func _roar_start() -> void:
	_play("Skill3_EchoRoar")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 1.0, 0.04)
	_shake(0.25)
	_roared = true
	if shield_index == 0:
		_wall_on()
	else:
		_shell_on()


## Vỏ khiên là vật cản thật với Foxy: đứng trong bán kính vỏ (đang nở dần) thì bị đẩy ra mép ngoài
func _shell_push() -> void:
	var r := 0.0
	if _shell != null:
		r = shell_radius * _shell.scale.x + 0.45
	elif _wall_r > 0.0:
		r = _wall_r + 0.7
	if r <= 0.0 or _player == null or not is_instance_valid(_player):
		return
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
		f.closing = false   # 12/2026: pha hoa giống pha 1 cũ – hoa không khép nụ sau mỗi lần bắn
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
		Sfx.play_3d(&"wood_break", global_position, 1.0, 0.04)
		_break_shield()


## Pha hoa (mốc 1 máu): boss chỉ mưa hạt liên tục – hoa bắn hạt, cứ `seed_interval[0]` s một đợt (như pha 1 cũ)
func _shield_update(delta: float) -> void:
	_update_shell(delta)
	_seed_t -= delta
	if _seed_t <= 0.0:
		_seed_t = seed_interval[0]
		_volley(true)


func _bloom_flowers() -> void:
	for f in _flowers:
		if is_instance_valid(f) and not bool(f.get("dead")) and bool(f.get("sealed")):
			f.call("bloom")


## MƯA HẠT (đòn thường): boss gầm phun hạt lên trời, hạt rơi xuống các vòng báo trước
func _start_volley() -> void:
	_set_state(State.VOLLEY)
	_play("Skill2_ThornBarrage", enrage_speed if _enraged() else 1.0)
	_volley()


func _volley_update(sp: float) -> void:
	if _t >= maxf(1.0, _clip_len("Skill2_ThornBarrage")) / sp:
		_volley_cd = volley_cooldown * (0.75 if _enraged() else 1.0)
		_atk_cd = attack_gap
		_set_state(State.CHASE)


## `from_flowers`: pha hoa – hoa bắn hạt lên trời (không còn hoa thì thôi); không thì hạt vọt lên từ ngực boss
func _volley(from_flowers := false) -> void:
	var idx := 0
	var n := final_seed_count if from_flowers else seed_count[idx]
	var aimed := seed_targeted[mini(idx, seed_targeted.size() - 1)]
	var warn := seed_warn[mini(idx, seed_warn.size() - 1)]
	if from_flowers:
		var alive := 0
		for f in _flowers:
			if is_instance_valid(f) and not bool(f.get("dead")):
				alive += 1
				f.call("shoot", false)
		if alive == 0:
			return
		_play("Skill2_ThornBarrage")
	var from := _core_pos()
	for i in (0 if from_flowers else 4):
		var sd := SeedFlowerModel.seed_node(1.0)
		sd.rotation.x = PI
		_fx.add_child(sd)
		sd.global_position = from
		var t2 := sd.create_tween()
		t2.tween_interval(0.08 * i)
		t2.tween_property(sd, "global_position", from + Vector3(_rng.randf_range(-2, 2), 16.0, _rng.randf_range(-2, 2)), 0.55).set_ease(Tween.EASE_IN)
		t2.tween_callback(sd.queue_free)
	if not from_flowers:
		Sfx.play_3d(&"enemy_spit", from, 0.0, 0.08, 0.8)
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
		s.damage = seed_damage[mini(idx, seed_damage.size() - 1)]
		s.sprout = false   # 12/2026: bỏ mầm gai làm chậm ở mốc 30%
		s.seeds = seeds_per_zone[mini(idx, seeds_per_zone.size() - 1)]
		s.boss = self
		_fx.add_child(s)
		s.global_position = p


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
	# theo cả tư thế model (chúi / gù người thì lõi cũng đi theo)
	var local := Vector3(0, 3.6, 0.6)
	if _model:
		local = _model.position + Basis.from_euler(_model.rotation) * local
	return global_transform * local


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
	if idx >= 1:
		shield_broken.emit(idx)
		get_tree().call_group("hud", "set_boss_shield", false)
		_start_finisher()
		return
	_set_state(State.STUN)
	# 12/2026: gầm lên (clip lúc boss hiện ra) rồi choáng `final_stun` s
	_stun_roar = true
	_stun_len = _clip_len("Spawn_Intro") + final_stun
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_play("Spawn_Intro")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 1.0, 0.04)
	_drop_heal_orb()
	_spark(Color(0.5, 1.0, 0.9), 24)
	_shake(0.3)
	shield_broken.emit(idx)
	get_tree().call_group("hud", "set_boss_shield", false)
	get_tree().call_group("hud", "flash_message", "Vỏ vỡ – Elderroot gầm lên rồi choáng! Kết liễu nó!", 2.2)


func _die() -> void:
	_set_state(State.DEAD)
	_corruption_off()
	_flowers_wither()
	_claw_glow(-1.0)
	_stomp_tips_off()
	_wall_clear()
	_finish_cleanup(false)
	_exposed_clear()
	_drain_cleanup()
	_wind_off(true)
	_shell_clear()
	_clear_fx()
	_clear_flowers()
	remove_from_group("enemy")
	_set_tint_shield(false)
	_play("Death")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 1.0, 0.04, 0.78)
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
	m.material = _chip_mat()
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
	m.material = _dust_mat()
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


# ---- Sơ hở: nhảy đập trượt (tay kẹt đất) / cào trượt liền (loạng choạng) → lõi lộ, nhận ×`exposed_mult`

func _start_exposed(time: float, stuck: bool) -> void:
	_set_state(State.EXPOSED)
	_exposed_len = time
	_hit_times.clear()
	if is_instance_valid(_leap_ring):
		_leap_ring.queue_free()
	_leap_ring = null
	if _anim:
		_anim.speed_scale = 1.0
	var tw := create_tween()
	if _resting:
		# pha 2: kiệt sức sau loạt rễ trồi – gục đầu, rũ người về trước, thở dốc
		_resting = false
		_play("Hit", 0.5)
		tw.tween_property(_model, "rotation:x", 0.38, 0.4).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_model, "position", Vector3(0, -1.0, 0.4), 0.4)
		tw.tween_callback(func() -> void:
			if state == State.EXPOSED and _anim:
				_anim.speed_scale = 0.05)
		_dust_puff(global_position, 12)
	elif stuck:
		# tay cắm xuống đất: chúi người về trước, đứng khựng (dừng clip giữa chừng)
		_play("Skill1_RootEruption", 1.0)
		tw.tween_property(_model, "rotation:x", 0.32, 0.25).set_trans(Tween.TRANS_BACK)
		tw.parallel().tween_property(_model, "position", Vector3(0, -0.7, 0.5), 0.25)
		tw.tween_callback(func() -> void:
			if state == State.EXPOSED and _anim:
				_anim.speed_scale = 0.05)
		_dust_puff(global_position + global_basis.z * 3.0, 10)
	else:
		# loạng choạng: lảo đảo sang hai bên, lùi nửa bước
		_play("Hit", 0.7)
		tw.tween_property(_model, "rotation:z", 0.16, 0.22).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_model, "rotation:z", -0.14, 0.32).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_model, "rotation:z", 0.08, 0.3).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_model, "rotation:z", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
		var back := global_position - global_basis.z * 0.8
		var off := back - arena_center
		off.y = 0.0
		if off.length() < move_radius:
			create_tween().tween_property(self, "global_position", back, 0.35).set_trans(Tween.TRANS_SINE)
	# lõi ngực nhấp nháy sáng: "đánh vào đây"
	_spark_at(_core_pos(), Color(0.85, 0.55, 1.0), 16)
	_shake(0.12)
	Sfx.play_3d(&"wood_break", _core_pos(), 1.0, 0.04, 0.8)
	var dm := get_node_or_null("/root/DialogueManager")
	if dm and exposed_line != "":
		dm.call("start", exposed_line, false)


func _exposed_update(delta: float) -> void:
	velocity = Vector3.ZERO
	if _core_mat:
		_core_mat.emission_energy_multiplier = 2.6 + 2.0 * (0.5 + 0.5 * sin(_t * 12.0))
	if _t >= _exposed_len:
		_exposed_clear()
		_hit_times.clear()
		_atk_cd = attack_gap * 0.5
		if _next_th >= 1:
			_atk_cd = erupt_gap
			_set_state(State.PLANT)
		else:
			_set_state(State.CHASE)
	elif _t >= _exposed_len - 0.35 and _model.rotation.x > 0.05:
		# rút tay lên, đứng thẳng lại
		if _anim:
			_anim.speed_scale = 1.0
		var tw := create_tween()
		tw.tween_property(_model, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_model, "position", Vector3.ZERO, 0.3)


func _exposed_clear() -> void:
	if is_instance_valid(_exposed_ring):
		_exposed_ring.queue_free()
	_exposed_ring = null
	if _core_mat:
		_core_mat.emission_energy_multiplier = 2.6
	if _anim:
		_anim.speed_scale = 1.0
	if state == State.EXPOSED:
		_model.rotation = Vector3.ZERO
		_model.position = Vector3.ZERO


# ---- Dậm Rễ (từ sau vỏ 70%): chặn kiểu núp sau lưng chém mãi

func _recent_hits() -> int:
	while not _hit_times.is_empty() and _clock - _hit_times[0] > stomp_hit_window:
		_hit_times.remove_at(0)
	return _hit_times.size()


## Sau một đòn (cào / rễ) – nếu Foxy đang ép sát chém thì dậm luôn thay vì về đuổi
func _stomp_ready() -> bool:
	if _next_th < 1 or _stomp_cd > 0.0 or _player == null:
		return false
	var q := _player.global_position - global_position
	q.y = 0.0
	return q.length() < stomp_range and (_recent_hits() >= stomp_hits or _back_t >= stomp_back_time)


func _start_stomp() -> void:
	_hit_times.clear()
	_set_state(State.STOMP)
	_hit_done = false
	_back_t = 0.0
	_stomp_cd = stomp_cooldown
	_near_t = 0.0
	_play("Idle", 0.4)
	# Báo bằng ĐIỆU BỘ (không vòng báo): nhấc một chân lên cao (nghiêng thân sang bên), thân sáng tím dần,
	# bụi gom về quanh chân
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(0.94, 1.12, 0.94), stomp_windup * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var tl := create_tween()
	tl.tween_property(_model, "rotation:z", 0.34, stomp_windup * 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tl.parallel().tween_property(_model, "position:y", 1.0, stomp_windup * 0.75).set_trans(Tween.TRANS_SINE)
	_dust_gather(global_position, 4.5, stomp_windup)
	_stomp_tips_on()
	Sfx.play_3d(&"hammer_charge_tier", global_position, 1.0, 0.03, 0.6)


func _stomp_update(sp: float) -> void:
	var wt := stomp_windup / sp
	if not _hit_done:
		var k := clampf(_t / wt, 0.0, 1.0)
		if _flash <= 0.0:
			_tint.set_shader_parameter("tint", Color(0.72, 0.28, 1.0, 0.06 + 0.28 * k + 0.06 * sin(_t * 26.0)))
		if _core_mat:
			_core_mat.emission_energy_multiplier = 2.6 + 3.0 * k
		if _t < wt:
			return
		_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.0))
		if _core_mat:
			_core_mat.emission_energy_multiplier = 2.6
		_stomp_tips_off()
		var tz := create_tween()
		tz.tween_property(_model, "rotation:z", 0.0, 0.08)
		tz.parallel().tween_property(_model, "position:y", 0.0, 0.08)
		_hit_done = true
		if is_instance_valid(_stomp_ring):
			_stomp_ring.queue_free()
		_stomp_ring = null
		_play("Skill1_RootEruption", 1.5)
		var tw := _rig.create_tween()
		tw.tween_property(_rig, "scale", Vector3(1.14, 0.84, 1.14), 0.06)
		tw.tween_property(_rig, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_hitstop(0.06)
		_shake(0.3)
		_dust_ring(global_position, stomp_radius + 1.0, 0.45)
		Sfx.play_3d(&"hammer_slam", global_position, 3.0, 0.04, 0.7)
		Sfx.play_3d(&"hammer_shockwave", global_position, 2.0, 0.05, 0.75)
		# hai vòng rễ đâm lên quanh thân rồi rút xuống
		var L := {"spikes": []}
		for ring in [[3.0, 9], [stomp_radius - 0.6, 14]]:
			var r: float = ring[0]
			var n: int = ring[1]
			for i in n:
				var a := TAU * float(i) / float(n) + _rng.randf_range(-0.1, 0.1)
				_spike(global_position + Vector3(cos(a) * r, 0, sin(a) * r), L)
		get_tree().create_timer(0.9).timeout.connect(func() -> void:
			for s in L["spikes"]:
				if is_instance_valid(s):
					var t2 := (s as Node3D).create_tween()
					t2.tween_property(s, "position:y", (s as Node3D).position.y - 2.2, 0.35)
					t2.tween_callback((s as Node3D).queue_free))
		if _player:
			var q := _player.global_position - global_position
			if absf(q.y) < 2.2 and Vector2(q.x, q.z).length() <= stomp_radius:
				q.y = 0.0
				_hurt_player(stomp_damage, q)
		return
	if _t >= wt + 0.8 / sp:
		_atk_cd = attack_gap
		if _next_th >= 1:
			_atk_cd = erupt_gap * 0.6
			_set_state(State.PLANT)
		else:
			_set_state(State.CHASE)


# ---- Bình máu khi vỏ vỡ (cả 2 mốc)

func _drop_heal_orb() -> void:
	if heal_orb_amount <= 0 or get_parent() == null:
		return
	var hpk := HealthPickup.new()
	hpk.name = "BossHealOrb"
	hpk.add_to_group(&"boss_heal_orb")
	hpk.flat_heal_amount = heal_orb_amount
	hpk.lifetime = 0.0
	# rơi trước mặt boss (ngoài thân), trong sàn đấu
	var pos := global_position + global_basis.z * 4.6
	var off := pos - arena_center
	off.y = 0.0
	if off.length() > move_radius:
		off = off.normalized() * move_radius
	pos = Vector3(arena_center.x + off.x, global_position.y + 0.2, arena_center.z + off.z)
	hpk.position = get_parent().to_local(pos) if get_parent() is Node3D else pos
	hpk.scale = Vector3.ONE * 1.8
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.5)
	light.light_energy = 1.4
	light.omni_range = 3.0
	light.position.y = 0.6
	hpk.add_child(light)
	get_parent().add_child(hpk)
	_spark(Color(1.0, 0.5, 0.55), 12)


# ---- Hút Sinh Khí (giai đoạn cuối, chiêu tất sát) + Khiên Gió của Sylph
## Dòng thời gian (giây game trong state DRAIN):
##  0.00  gầm, boss vươn người, màn tối tím, tiêu đề lớn, vòng ấn tím dưới chân Foxy
##  0.2–1.1  4 đợt rễ khổng lồ trồi lan từ boss ra khắp sàn (rễ + gai tím, cỡ / nghiêng ngẫu nhiên)
##  1.25  lồng rễ khổng lồ trồi quanh Foxy (nghiêng vào trong), dây hút nối Foxy → lõi
##  1.6 → 1.6 + drain_time (3,2)  hút `drain_pulses` nhịp mạnh dần, camera từ từ dí sát, màn tối dần,
##        hạt sinh khí đỏ bay về lõi, dây hút phình to, lõi phình sáng
##  sau đó: chậm thời gian + zoom + bong bóng Sylph → 0,5 s game sau: GIÓ BÙNG – lồng rễ vỡ văng, sóng gió
##  lan khắp sàn, rễ rút, boss bị hất lùi + quỵ, Khiên Gió bật

const DRAIN_WAVES := [[0.2, 3.6], [0.5, 6.6], [0.8, 9.6], [1.1, 12.4]]
const DRAIN_CAGE_T := 1.25
const DRAIN_HOLD := 1.6
var _zoom_before := 1.0
var _drain_spikes: Array = []
var _drain_cage: Array = []
var _drain_pulse := 0
var _drain_wave := 0
var _drain_cage_done := false
var _drain_orb_t := 0.0
var _drain_glyph: MeshInstance3D
var _vig: CanvasLayer
var _vig_rect: ColorRect


func _player_health() -> Node:
	return _player.get_node_or_null("Health") if _player else null


func _start_drain() -> void:
	_exposed_clear()
	if has_meta("drain_zoomed"):
		remove_meta("drain_zoomed")
	_drain_done = true
	_clear_fx()
	_set_state(State.DRAIN)
	_drain_burst = false
	_drain_pulse = 0
	_drain_wave = 0
	_drain_cage_done = false
	_drain_orb_t = 0.0
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_rig.scale = Vector3.ONE
	_play("Skill3_EchoRoar")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 3.0, 0.03, 0.85)
	Sfx.play_3d(ENEMY_SFX.SUPERNOVA, global_position, -3.0, 0.0, 0.8)
	_shake(0.45)
	_spark(Color(0.7, 0.3, 1.0), 40)
	get_tree().call_group("hud", "flash_message", "HÚT SINH KHÍ! Elderroot rút cạn sức sống của Foxy", 2.6)
	# boss vươn cao, lõi rực sáng
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(0.95, 1.14, 0.95), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _core_mat:
		create_tween().tween_property(_core_mat, "emission_energy_multiplier", 5.0, 1.0)
	_vignette(Color(0.35, 0.05, 0.5), 0.55, 0.5)
	var h := _player_health()
	_drain_from = int(h.get("hp")) if h else drain_to_hp
	_zoom_before = float(_player.call("get_camera_zoom")) if _player and _player.has_method("get_camera_zoom") else 1.0
	if _player:
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)
		_drain_glyph = _ring_mesh(2.4, Color(0.75, 0.2, 1.0, 0.0))
		_fx.add_child(_drain_glyph)
		_drain_glyph.global_position = _player.global_position + Vector3.UP * 0.06
		var gm := _drain_glyph.material_override as StandardMaterial3D
		gm.emission_enabled = true
		gm.emission = Color(0.7, 0.2, 1.0)
		create_tween().tween_property(gm, "albedo_color:a", 0.5, 0.5)


func _drain_update(delta: float) -> void:
	if _player:
		var to := _player.global_position - global_position
		to.y = 0.0
		_face(to, delta)
	# các đợt rễ lan khắp sàn
	while _drain_wave < DRAIN_WAVES.size() and _t >= float(DRAIN_WAVES[_drain_wave][0]):
		_root_wave(float(DRAIN_WAVES[_drain_wave][1]))
		_drain_wave += 1
	# lồng rễ quanh Foxy + dây hút
	if not _drain_cage_done and _t >= DRAIN_CAGE_T:
		_drain_cage_done = true
		_root_cage()
		_make_drain_beam()
	if is_instance_valid(_drain_glyph):
		_drain_glyph.rotation.y += delta * 2.0
		var s := 1.0 + 0.06 * sin(_t * 14.0)
		_drain_glyph.scale = Vector3(s, 1, s)
	# dây hút bám theo
	if is_instance_valid(_drain_beam) and _player:
		var a := _player.global_position + Vector3.UP * 0.9
		var core := _core_pos()
		var d := core - a
		var prog := clampf((_t - DRAIN_HOLD) / drain_time, 0.0, 1.0)
		var w := (1.0 + 1.6 * prog) * (1.0 + 0.5 * sin(_t * 30.0))
		_drain_beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(w, d.length(), w)), (a + core) * 0.5)
	var ht := _t - DRAIN_HOLD
	if ht >= 0.0 and not _drain_burst:
		# hạt sinh khí bay về lõi
		_drain_orb_t -= delta
		if _drain_orb_t <= 0.0 and _player and not _slowmo:
			_drain_orb_t = 0.06
			_essence_orb()
		# camera từ từ dí sát Foxy suốt lúc bị hút
		if _drain_pulse == 0 and _player and _player.has_method("set_camera_zoom") and not has_meta("drain_zoomed"):
			set_meta("drain_zoomed", true)
			_player.call("set_camera_zoom", 0.75, drain_time)
		# hút `drain_pulses` nhịp, nhịp sau mạnh hơn (không bao giờ hút chết)
		var h := _player_health()
		var np := maxi(drain_pulses, 1)
		var pulses := int(clampf(ht / drain_time, 0.0, 1.0) * float(np))
		while _drain_pulse < pulses:
			_drain_pulse += 1
			var pk := float(_drain_pulse) / float(np)
			if h:
				var target := mini(_drain_from, drain_to_hp)
				var nhp := int(round(lerpf(float(_drain_from), float(target), pk)))
				if nhp < int(h.get("hp")):
					h.set("hp", maxi(nhp, 1))
					h.emit_signal("changed", int(h.get("hp")), int(h.get("max_hp")))
			if _player:
				_spark_at(_player.global_position + Vector3.UP * 0.9, Color(1.0, 0.3, 0.6), 10 + int(14 * pk))
				# tiếng hút rền: mỗi nhịp một tiếng tụ năng lượng trầm, nhịp sau to + trầm hơn
				Sfx.play(&"gun_kameha_charge", -2.0 + 4.0 * pk, 0.02, 0.62 - 0.12 * pk)
				Sfx.play(&"player_hurt", -4.0, 0.05, 0.8)
			_shake(0.1 + 0.2 * pk)
			_hitstop(0.04 + 0.04 * pk)
			_vignette(Color(0.5, 0.0, 0.35), 0.7 + 0.25 * pk, 0.08)
			var base := 0.55 + 0.3 * pk
			get_tree().create_timer(0.12).timeout.connect(func() -> void: _vignette(Color(0.35, 0.05, 0.5), base, 0.25))
	# hút xong: chậm thời gian + zoom vào Foxy, Sylph lên tiếng, gió bắt đầu cuộn
	if ht >= drain_time and not _slowmo and not _drain_burst:
		_slowmo = true
		Engine.time_scale = 0.3
		if _player and _player.has_method("set_camera_zoom"):
			_player.call("set_camera_zoom", 0.5, 0.25)
		_vignette(Color(0.1, 0.45, 0.4), 0.45, 0.4)
		_sylph(drain_line)
		Sfx.play(&"fan_swing", 0.0, 0.03, 0.7)
		_wind_gather()
	if ht >= drain_time + 0.5 and not _drain_burst:
		_drain_burst = true
		_wind_burst()


## Một vòng rễ khổng lồ trồi lên ở bán kính `r` quanh boss (xen gai tím), rung + sóng bụi
func _root_wave(r: float) -> void:
	var n := int(r * 1.9)
	var c := global_position
	for i in n:
		var a := TAU * float(i) / float(n) + _rng.randf_range(-0.12, 0.12)
		var p := c + Vector3(cos(a), 0, sin(a)) * (r + _rng.randf_range(-0.7, 0.7))
		var off := p - arena_center
		off.y = 0.0
		if off.length() > arena_radius + 1.5:
			continue
		p.y = c.y
		# chừa khoảng quanh Foxy cho lồng rễ (camera zoom vào vẫn thấy Foxy)
		if _player and Vector2(p.x - _player.global_position.x, p.z - _player.global_position.z).length() < 3.2:
			continue
		if i % 3 == 2:
			_drain_spikes.append(_thorn(p, _rng.randf_range(1.8, 3.2)))
		else:
			var k := _rng.randf_range(1.2, 2.1)
			var sc := Vector3(k * _rng.randf_range(0.8, 1.1), k * _rng.randf_range(1.0, 1.5), k * _rng.randf_range(0.8, 1.1))
			var tilt := Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))
			_drain_spikes.append(_spike_ex(p, sc, tilt, 0.4))
	_dust_ring(c, r + 1.0, 0.4)
	Sfx.play(&"hammer_shockwave", 1.0, 0.05, 0.7 + 0.04 * r / 3.0)
	_shake(0.22)


## Lồng rễ quanh Foxy: 8 rễ to nghiêng vào trong
func _root_cage() -> void:
	if _player == null:
		return
	var c := _player.global_position
	for i in 8:
		var a := TAU * float(i) / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		var p := c + dir * 2.2
		var k := _rng.randf_range(1.25, 1.55)
		# nghiêng đỉnh rễ về phía Foxy
		var axis := Vector3.UP.cross(-dir).normalized()
		var s := _spike_ex(p, Vector3(k * 0.9, k * 1.3, k * 0.9), Vector3.ZERO, 0.0)
		s.basis = Basis(axis, deg_to_rad(18.0)) * s.basis
		_drain_cage.append(s)
	_dust_ring(c, 3.5, 0.35)
	Sfx.play(&"hammer_knockup_slam", 0.0, 0.04, 0.8)
	_dust_puff(c, 20)
	_shake(0.35)
	_hitstop(0.08)


func _make_drain_beam() -> void:
	_drain_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 1.0
	cm.radial_segments = 8
	_drain_beam.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.3, 0.9, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(0.85, 0.25, 0.9)
	m.emission_energy_multiplier = 2.5
	_drain_beam.material_override = m
	_drain_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(_drain_beam)


## Hạt sinh khí đỏ hồng bay theo đường cong từ Foxy về lõi boss
func _essence_orb() -> void:
	var o := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	sm.radial_segments = 6
	sm.rings = 4
	o.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.45, 0.6)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.35, 0.55)
	m.emission_energy_multiplier = 3.0
	o.material_override = m
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(o)
	var a := _player.global_position + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.4, 1.4), _rng.randf_range(-0.5, 0.5))
	var b := _core_pos()
	var mid := (a + b) * 0.5 + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(1.0, 2.5), _rng.randf_range(-2, 2))
	o.global_position = a
	var tw := o.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(o):
			o.global_position = a.lerp(mid, k).lerp(mid.lerp(b, k), k), 0.0, 1.0, 0.45)
	tw.tween_callback(o.queue_free)


## Rễ trồi có cỡ / độ nghiêng riêng (dùng cho chiêu tất sát); `settle` = lún xuống sau khi trồi
func _spike_ex(p: Vector3, sc: Vector3, tilt: Vector3, settle: float) -> Node3D:
	var s := Node3D.new()
	_fx.add_child(s)
	s.global_position = p + Vector3.DOWN * (2.4 * sc.y)
	s.rotation = Vector3(tilt.x, _rng.randf() * TAU, tilt.z)
	var mi := MeshInstance3D.new()
	mi.mesh = _root_mesh
	for k in _root_mesh.get_surface_count():
		var nm := _root_mesh.surface_get_material(k).resource_name if _root_mesh.surface_get_material(k) else ""
		if _root_mats.has(nm):
			mi.set_surface_override_material(k, _root_mats[nm])
	mi.scale = sc
	s.add_child(mi)
	var tw := s.create_tween()
	tw.tween_property(s, "global_position:y", p.y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if settle > 0.0:
		tw.tween_property(s, "global_position:y", p.y - settle, 0.3).set_delay(0.3).set_trans(Tween.TRANS_SINE)
	return s


## Gai tím nhọn (xen kẽ với rễ – chiêu tất sát nhìn dày, không lặp một mẫu)
func _thorn(p: Vector3, h: float) -> Node3D:
	var s := Node3D.new()
	_fx.add_child(s)
	s.global_position = p + Vector3.DOWN * h
	s.rotation = Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf() * TAU, _rng.randf_range(-0.35, 0.35))
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = _rng.randf_range(0.28, 0.42)
	cm.height = h
	cm.radial_segments = 5
	cm.rings = 1
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.1, 0.32)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.15, 0.9)
	m.emission_energy_multiplier = 0.9
	m.roughness = 0.6
	mi.material_override = m
	mi.position.y = h * 0.5
	s.add_child(mi)
	var tw := s.create_tween()
	tw.tween_property(s, "global_position:y", p.y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return s


## Lớp phủ màn hình (viền tối / chớp màu) cho chiêu tất sát
func _vignette(col: Color, strength: float, time: float) -> void:
	if _vig == null:
		_vig = CanvasLayer.new()
		_vig.layer = 40
		add_child(_vig)
		_vig_rect = ColorRect.new()
		_vig_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_vig_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.3, 0.0, 0.4, 1.0);
uniform float strength = 0.0;
void fragment() {
	float d = distance(UV, vec2(0.5));
	float v = smoothstep(0.25, 0.75, d);
	COLOR = vec4(tint.rgb, (v * 0.9 + 0.12) * strength);
}"""
		var mat := ShaderMaterial.new()
		mat.shader = sh
		_vig_rect.material = mat
		_vig.add_child(_vig_rect)
	var mt := _vig_rect.material as ShaderMaterial
	mt.set_shader_parameter("tint", col)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mt.set_shader_parameter("strength", v),
		float(mt.get_shader_parameter("strength") if mt.get_shader_parameter("strength") != null else 0.0), strength, time)


func _vignette_off(time: float) -> void:
	if _vig == null:
		return
	var v := _vig
	_vig = null
	var mt := _vig_rect.material as ShaderMaterial
	var tw := v.create_tween()
	tw.tween_method(func(x: float) -> void: mt.set_shader_parameter("strength", x),
		float(mt.get_shader_parameter("strength")), 0.0, time)
	tw.tween_callback(v.queue_free)


## Gió tụ lại quanh Foxy trong lúc chậm thời gian (trước khi bùng)
func _wind_gather() -> void:
	if _player == null:
		return
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7, 7)
	ring.mesh = pm
	ring.material_override = WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.95, 1.0, 0.97, 1.0), "color_edge": Color(0.5, 1.0, 0.8, 1.0),
		"alpha_strength": 0.9, "rot_speed": -5.0, "ring_radius": 0.8, "ring_width": 0.06,
		"swirl_arms": 7.0, "swirl_twist": 7.0, "inward_scroll": 3.0, "inner_mist": 0.5})
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(ring)
	ring.global_position = _player.global_position + Vector3.UP * 0.08
	ring.scale = Vector3.ONE * 1.6
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 0.5, 0.5)
	tw.tween_callback(ring.queue_free)


func _wind_burst() -> void:
	_drain_cleanup()
	if _core_mat:
		create_tween().tween_property(_core_mat, "emission_energy_multiplier", 2.6, 0.6)
	_vignette(Color(0.75, 1.0, 0.9), 0.6, 0.05)
	Sfx.play(&"fan_tornado", 3.0, 0.03, 0.9)
	Sfx.play(&"fan_wind_wave", 2.0, 0.03, 0.8)
	Sfx.play(&"wood_break", 0.0, 0.04, 0.7)
	get_tree().create_timer(0.1).timeout.connect(func() -> void: _vignette_off(0.7))
	if _player:
		_player.set("cinematic_lock", false)
		if _player.has_method("set_camera_zoom"):
			_player.call("set_camera_zoom", _zoom_before, 0.6)
		_wind_on()
		_wind_wave(_player.global_position)
		_spark_at(_player.global_position + Vector3.UP * 1.0, Color(0.6, 1.0, 0.9), 40)
		# gió hất boss lùi lại
		var away := global_position - _player.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else -global_basis.z
		var to := global_position + away * 5.0
		var off := to - arena_center
		off.y = 0.0
		if off.length() > move_radius:
			off = off.normalized() * move_radius
		to = Vector3(arena_center.x + off.x, global_position.y, arena_center.z + off.z)
		create_tween().tween_property(self, "global_position", to, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sylph(shield_line)
	_set_state(State.STUN)
	_stun_len = drain_stun
	_play("Hit")
	_rig.scale = Vector3.ONE
	var tw := create_tween()
	tw.tween_property(_model, "rotation:x", 0.12, 0.4).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(_model, "position", Vector3(0, -1.0, -0.8), 0.4)
	_hitstop(0.1)
	_shake(0.55)


## Sóng gió bùng ra từ Foxy: vòm gió nở rộng khắp sàn + vòng xoáy mặt đất
func _wind_wave(at: Vector3) -> void:
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.2
	sm.radial_segments = 28
	sm.rings = 10
	sm.is_hemisphere = true
	dome.mesh = sm
	var wm := WIND_VFX.create_wind_flow_material({
		"color_core": Color(0.97, 1.0, 1.0, 1.0), "color_edge": Color(0.55, 1.0, 0.85, 1.0),
		"alpha_strength": 1.1, "emission_boost": 1.6, "scroll_speed": Vector2(3.0, 1.2),
		"noise_scale": Vector2(4.0, 3.0), "threshold": 0.3, "feather": 0.45,
		"edge_fade_u": Vector2(0.0, 0.0), "edge_fade_v": Vector2(0.05, 0.35)})
	dome.material_override = wm
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(dome)
	dome.global_position = at
	dome.scale = Vector3.ONE * 1.5
	var tw := dome.create_tween()
	tw.tween_property(dome, "scale", Vector3(16, 5, 16), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: wm.set_shader_parameter("alpha_strength", v), 1.1, 0.0, 0.7)
	tw.tween_callback(dome.queue_free)
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	ring.mesh = pm
	var rm := WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.95, 1.0, 0.97, 1.0), "color_edge": Color(0.5, 1.0, 0.8, 1.0),
		"alpha_strength": 1.0, "rot_speed": 4.0, "ring_radius": 0.9, "ring_width": 0.05,
		"swirl_arms": 8.0, "swirl_twist": 5.0, "inward_scroll": -2.0, "inner_mist": 0.2})
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.add_child(ring)
	ring.global_position = at + Vector3.UP * 0.1
	var t2 := ring.create_tween()
	t2.tween_property(ring, "scale", Vector3.ONE * 15.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t2.parallel().tween_method(func(v: float) -> void: rm.set_shader_parameter("alpha_strength", v), 1.0, 0.0, 0.6)
	t2.tween_callback(ring.queue_free)


func _sylph(id: String) -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	if dm and id != "":
		dm.call("start", id, true)


## Dọn hiệu ứng hút (dây, lồng rễ văng ra, rễ khắp sàn rút xuống, chậm thời gian, khóa điều khiển)
func _drain_cleanup() -> void:
	_vignette_off(0.3)
	if _core_mat and state == State.DRAIN:
		_core_mat.emission_energy_multiplier = 2.6
	if _slowmo:
		_slowmo = false
		Engine.time_scale = 1.0
	if is_instance_valid(_drain_beam):
		_drain_beam.queue_free()
	_drain_beam = null
	if is_instance_valid(_drain_glyph):
		_drain_glyph.queue_free()
	_drain_glyph = null
	var c := _player.global_position if _player else global_position
	for s in _drain_cage:
		if is_instance_valid(s):
			var n := s as Node3D
			var out := n.global_position - c
			out.y = 0.0
			out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT
			var t2 := n.create_tween()
			t2.tween_property(n, "global_position", n.global_position + out * 3.5 + Vector3.UP * 1.5, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t2.parallel().tween_property(n, "rotation", n.rotation + Vector3(out.z * 1.4, 0, -out.x * 1.4), 0.3)
			t2.tween_property(n, "global_position:y", n.global_position.y - 4.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t2.tween_callback(n.queue_free)
	_drain_cage.clear()
	var i := 0
	for s in _drain_spikes:
		if is_instance_valid(s):
			var n := s as Node3D
			var t2 := n.create_tween()
			t2.tween_interval(0.1 + 0.006 * i)
			t2.tween_property(n, "global_position:y", n.global_position.y - 5.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			t2.tween_callback(n.queue_free)
		i += 1
	_drain_spikes.clear()
	if state == State.DRAIN and _player:
		_player.set("cinematic_lock", false)
	if is_instance_valid(_stomp_ring):
		_stomp_ring.queue_free()
	_stomp_ring = null


# ---- Khiên Gió (dùng shader gió của Quạt – `wind_flow` / `wind_ground_ring`)

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
var _wind_dome_mat: ShaderMaterial
var _wind_mats: Array[ShaderMaterial] = []
var _wind_spin: Node3D
var _wind_dome: MeshInstance3D
var _wind_flash := 0.0
var _ripple_cd := 0.0


func has_wind_shield() -> bool:
	return _wind != null


func _wind_on() -> void:
	if _wind != null or _player == null:
		return
	var h := _player_health()
	if h:
		h.set("immune", true)
	_wind = Node3D.new()
	_wind.name = "SylphWindShield"
	_wind.add_to_group(&"xray_ignore")
	_player.add_child(_wind)
	_wind_mats.clear()
	# vòm gió: vệt gió cuộn chạy quanh (shader gió của Quạt)
	_wind_dome = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.6
	sm.height = 3.0
	sm.radial_segments = 28
	sm.rings = 14
	_wind_dome.mesh = sm
	_wind_dome_mat = WIND_VFX.create_wind_flow_material({
		"color_core": Color(0.97, 1.0, 1.0, 1.0), "color_edge": Color(0.55, 0.98, 0.85, 1.0),
		"alpha_strength": 0.55, "emission_boost": 1.3, "scroll_speed": Vector2(2.2, 0.4),
		"noise_scale": Vector2(4.0, 6.0), "threshold": 0.36, "feather": 0.42,
		"edge_fade_u": Vector2(0.0, 0.0), "edge_fade_v": Vector2(0.12, 0.12), "flutter_amp": 0.05})
	_wind_dome.material_override = _wind_dome_mat
	_wind_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wind_dome.position.y = 1.0
	_wind.add_child(_wind_dome)
	# dải lụa gió xoắn quanh Foxy
	_wind_spin = Node3D.new()
	_wind.add_child(_wind_spin)
	for i in 4:
		var phase := TAU * float(i) / 4.0
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		var sides := PackedVector3Array()
		var steps := 24
		for s in steps:
			var k := float(s) / float(steps - 1)
			var ang := phase + k * TAU * 1.1
			var r := 1.55 + 0.15 * sin(k * PI)
			var radial := Vector3(cos(ang), 0, sin(ang))
			pts.append(Vector3(radial.x * r, lerpf(0.05, 2.5, k), radial.z * r))
			sides.append(Vector3.UP * 0.8 + radial * 0.5)
			widths.append(lerpf(0.08, 0.2, sin(k * PI)))
		var rm := WIND_VFX.create_wind_flow_material({
			"color_core": Color(0.98, 1.0, 1.0, 1.0),
			"color_edge": Color(0.52, 0.94, 0.98, 1.0) if i % 2 == 0 else Color(0.62, 1.0, 0.82, 1.0),
			"alpha_strength": 0.9, "emission_boost": 1.5, "scroll_speed": Vector2(-3.0, 0.2),
			"noise_scale": Vector2(2.2, 5.0), "threshold": 0.22, "feather": 0.42,
			"edge_fade_u": Vector2(0.14, 0.18), "edge_fade_v": Vector2(0.3, 0.3), "time_offset": float(i) * 0.6})
		_wind_mats.append(rm)
		var rib := MeshInstance3D.new()
		rib.mesh = WIND_VFX.build_ribbon_mesh(pts, widths, sides, true)
		rib.material_override = rm
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wind_spin.add_child(rib)
	# vòng gió xoáy dưới chân
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.2, 4.2)
	ring.mesh = pm
	var gm := WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.95, 1.0, 0.97, 1.0), "color_edge": Color(0.5, 0.98, 0.82, 1.0),
		"alpha_strength": 0.6, "rot_speed": 3.0, "ring_radius": 0.82, "ring_width": 0.05,
		"swirl_arms": 6.0, "swirl_twist": 6.0, "inward_scroll": 1.5, "inner_mist": 0.25})
	ring.material_override = gm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.06
	_wind.add_child(ring)
	# lá xoáy quanh khiên
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 1.4
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 1.55
	p.gravity = Vector3(0, 0.6, 0)
	p.orbit_velocity_min = 0.5
	p.orbit_velocity_max = 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	p.position.y = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.2, 0.12)
	qm.material = _leaf_mat()
	p.mesh = qm
	_wind.add_child(p)
	_wind.scale = Vector3.ONE * 0.2
	_wind.create_tween().tween_property(_wind, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _wind_off(fade: bool) -> void:
	var h := _player_health()
	if h:
		h.set("immune", false)
	if _wind == null:
		return
	var w := _wind
	_wind = null
	if not is_instance_valid(w):
		return
	if fade:
		var tw := w.create_tween()
		tw.tween_property(w, "scale", Vector3.ONE * 1.8, 0.6).set_trans(Tween.TRANS_SINE)
		var dm := _wind_dome_mat
		if dm:
			tw.parallel().tween_method(func(v: float) -> void: dm.set_shader_parameter("alpha_strength", v), 0.55, 0.0, 0.6)
		tw.tween_callback(w.queue_free)
	else:
		w.queue_free()


func _update_wind(delta: float) -> void:
	if _wind == null:
		return
	if not is_instance_valid(_wind):
		_wind = null
		return
	_ripple_cd -= delta
	if is_instance_valid(_wind_spin):
		_wind_spin.rotation.y += delta * 2.6
	if is_instance_valid(_wind_dome):
		_wind_dome.rotation.y -= delta * 1.2
	_wind_flash = maxf(_wind_flash - delta * 2.5, 0.0)
	if _wind_dome_mat:
		_wind_dome_mat.set_shader_parameter("alpha_strength", 0.55 + 0.1 * sin(Time.get_ticks_msec() * 0.005) + _wind_flash)


## Đòn của boss chạm khiên gió: khiên lóe sáng, không mất máu
func _wind_ripple() -> void:
	if _ripple_cd > 0.0 or _wind == null:
		return
	_ripple_cd = 0.3
	_wind_flash = 1.0
	if _player:
		_spark_at(_player.global_position + Vector3.UP * 1.0, Color(0.7, 1.0, 0.9), 10)


func _exit_tree() -> void:
	if _slowmo:
		_slowmo = false
		Engine.time_scale = 1.0
	var h := _player_health() if is_instance_valid(_player) else null
	if h:
		h.set("immune", false)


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
	if _wind != null:
		_wind_ripple()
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
	_spark_at(global_position + Vector3.UP * 4.6 + global_basis.z * 1.3, color, n)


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
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9, 0)
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.12
	m.material = _spark_mat(color)
	p.mesh = m
	_fx.add_child(p)
	p.global_position = at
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
		# Rework 12/2026: báo bằng BÓNG hạt lớn dần trên đất (không vòng cam) – hạt rơi càng gần bóng càng đậm, to
		_fill = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.02
		cm.radial_segments = 28
		_fill.mesh = cm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.05, 0.03, 0.08, 0.12)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_texture = ElderrootBoss.shadow_tex()
		sm.render_priority = 2
		_fill.material_override = sm
		_fill.position.y = 0.2
		_fill.scale = Vector3(0.3, 1, 0.3)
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

	static func _mat(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		return m

	func _process(delta: float) -> void:
		_t += delta
		var kk := clampf(_t / warn, 0.0, 1.0)
		_fill.scale = Vector3(lerpf(0.3, 1.0, kk * kk), 1.0, lerpf(0.3, 1.0, kk * kk))
		(_fill.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.2, 0.75, kk)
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
		m.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
		m.rings = 3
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


# ---- Pha tường gai (mốc 2/3): vòng gai + rễ tím quanh boss, boss gọi rễ trồi theo đợt rồi tường sụp

func _wall_on() -> void:
	_wall_clear()
	_wall_r = wall_radius
	var n := 22
	for i in n:
		var a := TAU * float(i) / float(n) + _rng.randf_range(-0.08, 0.08)
		var p := global_position + Vector3(cos(a), 0, sin(a)) * wall_radius
		p.y = global_position.y
		var s: Node3D
		if i % 2 == 0:
			var k := _rng.randf_range(1.1, 1.4)
			s = _spike_ex(p, Vector3(k, k * 1.4, k), Vector3.ZERO, 0.0)
		else:
			s = _thorn(p, _rng.randf_range(2.4, 3.4))
		_wall.append(s)
	_dust_ring(global_position, wall_radius + 1.0, 0.45)
	_dust_puff(global_position, 20)
	Sfx.play_3d(&"hammer_knockup_slam", global_position, 1.0, 0.04, 0.85)
	_shake(0.3)


func _wall_update(delta: float) -> void:
	if _player:
		var to := _player.global_position - global_position
		to.y = 0.0
		_face(to, delta)
	if _anim and not _anim.is_playing():
		_play("Idle")
	_wall_t -= delta
	if _wall_t > 0.0:
		return
	if _wall_wave < wall_waves:
		_wall_wave += 1
		_play("Skill1_RootEruption")
		_cross_roots(_rng.randi_range(wall_lanes_min, wall_lanes_max))
		_wall_t = wall_wave_gap
	elif _wall_wave == wall_waves:
		_wall_wave += 1
		_play("Skill1_RootEruption")
		_swirl_roots()
		_wall_t = swirl_step * swirl_lanes + root_windup + root_linger + 1.0
	else:
		_wall_drop()


## Pha tường gai: `n` vệt rễ chạy từ mép sân (hướng bất kỳ, không cần từ boss) cắt ngang qua chỗ Foxy, các vệt
## lệch hướng nhau → đan chéo tại Foxy
func _cross_roots(n: int) -> void:
	if _player == null:
		return
	var base := _rng.randf() * TAU
	for i in n:
		var a := base + PI * float(i) / float(n) + _rng.randf_range(-0.25, 0.25)
		var d := Vector3(sin(a), 0, -cos(a))
		var f := _player.global_position + Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0)) * (0.0 if i == 0 else 1.0)
		_chord_lane(f, d)


## Vệt rễ là dây cung của vòng sân (`arena_center`, `arena_radius`): đường thẳng qua `through` theo hướng `d`,
## xuất phát đúng trên vòng sân và đâm thẳng tới mép bên kia
func _chord_lane(through: Vector3, d: Vector3, delay := 0.0) -> void:
	var c := arena_center
	var q := through - c
	q.y = 0.0
	if q.length() > arena_radius - 0.5:
		q = q.normalized() * (arena_radius - 0.5)
	var qd := q.dot(d)
	var disc := qd * qd - q.length_squared() + arena_radius * arena_radius
	var sq := sqrt(maxf(disc, 0.0))
	var origin := c + q - d * (qd + sq)
	origin.y = global_position.y
	_add_lane(origin, d, 2.0 * sq, delay)


## Đòn cuối pha tường gai – RỄ XOÁY: các vệt rễ toả ra từ boss, lần lượt quét 1 vòng theo chiều kim đồng hồ
## (nhìn từ trên xuống, cổng ở dưới), bắt đầu từ bên phải
func _swirl_roots() -> void:
	for i in swirl_lanes:
		var a := PI * 0.5 + TAU * float(i) / float(swirl_lanes)
		var dir := Vector3(sin(a), 0, -cos(a))   # a = 0 → bắc (-Z), a tăng → theo chiều kim đồng hồ
		var o := global_position + dir * (wall_radius + 0.6)
		o.y = global_position.y
		# chạy thẳng tới mép vòng sân
		var q := o - arena_center
		q.y = 0.0
		var qd := q.dot(dir)
		var disc := qd * qd - q.length_squared() + arena_radius * arena_radius
		var length := -qd + sqrt(maxf(disc, 0.0))
		if length > 1.0:
			_add_lane(o, dir, length, swirl_step * i)


func _wall_drop() -> void:
	for s in _wall:
		if is_instance_valid(s):
			var tw := s.create_tween()
			tw.tween_interval(_rng.randf_range(0.0, 0.25))
			tw.tween_property(s, "position:y", s.position.y - 3.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(s.queue_free)
	_wall.clear()
	_wall_r = 0.0
	_dust_ring(global_position, wall_radius + 1.0, 0.45)
	Sfx.play_3d(&"wood_break", global_position, 1.0, 0.04)
	shield_index = -1
	_set_tint_shield(false)
	get_tree().call_group("hud", "set_boss_shield", false)
	get_tree().call_group("hud", "flash_message", "Tường gai sụp – Elderroot xuống sân!", 2.2)
	_far_t = 0.0
	_leap_cd = 1.0
	_atk_cd = 0.8
	_root_cd = 3.0
	_set_state(State.CHASE)


func _wall_clear() -> void:
	for s in _wall:
		if is_instance_valid(s):
			s.queue_free()
	_wall.clear()
	_wall_r = 0.0


# ---- Cảnh kết liễu (pha hoa, hạ xong 3 hoa) ----------------------------------------------------------------------

## camera riêng của cảnh kết liễu (camera Foxy trả lại khi xong)
var _cine_cam: Camera3D
var _prev_cam: Camera3D
var _cine_look := Vector3.ZERO
var _qte_layer: CanvasLayer
var _qte: QtePrompt
var _qte_wait := false
var _finish_id := 0
var _sway_on := false
var _qte_fp := Vector3.ZERO
var _qte_fd := Vector3.FORWARD
## Góc camera lúc Foxy chuẩn bị ra đòn lấy từ scene này nếu có: mở trong Godot, kéo / xoay node Camera (bật Preview
## để xem), có thể dời Foxy xa / gần boss – trong game Foxy được đặt đúng khoảng cách đó, camera đặt đúng như vậy
## so với Foxy. Không có file thì dùng các số finish_cam_* trong Inspector.
const FINISH_CAM_SCENE := "res://entities/bosses/Eldeross/elderroot_finisher_cam.tscn"
var _cs_ok := false
var _cs_xf := Transform3D.IDENTITY   # camera trong hệ trục Foxy (x = phải, y = lên, z = ngược hướng nhìn về boss)
var _cs_fov := 60.0
var _cs_dist := 8.0


func _load_cam_scene() -> void:
	_cs_ok = false
	if not ResourceLoader.exists(FINISH_CAM_SCENE):
		return
	var ps := load(FINISH_CAM_SCENE) as PackedScene
	var root := ps.instantiate() as Node3D if ps else null
	if root == null:
		return
	var cam := root.get_node_or_null("Camera") as Camera3D
	var fx := root.get_node_or_null("Foxy") as Node3D
	var bs := root.get_node_or_null("Boss") as Node3D
	if cam and fx and bs:
		var fd := bs.transform.origin - fx.transform.origin
		fd.y = 0.0
		_cs_dist = maxf(fd.length(), 1.0)
		var fr := _frame(fd.normalized() if fd.length() > 0.01 else Vector3.FORWARD)
		_cs_xf = Transform3D(fr.inverse() * cam.transform.basis.orthonormalized(), fr.inverse() * (cam.transform.origin - fx.transform.origin))
		_cs_fov = cam.fov
		_cs_ok = true
	root.free()


## hệ trục theo hướng Foxy → boss `fd`: x = bên phải, y = lên, z = ngược `fd`
func _frame(fd: Vector3) -> Basis:
	return Basis(fd.cross(Vector3.UP).normalized(), Vector3.UP, -fd)
var _slow_claw := false
var _sway_t := 0.0
var _cam_anchor := Vector3.ZERO
var _foxy_vis_y := 0.0

## lớp phủ cảnh chờ bấm: viền vàng nhấp nháy + vệt tốc độ trắng kiểu anime toả từ tâm ra mép (đổi mẫu ~14 lần/s)
const EDGE_FLASH_SHADER := """
shader_type canvas_item;
float hash(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0) * 2.0;
	float r = length(p);
	float u = atan(p.y, p.x) / 6.2831853 * 150.0;
	float seg = floor(u);
	float t = floor(TIME * 14.0);
	float h = hash(seg * 1.7 + t * 3.1);
	float f = fract(u);
	float line = step(0.6, h) * smoothstep(0.5 + h * 0.4, 1.3, r) * smoothstep(0.0, 0.3, f) * smoothstep(1.0, 0.55, f);
	vec2 d = abs(UV - 0.5) * 2.0;
	float pulse = 0.5 + 0.5 * sin(TIME * 7.0);
	float edge = smoothstep(0.85, 1.45, length(d)) * (0.25 + 0.45 * pulse);
	vec3 col = mix(vec3(1.0, 0.82, 0.35), vec3(1.0), clamp(line * 1.5, 0.0, 1.0));
	COLOR = vec4(col, max(edge, line * 0.85));
}
"""


## Cảnh chờ bấm: camera trôi nhẹ, boss thở phập phồng / lắc nhẹ, Foxy nhún nhẹ – cảnh không đứng im
func _finish_sway(delta: float) -> void:
	if _slow_claw and _anim and _anim.current_animation == "Attack_Claw" and _anim.current_animation_position >= claw_windup * 0.9:
		_anim.speed_scale = 0.0
	if not _sway_on:
		return
	_sway_t += delta
	var t := _sway_t
	if is_instance_valid(_cine_cam):
		# đọc lại số trong Inspector mỗi khung → chỉnh lúc đang chạy thấy ngay
		_cam_anchor = _finish_cam_pos()
		_cine_look = _finish_cam_look()
		_cine_cam.fov = _finish_fov()
		_cine_cam.global_position = _cam_anchor + Vector3(sin(t * 0.9) * 0.07, sin(t * 1.3) * 0.05, cos(t * 0.7) * 0.05)
		_cine_cam.look_at(_cine_look + Vector3(sin(t * 0.6) * 0.08, 0, 0), Vector3.UP)
	_rig.scale = Vector3(1.0 + 0.015 * sin(t * 2.4), 1.0 + 0.03 * sin(t * 2.4 + 0.6), 1.0 + 0.015 * sin(t * 2.4))
	_rig.rotation.z = sin(t * 1.1) * 0.025
	var vr: Variant = _player.get("visual_root") if _player and is_instance_valid(_player) else null
	if vr is Node3D:
		(vr as Node3D).position.y = _foxy_vis_y + absf(sin(t * 3.0)) * 0.04


func _finish_cam_pos() -> Vector3:
	if _cs_ok:
		return _qte_fp + _frame(_qte_fd) * _cs_xf.origin
	var fside := _qte_fd.cross(Vector3.UP).normalized()   # bên phải camera
	return _qte_fp - _qte_fd * finish_cam_back + fside * finish_cam_side + Vector3.UP * finish_cam_height


func _finish_cam_look() -> Vector3:
	if _cs_ok:
		return _finish_cam_pos() - (_frame(_qte_fd) * _cs_xf.basis).z * 10.0
	return global_position + Vector3.UP * finish_cam_look_height


func _finish_fov() -> float:
	return _cs_fov if _cs_ok else finish_cam_fov


func _sway_stop() -> void:
	if not _sway_on:
		return
	_sway_on = false
	_rig.scale = Vector3.ONE
	_rig.rotation.z = 0.0
	var vr: Variant = _player.get("visual_root") if _player and is_instance_valid(_player) else null
	if vr is Node3D:
		(vr as Node3D).position.y = _foxy_vis_y


func _start_finisher() -> void:
	_finish_id += 1
	var my := _finish_id
	_set_state(State.FINISH)
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_spark(Color(0.5, 1.0, 0.9), 24)
	_shake(0.3)
	if _player:
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)
	var vp := get_viewport()
	_prev_cam = vp.get_camera_3d() if vp else null
	_cine_cam = Camera3D.new()
	_cine_cam.name = "FinisherCamera"
	_cine_cam.fov = _prev_cam.fov if _prev_cam else 60.0
	get_tree().current_scene.add_child(_cine_cam)
	if _prev_cam:
		_cine_cam.global_transform = _prev_cam.global_transform
	else:
		_cine_cam.global_position = global_position + Vector3(0, 8, 12)
	_cine_look = _core_pos()
	_cine_cam.make_current()
	if _player == null or not is_instance_valid(_player):
		_finish_kill()
		return
	# 1) hoa vừa bị phá: boss quay mặt về Foxy ngay, camera lại gần boss.
	#    Dù Foxy đang đứng đâu: đặt lại Foxy đúng khoảng cách + hướng tới boss như scene camera (chọn hướng gần
	#    chỗ Foxy đang đứng mà Foxy + camera vẫn nằm trong sàn) – đổi chỗ dưới chớp sáng lúc hoa vỡ
	_load_cam_scene()
	var fd := _finish_pick_dir()   # Foxy → boss
	var fp := global_position - fd * _cs_dist
	fp.y = global_position.y
	_screen_flash(Color(0.85, 1.0, 0.9), 0.85, 0.4)
	_player.global_position = fp
	if _player.has_method("face_direction"):
		_player.call("face_direction", fd, true)
	var want := atan2(-fd.x, -fd.z)
	create_tween().tween_property(self, "rotation:y", rotation.y + wrapf(want - rotation.y, -PI, PI), 0.35).set_trans(Tween.TRANS_SINE)
	_play("Idle")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 0.5, 0.04, 1.05)
	var side := (-fd).cross(Vector3.UP).normalized()
	_cam_to(global_position - fd * 8.5 + side * 2.0 + Vector3.UP * 3.0, _core_pos() + Vector3.UP * 0.5, 0.9)
	await get_tree().create_timer(0.5).timeout
	if _finish_id != my or state != State.FINISH:
		return
	# 2) boss vặn vai phải ra sau, tay phải giơ cao quá đầu chuẩn bị đập Foxy – giơ CHẬM kiểu slow motion,
	#    camera nhích dần vào boss trong lúc giơ
	_raise_arm_pose()
	_cam_to(global_position - fd * 7.0 + side * 1.6 + Vector3.UP * 2.6, _core_pos() + Vector3.UP * 0.9, finish_raise_shot)
	await get_tree().create_timer(finish_raise_shot).timeout
	if _finish_id != my or state != State.FINISH:
		return
	_sylph("forest.boss_finish")
	# 3) camera ra sau lưng Foxy (thấp, ngửa lên); Foxy ở tư thế cuối của Dash, quay mặt về boss
	if _player.has_method("switch_weapon"):
		_player.call("switch_weapon", &"Sword")
	if _player.has_method("face_direction"):
		_player.call("face_direction", fd, true)
	var an: Variant = _player.get("animator")
	if an is Object and (an as Object).has_method("play_quick_hold"):
		(an as Object).call("play_quick_hold", &"dash", 0.05)
	_sylph_aside(fp, fd)
	_qte_fp = fp
	_qte_fd = fd
	if _cine_cam:
		create_tween().tween_property(_cine_cam, "fov", _finish_fov(), 0.8)
	_cam_to(_finish_cam_pos(), _finish_cam_look(), 0.8)
	await get_tree().create_timer(0.85).timeout
	if _finish_id != my or state != State.FINISH:
		return
	_cam_anchor = _cine_cam.global_position if _cine_cam else Vector3.ZERO
	_sway_t = 0.0
	var vr0: Variant = _player.get("visual_root") if _player and is_instance_valid(_player) else null
	_foxy_vis_y = (vr0 as Node3D).position.y if vr0 is Node3D else 0.0
	_sway_on = true
	# 4) biểu tượng chuột trái nhấp nháy + viền màn hình nhấp nháy – chờ người chơi bấm
	_qte_layer = CanvasLayer.new()
	_qte_layer.layer = 60
	get_tree().current_scene.add_child(_qte_layer)
	var edge := ColorRect.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = EDGE_FLASH_SHADER
	var em := ShaderMaterial.new()
	em.shader = sh
	edge.material = em
	_qte_layer.add_child(edge)
	_qte = QtePrompt.new()
	_qte_layer.add_child(_qte)
	if _cine_cam:
		_qte.position = _cine_cam.unproject_position(_core_pos()) + Vector2(90, 10)
	_qte_wait = true


func _input(event: InputEvent) -> void:
	if _intro_skippable and _is_skip_input(event):
		get_viewport().set_input_as_handled()
		_intro_skip()
		return
	# F5 (chỉ bản debug): vào thẳng cảnh kết liễu – Foxy đặt sẵn gần boss
	if OS.is_debug_build() and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).keycode == KEY_F5:
		get_viewport().set_input_as_handled()
		_debug_finisher()
		return
	if not _qte_wait:
		return
	var ok := false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		ok = true
	elif event.is_action_pressed("attack"):
		ok = true
	if not ok:
		return
	get_viewport().set_input_as_handled()
	_qte_wait = false
	_finish_strike()


func _debug_finisher() -> void:
	if state in [State.DEAD, State.FINISH]:
		return
	if state == State.DORMANT:
		start_fight()
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	_exposed_clear()
	_drain_cleanup()
	_wind_off(false)
	_clear_fx()
	_clear_lanes()
	_wall_clear()
	_shell_clear()
	_clear_flowers()
	_next_th = thresholds.size()
	shield_index = 1
	hp = 1.0
	boss_health_changed.emit(hp, max_hp)
	_set_tint_shield(false)
	get_tree().call_group("hud", "set_boss_shield", false)
	_rig.scale = Vector3.ONE
	_rig.rotation = Vector3.ZERO
	global_position = Vector3(_home.x, global_position.y, _home.z)
	var to := arena_center - _home
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.5 else Vector3.BACK
	_player.global_position = Vector3(_home.x, _player.global_position.y, _home.z) + dir * 8.0
	_player.set("velocity", Vector3.ZERO)
	_start_finisher()


## Người chơi bấm: Foxy chém lướt phản đòn, vệt chém bay trúng boss
func _finish_strike() -> void:
	var my := _finish_id
	_sway_stop()
	if is_instance_valid(_qte):
		_qte.pop()
	if _player == null or not is_instance_valid(_player):
		_finish_kill()
		return
	var fp := _player.global_position
	var fd := global_position - fp
	fd.y = 0.0
	var dist := fd.length()
	fd = fd.normalized() if dist > 0.1 else Vector3.FORWARD
	var an: Variant = _player.get("animator")
	if an is Object and (an as Object).has_method("play"):
		(an as Object).call("play", &"attack_dash", 0.05, 1.8, true)
	var lunge := minf(2.5, maxf(dist - 4.0, 0.0))
	var tl := _player.create_tween()
	tl.tween_property(_player, "global_position", fp + fd * lunge, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var travel := maxf(dist - lunge - 3.0, 1.0)
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if _finish_id == my and _player and is_instance_valid(_player) and _player.has_method("spawn_sword_getsuga_wave"):
			_player.call("spawn_sword_getsuga_wave", fd, 1.0, travel + 2.0, true))
	_cam_to(fp + fd * (lunge + 1.0) - fd * 3.0 + Vector3.UP * 2.0, _core_pos(), 0.35)
	await get_tree().create_timer(0.1 + travel / 16.5).timeout
	if _finish_id != my:
		return
	_finish_kill()


## Trúng đòn: boss bật lùi ra sau rồi ngã ngửa gục ngay – camera tập trung vào boss, xong trả camera cho Foxy
func _finish_kill() -> void:
	var my := _finish_id
	_slow_claw = false
	if _anim:
		_anim.speed_scale = 1.0
	var away := global_basis.z * -1.0
	if _player and is_instance_valid(_player):
		away = global_position - _player.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else -global_basis.z
	var side := away.cross(Vector3.UP).normalized()
	# ĐÒN CUỐI: chớp trắng cả màn hình + khựng hình (gần như dừng thời gian) + rung mạnh rồi rung liên tục tới hết cảnh
	_spark_at(_core_pos(), Color(0.9, 0.95, 1.0), 40)
	_wood_chips(away, 24)
	_screen_flash(Color(1, 1, 1), 1.0, 0.45)
	_cine_shake_start(0.55, 0.07)
	_shake(0.6)
	Engine.time_scale = 0.03
	await get_tree().create_timer(0.22, true, false, true).timeout
	Engine.time_scale = 1.0
	if _finish_id != my:
		return
	_screen_flash(Color(1.0, 0.9, 0.6), 0.55, 0.3)
	_cine_shake_start(0.4)
	_hit_pulses(my, finish_hit_pulses)
	if _cine_cam:
		_cam_to(global_position - away * 8.0 + side * 6.0 + Vector3.UP * 3.2, global_position + away * 1.5 + Vector3.UP * 2.4, 0.9)
	# trúng đòn: chân lập tức bước lùi (clip Walk phát ngược) + bật ra sau
	_clear_arm_pose()
	if _anim and _anim.has_animation("Walk"):
		_anim.play("Walk", 0.05, -2.2)
	var back := global_position + away * 2.2
	var off := back - arena_center
	off.y = 0.0
	if off.length() > arena_radius - 3.0:
		back = arena_center + off.normalized() * (arena_radius - 3.0) + Vector3.UP * global_position.y
	var tb := create_tween()
	tb.tween_property(self, "global_position", Vector3(back.x, global_position.y, back.z), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.45).timeout
	if _finish_id != my:
		return
	# lùi xong là gục ngay – ngã ngửa ra sau (không dùng clip Death ngã ra trước)
	hp = 0.0
	boss_health_changed.emit(hp, max_hp)
	_die()
	_finish_id = my   # _die() → _finish_cleanup(false) không huỷ cảnh này
	if _anim:
		_anim.play("Hit", 0.1)
		_anim.seek(minf(0.25, _clip_len("Hit")), true)
		_anim.pause()
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 0.0, 0.04, 0.7)
	var tf := _rig.create_tween()
	tf.tween_property(_rig, "rotation:x", -1.45, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tf.tween_callback(func() -> void:
		_shake(0.5)
		_cine_shake_start(0.6)
		_screen_flash(Color(1, 1, 1), 0.35, 0.25)
		_dust_ring(global_position + away * 3.0, 6.0, 0.6)
		_dust_puff(global_position + away * 3.0, 30)
		_hit_pulses(my, 2))
	tf.tween_property(_rig, "rotation:x", -1.32, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tf.tween_property(_rig, "rotation:x", -1.45, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(_clip_len("Death") + 1.2).timeout
	if _finish_id != my:
		return
	_finish_cleanup(true)


## Sau cú khựng chính: thêm `n` nhịp khựng nhỏ (mỗi nhịp chậm thời gian ngắn + chớp nhẹ + giật camera)
func _hit_pulses(my: int, n: int) -> void:
	for k in n:
		await get_tree().create_timer(finish_pulse_gap, true, false, true).timeout
		if _finish_id != my:
			Engine.time_scale = 1.0
			return
		_screen_flash(Color(1, 1, 1), 0.28 - 0.04 * k, 0.12)
		_cine_shake_start(0.3)
		Engine.time_scale = 0.05
		await get_tree().create_timer(finish_pulse_hold * (1.0 - 0.12 * k), true, false, true).timeout
		Engine.time_scale = 1.0
		if _finish_id != my:
			return


## Hướng Foxy → boss cho cảnh kết liễu: gần hướng Foxy đang đứng nhất mà chỗ đặt Foxy (cách boss `_cs_dist`)
## nằm trong sàn, ưu tiên cả camera cũng trong sàn
func _finish_pick_dir() -> Vector3:
	var base := global_position - (_player.global_position if _player and is_instance_valid(_player) else arena_center)
	base.y = 0.0
	if base.length() < 0.1:
		base = global_position - arena_center
		base.y = 0.0
	base = base.normalized() if base.length() > 0.1 else Vector3.FORWARD
	var fallback := Vector3.ZERO
	for k in 25:
		var ang := deg_to_rad(15.0 * ceilf(k / 2.0) * (1.0 if k % 2 == 1 else -1.0))
		var fd := base.rotated(Vector3.UP, ang)
		var fp := global_position - fd * _cs_dist
		var off := fp - arena_center
		off.y = 0.0
		if off.length() > arena_radius - 1.2:
			continue
		if fallback == Vector3.ZERO:
			fallback = fd
		_qte_fp = fp
		_qte_fd = fd
		var co := _finish_cam_pos() - arena_center
		co.y = 0.0
		if co.length() <= arena_radius + 0.5:
			return fd
	if fallback != Vector3.ZERO:
		return fallback
	var to := global_position - arena_center
	to.y = 0.0
	return to.normalized() if to.length() > 0.1 else Vector3.FORWARD


## Sylph (vừa lên tiếng) dạt sang trái Foxy, đứng xa ra – không che khung hình
func _sylph_aside(fp: Vector3, fd: Vector3) -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	var sp: Variant = dm.get("_spirit") if dm else null
	if sp == null or not is_instance_valid(sp) or not (sp is Node3D):
		return
	var s3 := sp as Node3D
	if s3.has_method("follow"):
		s3.call("follow", null)
	var left := -fd.cross(Vector3.UP).normalized()
	var to := fp + left * finish_sylph_side - fd * finish_sylph_back + Vector3.UP * 1.2
	s3.create_tween().tween_property(s3, "global_position", to, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Trả camera + điều khiển cho Foxy, dọn biểu tượng. `release` = false: giữ camera (đang chiếu cảnh boss gục)
func _finish_cleanup(release: bool) -> void:
	_clear_arm_pose()
	if release:
		_cine_shake_off()
		if is_instance_valid(_flash_layer):
			_flash_layer.queue_free()
		_flash_layer = null
		if Engine.time_scale < 0.5 and state == State.DEAD:
			Engine.time_scale = 1.0
	_qte_wait = false
	_slow_claw = false
	_sway_stop()
	if is_instance_valid(_qte_layer):
		_qte_layer.queue_free()
	_qte_layer = null
	_qte = null
	if not release:
		return
	_finish_id += 1
	if is_instance_valid(_cine_cam):
		if is_instance_valid(_prev_cam):
			_prev_cam.make_current()
		_cine_cam.queue_free()
	_cine_cam = null
	if _player and is_instance_valid(_player):
		_player.set("cinematic_lock", false)
		var an: Variant = _player.get("animator")
		if an is Object and (an as Object).has_method("play"):
			(an as Object).call("play", &"idle", 0.2, 1.0, true)


func _cam_to(pos: Vector3, look: Vector3, time: float) -> void:
	if not is_instance_valid(_cine_cam):
		return
	var from_p := _cine_base if _cine_shaking else _cine_cam.global_position
	var from_l := _cine_look
	var tw := _cine_cam.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(_cine_cam):
			return
		_cine_look = from_l.lerp(look, k)
		_cine_base = from_p.lerp(pos, k)
		if not _cine_shaking:
			_cine_cam.global_position = _cine_base
			if not _cine_cam.global_position.is_equal_approx(_cine_look):
				_cine_cam.look_at(_cine_look, Vector3.UP), 0.0, 1.0, time)


# ---- Đòn cuối: khựng hình, chớp sáng màn hình, camera rung liên tục ----
var _cine_base := Vector3.ZERO
var _cine_shake := 0.0
var _cine_shake_floor := 0.0
var _cine_shaking := false
var _flash_layer: CanvasLayer


## bật rung camera cảnh: `amt` = biên độ (m) tức thời, `floor_amt` = mức rung nền giữ mãi (rung liên tục) tới khi tắt
func _cine_shake_start(amt: float, floor_amt := -1.0) -> void:
	if not is_instance_valid(_cine_cam):
		return
	_cine_shake = maxf(_cine_shake, amt)
	if floor_amt >= 0.0:
		_cine_shake_floor = floor_amt
	if not _cine_shaking:
		_cine_shaking = true
		_cine_base = _cine_cam.global_position
		get_tree().process_frame.connect(_cine_shake_tick)


func _cine_shake_tick() -> void:
	if not is_instance_valid(_cine_cam) or not _cine_shaking:
		_cine_shake_off()
		return
	var dt := get_process_delta_time()
	_cine_shake = maxf(_cine_shake - dt * 1.2, _cine_shake_floor)
	var a := _cine_shake
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * a
	_cine_cam.global_position = _cine_base + off
	var tgt := _cine_look + off * 0.6
	if not _cine_cam.global_position.is_equal_approx(tgt):
		_cine_cam.look_at(tgt, Vector3.UP)
	_cine_cam.rotate_object_local(Vector3.BACK, randf_range(-1, 1) * a * 0.08)


func _cine_shake_off() -> void:
	if get_tree() and get_tree().process_frame.is_connected(_cine_shake_tick):
		get_tree().process_frame.disconnect(_cine_shake_tick)
	_cine_shaking = false
	_cine_shake = 0.0
	_cine_shake_floor = 0.0


## chớp sáng cả màn hình (trắng → tắt dần), chạy cả khi đang khựng hình
func _screen_flash(col: Color, peak: float, fade: float) -> void:
	if not is_instance_valid(_flash_layer):
		_flash_layer = CanvasLayer.new()
		_flash_layer.layer = 70
		get_tree().current_scene.add_child(_flash_layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color(col.r, col.g, col.b, peak)
	_flash_layer.add_child(r)
	var tw := r.create_tween().set_ignore_time_scale(true)
	tw.tween_property(r, "color:a", 0.0, fade).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(r.queue_free)


## Biểu tượng "bấm chuột trái" kiểu QTE: 3 vòng tròn lan ra + con chuột (nút trái sáng) nhấp nháy ở giữa
class QtePrompt extends Control:
	var _t := 0.0
	var _popping := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2.ZERO

	func pop() -> void:
		_popping = true
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE * 1.6, 0.15)
		tw.parallel().tween_property(self, "modulate:a", 0.0, 0.15)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var white := Color(1, 1, 1)
		# 3 vòng tròn: vòng trong cố định, 2 vòng ngoài lan ra rồi mờ dần
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 48, white, 4.0, true)
		for i in 2:
			var k := fmod(_t * 1.2 + float(i) * 0.5, 1.0)
			var c := white
			c.a = 1.0 - k
			draw_arc(Vector2.ZERO, 34.0 + 10.0 + k * 26.0, 0.0, TAU, 48, c, 4.0, true)
		# con chuột: thân bo tròn + vạch giữa + nút trái nhấp nháy
		var blink := 0.55 + 0.45 * absf(sin(_t * 6.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 1.5)
		var body := Rect2(Vector2(-11, -16), Vector2(22, 32))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.35)
		sb.border_color = white
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(11)
		draw_style_box(sb, body)
		var lb := StyleBoxFlat.new()
		lb.bg_color = Color(1.0, 0.85, 0.3, blink)
		lb.corner_radius_top_left = 9
		draw_style_box(lb, Rect2(Vector2(-8, -13), Vector2(7.5, 12)))
		draw_line(Vector2(0, -16), Vector2(0, -1), white, 2.0)
		draw_line(Vector2(-11, -1), Vector2(11, -1), white, 2.0)


# ---- Tư thế giơ tay (cảnh kết liễu, kiểu Saitama nhìn chính diện): vai phải ra sau, cánh tay giơ chéo lên cao ngang
# đầu, cẳng tay vươn ngang ra ngoài, vuốt chúc xuống ----
## hướng xương (trục Y của xương, không gian khung xương: +Z = mặt trước boss) ở tư thế đích
const ARM_POSE := {
	"Spine": Vector3(0.0, 0.97, -0.25),
	"UpperArm.R": Vector3(-0.42, 0.86, -0.3),
	"Forearm.R": Vector3(-0.9, -0.12, -0.42),
	"Hand.R": Vector3(-0.3, -0.9, -0.3),
}
const ARM_POSE_TWIST := -25.0   # xoay ngực quanh trục đứng (độ) – vai phải ra sau
## Tư thế đích lấy từ scene này nếu có (mở trong Godot, chọn Elderroot_Armature/Skeleton3D, xoay xương rồi lưu –
## code đọc góc xoay + vị trí mọi xương trong đó). Không có file thì dùng ARM_POSE ở trên.
const FINISH_POSE_SCENE := "res://entities/bosses/Eldeross/elderroot_finisher_pose.tscn"
var _pose_from_pos: Dictionary = {}
var _pose_to_pos: Dictionary = {}
var _skel: Skeleton3D
var _pose_from: Dictionary = {}
var _pose_to: Dictionary = {}
var _pose_tw: Tween


func _raise_arm_pose() -> void:
	if _skel == null:
		var sks := _model.find_children("*", "Skeleton3D", true, false)
		_skel = sks[0] as Skeleton3D if sks.size() > 0 else null
	if _skel == null:
		return
	if _anim:
		_anim.pause()
	_pose_from.clear()
	_pose_to.clear()
	_pose_from_pos.clear()
	_pose_to_pos.clear()
	if ResourceLoader.exists(FINISH_POSE_SCENE):
		var ps := load(FINISH_POSE_SCENE) as PackedScene
		var inst := ps.instantiate() if ps else null
		var fsk: Skeleton3D = null
		if inst:
			var found := inst.find_children("*", "Skeleton3D", true, false)
			fsk = found[0] as Skeleton3D if found.size() > 0 else null
		if fsk:
			for j in fsk.get_bone_count():
				var i := _skel.find_bone(fsk.get_bone_name(j))
				if i < 0:
					continue
				_pose_from[i] = _skel.get_bone_pose_rotation(i)
				_pose_to[i] = fsk.get_bone_pose_rotation(j).normalized()
				_pose_from_pos[i] = _skel.get_bone_pose_position(i)
				_pose_to_pos[i] = fsk.get_bone_pose_position(j)
		if inst:
			inst.free()
	if _pose_to.is_empty():
		_build_code_pose()
	if _pose_tw:
		_pose_tw.kill()
	_pose_tw = create_tween()
	# giơ chậm như slow motion (`finish_raise_time`) tới 90% rồi nhích rất chậm tới hết đà trong lúc chờ bấm
	_pose_tw.tween_method(_apply_arm_pose, 0.0, 0.9, finish_raise_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pose_tw.tween_method(_apply_arm_pose, 0.9, 1.0, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Dự phòng khi không có FINISH_POSE_SCENE: dựng tư thế từ ARM_POSE
func _build_code_pose() -> void:
	for b in ["Chest", "Spine", "UpperArm.R", "Forearm.R", "Hand.R"]:
		var i := _skel.find_bone(b)
		if i >= 0:
			_pose_from[i] = _skel.get_bone_pose_rotation(i)
	# tính tư thế đích (lần lượt cha → con), rồi trả về tư thế cũ để tween
	var ci := _skel.find_bone("Chest")
	if ci >= 0:
		_skel.set_bone_pose_rotation(ci, _skel.get_bone_pose_rotation(ci) * Quaternion(Vector3.UP, deg_to_rad(ARM_POSE_TWIST)))
	for b in ["Spine", "UpperArm.R", "Forearm.R", "Hand.R"]:
		_aim_bone(b, ARM_POSE[b])
	for i in _pose_from:
		_pose_to[i] = _skel.get_bone_pose_rotation(i)
		_skel.set_bone_pose_rotation(i, _pose_from[i])


func _aim_bone(bone: String, d: Vector3) -> void:
	var i := _skel.find_bone(bone)
	if i < 0:
		return
	var g := _skel.get_bone_global_pose(i)
	var ng := Basis(Quaternion(g.basis.y.normalized(), d.normalized())) * g.basis
	var p := _skel.get_bone_parent(i)
	var pg := _skel.get_bone_global_pose(p).basis if p >= 0 else Basis()
	_skel.set_bone_pose_rotation(i, (pg.inverse() * ng).get_rotation_quaternion())


func _apply_arm_pose(k: float) -> void:
	if _skel == null:
		return
	for i in _pose_from:
		_skel.set_bone_pose_rotation(i, (_pose_from[i] as Quaternion).slerp(_pose_to[i], k))
	for i in _pose_to_pos:
		_skel.set_bone_pose_position(i, (_pose_from_pos[i] as Vector3).lerp(_pose_to_pos[i], k))


func _clear_arm_pose() -> void:
	if _pose_tw:
		_pose_tw.kill()
		_pose_tw = null
	if _skel and not _pose_from.is_empty():
		_skel.reset_bone_poses()
	_pose_from.clear()
	_pose_to.clear()


# =====================================================================================================================
# REWORK 12/2026 – 2 pha + cảnh mở đầu + báo đòn bằng điệu bộ / bóng (xem đầu file)
# =====================================================================================================================

var _phase_id := 0
var _intro_id := 0
var _intro_skippable := false
var _summon_cd := 6.0
var _near_t := 0.0
var _erupt_count := 0
var _resting := false
var _corruption: MeshInstance3D
var _sun: DirectionalLight3D
var _sun_energy := -1.0
var _title_layer: CanvasLayer
var _zoom_t := 0.0
var _last_zoom := 1.35
static var _shadow_tex_cache: Texture2D


## Bóng tròn mềm (tâm đậm, mép mờ) dùng chung cho mọi báo đòn kiểu "bóng vật sắp rơi"
static func shadow_tex() -> Texture2D:
	if _shadow_tex_cache == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.6, Color(1, 1, 1, 0.85))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_shadow_tex_cache = gt
	return _shadow_tex_cache


func _shadow_disc(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2.0, r * 2.0)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.04, 0.02, 0.06, 0.15)
	m.albedo_texture = shadow_tex()
	m.render_priority = 2
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _shadow_set(mi: MeshInstance3D, sc: float, alpha: float) -> void:
	if not is_instance_valid(mi):
		return
	mi.scale = Vector3(sc, 1.0, sc)
	(mi.material_override as StandardMaterial3D).albedo_color.a = alpha


## Bụi / lá khô gom về quanh chân trong `time` s (báo Dậm Rễ – không vẽ vòng)
func _dust_gather(at: Vector3, r: float, time: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = minf(time, 0.9)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r
	p.emission_ring_inner_radius = r * 0.8
	p.emission_ring_height = 0.2
	p.radial_accel_min = -9.0
	p.radial_accel_max = -6.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.3
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.42, 0.28)
	bm.material = mat
	p.mesh = bm
	_fx.add_child(p)
	p.global_position = at + Vector3.UP * 0.15
	p.emitting = true
	get_tree().create_timer(time + 1.0).timeout.connect(p.queue_free)


## Đất văng nhẹ ở đầu gò đất (rễ trồi pha 2)
func _dirt_kick(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 7
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -12, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.13
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.27, 0.16)
	bm.material = mat
	p.mesh = bm
	_fx.add_child(p)
	p.global_position = at + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# ---- Camera trong trận: khung hình theo khoảng cách Foxy – boss, đập nhẹ khi đòn lớn

func _zoom_tick(delta: float) -> void:
	if _player == null or not _player.has_method("set_camera_zoom"):
		return
	if not (state in [State.CHASE, State.CLAW, State.LEAP, State.SUMMON, State.PLANT, State.ERUPT, State.STOMP, State.EXPOSED]):
		return
	_zoom_t -= delta
	if _zoom_t > 0.0:
		return
	_zoom_t = 0.4
	var d := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
	var z := clampf(1.2 + (d - 6.0) * 0.022, 1.2, 1.6)
	if absf(z - _last_zoom) > 0.04:
		_last_zoom = z
		_player.call("set_camera_zoom", z, 0.9)


func _zoom_punch() -> void:
	if _player == null or not _player.has_method("set_camera_zoom"):
		return
	_player.call("set_camera_zoom", _last_zoom * 0.9, 0.06)
	get_tree().create_timer(0.12).timeout.connect(func() -> void:
		if is_instance_valid(_player):
			_player.call("set_camera_zoom", _last_zoom, 0.45))


# ---- Pha 1: Gọi Hoa Hạt

func _alive_flowers() -> int:
	var n := 0
	for f in _flowers:
		if is_instance_valid(f) and not bool(f.get("dead")):
			n += 1
	return n


func _summon_ready() -> bool:
	return _next_th < 1 and _summon_cd <= 0.0 and _alive_flowers() == 0


func _start_summon() -> void:
	_set_state(State.SUMMON)
	_hit_done = false
	_play("Skill2_ThornBarrage")
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(1.08, 0.9, 1.08), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_rig, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)


func _summon_update() -> void:
	velocity = Vector3.ZERO
	if not _hit_done and _t >= 0.55:
		_hit_done = true
		_shake(0.15)
		_dust_ring(global_position, 4.0, 0.4)
		Sfx.play_3d(&"hammer_slam", global_position, 0.0, 0.05, 0.85)
		var n := mini(flower_max - _alive_flowers(), 2 if _rng.randf() < 0.6 else 1)
		_spawn_summon(n)
	if _t >= maxf(1.3, _clip_len("Skill2_ThornBarrage") * 0.85):
		_atk_cd = attack_gap
		_set_state(State.CHASE)


func _spawn_summon(n: int) -> void:
	var cands: Array[Vector3] = []
	for q in flower_points:
		cands.append(q)
	for i in 8:
		var a := TAU * float(i) / 8.0
		cands.append(arena_center + Vector3(cos(a), 0, sin(a)) * (arena_radius - 3.5))
	cands.shuffle()
	var picked: Array[Vector3] = []
	for c in cands:
		if picked.size() >= n:
			break
		var pp := Vector3(c.x, global_position.y, c.z)
		if _player and Vector2(pp.x - _player.global_position.x, pp.z - _player.global_position.z).length() < 5.0:
			continue
		if Vector2(pp.x - global_position.x, pp.z - global_position.z).length() < 4.5:
			continue
		var ok := true
		for f in _flowers:
			if is_instance_valid(f) and f.global_position.distance_to(pp) < 5.0:
				ok = false
		for q in picked:
			if q.distance_to(pp) < 5.0:
				ok = false
		if ok:
			picked.append(pp)
	for i in picked.size():
		var f := BossSeedFlower.new()
		f.hits = flower_summon_hits
		f.closing = false
		f.sealed = false
		get_parent().add_child(f)
		f.global_position = picked[i]
		f.set_meta("fire_t", 1.8 + 0.9 * i)
		f.cut.connect(_on_summon_cut)
		_flowers.append(f)
		_dust_puff(picked[i], 14)
	if picked.size() > 0:
		get_tree().call_group("hud", "flash_message", "Hoa hạt mọc lên – chém hoa để dừng mưa hạt!", 2.2)


func _on_summon_cut(_f: Node3D) -> void:
	_shake(0.08)
	if _alive_flowers() == 0:
		_summon_cd = flower_summon_cd


func _flowers_tick(delta: float) -> void:
	if _flowers.is_empty() or state in [State.DEAD, State.FINISH, State.TRANSITION, State.INTRO, State.DORMANT]:
		return
	for f in _flowers.duplicate():
		if not is_instance_valid(f) or bool(f.get("dead")):
			_flowers.erase(f)
			continue
		var ft := float(f.get_meta("fire_t", flower_fire_interval)) - delta
		if ft <= 0.0:
			ft = flower_fire_interval
			_flower_fire(f)
		f.set_meta("fire_t", ft)


func _flower_fire(f: Node3D) -> void:
	if _player == null:
		return
	f.call("shoot", false)
	var s := SeedStrike.new()
	s.warn = seed_warn[0]
	s.radius = seed_radius * 0.85
	s.damage = seed_damage[0]
	s.sprout = false
	s.seeds = 3
	s.boss = self
	_fx.add_child(s)
	s.global_position = Vector3(_player.global_position.x, arena_center.y, _player.global_position.z)


func _flowers_wither() -> void:
	for f in _flowers:
		if is_instance_valid(f) and not bool(f.get("dead")) and f.has_method("_wither"):
			f.call("_wither")
	_flowers.clear()


# ---- Chuyển pha (50%): cảnh 3–4 s, Foxy không mất máu

func _enter_phase2() -> void:
	_phase_id += 1
	var my := _phase_id
	_claw_glow(-1.0)
	_stomp_tips_off()
	_exposed_clear()
	_clear_lanes()
	_clear_seeds()
	_flowers_wither()
	if _cone:
		_cone.queue_free()
		_cone = null
	if is_instance_valid(_leap_ring):
		_leap_ring.queue_free()
	_leap_ring = null
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_rig.scale = Vector3.ONE
	if _anim:
		_anim.speed_scale = 1.0
	_set_state(State.TRANSITION)
	get_tree().call_group("hud", "set_boss_stages", 2, 2)
	var target := Vector3(wall_point.x, global_position.y, wall_point.z)
	var face := arena_center - target
	face.y = 0.0
	var fdir := face.normalized() if face.length() > 0.1 else Vector3.BACK
	var side := fdir.cross(Vector3.UP).normalized()
	if not in_arena:
		_cine_begin()
	_cam_set(target + fdir * 10.0 + side * 3.5 + Vector3.UP * 1.0, target + Vector3.UP * 4.5)
	# nhảy lùi về mép bắc
	_play("Idle", 0.4)
	var from := global_position
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var q := from.lerp(target, k)
		q.y = from.y + sin(PI * k) * 4.0
		global_position = q, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(self, "rotation:y", atan2(fdir.x, fdir.z), 0.6)
	await get_tree().create_timer(0.85).timeout
	if my != _phase_id or state != State.TRANSITION:
		return
	global_position = target
	_dust_ring(target, 5.5, 0.45)
	_dust_puff(target, 18)
	_shake(0.3)
	# gầm + ô nhiễm lan ra sân
	_play("Skill3_EchoRoar")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 1.0, 0.04)
	_corruption_on(false)
	_cam_to(target + fdir * 7.0 + side * 2.4 + Vector3.UP * 0.6, target + Vector3.UP * 5.8, 1.4)
	await get_tree().create_timer(0.9 if in_arena else roar_time).timeout
	if my != _phase_id or state != State.TRANSITION:
		return
	get_tree().call_group("hud", "flash_message", phase2_banner, 2.4)
	if is_instance_valid(_prev_cam):
		_cam_to(_prev_cam.global_position, _player.global_position if _player else arena_center, 0.6)
	await get_tree().create_timer(0.1 if in_arena else 0.65).timeout
	if my != _phase_id or state != State.TRANSITION:
		return
	_cine_end()
	_erupt_count = 0
	_near_t = 0.0
	_atk_cd = 1.0
	_play("Idle")
	_set_state(State.PLANT)


## Ô nhiễm tím phủ sân + trời tối lại (pha 2). `instant` khi vào lại sau khi chết
func _corruption_on(instant: bool) -> void:
	if not is_instance_valid(_corruption):
		_corruption = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(arena_radius * 2.3, arena_radius * 2.3)
		_corruption.mesh = pm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.1, 0.6, 0.0)
		m.albedo_texture = shadow_tex()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(0.35, 0.05, 0.5)
		_corruption.material_override = m
		_corruption.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(_corruption)
		_corruption.global_position = Vector3(arena_center.x, global_position.y + 0.035, arena_center.z)
	var mat := _corruption.material_override as StandardMaterial3D
	if _sun == null:
		_sun = get_tree().current_scene.find_child("Sun", true, false) as DirectionalLight3D
		if _sun:
			_sun_energy = _sun.light_energy
	_dark_env(true, 0.0 if instant else 2.0)
	if instant:
		_corruption.scale = Vector3.ONE
		mat.albedo_color.a = 0.32
		return
	_corruption.scale = Vector3(0.05, 1, 0.05)
	var tw := create_tween().set_parallel()
	tw.tween_property(_corruption, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.32, 1.2)


func _corruption_off() -> void:
	if is_instance_valid(_corruption):
		var c := _corruption
		_corruption = null
		var tw := c.create_tween()
		tw.tween_property(c.material_override, "albedo_color:a", 0.0, 2.0)
		tw.tween_callback(c.queue_free)
	_dark_env(false, 2.5)


# ---- Pha 2: đứng cắm rễ ở mép bắc

func _plant_update(delta: float) -> void:
	velocity = Vector3.ZERO
	if _player == null:
		return
	var to := _player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	_face(to, delta * 0.6)
	_play("Idle")
	_atk_cd -= delta
	_stomp_cd -= delta
	_near_t = _near_t + delta if d < stomp_range else maxf(_near_t - delta, 0.0)
	if _stomp_cd <= 0.0 and d < stomp_range and (_near_t >= stomp_near_time or _recent_hits() >= stomp_hits):
		_start_stomp()
		return
	if _atk_cd <= 0.0:
		_start_erupt()


func _start_erupt() -> void:
	_set_state(State.ERUPT)
	_hit_done = false
	_play("Skill1_RootEruption", 0.8)
	var tw := _rig.create_tween()
	tw.tween_property(_rig, "scale", Vector3(0.95, 1.08, 0.95), erupt_windup * 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_rig, "scale", Vector3(1.1, 0.88, 1.1), 0.1)
	tw.tween_property(_rig, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _erupt_update() -> void:
	velocity = Vector3.ZERO
	if not _hit_done:
		var k := clampf(_t / erupt_windup, 0.0, 1.0)
		if _player and k < 0.6:
			var to := _player.global_position - global_position
			to.y = 0.0
			_face(to, get_physics_process_delta_time())
		# gân tay sáng tím dần
		if _flash <= 0.0:
			_tint.set_shader_parameter("tint", Color(0.72, 0.28, 1.0, 0.08 + 0.35 * k))
		if _core_mat:
			_core_mat.emission_energy_multiplier = 2.6 + 2.5 * k
		if _t < erupt_windup:
			return
		_hit_done = true
		_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.0))
		if _core_mat:
			_core_mat.emission_energy_multiplier = 2.6
		var hands := global_position + global_basis.z * 2.6
		_shake(0.2)
		_dust_ring(hands, 3.0, 0.35)
		_dust_puff(hands, 12)
		Sfx.play_3d(&"hammer_slam", hands, 1.0, 0.05, 0.8)
		var n := 3 if hp_ratio() <= 0.3 else 2
		var base := global_basis.z
		if _player:
			var to2 := _player.global_position - global_position
			to2.y = 0.0
			if to2.length() > 0.5:
				base = to2.normalized()
		var angs: Array = [-25.0, 0.0, 25.0] if n == 3 else ([0.0, 25.0] if _rng.randf() < 0.5 else [0.0, -25.0])
		for a in angs:
			var dir := base.rotated(Vector3.UP, deg_to_rad(a))
			var from := Vector3(hands.x, global_position.y, hands.z)
			_add_bulge_lane(from, dir, minf(erupt_length, _to_rim(from, dir)) if in_arena else erupt_length)
	elif _t >= erupt_windup + 1.0:
		_erupt_count += 1
		if _erupt_count >= erupts_per_rest:
			_erupt_count = 0
			_resting = true
			_start_exposed(exhausted_time, false)
		else:
			_atk_cd = erupt_gap
			_set_state(State.PLANT)


## Một vệt rễ pha 2: gò đất (đất văng) chạy trước với `erupt_speed`, rễ đâm lên sau gò `erupt_lag` m – không vạch báo
func _add_bulge_lane(origin: Vector3, dir: Vector3, length: float) -> void:
	var bm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.85
	sm.height = 0.7
	sm.radial_segments = 10
	sm.rings = 5
	bm.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.25, 0.15)
	m.roughness = 1.0
	bm.material_override = m
	_fx.add_child(bm)
	bm.global_position = origin
	bm.visible = false
	_lanes.append({"bulge": true, "mesh": bm, "origin": origin, "dir": dir, "t": 0.0, "erupted": 0.0, "dirt": -1.0,
		"hit": false, "spikes": [], "len": length})


## Trả về true khi vệt đã xong (rễ rút hết)
func _update_bulge(L: Dictionary) -> bool:
	var t: float = L["t"]
	var origin: Vector3 = L["origin"]
	var dir: Vector3 = L["dir"]
	var rlen: float = L["len"]
	var bm: MeshInstance3D = L["mesh"]
	var front := t * erupt_speed
	if is_instance_valid(bm):
		if front <= rlen:
			bm.visible = true
			var p := origin + dir * front
			bm.global_position = p + Vector3.UP * 0.02
			bm.scale = Vector3(1.0 + 0.18 * sin(t * 41.0), 0.9 + 0.2 * sin(t * 23.0), 1.0 + 0.18 * cos(t * 37.0))
			if front - float(L["dirt"]) >= 0.9:
				L["dirt"] = front
				_dirt_kick(p)
		else:
			bm.visible = false
	var reach := clampf(front - erupt_lag, 0.0, rlen)
	var done: float = L["erupted"]
	if done <= 0.0 and reach > 0.0:
		Sfx.play_3d(&"hammer_shockwave", origin + dir * 2.0, 2.5, 0.07, 0.82)
	while done < reach:
		var sp := origin + dir * clampf(done + 0.3, 0.3, maxf(rlen - 0.3, 0.3))
		done += 1.5
		_spike(sp, L)
		if not L["hit"] and _player:
			var q := _player.global_position - sp
			if q.y > -0.5 and q.y < root_clear and Vector2(q.x, q.z).length() < root_width * 0.5 + 0.6:
				L["hit"] = true
				_hurt_player(root_damage)
	L["erupted"] = done
	var t_end := (rlen + erupt_lag) / erupt_speed
	if _player and done > 0.0 and t < t_end + root_linger:
		var q2 := _player.global_position - origin
		var along := q2.dot(dir)
		var side := q2 - dir * along
		side.y = 0.0
		var feet := _player.global_position.y - origin.y
		if along > -0.6 and along < minf(done, rlen) + 0.6 and side.length() < root_width * 0.5 + 0.45 and feet < root_clear:
			var push := side.normalized() if side.length() > 0.05 else dir.cross(Vector3.UP).normalized()
			_hurt_player(root_touch_damage, push)
	if t > t_end + root_linger:
		for s in L["spikes"]:
			if is_instance_valid(s):
				var tw := (s as Node3D).create_tween()
				tw.tween_property(s, "position:y", (s as Node3D).position.y - 1.6, 0.18)
				tw.tween_callback((s as Node3D).queue_free)
		if is_instance_valid(bm):
			bm.queue_free()
		return true
	return false


# ---- 1 máu: dừng mọi đòn → cảnh kết liễu (không nguy hiểm, bấm 1 lần)

func _start_final() -> void:
	_phase_id += 1
	_claw_glow(-1.0)
	_stomp_tips_off()
	_exposed_clear()
	_clear_lanes()
	_clear_seeds()
	_flowers_wither()
	if _cone:
		_cone.queue_free()
		_cone = null
	if is_instance_valid(_leap_ring):
		_leap_ring.queue_free()
	_leap_ring = null
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	_rig.scale = Vector3.ONE
	_tint.set_shader_parameter("tint", Color(1, 1, 1, 0.0))
	if _anim:
		_anim.speed_scale = 1.0
	if in_arena:      # hạ luôn, không cảnh kết liễu
		hp = 0.0
		boss_health_changed.emit(hp, max_hp)
		_hitstop(0.12)
		_wood_chips(Vector3.FORWARD, 24)
		_die()
		return
	_cine_end()
	_start_finisher()


# ---- Đánh lại sau khi chết: gầm ngắn 2 s rồi vào pha đang dở

func _short_roar() -> void:
	_phase_id += 1
	var my := _phase_id
	_set_state(State.TRANSITION)
	if _next_th >= 1:
		var target := Vector3(wall_point.x, global_position.y, wall_point.z)
		global_position = target
		var face := arena_center - target
		face.y = 0.0
		if face.length() > 0.1:
			rotation.y = atan2(face.x, face.z)
		_corruption_on(true)
	_play("Skill3_EchoRoar")
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 0.6, 0.04)
	_shake(0.2)
	await get_tree().create_timer(2.0).timeout
	if my != _phase_id or state != State.TRANSITION:
		return
	_atk_cd = 1.0
	_play("Idle")
	_set_state(State.PLANT if _next_th >= 1 else State.CHASE)


# ---- Camera cảnh

func _cine_begin() -> void:
	if is_instance_valid(_cine_cam):
		return
	var vp := get_viewport()
	_prev_cam = vp.get_camera_3d() if vp else null
	_cine_cam = Camera3D.new()
	_cine_cam.name = "BossCineCamera"
	_cine_cam.fov = 55.0
	_cine_cam.far = 400.0
	get_tree().current_scene.add_child(_cine_cam)
	if _prev_cam:
		_cine_cam.global_transform = _prev_cam.global_transform
	_cine_look = global_position + Vector3.UP * 3.0
	_cine_base = _cine_cam.global_position
	_cine_cam.make_current()
	if _player and is_instance_valid(_player):
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)


func _cine_end() -> void:
	if is_instance_valid(_cine_cam) and state != State.FINISH:
		if is_instance_valid(_prev_cam):
			_prev_cam.make_current()
		_cine_cam.queue_free()
		_cine_cam = null
	if _player and is_instance_valid(_player) and state != State.FINISH:
		_player.set("cinematic_lock", false)


func _cam_set(pos: Vector3, look: Vector3) -> void:
	if not is_instance_valid(_cine_cam):
		return
	_cine_base = pos
	_cine_look = look
	_cine_cam.global_position = pos
	if not pos.is_equal_approx(look):
		_cine_cam.look_at(look, Vector3.UP)


# ---- Cảnh mở đầu (~9 s, bỏ qua được)

func _iwait(sec: float, my: int) -> bool:
	await get_tree().create_timer(sec).timeout
	return my == _intro_id and state == State.INTRO


func _play_intro() -> void:
	_intro_id += 1
	var my := _intro_id
	_set_state(State.INTRO)
	_model.visible = false
	_cine_begin()
	_intro_skippable = true
	var fl := global_position.y
	# 1) Foxy bước vào trảng, cổng rễ đóng sau lưng
	var pp := _player.global_position if _player else arena_center + Vector3(0, 0, 10)
	var to := global_position - pp
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.1 else Vector3.FORWARD
	var side := dir.cross(Vector3.UP).normalized()
	_cam_set(pp - dir * 6.0 + side * 2.0 + Vector3.UP * 3.2, pp + dir * 12.0 + Vector3.UP * 3.0)
	_cam_to(pp - dir * 4.8 + side * 1.6 + Vector3.UP * 2.8, pp + dir * 12.0 + Vector3.UP * 4.0, 1.8)
	if not await _iwait(1.8, my):
		return
	# 2) góc thấp ngước lên Cổ thụ Mẹ bị nhiễm, mạch tím đập dọc thân
	var tree := _mother_tree_pos()
	var c2 := Vector3(tree.x + 7.0, fl + 0.8, tree.z + 11.5)
	_cam_set(c2, Vector3(tree.x, fl + 2.0, tree.z))
	_cam_to(c2 + Vector3(-0.6, 0.2, -0.6), Vector3(tree.x, fl + 13.0, tree.z), 2.2)
	_tree_pulse(Vector3(tree.x, fl, tree.z), 2.4)
	if not await _iwait(2.2, my):
		return
	# 3) Elderroot xé thân cây trồi ra, lá văng tung
	_model.visible = true
	_play("Spawn_Intro")
	var L := _clip_len("Spawn_Intro")
	var bp := global_position
	var fwd := global_basis.z
	var rs := fwd.cross(Vector3.UP).normalized()
	_cam_set(bp + fwd * 11.0 + rs * 3.0 + Vector3.UP * 1.2, bp + Vector3.UP * 4.0)
	_dust_puff(bp, 22)
	_spark(Color(0.45, 0.85, 0.3), 26)
	if not await _iwait(L * 0.6, my):
		return
	# 4) gầm cận cảnh + rung + bảng tên + lời Sylph
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, bp, 1.0, 0.04)
	_shake(0.35)
	_cam_to(bp + fwd * 6.5 - rs * 2.5 + Vector3.UP * 0.6, bp + Vector3.UP * 6.5, 0.35)
	_title_on()
	_sylph(intro_line)
	if not await _iwait(maxf(L * 0.4, 0.5) + 1.2, my):
		return
	# 5) camera về góc chơi
	if is_instance_valid(_prev_cam):
		_cam_to(_prev_cam.global_position, _player.global_position if _player else bp, 0.8)
	if not await _iwait(0.8, my):
		return
	_intro_end(false)


## Cảnh xuất hiện trong Đấu trường (~3 s): camera chơi lia tới, Elderroot trồi lên, gầm, camera về rồi đánh
func _arena_intro() -> void:
	_intro_id += 1
	var my := _intro_id
	_set_state(State.INTRO)
	if _player:
		_player.set("cinematic_lock", true)
		_player.set("velocity", Vector3.ZERO)
		if _player.has_method("focus_camera_on"):
			_player.call("focus_camera_on", global_position + Vector3(0, 2.0, 1.5), 0.7)
	_model.visible = true
	var L := 2.2
	_play("Spawn_Intro", maxf(_clip_len("Spawn_Intro") / L, 1.0))
	_dust_ring(global_position, 5.0, 0.6)
	_dust_puff(global_position, 22)
	_spark(Color(0.45, 0.85, 0.3), 26)
	_shake(0.3)
	if not await _iwait(L * 0.6, my):
		return
	Sfx.play_3d(ENEMY_SFX.ROAR_ELDERROOT, global_position, 1.0, 0.04)
	_shake(0.35)
	if not await _iwait(L * 0.4, my):
		return
	for _i in 20:      # camera về tới Foxy rồi mới đánh
		if _player == null or not bool(_player.get("_focusing")):
			break
		if not await _iwait(0.1, my):
			return
	_intro_end(false)


## Khoảng từ `origin` theo `dir` tới mép sân (`arena_radius`)
func _to_rim(origin: Vector3, dir: Vector3) -> float:
	var q := origin - arena_center
	q.y = 0.0
	var qd := q.dot(dir)
	return -qd + sqrt(maxf(qd * qd - q.length_squared() + arena_radius * arena_radius, 0.0))


func _is_skip_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


func _intro_skip() -> void:
	_intro_id += 1
	_intro_end(true)


func _intro_end(skipped: bool) -> void:
	_intro_skippable = false
	_title_off()
	_cine_end()
	_model.visible = true
	if skipped:
		_play("Idle")
	_atk_cd = 1.2
	_summon_cd = flower_first_delay
	_set_state(State.CHASE)


func _mother_tree_pos() -> Vector3:
	var t := get_tree().current_scene.find_child("MotherTree", true, false) as Node3D
	if t:
		return t.global_position
	return global_position + Vector3(0, 0, -12)


func _tree_pulse(at: Vector3, time: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.7, 0.2, 1.0)
	l.omni_range = 14.0
	l.light_energy = 0.0
	get_parent().add_child(l)
	l.global_position = at + Vector3(0, 5.0, 3.0)
	var tw := l.create_tween()
	for i in 3:
		tw.tween_property(l, "light_energy", 5.0, time / 6.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(l, "light_energy", 1.0, time / 6.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "light_energy", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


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
	var parts := display_name.split("–", true, 1)
	var big := Label.new()
	big.text = parts[0].strip_edges().to_upper()
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_font_size_override("font_size", 64)
	big.add_theme_color_override("font_color", Color(0.9, 0.7, 1.0))
	big.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.15))
	big.add_theme_constant_override("outline_size", 12)
	box.add_child(big)
	if parts.size() > 1:
		var sub := Label.new()
		sub.text = parts[1].strip_edges()
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 26)
		sub.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
		sub.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.08))
		sub.add_theme_constant_override("outline_size", 8)
		box.add_child(sub)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 120)
	box.add_child(pad)
	box.create_tween().tween_property(box, "modulate:a", 1.0, 0.3)


func _title_off() -> void:
	if is_instance_valid(_title_layer):
		var l := _title_layer
		_title_layer = null
		var box := l.get_child(0) as Control
		if box:
			var tw := box.create_tween()
			tw.tween_property(box, "modulate:a", 0.0, 0.4)
			tw.tween_callback(l.queue_free)
		else:
			l.queue_free()


# ---- Rework 12/2026 (vòng 2): trời tối rõ ở pha 2, báo Cào / Dậm Rễ rõ hơn

var _env: Environment
var _env_orig: Dictionary = {}
var _sky: ProceduralSkyMaterial
var _spores: CPUParticles3D
const DARK_ENV := {
	"ambient_light_color": Color(0.45, 0.3, 0.6), "ambient_light_energy": 0.35,
	"fog_light_color": Color(0.3, 0.14, 0.4), "fog_density": 0.85, "fog_depth_begin": 12.0,
}
const DARK_SKY := {
	"sky_top_color": Color(0.1, 0.04, 0.16), "sky_horizon_color": Color(0.28, 0.1, 0.34),
	"ground_horizon_color": Color(0.22, 0.12, 0.26), "ground_bottom_color": Color(0.08, 0.05, 0.1),
}


## Pha 2: trời tím sẫm, nắng yếu hẳn và ngả tím, sương tím dày, bào tử tím trôi trên sân. `on = false` → trả lại
func _dark_env(on: bool, time: float) -> void:
	if _env == null:
		var we := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if we == null or we.environment == null:
			return
		_env = we.environment.duplicate(true) as Environment
		we.environment = _env
		_sky = (_env.sky.sky_material as ProceduralSkyMaterial) if _env.sky else null
		for k in DARK_ENV:
			_env_orig[k] = _env.get(k)
		if _sky:
			for k in DARK_SKY:
				_env_orig["sky:" + k] = _sky.get(k)
		if _sun == null:
			_sun = get_tree().current_scene.find_child("Sun", true, false) as DirectionalLight3D
		if _sun:
			_env_orig["sun_e"] = _sun.light_energy
			_env_orig["sun_c"] = _sun.light_color
	var tw: Tween = create_tween().set_parallel() if time > 0.0 else null
	for k in DARK_ENV:
		var v: Variant = lerp(_env_orig[k], DARK_ENV[k], dark_strength) if on else _env_orig[k]
		if tw:
			tw.tween_property(_env, k, v, time)
		else:
			_env.set(k, v)
	if _sky:
		for k in DARK_SKY:
			var v2: Variant = lerp(_env_orig["sky:" + k], DARK_SKY[k], dark_strength) if on else _env_orig["sky:" + k]
			if tw:
				tw.tween_property(_sky, k, v2, time)
			else:
				_sky.set(k, v2)
	if _sun:
		var e: float = float(_env_orig["sun_e"]) * (lerpf(1.0, 0.35, dark_strength) if on else 1.0)
		var c: Color = (_env_orig["sun_c"] as Color).lerp(Color(0.72, 0.55, 1.0), dark_strength) if on else _env_orig["sun_c"]
		if tw:
			tw.tween_property(_sun, "light_energy", e, time)
			tw.tween_property(_sun, "light_color", c, time)
		else:
			_sun.light_energy = e
			_sun.light_color = c
	if on and not is_instance_valid(_spores):
		_spores = CPUParticles3D.new()
		_spores.amount = 70
		_spores.lifetime = 6.0
		_spores.preprocess = 6.0
		_spores.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_spores.emission_box_extents = Vector3(arena_radius, 2.5, arena_radius)
		_spores.direction = Vector3.UP
		_spores.spread = 30.0
		_spores.gravity = Vector3(0, 0.25, 0)
		_spores.initial_velocity_min = 0.1
		_spores.initial_velocity_max = 0.4
		var sm := SphereMesh.new()
		sm.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
		sm.rings = 3
		sm.radius = 0.06
		sm.height = 0.12
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.5, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.75, 0.3, 1.0)
		m.emission_energy_multiplier = 3.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = m
		_spores.mesh = sm
		get_parent().add_child(_spores)
		_spores.global_position = Vector3(arena_center.x, global_position.y + 2.5, arena_center.z)
	elif not on and is_instance_valid(_spores):
		_spores.emitting = false
		get_tree().create_timer(6.5).timeout.connect(_spores.queue_free)
		_spores = null


## Cào: phát chậm đoạn lấy đà (nhát 2 của combo chậm ít hơn)
func _claw_tell() -> float:
	return 0.85 if _combo else claw_tell_slow


var _claw_lights: Array[Node3D] = []
var _claw_flashed := false


## Vuốt sáng cam đỏ dần trong lúc lấy đà (k 0 → 1), loé sáng ở 70%; k < 0 → tắt
func _claw_glow(k: float) -> void:
	if _claw_lights.is_empty() and k >= 0.0:
		var sk := _model.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk == null:
			return
		for bn in ["Hand.L", "Hand.R"]:
			if sk.find_bone(bn) < 0:
				continue
			var ba := BoneAttachment3D.new()
			ba.bone_name = bn
			sk.add_child(ba)
			var g := Node3D.new()
			ba.add_child(g)
			var orb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.55
			sm.height = 1.1
			orb.mesh = sm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.55, 0.2, 0.8)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(1.0, 0.4, 0.1)
			m.emission_energy_multiplier = 4.0
			orb.material_override = m
			orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(orb)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.45, 0.15)
			l.omni_range = 6.0
			g.add_child(l)
			_claw_lights.append(g)
	if k < 0.0:
		_claw_flashed = false
		for g in _claw_lights:
			g.visible = false
		return
	for g in _claw_lights:
		g.visible = true
		var pulse := 1.0 + 0.25 * sin(_t * 30.0)
		g.scale = Vector3.ONE * lerpf(0.3, 1.0, k) * pulse
		(g.get_child(1) as OmniLight3D).light_energy = lerpf(1.0, 7.0, k)
	if k >= 0.7 and not _claw_flashed:
		_claw_flashed = true
		for g in _claw_lights:
			_spark_at(g.global_position, Color(1.0, 0.7, 0.3), 10)
		Sfx.play_3d(&"hammer_charge_tier", global_position, 1.0, 0.03, 1.3)


var _stomp_tips: Array[Node3D] = []


## Dậm Rễ: trong lúc nhấc chân, ngọn rễ tím nhú khỏi mặt đất quanh thân và rung bần bật (vùng sắp bị rễ đâm) –
## không vẽ vòng; dậm xuống thì ngọn rễ rút đi, rễ thật đâm lên
func _stomp_tips_on() -> void:
	_stomp_tips_off()
	for ring in [[3.0, 9], [stomp_radius - 0.6, 14]]:
		var r: float = ring[0]
		var n: int = ring[1]
		for i in n:
			var a := TAU * float(i) / float(n) + _rng.randf_range(-0.1, 0.1)
			var p := global_position + Vector3(cos(a) * r, 0, sin(a) * r)
			var s := Node3D.new()
			_fx.add_child(s)
			var mi := MeshInstance3D.new()
			mi.mesh = _root_mesh
			for k in _root_mesh.get_surface_count():
				var nm := _root_mesh.surface_get_material(k).resource_name if _root_mesh.surface_get_material(k) else ""
				if _root_mats.has(nm):
					mi.set_surface_override_material(k, _root_mats[nm])
			mi.scale = Vector3.ONE * _rng.randf_range(0.6, 0.8)
			mi.material_override = _tip_mat()
			s.add_child(mi)
			s.rotation.y = _rng.randf() * TAU
			var top := _root_mesh.get_aabb().end.y * mi.scale.y
			s.global_position = Vector3(p.x, p.y - top - 0.2, p.z)
			var up_y := p.y - top + _rng.randf_range(0.6, 0.9)
			var tw := s.create_tween()
			tw.tween_interval(_rng.randf_range(0.0, 0.35))
			tw.tween_property(s, "global_position:y", up_y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			# rung bần bật
			var tr := s.create_tween().set_loops(12)
			tr.tween_property(mi, "position:x", 0.06, 0.04)
			tr.tween_property(mi, "position:x", -0.06, 0.04)
			_stomp_tips.append(s)
			if i % 3 == 0:
				var wr: WeakRef = weakref(s)
				get_tree().create_timer(_rng.randf_range(0.2, 0.6)).timeout.connect(func() -> void:
					if wr.get_ref() != null:
						_dirt_kick(p))


func _stomp_tips_off() -> void:
	for s in _stomp_tips:
		if is_instance_valid(s):
			s.queue_free()
	_stomp_tips.clear()


var _tip_mat_cache: StandardMaterial3D


## Ngọn rễ báo Dậm Rễ: tím hồng phát sáng – nổi trên nền tối của pha 2
func _tip_mat() -> StandardMaterial3D:
	if _tip_mat_cache == null:
		_tip_mat_cache = StandardMaterial3D.new()
		_tip_mat_cache.albedo_color = Color(0.85, 0.35, 1.0)
		_tip_mat_cache.emission_enabled = true
		_tip_mat_cache.emission = Color(0.8, 0.25, 1.0)
		_tip_mat_cache.emission_energy_multiplier = 2.5
	return _tip_mat_cache
