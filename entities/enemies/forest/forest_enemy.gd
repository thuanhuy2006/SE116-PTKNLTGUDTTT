@tool
class_name ForestEnemy
extends CharacterBody3D

## Lớp cha cho quái khu Rừng (GDD 5.1): sinh vật bị nhiễm – bị đánh bại thì được THANH TẨY (đổi màu, chạy đi)
## chứ không chết. Lớp con chỉ cần dựng hình (`_build_visual`) và viết đòn đánh (`_attack_*`).
##
## Vòng trạng thái chung (GDD 5.1.2): Tuần tra → Phát hiện (`detect_radius`) → Đuổi → Báo đòn (`windup_time`,
## nháy đỏ + vòng đỏ trên sàn) → Đánh → Hồi chiêu. Foxy ra xa nhà quá `leash_radius` trong `leash_time` giây
## thì quay về và hồi máu.
## Tối đa `MAX_ATTACKERS` quái cùng tấn công Foxy (token), những con khác đứng vây quanh chờ lượt.
##
## Báo đòn đọc được (chung cho mọi quái): lúc WINDUP hiện dấu "!" trên đầu (bật lên, nhấp nháy, sáng hẳn
## `ALERT_BRIGHT_TIME` giây cuối); `windup_aim_lock` giây cuối ngừng quay theo Foxy (khóa hướng). Đòn lao / húc
## dùng `show_lane()` vẽ vệt đỏ trên đất đúng hướng + quãng lao; đòn vùng dùng vòng đỏ `_ring` đúng tầm.
## Nhịp đánh chậm: `windup_scale` / `recover_scale` nhân vào thời gian báo đòn / hồi chiêu lúc chạy; sau mỗi
## lượt đánh quái phải chờ `attack_cooldown` giây mới được báo đòn tiếp (trong lúc chờ vẫn đuổi / vây quanh).
##
## Giao tiếp với Foxy:
## - Nhận đòn qua node con `HurtArea3D` (layer 5) – kiếm (`SwordHitbox`), ultimate của Foxy3D đều đi qua đây.
## - Gây sát thương bằng `hurt_player(damage)` → `HurtArea3D.take_damage` của Foxy (hoặc node `Health`).
## - Group `enemy`; `is_dead()` để ultimate bỏ qua quái đã thanh tẩy.

signal died(enemy: ForestEnemy)
signal purified(enemy: ForestEnemy)

enum State { IDLE, PATROL, CHASE, WINDUP, ATTACK, RECOVER, STUN, RETURN, DEAD }
enum SizeClass { SMALL, MEDIUM, LARGE, ELITE }

const MAX_ATTACKERS := 2
const HEALTH_PICKUP := preload("res://components/pickups/health_pickup.gd")
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const DAMAGE_NUMBERS := preload("res://ui/hud/damage_numbers.gd")

@export_group("Thông số")
@export var display_name := "Quái"
@export var size_class: SizeClass = SizeClass.SMALL
## Máu (1 nhát kiếm cơ bản = 1)
@export var max_hp := 20.0
## Sát thương lên Foxy mỗi đòn
@export var damage := 5
@export var move_speed := 3.5
## Tốc độ quay người (rad/s)
@export var turn_speed := 10.0
@export var gravity := 24.0

@export_group("AI")
@export var detect_radius := 7.0
## Đuổi theo tối đa xa nhà bao nhiêu (m) trước khi mất dấu
@export var leash_radius := 12.0
@export var leash_time := 4.0
@export var attack_range := 1.6
@export var windup_time := 0.5
@export var recover_time := 0.8
## Đi lang thang quanh nhà (m). 0 = đứng yên
@export var patrol_radius := 3.0
## Bị trúng đòn khi đang báo đòn thì bị ngắt (quái nhỏ) hay vẫn đánh (quái vừa / lớn)
@export var interruptible := true
## Miễn đẩy lùi (quái lớn, tinh anh)
@export var knockback_immune := false
## Thân "đặc" với Foxy (như boss Pharaoh): Foxy chạy vào không đẩy được quái, cũng không đi xuyên – bị giữ ở mép thân.
## Đòn vũ khí (kiếm, gió Quạt…) vẫn đẩy lùi theo `knockback_strength` / `knockback_immune`. Quái bay luôn cho đi bên dưới.
@export var solid_to_player := true
@export var knockback_strength := 6.0
## Chưa kích hoạt: ẩn, không xử lý (đợt quái của đấu trường, quái ban đêm)
@export var start_active := true
## Lực tách khỏi quái khác đứng chồng lên nhau (m/s ở mức chồng hoàn toàn); 0 = tắt
@export var separation_strength := 5.0
## Tối ưu: Foxy ở xa hơn bấy nhiêu mét và quái đang đứng / tuần tra thì quái "ngủ" (bỏ qua vật lý, AI).
## 0 = không bao giờ ngủ
@export var sleep_distance := 34.0

@export_group("Phản ứng vũ khí")
## Nhận phản ứng theo vũ khí (12/2026, `weapon_react`): Quạt đẩy / lốc nhấc bổng, Búa hất tung / choáng,
## bị đẩy đập vào vách / quái khác thì choáng. Tắt cho boss / quái có cơ chế riêng (Ếch trên chỗ nấp) → giữ đẩy lùi cũ.
@export var weapon_reactions := true
## Bị đẩy đập vào vách / cây / quái khác: mất chừng này máu + choáng `wall_slam_stun` s
@export var wall_slam_damage := 15.0
## Mỗi quái chỉ mất máu vì đập vách / va quái khác tối đa 1 lần mỗi chừng này giây (không ghim vào vách đánh dồn)
@export var wall_slam_cooldown := 1.0
## Hệ số tốc độ bị Quạt đẩy (nhát quạt, gió Hold, gió xoay) – 12/2026 bản 5: 0,7 → quãng văng còn ~½
## (quái nhỏ ~7 m → ~3,5 m, quái vừa ~4 m → ~2 m); gió Hold cuốn quái theo chậm hơn nên cũng ngắn lại
@export var fan_push_scale := 0.7
@export var wall_slam_stun := 1.8
## ĐỨNG VỮNG (28/12/2026): vừa tỉnh choáng thì tối đa chừng này giây không choáng lại, không bị ngắt đòn, Quạt chỉ xê dịch nhẹ – quái
## kịp đánh trả thay vì làm bao cát. Đánh xong một đòn là hết sớm. 0 = tắt. Tinh anh có luật riêng, không dùng
@export var steady_time := 4.0
## Quạt / Búa đẩy quái đang đứng vững chỉ còn chừng này lần
@export var steady_push := 0.3
## Vừa bị ngắt đòn thì trong chừng này giây, đòn kế không bị ngắt nữa
@export var interrupt_guard := 3.0
## Búa chỉ hất tung / kéo dài choáng được trong chừng này giây đầu của một lần choáng (trước đây hất lại mãi không dứt)
@export var juggle_time := 1.2
## Rơi xuống đất sau khi bị hất tung / thả khỏi lốc: choáng chừng này giây (quái vừa +0,2 s)
@export var land_stun := 1.0
## Bị BÚA hất tung thì choáng khi rơi chỉ bằng chừng này lần `land_stun` (12/2026: Búa đã mạnh – 0,7 s)
@export var hammer_land_mult := 0.7
## Đẩy lùi chung khi trúng đòn nặng theo vũ khí Foxy đang cầm (× `knockback_strength`): Kiếm chỉ khựng, Súng thường
## không đẩy (Quạt / Búa / đạn cường hóa đẩy bằng `weapon_react`)
const HIT_KNOCK_BY_WEAPON := {&"Sword": 0.3, &"Gun": 0.0}

@export_group("Vai trò (hành vi)")
## Bộ hành vi khi đuổi đánh (12/2026) – `_do_chase` chọn theo đây:
##   DEFAULT  – kiểu cũ: đuổi tới tầm rồi báo đòn (giới hạn 2 quái đánh cùng lúc, còn lại đứng vây)
##   PACK     – VÂY BẦY: bao vòng quanh Foxy (`pack_ring` m ngoài tầm đánh), TỪNG CON lần lượt lao vào rồi lùi về vòng
##   SKIRMISH – ĐÁNH RỒI CHẠY: cắn xong nhảy lùi `skirmish_retreat` s, vòng sang bên rồi vào lại
##   RANGED   – TẦM XA: giữ khoảng cách quanh `ranged_keep` m, Foxy vào dưới `ranged_flee` m thì nhảy lùi (hồi
##              `ranged_dodge_cd` s), bắn xong chạy ngang đổi chỗ
##   GUARD    – HỘ VỆ: đứng chắn giữa Foxy và quái tầm xa / hỗ trợ gần nhất (`guard_radius` m), Foxy vào tầm thì đánh
##   SUPPORT  – HỖ TRỢ: đứng sau đồng đội (`support_back` m, phía khuất Foxy), Foxy tới gần `support_flee` m thì chạy;
##              lớp con tự quyết khi nào "đánh" (hành động hỗ trợ). Không còn đồng đội → `_support_alone_chase`.
enum Role { DEFAULT, PACK, SKIRMISH, RANGED, GUARD, SUPPORT }
@export var role: Role = Role.DEFAULT
@export var pack_ring := 2.2
@export var skirmish_retreat := 1.1
@export var ranged_keep := 6.5
@export var ranged_flee := 3.5
@export var ranged_dodge_cd := 2.5
@export var guard_radius := 10.0
@export var support_back := 3.0
@export var support_flee := 4.0

@export_group("Điểm yếu (Súng)")
## Điểm yếu phát sáng (12/2026): đạn Súng thường trúng gần điểm này nhân `weak_point_mult` (hiện chữ "YẾU ĐIỂM").
## `weak_point_offset` tính trong gốc hình `Visual` (xoay theo hướng nhìn, đã nhân cỡ quái) – ví dụ (0, 1, -0.6) = trên
## lưng phía sau → phải vòng ra sau mà bắn. 0 = không có điểm yếu. Lớp con ghi đè `weak_point_active()` để chỉ mở lúc
## nhất định (há miệng, bành mang…).
@export var weak_point_radius := 0.0
@export var weak_point_offset := Vector3(0.0, 1.0, -0.6)
@export var weak_point_mult := 2.0
@export var weak_point_color := Color(1.0, 0.55, 0.15)

@export_group("Nhịp đánh")
## Thông số cân bằng của loại quái (máu, sát thương, tốc độ đánh…). Để trống → tự nạp
## `res://data/enemies/<vùng>/<tên script>.tres` (STATS_DIR; <vùng> = thư mục chứa script: forest, desert…). Có file thì các số trong file THẮNG số đặt trong scene
## và bỏ qua windup_scale / recover_scale bên dưới. Chỉnh tốc độ tấn công từng loại quái: mở file .tres đó.
@export var stats: EnemyStats
## Tắt để con quái này giữ số đặt tay trong scene (không lấy file thông số của loại)
@export var use_type_stats := true
## (Chỉ dùng khi KHÔNG có file thông số) Nhân thời gian báo đòn lúc chạy – báo đòn lâu, dễ đọc hơn
@export var windup_scale := 1.35
## Nhân thời gian hồi chiêu sau đòn lúc chạy
@export var recover_scale := 1.5
## Báo đòn tối thiểu (s) sau khi nhân (GDD: 0,4 – 1,0 s → lấy đầu chậm)
@export var min_windup := 0.6
## Sau mỗi lượt đánh (hết RECOVER / STUN) phải chờ bấy nhiêu giây mới báo đòn tiếp; trong lúc chờ vẫn đuổi / vây
@export var attack_cooldown := 0.8
## Giây cuối lúc báo đòn ngừng quay theo Foxy (khóa hướng) – lướt ngang lúc này là né
@export var windup_aim_lock := 0.15
## Nhịp KHÓA (giây) cho loài KHÔNG có file thông số riêng – cùng nghĩa với `EnemyStats.lock_time`
@export var lock_time := 0.0
## Báo đòn HAI NHỊP (31/12/2026): NGẮM (quay theo Foxy, gồng dần) → KHÓA (`windup_aim_lock` giây cuối: chốt hướng, đứng khựng,
## thu mình hẳn, "!" nảy nhẹ) → ra đòn đúng lúc vòng vàng quanh dấu "!" khép kín. Bật bằng `EnemyStats.lock_time` > 0.
var two_beat := false

@export_group("Model")
## Phóng to cả con quái (hình + va chạm + vùng nhận đòn + tầm đánh) – 12/2026 góp ý playtest "quái nhỏ, dễ thương quá".
## Lớp con đặt trong _init (quái rừng 1,2–1,4); 1 = giữ nguyên. File thông số của loại có `size_scale` > 0
## thì số đó THẮNG số này (xem `base_scale()`).
@export var visual_scale := 1.0
## Quái tinh anh (size_class ELITE) to thêm hệ số này (12/2026: tinh anh trông nhỏ so với quái thường / lớn).
## Hằng số – không lưu vào scene, nên mọi con tinh anh đã đặt trong map đều nhận. Boss ghi đè `size_boost()` = 1.
const ELITE_SIZE_BOOST := 1.8
## Dấu hiệu bị nhiễm (0..1): viền tím phát sáng + gân tím chạy trên thân (shader enemy_tint) và cụm tinh thể tím trên lưng
## (quái dùng model). Tan đi khi thanh tẩy.
@export_range(0.0, 1.0) var infection := 0.0
## TẮT 12/2026 (góp ý: lớp phủ tím trên mọi quái Rừng làm các loài trông giống nhau, lệch tông map) – quái giữ
## màu gốc của model, không nhuộm tím / gân tím / tinh thể lưng. Giá trị `infection` vẫn giữ trong scene / _init,
## bật lại bằng hằng này nếu cần.
const SHOW_INFECTION := false


## Mức nhiễm dùng để vẽ (0 khi tắt hiển thị nhiễm)
func infection_look() -> float:
	return infection if SHOW_INFECTION else 0.0
## Quầng sáng quanh mắt phát sáng của model (12/2026, phong cách hung tợn): mắt quái nhỏ vài px ở góc camera
## top-down, quầng sáng (billboard, bám xương Head) giữ "hai đốm mắt rực" đọc được từ xa. 0 = tắt.
@export var eye_glare := 1.0
## Model 3D (.glb có AnimationPlayer với các clip Idle, Move, Alert, Telegraph, Attack, Hurt, Stun, Faint, Flee…).
## Để trống → dựng hình bằng code (`_build_visual`). Lớp con đặt mặc định trong `_init`.
@export_file("*.glb", "*.tscn") var model_path := ""
@export var model_scale := 1.0
@export var model_offset := Vector3.ZERO

@export_group("Rơi đồ")
## Tỉ lệ rơi bình máu (GDD: 15% với quái thường)
@export_range(0.0, 1.0) var heal_drop_chance := 0.15
## Chết thì rơi nguyên liệu của loại quái này (`GameMaterials`); tắt cho quái không được tính (ví dụ quái gọi ra trong test)
@export var drops_material := true
## Số nguyên liệu rơi; −1 = theo bảng `GameMaterials.DROPS`
@export var material_drop := -1

var hp := 20.0
var state: State = State.IDLE
var home := Vector3.ZERO
var _asleep := false
var _sleep_check := 0.0
var active := true

var _state_time := 0.0
var _player: Node3D
var _has_token := false
var _facing := 0.0          # góc quay quanh Y (rad), model nhìn về +Z
var _target_facing := 0.0
var _patrol_target := Vector3.ZERO
var _away_time := 0.0
var _knock := Vector3.ZERO
var _ignored_player: Node3D     # Foxy đã được bỏ khỏi va chạm của quái này
var _freeze := 0.0          # hitstop
## Làm chậm (apply_slow) – CHỈ có tác dụng khi run Endless đang chạy (Mảnh Băng Giá, Búa Mốc 1);
## Cốt truyện bỏ qua để không đổi cân bằng. endless_slow_mult = hệ số tốc độ di chuyển còn lại (0,55 = chậm 45%).
var endless_slow_timer := 0.0
var endless_slow_mult := 1.0
var _stagger := 0.0
## --- phản ứng vũ khí (weapon_react) ---
var _stun_len := -1.0        # thời lượng choáng riêng của lần choáng này (−1 = stun_duration())
var _no_stars_once := false
var _slump := false          # choáng do đập vào vật: gục nghiêng (`_pose_update`)
var _slump_side := 1.0
var _dazed := false          # đang choáng thật (có sao) – khác cú khựng ngắn lúc bị ngắt đòn
var _steady_t := 0.0         # đang đứng vững (xem `steady_time`)
var _guard_t := 0.0          # vừa bị ngắt đòn: đòn kế không bị ngắt
var _brace_t := 0.0          # đang ghì đất chống gió Quạt
var _airborne := false       # đang bay (bị hất / thả rơi) – chạm đất thì choáng
var _air_time := 0.0
var _land_bonus := 0.0
var _lift_t := 0.0           # đang bị lốc Quạt nhấc bổng (giây còn lại kể từ lần lốc cuối chạm tới)
var _lift_ground := 0.0
var _knock_decay := 30.0
var _slam_t := 0.0           # cửa sổ kiểm tra đập vách sau cú đẩy
var _wall_dmg_ms := -100000   # lần cuối mất máu vì đập vách
var _react_guard := {}       # loại phản ứng → thời điểm (ms) – mỗi cú chỉ tính phá thế 1 lần
var _land_mult := 1.0
var _reveal_t := 0.0          # vừa bị lôi ra khỏi chỗ nấp: còn giây nhận thưởng sát thương
var _weak_mesh: MeshInstance3D
var _weak_mat: StandardMaterial3D
# --- khiên / hồi máu / tăng tốc (quái hỗ trợ ban cho) + thanh máu mở rộng (12/2026)
var shield_hp := 0.0
var shield_max := 0.0
var _shield_src: Node = null
var _shield_bubble: MeshInstance3D
var _heal_icon_t := 0.0
var _heal_acc := 0.0
var _heal_show_t := 0.0
var _buff_t := 0.0
var _buff_mult := 1.0
var _bar_shield: MeshInstance3D
var _bar_bg_mat: StandardMaterial3D
var _bar_fill_mat: StandardMaterial3D
var _bar_flash := 0.0
var _bar_flash_col := Color.WHITE
var _armor_segs: Array[MeshInstance3D] = []
var _icons := {}
var _regen_ps := 0.0
var _regen_t := 0.0
var _heal_fx: CPUParticles3D
var _heal_fx_t := 0.0
var _heal_flash_t := 0.0
var _support_shield_mat: ShaderMaterial
var _shield_block_t := 0.0
var _regen_ring: MeshInstance3D
# --- vai trò
var _retreat_t := 0.0
var _strafe_t := 0.0
var _strafe_dir := 1.0
var _dodge_cd := 0.0
var _pack_slot := 0.0
var _pack_slot_t := 0.0
static var _pack_turn := 0
static var _pack_turn_until := 0
static var _pack_next := 0
## Bật / tắt số sát thương nổi trên đầu quái (cài đặt chung)
static var show_damage_numbers := true
static var _icon_tex := {}

const ALLY_BACKLINE := 0
const ALLY_NON_SUPPORT := 1

static var _shared_ring_mesh: TorusMesh
static var _shared_bar_bg_mesh: QuadMesh
static var _shared_unit_quad: QuadMesh
static var _bar_quad_mats := {}

var _ally_cache: ForestEnemy = null
var _ally_cache_mode := -1
var _ally_cache_t := 0.0
var _ground_ray: PhysicsRayQueryParameters3D = null
var _ground_ok := true
var _ground_t := 0.0
var _ground_dir := Vector3.ZERO
var _ground_pos := Vector3.ZERO
var _last_want_sq := 0.0
var _respawn_cd := 0.0
var _hazard_check_t := 0.0
var _embed_t := 0.0
var _fall_stuck_t := 0.0
var _water_t := 0.0
var _wall_stuck_t := 0.0
var _wall_stuck_anchor := Vector3.ZERO
var _embed_shape: SphereShape3D = null
var _bar_sig: Array = []

const HAZARD_CHECK_INTERVAL := 0.25
const EMBED_STUCK_TIME := 0.75
const WALL_STUCK_TIME := 3.0
const AIR_STUCK_TIME := 2.5
const WATER_SUBMERGE_DEPTH := 0.65
const WATER_STUCK_TIME := 0.45

var visual: Node3D          # gốc hình (xoay theo hướng nhìn)
var body_pivot: Node3D      # phần thân (nhún, rung)
var _materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _flash := 0.0
var _flash_color := Color.WHITE
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _hurt_area: HurtArea3D
## Model + AnimationPlayer (khi có model_path)
var model: Node3D
## Nút trung gian Body → Pose → Model: tư thế LẤY ĐÀ / BUNG ĐÒN (`_pose_update`) – không đụng body_pivot mà lớp con dùng
var _pose: Node3D
var anim: AnimationPlayer
var _anim_lock := 0.0
var _tint_mat: ShaderMaterial
var _dark_mat: ShaderMaterial
var _body_merged := false   # thân đã gộp bằng EnemyBody (nháy trắng đi qua shader, không cần lớp phủ)
const FxBatch := preload("res://components/perf/fx_batch.gd")
const EnemyBody := preload("res://entities/enemies/enemy_body.gd")
const TINT_SHADER := preload("res://assets/shaders/enemy_tint.gdshader")
const DARK_SHADER := preload("res://assets/shaders/enemy_infect_darken.gdshader")
## Dấu "!" sáng hẳn bấy nhiêu giây cuối trước khi ra đòn
const ALERT_BRIGHT_TIME := 0.2
const ALERT_COLOR := Color(1.0, 0.35, 0.1)
const ALERT_BRIGHT_COLOR := Color(1.0, 0.95, 0.35)
const ALERT_RING_SHADER := preload("res://assets/shaders/alert_ring.gdshader")
const ALERT_RING_SIZE := 1.1
## Vùng trúng đòn diện rộng (31/12/2026): viền dịu lại + lớp đỏ mờ phủ kín bên trong (`EnemyFx.add_ring_fill`)
const RING_ALPHA := 0.62
const LANE_COLOR := Color(1, 0.15, 0.1)
## Báo đòn: dấu "!" trên đầu, vệt đỏ đòn lao; hồi đòn
var _alert_sign: Label3D
var _alert_shown := false
var _warn_lane: MeshInstance3D
var _warn_lane_mat: StandardMaterial3D
var _attack_cd := 0.0
var _pace_applied := false
var _base_scale := -1.0
var _thorn_cd := 0.0

static var _attackers: Array[int] = []
static var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var old_vis := get_node_or_null("Visual")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.free()
	if Engine.is_editor_hint():
		# Trong editor chỉ dựng hình để nhìn thấy khi thiết kế màn
		set_physics_process(false)
		visual = Node3D.new()
		visual.name = "Visual"
		visual.scale = Vector3.ONE * total_scale()
		add_child(visual)
		body_pivot = Node3D.new()
		body_pivot.name = "Body"
		visual.add_child(body_pivot)
		if not _build_model():
			_build_visual()
		return
	add_to_group("enemy")
	add_to_group("level_enemy")   # không bao giờ rời (Ếch lặn, Rắn cát ngụy trang rời "enemy") – Level nhớ quái đã hạ
	add_to_group("forest_enemy")
	collision_layer = 4       # layer 3: Enemy
	collision_mask = 1        # va chạm với World
	floor_max_angle = deg_to_rad(50)
	_apply_pace()
	# thân to hơn → giữ khoảng hở giữa mép thân và Foxy như cũ
	attack_range += (total_scale() - 1.0) * body_radius()
	hp = max_hp
	home = global_position
	_wall_stuck_anchor = home
	_patrol_target = home
	_facing = rotation.y
	rotation.y = 0.0
	_target_facing = _facing
	_build_body()
	visual = Node3D.new()
	visual.name = "Visual"
	visual.scale = Vector3.ONE * total_scale()
	add_child(visual)
	body_pivot = Node3D.new()
	body_pivot.name = "Body"
	visual.add_child(body_pivot)
	if not _build_model():
		_build_visual()
	else:
		if infection_look() > 0.0:
			_add_model_crystals()
		if eye_glare > 0.0 and not Engine.is_editor_hint():
			_add_eye_glare()
	_build_fx()
	visual.rotation.y = _facing
	_collect_materials(visual)
	_build_ring()
	_build_bar()
	set_active(start_active)


# ---------- Dựng chung ----------

## Bán kính / chiều cao thân (lớp con ghi đè)
func body_radius() -> float:
	return 0.4

func body_height() -> float:
	return 0.8


## Hệ số to thêm theo loại: tinh anh ×ELITE_SIZE_BOOST, còn lại 1. Boss / quái đặc biệt ghi đè.
func size_boost() -> float:
	return ELITE_SIZE_BOOST if size_class == SizeClass.ELITE else 1.0


## Cỡ theo loại: `size_scale` trong file thông số (`data/enemies/...`) nếu > 0, không thì `visual_scale`.
## Chỉ đọc file (không gán `stats`) để mở màn trong editor không làm bẩn scene.
func base_scale() -> float:
	if _base_scale < 0.0:
		_base_scale = visual_scale
		if use_type_stats:
			var st: EnemyStats = stats
			if st == null:
				var sp := String(get_script().resource_path)
				var path := STATS_DIR + sp.get_base_dir().get_file() + "/" + sp.get_file().get_basename() + ".tres"
				if ResourceLoader.exists(path):
					st = load(path) as EnemyStats
			if st and st.size_scale > 0.0:
				_base_scale = st.size_scale
	return _base_scale


## Tổng hệ số phóng to = `base_scale()` × `size_boost()`.
func total_scale() -> float:
	return base_scale() * size_boost()


## Bán kính / chiều cao thật sau khi phóng to (`total_scale()`) – dùng cho va chạm, thanh máu, dấu "!", tách bầy…
func scaled_radius() -> float:
	return body_radius() * total_scale()

func scaled_height() -> float:
	return body_height() * total_scale()


func _build_body() -> void:
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = scaled_radius()
	cap.height = maxf(scaled_height(), scaled_radius() * 2.0)
	cs.shape = cap
	cs.position.y = cap.height / 2.0
	add_child(cs)
	_hurt_area = HurtArea3D.new()
	_hurt_area.name = "HurtArea3D"
	_hurt_area.collision_layer = 16   # layer 5: SwordHitbox của Foxy quét layer này
	_hurt_area.collision_mask = 0
	_hurt_area.monitoring = false
	var hs := CollisionShape3D.new()
	hs.name = "CollisionShape3D"
	var sph := SphereShape3D.new()
	sph.radius = scaled_radius() + 0.25
	hs.shape = sph
	hs.position.y = scaled_height() * 0.5 + hurt_offset_y()
	_hurt_area.add_child(hs)
	_hurt_area.hurt.connect(_on_hurt)
	add_child(_hurt_area)


## Độ cao thêm của vùng nhận đòn (quái bay ghi đè)
func hurt_offset_y() -> float:
	return 0.0


## Đặt lại độ cao vùng nhận đòn + thanh máu theo `hurt_offset_y()` hiện tại (quái đổi độ cao lúc chạy: bay lên / rơi xuống)
func refresh_hurt_height() -> void:
	if _hurt_area and _hurt_area.get_child_count() > 0:
		(_hurt_area.get_child(0) as Node3D).position.y = scaled_height() * 0.5 + hurt_offset_y()
	if _bar:
		_bar.position.y = scaled_height() + hurt_offset_y() + 0.55


# ---------- Khắc chế vũ khí (12/2026) ----------
# Quái map sau khắc chế vũ khí map trước để người chơi phải dùng vũ khí của map mới:
# Sa mạc khắc Kiếm (cần Quạt), Đầm lầy khắc Kiếm + Quạt (cần Súng), Núi khắc Kiếm + Quạt + Súng (cần Búa).
const W_SWORD := &"Sword"
const W_FAN := &"Fan"
const W_GUN := &"Gun"
const W_HAMMER := &"Hammer"


## Vũ khí Foxy đang cầm (đòn vừa trúng gần như luôn là của vũ khí này; "" nếu không rõ – vd. Foxy sprite cũ)
func player_weapon() -> StringName:
	var p := _find_player() if is_inside_tree() else null
	if p == null:
		return &""
	var w: Variant = p.get("current_weapon")
	return StringName(w) if w != null else &""


## Đòn cận chiến (Kiếm / Quạt / Búa – không phải Súng)
func melee_weapon() -> bool:
	var w := player_weapon()
	return w != W_GUN and w != &""


## Phản đòn: Foxy đứng trong `reach` m (tính từ thân) thì mất `amount` máu – gai / mảnh vỡ bắn ngược lại.
## Hồi 0,7 s để một chuỗi chém chỉ dính 1 lần.
func thorns(amount: int, reach: float, color: Color) -> void:
	if _thorn_cd > 0.0:
		return
	var p := _find_player() if is_inside_tree() else null
	if p == null:
		return
	_player = p
	var d := p.global_position - global_position
	if absf(d.y) > 2.0 or Vector2(d.x, d.z).length() > reach + maxf(total_scale() - 1.0, 0.0) * body_radius():
		return
	_thorn_cd = 0.7
	_burst(color, 8)
	hurt_player(amount)


## Nạp model .glb vào `body_pivot` (nếu có `model_path`). Trả về false nếu không có model → dựng bằng code.
func _build_model() -> bool:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return false
	var ps := load(model_path) as PackedScene
	if ps == null:
		return false
	model = ps.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * model_scale
	model.position = model_offset
	_pose = Node3D.new()
	_pose.name = "Pose"
	body_pivot.add_child(_pose)
	_pose.add_child(model)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		anim = aps[0] as AnimationPlayer
		anim.playback_default_blend_time = 0.12
		if anim.has_animation(&"Idle"):
			anim.play(&"Idle")
	_use_vertex_colors(model)
	if not Engine.is_editor_hint():
		# Lớp phủ màu riêng từng con (material của .glb dùng chung giữa các con cùng loại)
		_tint_mat = ShaderMaterial.new()
		_tint_mat.shader = EnemyBody.SHADER
		_tint_mat.set_shader_parameter("infection", infection_look())
		_tint_mat.set_shader_parameter("seed", randf() * 10.0)
		if EnemyBody.apply(model, _tint_mat, model_path):   # gộp cả thân + lớp phủ thành 1 lần vẽ
			_body_merged = true
			return true
		_tint_mat.shader = TINT_SHADER
		var over: Material = _tint_mat
		if infection_look() > 0.0:
			# nhiễm: nhuộm tối ngả tím trước (nhân màu), rồi cộng gân / viền sáng (next_pass) – bớt vẻ dễ thương
			_dark_mat = ShaderMaterial.new()
			_dark_mat.shader = DARK_SHADER
			_dark_mat.set_shader_parameter("amount", infection_look())
			_dark_mat.next_pass = _tint_mat
			over = _dark_mat
		for m in model.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_overlay = over
	return true


## Model quái (đại tu 11/2026) nướng bóng khe + loang sáng tối vào màu đỉnh (COLOR_0). Trình nhập glTF của
## Godot không tự nhân màu đỉnh vào albedo → bật cờ trên material (dùng chung giữa các con cùng loại – chỉ
## đổi một lần, cùng giá trị cho mọi con nên an toàn). Chạy cả trong editor để nhìn đúng khi dựng màn.
static func _use_vertex_colors(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat and not mat.vertex_color_use_as_albedo:
				mat.vertex_color_use_as_albedo = true


## Hiệu ứng riêng của lớp con không thuộc thân (vệt báo hướng lao…) – dựng cả khi dùng model
func _build_fx() -> void:
	pass


## Lớp con dựng hình vào `body_pivot` bằng add_part()
func _build_visual() -> void:
	add_part(SphereMesh.new(), Color(0.6, 0.4, 0.7), Vector3(0, 0.4, 0), Vector3.ONE * 0.8)


## Thêm một khối hình vào thân. `parent` mặc định là body_pivot.
func add_part(mesh: Mesh, color: Color, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO,
		parent: Node3D = null, emissive := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	(parent if parent else body_pivot).add_child(mi)
	return mi


static func sphere(r := 0.5, segs := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 3)
	return s


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func cone(r: float, h: float, segs := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


## Quái dùng model: cụm 3 tinh thể tím mọc trên lưng (đỉnh khối bao của model, lệch về sau) – dấu hiệu bị nhiễm
func _add_model_crystals() -> void:
	var ab := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := _rel_transform(mi, body_pivot)
		var b := t * mi.get_aabb()
		ab = b if first else ab.merge(b)
		first = false
	if first:
		return
	# mọc ra từ lưng (75% chiều cao, lệch hẳn về sau – model nhìn về +Z), không cắm trên đỉnh đầu như vương miện
	var y := ab.position.y + ab.size.y * 0.72
	var cz := ab.get_center().z - ab.size.z * 0.22
	var cx := ab.get_center().x
	var k := clampf(minf(ab.size.y, ab.size.z) * 0.3, 0.12, 0.36)
	var col := Color(0.42, 0.08, 0.78)
	# 3 tinh thể cùng màu gộp 1 mesh, gốc ở chỗ mọc để lúc thanh tẩy co lại tại chỗ
	var st := SurfaceTool.new()
	for c: Array in [[k * 0.32, k, Vector3.ZERO, Vector3(-0.7, 0, 0)],
			[k * 0.26, k * 0.75, Vector3(-k * 0.3, -k * 0.12, k * 0.25), Vector3(-0.55, 0, 0.5)],
			[k * 0.22, k * 0.6, Vector3(k * 0.3, -k * 0.15, -k * 0.2), Vector3(-0.85, 0, -0.45)]]:
		st.append_from(cone(c[0], c[1], 5), 0, Transform3D(Basis.from_euler(c[3]), c[2]))
	add_part(st.commit(), col, Vector3(cx, y, cz), Vector3.ONE, Vector3.ZERO, null, 1.6).add_to_group("infection")


## Biến đổi của `n` so với `root` (không cần ở trong cây – dựng lúc _ready trước khi tính global)
static func _rel_transform(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## Vật liệu mắt phát sáng trong model (tên vật liệu của script sinh model `chibi_monsters.py`)
const EYE_GLARE_MATS := EnemyBody.EYE_MATS
static var _glare_tex: Texture2D
static var _glare_quad: QuadMesh
static var _glare_mats := {}
static var _mob_cache := -1


func _on_mobile_env() -> bool:
	if _mob_cache < 0:
		var sm := get_tree().root.get_node_or_null(^"SettingsManager") if is_inside_tree() else null
		_mob_cache = 1 if sm != null and bool(sm.call(&"is_mobile")) else 0
	return _mob_cache == 1


## Quầng sáng mắt: mỗi cụm đỉnh của vật liệu mắt (tách trái / phải theo dấu x) → 1 tấm billboard mờ dần ra mép
## đặt trước mắt, gắn BoneAttachment3D của xương "Head" (theo đầu khi chạy clip). Thuộc group "infection"
## → co lại khi thanh tẩy như tinh thể.
func _add_eye_glare() -> void:
	if _on_mobile_env():
		return
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	var bone := sk.find_bone("Head")
	var att: Node3D = sk
	var bone_rest := Transform3D.IDENTITY
	if bone >= 0:
		var ba := BoneAttachment3D.new()
		ba.name = "EyeGlare"
		ba.bone_idx = bone
		sk.add_child(ba)
		att = ba
		bone_rest = sk.get_bone_global_rest(bone)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skeleton.is_empty():
			continue
		var src := EnemyBody.source_mesh(mi)
		for i in src.get_surface_count():
			var mat := src.surface_get_material(i) as BaseMaterial3D
			if mat == null or not EYE_GLARE_MATS.has(mat.resource_name):
				continue
			var to_sk := _rel_transform(mi, sk)
			for box: Array in EnemyBody.eye_boxes(src, i):
				var lo: Vector3 = box[0]
				var hi: Vector3 = box[1]
				var r := maxf((hi - lo).x, (hi - lo).y) * 0.5
				var pos := (lo + hi) * 0.5 + Vector3(0, 0, r * 0.8)   # model nhìn +Z: nhô ra trước mặt mắt
				_make_glare(att, bone_rest.affine_inverse() * (to_sk * pos), r, mat.emission)


func _make_glare(parent: Node3D, pos: Vector3, r: float, col: Color) -> void:
	if _glare_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.55))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_glare_tex = gt
	if _glare_quad == null:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_glare_quad = q
	var ckey := col.to_html(false)
	var m: StandardMaterial3D = _glare_mats.get(ckey)
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = _glare_tex
		m.albedo_color = Color(col.r, col.g, col.b, 0.9)   # trộn thường (không cộng): giữ đúng màu mắt trên nền sáng
		m.disable_receive_shadows = true
		m.disable_fog = true
		_glare_mats[ckey] = m
	var g := MeshInstance3D.new()
	g.name = "Glare"
	g.mesh = _glare_quad
	g.scale = Vector3.ONE * r * 4.2 * eye_glare
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = pos
	g.add_to_group("infection")
	parent.add_child(g)


## Tinh thể tím ngoài hành tinh bám trên lưng (dấu hiệu bị nhiễm, tắt khi thanh tẩy)
func add_crystal(pos: Vector3, size := 0.25, tilt := Vector3.ZERO) -> MeshInstance3D:
	var c := add_part(cone(size * 0.45, size, 5), Color(0.75, 0.25, 1.0), pos, Vector3.ONE, tilt, null, 1.2)
	c.add_to_group("infection")
	return c


func _collect_materials(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override is StandardMaterial3D:
		var m := (n as MeshInstance3D).material_override as StandardMaterial3D
		_materials.append(m)
		_base_colors.append(m.albedo_color)
	for c in n.get_children():
		_collect_materials(c)


static func _get_shared_ring_mesh() -> TorusMesh:
	if _shared_ring_mesh == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.85
		t.outer_radius = 1.0
		t.rings = 24
		t.ring_segments = 4
		_shared_ring_mesh = t
	return _shared_ring_mesh


static func _get_shared_bar_bg_mesh() -> QuadMesh:
	if _shared_bar_bg_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 0.12)
		_shared_bar_bg_mesh = q
	return _shared_bar_bg_mesh


static func _get_shared_unit_quad() -> QuadMesh:
	if _shared_unit_quad == null:
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		_shared_unit_quad = q
	return _shared_unit_quad


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "WarnRing"
	_ring.mesh = _get_shared_ring_mesh()
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1, 0.15, 0.1, RING_ALPHA)
	_ring_mat.no_depth_test = false
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.05
	_ring.scale = Vector3(1, 0.05, 1) * 0.01
	_ring.visible = false
	EnemyFx.add_ring_fill(_ring)
	add_child(_ring)


const BAR_BG := Color(0.1, 0.05, 0.035)


func _build_bar() -> void:
	_bar = Node3D.new()
	_bar.name = "HpBar"
	_bar.position.y = scaled_height() + hurt_offset_y() + 0.55
	add_child(_bar)
	var bg := MeshInstance3D.new()
	bg.name = "Bg"
	bg.mesh = _get_shared_bar_bg_mesh()
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = BAR_BG
	bm.no_depth_test = true
	bm.render_priority = 30
	bg.material_override = bm
	_bar.add_child(bg)
	_bar_fill = MeshInstance3D.new()
	_bar_fill.name = "Fill"
	_bar_fill.mesh = _get_shared_unit_quad()
	_bar_fill.scale = Vector3(0.94, 0.07, 1.0)
	_bar_fill.position.z = 0.002
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = _bar_color()
	_bar_fill_mat = fm
	_bar_bg_mat = bm
	fm.no_depth_test = true
	fm.render_priority = 31
	_bar_fill.material_override = fm
	_bar.add_child(_bar_fill)
	_bar.scale = Vector3.ONE * (1.4 if size_class == SizeClass.ELITE else 1.0)
	_bar.visible = false


func _align_bar_to_camera() -> void:
	if _bar == null or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var s := 1.4 if size_class == SizeClass.ELITE else 1.0
		_bar.global_basis = cam.global_basis.orthonormalized().scaled(Vector3.ONE * s)


func _update_bar() -> void:
	var k := clampf(hp / max_hp, 0.0, 1.0)
	# Quái lớn / tinh anh luôn hiện thanh máu; quái nhỏ chỉ hiện khi đã bị thương
	_bar.visible = state != State.DEAD and active and (size_class >= SizeClass.LARGE or k < 0.999 or shield_hp > 0.0 \
			or _heal_icon_t > 0.0 or (_shows_armor() and state not in [State.IDLE, State.PATROL]))
	_bar_fill.scale = Vector3(0.94 * maxf(k, 0.001), 0.07, 1.0)
	_bar_fill.position = Vector3(-0.47 * (1.0 - k), 0.0, 0.002)
	if _bar.visible:
		_align_bar_to_camera()


## Nhân windup / recover theo `windup_scale` / `recover_scale` (một lần, chỉ lúc chạy)
func _apply_pace() -> void:
	if _pace_applied or Engine.is_editor_hint():
		return
	_pace_applied = true
	var st := type_stats()
	if st:
		max_hp = st.max_hp
		damage = st.damage
		move_speed = st.move_speed
		detect_radius = st.detect_radius
		windup_time = st.real_windup()
		recover_time = st.real_recover()
		attack_cooldown = st.real_cooldown()
		_apply_lock(st.lock_time)
		return
	windup_time = maxf(windup_time * windup_scale, min_windup)
	recover_time = recover_time * recover_scale
	_apply_lock(lock_time)


## Phần NGẮM ngắn nhất (giây): khóa hướng ngay khi vừa gồng thì không kịp nhận ra con nào sắp đánh
const MIN_AIM_TIME := 0.3

func _apply_lock(t: float) -> void:
	if t <= 0.0:
		return
	two_beat = true
	windup_aim_lock = t
	windup_time = maxf(windup_time, t + MIN_AIM_TIME)


const STATS_DIR := "res://data/enemies/"


## File thông số của loại quái này: `stats` gán tay, không thì `data/enemies/<vùng>/<tên script>.tres` – <vùng> là
## thư mục chứa script (forest / desert / swamp / mountain). Null nếu không có hoặc con này tắt `use_type_stats`.
func type_stats() -> EnemyStats:
	if not use_type_stats:
		return null
	if stats:
		return stats
	var sp := String(get_script().resource_path)
	var path := STATS_DIR + sp.get_base_dir().get_file() + "/" + sp.get_file().get_basename() + ".tres"
	if ResourceLoader.exists(path):
		stats = load(path) as EnemyStats
	return stats


# ---------- Báo đòn: dấu "!" và vệt đỏ (lớp con gọi được) ----------

## Độ cao dấu "!" (trên thanh máu)
func alert_height() -> float:
	return scaled_height() + hurt_offset_y() + 0.9


func _ensure_alert() -> void:
	if _alert_sign != null or Engine.is_editor_hint():
		return
	_alert_sign = Label3D.new()
	_alert_sign.name = "AlertSign"
	_alert_sign.text = "!"
	_alert_sign.font_size = 128
	_alert_sign.pixel_size = 0.0055
	_alert_sign.outline_size = 30
	_alert_sign.outline_modulate = Color(0.15, 0.02, 0.0)
	_alert_sign.modulate = ALERT_COLOR
	_alert_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_sign.no_depth_test = true
	_alert_sign.shaded = false
	_alert_sign.double_sided = true
	_alert_sign.render_priority = 40
	_alert_sign.outline_render_priority = 39
	_alert_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_alert_sign.position.y = alert_height()
	_alert_sign.visible = false
	add_child(_alert_sign)
	if two_beat:
		_make_alert_ring()


## Vòng đếm quanh dấu "!" (báo đòn hai nhịp): nét vàng kéo theo chiều kim đồng hồ, khép kín = ra đòn
var _alert_ring_mat: ShaderMaterial

func _make_alert_ring() -> void:
	_alert_ring_mat = ShaderMaterial.new()
	_alert_ring_mat.shader = ALERT_RING_SHADER
	_alert_ring_mat.set_shader_parameter("stroke_color", ALERT_BRIGHT_COLOR)
	_alert_ring_mat.render_priority = 38   # sau dấu "!" (39 / 40)
	var ring := MeshInstance3D.new()
	ring.name = "AlertRing"
	ring.mesh = _get_shared_unit_quad()
	ring.scale = Vector3.ONE * ALERT_RING_SIZE
	ring.material_override = _alert_ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_to_group("no_hit_flash")
	_alert_sign.add_child(ring)


func _alert_base_scale() -> float:
	match size_class:
		SizeClass.LARGE:
			return 1.3
		SizeClass.ELITE:
			return 1.5
	return 1.0


## Vệt đỏ đường thẳng báo đòn (lao / húc / lăn / bắn thẳng) – 12/2026: BỎ ở MỌI quái thường (báo bằng động tác lấy đà
## `_pose_update` + dấu "!" + nháy đỏ), chỉ boss (group "boss") còn vệt. Mọi kiểu báo khác (vòng đỏ chỗ rơi / quanh thân,
## nháy đỏ, dấu "!") giữ nguyên.
func shows_warn_lane() -> bool:
	return is_in_group("boss")


## Tư thế lấy đà lúc gồng (WINDUP) và bung người lúc ra đòn – độ mạnh chung (0 = tắt)
@export var windup_pose := 1.0


## Tư thế lấy đà / bung đòn trên nút `_pose` (quái dùng model): gồng = ngả người ra sau + co thấp + lùi nhẹ, 0,2 s cuối
## run rẩy; ra đòn = chồm tới, vươn dài rồi trả về. Đọc được từ camera top-down mà không cần vẽ gì lên đất.
func _pose_update(delta: float) -> void:
	if _pose == null:
		return
	var rot := Vector3.ZERO
	var sc := Vector3.ONE
	var pos := Vector3.ZERO
	var p := windup_pose
	if p > 0.0 and state == State.WINDUP and two_beat and not _airborne:
		var aim := windup_progress()
		var a := 0.45 * aim * aim * (3.0 - 2.0 * aim)
		if windup_locked():
			# KHÓA: thu mình hẳn xuống trong 0,08 s rồi đứng im phắc – không run, để mắt bắt được khoảnh khắc chốt đòn
			var since := _state_time - (windup_time - windup_aim_lock)
			a = lerpf(a, 1.0, 1.0 - pow(1.0 - clampf(since / 0.08, 0.0, 1.0), 2.0))
		_pose.rotation = Vector3(-0.42 * a * p, 0.0, 0.0)
		_pose.scale = Vector3(1.0 + 0.16 * a * p, 1.0 - 0.26 * a * p, 1.0 + 0.1 * a * p)
		_pose.position = Vector3(0.0, 0.0, -0.32 * a * p)
		return
	if p > 0.0 and state == State.WINDUP and not _airborne:
		var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		rot.x = -0.3 * e * p
		sc = Vector3(1.0 + 0.07 * e * p, 1.0 - 0.12 * e * p, 1.0 + 0.07 * e * p)
		pos.z = -0.18 * e * p
		var left := windup_time - _state_time
		if left < 0.22:
			rot.z = sin(_state_time * 70.0) * 0.05 * p
			pos.x = sin(_state_time * 90.0) * 0.03 * p
		_pose.rotation = rot
		_pose.scale = sc
		_pose.position = pos
		return
	if p > 0.0 and state == State.ATTACK and _state_time < 0.22:
		var r := 1.0 - _state_time / 0.22
		rot.x = 0.26 * r * p
		sc = Vector3(1.0 - 0.05 * r * p, 1.0 + 0.1 * r * p, 1.0 - 0.05 * r * p)
		pos.z = 0.22 * r * p
		_pose.rotation = rot
		_pose.scale = sc
		_pose.position = pos
		return
	if _brace_t > 0.0:
		_brace_t -= delta
		var b := clampf(_brace_t / 0.3, 0.0, 1.0)
		_pose.scale = Vector3(1.0 + 0.12 * b, 1.0 - 0.20 * b, 1.0 + 0.12 * b)
		_pose.position = Vector3(sin(_brace_t * 95.0) * 0.05 * b, 0.0, 0.0)
		_pose.rotation = Vector3(0.0, 0.0, sin(_brace_t * 80.0) * 0.05 * b)
		return
	if _slump and state == State.STUN and size_class != SizeClass.ELITE:
		# đập vào vật: bẹp dí một nhịp rồi gục nghiêng, lắc lư
		var a := _state_time
		var sq := exp(-a * 9.0)
		var s := minf(delta * 16.0, 1.0)
		_pose.scale = _pose.scale.lerp(Vector3(1.06 + 0.3 * sq, 0.86 - 0.36 * sq, 1.06 + 0.3 * sq), s)
		_pose.rotation = _pose.rotation.lerp(Vector3(0.12, 0.0, _slump_side * (0.42 + 0.06 * sin(a * 7.0))), s)
		_pose.position = _pose.position.lerp(Vector3.ZERO, s)
		return
	var t := minf(delta * 12.0, 1.0)
	_pose.rotation = _pose.rotation.lerp(Vector3.ZERO, t)
	_pose.scale = _pose.scale.lerp(Vector3.ONE, t)
	_pose.position = _pose.position.lerp(Vector3.ZERO, t)


## Hiện / cập nhật dấu "!" – `elapsed`: giây từ lúc bắt đầu báo đòn (bật lên), `remaining`: giây còn lại tới
## lúc ra đòn (≤ ALERT_BRIGHT_TIME thì sáng hẳn, to hơn). Lớp cha tự gọi mỗi frame trong WINDUP; lớp con gọi
## thêm khi báo đòn ngoài WINDUP (ví dụ khựng giữa 2 cú vồ của sói) rồi `hide_alert()` lúc ra đòn.
func show_alert(elapsed: float, remaining: float) -> void:
	_ensure_alert()
	if _alert_sign == null:
		return
	_alert_sign.visible = true
	_alert_shown = true
	var base := _alert_base_scale()
	if two_beat:
		_show_alert_ring(elapsed, remaining, base)
		return
	var pop := clampf(elapsed / 0.12, 0.0, 1.0)
	var s := base * pop * 1.25
	var bright := remaining <= ALERT_BRIGHT_TIME
	if bright:
		_alert_sign.modulate = ALERT_BRIGHT_COLOR
		s = base * 1.3
	else:
		_alert_sign.modulate = ALERT_COLOR
		if pop >= 1.0:
			s = base * (1.0 + 0.1 * sin(elapsed * 18.0))
	_alert_sign.scale = Vector3.ONE * maxf(s, 0.01)
	_alert_sign.position.y = alert_height() + (0.08 if bright else 0.0)


## Kiểu hai nhịp (31/12/2026, người dùng chốt): "!" LUÔN vàng, nảy nhẹ lúc khóa hướng; thời gian đọc ở vòng vàng quanh dấu
func _show_alert_ring(elapsed: float, remaining: float, base: float) -> void:
	if _alert_ring_mat == null:
		_make_alert_ring()
	_alert_ring_mat.set_shader_parameter("progress", clampf(elapsed / maxf(elapsed + remaining, 0.01), 0.0, 1.0))
	_alert_sign.modulate = ALERT_BRIGHT_COLOR
	var s := base * 1.15 * clampf(elapsed / 0.12, 0.01, 1.0)
	if remaining <= windup_aim_lock:
		s *= lerpf(1.25, 1.0, clampf((windup_aim_lock - remaining) / 0.14, 0.0, 1.0))
	_alert_sign.scale = Vector3.ONE * s
	_alert_sign.position.y = alert_height() - 0.1 + 0.6 * base   # đáy vòng luôn trên thanh máu, kể cả quái to


func hide_alert() -> void:
	_alert_shown = false
	if _alert_sign:
		_alert_sign.visible = false


## Dấu "!" đang hiện (cho test / HUD)
func is_alert_visible() -> bool:
	return _alert_sign != null and _alert_sign.visible


## Phủ màu lên thân lúc báo đòn – chỉ còn ở kiểu cũ; hai nhịp giữ màu gốc của quái (người dùng chốt 31/12/2026)
func warn_tint(color: Color, amount: float) -> void:
	if not two_beat:
		set_tint(color, amount)


## Thời gian clip Telegraph chạy (lớp con chỉ gồng ở đoạn cuối thì ghi đè)
func telegraph_time() -> float:
	return windup_time


## Tiến độ 0..1 của phần báo đòn cho vòng đỏ / vệt / động tác: hai nhịp thì đầy ngay lúc KHÓA (thấy đủ vùng trúng đòn rồi mới
## né), kiểu cũ thì đầy lúc ra đòn.
func windup_progress() -> float:
	var full := windup_time - windup_aim_lock if two_beat else windup_time
	return clampf(_state_time / maxf(full, 0.01), 0.0, 1.0)


## Đang trong `windup_aim_lock` giây cuối của báo đòn (đã khóa hướng)
func windup_locked() -> bool:
	return state == State.WINDUP and _state_time >= windup_time - windup_aim_lock


## Vệt đỏ trên đất phía trước quái (con của `visual` nên xoay theo hướng nhìn): dài `length` m tính từ `start` m
## trước tâm, rộng `width` m. `grow` 0..1: phần vệt đã hiện (dài dần khi gồng); `locked`: sáng hẳn.
## Dùng cho đòn lao / húc / mổ / bắn thẳng: gọi mỗi frame trong `_windup_update`; tự ẩn khi rời WINDUP
## (hoặc gọi `hide_lane()`).
func show_lane(length: float, width: float, grow := 1.0, locked := false, start := 0.0) -> void:
	if not shows_warn_lane():
		hide_lane()
		return
	if Engine.is_editor_hint() or visual == null:
		return
	if _warn_lane == null:
		_warn_lane = MeshInstance3D.new()
		_warn_lane.name = "WarnLane"
		_warn_lane.mesh = box(Vector3(1.0, 0.02, 1.0))
		_warn_lane_mat = StandardMaterial3D.new()
		_warn_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warn_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warn_lane_mat.albedo_color = Color(LANE_COLOR.r, LANE_COLOR.g, LANE_COLOR.b, 0.35)
		_warn_lane.material_override = _warn_lane_mat
		_warn_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(_warn_lane)
	var l := maxf(length * clampf(grow, 0.05, 1.0), 0.05)
	_warn_lane.visible = true
	_warn_lane.scale = Vector3(maxf(width, 0.05), 1.0, l)
	_warn_lane.position = Vector3(0, 0.06, start + l * 0.5)
	_warn_lane_mat.albedo_color.a = 0.7 if locked else 0.3 + 0.12 * sin(_state_time * 30.0)


func hide_lane() -> void:
	if _warn_lane:
		_warn_lane.visible = false


## Vòng đỏ rời trên đất (top_level, lớp con tự đặt global_position / scale) – cho đòn có nhiều điểm rơi
## (phun quạt…). Tạo ẩn sẵn, dùng chung material với `_ring`.
func make_ground_ring(radius := 1.0) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.name = "GroundRing"
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	r.mesh = t
	r.material_override = _ring_mat
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.top_level = true
	r.scale = Vector3(radius, 0.05, radius)
	r.visible = false
	EnemyFx.add_ring_fill(r)
	add_child(r)
	return r


## Còn đang chờ hồi đòn sau lượt đánh trước → chưa được báo đòn
func attack_on_cooldown() -> bool:
	return _attack_cd > 0.0


# ---------- Kích hoạt ----------

func set_active(on: bool) -> void:
	active = on
	visible = on
	set_physics_process(on)
	collision_layer = 4 if on else 0
	_hurt_area.collision_layer = 16 if on else 0
	if not on:
		_release_token()
		state = State.IDLE
		if _ring:
			_ring.visible = false
		hide_alert()
		hide_lane()
	_update_bar()


## Hiện ra kèm hiệu ứng (đợt quái đấu trường, quái ban đêm)
func spawn_in() -> void:
	set_active(true)
	visual.scale = Vector3.ONE * 0.05
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(visual, "scale", Vector3.ONE * total_scale(), 0.45)
	_burst(Color(0.75, 0.3, 1.0), 10)


func is_dead() -> bool:
	return state == State.DEAD


# ---------- Vòng xử lý ----------

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	# Ngủ khi Foxy ở xa (kiểm tra ~2,5 lần / giây cho nhẹ)
	_sleep_check -= delta
	if _sleep_check <= 0.0:
		_sleep_check = randf_range(0.3, 0.5)
		_asleep = false
		if sleep_distance > 0.0 and (state == State.IDLE or state == State.PATROL):
			var p := _find_player()
			_asleep = p != null and global_position.distance_squared_to(p.global_position) > sleep_distance * sleep_distance
	# Ngủ: dừng hẳn AnimationPlayer (không tính khung xương), bỏ qua AI + va chạm
	if anim and anim.active == _asleep:
		anim.active = not _asleep
	if _asleep:
		return
	_hold_player_outside(delta)
	if _freeze > 0.0:
		_freeze -= delta
		return
	if endless_slow_timer > 0.0:
		endless_slow_timer -= delta
		if endless_slow_timer <= 0.0:
			endless_slow_mult = 1.0
	_state_time += delta
	if _attack_cd > 0.0:
		_attack_cd -= delta
	if _thorn_cd > 0.0:
		_thorn_cd -= delta
	if _guard_t > 0.0:
		_guard_t -= delta
	if _steady_t > 0.0:
		_steady_t = maxf(_steady_t - delta, 0.0)
	if _respawn_cd > 0.0:
		_respawn_cd = maxf(_respawn_cd - delta, 0.0)
	if global_position.y < home.y - 12.0 or global_position.y < -60.0:
		respawn_to_home(&"deadzone")
	_player = _find_player()
	_flash_update(delta)
	if _stagger > 0.0:
		_stagger -= delta
	if _reveal_t > 0.0:
		_reveal_t -= delta
	_weak_point_update()
	_status_update(delta)

	var want := Vector3.ZERO
	match state:
		State.IDLE, State.PATROL:
			want = _do_patrol(delta)
		State.CHASE:
			want = _do_chase(delta)
		State.WINDUP:
			want = Vector3.ZERO
			_windup_update(delta)
			if two_beat and windup_locked() and body_pivot:
				body_pivot.position.x = 0.0   # đã khóa thì đứng im, không rung nữa
			show_alert(_state_time, windup_time - _state_time)
			if _state_time >= windup_time:
				_set_state(State.ATTACK)
				_attack_start()
		State.ATTACK:
			want = _attack_update(delta)
		State.RECOVER:
			want = Vector3.ZERO
			if _state_time >= recover_time:
				_release_token()
				_set_state(State.CHASE if _player_in_range(detect_radius * 1.5) else State.RETURN)
		State.STUN:
			want = Vector3.ZERO
			_react_air_update(delta)
			_stun_update(delta)
			if not _airborne and _lift_t <= 0.0 and _state_time >= _stun_total():
				_release_token()
				_set_state(State.CHASE)
		State.RETURN:
			want = _do_return(delta)

	_last_want_sq = Vector2(want.x, want.z).length_squared()
	_move(want, delta)
	_check_stuck_and_hazards(delta)
	_update_facing(delta)
	if model:
		_anim_update(delta, Vector2(velocity.x, velocity.z).length())
		_pose_update(delta)
	else:
		_animate(delta, Vector2(velocity.x, velocity.z).length())


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_ring.visible = false
	if s != State.WINDUP:
		if _alert_shown:
			hide_alert()
		hide_lane()
	# Hết một lượt đánh (hồi chiêu / choáng xong) → chờ hồi đòn mới được báo đòn tiếp
	if (state == State.RECOVER or state == State.STUN) and s != state:
		_attack_cd = attack_cooldown
	if state == State.STUN and s != State.STUN and s != State.DEAD and _dazed:
		_steady_begin()
	elif s == State.DEAD and _steady_t > 0.0:
		_steady_t = 0.0
	elif state == State.ATTACK and s != State.ATTACK and _steady_t > 0.0:
		_steady_t = minf(_steady_t, 0.3)       # đánh xong một đòn là lại choáng được
	# choáng → vòng sao quay trên đầu (thay dòng chữ "… – choáng!"); quái tự có sao riêng (Lợn rừng: _stars) thì thôi
	if s == State.STUN and state != State.STUN and not ("_stars" in self) and not _no_stars_once:
		StunStars.attach(self, alert_height() - 0.35)
	_dazed = s == State.STUN and (_dazed or not _no_stars_once)
	_no_stars_once = false
	_role_on_state(s)
	if s != State.STUN:
		_slump = false
		_stun_len = -1.0
		if _airborne or _lift_t > 0.0:
			_airborne = false
			_lift_t = 0.0
			if body_pivot:
				body_pivot.rotation.x = 0.0
	state = s
	_state_time = 0.0


func _move(want: Vector3, delta: float) -> void:
	if _lift_t > 0.0:
		# lốc Quạt nhấc bổng: lơ lửng ở độ cao cố định trên chỗ bị nhấc
		var lift_h := 1.7 if size_class == SizeClass.SMALL else 1.1
		velocity.y = clampf((_lift_ground + lift_h - global_position.y) * 6.0, -6.0, 6.0)
	elif uses_gravity() or _airborne:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif velocity.y < 0.0:
			velocity.y = 0.0
	if knockback_immune and weapon_reactions == false:
		_knock = Vector3.ZERO
	var knock_speed := Vector2(_knock.x, _knock.z).length()
	if _knock.length_squared() > 0.01:
		velocity.x = _knock.x
		velocity.z = _knock.z
		_knock = _knock.move_toward(Vector3.ZERO, _knock_decay * delta)
		if _knock.length_squared() <= 0.01:
			_knock_decay = 30.0
	elif state != State.ATTACK or not attack_controls_velocity():
		var h := want * (_buff_mult if _buff_t > 0.0 else 1.0)
		if h.length_squared() > 0.0001 and not _ground_ahead(h.normalized()):
			h = Vector3.ZERO
		var cur := Vector3(velocity.x, 0, velocity.z).move_toward(h, 30.0 * delta)
		velocity.x = cur.x
		velocity.z = cur.z
		if h.length_squared() > 0.01:
			face(h)
	if separation_strength > 0.0:
		_apply_separation()
	_stop_at_player()
	# Đang bị làm chậm (Endless): chỉ thu nhỏ quãng đi khung này, giữ vận tốc gốc cho khung sau (không dồn hệ số)
	var slowed := endless_slow_timer > 0.0 and endless_slow_mult < 1.0 and _knock.length_squared() <= 0.01
	if slowed:
		velocity.x *= endless_slow_mult
		velocity.z *= endless_slow_mult
	if _can_rest():
		_rest_skips += 1
	else:
		_rest_skips = 0
		move_and_slide()
	if slowed:
		velocity.x /= endless_slow_mult
		velocity.z /= endless_slow_mult
	if _slam_t > 0.0 or _airborne:
		_check_hazards()
	if _slam_t > 0.0:
		_slam_t -= delta
		if knock_speed > 3.5:
			_check_wall_slam(knock_speed)


## Số bước liền nhau được bỏ qua va chạm khi đứng yên (sau đó chạy 1 bước thật để còn rơi nếu sàn dưới chân mất)
const REST_SKIP_MAX := 4
var _rest_skips := 0


## Đứng yên hẳn trên đất (gồng đòn, hồi chiêu, choáng, chờ lượt): move_and_slide không đổi gì nhưng là phần đắt nhất của
## mỗi con quái (12/2026, đo trên điện thoại ~1 ms / con / bước).
func _can_rest() -> bool:
	return _rest_skips < REST_SKIP_MAX and state != State.ATTACK and not _airborne and _lift_t <= 0.0 and _slam_t <= 0.0 \
		and uses_gravity() and is_on_floor() and velocity.length_squared() < 0.0004 \
		and get_platform_velocity().length_squared() < 0.0001


## Bị vũ khí đẩy / hất văng vào bẫy môi trường (EnemyHazard, group "enemy_hazard") → bẫy tự trừ máu + choáng
func _check_hazards() -> void:
	if not weapon_reactions or state == State.DEAD:
		return
	for h in get_tree().get_nodes_in_group("enemy_hazard"):
		if h.has_method("touch_enemy"):
			h.call("touch_enemy", self)


## Làm chậm `duration` giây, tốc độ còn `mult` (Foxy3D.apply_enemy_slow gọi). No-op ở Cốt truyện.
func apply_slow(duration: float, mult: float) -> void:
	if duration <= 0.0 or not _endless_active():
		return
	var m := clampf(mult, 0.1, 1.0)
	endless_slow_mult = minf(endless_slow_mult, m) if endless_slow_timer > 0.0 else m
	endless_slow_timer = maxf(endless_slow_timer, duration)


## Run Endless đang chạy? Tra autoload qua cây (không dùng định danh toàn cục – script này chạy được với --script).
func _endless_active() -> bool:
	if not is_inside_tree():
		return false
	var erm := get_tree().root.get_node_or_null("EndlessRunManager")
	return erm != null and bool(erm.get("is_active"))


static var _sep_frame := -1
static var _sep_list: Array[ForestEnemy] = []
static var _sep_r := PackedFloat32Array()   # bán kính thân của từng con trong `_sep_list`
static var _sep_r_max := 0.0


## Làm mới danh sách quái đang hoạt động + thức mỗi bước vật lý (dùng chung cho tách thân & tìm đồng đội).
func _ensure_sep_list() -> void:
	var fr := Engine.get_physics_frames()
	if fr != _sep_frame:
		# lập 1 lần mỗi bước, chỉ quái đang hoạt động và thức (map có ~40 con, đa số ngủ ở xa)
		_sep_frame = fr
		_sep_list.clear()
		_sep_r.clear()
		_sep_r_max = 0.0
		for o: Node in get_tree().get_nodes_in_group("enemy"):
			var f := o as ForestEnemy
			if f == null or not f.active or f._asleep or f.state == State.DEAD:
				continue
			var fr_r := f.scaled_radius()
			_sep_list.append(f)
			_sep_r.append(fr_r)
			_sep_r_max = maxf(_sep_r_max, fr_r)


## Tách khỏi quái khác đang đứng chồng lên nhau (quái không va chạm nhau – tránh kẹt đội hình nhưng không để dính
## làm một): bỏ phần vận tốc đi vào con kia + đẩy ra, mạnh dần khi càng chồng sâu; quái khác tầng (bay / dưới vực) bỏ qua.
func _apply_separation() -> void:
	_ensure_sep_list()
	var push := Vector3.ZERO
	var v := Vector3(velocity.x, 0, velocity.z)
	var pos := global_position
	var my_r := scaled_radius() + 0.3
	var far2 := (my_r + _sep_r_max) * (my_r + _sep_r_max)
	for i in _sep_list.size():
		var e: ForestEnemy = _sep_list[i] if is_instance_valid(_sep_list[i]) else null
		if e == null or e == self:
			continue
		var dv := pos - e.global_position
		if absf(dv.y) > 1.5:
			continue
		dv.y = 0.0
		var l2 := dv.length_squared()
		if l2 >= far2 or not e.active or e.state == State.DEAD:
			continue
		var r := my_r + _sep_r[i]
		var l := sqrt(l2)
		if l >= r:
			continue
		if l < 0.01:
			dv = Vector3(cos(get_instance_id() % 628 * 0.01), 0, sin(get_instance_id() % 628 * 0.01))
			l = 0.01
		var n := dv / l
		var into := v.dot(n)
		if into < 0.0:
			v -= n * into
		push += n * sqrt((r - l) / r)
	v += push * separation_strength
	velocity.x = v.x
	velocity.z = v.z


## Bán kính thân Foxy (m) và tốc độ tối đa đẩy Foxy ra khỏi thân quái (m/s)
const PLAYER_RADIUS := 0.45
const PLAYER_PUSH_SPEED := 14.0


## Foxy có đang chạm thân quái không (tính thêm `margin` m)
func touching_player(margin := 0.0) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var d := _player.global_position - global_position
	return d.y < scaled_height() and d.y > -1.9 		and Vector2(d.x, d.z).length() < scaled_radius() + PLAYER_RADIUS + margin


## Giống boss Pharaoh: quái không va chạm với Foxy (nếu có thì Foxy lấn vào là quái bị hất lùi), thay vào đó Foxy bị
## giữ ở ngoài thân. Đang lướt / chiêu cuối thì cho xuyên qua (né đòn, thoát khi bị vây) rồi trượt ra mép.
func _hold_player_outside(delta: float) -> void:
	_player = _find_player()
	if _player == null:
		return
	if _player != _ignored_player and _player is PhysicsBody3D:
		add_collision_exception_with(_player)
		_ignored_player = _player
	# Chui dưới đất / lặn (không đánh trúng được) thì cũng không chắn
	if not solid_to_player or not uses_gravity() or not active or _hurt_area.collision_layer == 0 or is_ambush_hidden() or not touching_player():
		return
	if not (_player is CharacterBody3D) or _player_passes_through():
		return
	var d := _player.global_position - global_position
	d.y = 0.0
	var l := d.length()
	var n := d / l if l > 0.01 else forward()
	var depth := scaled_radius() + PLAYER_RADIUS - l
	var body := _player as CharacterBody3D
	# Đẩy bằng move_and_collide để không ép Foxy xuyên vách; gặp dốc thì trượt theo mặt dốc
	var hit := body.move_and_collide(n * minf(depth, PLAYER_PUSH_SPEED * delta))
	if hit:
		body.move_and_collide(hit.get_remainder().slide(hit.get_normal()))


func _player_passes_through() -> bool:
	if bool(_player.get("cinematic_lock")):
		return true
	var f: Variant = _player.get("fsm")
	if f == null or f.current_state == null:
		return false
	return String(f.current_state.name).to_lower() in ["dash", "attack_dash", "ultimate", "dead"]


## Quái không lấn vào Foxy: bỏ phần vận tốc hướng vào người khi đã chạm (thay cho va chạm vật lý)
func _stop_at_player() -> void:
	if not solid_to_player or not uses_gravity() or is_ambush_hidden() or not touching_player():
		return
	var n := global_position - _player.global_position
	n.y = 0.0
	if n.length_squared() < 0.0001:
		return
	n = n.normalized()
	var into := velocity.x * n.x + velocity.z * n.z
	if into < 0.0:
		velocity.x -= n.x * into
		velocity.z -= n.z * into


## Quái đi bộ có trọng lực; quái bay ghi đè = false
func uses_gravity() -> bool:
	return true


## Trong lúc ATTACK, lớp con tự đặt velocity (lao, nhảy) thay vì đi theo `want`
func attack_controls_velocity() -> bool:
	return true


## Không bước ra mép vực
func _ground_ahead(dir: Vector3) -> bool:
	if not uses_gravity():
		return true
	var now := Time.get_ticks_msec() * 0.001
	if now < _ground_t and dir.dot(_ground_dir) > 0.92 and global_position.distance_squared_to(_ground_pos) < 0.1225:
		return _ground_ok
	var from := global_position + dir * (scaled_radius() + 0.5) + Vector3.UP * 0.5
	if _ground_ray == null:
		_ground_ray = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.6, 1)
	else:
		_ground_ray.from = from
		_ground_ray.to = from + Vector3.DOWN * 2.6
	_ground_ok = not get_world_3d().direct_space_state.intersect_ray(_ground_ray).is_empty()
	_ground_dir = dir
	_ground_pos = global_position
	_ground_t = now + 0.10
	return _ground_ok


func face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		_target_facing = atan2(dir.x, dir.z)


func _update_facing(delta: float) -> void:
	_facing = rotate_toward(_facing, _target_facing, turn_speed * delta)
	visual.rotation.y = _facing


func forward() -> Vector3:
	return Vector3(sin(_facing), 0, cos(_facing))


# ---------- Tuần tra / đuổi / về nhà ----------

func _do_patrol(_delta: float) -> Vector3:
	if _player_in_range(detect_radius) and _player_reachable():
		_set_state(State.CHASE)
		_on_detect()
		return Vector3.ZERO
	if patrol_radius <= 0.0:
		return Vector3.ZERO
	if state == State.IDLE:
		if _state_time > _rng.randf_range(1.0, 2.5):
			var a := _rng.randf() * TAU
			_patrol_target = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.5, patrol_radius)
			_set_state(State.PATROL)
		return Vector3.ZERO
	var to := _patrol_target - global_position
	to.y = 0.0
	if to.length() < 0.4 or _state_time > 4.0:
		_set_state(State.IDLE)
		return Vector3.ZERO
	return to.normalized() * move_speed * 0.45


func _do_chase(delta: float) -> Vector3:
	if _player == null:
		_set_state(State.RETURN)
		return Vector3.ZERO
	var from_home := _player.global_position - home
	from_home.y = 0.0
	if from_home.length() > leash_radius or not _player_reachable():
		_away_time += delta
		if _away_time > leash_time:
			_away_time = 0.0
			_set_state(State.RETURN)
			return Vector3.ZERO
	else:
		_away_time = 0.0
	var to := _to_player()
	var dist := to.length()
	face(to)
	match role:
		Role.PACK:
			return _kit_pack(to, dist)
		Role.SKIRMISH:
			return _kit_skirmish(to, dist)
		Role.RANGED:
			return _kit_ranged(to, dist, delta)
		Role.GUARD:
			return _kit_guard(to, dist)
		Role.SUPPORT:
			return _kit_support(to, dist)
	if dist <= attack_range and not attack_on_cooldown() and _can_start_attack():
		if _take_token():
			_set_state(State.WINDUP)
			_windup_start()
			return Vector3.ZERO
	# Không có lượt đánh: đứng vây quanh ở khoảng cách an toàn
	var keep := attack_range * 0.9 if _has_token or _attackers.size() < MAX_ATTACKERS else attack_range + 1.8
	var dir := to.normalized()
	var v := Vector3.ZERO
	if dist > keep:
		v = dir * move_speed
	elif dist < keep - 0.6:
		v = -dir * move_speed * 0.5
	else:
		v = dir.cross(Vector3.UP) * move_speed * 0.35 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	return v + _separation() * move_speed * 0.6


func _do_return(_delta: float) -> Vector3:
	var to := home - global_position
	to.y = 0.0
	if _player_in_range(detect_radius * 0.8) and _player_reachable() and (_player.global_position - home).length() < leash_radius:
		_set_state(State.CHASE)
		return Vector3.ZERO
	if to.length() < 0.5:
		hp = max_hp
		_update_bar()
		_set_state(State.IDLE)
		return Vector3.ZERO
	return to.normalized() * move_speed


func _separation() -> Vector3:
	_ensure_sep_list()
	var push := Vector3.ZERO
	var pos := global_position
	for fe in _sep_list:
		if not is_instance_valid(fe) or fe == self or not fe.active or fe.state == State.DEAD:
			continue
		var d: Vector3 = pos - fe.global_position
		d.y = 0.0
		var l2 := d.length_squared()
		if l2 < 1.96 and l2 > 0.000001:
			var l := sqrt(l2)
			push += d / l * (1.4 - l)
	return push


## Lớp con có thể chặn tấn công (ví dụ: chỉ lao khi đủ xa)
func _can_start_attack() -> bool:
	return true


func _on_detect() -> void:
	play_once(&"Alert", 0.35)


# ---------- Báo đòn / đánh (lớp con ghi đè) ----------

func _windup_start() -> void:
	_ring.visible = true
	_ring.scale = Vector3(0.2, 0.05, 0.2)
	_ring_mat.albedo_color.a = RING_ALPHA


func _windup_update(_delta: float) -> void:
	var r := attack_range * 0.9 * windup_progress() + 0.2
	_ring.scale = Vector3(r, 0.05, r)
	warn_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	if windup_locked():
		_target_facing = _facing   # khóa hướng: không quay theo Foxy nữa
	elif _player:
		face(_to_player())


func _attack_start() -> void:
	_ring.visible = false
	set_tint(Color.WHITE, 0.0)


## Trả về vận tốc mong muốn (nếu attack_controls_velocity() == false). Hết đòn thì gọi end_attack().
func _attack_update(_delta: float) -> Vector3:
	end_attack()
	return Vector3.ZERO


func end_attack() -> void:
	_set_state(State.RECOVER)


func stun_duration() -> float:
	return 2.0


func _stun_update(_delta: float) -> void:
	if model:
		return   # model có clip Stun (sao choáng)
	body_pivot.rotation.z = sin(_state_time * 12.0) * 0.15


## Gây sát thương cho Foxy nếu ở trong `reach` m tính từ `from` (mặc định thân quái)
func try_hit_player(reach: float, dmg := -1, from := Vector3.INF) -> bool:
	if _player == null:
		return false
	var o := global_position if from == Vector3.INF else from
	if from == Vector3.INF:
		# thân to hơn → tầm với tính từ tâm cũng dài ra (như attack_range)
		reach += maxf(total_scale() - 1.0, 0.0) * body_radius()
	var d := _player.global_position - o
	if absf(d.y) > 1.8:
		return false
	d.y = 0.0
	if d.length() > reach:
		return false
	hurt_player(damage if dmg < 0 else dmg)
	return true


## Đòn của con này có đẩy lùi + làm khựng Foxy không: chỉ quái lớn, tinh anh, miniboss, boss. Quái nhỏ / vừa đánh "đòn nhẹ" (PlayerHealth.light_next)
func knocks_player() -> bool:
	return size_class >= SizeClass.LARGE or is_in_group("boss") or is_in_group("miniboss")


func hurt_player(amount: int) -> void:
	if _player == null:
		return
	var ha := _player.get_node_or_null("HurtArea3D")
	if ha == null:
		ha = _player.get_node_or_null("Direction/HurtArea3D")
	var dir := _player.global_position - global_position
	dir.y = 0.0
	var h := _player.get_node_or_null("Health")
	var light := not knocks_player() and h != null and "light_next" in h
	if light:
		h.set("light_next", true)
	if ha and ha.has_method("take_damage"):
		ha.take_damage(dir.normalized() if dir.length() > 0.01 else forward(), float(amount))
	elif h:
		h.damage(amount, global_position)
	if light:
		h.set("light_next", false)


# ---------- Nhận đòn ----------

func _on_hurt(direction: Vector3, amount: float) -> void:
	take_hit(amount, direction)


## Hệ số sát thương theo hướng đòn (giáp phía trước của bọ giáp ghi đè)
func damage_multiplier(_hit_dir: Vector3) -> float:
	return 1.0


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	var base_mult := damage_multiplier(hit_dir)
	var bonus := _mechanic_bonus()
	var mult := base_mult * bonus if base_mult <= 1.0 else maxf(base_mult, bonus)
	var weak := _weak_point_struck()
	if weak:
		mult = maxf(mult, 1.0) * weak_point_mult
		_weak_point_fx()
		_on_weak_point_hit()
	var dmg := amount * mult
	# khiên (Sứa Khiên): đỡ sát thương trước máu; khiên còn thì không bị đẩy / ngắt
	var absorbed := 0.0
	if shield_hp > 0.0 and dmg > 0.0:
		if dmg < shield_hp:
			shield_hp -= dmg
			absorbed = dmg
			dmg = 0.0
			_shield_hit_fx()
		else:
			absorbed = shield_hp
			dmg -= shield_hp
			shield_hp = 0.0
			_shield_broken()
	hp -= dmg
	_update_bar()
	var blocked := base_mult < 0.99 and not weak
	_damage_number(dmg, absorbed, blocked, weak, bonus > 1.01)
	if blocked:
		_bar_pulse(Color(0.6, 0.7, 0.85))
	var heavy := mult >= 0.99 and absorbed <= 0.0
	flash(Color.WHITE if heavy else Color(0.6, 0.8, 1.0), 0.12)
	_freeze = 0.07 if heavy else 0.04
	shake_camera(0.12 if heavy else 0.06)
	_burst(Color(1.0, 0.95, 0.8) if heavy else Color(0.7, 0.85, 1.0), 6 if heavy else 4)
	if hp <= 0.0:
		_die(hit_dir)
		return
	if not knockback_immune and heavy and shield_hp <= 0.0 and not (is_braced() and _hit_weapon() == &"Fan"):
		var d := hit_dir
		d.y = 0.0
		if d.length_squared() > 0.0001:
			_knock = d.normalized() * knockback_strength * float(HIT_KNOCK_BY_WEAPON.get(_hit_weapon(), 1.0))
	# đòn nặng ngắt báo đòn của quái nhỏ – trừ đạn Súng (12/2026: Súng bắn nhanh + xa, không được ngắt đòn).
	# Quái hỗ trợ KHÔNG bị ngắt (muốn dừng hỗ trợ phải hạ nó).
	if interruptible and heavy and _can_interrupt() and role != Role.SUPPORT and (state == State.WINDUP or state == State.ATTACK) and size_class == SizeClass.SMALL \
			and _hit_weapon() != &"Gun":
		_guard_t = interrupt_guard
		_release_token()
		_set_state(State.RECOVER)
		_state_time = recover_time * 0.4
	elif weak and state == State.WINDUP and _weak_point_interrupts():
		# trúng điểm yếu lúc đang báo đòn (vd. mũ Nấm Hồi đang phồng) → ngắt
		_release_token()
		_set_state(State.RECOVER)
		_state_time = recover_time * 0.4
	if state in [State.IDLE, State.PATROL, State.RETURN]:
		_set_state(State.CHASE)
	if state not in [State.WINDUP, State.ATTACK, State.STUN]:
		play_once(&"Hurt", 0.3)
	_on_hit_reaction(heavy)


## Lớp con: trúng điểm yếu
func _on_weak_point_hit() -> void:
	pass


## Trúng điểm yếu lúc đang báo đòn thì ngắt đòn (lớp con bật)
func _weak_point_interrupts() -> bool:
	return false


func _on_hit_reaction(_heavy: bool) -> void:
	pass


## Sát thương từ bẫy môi trường (gai ngày đêm…): trừ máu như trúng đòn rồi choáng `stun_duration()` giây
func trap_hit(amount: float, from_pos: Vector3) -> void:
	if state == State.DEAD or not active:
		return
	var d := global_position - from_pos
	d.y = 0.0
	take_hit(amount, d)
	if state != State.DEAD:
		_release_token()
		_set_state(State.STUN)


# ------------------------------------------------------------------ phản ứng vũ khí (12/2026)
## Foxy3D.apply_enemy_displacement gọi thay cho việc tự gán vận tốc. `kind`:
##   fan_push   – gió / nhát Quạt: đẩy lùi theo cỡ quái (quái bay bị thổi rơi), ngắt đòn quái nhỏ / vừa,
##                bị đẩy đập vào vách / cây / quái khác → mất máu + choáng
##   fan_pull   – lốc Quạt (E): quái nhỏ / vừa bị nhấc bổng giữa lốc (không đánh được), lốc tan → rơi bịch, choáng
##   hammer     – nhát Búa thường: quái nhỏ bị hất tung, quái vừa bị ngắt đòn + đẩy
##   hammer_launch / hammer_slam – sóng chấn / đập tích lực / tường đá trồi: hất tung quái nhỏ + vừa (lớn: choáng)
##   gun        – đạn Súng cường hóa đẩy nhẹ (Súng KHÔNG ngắt đòn – 12/2026)
##   launch     – hất lên (Kiếm hất / chiêu khác)
## Tinh anh không bị xô đẩy (bỏ thanh phá thế 12/2026): chỉ sóng chấn / đập tích lực của Búa làm khựng lúc đang báo đòn.
## Lời giải riêng từng tinh anh nằm trong lớp con.
## Trả về true = đã xử lý (Foxy không gán vận tốc kiểu cũ nữa).
func weapon_react(kind: StringName, vel: Vector3, stun_hint := 0.0) -> bool:
	if not weapon_reactions:
		return false
	if state == State.DEAD or not active:
		return true
	if shield_hp > 0.0:
		if _react_first(kind):
			_shield_shimmer()
			if _shield_block_t <= 0.0:
				_shield_block_t = 1.2
				float_text("KHIÊN ĐỠ!", SUPPORT_FX.SHIELD, global_position + Vector3.UP * (scaled_height() + 0.7))
		return true
	var vh := Vector3(vel.x, 0.0, vel.z)
	var first := _react_first(kind)
	if kind == &"fan_push" and is_braced():
		if first:
			_brace_fx(vh.normalized())
		return true
	if is_steady() and not (kind == &"fan_push" and _pushed_into_pit(vh)):
		# đứng vững: ghì lại, chỉ xê dịch nhẹ, không văng vào vật, không bị nhấc / hất tung
		_knock = vh * steady_push * (_push_factor() if kind != &"fan_pull" else 0.4)
		_knock_decay = 26.0
		_slam_t = 0.0
		if first:
			_brace_fx(vh.normalized())
		return true
	if kind in [&"hammer", &"hammer_launch", &"hammer_slam", &"launch"] and _juggle_over():
		if first and not _airborne:
			_brace_fx(vh.normalized())
		return true
	if size_class == SizeClass.ELITE:
		if first and kind in [&"hammer_launch", &"hammer_slam"] and state == State.WINDUP:
			flash(Color(1.0, 0.9, 0.5), 0.15)
			_react_stun(0.5, false)
		return true
	var push := _push_factor()
	if kind == &"fan_push":
		vh *= fan_push_scale
	match kind:
		&"fan_push":
			if not uses_gravity() and not knockback_immune:
				# quái bay bị gió thổi rơi xuống đất
				_knock_push(vh * push, 20.0)
				if first:
					_launch(maxf(vel.y, 2.0), 0.0)
				return true
			# Quạt đẩy mạnh (12/2026: 17 m/s, tắt 20 m/s² → quái nhỏ văng ~7 m, quái vừa ~4 m)
			_knock_push(vh * push, 20.0)
			if first:
				_interrupt(0.5)
			if push > 0.0 and vel.y > 0.5 and size_class == SizeClass.SMALL:
				velocity.y = maxf(velocity.y, vel.y)
		&"fan_pull":
			if knockback_immune or size_class == SizeClass.LARGE:
				_knock_push(vh * 0.25 * (0.0 if knockback_immune else 1.0), 30.0)
				return true
			if _lift_t <= 0.0:
				_lift_start()
			_lift_t = 0.35
			_knock = vh
			_knock_decay = 30.0
		&"hammer":
			_knock_push(vh * push, 22.0)
			if first:
				if size_class == SizeClass.SMALL and not knockback_immune:
					_launch(7.0, 0.0)
					_land_mult = hammer_land_mult
				else:
					_interrupt(0.55)
		&"hammer_launch", &"hammer_slam":
			if size_class == SizeClass.LARGE or knockback_immune:
				if first and not _armored():
					_react_stun(maxf(stun_hint, 1.2))
				elif first:
					_interrupt(0.4)
				return true
			_knock_push(vh * push * 0.6, 22.0)
			if first or not _airborne:
				_launch(clampf(vel.y, 7.5, 11.0), stun_hint)
				_land_mult = hammer_land_mult
		&"gun":
			_knock_push(vh * push * 0.7, 22.0)
		&"launch":
			if size_class == SizeClass.SMALL and not knockback_immune:
				_launch(clampf(vel.y, 5.0, 9.0), 0.0)
			elif first:
				_interrupt(0.45)
		_:
			_knock_push(vh * push, 30.0)
			if push > 0.0 and vel.y > 0.5:
				velocity.y = maxf(velocity.y, vel.y * push)
	return true


## Búa đập tích lực gọi thêm sau `weapon_react` (Foxy3D.hammer_knockup_slam)
func apply_stun(duration: float, _knockdown := false) -> void:
	if not weapon_reactions or state == State.DEAD or duration <= 0.0:
		return
	if size_class == SizeClass.ELITE or is_steady() or _juggle_over():
		return
	if _airborne:
		_land_bonus = maxf(_land_bonus, duration)
	elif size_class != SizeClass.LARGE or not _armored():
		_react_stun(duration)


## Quạt (Foxy3D.apply_enemy_displacement gọi khi đang cầm Quạt / có gió) – đã xử lý trong weapon_react
func apply_wind_impulse(_vel: Vector3) -> void:
	pass


## Đang đứng vững sau khi tỉnh choáng (`steady_time`)
func is_steady() -> bool:
	return _steady_t > 0.0


## Đã bị khống chế đủ lâu trong lần choáng này
func _juggle_over() -> bool:
	return state == State.STUN and _state_time > juggle_time


## Quạt đúng hướng miệng hố cát (group "sand_pit") khi đứng sát hố: quái nhỏ đang đứng vững cũng rơi – hố giết hẳn chứ không làm choáng
func _pushed_into_pit(push: Vector3) -> bool:
	if size_class != SizeClass.SMALL or push.length_squared() < 1.0:
		return false
	for pit: Node3D in get_tree().get_nodes_in_group("sand_pit"):
		var d := pit.global_position - global_position
		if absf(d.y) > 3.0:
			continue
		d.y = 0.0
		if d.length() < float(pit.get("radius")) + 2.0 and d.normalized().dot(push.normalized()) > 0.6:
			return true
	return false


func _can_interrupt() -> bool:
	return _steady_t <= 0.0 and _guard_t <= 0.0


## Tỉnh choáng: lắc mình bật dậy, đánh trả sớm (đã bỏ viền sáng quanh thân – người dùng chốt 28/12/2026)
func _steady_begin() -> void:
	if steady_time <= 0.0 or size_class == SizeClass.ELITE or not weapon_reactions:
		return
	_steady_t = steady_time
	_attack_cd = minf(_attack_cd, 0.3)
	_brace_t = 0.3
	_burst(Color(0.95, 0.75, 0.4), 6)


func _push_factor() -> float:
	if knockback_immune:
		return 0.0
	match size_class:
		SizeClass.SMALL: return 1.0
		SizeClass.MEDIUM: return 0.75
		SizeClass.LARGE: return 0.3
	return 0.0


## Còn giáp (lớp con có `armor` > 0, ví dụ Golem sa thạch)
func _armored() -> bool:
	return ("armor" in self) and float(get("armor")) > 0.0


## GHÌ ĐẤT (12/2026): quái đang choáng nằm bẹp xuống, gió Quạt không đẩy đi được (vẫn ăn sát thương) – choáng là lúc để đánh,
## không phải lúc để nó trượt khỏi tầm. Đang bị hất tung / lốc nhấc thì không tính; cú khựng ngắn lúc bị ngắt đòn cũng không tính.
func is_braced() -> bool:
	return state == State.STUN and _dazed and not _airborne and _lift_t <= 0.0


## Bị quạt lúc đang ghì đất: bẹp xuống, rung tại chỗ, bụi tung sát chân
func _brace_fx(_wind: Vector3) -> void:
	_brace_t = 0.3
	_burst(Color(0.78, 0.68, 0.52), 6)
	Sfx.play_3d(&"land", global_position, -2.0, 0.08, 0.75)


## Mỗi cú (cùng loại) chỉ tính một lần trong 0,25 s (15 khung vật lý ở 60 Hz – quy theo tần số vật lý đang dùng)
## – Foxy gọi displacement 2 lần / cú, lốc gọi mỗi khung hình
func _react_first(kind: StringName) -> bool:
	var now := Engine.get_physics_frames()
	var last := int(_react_guard.get(kind, -100000))
	_react_guard[kind] = now
	return now - last > roundi(Engine.physics_ticks_per_second * 0.25)


func _knock_push(h: Vector3, decay: float) -> void:
	if h.length_squared() < 0.04:
		return
	_knock = h
	_knock_decay = decay
	_slam_t = 0.5


## Ngắt đòn đang báo / đang ra (quái nhỏ / vừa): khựng `t` s, không sao choáng
func _interrupt(t: float) -> void:
	if size_class >= SizeClass.LARGE:
		return
	if (state == State.WINDUP or state == State.ATTACK) and _can_interrupt():
		_guard_t = interrupt_guard
		flash(Color(1.0, 0.9, 0.5), 0.12)
		_react_stun(t, false)


## Choáng `t` s (cộng dồn khi đang choáng). `stars` = vòng sao quay (choáng ngắn – khựng – thì không)
func _react_stun(t: float, stars := true) -> void:
	if state == State.DEAD or shield_hp > 0.0:
		return
	_release_token()
	if state == State.STUN:
		_stun_len = maxf(_stun_total(), _state_time + t)
		_dazed = _dazed or stars
		return
	_no_stars_once = not stars
	_set_state(State.STUN)
	_stun_len = t
	play_once(&"Stun", t)


func _stun_total() -> float:
	return _stun_len if _stun_len > 0.0 else stun_duration()


## Hất tung: bay lên `up` m/s, lộn vòng; chạm đất → choáng land_stun (+ `bonus`)
func _launch(up: float, bonus: float) -> void:
	if state == State.DEAD:
		return
	_release_token()
	if state != State.STUN:
		_no_stars_once = true
		_set_state(State.STUN)
		_stun_len = 99.0
	_airborne = true
	_air_time = 0.0
	_lift_t = 0.0
	_land_bonus = maxf(_land_bonus, bonus)
	velocity.y = maxf(velocity.y, up)
	_burst(Color(0.85, 0.75, 0.6), 6)
	play_once(&"Hurt", 0.4)


func _lift_start() -> void:
	_release_token()
	_lift_ground = global_position.y
	if state != State.STUN:
		_no_stars_once = true
		_set_state(State.STUN)
	_stun_len = 99.0
	_airborne = false
	_air_time = 0.0
	play_once(&"Hurt", 0.4)


func _react_air_update(delta: float) -> void:
	if _lift_t > 0.0:
		_lift_t -= delta
		if body_pivot:
			body_pivot.rotation.y += delta * 9.0
		if _lift_t <= 0.0:
			# lốc tan / ra khỏi lốc → rơi
			_airborne = true
			_air_time = 0.0
			velocity.y = 0.0
		return
	if not _airborne:
		return
	_air_time += delta
	if body_pivot:
		body_pivot.rotation.x += delta * 10.0
	# quái bay không va chạm mặt đất (ong…) → tự dò mặt đất để đáp
	if not uses_gravity() and velocity.y <= 0.0:
		var gy := _probe_floor()
		if gy != INF and global_position.y <= gy + 0.05:
			global_position.y = gy
			velocity.y = 0.0
			_land()
			return
	if (_air_time > 0.15 and is_on_floor() and velocity.y <= 0.05) or _air_time > 3.0:
		_land()


func _probe_floor() -> float:
	var from := global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit["position"] as Vector3).y) if not hit.is_empty() else INF


func _land() -> void:
	_airborne = false
	if body_pivot:
		body_pivot.rotation = Vector3(0.0, 0.0, 0.0)
	var t := (land_stun + (0.2 if size_class == SizeClass.MEDIUM else 0.0)) * _land_mult + _land_bonus
	_land_mult = 1.0
	_land_bonus = 0.0
	_stun_len = _state_time + t
	_dazed = true
	StunStars.attach(self, alert_height() - 0.35)
	_burst(Color(0.75, 0.65, 0.5), 10)
	shake_camera(0.08)
	Sfx.play_3d(&"land", global_position, 4.0, 0.06, 0.7)
	play_once(&"Stun", t)


## Đang bị đẩy (Quạt / Búa) mà đập vào vách / cây / quái khác → choáng + mất máu (quái kia cũng bị)
func _check_wall_slam(speed: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if n.y > 0.55:
			continue
		var col := c.get_collider() as Node
		if col != null and col.is_in_group("player"):
			continue
		_wall_slam(Vector3(n.x, 0.0, n.z).normalized(), null)
		return
	# quái không va chạm nhau → tự dò quái đứng ngay hướng bị đẩy
	var dir := Vector3(_knock.x, 0.0, _knock.z)
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	for o in get_tree().get_nodes_in_group("enemy"):
		if o == self or not (o is ForestEnemy):
			continue
		var e := o as ForestEnemy
		if not e.active or e.state == State.DEAD:
			continue
		var d := e.global_position - global_position
		if absf(d.y) > 1.5:
			continue
		d.y = 0.0
		if d.length() < scaled_radius() + e.scaled_radius() + 0.35 and d.normalized().dot(dir) > 0.4:
			_wall_slam(-dir, e)
			return


func _wall_slam(normal: Vector3, other: ForestEnemy) -> void:
	_slam_t = 0.0
	if is_steady():
		return
	var hit_dir := -normal if normal.length_squared() > 0.01 else forward()
	var was_dazed := is_braced()
	_burst(Color(0.8, 0.7, 0.55), 12)
	shake_camera(0.14)
	Sfx.play_3d(&"hammer_slam", global_position, -1.0, 0.05, 1.25)
	if _wall_dmg_ready():
		take_hit(wall_slam_damage, hit_dir)
	_knock = normal * 2.0   # nảy ngược khỏi vách (take_hit vừa đặt đẩy lùi vào vách)
	_knock_decay = 30.0
	if state != State.DEAD:
		_react_stun(wall_slam_stun)
		if not was_dazed:
			_slam_mark(hit_dir, true)
	if other != null and other.weapon_reactions and other.state != State.DEAD and not other.is_steady():
		if other._wall_dmg_ready():
			other.take_hit(wall_slam_damage * 0.4, hit_dir)
		if other.state != State.DEAD:
			if other.size_class != SizeClass.ELITE:
				var o_dazed := other.is_braced()
				other._knock_push(hit_dir * 6.0 * other._push_factor(), 18.0)
				other._react_stun(wall_slam_stun * 0.8)
				if not o_dazed:
					other._slam_mark(hit_dir, false)


## Dấu hiệu riêng của "bị đẩy đập vào vật → choáng" (28/12/2026), khác hẳn đòn thường: chữ CHOÁNG!, tiếng đá + chuông, khựng ngắn,
## sao to, quái gục nghiêng tới khi tỉnh. Mỗi lần choáng một chữ. `main` = con đập vào vật; false = con bị nó văng trúng.
func _slam_mark(hit_dir: Vector3, main: bool) -> void:
	if state != State.STUN or not _dazed or not is_inside_tree():
		return
	_slump = true
	_slump_side = 1.0 if right_of(hit_dir) else -1.0
	if not ("_stars" in self):
		StunStars.attach(self, alert_height() - 0.35).size = 1.7
	if show_damage_numbers:
		# con bị văng trúng: chữ cao hơn và lệch ra xa, khỏi đè lên chữ của con đập vào nó
		var at := global_position + Vector3.UP * (scaled_height() + 1.25) + (Vector3.ZERO if main else hit_dir * 1.1 + Vector3.UP * 1.3)
		get_tree().call_group("hud", "pop_text", at, "CHOÁNG!", Color(1.0, 0.82, 0.18), 27, true)
	if not main:
		return
	Sfx.play_3d(&"stone_break", global_position, 0.0, 0.05, 0.72)
	Sfx.play_3d(&"bell_chime", global_position, -7.0, 0.04, 1.75)
	var cv := _player.get_node_or_null("CombatFeelVfx") if _player != null and is_instance_valid(_player) else null
	if cv:
		cv.call("trigger_hitstop", 0.09, 0.05)


func right_of(d: Vector3) -> bool:
	return forward().cross(d).y > 0.0


func _wall_dmg_ready() -> bool:
	var now := Time.get_ticks_msec()
	if now - _wall_dmg_ms < int(wall_slam_cooldown * 1000.0):
		return false
	_wall_dmg_ms = now
	return true


func _hit_weapon() -> StringName:
	var p := _player if _player != null else _find_player()
	if p != null and "current_weapon" in p:
		return StringName(p.get("current_weapon"))
	return &""


## Thưởng sát thương theo cơ chế (12/2026): đang choáng do vũ khí / va đập / phá thế (`_stun_len` riêng) ×1,5 (Kiếm
## kết liễu ×2); đang bay (bị hất / trong lốc) ×1,3. Quái có hệ số riêng > 1 (Lợn / Bọ sừng choáng ×1,5) lấy số lớn hơn.
func _mechanic_bonus() -> float:
	# vừa bị lôi ra khỏi chỗ nấp (cả quái tắt weapon_reactions, ví dụ Ếch)
	if _reveal_t > 0.0 and state == State.STUN:
		return 2.0 if _hit_weapon() == &"Sword" else 1.5
	if not weapon_reactions:
		return 1.0
	if _airborne or _lift_t > 0.0:
		return 1.3
	if state == State.STUN and _stun_len > 0.0:
		return 2.0 if _hit_weapon() == &"Sword" else 1.5
	return 1.0


# ------------------------------------------------------------------ điểm yếu Súng (12/2026)
func weak_point_active() -> bool:
	return weak_point_radius > 0.0 and state != State.DEAD and active


func weak_point_global() -> Vector3:
	if visual == null:
		return global_position
	return visual.to_global(weak_point_offset)


## Đạn Súng thường vừa trúng (GunBullet đặt meta `gun_hit_pos` / `gun_hit_frame` ngay trước take_damage) gần điểm yếu
func _weak_point_struck() -> bool:
	if not weak_point_active() or not has_meta(&"gun_hit_frame"):
		return false
	if int(get_meta(&"gun_hit_frame")) != Engine.get_physics_frames():
		return false
	var hp_pos: Vector3 = get_meta(&"gun_hit_pos")
	var wp := weak_point_global()
	var r := weak_point_radius * total_scale()
	var dh := Vector2(hp_pos.x - wp.x, hp_pos.z - wp.z).length()
	return dh <= r + 0.35 and absf(hp_pos.y - wp.y) <= r + 0.9


func _weak_point_fx() -> void:
	flash(weak_point_color, 0.18)
	_burst(weak_point_color, 12)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.05, 1.35)
	float_text("YẾU ĐIỂM!", weak_point_color, weak_point_global() + Vector3.UP * 0.5)


## Chữ nổi lên rồi mờ dần (YẾU ĐIỂM, LỘ DIỆN…)
func float_text(text: String, col: Color, at: Vector3) -> void:
	if not is_inside_tree():
		return
	get_tree().call_group("hud", "pop_text", at, text, col, 20)


## Quả cầu phát sáng nhấp nháy ở điểm yếu – chỉ hiện khi `weak_point_active()`
func _weak_point_update() -> void:
	if weak_point_radius <= 0.0 or visual == null:
		return
	if _weak_mesh == null:
		_weak_mesh = MeshInstance3D.new()
		_weak_mesh.name = "WeakPoint"
		var sm := SphereMesh.new()
		sm.radius = weak_point_radius * 0.45
		sm.height = weak_point_radius * 0.9
		sm.radial_segments = 12
		sm.rings = 6
		_weak_mesh.mesh = sm
		_weak_mat = StandardMaterial3D.new()
		_weak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_weak_mat.albedo_color = weak_point_color
		_weak_mat.emission_enabled = true
		_weak_mat.emission = weak_point_color
		_weak_mesh.material_override = _weak_mat
		_weak_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(_weak_mesh)
		_weak_mesh.position = weak_point_offset / maxf(visual.scale.x, 0.01)
	var on := weak_point_active()
	_weak_mesh.visible = on
	if on:
		var k := 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
		_weak_mesh.scale = Vector3.ONE * k


# ------------------------------------------------------------------ phục kích (12/2026)
## Quái ẩn nấp (Bọ cạp, Rắn cát, Hổ mang, Cá sấu chúa, Ếch phun độc, Đỉa) ghi đè các hàm dưới và tự vào group "ambush".
## Foxy3D.ambush_probe(kind, tâm, bán kính) gọi `ambush_hit` khi đòn vũ khí trúng vùng dấu hiệu (gò cát, bọt bùn, gợn
## nước…) của quái đang ẩn: kind = &"hammer" (đập đất / sóng chấn), &"gun" (đạn trúng dấu hiệu), &"fan" (gió).
## Trả về true = có tác dụng (đạn Súng dừng lại ở đó).
func is_ambush_hidden() -> bool:
	return false


func ambush_marker_pos() -> Vector3:
	return global_position


func ambush_marker_radius() -> float:
	return scaled_radius() + 0.4


func ambush_hit(_kind: StringName, _from: Vector3) -> bool:
	return false


## Tự rời chỗ nấp ra đánh – `ArenaEncounter` gọi khi cả đợt chỉ còn quái đang ẩn (người chơi tưởng đã hạ hết).
func wake_ambush() -> void:
	pass


## Bị lôi ra khỏi chỗ nấp: choáng `t` s, trong lúc đó nhận ×1,5 (Kiếm ×2) – kể cả quái tắt `weapon_reactions`
func reveal_stun(t: float) -> void:
	if state == State.DEAD:
		return
	_reveal_t = t + 0.15
	flash(Color(1.0, 0.9, 0.5), 0.2)
	_burst(Color(0.9, 0.78, 0.5), 14)
	shake_camera(0.14)
	Sfx.play_3d(&"hammer_slam", global_position, -3.0, 0.05, 1.2)
	float_text("LỘ DIỆN!", Color(1.0, 0.85, 0.35), global_position + Vector3.UP * (scaled_height() + 0.6))
	_react_stun(t)


func _die(hit_dir: Vector3) -> void:
	_release_token()
	_set_state(State.DEAD)
	_ring.visible = false
	_bar.visible = false
	collision_layer = 0
	collision_mask = 1
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")
	died.emit(self)
	_burst(Color(0.75, 0.3, 1.0), 14)
	shake_camera(0.18)
	if _rng.randf() < heal_drop_chance:
		_drop_heal()
	_drop_material()
	_grant_ultimate_charge()
	_purify(hit_dir)


## Hạ quái thưởng thêm chút Nộ (chiêu R) – nguồn chính là sát thương gây ra (HurtArea3D → Foxy3D.gain_ultimate_from_hit):
## theo độ khó quái (số nguyên liệu rơi) – thường ~4–5, khỏe ~8, tinh anh tối đa 12; quái do quái khác gọi ra 1.
func _grant_ultimate_charge() -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not p.has_method("add_ultimate_charge"):
		return
	var n := int(GameMaterials.enemy_drop(self)[1])
	p.call("add_ultimate_charge", 1.0 if n <= 0 else minf(2.0 + 1.5 * float(n), 12.0))


## Thanh tẩy: tinh thể tan, màu trở lại tự nhiên, chạy đi rồi biến mất
func _purify(hit_dir: Vector3) -> void:
	if model:
		_purify_model(hit_dir)
		return
	for c in find_children("*", "MeshInstance3D", true, false):
		if c.is_in_group("infection"):
			var t := create_tween()
			t.tween_property(c, "scale", Vector3.ZERO, 0.3)
	for i in _materials.size():
		var m := _materials[i]
		var natural := _base_colors[i].lerp(Color(0.95, 0.9, 0.8), 0.35)
		m.emission_enabled = true
		m.emission = Color(1, 1, 0.9)
		m.emission_energy_multiplier = 0.0
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var t := create_tween()
		t.tween_property(m, "emission_energy_multiplier", 1.2, 0.15)
		t.tween_property(m, "albedo_color", natural, 0.25)
		t.parallel().tween_property(m, "emission_energy_multiplier", 0.0, 0.4)
		t.tween_interval(0.6)
		t.tween_property(m, "albedo_color:a", 0.0, 0.5)
	var away := hit_dir
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = -forward()
	away = away.normalized()
	face(away)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_method(func(t: float) -> void:
		global_position += away * 0.06 * t
		_facing = rotate_toward(_facing, _target_facing, 0.3)
		visual.rotation.y = _facing
		body_pivot.position.y = absf(sin(t * 20.0)) * 0.15, 0.0, 1.0, 1.4)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free())


## Quái dùng model: ngất (Faint, sáng trắng) → tỉnh dậy chạy đi (Flee) → thu nhỏ biến mất
func _purify_model(hit_dir: Vector3) -> void:
	# dấu hiệu nhiễm tan đi: gân / viền tím tắt dần, tinh thể co lại
	if _tint_mat and infection_look() > 0.0:
		var ti := create_tween()
		ti.tween_method(func(v: float) -> void:
			_tint_mat.set_shader_parameter("infection", v)
			if _dark_mat:
				_dark_mat.set_shader_parameter("amount", v), infection_look(), 0.0, 0.5)
	for c in find_children("*", "MeshInstance3D", true, false):
		if c.is_in_group("infection"):
			create_tween().tween_property(c, "scale", Vector3.ZERO, 0.3)
	var away := hit_dir
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = -forward()
	away = away.normalized()
	var faint := 0.9
	if anim and anim.has_animation(&"Faint"):
		anim.speed_scale = 1.0
		anim.play(&"Faint", 0.08)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: set_tint(Color(1, 1, 0.9), sin(v * PI) * 1.3), 0.0, 1.0, faint)
	tw.tween_callback(func() -> void:
		set_tint(Color.WHITE, 0.0)
		face(away)
		if anim and anim.has_animation(&"Flee"):
			anim.play(&"Flee", 0.1)
			anim.speed_scale = 1.3)
	tw.tween_method(func(t: float) -> void:
		global_position += away * 0.09
		_facing = rotate_toward(_facing, _target_facing, 0.3)
		visual.rotation.y = _facing, 0.0, 1.0, 1.1)
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		purified.emit(self)
		queue_free())


## Rơi nguyên liệu: mỗi loại quái cố định 1 loại theo vùng gốc (`GameMaterials.enemy_drop` – Thỏ / Ong… Hổ phách rừng,
## quái Sa mạc Ngọc sa thạch, quái Đầm lầy Vảy đầm – ở map nào cũng vậy). `material_drop` ≥ 0 ghi đè số lượng.
func _drop_material() -> void:
	if not drops_material:
		return
	var d := GameMaterials.enemy_drop(self)
	var n := material_drop if material_drop >= 0 else int(d[1])
	var root := get_tree().current_scene if get_tree().current_scene else get_parent()
	GameMaterials.spawn(root, global_position + Vector3.UP * 0.4, str(d[0]), n, true)


func _drop_heal() -> void:
	var p := Area3D.new()
	p.set_script(HEALTH_PICKUP)
	p.top_level = true
	p.position = global_position + Vector3.UP * 0.4
	# Thêm trễ: hàm này có thể chạy trong callback va chạm (không được đổi Area3D lúc đó)
	(get_tree().current_scene if get_tree().current_scene else get_parent()).add_child.call_deferred(p)


# ---------- Hiệu ứng ----------

func flash(color: Color, seconds: float) -> void:
	_flash = seconds
	_flash_color = color
	set_tint(color, 1.0)


func _flash_update(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and state != State.WINDUP:
			set_tint(Color.WHITE, 0.0)


## Nháy trắng lúc trúng đòn (CombatFeelVfx): true = thân tự nháy qua shader, không cần phủ thêm lớp trắng
func set_hit_flash(amount: float) -> bool:
	if not _body_merged:
		return false
	_tint_mat.set_shader_parameter("flash", amount)
	return true


func set_tint(color: Color, amount: float) -> void:
	if _tint_mat:
		_tint_mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, clampf(amount * 0.75, 0.0, 1.0)))
		return
	for m in _materials:
		if amount <= 0.001:
			if not m.has_meta("glow"):
				m.emission_enabled = false
			else:
				m.emission = m.get_meta("glow")
				m.emission_energy_multiplier = m.get_meta("glow_e")
		else:
			if m.emission_enabled and not m.has_meta("glow"):
				m.set_meta("glow", m.emission)
				m.set_meta("glow_e", m.emission_energy_multiplier)
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = amount


func shake_camera(strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var settings := get_node_or_null("/root/SettingsManager")
	if settings:
		strength *= settings.screen_shake  # Cài đặt → Độ rung màn hình
	if cam == null or strength <= 0.0:
		return
	var t := cam.create_tween()
	for i in 4:
		t.tween_property(cam, "h_offset", _rng.randf_range(-1, 1) * strength, 0.025)
		t.parallel().tween_property(cam, "v_offset", _rng.randf_range(-1, 1) * strength, 0.025)
	t.tween_property(cam, "h_offset", 0.0, 0.04)
	t.parallel().tween_property(cam, "v_offset", 0.0, 0.04)


## Vài mảnh nhỏ bắn ra (không dùng GPUParticles cho nhẹ và chạy được headless)
func _burst(color: Color, count: int) -> void:
	if is_inside_tree():   # mảnh vụn gộp chung mọi quái (1 lần vẽ)
		FxBatch.of(self).burst(global_position + Vector3.UP * (scaled_height() * 0.6 + hurt_offset_y()), color, count)


## Hoạt ảnh thủ tục: nhún khi đi (lớp con ghi đè để thêm)
func _animate(delta: float, speed: float) -> void:
	if state == State.STUN or state == State.DEAD:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if speed > 0.3:
		body_pivot.position.y = absf(sin(t * 10.0)) * 0.08
	else:
		body_pivot.position.y = lerpf(body_pivot.position.y, sin(t * 2.0) * 0.02, minf(delta * 8.0, 1.0))
	body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, minf(delta * 8.0, 1.0))


# ---------- Animation (quái dùng model) ----------

## Clip phát theo trạng thái (lớp con ghi đè để đổi clip)
func anim_for_state(speed: float) -> StringName:
	match state:
		State.WINDUP:
			return &"Telegraph"
		State.ATTACK:
			return &"Attack"
		State.STUN:
			return &"Stun"
		State.RECOVER:
			return &"Idle"
	return &"Move" if speed > 0.4 else &"Idle"


## Thời gian (giây) muốn clip Attack kéo dài (lớp con ghi đè theo đòn của nó)
## Đang báo đòn (bước hướng dẫn "lướt né" ở bìa rừng chờ lúc này)
func is_winding_up() -> bool:
	return state == State.WINDUP


func attack_anim_time() -> float:
	return 0.5


## Phát một clip một lần (Alert, Hurt, Howl…), khóa clip theo trạng thái trong `lock` giây
func play_once(clip: StringName, lock: float, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	anim.speed_scale = speed
	anim.play(clip, 0.06)
	anim.seek(0.0, true)
	_anim_lock = lock


func _anim_update(delta: float, speed: float) -> void:
	# Rung / nghiêng thân do code (báo đòn, choáng) trả về 0 khi hết
	if state != State.WINDUP:
		var k := minf(delta * 10.0, 1.0)
		body_pivot.position = body_pivot.position.lerp(Vector3.ZERO, k)
		body_pivot.rotation = body_pivot.rotation.lerp(Vector3.ZERO, k)
	if anim == null:
		return
	if _anim_lock > 0.0:
		_anim_lock -= delta
		return
	if two_beat and windup_locked():
		anim.speed_scale = 0.0   # giữ nguyên thế lấy đà
		return
	var clip := anim_for_state(speed)
	if not anim.has_animation(clip):
		clip = &"Idle"
	var length := anim.get_animation(clip).length
	var spd := 1.0
	match clip:
		&"Move":
			spd = clampf(speed / maxf(move_speed * 0.8, 0.1), 0.6, 1.8)
		&"Telegraph":
			# hai nhịp: lấy đà xong đúng lúc khóa (0,97: không để clip hết trước, sẽ phát lại từ đầu)
			spd = 0.97 * length / maxf(telegraph_time() - windup_aim_lock, 0.1) if two_beat else length / maxf(telegraph_time(), 0.1)
		&"Attack":
			spd = length / maxf(attack_anim_time(), 0.1)
	anim.speed_scale = spd
	if anim.current_animation != clip:
		anim.play(clip)


# ---------- Hỗ trợ ----------

func _find_player() -> Node3D:
	if _player and is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null


func _to_player() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	var d := _player.global_position - global_position
	d.y = 0.0
	return d


func _player_in_range(r: float) -> bool:
	if _player == null or not _player.visible:
		return false
	return _to_player().length() <= r


## Foxy đứng ở tầng khác quá cao / thấp thì không đuổi
func _player_reachable() -> bool:
	return _player != null and absf(_player.global_position.y - global_position.y) < 2.5


func _take_token() -> bool:
	if _has_token:
		return true
	_attackers = _attackers.filter(func(id: int) -> bool: return is_instance_id_valid(id))
	if _attackers.size() >= MAX_ATTACKERS:
		return false
	_attackers.append(get_instance_id())
	_has_token = true
	return true


func _release_token() -> void:
	if _has_token:
		_attackers.erase(get_instance_id())
		_has_token = false


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		_release_token()


# ================================================================== thanh máu mở rộng / khiên / hồi máu (12/2026)
## Màu thanh máu: tinh anh vàng cam, còn lại đỏ
func _bar_color() -> Color:
	return Color(1.0, 0.6, 0.15) if size_class == SizeClass.ELITE else Color(0.93, 0.22, 0.17)


## Giáp mài mòn (lớp con: Golem sa thạch) – thanh xám xanh chia ô trên thanh máu. 0 = không có
func armor_value() -> float:
	return 0.0


func armor_max_value() -> float:
	return 0.0


## Giáp một hướng (mai / càng chắn phía trước) – biểu tượng khiên cạnh thanh máu
func has_directional_armor() -> bool:
	return "front_armor" in self and float(get("front_armor")) < 0.99


## Đang nổi giận (lớp con) – biểu tượng "!" đỏ
func status_enraged() -> bool:
	return false


func _shows_armor() -> bool:
	return armor_max_value() > 0.0 or has_directional_armor()


## Hồi máu (quái hỗ trợ gọi). Hạt "+" xanh bay lên quanh thân, thân nháy xanh, số "+N" gộp mỗi 0,5 s,
## thanh máu nháy xanh + biểu tượng "+" 1 s
func heal(amount: float, _source: Node = null) -> float:
	if state == State.DEAD or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(hp + amount, max_hp)
	var got := hp - before
	_heal_icon_t = 1.0
	_heal_fx_t = 0.6
	if got > 0.0:
		_heal_acc += got
		_update_bar()
		_bar_pulse(SUPPORT_FX.HEAL)
		if _heal_flash_t <= 0.0:
			_heal_flash_t = 1.0
			flash(SUPPORT_FX.HEAL, 0.15)
	return got


## Hồi máu theo thời gian (`per_sec` máu/s trong `secs` s, đi đâu cũng hồi) – hạt hồi máu của Nấm Hồi
func add_regen(per_sec: float, secs: float, _source: Node = null) -> void:
	if state == State.DEAD:
		return
	_regen_ps = maxf(_regen_ps if _regen_t > 0.0 else 0.0, per_sec)
	_regen_t = maxf(_regen_t, secs)
	_heal_fx_t = 0.6


func is_regenerating() -> bool:
	return _regen_t > 0.0


## Khiên hấp thụ sát thương (Sứa Khiên). `source` chết / bị free → khiên vỡ
func add_shield(amount: float, source: Node = null) -> void:
	if state == State.DEAD or amount <= 0.0:
		return
	shield_max = maxf(amount, shield_hp)
	shield_hp = maxf(shield_hp, amount)
	_shield_src = source
	_ensure_shield_bubble()
	_update_bar()
	_shield_bubble.scale = Vector3.ONE * _bubble_size() * 0.2
	create_tween().tween_property(_shield_bubble, "scale", Vector3.ONE * _bubble_size(), 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	SUPPORT_FX.ground_pulse(get_parent(), global_position, _bubble_size() * 1.6, SUPPORT_FX.SHIELD, 0.45)
	Sfx.play_3d(&"gun_enhance_toggle", global_position, -4.0, 0.05, 1.25)
	float_text("KHIÊN!", SUPPORT_FX.SHIELD, global_position + Vector3.UP * (scaled_height() + 0.7))


func has_shield_from(source: Node) -> bool:
	return shield_hp > 0.0 and _shield_src == source


func break_shield() -> void:
	if shield_hp <= 0.0:
		return
	shield_hp = 0.0
	_shield_broken()


func _shield_broken() -> void:
	_shield_src = null
	if _shield_bubble:
		_shield_bubble.visible = false
	var c := global_position + Vector3.UP * scaled_height() * 0.5
	SUPPORT_FX.burst(get_parent(), c, SUPPORT_FX.SHIELD, 36, 6.5, 0.24)
	SUPPORT_FX.ground_pulse(get_parent(), global_position, _bubble_size() * 2.0, SUPPORT_FX.SHIELD, 0.4)
	shake_camera(0.12)
	Sfx.play_3d(&"armor_break", global_position, 1.0, 0.05, 1.25)
	float_text("VỠ KHIÊN!", SUPPORT_FX.SHIELD, global_position + Vector3.UP * (scaled_height() + 0.7))
	_update_bar()


## Khiên đỡ một đòn: bùng sáng
func _shield_hit_fx() -> void:
	if _support_shield_mat:
		_support_shield_mat.set_shader_parameter("hit", 1.0)
		create_tween().tween_method(func(v: float) -> void:
			if _support_shield_mat:
				_support_shield_mat.set_shader_parameter("hit", v), 1.0, 0.0, 0.3)


func _shield_shimmer() -> void:
	_shield_hit_fx()
	if _shield_bubble:
		var tw := create_tween()
		tw.tween_property(_shield_bubble, "scale", Vector3.ONE * _bubble_size() * 1.12, 0.06)
		tw.tween_property(_shield_bubble, "scale", Vector3.ONE * _bubble_size(), 0.15)


func _bubble_size() -> float:
	return maxf(scaled_radius(), scaled_height() * 0.5) * 1.35 + 0.2


func _ensure_shield_bubble() -> void:
	if _shield_bubble == null:
		_shield_bubble = MeshInstance3D.new()
		_shield_bubble.name = "ShieldBubble"
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 32
		sm.rings = 16
		_shield_bubble.mesh = sm
		_support_shield_mat = SUPPORT_FX.shield_material(SUPPORT_FX.SHIELD)
		_shield_bubble.material_override = _support_shield_mat
		_shield_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shield_bubble.add_to_group("no_hit_flash")
		add_child(_shield_bubble)
	_shield_bubble.position.y = scaled_height() * 0.5
	_shield_bubble.scale = Vector3.ONE * _bubble_size()
	_shield_bubble.visible = true


## Tăng tốc tạm (Đèn Hồn nối dây): `mult` × tốc độ đi trong `secs` giây (gọi lại để giữ)
func apply_buff(secs: float, mult: float) -> void:
	_buff_t = maxf(_buff_t, secs)
	_buff_mult = mult


func _bar_pulse(c: Color) -> void:
	_bar_flash = 0.25
	_bar_flash_col = c


## Số sát thương (vẽ trên màn hình – ui/hud/damage_numbers.gd): kem thường · xám nhỏ + hình khiên (bị giáp chặn) · vàng cam to
## có tia (chí mạng / điểm yếu / thưởng cơ chế) · vàng nhạt + hình khiên (vào khiên). Cùng loại trong 0,45 s cộng dồn vào một số.
func _damage_number(dmg: float, absorbed: float, blocked: bool, weak: bool, bonus: bool) -> void:
	if not show_damage_numbers or not is_inside_tree():
		return
	var top := global_position + Vector3.UP * (scaled_height() + 0.35)
	var id := get_instance_id() * 8
	if absorbed >= 0.5:
		get_tree().call_group("hud", "pop_damage", top, absorbed, "", Color(1.0, 0.9, 0.5), 18, id + 1, "", _icon_texture(&"armor"))
	if dmg < 0.5:
		return
	if weak or bonus or DAMAGE_NUMBERS.crit:
		get_tree().call_group("hud", "pop_damage", top, dmg, "", Color(1.0, 0.86, 0.3), 26, id + 2, "!")
	elif blocked:
		get_tree().call_group("hud", "pop_damage", top, dmg, "", Color(0.78, 0.82, 0.88), 17, id + 3, "", _icon_texture(&"armor"))
	else:
		get_tree().call_group("hud", "pop_damage", top, dmg, "", Color(1.0, 0.97, 0.88), 21, id + 4)


## Mỗi khung: giảm hẹn giờ trạng thái, số hồi máu, cập nhật thanh máu (hướng camera, lớp giáp / khiên, biểu tượng)
func _status_update(delta: float) -> void:
	_shield_block_t -= delta
	_heal_flash_t -= delta
	if _regen_t > 0.0:
		_regen_t -= delta
		heal(_regen_ps * delta)
		if _regen_ring == null:
			_regen_ring = SUPPORT_FX.regen_ring(maxf(scaled_radius(), 0.4) * 1.6)
			_regen_ring.add_to_group("no_hit_flash")
			add_child(_regen_ring)
		_regen_ring.visible = _regen_t > 0.0 and state != State.DEAD
		_regen_ring.rotation.y += delta * 1.5
		(_regen_ring.material_override as StandardMaterial3D).albedo_color.a = 0.55 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
	elif _regen_ring and _regen_ring.visible:
		_regen_ring.visible = false
	if _heal_fx_t > 0.0 or (_heal_fx and _heal_fx.emitting):
		_heal_fx_t -= delta
		if _heal_fx == null:
			_heal_fx = SUPPORT_FX.heal_particles(maxf(scaled_radius(), 0.35), scaled_height())
			add_child(_heal_fx)
		_heal_fx.emitting = _heal_fx_t > 0.0 and state != State.DEAD
	if _support_shield_mat and shield_hp > 0.0:
		_support_shield_mat.set_shader_parameter("fill", clampf(shield_hp / maxf(shield_max, 1.0), 0.0, 1.0))
	if _buff_t > 0.0:
		_buff_t -= delta
	if _heal_icon_t > 0.0:
		_heal_icon_t -= delta
		if _heal_icon_t <= 0.0:
			_update_bar()
	_heal_show_t -= delta
	if _heal_acc >= 0.5 and _heal_show_t <= 0.0:
		_heal_show_t = 0.8
		if show_damage_numbers:
			get_tree().call_group("hud", "pop_damage", global_position + Vector3.UP * (scaled_height() + 0.5), _heal_acc, "+", Color(0.45, 1.0, 0.42), 20)
		_heal_acc = 0.0
	if _shield_src != null and not is_instance_valid(_shield_src):
		break_shield()
	if _bar == null or not _bar.visible:
		return
	_align_bar_to_camera()
	if _bar_flash > 0.0:
		_bar_flash -= delta
		_bar_bg_mat.albedo_color = BAR_BG.lerp(_bar_flash_col, clampf(_bar_flash / 0.25, 0.0, 1.0) * 0.8)
	_bar_layers_update()


## Quái có được tự hồi sinh về `home` khi rơi nước / dung nham / deadzone / kẹt tường không.
## Boss và quái đang ẩn nấp phục kích (đỉa đang trồi, bọ cạp/chuột chũi độn thổ, ếch lặn) trả false.
func can_hazard_respawn() -> bool:
	return active and state != State.DEAD and not is_in_group("boss") and not is_ambush_hidden()


func _safe_home_pos() -> Vector3:
	if is_inside_tree() and uses_gravity():
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(home + Vector3.UP * 2.5, home - Vector3.UP * 4.0, 1)
			q.collide_with_areas = false
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				return (hit["position"] as Vector3) + Vector3.UP * 0.08
	return home + Vector3.UP * 0.12


## Đưa quái hồi sinh lại về điểm xuất phát `home` khi rơi nước / dung nham / deadzone / kẹt tường hoặc đất.
func respawn_to_home(reason: StringName = &"hazard") -> void:
	if not can_hazard_respawn() or _respawn_cd > 0.0:
		return
	_respawn_cd = 0.6
	var burst_col := Color(0.6, 0.55, 0.45)
	if reason == &"water":
		burst_col = Color(0.45, 0.72, 0.95)
	elif reason == &"lava":
		burst_col = Color(1.0, 0.42, 0.12)
	_burst(burst_col, 8)
	var dest := _safe_home_pos()
	global_position = dest
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	_airborne = false
	_lift_t = 0.0
	_slam_t = 0.0
	_embed_t = 0.0
	_fall_stuck_t = 0.0
	_water_t = 0.0
	_wall_stuck_t = 0.0
	_wall_stuck_anchor = dest
	if body_pivot:
		body_pivot.rotation.x = 0.0
	_release_token()
	_set_state(State.IDLE)
	_burst(Color(0.85, 0.92, 1.0), 8)


func _check_stuck_and_hazards(delta: float) -> void:
	if not can_hazard_respawn() or _respawn_cd > 0.0:
		_hazard_check_t = 0.0
		_embed_t = 0.0
		_fall_stuck_t = 0.0
		_water_t = 0.0
		_wall_stuck_t = 0.0
		return
	_hazard_check_t += delta
	if _hazard_check_t < HAZARD_CHECK_INTERVAL:
		return
	var dt := _hazard_check_t
	_hazard_check_t = 0.0

	# 1. Chìm dưới mực nước Đầm lầy
	if uses_gravity() and is_inside_tree():
		var lm := SwampLakeMap.find(get_tree())
		if lm:
			var c := lm.ctrl_at(global_position)
			if c:
				var wy := float(c.call("water_y"))
				if global_position.y < wy - WATER_SUBMERGE_DEPTH and home.y > wy - WATER_SUBMERGE_DEPTH:
					_water_t += dt
					if _water_t >= WATER_STUCK_TIME:
						respawn_to_home(&"water")
						return
				else:
					_water_t = 0.0
			else:
				_water_t = 0.0

	# 2. Kẹt lọt vào trong tường / mặt đất (thăm dò khối cầu thu nhỏ ở giữa thân)
	if uses_gravity() and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var center_y := maxf(scaled_height() * 0.45, 0.25)
			var r := clampf(minf(scaled_radius() * 0.4, center_y - 0.08), 0.08, 0.6)
			if _embed_shape == null:
				_embed_shape = SphereShape3D.new()
			_embed_shape.radius = r
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = _embed_shape
			q.collision_mask = 1
			q.collide_with_bodies = true
			q.collide_with_areas = false
			q.exclude = [get_rid()]
			q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * center_y)
			if not space.intersect_shape(q, 1).is_empty():
				_embed_t += dt
				if _embed_t >= EMBED_STUCK_TIME:
					respawn_to_home(&"stuck_wall")
					return
			else:
				_embed_t = 0.0

	# 3. Rơi hoặc lơ lửng kẹt ngoài sàn quá lâu
	if uses_gravity() and not is_on_floor() and not _airborne and _lift_t <= 0.0:
		_fall_stuck_t += dt
		if _fall_stuck_t >= AIR_STUCK_TIME or (velocity.y < -14.0 and _fall_stuck_t >= 1.2):
			respawn_to_home(&"deadzone")
			return
	else:
		_fall_stuck_t = 0.0

	# 4. Đang cố di chuyển nhưng bị kẹt cứng vào tường
	if state in [State.CHASE, State.RETURN] and _last_want_sq > 0.25 and is_on_wall() and not touching_player() and not _airborne and _lift_t <= 0.0:
		if _wall_stuck_t <= 0.0:
			_wall_stuck_anchor = global_position
		if Vector2(global_position.x - _wall_stuck_anchor.x, global_position.z - _wall_stuck_anchor.z).length_squared() < 0.35 * 0.35:
			_wall_stuck_t += dt
			if _wall_stuck_t >= WALL_STUCK_TIME:
				respawn_to_home(&"stuck_wall")
				return
		else:
			_wall_stuck_t = 0.0
			_wall_stuck_anchor = global_position
	else:
		_wall_stuck_t = 0.0


func _bar_layers_update() -> void:
	var heal_on := _heal_icon_t > 0.0 or _regen_t > 0.0
	var speed_on := _buff_t > 0.0
	var armor_on := has_directional_armor()
	var enrage_on := status_enraged()
	var sig := [
		roundi(shield_hp * 20.0),
		roundi(armor_value() * 20.0),
		armor_on,
		heal_on,
		speed_on,
		enrage_on,
	]
	if sig == _bar_sig:
		return
	_bar_sig = sig
	# khiên: lớp vàng trắng phủ trên thanh máu (độ dài theo khiên / máu tối đa)
	if shield_hp > 0.0:
		if _bar_shield == null:
			_bar_shield = _bar_quad(Color(1.0, 0.93, 0.6, 0.9), Vector2(0.94, 0.05), 32)
			_bar_shield.position.y = 0.0
		var ks := clampf(shield_hp / maxf(max_hp, 1.0), 0.04, 1.0)
		_bar_shield.scale = Vector3(0.94 * ks, 0.05, 1.0)
		_bar_shield.position = Vector3(-0.47 * (1.0 - ks), 0.0, 0.004)
		_bar_shield.visible = true
	elif _bar_shield:
		_bar_shield.visible = false
	# giáp mài mòn: 6 ô xám xanh phía trên thanh máu
	var amax := armor_max_value()
	if amax > 0.0:
		if _armor_segs.is_empty():
			for i in 6:
				var q := _bar_quad(Color(0.62, 0.74, 0.88), Vector2(0.145, 0.05), 31)
				q.position = Vector3(-0.47 + 0.0775 + i * 0.157, 0.095, 0.0)
				_armor_segs.append(q)
		var a := clampf(armor_value() / amax, 0.0, 1.0) * 6.0
		for i in 6:
			var f := clampf(a - i, 0.0, 1.0)
			_armor_segs[i].visible = f > 0.01
			_armor_segs[i].scale = Vector3(0.145 * maxf(f, 0.01), 0.05, 1.0)
	# biểu tượng
	_set_icon(&"armor", armor_on, Vector3(-0.62, 0.0, 0.0))
	var right := 0.62
	for key in [&"heal", &"speed", &"enrage"]:
		var on: bool = (key == &"heal" and heal_on) or (key == &"speed" and speed_on) \
				or (key == &"enrage" and enrage_on)
		_set_icon(key, on, Vector3(right, 0.0, 0.0))
		if on:
			right += 0.17


func _bar_quad(col: Color, size: Vector2, prio: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _get_shared_unit_quad()
	mi.scale = Vector3(size.x, size.y, 1.0)
	var mkey := "%s|%d" % [col, prio]
	var m: StandardMaterial3D = _bar_quad_mats.get(mkey)
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = col
		m.no_depth_test = true
		m.render_priority = prio
		_bar_quad_mats[mkey] = m
	mi.material_override = m
	_bar.add_child(mi)
	return mi


func _set_icon(key: StringName, on: bool, pos: Vector3) -> void:
	var sp: Sprite3D = _icons.get(key)
	if not on:
		if sp:
			sp.visible = false
		return
	if sp == null:
		sp = Sprite3D.new()
		sp.texture = _icon_texture(key)
		sp.pixel_size = 0.0055
		sp.no_depth_test = true
		sp.render_priority = 33
		sp.shaded = false
		_bar.add_child(sp)
		_icons[key] = sp
	sp.position = pos
	sp.visible = true


## Biểu tượng 32 × 32 vẽ bằng code (không cần ảnh): khiên · dấu cộng · mũi tên đôi · dấu chấm than
static func _icon_texture(key: StringName) -> Texture2D:
	if _icon_tex.has(key):
		return _icon_tex[key]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dark := Color(0.05, 0.04, 0.06, 1)
	match key:
		&"armor":
			for y in 30:
				var hw := 12.0 if y < 15 else 12.0 * (1.0 - float(y - 15) / 15.0)
				for x in 32:
					var dx := absf(x - 15.5)
					if dx <= hw + 1.5:
						img.set_pixel(x, y + 1, dark)
					if dx <= hw:
						img.set_pixel(x, y + 1, Color(0.6, 0.72, 0.88) if dx > hw - 2.5 or y < 3 else Color(0.36, 0.46, 0.62))
		&"shield_gold":
			for y in 30:
				var hw2 := 12.0 if y < 15 else 12.0 * (1.0 - float(y - 15) / 15.0)
				for x in 32:
					var dx2 := absf(x - 15.5)
					if dx2 <= hw2 + 1.5:
						img.set_pixel(x, y + 1, dark)
					if dx2 <= hw2:
						img.set_pixel(x, y + 1, Color(1.0, 0.92, 0.55) if dx2 > hw2 - 2.5 or y < 3 else Color(0.95, 0.7, 0.2))
		&"heal":
			for y in 32:
				for x in 32:
					var inb := (absf(x - 15.5) <= 5.5 and y >= 3 and y <= 28) or (absf(y - 15.5) <= 5.5 and x >= 3 and x <= 28)
					var inn := (absf(x - 15.5) <= 3.5 and y >= 5 and y <= 26) or (absf(y - 15.5) <= 3.5 and x >= 5 and x <= 26)
					if inb:
						img.set_pixel(x, y, dark)
					if inn:
						img.set_pixel(x, y, Color(0.4, 1.0, 0.55))
		&"speed":
			for y in 32:
				for x in 32:
					for ox in [4, 15]:
						var d := absf((x - ox) - (10.0 - absf(y - 15.5) * 0.7))
						if d <= 3.2 and x - ox >= 0 and x - ox <= 13:
							img.set_pixel(x, y, Color(0.5, 0.95, 1.0) if d <= 2.0 else dark)
		&"enrage":
			for y in 32:
				for x in 32:
					var r := Vector2(x - 15.5, y - 15.5).length()
					if r <= 15.0:
						img.set_pixel(x, y, dark if r > 13.0 else Color(0.9, 0.18, 0.12))
					if absf(x - 15.5) <= 2.0 and ((y >= 6 and y <= 19) or (y >= 23 and y <= 26)):
						img.set_pixel(x, y, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_icon_tex[key] = tex
	return tex


# ================================================================== bộ hành vi theo vai trò (12/2026)
func _try_attack(dist: float) -> bool:
	if dist <= attack_range and not attack_on_cooldown() and _can_start_attack() and _take_token():
		_set_state(State.WINDUP)
		_windup_start()
		return true
	return false


func _side_dir(to: Vector3) -> Vector3:
	return to.normalized().cross(Vector3.UP) * _strafe_dir


## VÂY BẦY: chia chỗ đều trên vòng quanh Foxy, mỗi lượt chỉ 1 con trong bầy được lao vào
func _kit_pack(to: Vector3, dist: float) -> Vector3:
	var me := get_instance_id()
	var now := Time.get_ticks_msec()
	if _pack_turn != 0 and (not is_instance_id_valid(_pack_turn) or now > _pack_turn_until):
		_pack_turn = 0
	if _pack_turn == 0 and now >= _pack_next and not attack_on_cooldown() and _can_start_attack():
		_pack_turn = me
		_pack_turn_until = now + 3500
	if _pack_turn == me:
		if _try_attack(dist):
			return Vector3.ZERO
		return to.normalized() * move_speed * 1.15 + _separation() * move_speed * 0.4
	# chỗ trên vòng (tính lại mỗi 0,5 s theo thứ tự id trong bầy quanh Foxy)
	_pack_slot_t -= get_physics_process_delta_time()
	if _pack_slot_t <= 0.0:
		_pack_slot_t = 0.5
		var ids: Array[int] = []
		for e in get_tree().get_nodes_in_group("enemy"):
			var fe := e as ForestEnemy
			if fe and fe.role == Role.PACK and fe.active and fe.state != State.DEAD \
					and fe.global_position.distance_to(_player.global_position) < 16.0:
				ids.append(fe.get_instance_id())
		ids.sort()
		var i := maxi(ids.find(me), 0)
		_pack_slot = TAU * float(i) / float(maxi(ids.size(), 1))
	var ang := _pack_slot + float(now) * 0.00035
	var slot := _player.global_position + Vector3(cos(ang), 0.0, sin(ang)) * (attack_range + pack_ring)
	var d := slot - global_position
	d.y = 0.0
	var v := d.normalized() * move_speed * clampf(d.length() / 1.5, 0.0, 1.0) if d.length() > 0.3 else Vector3.ZERO
	return v + _separation() * move_speed * 0.6


## ĐÁNH RỒI CHẠY: cắn xong lùi chéo `skirmish_retreat` s, rồi vòng vào từ bên
func _kit_skirmish(to: Vector3, dist: float) -> Vector3:
	if _retreat_t > 0.0:
		_retreat_t -= get_physics_process_delta_time()
		return (-to.normalized() + _side_dir(to) * 0.6).normalized() * move_speed * 1.15
	if _try_attack(dist):
		return Vector3.ZERO
	var keep := attack_range * 0.9
	if dist > keep:
		return (to.normalized() + _side_dir(to) * 0.45).normalized() * move_speed + _separation() * move_speed * 0.4
	return _side_dir(to) * move_speed * 0.4


## TẦM XA: giữ quãng `ranged_keep`, quá gần thì nhảy lùi, bắn xong / chờ thì chạy ngang đổi chỗ
func _kit_ranged(to: Vector3, dist: float, delta: float) -> Vector3:
	_dodge_cd = maxf(_dodge_cd - delta, 0.0)
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = _rng.randf_range(1.6, 2.6)
		_strafe_dir = -_strafe_dir
	var away := -to.normalized()
	if dist < ranged_flee:
		if _dodge_cd <= 0.0 and _ground_ahead(away):
			_dodge_cd = ranged_dodge_cd
			_knock_push(away * 8.5, 16.0)
			_slam_t = 0.0   # tự nhảy lùi: không tính đập vách / dính bẫy
			if uses_gravity() and is_on_floor():
				velocity.y = 4.0
			play_once(&"Hurt", 0.25)
			return Vector3.ZERO
		return (away + _side_dir(to) * 0.5).normalized() * move_speed
	if dist >= ranged_keep - 1.5 and _try_attack(dist):
		return Vector3.ZERO
	if dist > minf(attack_range, ranged_keep + 1.5):
		return to.normalized() * move_speed
	if dist < ranged_keep - 1.0:
		return (away + _side_dir(to) * 0.4).normalized() * move_speed * 0.8
	return _side_dir(to) * move_speed * 0.55 + _separation() * move_speed * 0.4


## Đồng đội "tuyến sau" cần che chắn: quái tầm xa / hỗ trợ, hoặc lớp có `keep_distance` (Rắn tro, Thằn lằn, Mắt Gai…)
func is_backline() -> bool:
	return role == Role.RANGED or role == Role.SUPPORT or "keep_distance" in self


func _nearest_ally(mode: int, radius: float) -> ForestEnemy:
	var now := Time.get_ticks_msec() * 0.001
	var r2 := radius * radius
	if _ally_cache_mode == mode and now < _ally_cache_t:
		if _ally_cache == null:
			return null
		if is_instance_valid(_ally_cache) and _ally_cache.active and _ally_cache.state != State.DEAD \
				and _ally_cache.global_position.distance_squared_to(global_position) < r2:
			return _ally_cache
	_ensure_sep_list()
	var best: ForestEnemy = null
	var bd2 := r2
	var pos := global_position
	for fe in _sep_list:
		if not is_instance_valid(fe) or fe == self or not fe.active or fe.state == State.DEAD:
			continue
		var ok := fe.is_backline() if mode == ALLY_BACKLINE else (fe.role != Role.SUPPORT)
		if not ok:
			continue
		var d2 := fe.global_position.distance_squared_to(pos)
		if d2 < bd2:
			bd2 = d2
			best = fe
	_ally_cache = best
	_ally_cache_mode = mode
	_ally_cache_t = now + 0.35
	return best


## HỘ VỆ: đứng chắn giữa Foxy và đồng đội tuyến sau gần nhất; Foxy vào tầm thì đánh
func _kit_guard(to: Vector3, dist: float) -> Vector3:
	if _try_attack(dist):
		return Vector3.ZERO
	var ward := _nearest_ally(ALLY_BACKLINE, guard_radius)
	if ward == null:
		return to.normalized() * move_speed if dist > attack_range * 0.9 else Vector3.ZERO
	var w := ward.global_position
	var dir := _player.global_position - w
	dir.y = 0.0
	var spot := w + dir.normalized() * minf(2.6, dir.length() * 0.5)
	var d := spot - global_position
	d.y = 0.0
	if d.length() < 0.35:
		return Vector3.ZERO
	return d.normalized() * move_speed * clampf(d.length(), 0.3, 1.2)


## HỖ TRỢ: đứng sau đồng đội gần nhất (phía khuất Foxy), Foxy áp sát thì chạy; lớp con quyết định lúc "đánh"
func _kit_support(to: Vector3, dist: float) -> Vector3:
	var ally := _nearest_ally(ALLY_NON_SUPPORT, 12.0)
	if ally == null:
		return _support_alone_chase(to, dist)
	if dist < support_flee:
		# chạy chậm (0,8 × tốc độ) – để đuổi kịp mà hạ (cách duy nhất dừng quái hỗ trợ)
		return (-to.normalized() + _side_dir(to) * 0.6).normalized() * move_speed * 0.8
	# hành động hỗ trợ không chiếm lượt đánh (giới hạn 2 quái đánh cùng lúc chỉ cho quái đánh trực tiếp)
	if not attack_on_cooldown() and _can_start_attack():
		_set_state(State.WINDUP)
		_windup_start()
		return Vector3.ZERO
	var a := ally.global_position
	var back := a - _player.global_position
	back.y = 0.0
	var spot := a + back.normalized() * support_back
	var d := spot - global_position
	d.y = 0.0
	if d.length() < 0.4:
		return _side_dir(to) * move_speed * 0.15
	return d.normalized() * move_speed * clampf(d.length() / 2.0, 0.3, 1.0) + _separation() * move_speed * 0.4


## Hỗ trợ không còn đồng đội: mặc định đuổi đánh như kiểu cũ (lớp con ghi đè)
func _support_alone_chase(to: Vector3, dist: float) -> Vector3:
	if _try_attack(dist):
		return Vector3.ZERO
	return to.normalized() * move_speed if dist > attack_range * 0.9 else Vector3.ZERO


func _role_on_state(s: State) -> void:
	if role == Role.PACK and _pack_turn == get_instance_id() and s in [State.CHASE, State.STUN, State.RETURN, State.DEAD, State.IDLE]:
		_pack_turn = 0
		_pack_next = Time.get_ticks_msec() + 450
	if role == Role.SKIRMISH and state == State.RECOVER and s == State.CHASE:
		_retreat_t = skirmish_retreat
		_strafe_dir = 1.0 if _rng.randf() < 0.5 else -1.0
		if uses_gravity() and is_on_floor():
			velocity.y = 3.5
	if role == Role.RANGED and state == State.RECOVER and s == State.CHASE:
		_strafe_t = _rng.randf_range(1.2, 1.8)
		_strafe_dir = 1.0 if _rng.randf() < 0.5 else -1.0


## Dây nối phát sáng (Sứa Khiên → quái có khiên, Đèn Hồn → quái được hồi): 2 trụ lồng nhau dùng shader support_beam
## (lõi sáng mảnh + quầng mờ rộng, nhịp sáng chạy dọc dây từ quái hỗ trợ sang đồng đội). `update_tether` kéo giữa 2 điểm.
func make_tether(col: Color, thick := 0.05) -> MeshInstance3D:
	var outer := _beam_cyl(thick * 3.2, SUPPORT_FX.beam_material(col, 0.55))
	outer.top_level = true
	add_child(outer)
	var core := _beam_cyl(thick, SUPPORT_FX.beam_material(col.lightened(0.35), 1.8))
	outer.add_child(core)
	outer.set_meta(&"core", core)
	return outer


func _beam_cyl(r: float, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## `strength` 0..1 nhân độ sáng; `flicker` 0..1 = chập chờn (tia đang hình thành)
func update_tether(mi: MeshInstance3D, a: Vector3, b: Vector3, strength := 1.0, flicker := 0.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.05:
		mi.visible = false
		return
	mi.visible = true
	var up := d / l
	var x := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(up).normalized()
	mi.global_transform = Transform3D(Basis(x, up * l, z), (a + b) * 0.5)
	var core: MeshInstance3D = mi.get_meta(&"core") if mi.has_meta(&"core") else null
	for m in [mi, core]:
		if m == null:
			continue
		var sm := (m as MeshInstance3D).material_override as ShaderMaterial
		sm.set_shader_parameter("beam_len", l)
		sm.set_shader_parameter("flicker", flicker)
	(mi.material_override as ShaderMaterial).set_shader_parameter("intensity", 0.55 * strength)
	if core:
		(core.material_override as ShaderMaterial).set_shader_parameter("intensity", 1.8 * strength)


## Đồng đội (không phải hỗ trợ) trong `r` m
func allies_near(r: float) -> Array:
	var out: Array = []
	if not is_inside_tree():
		return out
	for e in get_tree().get_nodes_in_group("enemy"):
		var fe := e as ForestEnemy
		if fe == null or fe == self or not fe.active or fe.state == State.DEAD or fe.role == Role.SUPPORT:
			continue
		var d := fe.global_position - global_position
		if absf(d.y) < 3.0 and Vector2(d.x, d.z).length() <= r:
			out.append(fe)
	return out
