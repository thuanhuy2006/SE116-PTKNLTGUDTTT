class_name Foxy3D
extends BaseCharacter

## Foxy bản 3D: model `Foxy.glb` (Skeleton3D + AnimationPlayer) cầm kiếm `legendsword.glb`.
##
## Dùng lại kiến trúc của Foxy sprite:
## - `BaseCharacter`: trọng lực + `move_and_slide()`, coyote time, jump buffer, `jump()`, knockback.
## - `FSM` / `FSMState` (scripts/fsm/): node con `States`, tên state viết thường (`fsm.states.idle`).
## - `PlayerState`: `control_jump()`, `is_action_pressed()`... (state 3D kế thừa qua `Foxy3DState`).
## - Node `Health` (`PlayerHealth`) và `HurtArea3D` / `HitArea3D` như player sprite → dùng được với `Level`.
##
## Khác bản sprite:
## - Hướng nhìn là góc quay tự do 360° của `VisualRoot` (không dùng 4 hướng chuỗi + animation `_<hướng>`).
##   Collider là capsule nên thân không cần xoay; chỉ `VisualRoot` (model, kiếm, hitbox) xoay.
## - Di chuyển theo hướng camera đang dùng, có gia tốc / giảm tốc.
## - Animation phát qua `Foxy3DAnimator` (node `Animator`), không qua `change_animation` + hậu tố hướng.

## Phát khi nhát chém trúng một vật / quái (sau khi đã gây tác dụng)
signal attack_landed(target: Node)
## Búa đập xuống đất (đòn 2 Attack_hammer2 hoặc chém lướt búa) – màn boss Rồng dựng đá chắn (MountainBossController)
signal hammer_ground_slam(center: Vector3, facing: Vector3, from_dash: bool)
## Phát khi giá trị Nội Tại (0..20) thay đổi
signal passive_changed(current: int, max_value: int)
## Phát khi giá trị Thể Lực (0..240) thay đổi
signal stamina_changed(current: float, max_value: float)
## Phát khi Nộ (năng lượng chiêu tối thượng R) thay đổi – tích bằng cách hạ quái (ForestEnemy._die)
signal ultimate_charge_changed(current: float, max_value: float)

const PROJECTILE_DEFLECT := preload("res://entities/enemies/projectile_deflect.gd")
const ULTIMATE_STATE := preload("res://entities/player_3d/states/ultimate.gd")
const SKILL_E_STATE := preload("res://entities/player_3d/states/skill_e.gd")
const DASH_STATE := preload("res://entities/player_3d/states/dash.gd")
const ATTACK_DASH_STATE := preload("res://entities/player_3d/states/attack_dash.gd")
const HOLD_STATE := preload("res://entities/player_3d/states/hold.gd")
const KNOCKUP_STATE := preload("res://entities/player_3d/states/knockup.gd")
const FAN_TORNADO_SCRIPT := preload("res://entities/player_3d/fan_tornado.gd")
const FAN_WIND_WAVE_SCRIPT := preload("res://entities/player_3d/fan_wind_wave.gd")
const SWORD_STORM_SCRIPT := preload("res://entities/player_3d/sword_storm.gd")
const HAMMER_SHOCKWAVE_CHAIN_SCRIPT := preload("res://entities/player_3d/hammer_shockwave_chain.gd")
const HAMMER_CRATER_VFX_SCRIPT := preload("res://entities/player_3d/hammer_crater_vfx.gd")
const HAMMER_SLAM_IMPACT_VFX_SCRIPT := preload("res://entities/player_3d/hammer_slam_impact_vfx.gd")
const GUN_BULLET_SCRIPT := preload("res://entities/player_3d/gun_bullet.gd")
const GUN_KAMEHA_BEAM_SCRIPT := preload("res://entities/player_3d/gun_kameha_beam.gd")
const GUN_KAMEHA_CHARGE_VFX_SCRIPT := preload("res://entities/player_3d/gun_kameha_charge_vfx.gd")
const FxBatch := preload("res://components/perf/fx_batch.gd")
const WEAPON_SLASH_TRAIL_SCRIPT := preload("res://entities/player_3d/weapon_slash_trail.gd")
const WIND_VFX_HELPERS := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const DASH_VFX_SCRIPT := preload("res://entities/player_3d/dash_vfx.gd")
const SWORD_GETSUGA_WAVE_SCRIPT := preload("res://entities/player_3d/sword_getsuga_wave.gd")
const PASSIVE_STACK_HUD_SCRIPT := preload("res://entities/player_3d/passive_stack_hud.gd")
const STAMINA_BAR_HUD_SCRIPT := preload("res://entities/player_3d/stamina_bar_hud.gd")
const CAMERA_OCCLUSION_CONTROLLER_SCRIPT := preload("res://components/camera/camera_occlusion_controller.gd")
const COMBAT_FEEL_VFX_SCRIPT := preload("res://entities/player_3d/combat_feel_vfx.gd")
const ENDLESS_COMBAT_MODIFIER_SCRIPT := preload("res://entities/player_3d/endless_combat_modifier.gd")
const HAMMER_THUNDER_AWAKEN_SCRIPT := preload("res://entities/player_3d/hammer_thunder_awaken.gd")
const THUNDER_VFX := preload("res://entities/player_3d/thunder_vfx.gd")
## Tảng đá trồi của Búa: giữ ở đây để ShaderWarmup thấy vật liệu đá (gọi qua class_name thì không thấy → đòn 3 khựng)
const ROCK_WALL_SCRIPT := preload("res://entities/bosses/mountain/dragon_rock_wall.gd")

@export_group("Movement 3D")
## Gia tốc khi có input (m/s²)
@export var acceleration: float = 45.0
## Giảm tốc khi thả phím (m/s²)
@export var deceleration: float = 60.0
## Hệ số điều khiển trên không (0 = không đổi hướng được, 1 = như dưới đất)
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.6
## Tốc độ xoay người về hướng di chuyển (càng lớn càng xoay nhanh)
@export var turn_speed: float = 14.0
## Hệ số tốc độ chạy khi cầm Quạt (riêng cây quạt *1.3 so với tốc độ chạy cơ bản)
@export var fan_movement_speed_mult: float = 1.3
## Hệ số tốc độ đi bộ thường kiểu ZZZ (0.8 tốc độ chuẩn)
@export var normal_move_multiplier: float = 0.8
## Hệ số tốc độ chạy nước rút sau khi Dash kiểu ZZZ (1.1 tốc độ chuẩn)
@export var dash_sprint_multiplier: float = 1.1
@export_group("Combat 3D")
## Tâm và bán kính vùng quét vật thể giải đố (group `tail_hittable`) phía trước mặt, khi chém
@export var strike_distance: float = 1.0
@export var strike_height: float = 0.8
@export var strike_radius: float = 1.0
## Sát thương đòn đánh theo từng loại vũ khí (búa gấp 3 lần kiếm)
## Cân bằng 12/2026 (máu quái ×2,3–3): Kiếm 13 / nhát; Quạt 7 (~0,7× Kiếm, bù bằng khống chế);
## Súng – đạn thường = gun_damage × `gun_bullet_scale` = 4 / viên (0,13 s, băng 20 + nạp 0,85 s → ~22 ST/s đơn mục tiêu),
## đạn cường hóa = gun_damage × `gun_cannonball_scale` × 2,5 = 12,5 nổ lan / 0,675 s (~18 ST/s nhưng trúng cả đám + đẩy);
## chiêu E / chiêu cuối của Súng vẫn tính theo gun_damage; Búa 55 (đánh thường ×0,6 =
## 33 – chậm nên mỗi nhát nặng, ~1,5× Kiếm). Đánh boss nhân thêm `boss_weapon_mult` (giữ nhịp trận boss như trước).
@export var sword_damage: int = 13
@export var fan_damage: int = 7
@export var gun_damage: int = 10
@export var gun_bullet_scale: float = 0.4
@export var gun_cannonball_scale: float = 0.5
@export var hammer_damage: int = 45
## Chiêu kỹ năng theo vũ khí (cân bằng 12/2026 bản 4 – đo bằng tests/skill_damage_audit.gd): gió Hold Quạt = fan_damage ×
## `fan_hold_damage_mult`; sóng chém Hold Kiếm = sword_damage × `sword_hold_wave_mult`; mỗi nổ E Búa = hammer_damage ×
## `hammer_e_mult`
@export var fan_hold_damage_mult: float = 8.7   # 12/2026 bản 5: Hold Quạt cố định ~68 (gió 61 + nhát quạt)
@export var sword_hold_wave_mult: float = 3.2
@export var hammer_e_mult: float = 1.1
## Hệ số sát thương lên boss (node trong group "boss") theo vũ khí đang cầm – HurtArea3D áp
## TẠM TẮT (12/2026): boss nhận đúng sát thương vũ khí như quái thường – cần thì giảm máu boss thay vì nhân hệ số.
## Bật lại `boss_weapon_mult_enabled` để HurtArea3D nhân `boss_weapon_mult` theo vũ khí đang cầm.
@export var boss_weapon_mult_enabled := false
@export var boss_weapon_mult := {&"Sword": 0.8, &"Fan": 2.0, &"Gun": 1.25, &"Hammer": 3.3}
## Chém lướt (Attack_Dash / Hammer_dash / Gun_dash: đang lướt bấm chém). Khi chơi thật còn cần mở ô "dash" của
## Cây kỹ năng (`WeaponSkills`) cho vũ khí đang cầm.
@export var dash_attack_unlocked: bool = true
var _skill_hint_ms := 0
@export_group("Hỗ trợ nhắm khi chém (soft-lock)")
## Vòng tròn ưu tiên 360° kiểu ZZZ quanh Foxy (m): có quái trong phạm vi này thì bỏ qua hướng phím đang giữ,
## tự quay sang quái gần nhất và lướt tới tấn công.
@export var melee_priority_radius: float = 4.5
## Tầm tìm quái ngoài vòng ưu tiên theo hướng bấm (m, tính từ tâm Foxy)
@export var melee_aim_radius: float = 5.5
## Đang giữ phím hướng (ngoài vòng ưu tiên): chỉ xét quái lệch khỏi hướng đó tối đa bấy nhiêu độ
@export var melee_aim_cone_deg: float = 60.0
## Tầm nhắm vật tương tác (dây leo, khúc gỗ, củ rễ…) khi không có quái
@export var melee_aim_object_radius: float = 2.6
## Hút về phía mục tiêu trước lúc vũ khí quét: dừng cách mặt quái bấy nhiêu mét, hút xa nhất bấy nhiêu mét
@export var melee_pull_gap: float = 0.75
@export var melee_pull_max: float = 4.5
@export var melee_pull_max_speed: float = 22.0
## Tầm nhảy parabol tới quái gần nhất khi buông Hold của Búa (m)
@export var hammer_knockup_leap_range: float = 13.0
## Phạm vi phát hiện quái cho chiêu E của Quạt & Búa và mục tiêu Hold Kiếm
@export var skill_e_detect_radius: float = 18.5
@export_group("")
## Tốc độ bay của đạn Súng (m/s)
@export var gun_bullet_speed: float = 42.0
## Tốc độ đẩy lùi của đạn Súng khi bật trạng thái cường hóa (Skill E) (m/s)
@export var gun_enhanced_push_speed: float = 16.0
## Bán kính tự động tìm và nhắm mục tiêu gần nhất khi bắn Súng (m)
@export var gun_auto_aim_radius: float = 10.0
## Súng: mắt công tắc câu đố trong ±góc này trước mặt Foxy được nhắm trước cả quái
@export var gun_switch_cone_deg: float = 30.0
## Số viên đạn tối đa mỗi băng của Súng (hết sẽ tự động reload)
## Tầm bay của đạn thường (m) – 12/2026 bản 6: 30 → 12 để không bắn quái ngoài màn hình / thả diều từ quá xa
@export var gun_bullet_range: float = 12.0
## Đạn đại bác (E Súng bật): mỗi viên tốn chừng này Nội tại; hết Nội tại tự tắt chế độ đại bác. Trúng không cộng Nội tại.
@export var gun_enhanced_shot_cost: int = 1
## Hệ số tầm Súng (đạn, tự ngắm, đạn đại bác, Kameha) – màn đặc biệt đặt tạm (pha 2 boss Đầm lầy: boss bơi xa bè)
var gun_range_mult := 1.0
@export var gun_max_ammo: int = 15
## Khoảng thời gian giữa hai phát bắn khi giữ chuột trái bắn liên thanh (giây)
@export var gun_fire_interval: float = 0.13
## Thời gian giữa 2 phát đạn đại bác parabol khi bật Skill E Súng (1–2 giây/viên)
@export var gun_enhanced_fire_interval: float = 0.675
## Thời gian thực hiện động tác nạp đạn khi bắn hết băng (giây)
@export var gun_reload_duration: float = 0.85
## Tỉ lệ tốc độ di chuyển khi vừa đi vừa bắn Súng
@export var gun_shoot_move_speed_mult: float = 0.55
## Cho phép nhắm bắn Súng theo hướng con trỏ chuột (trên mặt phẳng ngang, độ cao không đổi)
@export var gun_mouse_aim_enabled: bool = true
## Cảm ứng, kéo nút chém để ngắm: quái lệch hướng kéo không quá góc này (độ) thì đạn bẻ nhẹ vào nó (0 = tắt)
@export_range(0.0, 30.0) var gun_touch_assist_deg: float = 7.0
## Cảm ứng: vừa chạm nút thì chờ tối đa ngần này giây xem có kéo ngắm không rồi mới bắn viên đầu
@export_range(0.0, 0.3) var gun_touch_aim_wait: float = 0.1
## Ngưỡng giữ phím E (giây) để phân biệt nhấp E (bật/tắt cường hóa) và giữ E (tụ Kamehameha)
@export var gun_e_hold_threshold: float = 0.18
## Thời gian làm chậm quái sau khi trúng bất kỳ đòn tấn công nào của Búa (giây)
@export var hammer_slow_duration: float = 1.0
## Tỉ lệ tốc độ di chuyển còn lại của quái khi bị Búa làm chậm (0.45 = 45% tốc độ gốc)
@export_range(0.1, 0.95, 0.05) var hammer_slow_multiplier: float = 0.45
@export_group("Fall damage")
## Rơi từ độ cao này (m, tính từ điểm cao nhất lúc ở trên không tới chỗ đáp) trở lên thì mất máu
@export var fall_damage_height: float = 6.0
## Máu mất khi rơi đúng `fall_damage_height`; cứ thêm `fall_damage_step` m thì mất thêm `fall_damage_per_step`
@export var fall_damage_base: int = 10
@export var fall_damage_step: float = 4.0
@export var fall_damage_per_step: int = 5
@export_group("Weapons 3D")
## Scene búa (kéo file .glb/.tscn của búa vào đây). Để trống → tự tìm file .tscn/.glb đầu tiên trong `hammer_folder`.
@export var hammer_scene: PackedScene
@export_dir var hammer_folder: String = "res://assets/models/weapon/hammer"
## Transform cục bộ của búa trong WeaponHolder (scale = 1).
@export var hammer_transform: Transform3D = Transform3D.IDENTITY
## Scene quạt (kéo file .tscn/.glb của quạt vào đây). Để trống → tự tìm file .tscn/.glb đầu tiên trong `fan_folder`.
@export var fan_scene: PackedScene
@export_dir var fan_folder: String = "res://assets/models/weapon/fan"
## Transform cục bộ của quạt trong WeaponHolder (scale = 1).
@export var fan_transform: Transform3D = Transform3D.IDENTITY
## Scene súng (kéo file .tscn/.glb của súng vào đây). Để trống → tự tìm file .tscn/.glb đầu tiên trong `gun_folder`.
@export var gun_scene: PackedScene
@export_dir var gun_folder: String = "res://assets/models/weapon/gun"
## Transform cục bộ của súng trong WeaponHolder (scale = 1).
@export var gun_transform: Transform3D = Transform3D.IDENTITY
@export_group("Ultimate 3D")
## Bán kính collision rộng quanh Foxy3D để tìm quái gần nhất khi bấm Q (m)
@export var ultimate_search_radius: float = 18.0
## Khoảng cách đặt tâm đòn đánh phía trước mặt nếu không có quái nào trong phạm vi (m)
@export var ultimate_fallback_distance: float = 5.0
## Nếu bật: chỉ cho phép bấm Q khi có ít nhất 1 quái trong phạm vi tìm kiếm
@export var ultimate_require_target: bool = false

@export_group("Ultimate Búa – Thần Lôi")
## Thời lượng trạng thái Thần Lôi sau cutscene Ultimate Búa (s): bất tử, x2 sát thương, không tốn nội tại
@export var thunder_awaken_duration: float = 10.0
## Hệ số nhân sát thương mọi đòn trong lúc Thần Lôi
@export var thunder_damage_mult: float = 2.0
## Đánh thường đòn 1: nổ sét trước mặt (khoảng cách tâm nổ, bán kính, sát thương theo tỉ lệ hammer_damage)
@export var thunder_hit1_distance: float = 2.3
@export var thunder_hit1_radius: float = 2.1
@export var thunder_hit1_damage_ratio: float = 0.35
## Đánh thường đòn 2 và chém lướt: nổ sét to hơn
@export var thunder_hit2_distance: float = 2.8
@export var thunder_hit2_radius: float = 3.3
@export var thunder_hit2_damage_ratio: float = 0.6
## Skill E: nhân phạm vi chuỗi nổ (bán kính + độ dài) và sát thương mỗi tia sét giáng xuống mỗi vụ nổ
@export var thunder_e_range_mult: float = 2.0
@export var thunder_e_strike_damage_ratio: float = 0.25
## Hold attack: số tia sét giáng quanh mép vùng tròn, thời gian giáng hết, bán kính nổ và sát thương mỗi tia
@export var thunder_hold_strike_count: int = 14
@export var thunder_hold_storm_duration: float = 1.1
@export var thunder_hold_strike_radius: float = 1.5
@export var thunder_hold_damage_ratio: float = 0.3
@export_group("")
## In log mỗi lần đổi state
@export var debug_fsm: bool = false

@export_group("Chế độ Vô Tận (Endless)")
## Vũ khí được phép đổi sang. Rỗng = mọi vũ khí như Cốt truyện; Endless chỉ cho vũ khí đã mở khóa.
@export var allowed_weapons: Array[StringName] = []
@export_group("")
var _weapon_locked_msg_ms := -10000
## EndlessCombatModifier (entities/player_3d/endless_combat_modifier.gd) khi đang chạy run Endless;
## null ở Cốt truyện → mọi hook Endless trong file này là no-op.
var combat_modifier: Node = null
## Node hiệu ứng Thần Lôi đang chạy (null khi không trong trạng thái này)
var thunder_awaken: Node3D = null
## Bất tử tạm thời trong lúc tuyệt kỹ (vd. cưỡi Rồng Gió của Quạt)
var ult_invulnerable: bool = false
var _thunder_saved_damage: Dictionary = {}

var _target_yaw: float = 0.0
var _spawn_transform: Transform3D
## Điểm cao nhất trong lần ở trên không hiện tại (tính sát thương rơi)
var _air_top_y: float = 0.0
## > 0: đang ở vùng không tính rơi mất máu (ví dụ hố chạy lũ đảo ③ – nhảy thẳng xuống đáy). Vùng tăng / giảm bộ đếm.
var no_fall_damage := 0
var _was_on_floor: bool = true
var _last_pos: Vector3 = Vector3.ZERO
## Bị làm chậm (tơ nhện…): còn bao nhiêu giây
var _player_slow_t: float = 0.0
## TRÚNG ĐỘC (Hổ mang, 12/2026): mất `_poison_dmg` máu mỗi `POISON_TICK` s trong `_poison_t` s – không đẩy lùi, không
## ngắt đòn, không làm chết (dừng ở 1 máu); bất tử / Thần Lôi thì không mất.
const POISON_TICK := 1.0
var _poison_t := 0.0
var _poison_dmg := 0
var _poison_tick_t := 0.0
var _poison_fx: Node3D
const POISON_COLOR := Color(0.72, 0.35, 1.0)
var _player_slow_mult: float = 1.0
var _last_ultimate_target_id: int = 0
## Quái mục tiêu gần nhất vừa được chọn khi kích hoạt Ultimate (lưu qua instance_id để an toàn khi quái bị xóa)
var last_ultimate_target: Node3D:
	get:
		if _last_ultimate_target_id != 0 and is_instance_id_valid(_last_ultimate_target_id):
			var obj := instance_from_id(_last_ultimate_target_id)
			if obj != null and is_instance_valid(obj):
				return obj as Node3D
		return null
	set(value):
		if value != null and is_instance_valid(value):
			_last_ultimate_target_id = value.get_instance_id()
		else:
			_last_ultimate_target_id = 0
var is_camera_locked: bool = false
var locked_camera_pos: Vector3 = Vector3.ZERO
## Đang lia camera xem sự kiện (CameraFocus): khóa điều khiển, Foxy không nhận sát thương
var cinematic_lock: bool = false
## Bật tạm trong lúc trừ máu không gây khựng (nhịp cháy của BurnStatus) – _on_health_changed không vào state Hurt
var suppress_hurt_state: bool = false
## PlayerHealth.seep bật quanh lúc trừ máu êm (sương ngấm): không khựng, không chớp đỏ, không đứng hình / rung camera – chỉ thanh máu tụt
var quiet_hp_loss: bool = false
## Tắt để bỏ qua mọi lần lia camera (autotest)
var camera_focus_enabled := true
## Điều khiển cảm ứng (TouchHost bật): bỏ qua chuột trái đọc thẳng và ngắm Súng theo chuột – trên điện thoại chuột là
## chạm giả lập, chạm nút nào cũng thành "bấm chuột"
var touch_mode := false
## Đang giữ nút chém trên màn hình cảm ứng (TouchHost) – như giữ chuột trái: đòn Hold
var touch_attack_held := false
## Hướng kéo nút chém trên màn hình (TouchHost; dài 1, x phải – y xuống): Súng bắn theo hướng này. ZERO = không kéo →
## Súng tự nhắm như thường. Giữ tới lần nhấn nút sau.
var touch_aim := Vector2.ZERO
var _focus_queue: Array = []
## Lia camera (CameraFocus): thời gian lướt đi / về và thời gian dừng tối thiểu (12/2026 – trước 1,1 s / không có tối thiểu)
const FOCUS_TRAVEL := 1.4
const FOCUS_MIN_HOLD := 2.5
var _focus_traveling := false
var _focus_text_hold := 0.0
var _focusing := false
## Tên vũ khí đang cầm: &"Sword" (phím 1, mặc định), &"Fan" (phím 2/3), hoặc &"Hammer" (phím 4)
var current_weapon: StringName = WEAPON_SWORD
## Nhát Quạt thường đẩy quái lùi với vận tốc này (m/s, quái nhỏ ~3 m; quái vừa ×0,65) – xem ForestEnemy.weapon_react
var fan_swing_push := 17.0
var _pending_hold_time: float = 0.0
var _fan_sweep_hit_ids: Dictionary = {}
var _hammer_swing_hit_ids: Dictionary = {}
var weapon_trail: WeaponSlashTrail = null
var last_hammer_crater: Node3D = null
var last_hammer_impact_vfx: Node3D = null
var last_getsuga_wave: Node3D = null
var is_sprinting: bool = false
var _has_mouse_aim: bool = false
var _test_mouse_pos_override: Vector2 = Vector2(-1.0, -1.0)
var _last_sword_knockup_target_id: int = 0
var last_sword_knockup_target: Node3D:
	get:
		if _last_sword_knockup_target_id != 0 and is_instance_id_valid(_last_sword_knockup_target_id):
			var obj_ref := instance_from_id(_last_sword_knockup_target_id)
			if obj_ref != null and is_instance_valid(obj_ref):
				return obj_ref as Node3D
		return null
	set(value):
		if value != null and is_instance_valid(value):
			_last_sword_knockup_target_id = value.get_instance_id()
		else:
			_last_sword_knockup_target_id = 0

## Trạng thái rung màn hình (Screen Shake)
var screen_shake_timer: float = 0.0
var screen_shake_duration: float = 0.0
var screen_shake_intensity: float = 0.0
var screen_shake_frequency: float = 45.0
var current_screen_shake_offset: Vector2 = Vector2.ZERO
var last_screen_shake_intensity: float = 0.0
var last_screen_shake_duration: float = 0.0

const WEAPON_SWORD := &"Sword"
const WEAPON_FAN := &"Fan"
const WEAPON_GUN := &"Gun"
const WEAPON_HAMMER := &"Hammer"

@export_group("Nội Tại (Passive Stacks)")
## Số nội tại tối đa (UI hiển thị 10 vòng: 1..10 sáng trong, 11..20 sáng viền ngoài)
@export var max_passive: int = 20
## Tự động gắn UI demo 10 hình tròn Nội Tại lên CanvasLayer của người chơi
@export var show_passive_hud: bool = true
## Nội tại cộng mỗi đòn đánh thường trúng mục tiêu theo từng vũ khí (đòn cuối combo nhân đôi)
@export var passive_gain_per_weapon: Dictionary = {
	WEAPON_SWORD: 3,
	WEAPON_FAN: 3,
	WEAPON_GUN: 1,
	WEAPON_HAMMER: 5,
}
## Chi phí nội tại tiêu thụ khi dùng Hold theo từng vũ khí
@export var passive_hold_cost_per_weapon: Dictionary = {
	WEAPON_SWORD: 8,
	WEAPON_FAN: 8,
	WEAPON_GUN: 8,
	WEAPON_HAMMER: 8,
}
## Chi phí nội tại tiêu thụ khi dùng Skill E theo từng vũ khí
@export var passive_e_cost_per_weapon: Dictionary = {
	WEAPON_SWORD: 6,
	WEAPON_FAN: 6,
	WEAPON_GUN: 6,
	WEAPON_HAMMER: 6,
}
## Nội tại tự hồi theo thời gian (cốt truyện; Endless giữ luật riêng): +1 mỗi `passive_regen_interval` giây
## (0 = tắt). Đánh trúng vẫn cộng thêm theo `passive_gain_per_weapon`.
@export var passive_regen_interval: float = 1.5
@export_group("")

var passive_stacks: int = 0
var _passive_regen_t: float = 0.0
var passive_hud: Control = null
var _passive_swing_seq: int = 0
var _active_normal_swing_id: int = 0
var _active_normal_passive_gain: int = 0
var _awarded_passive_swings: Dictionary = {}

@export_group("Thể Lực (Stamina - Kiểu Genshin)")
## Thể lực tối đa (mặc định 60, hiển thị 1 thanh vòng cung kiểu Genshin)
@export var max_stamina: float = 60.0
## Lượng thể lực tiêu hao mỗi lần Dash
@export var stamina_dash_cost: float = 10.0
## Lượng thể lực tiêu hao mỗi giây khi chạy nhanh (sau Dash)
@export var stamina_sprint_cost_per_sec: float = 10.0
## Tốc độ hồi thể lực mỗi giây khi ngừng tiêu hao
@export var stamina_regen_per_sec: float = 25.0
## Độ trễ (giây) sau khi tiêu hao thể lực trước khi bắt đầu hồi phục
@export var stamina_regen_delay: float = 0.8
## Tự động gắn thanh Thể Lực kiểu Genshin lên CanvasLayer
@export var show_stamina_hud: bool = true
@export_group("")

var stamina: float = 60.0
var stamina_hud: Control = null
var _stamina_regen_delay_timer: float = 0.0
var combat_vfx: Node = null

## Trạng thái cường hóa của Súng (nhấp E): xung quanh cây súng phát sáng, đạn bắn ra có tác dụng đẩy lùi
var is_gun_enhanced: bool = false
## Đạn còn lại trong băng (tối đa `gun_max_ammo` = 20, hết 0 sẽ reload)
var gun_ammo: int = 20
var is_reloading_gun: bool = false
var gun_reload_count: int = 0
## Trạng thái tụ lực ở đầu nòng súng khi giữ E (`Hold_gun`)
var is_gun_barrel_glowing: bool = false
## Trạng thái ánh sáng tương phản (hạ sáng môi trường + ánh sáng xanh rọi phía trước) khi Kameha
var is_gun_kameha_lighting_active: bool = false
var _gun_e_tracking: bool = false
var _gun_e_elapsed: float = 0.0
var _saved_dir_lights: Array = []
var _saved_env: WorldEnvironment = null
var _saved_ambient_energy: float = -1.0
var _saved_bg_energy: float = -1.0
var _kameha_front_light: OmniLight3D = null
var _kameha_env_bounce_light: OmniLight3D = null
var gun_enhance_aura_node: Node3D = null
var gun_barrel_glow_node: Node3D = null
var _gun_enhance_overlay_mat: StandardMaterial3D = null
var _last_gun_target_id: int = 0
var last_gun_target: Node3D:
	get:
		if _last_gun_target_id != 0 and is_instance_id_valid(_last_gun_target_id):
			var obj_ref := instance_from_id(_last_gun_target_id)
			if obj_ref != null and is_instance_valid(obj_ref):
				return obj_ref as Node3D
		return null
	set(value):
		if value != null and is_instance_valid(value):
			_last_gun_target_id = value.get_instance_id()
		else:
			_last_gun_target_id = 0

@onready var visual_root: Node3D = $VisualRoot
@onready var animator: Foxy3DAnimator = $Animator
@onready var weapon_holder: WeaponHolder = $VisualRoot/RightHandAttachment/WeaponHolder
@onready var sword_hitbox: HitArea3D = $VisualRoot/SwordHitbox
@onready var sword_hitbox_shape: CollisionShape3D = $VisualRoot/SwordHitbox/CollisionShape3D
@onready var fan_hitbox: HitArea3D = get_node_or_null("VisualRoot/RightHandAttachment/WeaponHolder/FanHitbox")
@onready var fan_hitbox_shape: CollisionShape3D = get_node_or_null("VisualRoot/RightHandAttachment/WeaponHolder/FanHitbox/CollisionShape3D")
@onready var hurt_area: HurtArea3D = $HurtArea3D
@onready var health_node: PlayerHealth = $Health
@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot")


func _init() -> void:
	# Tốc độ chạy của Foxy3D (×1.5 so với mặc định 6.0 của BaseCharacter)
	base_movement_speed = 9.0


func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	_refresh_movement_speed()
	_spawn_transform = global_transform
	_target_yaw = visual_root.rotation.y
	set_sword_active(false)
	_setup_weapon_trail()
	_setup_weapons()
	# Vật tương tác được (group tail_hittable) sáng nhẹ khi Foxy đứng gần
	var hl := InteractHighlight.new()
	hl.name = "InteractHighlight"
	add_child(hl)
	var occ := CAMERA_OCCLUSION_CONTROLLER_SCRIPT.new()
	occ.name = "CameraOcclusionController"
	add_child(occ)
	add_state_node("Ultimate", ULTIMATE_STATE)
	add_state_node("Skill_E", SKILL_E_STATE)
	add_state_node("Dash", DASH_STATE)
	add_state_node("Attack_Dash", ATTACK_DASH_STATE)
	add_state_node("Hold", HOLD_STATE)
	add_state_node("Knockup", KNOCKUP_STATE)

	health_node.max_hp = max_health
	health_node.hp = max_health   # Health._ready chạy trước nên phải đặt lại máu theo max_health của màn
	health = max_health
	health_node.changed.connect(_on_health_changed)
	health_node.died.connect(_on_died)
	hurt_area.hurt.connect(_on_hurt)
	sword_hitbox.hitted.connect(func(area: Area3D) -> void: attack_landed.emit(area))
	if fan_hitbox != null:
		# 12/2026: vùng Quạt vật lý KHÔNG tự gây sát thương mỗi lần quái lọt vào (quái bị đẩy ra rồi lọt lại → 1 nhát
		# tính 2–3 lần, Quạt thực tế 15 / nhát). Gộp chung danh sách đã trúng của `sweep_fan_hitbox`: mỗi quái 1 lần / nhát.
		if fan_hitbox.area_entered.is_connected(fan_hitbox._on_area_entered):
			fan_hitbox.area_entered.disconnect(fan_hitbox._on_area_entered)
		fan_hitbox.area_entered.connect(_on_fan_area_entered)
	attack_landed.connect(_on_attack_landed_passive)
	attack_landed.connect(_on_attack_landed_combat_vfx)
	_setup_passive_hud()
	stamina = max_stamina
	_setup_stamina_hud()
	_setup_combat_vfx()
	hammer_ground_slam.connect(_on_hammer_ground_slam_rock)

	fsm = FSM.new(self, $States, $States/Idle, debug_fsm)
	super._ready()
	_attach_endless_modifier()
	if not Engine.is_editor_hint():
		_prewarm_vfx()


## Dựng sẵn mesh hiệu ứng Quạt / Búa lúc vào màn (giữ trong WindVfxHelpers, các lần sau không tốn) – trước 12/2026 dựng
## ngay lúc tung chiêu làm khựng 16–60 ms trên điện thoại
func _prewarm_vfx() -> void:
	FAN_WIND_WAVE_SCRIPT.prewarm()
	FAN_TORNADO_SCRIPT.prewarm()
	var kn := get_node_or_null("States/Knockup")
	for t in [1, 2, 3]:
		var r: Variant = kn.get("hammer_tier%d_radius" % t) if kn != null else null
		HAMMER_CRATER_VFX_SCRIPT.prewarm(t, float(r) if r != null else [4.2, 5.6, 7.5][t - 1])


## Run Endless đang chạy (EndlessRunManager.is_active) → gắn EndlessCombatModifier. Cốt truyện: không làm gì.
## Tra autoload qua cây (không dùng định danh toàn cục) để chạy được cả khi test bằng --script.
func _attach_endless_modifier() -> void:
	if combat_modifier != null or not is_inside_tree():
		return
	var erm := get_tree().root.get_node_or_null("EndlessRunManager")
	if erm == null or not bool(erm.get("is_active")):
		return
	var mod: Node = ENDLESS_COMBAT_MODIFIER_SCRIPT.new()
	mod.name = "EndlessCombatModifier"
	add_child(mod)
	mod.call("setup", self, erm)


func _exit_tree() -> void:
	set_gun_kameha_lighting(false)


## Giải phóng FSM (Node không nằm trong cây) khi Foxy bị xóa hẳn – KHÔNG làm ở _exit_tree: màn có thể chỉ tạm tách khỏi
## cây rồi gắn lại (RegionTravel giữ map rừng trong bộ nhớ khi sang màn boss)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and fsm != null and is_instance_valid(fsm) and fsm.get_parent() == null:
		fsm.free()


# --- Hệ thống Thể Lực (Stamina - Max 240, Dash -10, Chạy -5/s) ---

func _setup_stamina_hud() -> void:
	if not show_stamina_hud:
		return
	var layer := CanvasLayer.new()
	layer.name = "StaminaHUD"
	layer.layer = 10
	var hud := STAMINA_BAR_HUD_SCRIPT.new()
	hud.name = "StaminaBarHUD"
	hud.target_node = self
	layer.add_child(hud)
	add_child(layer)
	stamina_hud = hud
	hud.set_stamina(stamina, max_stamina)


func get_stamina() -> float:
	return stamina


func set_stamina(value: float) -> void:
	var clamped := clampf(value, 0.0, max_stamina)
	var changed := not is_equal_approx(stamina, clamped)
	stamina = clamped
	if stamina <= 0.0 and is_sprinting:
		set_sprinting(false)
	if stamina_hud != null and is_instance_valid(stamina_hud):
		stamina_hud.set_stamina(stamina, max_stamina)
	if changed:
		stamina_changed.emit(stamina, max_stamina)


func add_stamina(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var before := stamina
	set_stamina(stamina + amount)
	return stamina - before


func spend_stamina(amount: float) -> bool:
	if amount <= 0.0:
		return true
	_stamina_regen_delay_timer = maxf(_stamina_regen_delay_timer, stamina_regen_delay)
	if stamina + 0.0001 < amount:
		set_stamina(0.0)
		return false
	set_stamina(stamina - amount)
	return true


func can_dash() -> bool:
	if not super.can_dash():
		return false
	return stamina + 0.0001 >= stamina_dash_cost


func consume_dash() -> void:
	super.consume_dash()
	spend_stamina(stamina_dash_cost)
	if combat_modifier != null:
		combat_modifier.call("on_dash_near_enemy")


func notify_dash_blocked_if_low_stamina() -> void:
	if _dash_cd <= 0.0 and (is_on_floor() or air_dash_ready) and stamina + 0.0001 < stamina_dash_cost:
		if is_action_just_pressed("dash") and stamina_hud != null and is_instance_valid(stamina_hud):
			stamina_hud.notify_insufficient_stamina()
			Sfx.play(&"stamina_empty", -2.0, 0.04)


func _is_sprint_stamina_draining() -> bool:
	if not is_sprinting:
		return false
	if fsm == null or fsm.current_state == null:
		return false
	var sname := String(fsm.current_state.name).to_lower()
	if sname not in ["move", "jump", "fall"]:
		return false
	return get_move_direction() != Vector3.ZERO


func _update_stamina(delta: float) -> void:
	if delta <= 0.0:
		return
	if is_dead():
		if is_sprinting:
			set_sprinting(false)
		return
	if _is_sprint_stamina_draining():
		var drain := stamina_sprint_cost_per_sec * delta
		if drain > 0.0:
			spend_stamina(drain)
		if stamina <= 0.0:
			set_sprinting(false)
		return
	if fsm != null and fsm.current_state != null and String(fsm.current_state.name).to_lower() == "dash":
		return
	if _stamina_regen_delay_timer > 0.0:
		_stamina_regen_delay_timer = maxf(_stamina_regen_delay_timer - delta, 0.0)
		return
	if stamina < max_stamina and stamina_regen_per_sec > 0.0:
		set_stamina(stamina + stamina_regen_per_sec * delta)


# --- Hệ thống Nội Tại (Max 20, UI 10 hình tròn) ---

func _setup_passive_hud() -> void:
	if not show_passive_hud:
		return
	var layer := CanvasLayer.new()
	layer.name = "PassiveHUD"
	layer.layer = 10
	var hud := PASSIVE_STACK_HUD_SCRIPT.new()
	hud.name = "PassiveStackHUD"
	layer.add_child(hud)
	add_child(layer)
	passive_hud = hud
	hud.set_passive(passive_stacks, max_passive)


## Nộ (chiêu R): đầy `ultimate_charge_max` mới tung được chiêu; dùng xong về 0. Tắt
## `ultimate_requires_charge` để thử chiêu không cần tích (test, debug).
@export var ultimate_charge_max: float = 100.0
@export var ultimate_requires_charge: bool = true
var ultimate_charge: float = 0.0
var _ult_hint_cd_ms: int = -10000


## Nộ tích theo sát thương gây ra cho quái / boss (HurtArea3D.take_damage gọi `gain_ultimate_from_hit`):
## mỗi đòn = clamp(sát thương × `ult_charge_per_damage`, min, max); trúng boss × `ult_charge_boss_mult`.
## Không tích trong lúc / ngay sau chiêu R (`ult_charge_lockout` giây); mỗi khung hình tối đa `ult_charge_frame_cap`.
@export var ult_charge_per_damage: float = 0.1
@export var ult_charge_hit_min: float = 0.4
@export var ult_charge_hit_max: float = 3.0
@export var ult_charge_boss_mult: float = 2.5
@export var ult_charge_frame_cap: float = 6.0
@export var ult_charge_lockout: float = 1.5
## Bất tử thêm sau khi chiêu R kết thúc (s) – tránh dính đòn ngay khung hình trả quyền điều khiển
@export var ult_immune_grace: float = 0.6
var _ult_lock_t: float = 0.0
var _ult_immune_t: float = 0.0
var _ult_hit_frame: int = -1
var _ult_hit_frame_sum: float = 0.0


func _in_ultimate_state() -> bool:
	return fsm != null and fsm.current_state != null and String(fsm.current_state.name).to_lower() == "ultimate"


func gain_ultimate_from_hit(damage: float, is_boss: bool = false) -> void:
	if damage <= 0.0 or combat_modifier != null or is_dead():
		return
	if _ult_lock_t > 0.0 or _in_ultimate_state() or is_thunder_awakened():
		return
	var g := clampf(damage * ult_charge_per_damage, ult_charge_hit_min, ult_charge_hit_max)
	var cap := ult_charge_frame_cap * 60.0 / Engine.physics_ticks_per_second   # trần theo khung vật lý 60 Hz
	if is_boss:
		g *= ult_charge_boss_mult
		cap *= ult_charge_boss_mult
	var f := Engine.get_physics_frames()
	if f != _ult_hit_frame:
		_ult_hit_frame = f
		_ult_hit_frame_sum = 0.0
	g = minf(g, cap - _ult_hit_frame_sum)
	if g <= 0.0:
		return
	_ult_hit_frame_sum += g
	add_ultimate_charge(g)


func _update_passive_regen(delta: float) -> void:
	if _in_ultimate_state():
		_ult_lock_t = ult_charge_lockout
		_ult_immune_t = ult_immune_grace
	else:
		_ult_lock_t = maxf(_ult_lock_t - delta, 0.0)
		_ult_immune_t = maxf(_ult_immune_t - delta, 0.0)
	if passive_regen_interval <= 0.0 or combat_modifier != null or is_dead():
		return
	if passive_stacks >= max_passive:
		_passive_regen_t = 0.0
		return
	_passive_regen_t += delta
	if _passive_regen_t >= passive_regen_interval:
		_passive_regen_t -= passive_regen_interval
		add_passive(1)


func set_ultimate_charge(value: float) -> void:
	var v := clampf(value, 0.0, ultimate_charge_max)
	if is_equal_approx(v, ultimate_charge):
		return
	var filled := ultimate_charge < ultimate_charge_max and v >= ultimate_charge_max
	ultimate_charge = v
	if filled and skill_ok("ult", current_weapon, false):   # chưa học R thì không báo
		Sfx.play(&"ult_ready", -2.0, 0.0)
	ultimate_charge_changed.emit(ultimate_charge, ultimate_charge_max)


func add_ultimate_charge(amount: float) -> void:
	# Endless: Nộ chỉ tích theo luật của EndlessCombatModifier (đòn thường / Skill E / Hold / mất máu)
	if combat_modifier != null and not bool(combat_modifier.get("allow_ult_charge")):
		return
	if amount > 0.0:
		set_ultimate_charge(ultimate_charge + amount)


func is_ultimate_ready() -> bool:
	return not ultimate_requires_charge or ultimate_charge >= ultimate_charge_max


func get_passive() -> int:
	return passive_stacks


func set_passive(value: int) -> void:
	var clamped := clampi(value, 0, max_passive)
	if passive_stacks == clamped:
		if passive_hud != null and is_instance_valid(passive_hud):
			passive_hud.set_passive(passive_stacks, max_passive)
		return
	passive_stacks = clamped
	if passive_hud != null and is_instance_valid(passive_hud):
		passive_hud.set_passive(passive_stacks, max_passive)
	passive_changed.emit(passive_stacks, max_passive)


func add_passive(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := passive_stacks
	set_passive(passive_stacks + amount)
	return passive_stacks - before


func spend_passive(amount: int) -> bool:
	if amount <= 0 or is_thunder_awakened():
		return true
	if passive_stacks < amount:
		set_passive(0)
		return false
	set_passive(passive_stacks - amount)
	return true


func get_passive_gain_for_hit(weapon: StringName = current_weapon, is_combo_finisher: bool = false) -> int:
	var base := int(passive_gain_per_weapon.get(weapon, 3))
	var gain := base * (2 if is_combo_finisher else 1)
	if combat_modifier != null:
		gain = int(combat_modifier.call("modify_passive_gain", weapon, gain))
	return gain


func get_passive_hold_cost(weapon: StringName = current_weapon) -> int:
	if is_thunder_awakened():
		return 0
	var cost: int
	if weapon == WEAPON_GUN:
		cost = max_passive if is_gun_enhanced else (max_passive / 2)
	else:
		cost = maxi(0, int(passive_hold_cost_per_weapon.get(weapon, 8)))
	if combat_modifier != null:
		cost = int(combat_modifier.call("modify_hold_cost", weapon, cost))
	return cost


func get_passive_e_cost(weapon: StringName = current_weapon) -> int:
	if is_thunder_awakened():
		return 0
	var cost := maxi(0, int(passive_e_cost_per_weapon.get(weapon, 6)))
	if combat_modifier != null:
		cost = int(combat_modifier.call("modify_e_cost", weapon, cost))
	return cost


func can_afford_hold_passive(weapon: StringName = current_weapon) -> bool:
	return skill_ok("hold", weapon, false) and passive_stacks >= get_passive_hold_cost(weapon)


func can_afford_e_passive(weapon: StringName = current_weapon) -> bool:
	return skill_ok("e", weapon) and passive_stacks >= get_passive_e_cost(weapon)


# ---------- Cây kỹ năng (WeaponSkills) ----------

## Kỹ năng `id` của vũ khí đã mở chưa ("e", "dash", "hold", "ult"…). `hint` – chưa mở thì nhắc trên HUD (tối đa 1 lần / 2 s).
func skill_ok(id: String, weapon: StringName = current_weapon, hint := true) -> bool:
	if WeaponSkills.is_unlocked(weapon, id):
		return true
	if hint and is_inside_tree():
		var now := Time.get_ticks_msec()
		if now - _skill_hint_ms > 2000:
			_skill_hint_ms = now
			var nd := WeaponSkills.node(weapon, id)
			get_tree().call_group("hud", "flash_message", "Chưa mở %s – mở trong Cây kỹ năng (K)" % str(nd.get("name", id)), 1.8)
	return false


func begin_normal_attack_swing(is_combo_finisher: bool = false) -> int:
	_passive_swing_seq += 1
	_active_normal_swing_id = _passive_swing_seq
	_active_normal_passive_gain = get_passive_gain_for_hit(current_weapon, is_combo_finisher)
	if combat_modifier != null:
		if combat_modifier.has_method("notify_normal_swing"):
			combat_modifier.call("notify_normal_swing", is_combo_finisher)
		if is_combo_finisher:
			combat_modifier.call("on_combo_finisher")
	return _active_normal_swing_id


func get_active_normal_swing_id() -> int:
	return _active_normal_swing_id


func get_active_normal_passive_gain() -> int:
	return _active_normal_passive_gain


func award_normal_attack_passive(swing_id: int, amount: int) -> bool:
	if swing_id <= 0 or amount <= 0:
		return false
	if _awarded_passive_swings.has(swing_id):
		return false
	_awarded_passive_swings[swing_id] = true
	if _awarded_passive_swings.size() > 64:
		var keys := _awarded_passive_swings.keys()
		for k in range(keys.size() - 64):
			_awarded_passive_swings.erase(keys[k])
	if combat_modifier != null and combat_modifier.has_method("passive_gain_carry"):
		amount += int(combat_modifier.call("passive_gain_carry"))
	add_passive(amount)
	return true


func _on_attack_landed_passive(_target: Node) -> void:
	if current_weapon == WEAPON_GUN:
		return
	if fsm == null or fsm.current_state == null or not fsm.states.has("attack"):
		return
	if fsm.current_state != fsm.states.attack:
		return
	if _active_normal_swing_id > 0 and _active_normal_passive_gain > 0:
		award_normal_attack_passive(_active_normal_swing_id, _active_normal_passive_gain)


func _physics_process(delta: float) -> void:
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	if is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	super._physics_process(delta)
	_update_stamina(delta)
	_update_passive_regen(delta)
	_update_fall_damage()
	if _poison_t > 0.0:
		_update_poison(delta)
	if _player_slow_t > 0.0:
		_player_slow_t -= delta
		if _player_slow_t <= 0.0:
			_player_slow_mult = 1.0
			_refresh_movement_speed()
	_update_facing(delta)
	_update_gun_e_hold(delta)
	_update_screen_shake(delta)


func apply_poison(dmg_per_tick: int, secs: float) -> void:
	var fresh := _poison_t <= 0.0
	if fresh:
		_poison_tick_t = POISON_TICK * 0.5   # nhịp độc đầu tiên sau nửa giây
		_poison_dmg = 0
	_poison_t = maxf(_poison_t, secs)
	_poison_dmg = maxi(_poison_dmg, dmg_per_tick)
	trigger_poison_screen_effect(0.8)
	_set_poison_fx(true)
	if fresh:
		get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * 2.6, "TRÚNG ĐỘC!", POISON_COLOR, 20)


func is_poisoned() -> bool:
	return _poison_t > 0.0


## Mất máu KHÔNG đẩy lùi / không ngắt / không khung bất tử (độc, vũng độc…). Không làm chết: dừng ở 1 máu.
func take_dot_damage(amount: int, show_number := true) -> void:
	var h := get_node_or_null("Health")
	if h == null or amount <= 0 or bool(h.get("immune")) or is_damage_immune():
		return
	var cur := int(h.get("hp"))
	if cur <= 1:
		return
	var nh := maxi(cur - amount, 1)
	h.set("hp", nh)
	h.emit_signal("changed", nh, int(h.get("max_hp")))
	if show_number:
		get_tree().call_group("hud", "pop_damage", global_position + Vector3.UP * 2.2, float(cur - nh), "-", POISON_COLOR, 18)


func _update_poison(delta: float) -> void:
	_poison_t -= delta
	_poison_tick_t -= delta
	trigger_poison_screen_effect(0.3)   # viền độc giữ suốt lúc trúng độc
	if _poison_fx:
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 6.0)
		(_poison_fx.get_node("Ring") as Node3D).scale = Vector3.ONE * (0.9 + 0.15 * k)
		(_poison_fx.get_node("Light") as OmniLight3D).light_energy = 0.8 + 0.8 * k
	if _poison_tick_t <= 0.0:
		_poison_tick_t = POISON_TICK
		take_dot_damage(_poison_dmg)
		if _poison_fx:
			(_poison_fx.get_node("Bubbles") as CPUParticles3D).restart()
	if _poison_t <= 0.0:
		_poison_dmg = 0
		_set_poison_fx(false)


## Hiệu ứng trúng độc quanh Foxy: bọt tím sủi lên, vòng tím dưới chân nhịp đập, đèn tím (bật / tắt theo trạng thái)
func _set_poison_fx(on: bool) -> void:
	if not on:
		if _poison_fx:
			_poison_fx.queue_free()
			_poison_fx = null
		return
	if _poison_fx:
		return
	_poison_fx = Node3D.new()
	_poison_fx.name = "PoisonFX"
	add_child(_poison_fx)
	var bub := CPUParticles3D.new()
	bub.name = "Bubbles"
	bub.amount = 34
	bub.lifetime = 1.1
	bub.preprocess = 0.5
	bub.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bub.emission_sphere_radius = 0.55
	bub.position = Vector3(0, 0.9, 0)
	bub.direction = Vector3.UP
	bub.spread = 25.0
	bub.gravity = Vector3(0, 1.6, 0)
	bub.initial_velocity_min = 0.4
	bub.initial_velocity_max = 1.1
	bub.scale_amount_min = 0.6
	bub.scale_amount_max = 1.3
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	sm.radial_segments = 8
	sm.rings = 4
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(POISON_COLOR.r, POISON_COLOR.g, POISON_COLOR.b, 0.85)
	bm.vertex_color_use_as_albedo = true
	sm.material = bm
	bub.mesh = sm
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.6, 1.0, 1.0))
	grad.set_color(1, Color(0.55, 0.2, 0.85, 0.0))
	bub.color_ramp = grad
	_poison_fx.add_child(bub)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.78
	tm.rings = 24
	tm.ring_segments = 4
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(POISON_COLOR.r, POISON_COLOR.g, POISON_COLOR.b, 0.7)
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0, 0.06, 0)
	_poison_fx.add_child(ring)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = POISON_COLOR
	light.omni_range = 2.6
	light.light_energy = 1.2
	light.position = Vector3(0, 1.1, 0)
	_poison_fx.add_child(light)


## Bật/tắt trạng thái chạy nước rút sau Dash (ZZZ: 0.8x bình thường, 1.1x sau Dash tới khi dừng hẳn)
func set_sprinting(active: bool) -> void:
	if active and stamina <= 0.0:
		active = false
	if is_sprinting == active:
		return
	is_sprinting = active
	_refresh_movement_speed()


func get_move_speed_multiplier() -> float:
	return dash_sprint_multiplier if is_sprinting else normal_move_multiplier


## Tốc độ chạy chuẩn theo vũ khí đang cầm (riêng Quạt * fan_movement_speed_mult) và hệ số ZZZ (0.8 / 1.1)
func get_weapon_movement_speed() -> float:
	var endless_mult := float(combat_modifier.get("move_speed_mult")) if combat_modifier != null else 1.0
	return base_movement_speed * (fan_movement_speed_mult if current_weapon == WEAPON_FAN else 1.0) * get_move_speed_multiplier() * endless_mult


## Hệ số tốc độ đánh (Endless: Thẻ Chỉ số / Trang bị / Thiên Phú); Cốt truyện luôn 1.0.
func get_attack_speed_mult() -> float:
	return float(combat_modifier.call("get_attack_speed_mult")) if combat_modifier != null else 1.0


## Loại đòn Foxy đang ra (Endless) – đòn bay ghi lại lúc sinh ra để báo đúng khi trúng. Cốt truyện: "".
func current_hit_kind() -> String:
	return String(combat_modifier.call("_attack_kind")) if combat_modifier != null else ""


## Bọc quanh `take_damage` của đòn bay / lốc: sát thương tính theo `kind` + `weapon` của chiêu, không theo trạng thái Foxy.
func begin_hit_source(kind: String, weapon: StringName) -> void:
	if combat_modifier != null and kind != "":
		combat_modifier.call("begin_hit_source", kind, weapon)


func end_hit_source() -> void:
	if combat_modifier != null:
		combat_modifier.call("end_hit_source")


## Tham số chiêu theo Thiên Phú Endless (bán kính, thời lượng...); Cốt truyện trả nguyên `base`.
func _endless_param(key: StringName, base: float) -> float:
	return float(combat_modifier.call("adjust_param", key, base)) if combat_modifier != null else base


func _refresh_movement_speed() -> void:
	var slow_mult := _player_slow_mult if _player_slow_t > 0.0 else 1.0
	movement_speed = get_weapon_movement_speed() * slow_mult


## Làm chậm Foxy `secs` giây (tơ nhện quấn chân): tốc độ chạy = tốc độ theo vũ khí × `mult`
func apply_player_slow(mult: float, secs: float) -> void:
	_player_slow_mult = clampf(mult, 0.1, 1.0)
	_player_slow_t = maxf(_player_slow_t, secs)
	_refresh_movement_speed()


func is_slowed() -> bool:
	return _player_slow_t > 0.0


## Rơi cao thì mất máu (GDD: rơi không về checkpoint, chỉ trừ một lượng máu).
## Đo từ điểm cao nhất lúc ở trên không → nhảy thường trên mặt phẳng không tính. Bị dịch chuyển (hồi sinh, cutscene)
## thì đo lại từ chỗ mới.
func _update_fall_damage() -> void:
	var pos := global_position
	var on_floor := is_on_floor()
	# Chiêu treo người trên không (Búa E, chiêu cuối) thì đo lại; lướt trên không vẫn rơi → không xóa độ cao đã rơi
	var dashing: bool = fsm != null and fsm.states.has("dash") and fsm.current_state == fsm.states.dash
	if pos.distance_to(_last_pos) > 3.0 or (ignore_gravity and not dashing):
		_air_top_y = pos.y
	_last_pos = pos
	if on_floor:
		if not _was_on_floor:
			var drop := _air_top_y - pos.y
			if drop >= fall_damage_height - 0.05 and health_node.hp > 0 and no_fall_damage <= 0:
				var dmg := fall_damage_base + fall_damage_per_step * int(maxf(drop - fall_damage_height + 0.05, 0.0) / maxf(fall_damage_step, 0.1))
				health_node.damage(dmg, pos + forward() * 0.5)
				trigger_screen_shake(0.25, 0.2, 40.0)
				Sfx.play(&"player_fall_damage", 0.0, 0.05)
		_air_top_y = pos.y
	else:
		_air_top_y = maxf(_air_top_y, pos.y)
	_was_on_floor = on_floor


# --- Input (cùng tên hàm với player.gd để PlayerState dùng chung được) ---

func get_movement_input() -> Vector2:
	if cinematic_lock:
		return Vector2.ZERO
	return Input.get_vector("left", "right", "up", "down")


func is_action_just_pressed(action_name: String) -> bool:
	if cinematic_lock:
		return false
	if action_name == "ultimate":
		return (InputMap.has_action("ultimate") and Input.is_action_just_pressed("ultimate"))
	if action_name == "skill_e":
		return (InputMap.has_action("skill_e") and Input.is_action_just_pressed("skill_e"))
	return Input.is_action_just_pressed(action_name)


## Kiểm tra nút tấn công (chuột trái / action "attack" / nút chém cảm ứng) có đang được nhấn giữ hay không
func is_attack_held() -> bool:
	if cinematic_lock:
		return false
	return Input.is_action_pressed("attack") or touch_attack_held or _mouse_left_held()


## Giữ để ra đòn Hold (tụ lực): chuột trái giữ thật hoặc giữ nút chém cảm ứng (phím đổi gán cho "attack" không tính)
func is_hold_attack_input() -> bool:
	return touch_attack_held or _mouse_left_held()


## Chuột trái đang giữ – trừ khi đang dùng điều khiển cảm ứng (chuột lúc đó chỉ là chạm giả lập)
func _mouse_left_held() -> bool:
	return not touch_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


## Kiểm tra nút kỹ năng E (action "skill_e" hoặc phím E) có đang được nhấn giữ hay không
func is_skill_e_held() -> bool:
	return (InputMap.has_action("skill_e") and Input.is_action_pressed("skill_e")) or Input.is_key_pressed(KEY_E)


## Kiểm tra nút giữ để tụ Kameha cho Súng (Skill E / Interact) có đang được nhấn giữ hay không
func is_gun_hold_held() -> bool:
	if cinematic_lock:
		return false
	return is_skill_e_held() or (InputMap.has_action("interact") and Input.is_action_pressed("interact"))


## Bắt đầu theo dõi nhấn E cho Súng: thả nhanh trước ngưỡng sẽ bật/tắt cường hóa, giữ lâu sẽ tụ Kameha
func begin_gun_e_input() -> void:
	if current_weapon != WEAPON_GUN or cinematic_lock:
		return
	if fsm != null and fsm.current_state != null:
		var sname := String(fsm.current_state.name).to_lower()
		if sname in ["hold", "knockup", "dead", "hurt", "ultimate"]:
			return
	_gun_e_tracking = true
	_gun_e_elapsed = 0.0


func _update_gun_e_hold(delta: float) -> void:
	if current_weapon != WEAPON_GUN or (health_node != null and is_dead()):
		_gun_e_tracking = false
		_gun_e_elapsed = 0.0
		if is_gun_kameha_lighting_active:
			set_gun_kameha_lighting(false)
		return
	if not _gun_e_tracking:
		return
	if fsm != null and fsm.current_state != null:
		var sname := String(fsm.current_state.name).to_lower()
		if sname in ["dead", "hurt", "ultimate", "knockup"]:
			_gun_e_tracking = false
			_gun_e_elapsed = 0.0
			return
		if sname == "hold":
			_gun_e_tracking = false
			return
	if is_gun_hold_held():
		_gun_e_elapsed += delta
		if _gun_e_elapsed >= gun_e_hold_threshold:
			_gun_e_tracking = false
			if not skill_ok("hold", WEAPON_GUN):
				_gun_e_elapsed = 0.0
			elif can_afford_hold_passive(WEAPON_GUN) and fsm != null and fsm.states.has("hold"):
				var hold_st: FSMState = fsm.states.hold
				if "initial_hold_time" in hold_st:
					hold_st.set("initial_hold_time", _gun_e_elapsed)
				fsm.change_state(hold_st)
			else:
				_gun_e_elapsed = 0.0
	else:
		_gun_e_tracking = false
		_gun_e_elapsed = 0.0
		toggle_gun_enhancement()


## Hướng di chuyển trong thế giới (mặt phẳng XZ), tính theo camera đang dùng.
## "up" = hướng camera nhìn tới, "right" = bên phải màn hình. Độ dài = độ lớn input (0..1).
## Không có camera thì dùng quy ước của project: up = -Z, right = +X.
func get_move_direction() -> Vector3:
	return _screen_to_world_dir(get_movement_input())


## Hướng ngắm Súng bằng cách kéo nút chém cảm ứng, trong thế giới (mặt phẳng XZ); ZERO = không ngắm
func get_touch_aim_direction() -> Vector3:
	return _screen_to_world_dir(touch_aim).normalized() if touch_mode else Vector3.ZERO


## Vectơ trên màn hình (x phải, y xuống) → hướng trên mặt phẳng XZ theo camera đang dùng
func _screen_to_world_dir(input: Vector2) -> Vector3:
	if input.length_squared() < 0.01:
		return Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var cam_forward := -cam.global_basis.z
		var cam_right := cam.global_basis.x
		cam_forward.y = 0.0
		cam_right.y = 0.0
		if cam_forward.length_squared() > 0.0001 and cam_right.length_squared() > 0.0001:
			var dir := cam_right.normalized() * input.x - cam_forward.normalized() * input.y
			return dir.limit_length(1.0)
	return Vector3(input.x, 0.0, input.y).limit_length(1.0)


# --- Di chuyển & hướng nhìn ---

## Tiến vận tốc ngang về `target` với gia tốc / giảm tốc. Không ghi đè khi đang bị đẩy lùi.
func apply_horizontal_velocity(target: Vector3, delta: float, control: float = 1.0) -> void:
	if knockback_timer > 0.0:
		return
	var rate := acceleration if target.length_squared() > 0.0001 else deceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate * control * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Quay mặt về hướng `dir` (mặt phẳng XZ). `instant` = quay ngay, không nội suy.
func face_direction(dir: Vector3, instant: bool = false) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	# Model Foxy.glb nhìn về +Z (Vector3.MODEL_FRONT) → yaw = atan2(x, z)
	_target_yaw = atan2(dir.x, dir.z)
	if instant:
		visual_root.rotation.y = _target_yaw


func _update_facing(delta: float) -> void:
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _target_yaw, 1.0 - exp(-turn_speed * delta))


## Hướng nhìn hiện tại trên mặt phẳng XZ (ghi đè bản 4 hướng của BaseCharacter)
func forward() -> Vector3:
	return Vector3.MODEL_FRONT.rotated(Vector3.UP, visual_root.rotation.y)


## Foxy3D không dùng hệ animation "<tên>_<hướng>": chuyển thẳng sang Animator.
## Giữ hàm này để code gọi theo kiểu cũ (`obj.change_animation("run")`) vẫn chạy.
func change_animation(new_animation: String) -> void:
	animator.play(StringName(new_animation))


func _check_changed_animation() -> void:
	pass


# --- Chiến đấu ---

## Bật / tắt vùng gây sát thương của vũ khí (HitArea3D → HurtArea3D của quái)
func set_sword_active(active: bool) -> void:
	if sword_hitbox_shape != null:
		# cầm Quạt thì vùng Kiếm (vô hình) không bật – trước 12/2026 nó cũng chém trúng → Quạt ăn 2 lần sát thương / nhát
		sword_hitbox_shape.set_deferred("disabled", not (active and (fan_hitbox_shape == null or current_weapon != WEAPON_FAN)))
	if fan_hitbox_shape != null:
		fan_hitbox_shape.set_deferred("disabled", not (active and current_weapon == WEAPON_FAN))


func _setup_weapon_trail() -> void:
	weapon_trail = WEAPON_SLASH_TRAIL_SCRIPT.new()
	weapon_trail.name = "WeaponSlashTrail"
	weapon_trail.weapon_holder = weapon_holder
	add_child(weapon_trail)


## Bật / tắt vệt sáng lướt theo vũ khí (3 món Kiếm / Quạt / Búa; Súng không phát vệt)
func set_weapon_trail_active(active: bool, new_stroke: bool = false) -> void:
	if weapon_trail == null or not is_instance_valid(weapon_trail):
		return
	if current_weapon == WEAPON_GUN:
		weapon_trail.set_emitting_weapon(&"", false, false)
		return
	weapon_trail.set_emitting_weapon(current_weapon, active, new_stroke)


## Ghi đè màu và độ dày khối khí cho vệt vũ khí (dùng theo mốc Hold Búa: Xanh / Vàng / Đỏ)
func set_weapon_trail_override(
	active: bool,
	color: Color = Color.WHITE,
	core: Color = Color.WHITE,
	volume_scale: float = 1.0
) -> void:
	if weapon_trail != null and is_instance_valid(weapon_trail):
		weapon_trail.set_color_override(active, color, core, volume_scale)


func _on_fan_area_entered(area: Area3D) -> void:
	if area == null or not is_instance_valid(area) or area == hurt_area or not area.has_method("take_damage"):
		return
	var iid := area.get_instance_id()
	if _fan_sweep_hit_ids.has(iid):
		return
	_fan_sweep_hit_ids[iid] = true
	fan_hitbox.hit(area)
	attack_landed.emit(area)


func clear_fan_sweep_hits() -> void:
	_fan_sweep_hit_ids.clear()


func clear_hammer_swing_hits() -> void:
	_hammer_swing_hit_ids.clear()


## Áp dụng hiệu ứng làm chậm (`hammer_slow_duration` giây) lên quái khi trúng bất kỳ đòn nào của Búa
func apply_enemy_slow(enemy: Node3D, duration: float = -1.0, multiplier: float = -1.0) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var dur := hammer_slow_duration if duration < 0.0 else duration
	var mult := hammer_slow_multiplier if multiplier < 0.0 else multiplier
	if enemy.has_method("apply_slow"):
		enemy.call("apply_slow", dur, mult)
	elif "slow_timer" in enemy:
		enemy.set("slow_timer", maxf(float(enemy.get("slow_timer")), dur))


## Đòn đánh phạm vi hình tròn của Búa (dùng cho `Attack_hammer1`, `Attack_hammer2`, `Hammer_dash`):
## - `center_offset_forward`: độ lệch tâm vòng tròn về phía trước mặt Foxy (m).
## - `radius`: bán kính hình tròn gây sát thương (m).
## - `push_speed`: lực đẩy lùi nhẹ (m/s).
## - Tự động gây làm chậm `hammer_slow_duration` (1 giây) cho mọi mục tiêu trúng đòn.
func hammer_circle_strike(
	center_offset_forward: float,
	radius: float,
	push_speed: float,
	show_ring: bool = true,
	ring_color: Color = Color(1.0, 0.44, 0.06),
	damage_mult: float = 1.0
) -> int:
	if not is_inside_tree() or get_world_3d() == null:
		return 0
	var fwd := forward()
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	var strike_center := Vector3(
		global_position.x + fwd.x * center_offset_forward,
		global_position.y,
		global_position.z + fwd.z * center_offset_forward
	)
	ambush_probe(&"hammer", strike_center, radius)

	if show_ring:
		var host := get_parent() if get_parent() != null else self
		var impact := HAMMER_SLAM_IMPACT_VFX_SCRIPT.new()
		impact.name = "HammerCircleRing"
		impact.impact_radius = radius
		impact.accent_color = ring_color
		host.add_child(impact)
		impact.global_position = project_to_ground(strike_center)
		last_hammer_impact_vfx = impact

	var hits := 0
	var enemies := find_enemies_in_sphere(strike_center + Vector3.UP * 0.65, radius)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var iid := enemy.get_instance_id()
		if _hammer_swing_hit_ids.has(iid):
			continue
		_hammer_swing_hit_ids[iid] = true
		hits += 1

		var diff := enemy.global_position - global_position
		diff.y = 0.0
		var radial_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		var push_dir := (radial_dir * 0.65 + fwd * 0.35).normalized()
		var vel := push_dir * push_speed + Vector3(0.0, 1.0, 0.0)

		var strike_dmg := float(hammer_damage) * damage_mult
		apply_enemy_displacement(enemy, vel, 0.34, &"hammer")
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, strike_dmg)
			apply_enemy_displacement(enemy, vel, 0.34, &"hammer")
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", strike_dmg)
			apply_enemy_displacement(enemy, vel, 0.34, &"hammer")

		if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
			var hit_from := global_position if ("interact_range" in enemy) else strike_center
			enemy.call("on_tail_hit", hit_from, false)

		apply_enemy_slow(enemy, hammer_slow_duration, hammer_slow_multiplier)
		attack_landed.emit(enemy)

	return hits


## Tạo hiệu ứng lướt (`DashVFX`) bám theo Foxy và bung xung khí rẽ gió tại điểm xuất phát
func spawn_dash_vfx(dash_dir: Vector3, duration: float = 0.28, in_air: bool = false) -> Node3D:
	if not is_inside_tree() or get_world_3d() == null:
		return null
	var host := get_parent() if get_parent() != null else self
	var vfx: Node3D = DASH_VFX_SCRIPT.new()
	vfx.name = "DashVFX"
	vfx.target = self
	vfx.dash_dir = dash_dir
	vfx.duration = duration
	vfx.in_air = in_air
	match current_weapon:
		WEAPON_FAN:
			vfx.accent_color = Color(0.45, 0.98, 0.84, 1.0)
			vfx.core_color = Color(0.95, 1.0, 0.98, 1.0)
		WEAPON_HAMMER:
			vfx.accent_color = Color(1.0, 0.68, 0.24, 1.0)
			vfx.core_color = Color(1.0, 0.96, 0.84, 1.0)
		WEAPON_GUN:
			vfx.accent_color = Color(0.42, 0.88, 1.0, 1.0)
			vfx.core_color = Color(0.94, 0.99, 1.0, 1.0)
		_:
			vfx.accent_color = Color(0.55, 0.92, 1.0, 1.0)
			vfx.core_color = Color(0.96, 0.995, 1.0, 1.0)
	host.add_child(vfx)
	return vfx


## Tạo một luồng gió tròn tự nhiên quanh Foxy và hất văng mọi quái xung quanh ra xa (dùng khi `Dash_fan` và khi `Knockup_fan` nhảy xoay 1 vòng)
func spawn_fan_circle_wind_burst(
	radius: float = 2.8,
	push_speed: float = 14.5,
	deal_hit_damage: bool = false
) -> int:
	if not is_inside_tree() or get_world_3d() == null:
		return 0
	var center := global_position
	var host := get_parent() if get_parent() != null else self

	var burst_holder := Node3D.new()
	burst_holder.name = "FanCircleWindBurst"
	burst_holder.top_level = true
	host.add_child(burst_holder)
	burst_holder.global_position = Vector3(center.x, center.y + 0.05, center.z)

	# 1. Vòng gió mặt đất lan tỏa mềm bằng shader
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(radius * 2.1, radius * 2.1)
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_plane
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := WIND_VFX_HELPERS.create_ground_ring_material({
		"color_core": Color(0.96, 1.0, 0.99, 1.0),
		"color_edge": Color(0.52, 0.96, 0.90, 1.0),
		"alpha_strength": 0.72,
		"emission_boost": 1.35,
		"rot_speed": 4.0,
		"ring_radius": 0.85,
		"ring_width": 0.06,
		"swirl_arms": 5.0,
		"swirl_twist": 4.8,
		"inward_scroll": -2.2,
		"inner_mist": 0.34,
	})
	ring_mi.material_override = ring_mat
	burst_holder.add_child(ring_mi)

	# 2. Vòng khí xoáy nhiều dải lụa cong bao quanh người chơi
	var swirl_pivot := Node3D.new()
	burst_holder.add_child(swirl_pivot)
	var ribbon_mat := WIND_VFX_HELPERS.create_wind_flow_material({
		"color_core": Color(0.97, 1.0, 1.0, 1.0),
		"color_edge": Color(0.55, 0.95, 0.92, 1.0),
		"alpha_strength": 0.90,
		"emission_boost": 1.40,
		"scroll_speed": Vector2(3.6, 0.25),
		"noise_scale": Vector2(2.0, 5.0),
		"threshold": 0.24,
		"feather": 0.46,
		"edge_fade_u": Vector2(0.16, 0.22),
		"edge_fade_v": Vector2(0.32, 0.32),
		"flutter_amp": 0.04,
	})
	var ribbon_count := 3
	for i in range(ribbon_count):
		var start_ang := TAU * float(i) / float(ribbon_count)
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		var sides := PackedVector3Array()
		var segs := 18
		for s in range(segs):
			var k := float(s) / float(segs - 1)
			var ang := start_ang + k * TAU * 0.62
			var rr := radius * lerpf(0.28, 0.56, k)
			var yy := lerpf(0.16, 0.92, sin(k * PI)) + float(i % 2) * 0.20
			var radial := Vector3(cos(ang), 0.0, sin(ang))
			pts.append(Vector3(radial.x * rr, yy, radial.z * rr))
			sides.append(Vector3.UP * 0.85 + radial * 0.52)
			widths.append(lerpf(0.14, 0.28, sin(k * PI)))
		var mi := MeshInstance3D.new()
		mi.mesh = WIND_VFX_HELPERS.build_ribbon_mesh(pts, widths, sides, true)
		mi.material_override = ribbon_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		swirl_pivot.add_child(mi)

	burst_holder.scale = Vector3(0.45, 0.85, 0.45)
	var tw := burst_holder.create_tween()
	tw.tween_property(burst_holder, "scale", Vector3(1.55, 1.15, 1.55), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(swirl_pivot, "rotation:y", PI * 0.95, 0.28)
	tw.parallel().tween_method(func(a: float) -> void:
		ring_mat.set_shader_parameter("alpha_strength", 0.72 * a)
		ribbon_mat.set_shader_parameter("alpha_strength", 0.90 * a)
	, 1.0, 0.0, 0.28)
	tw.tween_callback(burst_holder.queue_free)

	var pushed := 0
	var fwd := forward()
	var enemies := find_enemies_in_sphere(center + Vector3.UP * 0.7, radius)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var diff := enemy.global_position - center
		diff.y = 0.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		var vel := push_dir * push_speed + Vector3(0.0, 1.2, 0.0)
		apply_enemy_displacement(enemy, vel, 0.32, &"fan_push")
		if deal_hit_damage:
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if hurt != null:
				hurt.take_damage(push_dir, float(fan_damage))
				apply_enemy_displacement(enemy, vel, 0.32, &"fan_push")
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", float(fan_damage))
				apply_enemy_displacement(enemy, vel, 0.32, &"fan_push")
		if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
			enemy.call("on_tail_hit", center, false)
		pushed += 1

	return pushed


## Quét sát thương theo vị trí cây quạt đang bay (đặc biệt cho Attack_fan2 khi quạt bay 1 vòng rộng quanh trước mặt)
func sweep_fan_hitbox(radius: float = 1.45, push_mult: float = 1.0) -> void:
	if weapon_holder == null or not is_inside_tree() or get_world_3d() == null:
		return
	var fan_pos := weapon_holder.global_position
	var sweep_center := Vector3(fan_pos.x, global_position.y + strike_height, fan_pos.z)
	ambush_probe(&"fan", sweep_center, radius + 1.2)
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, sweep_center)
	var ex: Array[RID] = [get_rid()]
	if hurt_area != null:
		ex.append(hurt_area.get_rid())
	ex.append_array(ForestTerrain.query_exclude())
	query.exclude = ex
	query.collision_mask = 25
	query.collide_with_areas = true
	query.collide_with_bodies = true
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 24):
		if not hit.has("collider"):
			continue
		var col: Node = hit["collider"]
		if col == null or not is_instance_valid(col) or col == hurt_area or col.get_parent() == self:
			continue
		if col is Area3D and (col as Area3D).has_method("take_damage"):
			var iid := col.get_instance_id()
			if not _fan_sweep_hit_ids.has(iid):
				_fan_sweep_hit_ids[iid] = true
				if fan_hitbox != null:
					fan_hitbox.hit(col)
				elif sword_hitbox != null:
					sword_hitbox.hit(col)
				attack_landed.emit(col)
				# nhát Quạt thường đẩy lùi quái (12/2026) – quái nhỏ bay xa, đập vách thì choáng
				var pe := col.get_parent() as Node3D
				if pe != null and pe.is_in_group("enemy") and pe.has_method("weapon_react"):
					var away := pe.global_position - global_position
					away.y = 0.0
					away = away.normalized() if away.length_squared() > 0.001 else forward()
					apply_enemy_displacement(pe, (away * 0.75 + forward() * 0.25).normalized() * fan_swing_push * push_mult + Vector3.UP * 0.6, 0.3, &"fan_push")
		var n: Node = col
		while n != null and not n.is_in_group("tail_hittable"):
			n = n.get_parent()
		if n != null and n.has_method("on_tail_hit"):
			var tiid := n.get_instance_id()
			if not _fan_sweep_hit_ids.has(tiid):
				_fan_sweep_hit_ids[tiid] = true
				var hit_from := global_position if ("interact_range" in n) else fan_pos
				n.on_tail_hit(hit_from, false)
				attack_landed.emit(n)


## Nhát chém tác động lên vật giải đố / quái của màn Rừng (group `tail_hittable`,
## hàm `on_tail_hit(vị_trí_người_đánh, từ_Echo)`) – cùng giao tiếp với state Attack của Foxy sprite.
func strike_objects() -> void:
	var fwd := forward()
	fwd.y = 0.0
	if fwd.length_squared() > 0.0001:
		fwd = fwd.normalized()
	else:
		fwd = Vector3.BACK
	var center := global_position + Vector3.UP * strike_height + fwd * strike_distance
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(strike_radius, 1.35)
	query.shape = sphere
	query.transform = Transform3D(Basis(), center)
	query.exclude = _query_exclude()
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var done := {}
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var n: Node = hit.collider
		while n != null and not n.is_in_group("tail_hittable"):
			n = n.get_parent()
		if n != null and not done.has(n) and n.has_method("on_tail_hit"):
			done[n] = true
			n.on_tail_hit(global_position, false)
			attack_landed.emit(n)
	if get_tree() != null:
		for ch_var in get_tree().get_nodes_in_group("chest"):
			var ch := ch_var as Node3D
			if ch == null or not is_instance_valid(ch) or done.has(ch):
				continue
			if absf(ch.global_position.y - global_position.y) > 2.6:
				continue
			var to_ch := Vector3(ch.global_position.x - global_position.x, 0.0, ch.global_position.z - global_position.z)
			var d := to_ch.length()
			if d <= 2.6 and (d < 1.55 or fwd.dot(to_ch.normalized()) >= 0.20):
				done[ch] = true
				if ch.has_method("on_tail_hit"):
					ch.on_tail_hit(global_position, false)
					attack_landed.emit(ch)
		for th_var in get_tree().get_nodes_in_group("tail_hittable"):
			var th := th_var as Node3D
			if th == null or not is_instance_valid(th) or done.has(th):
				continue
			if th.is_in_group("chest") or th.is_in_group("enemy"):
				continue
			var has_int := ("interact_range" in th)
			var dy_ok := absf(th.global_position.y - global_position.y) <= 2.6 or (
				has_int and global_position.y >= th.global_position.y - 2.0 and global_position.y <= th.global_position.y + 7.2
			)
			if not dy_ok:
				continue
			var to_th := Vector3(th.global_position.x - global_position.x, 0.0, th.global_position.z - global_position.z)
			var d_th := to_th.length()
			var max_reach := 3.85 if has_int else 2.6
			if d_th <= max_reach and (d_th < 1.55 or fwd.dot(to_th.normalized()) >= 0.20):
				done[th] = true
				if th.has_method("on_tail_hit"):
					th.on_tail_hit(global_position, false)
					attack_landed.emit(th)


## Đổi vũ khí đang cầm (ví dụ thay kiếm khác). Xem WeaponHolder.equip().
func equip_weapon(weapon_scene: PackedScene, local_transform: Transform3D = Transform3D.IDENTITY) -> Node3D:
	return weapon_holder.equip(weapon_scene, local_transform)


# --- Đổi vũ khí: phím 1 = kiếm (mặc định), phím 2/3 = quạt, phím 4 = búa ---

func _setup_weapons() -> void:
	var sword := weapon_holder.get_node_or_null(NodePath(WEAPON_SWORD)) as Node3D
	if sword != null:
		sword.scale = Vector3.ONE * 1.2
		_brighten_sword_visual(sword)

	# Búa được tạo sẵn và cất (ẩn) trong WeaponHolder; nếu đã đặt node `Hammer` trong scene thì dùng luôn node đó
	var hammer := weapon_holder.get_node_or_null(NodePath(WEAPON_HAMMER)) as Node3D
	if hammer == null:
		var scene := hammer_scene if hammer_scene != null else _find_scene_in(hammer_folder)
		if scene == null:
			push_warning("Foxy3D: chưa có model búa (đặt hammer_scene hoặc thêm .glb/.tscn vào %s)" % hammer_folder)
		else:
			weapon_holder.add_stored(WEAPON_HAMMER, scene, hammer_transform)

	# Quạt được tạo sẵn và cất (ẩn) trong WeaponHolder
	var fan := weapon_holder.get_node_or_null(NodePath(WEAPON_FAN)) as Node3D
	if fan == null:
		var f_scene := fan_scene if fan_scene != null else _find_scene_in(fan_folder)
		if f_scene != null:
			weapon_holder.add_stored(WEAPON_FAN, f_scene, fan_transform)

	# Súng được tạo sẵn và cất (ẩn) trong WeaponHolder
	var gun := weapon_holder.get_node_or_null(NodePath(WEAPON_GUN)) as Node3D
	if gun == null:
		var g_scene := gun_scene if gun_scene != null else _find_scene_in(gun_folder)
		if g_scene != null:
			weapon_holder.add_stored(WEAPON_GUN, g_scene, gun_transform)
			gun = weapon_holder.get_node_or_null(NodePath(WEAPON_GUN)) as Node3D
	if gun != null:
		gun.scale = Vector3.ONE * 1.5
	var saved_wpn: StringName = WEAPON_SWORD
	if is_inside_tree():
		var sm := get_tree().root.get_node_or_null("SaveManager")
		if sm:
			saved_wpn = StringName(sm.call("get_value", "progress", "current_weapon", WEAPON_SWORD))
	if not switch_weapon(saved_wpn):
		switch_weapon(WEAPON_SWORD)


func _brighten_sword_visual(sword_node: Node3D) -> void:
	if sword_node == null:
		return
	for child in sword_node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s_idx in range(mi.mesh.get_surface_count()):
			var base_mat: Material = mi.get_active_material(s_idx)
			var mat: StandardMaterial3D = null
			if base_mat is StandardMaterial3D:
				mat = (base_mat as StandardMaterial3D).duplicate()
			else:
				mat = StandardMaterial3D.new()
			mat.albedo_color = mat.albedo_color.lerp(Color(1.0, 1.0, 1.0, 1.0), 0.36)
			mat.emission_enabled = true
			mat.emission = Color(0.70, 0.86, 1.0)
			mat.emission_energy_multiplier = 0.42
			mat.metallic = maxf(mat.metallic, 0.35)
			mat.roughness = minf(mat.roughness, 0.32)
			mi.set_surface_override_material(s_idx, mat)


func get_sword_tip_world_position() -> Vector3:
	if weapon_holder != null:
		var sword := weapon_holder.get_node_or_null(NodePath(WEAPON_SWORD)) as Node3D
		if sword != null:
			for child in sword.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				if mi != null and mi.mesh != null:
					var aabb := mi.get_aabb()
					var center_x := (aabb.position.x + aabb.end.x) * 0.5
					var center_z := (aabb.position.z + aabb.end.z) * 0.5
					var tip_pos := mi.global_transform * Vector3(center_x, aabb.end.y, center_z)
					var min_y := global_position.y + 0.18
					if tip_pos.y < min_y:
						var hilt_pos := mi.global_transform * Vector3(center_x, aabb.position.y, center_z)
						if hilt_pos.y > tip_pos.y + 0.01:
							var t := clampf((min_y - tip_pos.y) / (hilt_pos.y - tip_pos.y), 0.0, 0.45)
							tip_pos = tip_pos.lerp(hilt_pos, t)
						else:
							tip_pos.y = min_y
					return tip_pos
			return sword.global_transform * Vector3(0.0, 0.48, 0.0)
	return global_position + forward() * 0.65 + Vector3(0.0, 1.0, 0.0)


## Tìm file scene (.tscn / .glb / .gltf) đầu tiên trong thư mục (chạy được cả bản export nhờ bỏ đuôi .import/.remap)
func _find_scene_in(folder: String) -> PackedScene:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return null
	var files := Array(DirAccess.get_files_at(folder))
	files.sort()
	# Ưu tiên .tscn (đã chỉnh scale/transform) rồi mới tới model gốc
	for ext in ["tscn", "glb", "gltf"]:
		for f: String in files:
			var file := f.trim_suffix(".remap").trim_suffix(".import")
			if file.get_extension().to_lower() == ext:
				var res := load(folder.path_join(file))
				if res is PackedScene:
					return res
	return null


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseMotion or event is InputEventMouseButton) and not touch_mode:
		_has_mouse_aim = true
	if _is_weapon_key(event, &"weapon_sword", [KEY_1, KEY_KP_1]):
		switch_weapon(WEAPON_SWORD)
	elif _is_weapon_key(event, &"weapon_fan", [KEY_2, KEY_KP_2]):
		switch_weapon(WEAPON_FAN)
	elif _is_weapon_key(event, &"weapon_gun", [KEY_3, KEY_KP_3]):
		switch_weapon(WEAPON_GUN)
	elif _is_weapon_key(event, &"weapon_hammer", [KEY_4, KEY_KP_4]):
		switch_weapon(WEAPON_HAMMER)
	else:
		return
	get_viewport().set_input_as_handled()


## Dùng action trong Input Map (tools/init_input_map.gd) nếu có, không thì dùng phím mặc định
func _is_weapon_key(event: InputEvent, action: StringName, fallback_keys: Array) -> bool:
	if InputMap.has_action(action) and event.is_action_pressed(action, false, true):
		return true
	var key := event as InputEventKey
	return key != null and key.pressed and not key.echo and key.physical_keycode in fallback_keys


## Đổi sang vũ khí `weapon_name` (WEAPON_SWORD / WEAPON_FAN / WEAPON_GUN / WEAPON_HAMMER). Trả về false nếu không có vũ khí đó hoặc đã chết.
func switch_weapon(weapon_name: StringName) -> bool:
	if health_node != null and is_dead():
		return false
	if not allowed_weapons.is_empty() and not allowed_weapons.has(weapon_name):
		return false
	# Cốt truyện: chỉ đổi sang vũ khí đã nhận (Quạt – boss Rừng, Súng – boss Sa mạc, Búa – xong Đầm lầy)
	if allowed_weapons.is_empty() and combat_modifier == null and WeaponSkills.enforced() and not WeaponSkills.has_weapon(weapon_name):
		if is_inside_tree() and current_weapon != weapon_name:
			var now := Time.get_ticks_msec()
			if now - _weapon_locked_msg_ms > 1500:
				_weapon_locked_msg_ms = now
				get_tree().call_group("hud", "flash_message", WeaponSkills.locked_text(weapon_name), 2.0)
				Sfx.play(&"stamina_empty", -6.0, 0.03)
		return false
	if weapon_holder.switch_to(weapon_name) == null:
		return false
	var prev_weapon := current_weapon
	current_weapon = weapon_name
	if prev_weapon != weapon_name:
		Sfx.play(&"weapon_switch", -2.0, 0.05)
	if is_inside_tree() and combat_modifier == null:
		var erm := get_tree().root.get_node_or_null("EndlessRunManager")
		if erm == null or not bool(erm.get("is_active")):
			var sm := get_tree().root.get_node_or_null("SaveManager")
			if sm:
				sm.call("set_value", "progress", "current_weapon", String(weapon_name))
	_gun_e_tracking = false
	_gun_e_elapsed = 0.0
	is_reloading_gun = false
	set_gun_barrel_glow(false)
	set_gun_kameha_lighting(false)
	_refresh_movement_speed()
	_refresh_attack_damage()
	if animator != null:
		animator.set_weapon(weapon_name)
	if weapon_trail != null and is_instance_valid(weapon_trail):
		weapon_trail.set_color_override(false)
		weapon_trail.set_emitting_weapon(weapon_name if weapon_name != WEAPON_GUN else &"", false, false)
	if combat_modifier != null:
		combat_modifier.call("on_weapon_switched", prev_weapon, weapon_name)
	return true


## Sát thương hitbox đánh thường theo vũ khí đang cầm (đọc lại sword/fan/gun/hammer_damage hiện tại)
func _refresh_attack_damage() -> void:
	var dmg := sword_damage
	if current_weapon == WEAPON_HAMMER:
		dmg = roundi(float(hammer_damage) * 0.6)
	elif current_weapon == WEAPON_FAN:
		dmg = fan_damage
	elif current_weapon == WEAPON_GUN:
		dmg = gun_damage
	attack_damage = dmg
	if sword_hitbox != null:
		sword_hitbox.damage = dmg
	if fan_hitbox != null:
		fan_hitbox.damage = dmg


func is_enemy_knockback_immune(enemy: Node3D) -> bool:
	if enemy == null or not is_instance_valid(enemy):
		return false
	return ("knockback_immune" in enemy) and bool(enemy.get("knockback_immune"))


## Tác động vận tốc cưỡng bức (đẩy lùi hoặc hút vào lốc xoáy) lên mọi loại quái
## `kind` (12/2026): loại tác động để quái phản ứng riêng (`ForestEnemy.weapon_react`): fan_push, fan_pull, hammer,
## hammer_launch, hammer_slam, gun, launch… Để trống = suy theo vũ khí đang cầm.
## Phục kích (12/2026): đòn vũ khí trúng vùng dấu hiệu (gò cát, bọt bùn, gợn nước…) của quái đang ẩn (group "ambush",
## ForestEnemy.is_ambush_hidden) → gọi `ambush_hit(kind, center)`. kind: &"hammer" | &"fan" | &"gun". Trả số quái bị tác động.
func ambush_probe(kind: StringName, center: Vector3, radius: float) -> int:
	if not is_inside_tree():
		return 0
	var n := 0
	if kind == &"fan":
		# Quạt phản mọi đạn của quái trong vùng gió (entities/enemies/projectile_deflect.gd)
		PROJECTILE_DEFLECT.deflect_near(get_tree(), center, radius, global_position)
	for e in get_tree().get_nodes_in_group("ambush"):
		if e == null or not is_instance_valid(e) or not e.has_method("ambush_hit"):
			continue
		if not bool(e.call("is_ambush_hidden")):
			continue
		var p: Vector3 = e.call("ambush_marker_pos")
		if absf(p.y - center.y) > 3.0:
			continue
		if Vector2(p.x - center.x, p.z - center.z).length() > radius + float(e.call("ambush_marker_radius")):
			continue
		if bool(e.call("ambush_hit", kind, center)):
			n += 1
	return n


func apply_enemy_displacement(enemy: Node3D, vel: Vector3, stun_duration: float = 0.45, kind: StringName = &"") -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.has_method("weapon_react"):
		var k := kind if kind != &"" else _weapon_react_kind()
		if bool(enemy.call("weapon_react", k, vel, stun_duration)):
			return
	if enemy.has_method("apply_wind_impulse"):
		var has_wind_proj := get_tree() != null and (
			not get_tree().get_nodes_in_group("fan_wind_wave").is_empty()
			or not get_tree().get_nodes_in_group("fan_tornado").is_empty()
		)
		if current_weapon == WEAPON_FAN or has_wind_proj:
			enemy.call("apply_wind_impulse", vel)
	if is_enemy_knockback_immune(enemy):
		return
	var horiz := Vector3(vel.x, 0.0, vel.z)
	if "_knockback_vel" in enemy:
		enemy.set("_knockback_vel", horiz)
	if "_hurt_stun" in enemy:
		var cur_stun := float(enemy.get("_hurt_stun"))
		enemy.set("_hurt_stun", maxf(cur_stun, stun_duration))
	if "_knock" in enemy:
		enemy.set("_knock", horiz)
	if "knockback_timer" in enemy:
		var cur_kb := float(enemy.get("knockback_timer"))
		enemy.set("knockback_timer", maxf(cur_kb, stun_duration))
	if enemy is CharacterBody3D:
		var cb := enemy as CharacterBody3D
		cb.velocity.x = horiz.x
		cb.velocity.z = horiz.z
		if vel.y > 0.0:
			cb.velocity.y = maxf(cb.velocity.y, vel.y)


## Hất tung các quái phía trước mặt lên không trung (dùng cho state Knockup khi cầm Kiếm / Búa)
func knockup_enemies_in_front(up_speed: float = 9.0) -> void:
	var center := global_position + Vector3.UP * strike_height + forward() * strike_distance
	var enemies := find_enemies_in_sphere(center, strike_radius * 1.6)
	for enemy in enemies:
		if enemy.has_method("weapon_react") and bool(enemy.call("weapon_react", &"launch", Vector3(0.0, up_speed, 0.0), 0.0)):
			continue
		if is_enemy_knockback_immune(enemy):
			continue
		if enemy is CharacterBody3D:
			(enemy as CharacterBody3D).velocity.y = maxf((enemy as CharacterBody3D).velocity.y, up_speed)
		elif enemy.has_method("launch_up"):
			enemy.call("launch_up", up_speed)


## Tường đá của Búa ở MỌI màn (12/2026): đòn Búa thứ 2 / chém lướt Búa (signal `hammer_ground_slam`) dựng
## `DragonRockWall` trước mặt khi đang giao chiến (có quái còn sống trong `rock_wall_enemy_range` m) – chặn đạn của quái,
## quái lao húc đâm vào thì choáng, quái đứng chỗ đá trồi bị hất tung. Màn có xử lý riêng (màn Rồng – node trong group
## `rock_wall_handler`) thì để màn đó tự dựng.
var rock_wall_enabled := true
var rock_wall_forward := 2.6
var rock_wall_enemy_range := 14.0
var _rock_wall_cd := 0.0


func _on_hammer_ground_slam_rock(_center: Vector3, facing: Vector3, _from_dash: bool) -> void:
	if not rock_wall_enabled or not is_inside_tree():
		return
	var tree := get_tree()
	if not tree.get_nodes_in_group(&"rock_wall_handler").is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001
	if now < _rock_wall_cd:
		return
	var near := false
	for e in tree.get_nodes_in_group(&"enemy"):
		var n := e as Node3D
		if n == null or not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		if n.has_method("is_dead") and bool(n.call("is_dead")):
			continue
		if "active" in n and not bool(n.get("active")):
			continue
		if n.global_position.distance_to(global_position) <= rock_wall_enemy_range:
			near = true
			break
	if not near:
		return
	var f := Vector3(facing.x, 0.0, facing.z)
	if f.length_squared() < 0.0001:
		f = forward()
	f = f.normalized()
	var pos := project_to_ground(global_position + f * rock_wall_forward)
	if absf(pos.y - global_position.y) > 1.6:
		return   # trước mặt là vực / bậc cao – không dựng
	_rock_wall_cd = now + 0.9
	DragonRockWall.spawn(get_parent() if get_parent() != null else self, pos, f, self)


func _weapon_react_kind() -> StringName:
	match current_weapon:
		WEAPON_FAN: return &"fan_push"
		WEAPON_HAMMER: return &"hammer"
		WEAPON_GUN: return &"gun"
	return &"sword"


## Đẩy lùi các quái phía trước mặt bay ra xa (dùng cho state Knockup khi cầm Quạt - Knockup_fan)
func pushback_enemies_in_front(push_speed: float = 24.0, radius: float = 4.8) -> void:
	var fwd := forward()
	var center := global_position + Vector3.UP * strike_height + fwd * (strike_distance + 1.2)
	var enemies := find_enemies_in_sphere(center, radius)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var diff := enemy.global_position - global_position
		diff.y = 0.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		# Trộn hướng đẩy thẳng phía trước mặt với hướng tâm để đẩy văng xa dứt khoát
		push_dir = (push_dir * 0.65 + fwd * 0.35).normalized()
		var vel := push_dir * push_speed + Vector3(0.0, 2.2, 0.0)
		apply_enemy_displacement(enemy, vel, 0.65, &"fan_push")
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, float(attack_damage))
			# Ghi đè lại vận tốc đẩy xa sau khi HurtArea3D xử lý knockback mặc định
			apply_enemy_displacement(enemy, vel, 0.65, &"fan_push")


## Triệu hồi Lốc Xoáy (`FanTornado`) bắn ra từ người chơi, to dần về vị trí mục tiêu rồi trôi chậm về phía trước
func spawn_fan_tornado(
	spawn_dist: float = 5.5,
	pull_radius: float = 6.5,
	duration: float = 3.0,
	pull_speed: float = 11.5,
	push_from_player_speed: float = 14.5,
	slow_drift_speed: float = 1.25
) -> Node3D:
	duration = _endless_param(&"fan_tornado_duration", duration)
	pull_speed = _endless_param(&"fan_tornado_pull", pull_speed)
	push_from_player_speed = _endless_param(&"fan_tornado_push", push_from_player_speed)
	var tornado: Node3D = FAN_TORNADO_SCRIPT.new()
	tornado.name = "FanTornado"
	var fwd := forward()
	tornado.caster = self
	tornado.cast_origin = global_position
	tornado.cast_forward = fwd
	tornado.target_distance = spawn_dist
	tornado.pull_radius = pull_radius
	tornado.duration = duration
	tornado.pull_speed = pull_speed
	tornado.push_from_player_speed = push_from_player_speed
	tornado.slow_drift_speed = slow_drift_speed

	var start_pos := project_to_ground(global_position + fwd * 0.55)
	var target_pos := project_to_ground(global_position + fwd * spawn_dist)
	tornado.start_position = start_pos
	tornado.target_position = target_pos

	var host := get_parent() if get_parent() != null else self
	host.add_child(tornado)
	tornado.global_position = start_pos
	tornado._pull_enemies(0.016, true)
	Sfx.play_3d(&"fan_tornado", start_pos, -1.0, 0.05)
	# lớp gió quạt 2D lúc tung chiêu cho cú quạt có lực (tiếng lốc 3D phát kèm theo lốc)
	Sfx.play(&"fan_wind_wave", -3.0, 0.05, 0.85)
	return tornado


## Thổi ra một làn gió trắng mờ (`FanWindWave`) cuốn quái trên đường đi về phía trước, lan rộng và tan dần
func spawn_fan_wind_wave(
	is_heavy_gust: bool = true,
	max_dist: float = -1.0,
	carry_spd: float = -1.0,
	passive_swing_id: int = 0,
	passive_gain: int = 0
) -> Node3D:
	var wave: Node3D = FAN_WIND_WAVE_SCRIPT.new()
	wave.name = "FanWindWave_Heavy" if is_heavy_gust else "FanWindWave_Light"
	var fwd := forward()
	wave.caster = self
	wave.cast_forward = fwd
	wave.is_heavy_gust = is_heavy_gust
	wave.hit_kind = current_hit_kind()
	# gió tụ lực (Hold) mạnh hơn hẳn gió nhát 3 (cân bằng 12/2026: fan_damage chỉ 5)
	wave.damage = float(fan_damage) * (fan_hold_damage_mult if is_heavy_gust else 1.0)
	wave.passive_swing_id = passive_swing_id
	wave.passive_gain_amount = passive_gain

	if is_heavy_gust:
		wave.max_distance = max_dist if max_dist > 0.0 else 10.5
		wave.travel_speed = 19.5
		wave.carry_speed = carry_spd if carry_spd > 0.0 else 22.0
		wave.base_half_width = 1.9
		wave.start_width_scale = 1.0
		wave.end_width_scale = 1.85
		wave.base_alpha = 0.52
	else:
		# Làn gió của đòn thứ 3 (Attack_fan3): vẫn nhìn thấy rõ màu trắng mờ, lan rộng nhẹ và tan dần nhưng đẩy nhẹ hơn nhiều
		wave.max_distance = max_dist if max_dist > 0.0 else 5.2
		wave.travel_speed = 13.5
		wave.carry_speed = carry_spd if carry_spd > 0.0 else 6.5
		wave.base_half_width = 1.35
		wave.start_width_scale = 0.78
		wave.end_width_scale = 1.28
		wave.base_alpha = 0.40

	var wave_scale := _endless_param(&"fan_wave_scale", 1.0)
	wave.max_distance *= wave_scale
	wave.base_half_width *= wave_scale
	wave.carry_speed *= _endless_param(&"fan_wave_push", 1.0)
	var host := get_parent() if get_parent() != null else self
	host.add_child(wave)
	var start_pos := project_to_ground(global_position + fwd * 0.75)
	wave.global_position = start_pos
	wave.rotation.y = atan2(fwd.x, fwd.z)
	wave._sweep_enemies_along_path(fwd, 0.0)
	Sfx.play(&"fan_wind_wave", -1.0 if is_heavy_gust else -2.5, 0.07)
	return wave


## Phóng ra luồng kiếm khí trăng khuyết kiểu Getsuga Tenshou (Ichigo) khi buông đòn Hold Kiếm
func spawn_sword_getsuga_wave(
	target_dir: Vector3 = Vector3.ZERO,
	wave_damage: float = -1.0,
	wave_max_dist: float = -1.0,
	is_dash_slash: bool = false
) -> Node3D:
	var wave: SwordGetsugaWave = SWORD_GETSUGA_WAVE_SCRIPT.new()
	wave.name = "SwordDashSlashWave" if is_dash_slash else "SwordGetsugaWave"
	wave.is_dash_slash = is_dash_slash
	if is_dash_slash:
		wave.travel_speed = 16.5
		wave.hit_half_width = 1.95
		wave.wave_height = 3.0
		wave.push_distance = 1.2
		wave.lift_impulse = 2.4
	var cast_dir := Vector3(target_dir.x, 0.0, target_dir.z)
	if cast_dir.length_squared() < 0.0001:
		cast_dir = forward()
	else:
		cast_dir = cast_dir.normalized()

	var host := get_parent() if get_parent() != null else self
	var dmg := wave_damage if wave_damage > 0.0 else float(sword_damage) * 1.9
	wave.hit_kind = current_hit_kind()
	var max_dist := wave_max_dist if wave_max_dist > 0.0 else maxf(skill_e_detect_radius + 1.5, 19.5)
	var start_pos := project_to_ground(global_position + cast_dir * 0.9)
	host.add_child(wave)
	wave.setup(self, start_pos, cast_dir, dmg, max_dist)
	# con trỏ trên thân Rồng Đỏ → sóng kiếm bay thẳng (3D) tới điểm đó
	if not is_dash_slash:
		var body := get_mouse_body_aim()
		if bool(body["valid"]):
			var from := start_pos + Vector3.UP * 0.8
			var to_pt: Vector3 = body["pos"] - from
			var tf := Vector3(to_pt.x, 0.0, to_pt.z)
			if to_pt.length() > 1.0 and (tf.length() < 0.5 or rad_to_deg(tf.normalized().angle_to(cast_dir)) < 45.0):
				wave.aim_at_3d(start_pos, to_pt.normalized(), to_pt.length() + 4.0)
	wave._check_hits()
	last_getsuga_wave = wave
	Sfx.play(&"sword_getsuga", -1.0, 0.06)
	return wave


## Triệu hồi Bão Kiếm (`SwordStorm`) bao quanh người chơi (dùng cho Skill E của Kiếm)
func spawn_sword_storm(
	layers: int = 3,
	swords_per_layer_count: int = 10,
	orbit_speed: float = 8.2,
	ring_radius: float = 2.85,
	explode_mult: float = 3.0
) -> Node3D:
	ring_radius = _endless_param(&"sword_storm_radius", ring_radius)
	var storm: Node3D = SWORD_STORM_SCRIPT.new()
	storm.name = "SwordStorm"
	storm.caster = self
	storm.base_sword_damage = float(sword_damage)
	storm.layer_count = layers
	storm.swords_per_layer = swords_per_layer_count
	storm.orbit_angular_speed = orbit_speed
	storm.impact_ring_radius = ring_radius
	storm.explosion_damage_multiplier = explode_mult

	var host := get_parent() if get_parent() != null else self
	host.add_child(storm)
	storm.global_position = project_to_ground(global_position)
	return storm


## Kích hoạt rung màn hình (Screen Shake) với cường độ, thời gian và tần số tùy chỉnh
func trigger_screen_shake(intensity: float, duration: float, frequency: float = 45.0) -> void:
	if intensity <= 0.0 or duration <= 0.0:
		return
	screen_shake_intensity = intensity
	screen_shake_duration = duration
	screen_shake_timer = duration
	screen_shake_frequency = frequency
	last_screen_shake_intensity = intensity
	last_screen_shake_duration = duration
	_update_screen_shake(0.016)


func _update_screen_shake(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if screen_shake_timer > 0.0:
		screen_shake_timer = maxf(screen_shake_timer - delta, 0.0)
		var ratio := screen_shake_timer / maxf(screen_shake_duration, 0.001)
		var phase := (screen_shake_duration - screen_shake_timer) * screen_shake_frequency
		current_screen_shake_offset = Vector2(
			sin(phase * 1.13 + 0.4) * screen_shake_intensity * ratio,
			cos(phase * 1.47 + 0.9) * screen_shake_intensity * ratio
		)
		if cam != null:
			cam.h_offset = current_screen_shake_offset.x
			cam.v_offset = current_screen_shake_offset.y
		if camera_pivot != null and not is_camera_locked:
			camera_pivot.position = Vector3(current_screen_shake_offset.x, current_screen_shake_offset.y, 0.0)
	elif current_screen_shake_offset != Vector2.ZERO:
		current_screen_shake_offset = Vector2.ZERO
		if cam != null:
			cam.h_offset = 0.0
			cam.v_offset = 0.0
		if camera_pivot != null and not is_camera_locked:
			camera_pivot.position = Vector3.ZERO
	if _watch_k > 0.0 and camera_pivot != null and not is_camera_locked:
		camera_pivot.position = _watch_offset() * _watch_k + Vector3(current_screen_shake_offset.x, current_screen_shake_offset.y, 0.0)


## Cú đập vòng tròn của `Knockup_hammer` theo mốc tụ lực (0.5s Xanh / 1.2s Vàng / 2.4s Đỏ)
func hammer_knockup_slam(
	radius: float,
	push_speed: float,
	stun_duration: float = 0.0,
	knockdown: bool = false,
	ring_color: Color = Color(0.25, 0.95, 0.45),
	charge_tier: int = 1
) -> void:
	radius = _endless_param(&"hammer_slam_radius", radius)
	stun_duration = _endless_param(&"hammer_slam_stun", stun_duration)
	var fwd := forward()
	var slam_center := project_to_ground(global_position + fwd * 1.1)
	ambush_probe(&"hammer", slam_center, radius + 0.6)
	if combat_modifier != null and combat_modifier.has_method("on_hammer_slam"):
		combat_modifier.call("on_hammer_slam", slam_center)

	# Hiệu ứng hố nứt lún mặt đất + mảnh đất văng lên + ánh dung nham (tùy Mốc 1 / 2 / 3)
	var host := get_parent() if get_parent() != null else self
	var crater := HAMMER_CRATER_VFX_SCRIPT.new()
	crater.name = "HammerSlamRing"
	crater.tier = charge_tier
	crater.crater_radius = radius
	crater.accent_color = ring_color
	host.add_child(crater)
	crater.global_position = slam_center
	last_hammer_crater = crater
	Sfx.play_3d(&"hammer_knockup_slam", slam_center, 1.0, 0.05, 1.05 - float(charge_tier - 1) * 0.06)

	var tier_mult := 1.4
	if charge_tier == 2:
		tier_mult = 1.8
	elif charge_tier >= 3:
		tier_mult = 2.4
	var slam_dmg := float(hammer_damage) * tier_mult
	if is_thunder_awakened():
		thunder_hold_storm(slam_center, radius)

	var enemies := find_enemies_in_sphere(slam_center + Vector3.UP * 0.7, radius)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if not enemy.is_in_group("enemy"):
			if enemy.has_method("on_hammer_wave_hit"):
				enemy.call("on_hammer_wave_hit", slam_center, &"hammer_hold")
			elif enemy.has_method("on_tail_hit"):
				enemy.call("on_tail_hit", slam_center, false)
			continue
		var diff := enemy.global_position - slam_center
		diff.y = 0.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		var vel := push_dir * push_speed + Vector3(0.0, 2.4 if knockdown else 1.4, 0.0)
		var eff_stun := maxf(0.45, stun_duration)

		apply_enemy_displacement(enemy, vel, eff_stun, &"hammer_slam")
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, slam_dmg)
			apply_enemy_displacement(enemy, vel, eff_stun, &"hammer_slam")
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", slam_dmg)
			apply_enemy_displacement(enemy, vel, eff_stun, &"hammer_slam")

		if (stun_duration > 0.0 or knockdown) and enemy.has_method("apply_stun"):
			enemy.call("apply_stun", stun_duration, knockdown)
		apply_enemy_slow(enemy, hammer_slow_duration, hammer_slow_multiplier)
		if combat_vfx != null and is_instance_valid(combat_vfx):
			combat_vfx.on_player_attack_hit(enemy, true)


## Triệu hồi chuỗi 7 vụ nổ hình tròn tiến về phía trước (`HammerShockwaveChain`) cho `Skill_e_hammer`
func spawn_hammer_shockwave_chain(
	count: int = 7,
	first_dist: float = 1.6,
	step_dist: float = 1.45,
	step_interval_sec: float = 0.08,
	base_rad: float = 1.6,
	final_ratio: float = 1.5,
	push_spd: float = 13.5,
	override_forward: Vector3 = Vector3.ZERO
) -> Node3D:
	count = int(_endless_param(&"hammer_chain_count", float(count)))
	var thunder := is_thunder_awakened()
	if thunder:
		# Thần Lôi: phạm vi chuỗi nổ x2 (bán kính + độ dài), mỗi vụ nổ có sét giáng xuống
		base_rad *= thunder_e_range_mult
		step_dist *= thunder_e_range_mult
		first_dist *= lerpf(1.0, thunder_e_range_mult, 0.5)
	var chain: Node3D = HAMMER_SHOCKWAVE_CHAIN_SCRIPT.new()
	chain.name = "HammerShockwaveChain"
	chain.caster = self
	var fwd := override_forward if override_forward.length_squared() > 0.001 else forward()
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()
	chain.cast_origin = Vector3(global_position.x, global_position.y, global_position.z)
	chain.cast_forward = fwd
	chain.explosion_count = count
	chain.first_explosion_distance = first_dist
	chain.step_distance = step_dist
	chain.step_interval = step_interval_sec
	chain.base_radius = base_rad
	chain.final_scale_ratio = final_ratio
	chain.pushback_speed = push_spd
	chain.damage_per_explosion = float(hammer_damage) * hammer_e_mult
	chain.thunder_strikes = thunder

	var host := get_parent() if get_parent() != null else self
	chain.position = Vector3.ZERO
	host.add_child(chain)
	return chain


# --- Hệ thống Súng (Gun: Cường hóa Skill E, Tự nhắm mục tiêu, Đạn tốc độ cao & Kameha xuyên thấu) ---

## Lấy node `Gun` bên trong `WeaponHolder`
func get_gun_node() -> Node3D:
	if weapon_holder == null:
		return null
	return weapon_holder.get_node_or_null(NodePath(WEAPON_GUN)) as Node3D


## Lấy vị trí đầu nòng súng (`MuzzlePoint`) trong không gian thế giới
func get_gun_muzzle_position() -> Vector3:
	var gun_node := get_gun_node()
	if gun_node != null and is_instance_valid(gun_node):
		var muzzle := gun_node.find_child("MuzzlePoint", true, false) as Node3D
		if muzzle != null and is_instance_valid(muzzle):
			return muzzle.global_position
		return gun_node.global_position
	return global_position + Vector3(0.0, strike_height, 0.0) + forward() * 0.65


## Bật / tắt trạng thái cường hóa của Súng (nhấn E lần 1 bật phát sáng quanh súng + đẩy lùi, nhấn E lần 2 tắt)
func toggle_gun_enhancement() -> bool:
	if not is_gun_enhanced and get_passive() < gun_enhanced_shot_cost and not is_thunder_awakened():
		get_tree().call_group("hud", "flash_message", "Không đủ năng lượng cho đạn đại bác", 1.2)
		Sfx.play(&"stamina_empty", -4.0, 0.03)
		return false
	if not is_gun_enhanced and not skill_ok("e", WEAPON_GUN):
		return false
	set_gun_enhanced(not is_gun_enhanced)
	Sfx.play(&"gun_enhance_toggle", -1.5, 0.04, 1.05 if is_gun_enhanced else 0.88)
	return is_gun_enhanced


## Đặt trạng thái cường hóa (`is_gun_enhanced`) và hiển thị/ẩn hào quang phát sáng xung quanh cây súng
func set_gun_enhanced(active: bool) -> void:
	is_gun_enhanced = active
	var gun_node := get_gun_node()
	if gun_node == null or not is_instance_valid(gun_node):
		return

	if active:
		if gun_enhance_aura_node == null or not is_instance_valid(gun_enhance_aura_node):
			gun_enhance_aura_node = _create_gun_enhance_aura(gun_node)
		gun_enhance_aura_node.visible = true

		if _gun_enhance_overlay_mat == null:
			_gun_enhance_overlay_mat = StandardMaterial3D.new()
			_gun_enhance_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_gun_enhance_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_gun_enhance_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_gun_enhance_overlay_mat.albedo_color = Color(1.0, 0.45, 0.15, 0.42)
			_gun_enhance_overlay_mat.emission_enabled = true
			_gun_enhance_overlay_mat.emission = Color(1.0, 0.42, 0.12)
			_gun_enhance_overlay_mat.emission_energy_multiplier = 2.6
		_apply_gun_mesh_overlay(gun_node, _gun_enhance_overlay_mat)
	else:
		if gun_enhance_aura_node != null and is_instance_valid(gun_enhance_aura_node):
			gun_enhance_aura_node.visible = false
		_apply_gun_mesh_overlay(gun_node, null)


func _create_gun_enhance_aura(gun_node: Node3D) -> Node3D:
	var pivot := gun_node.get_node_or_null("GunPivot") as Node3D
	var parent_target: Node3D = pivot if pivot != null else gun_node
	var aura := Node3D.new()
	aura.name = "GunEnhanceAura"
	parent_target.add_child(aura)
	aura.position = Vector3(0.0, 0.22, -0.06)

	var aura_mat := StandardMaterial3D.new()
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.albedo_color = Color(1.0, 0.48, 0.16, 0.48)
	aura_mat.emission_enabled = true
	aura_mat.emission = Color(1.0, 0.42, 0.12)
	aura_mat.emission_energy_multiplier = 3.4

	# Lớp vỏ hào quang bao quanh thân và nòng súng
	var shell := CylinderMesh.new()
	shell.top_radius = 0.085
	shell.bottom_radius = 0.095
	shell.height = 0.56
	shell.radial_segments = 16
	var shell_mi := MeshInstance3D.new()
	shell_mi.name = "AuraShell"
	shell_mi.mesh = shell
	shell_mi.material_override = aura_mat
	shell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.add_child(shell_mi)

	# Nguồn sáng thực chiếu quanh cây súng
	var light := OmniLight3D.new()
	light.name = "EnhanceLight"
	light.light_color = Color(1.0, 0.48, 0.18)
	light.light_energy = 2.0
	light.omni_range = 2.2
	aura.add_child(light)

	return aura


func _apply_gun_mesh_overlay(root_node: Node, overlay: Material) -> void:
	for child in root_node.get_children():
		if child.name == "GunEnhanceAura" or child.name == "GunBarrelGlow":
			continue
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = overlay
		_apply_gun_mesh_overlay(child, overlay)


## Bật / tắt hiệu ứng tụ lực Kameha ở đầu nòng súng (`GunKamehaChargeVFX`) khi giữ E (`Hold_gun`)
func set_gun_barrel_glow(active: bool, intensity: float = 1.0, delta: float = 0.016) -> void:
	is_gun_barrel_glowing = active
	var gun_node := get_gun_node()
	if gun_node == null or not is_instance_valid(gun_node):
		return

	if active:
		if gun_barrel_glow_node == null or not is_instance_valid(gun_barrel_glow_node):
			var muzzle := gun_node.find_child("MuzzlePoint", true, false) as Node3D
			var attach_parent: Node3D = muzzle if muzzle != null else gun_node
			var charge_vfx: Node3D = GUN_KAMEHA_CHARGE_VFX_SCRIPT.new()
			charge_vfx.name = "GunBarrelGlow"
			attach_parent.add_child(charge_vfx)
			gun_barrel_glow_node = charge_vfx

		gun_barrel_glow_node.visible = true
		var ratio := clampf(intensity, 0.05, 1.5)
		if gun_barrel_glow_node.has_method("update_charge"):
			gun_barrel_glow_node.call("update_charge", maxf(delta, 0.016), minf(ratio, 1.0), is_gun_enhanced)
	else:
		if gun_barrel_glow_node != null and is_instance_valid(gun_barrel_glow_node):
			gun_barrel_glow_node.visible = false


## Bật / tắt hiệu ứng ánh sáng tương phản khi tụ / bắn Kameha Súng:
## - Hạ độ sáng đèn chính (`DirectionalLight3D`) và ánh sáng môi trường (`WorldEnvironment`) xung quanh.
## - Chiếu nguồn sáng xanh rực phía trước mặt/ngực Foxy để mặt trước sáng xanh còn sau lưng tối đi, đồng thời rọi xanh lên cảnh vật xung quanh.
func set_gun_kameha_lighting(active: bool, charge_ratio: float = 1.0, firing: bool = false) -> void:
	if active:
		if not is_gun_kameha_lighting_active:
			_capture_scene_lights_for_kameha()
		is_gun_kameha_lighting_active = true
		var c := clampf(charge_ratio, 0.0, 1.0)
		var dim_factor := 0.14 if firing else lerpf(0.55, 0.18, c)
		for entry: Dictionary in _saved_dir_lights:
			var l := entry.get("light") as DirectionalLight3D
			if l != null and is_instance_valid(l):
				l.light_energy = float(entry.get("energy", 1.0)) * dim_factor
		if _saved_env != null and is_instance_valid(_saved_env) and _saved_env.environment != null:
			if _saved_ambient_energy >= 0.0:
				_saved_env.environment.ambient_light_energy = _saved_ambient_energy * dim_factor
			if _saved_bg_energy >= 0.0:
				_saved_env.environment.background_energy_multiplier = _saved_bg_energy * lerpf(1.0, 0.35, 1.0 if firing else c)

		_ensure_kameha_front_lights()
		if _kameha_front_light != null and is_instance_valid(_kameha_front_light):
			_kameha_front_light.visible = true
			_kameha_front_light.light_energy = (9.5 * maxf(c, 0.15)) if firing else lerpf(3.2, 8.2, c)
		if _kameha_env_bounce_light != null and is_instance_valid(_kameha_env_bounce_light):
			_kameha_env_bounce_light.visible = true
			_kameha_env_bounce_light.light_energy = (6.8 * maxf(c, 0.15)) if firing else lerpf(2.2, 5.2, c)
	else:
		if not is_gun_kameha_lighting_active and _saved_dir_lights.is_empty() and _saved_env == null:
			if _kameha_front_light != null and is_instance_valid(_kameha_front_light):
				_kameha_front_light.visible = false
			if _kameha_env_bounce_light != null and is_instance_valid(_kameha_env_bounce_light):
				_kameha_env_bounce_light.visible = false
			return
		is_gun_kameha_lighting_active = false
		for entry: Dictionary in _saved_dir_lights:
			var l := entry.get("light") as DirectionalLight3D
			if l != null and is_instance_valid(l):
				l.light_energy = float(entry.get("energy", l.light_energy))
		_saved_dir_lights.clear()
		if _saved_env != null and is_instance_valid(_saved_env) and _saved_env.environment != null:
			if _saved_ambient_energy >= 0.0:
				_saved_env.environment.ambient_light_energy = _saved_ambient_energy
			if _saved_bg_energy >= 0.0:
				_saved_env.environment.background_energy_multiplier = _saved_bg_energy
		_saved_env = null
		_saved_ambient_energy = -1.0
		_saved_bg_energy = -1.0
		if _kameha_front_light != null and is_instance_valid(_kameha_front_light):
			_kameha_front_light.visible = false
		if _kameha_env_bounce_light != null and is_instance_valid(_kameha_env_bounce_light):
			_kameha_env_bounce_light.visible = false


func _capture_scene_lights_for_kameha() -> void:
	_saved_dir_lights.clear()
	_saved_env = null
	_saved_ambient_energy = -1.0
	_saved_bg_energy = -1.0
	if not is_inside_tree() or get_tree() == null:
		return
	var root := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	if root == null:
		return
	for n in root.find_children("*", "DirectionalLight3D", true, false):
		var dl := n as DirectionalLight3D
		if dl != null and not is_ancestor_of(dl):
			_saved_dir_lights.append({"light": dl, "energy": dl.light_energy})
	for n in root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we != null and we.environment != null:
			_saved_env = we
			_saved_ambient_energy = we.environment.ambient_light_energy
			_saved_bg_energy = we.environment.background_energy_multiplier
			break


func _ensure_kameha_front_lights() -> void:
	var attach_parent: Node3D = visual_root if visual_root != null else self
	if _kameha_front_light == null or not is_instance_valid(_kameha_front_light):
		_kameha_front_light = OmniLight3D.new()
		_kameha_front_light.name = "KamehaFrontLight"
		_kameha_front_light.light_color = Color(0.18, 0.78, 1.0)
		_kameha_front_light.light_energy = 5.5
		_kameha_front_light.omni_range = 6.5
		_kameha_front_light.omni_attenuation = 1.35
		_kameha_front_light.shadow_enabled = false
		# Đặt phía trước mặt & nòng súng (+Z trong visual_root) để mặt trước rực xanh còn lưng tối lại
		_kameha_front_light.position = Vector3(0.0, 1.08, 1.28)
		attach_parent.add_child(_kameha_front_light)
	if _kameha_env_bounce_light == null or not is_instance_valid(_kameha_env_bounce_light):
		_kameha_env_bounce_light = OmniLight3D.new()
		_kameha_env_bounce_light.name = "KamehaEnvBounceLight"
		_kameha_env_bounce_light.light_color = Color(0.12, 0.70, 1.0)
		_kameha_env_bounce_light.light_energy = 4.2
		_kameha_env_bounce_light.omni_range = 15.0
		_kameha_env_bounce_light.omni_attenuation = 1.15
		_kameha_env_bounce_light.shadow_enabled = false
		_kameha_env_bounce_light.position = Vector3(0.0, 1.35, 3.2)
		attach_parent.add_child(_kameha_env_bounce_light)


## Tính vị trí 3D con trỏ chuột trên mặt phẳng ngang (dùng làm điểm đáp đạn đại bác parabol).
func get_mouse_aim_world_position(plane_y: float = -9999.0, override_mouse_pos: Vector2 = Vector2(-1.0, -1.0)) -> Dictionary:
	if not gun_mouse_aim_enabled or not is_inside_tree() or get_viewport() == null:
		return {"valid": false, "pos": Vector3.ZERO}
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	if cam == null:
		return {"valid": false, "pos": Vector3.ZERO}
	var mouse_pos := override_mouse_pos if override_mouse_pos.x >= 0.0 else (_test_mouse_pos_override if _test_mouse_pos_override.x >= 0.0 else vp.get_mouse_position())
	if override_mouse_pos.x < 0.0 and not _has_mouse_aim and mouse_pos == Vector2.ZERO:
		return {"valid": false, "pos": Vector3.ZERO}
	var target_y := global_position.y if plane_y < -9000.0 else plane_y
	var ray_origin := cam.project_ray_origin(mouse_pos)
	var ray_dir := cam.project_ray_normal(mouse_pos)
	if absf(ray_dir.y) < 0.0005:
		return {"valid": false, "pos": Vector3.ZERO}
	var t := (target_y - ray_origin.y) / ray_dir.y
	if t <= 0.0:
		return {"valid": false, "pos": Vector3.ZERO}
	return {"valid": true, "pos": ray_origin + ray_dir * t}


## Chiếu tia từ camera qua con trỏ chuột: chạm điểm trúng đòn của mục tiêu trên cao (group "gun_air_target" – thân
## Rồng Đỏ màn boss Núi) → {valid, pos (điểm chạm trên thân), target}. Đòn tầm xa (đạn, đại bác, Kamehameha, sóng kiếm)
## bay 3D tới đúng điểm này. Không chạm (con trỏ trên đất / trời) → valid = false, đòn bay như thường.
func get_mouse_body_aim() -> Dictionary:
	var none := {"valid": false, "pos": Vector3.ZERO, "target": null}
	if not gun_mouse_aim_enabled or not _has_mouse_aim or not is_inside_tree() or get_viewport() == null:
		return none
	if get_tree() == null or get_tree().get_first_node_in_group("gun_air_target") == null:
		return none
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	if cam == null:
		return none
	# màn boss khóa con trỏ giữa màn hình (MountainBossController đặt _test_mouse_pos_override = tâm màn hình)
	var mp := _test_mouse_pos_override if _test_mouse_pos_override.x >= 0.0 else vp.get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var to := from + cam.project_ray_normal(mp) * 400.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 16)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var excl: Array[RID] = []
	for _i in 6:
		q.exclude = excl
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return none
		var col := hit["collider"] as Node
		var owner_part := col.get_parent() if col != null else null
		if owner_part != null and owner_part.is_in_group("gun_air_target"):
			return {"valid": true, "pos": hit["position"], "target": owner_part}
		if col is CollisionObject3D:
			excl.append((col as CollisionObject3D).get_rid())
		else:
			return none
	return none


## Tính hướng bắn theo vị trí con trỏ chuột trên mặt phẳng ngang (độ cao không đổi).
## Con trỏ nằm trên thân mục tiêu trên cao (get_mouse_body_aim) → hướng ngang tới đúng điểm đó.
## Trả về Vector3.ZERO nếu chưa dùng chuột hoặc không chiếu được tia.
func get_mouse_aim_direction(plane_y: float = -9999.0, override_mouse_pos: Vector2 = Vector2(-1.0, -1.0)) -> Vector3:
	if override_mouse_pos.x < 0.0:
		var body := get_mouse_body_aim()
		if bool(body["valid"]):
			var fd: Vector3 = body["pos"] - global_position
			fd.y = 0.0
			if fd.length_squared() > 0.02:
				return fd.normalized()
	var res := get_mouse_aim_world_position(global_position.y + 0.9 if plane_y < -9000.0 else plane_y, override_mouse_pos)
	if not bool(res.get("valid", false)):
		return Vector3.ZERO
	var hit_pos: Vector3 = res["pos"]
	var dir := Vector3(hit_pos.x - global_position.x, 0.0, hit_pos.z - global_position.z)
	if dir.length_squared() < 0.02:
		return Vector3.ZERO
	return dir.normalized()


var _aim_cache: Array[Node3D] = []
var _aim_cache_frame := -1
var _aim_cache_key := Vector4.INF


## Quái / vật trong tầm ngắm – bắn súng hỏi 2 lần mỗi bước vật lý (xoay người rồi bắn), tìm 1 lần dùng chung
func _aim_candidates(radius: float) -> Array[Node3D]:
	var key := Vector4(global_position.x, global_position.y, global_position.z, radius)
	var fr := Engine.get_physics_frames()
	if fr != _aim_cache_frame or key != _aim_cache_key:
		_aim_cache_frame = fr
		_aim_cache_key = key
		_aim_cache = find_enemies_in_sphere(global_position, radius)
	return _aim_cache


## Tự động tìm mục tiêu gần nhất trong phạm vi và xoay mặt Foxy về hướng mục tiêu đó ngay lập tức
func aim_at_nearest_enemy(max_range: float = -1.0) -> Node3D:
	var search_rad := gun_auto_aim_radius * gun_range_mult if max_range <= 0.0 else max_range
	var candidates := _aim_candidates(search_rad)
	# Ưu tiên công tắc giải đố đang đứng sát bên (<= 8.5m, có LOS) nếu không có quái sống ở gần (<= 12m),
	# tránh quái ở Arena xa (> 12m) cướp góc xoay của Foxy khi đang bắn máng nước.
	var my_xz := Vector2(global_position.x, global_position.z)
	var best_enemy_los: Node3D = null
	var enemy_los_dist := INF
	var best_enemy_any: Node3D = null
	var enemy_any_dist := INF
	var best_obj: Node3D = null
	var obj_dist := INF

	for c in candidates:
		if c == null or not is_instance_valid(c):
			continue
		# bia / ếch đứng xa (gun_target) chỉ được tự nhắm trong nón trước mặt (_facing_gun_switch)
		if c.is_in_group("no_gun_auto_aim") or c.has_method("try_reflect_bullet") or c.is_in_group("gun_target") or _aim_skips_shielded(c):
			continue
		var d_xz := my_xz.distance_to(Vector2(c.global_position.x, c.global_position.z))
		if c.is_in_group("enemy") or c.get_node_or_null("HurtArea3D") != null:
			if d_xz < enemy_any_dist:
				best_enemy_any = c
				enemy_any_dist = d_xz
			if d_xz < enemy_los_dist and _has_gun_line_of_sight(c):
				best_enemy_los = c
				enemy_los_dist = d_xz
		else:
			if c.is_in_group("chest"):
				if c.get("is_open") == true:
					continue
				var max_open_d := float(c.get("open_range")) if "open_range" in c else 3.0
				if d_xz > max_open_d:
					continue
			elif "interact_range" in c:
				var max_int_d := float(c.get("interact_range"))
				if d_xz > max_int_d:
					continue
			if d_xz < obj_dist and _has_gun_line_of_sight(c):
				best_obj = c
				obj_dist = d_xz

	# mắt công tắc / bia / ếch nằm trong nón trước mặt Foxy → ưu tiên hơn quái
	var best_target: Node3D = _facing_gun_switch(candidates)
	if best_target == null and best_enemy_any == null and combat_modifier != null:
		best_target = _nearest_boss_object(candidates)
	if best_target == null and best_obj != null and best_obj.is_in_group("weapon_switch") and obj_dist <= 8.5:
		if best_enemy_los == null or (enemy_los_dist > 12.0 and obj_dist * 2.0 < enemy_los_dist):
			best_target = best_obj
	if best_target == null:
		if best_enemy_los != null:
			best_target = best_enemy_los
		elif best_obj != null:
			best_target = best_obj
		else:
			best_target = best_enemy_any

	last_gun_target = best_target
	if best_target != null and is_instance_valid(best_target):
		var to_target := best_target.global_position - global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.0001:
			face_direction(to_target.normalized(), true)
		return best_target

	# Nếu không có mục tiêu trong tầm, ưu tiên xoay theo hướng di chuyển hiện tại
	var move_dir := get_move_direction()
	if move_dir != Vector3.ZERO:
		face_direction(move_dir, true)
	return null


## Vô Tận: không còn quái nào để bắn (Boss đang có khiên) → Trụ / hoa / Cầu Cát gần nhất ở mọi hướng, không cần quay mặt
func _nearest_boss_object(candidates: Array) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for c in candidates:
		var n := c as Node3D
		if n == null or not is_instance_valid(n) or not n.is_in_group("gun_target") \
				or not (n.has_method("is_aimable") and bool(n.call("is_aimable"))):
			continue
		var d := Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()
		if d < best_d and _has_gun_line_of_sight(n):
			best = n
			best_d = d
	return best


## Quái / bia / mắt công tắc gần nhất nằm sát hướng ngắm `dir` (±`gun_touch_assist_deg`), không bị che – null nếu không có.
## Vật khác (rương, dây leo…) không bẻ hướng: đạn bay thẳng theo hướng kéo tự trúng.
func find_gun_assist_target(dir: Vector3) -> Node3D:
	if gun_touch_assist_deg <= 0.0:
		return null
	var min_dot := cos(deg_to_rad(gun_touch_assist_deg))
	for n in _aim_candidates(gun_auto_aim_radius * gun_range_mult):   # đã xếp gần → xa
		if n == null or not is_instance_valid(n) or n.is_in_group("no_gun_auto_aim") or n.has_method("try_reflect_bullet"):
			continue
		if n.is_in_group("gun_target"):
			if not (n.has_method("is_aimable") and bool(n.call("is_aimable"))):
				continue
		elif n.is_in_group("weapon_obstacle"):
			if int(n.get("kind")) != 2 or bool(n.get("is_on")):
				continue
		elif not n.is_in_group("enemy") and n.get_node_or_null("HurtArea3D") == null:
			continue
		var to := n.global_position - global_position
		to.y = 0.0
		if to.length_squared() > 0.01 and dir.dot(to.normalized()) >= min_dot and _has_gun_line_of_sight(n):
			return n
	return null


## Mắt công tắc (WeaponObstacle EYE_SWITCH chưa phá) hoặc bia bắn (group "gun_target", `is_aimable()`)
## trong ±`gun_switch_cone_deg` quanh hướng đang giữ phím
## (không giữ phím thì hướng đang nhìn), không bị chặn tầm ngắm – chọn cái lệch ít nhất
func _facing_gun_switch(candidates: Array) -> Node3D:
	var facing := get_move_direction()
	if facing == Vector3.ZERO:
		facing = forward()
	var best: Node3D = null
	var best_dot := -2.0
	for c in candidates:
		var n := c as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var cone := gun_switch_cone_deg
		if n.is_in_group("gun_target"):
			# bia bắn (ShootingGallery): chỉ bia đang dựng, chưa trúng; nón tự nhắm hẹp riêng (aim_cone)
			if not (n.has_method("is_aimable") and bool(n.call("is_aimable"))):
				continue
			if n.has_method("aim_cone"):
				cone = float(n.call("aim_cone"))
		elif not n.is_in_group("weapon_obstacle") or not ("kind" in n) or int(n.get("kind")) != 2 or bool(n.get("is_on")):
			continue
		var to := n.global_position - global_position
		to.y = 0.0
		if to.length_squared() < 0.01:
			continue
		var d := facing.dot(to.normalized())
		if d >= cos(deg_to_rad(cone)) and d >= best_dot and _has_gun_line_of_sight(n):
			best_dot = d
			best = n
	return best


## Kiểm tra đường ngắm từ Foxy tới mục tiêu không bị tường hoặc vật cản (layer 1 / bullet_blocker) chặn
func _has_gun_line_of_sight(target: Node3D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var from_pos := global_position + Vector3(0.0, 1.0, 0.0)
	var to_pos := Vector3(target.global_position.x, global_position.y + 1.0, target.global_position.z)
	var space := get_world_3d().direct_space_state
	var exclude_rids: Array[RID] = [get_rid()]
	for _hop in range(8):
		var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
		q.exclude = exclude_rids
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		var col := hit.get("collider") as Node
		if col == null:
			return true
		var hit_target := false
		var pass_through := false
		var cur := col
		while cur != null:
			if cur == target or target.is_ancestor_of(cur):
				hit_target = true
				break
			if cur.is_in_group("bullet_pass_through"):
				pass_through = true
			cur = cur.get_parent()
		if hit_target:
			return true
		if pass_through and col is CollisionObject3D:
			exclude_rids.append((col as CollisionObject3D).get_rid())
			continue
		return false
	return false


## Bắn ra 1 viên đạn tốc độ cao (`GunBullet`) theo hướng `dir` (mặc định là hướng nhìn hiện tại của Foxy)
func spawn_gun_bullet(
	dir: Vector3 = Vector3.ZERO,
	spd: float = -1.0,
	damage_mult: float = 1.0,
	spawn_offset_forward: float = 0.60,
	passive_swing_id: int = 0,
	passive_gain: int = 0
) -> Node3D:
	var bullet: Area3D = GUN_BULLET_SCRIPT.new()
	bullet.name = "GunBullet"
	var shoot_dir := dir if dir.length_squared() > 0.0001 else forward()
	shoot_dir.y = 0.0
	if shoot_dir.length_squared() < 0.0001:
		shoot_dir = Vector3.BACK
	else:
		shoot_dir = shoot_dir.normalized()

	bullet.caster = self
	bullet.direction = shoot_dir
	bullet.speed = gun_bullet_speed if spd <= 0.0 else spd
	bullet.damage = float(gun_damage) * gun_bullet_scale * damage_mult
	bullet.max_distance = gun_bullet_range * gun_range_mult
	bullet.is_enhanced = is_gun_enhanced
	var shot_kind := current_hit_kind()
	if shot_kind == "ult" or shot_kind == "dash":
		bullet.hit_kind = shot_kind
	if is_gun_enhanced and _endless_param(&"gun_enhanced_pierce", 0.0) > 0.0:
		bullet.piercing = true
	bullet.enhanced_push_speed = gun_enhanced_push_speed
	bullet.passive_swing_id = passive_swing_id
	bullet.passive_gain_amount = passive_gain
	# Con trỏ chuột nằm trên thân Rồng Đỏ (màn boss Núi) và đang bắn về phía đó → đạn bay 3D tới đúng điểm con trỏ
	# chỉ (bình thường đạn bay ngang mặt đất). Không tự nhắm đầu rồng nữa.
	var body := get_mouse_body_aim()
	if bool(body["valid"]):
		var aim: Vector3 = body["pos"] - (global_position + Vector3.UP * 0.9)
		var aim_flat := Vector3(aim.x, 0.0, aim.z)
		if aim.length() > 0.5 and (aim_flat.length() < 0.5 or rad_to_deg(aim_flat.normalized().angle_to(shoot_dir)) < 35.0):
			bullet.set("direction", aim.normalized())
			bullet.set("aim_3d", true)
			bullet.set("max_distance", maxf(float(bullet.get("max_distance")), aim.length() + 6.0))

	var host := get_parent() if get_parent() != null else self
	host.add_child(bullet)

	var muzzle_pos := get_gun_muzzle_position()
	var spawn_pos := Vector3(
		global_position.x + shoot_dir.x * spawn_offset_forward,
		clampf(muzzle_pos.y, global_position.y + 0.55, global_position.y + 1.15),
		global_position.z + shoot_dir.z * spawn_offset_forward
	)
	bullet.global_position = spawn_pos
	_spawn_gun_muzzle_flash(muzzle_pos)
	Sfx.play(&"gun_cannonball" if is_gun_enhanced else &"gun_shot", -2.0, 0.07)
	return bullet


## Bắn 1 viên đạn đại bác tròn bay theo quỹ đạo parabol thấp qua đầu Foxy tới vị trí chuột (Skill E Súng)
func spawn_gun_cannonball(
	landing_pos: Vector3,
	damage_mult: float = 2.5,
	passive_swing_id: int = 0,
	passive_gain: int = 0
) -> Node3D:
	var ball: Area3D = GUN_BULLET_SCRIPT.new()
	ball.name = "GunCannonball"
	var flat := Vector3(landing_pos.x - global_position.x, 0.0, landing_pos.z - global_position.z)
	# đích trên thân mục tiêu cao (con trỏ chỉ vào thân Rồng Đỏ – get_mouse_body_aim): rơi đúng điểm đó trong không gian
	# chỉ khi con trỏ thật sự đang chỉ vào thân mục tiêu cao (màn boss Núi) – màn khác giữ nguyên đường đạn cũ
	var air_shot := landing_pos.y > global_position.y + 1.2 and bool(get_mouse_body_aim()["valid"])
	var horiz_dist := clampf(flat.length(), 1.5, 30.0 if air_shot else gun_bullet_range * gun_range_mult)
	var shoot_dir := flat.normalized() if flat.length_squared() > 0.001 else forward()
	var end_pos := project_to_ground(global_position + shoot_dir * horiz_dist) + Vector3(0.0, 0.25, 0.0)
	if air_shot:
		end_pos = Vector3(global_position.x, landing_pos.y, global_position.z) + shoot_dir * horiz_dist
	var muzzle_pos := get_gun_muzzle_position()
	var start_pos := Vector3(
		global_position.x + shoot_dir.x * 0.55,
		clampf(muzzle_pos.y, global_position.y + 0.65, global_position.y + 1.15),
		global_position.z + shoot_dir.z * 0.55
	)

	ball.caster = self
	ball.direction = shoot_dir
	ball.damage = float(gun_damage) * gun_cannonball_scale * damage_mult
	ball.is_enhanced = true
	ball.is_parabolic = true
	ball.parabola_start = start_pos
	ball.parabola_target = end_pos
	ball.parabola_flight_time = clampf(horiz_dist / 16.0, 0.28, 0.85)
	# Đỉnh parabol thấp, chỉ vượt nhẹ qua đầu Foxy (~1.85m trên mặt đất)
	var peak_y := global_position.y + 1.85
	ball.parabola_arc_lift = clampf(peak_y - (start_pos.y + end_pos.y) * 0.5, 0.45, 1.35)
	if air_shot:
		# bắn vồng cao rồi rơi xuống điểm đích – bay lâu hơn nên mục tiêu di chuyển dễ hụt
		ball.parabola_arc_lift = clampf(3.0 + horiz_dist * 0.15, 3.0, 7.0)
		ball.parabola_flight_time = clampf(horiz_dist / 12.0 + absf(end_pos.y - start_pos.y) / 25.0, 0.6, 1.6)
		ball.set("aim_3d", true)
	ball.explosion_radius = 2.6
	ball.cannonball_push_speed = 6.5
	ball.passive_swing_id = passive_swing_id
	ball.passive_gain_amount = passive_gain

	var host := get_parent() if get_parent() != null else self
	host.add_child(ball)
	ball.global_position = start_pos
	_spawn_gun_muzzle_flash(muzzle_pos)
	return ball


## Bắn ra luồng đạn năng lượng xuyên thấu kiểu Kamehameha (`GunKamehaBeam`) khi buông chuột sau `Hold_gun` >= 1s
func spawn_gun_kameha_beam(
	dir: Vector3 = Vector3.ZERO,
	max_len: float = 18.0,
	radius: float = 1.15,
	damage_override: float = -1.0,
	beam_duration: float = -1.0
) -> Node3D:
	var beam: Node3D = GUN_KAMEHA_BEAM_SCRIPT.new()
	beam.name = "GunKamehaBeam"
	var shoot_dir := dir if dir.length_squared() > 0.0001 else forward()
	shoot_dir.y = 0.0
	if shoot_dir.length_squared() < 0.0001:
		shoot_dir = Vector3.BACK
	else:
		shoot_dir = shoot_dir.normalized()

	beam.caster = self
	beam.direction = shoot_dir
	beam.max_length = max_len * gun_range_mult
	# con trỏ trên thân Rồng Đỏ → tia ngóc lên / chúc xuống bắn thẳng tới điểm đó
	var body := get_mouse_body_aim()
	var beam_from := global_position + Vector3(shoot_dir.x * 0.65, 0.85, shoot_dir.z * 0.65)
	if bool(body["valid"]):
		var to_pt: Vector3 = body["pos"] - beam_from
		var tf := Vector3(to_pt.x, 0.0, to_pt.z)
		if to_pt.length() > 1.0 and (tf.length() < 0.5 or rad_to_deg(tf.normalized().angle_to(shoot_dir)) < 40.0):
			beam.set("aim_3d", true)
			beam.direction = to_pt.normalized()
			beam.max_length = maxf(max_len, to_pt.length() + 4.0)
	beam.beam_radius = _endless_param(&"gun_beam_radius", radius)
	if damage_override >= 0.0:
		beam.damage = damage_override
	else:
		beam.damage = float(gun_damage) * (20.0 if is_gun_enhanced else 9.0)   # 12/2026 bản 6: 120 / 315 → 90 / 200
	if beam_duration > 0.0:
		beam.duration = beam_duration
	beam.is_enhanced = is_gun_enhanced
	beam.enhanced_push_speed = gun_enhanced_push_speed * 1.35
	beam.piercing = true

	var host := get_parent() if get_parent() != null else self
	host.add_child(beam)

	var start_pos := Vector3(
		global_position.x + shoot_dir.x * 0.65,
		global_position.y + 0.85,
		global_position.z + shoot_dir.z * 0.65
	)
	beam.global_position = start_pos
	Sfx.play(&"gun_kameha_beam", 0.5, 0.03)
	return beam


func _spawn_gun_muzzle_flash(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := get_parent() if get_parent() != null else self
	var fwd := forward()
	var yaw := atan2(fwd.x, fwd.z) if fwd.length_squared() > 0.0001 else 0.0
	var col := Color(1.0, 0.48, 0.18, 0.92) if is_gun_enhanced else Color(0.45, 0.92, 1.0, 0.88)
	# cầu sáng + nón nhọn về phía trước (+Z) + vòng xung kích ở đầu nòng, to dần ×1,95 rồi tắt trong 0,1 s
	var fx := FxBatch.of(self)
	var at := Transform3D(Basis(Vector3.UP, yaw), pos)
	var tip := Basis(Vector3.RIGHT, PI * 0.5)   # trục +Y của nón / vòng → +Z
	var parts := [[FxBatch.SPHERE_ADD, Transform3D(Basis.from_scale(Vector3.ONE * 0.16), Vector3.ZERO)],
		[FxBatch.CONE_ADD, Transform3D(tip * Basis.from_scale(Vector3(0.13, 0.42, 0.13)), Vector3(0, 0, 0.01))],
		[FxBatch.RING_ADD, Transform3D(tip * Basis.from_scale(Vector3.ONE * 0.42), Vector3(0, 0, 0.06))]]
	for p: Array in parts:
		fx.flash(p[0], at * (p[1] as Transform3D), at.scaled_local(Vector3.ONE * 1.95) * (p[1] as Transform3D), col, 0.10)

	if FxBatch.lights_off(self):
		return
	# Chớp sáng động rọi nền & tường khi bóp cò
	var m_light := OmniLight3D.new()
	m_light.name = "GunMuzzleFlash"
	m_light.light_color = Color(1.0, 0.52, 0.22) if is_gun_enhanced else Color(0.32, 0.88, 1.0)
	m_light.light_energy = 2.8 if is_gun_enhanced else 2.2
	m_light.omni_range = 4.2
	m_light.shadow_enabled = false
	host.add_child(m_light)
	m_light.global_position = pos
	var tw := m_light.create_tween()
	tw.tween_property(m_light, "light_energy", 0.0, 0.10)
	tw.tween_callback(m_light.queue_free)


func is_dead() -> bool:
	return health_node.hp <= 0


## Miễn ngắt (hyper-armor): trừ đòn đánh thường (state `attack`, chuột trái),
## các animation tấn công khác (`attack_dash`, `hold`, `knockup`, `skill_e`, `ultimate`,
## và `dash` khi cầm Quạt) chỉ nhận sát thương mà không bị đẩy lùi hay ngắt vào state `hurt`.
func is_interrupt_immune() -> bool:
	if is_thunder_awakened():
		return true
	if fsm == null or fsm.current_state == null:
		return false
	var s := String(fsm.current_state.name).to_lower()
	if s in ["attack_dash", "hold", "knockup", "skill_e", "ultimate"]:
		return true
	return s == "dash" and current_weapon == WEAPON_FAN


## Nhận đòn từ HurtArea3D → Health xử lý (trừ máu, bất tử, đẩy lùi), giống player.gd
func _on_hurt(hit_direction: Vector3, damage: float) -> void:
	health_node.damage(int(damage), global_position - hit_direction)


func _setup_combat_vfx() -> void:
	combat_vfx = COMBAT_FEEL_VFX_SCRIPT.new()
	combat_vfx.name = "CombatFeelVfx"
	add_child(combat_vfx)
	if health_node != null:
		combat_vfx.update_health(health_node.hp, health_node.max_hp)


func _on_attack_landed_combat_vfx(target: Node) -> void:
	if combat_vfx != null and is_instance_valid(combat_vfx):
		combat_vfx.on_player_attack_hit(target, false)


func trigger_web_screen_effect(duration: float = 2.0) -> void:
	if combat_vfx != null and is_instance_valid(combat_vfx):
		combat_vfx.trigger_web_screen_effect(duration)


func trigger_poison_screen_effect(duration: float = 0.65) -> void:
	if combat_vfx != null and is_instance_valid(combat_vfx):
		combat_vfx.trigger_poison_screen_effect(duration)


func trigger_hitstop(duration: float, time_scale_value: float = 0.08, shudder_target: Node3D = null) -> void:
	if combat_vfx != null and is_instance_valid(combat_vfx):
		combat_vfx.trigger_hitstop(duration, time_scale_value, shudder_target, false)


func get_screen_vfx_state() -> Dictionary:
	if combat_vfx != null and is_instance_valid(combat_vfx):
		return combat_vfx.get_screen_vfx_state()
	return {}


func _on_health_changed(hp: int, max_hp_val: int) -> void:
	var prev_hp := health
	var lost := hp < prev_hp
	var gained := hp > prev_hp
	var was_dead: bool = prev_hp <= 0 or (fsm != null and fsm.current_state == fsm.states.dead)
	health = hp
	# đòn nhẹ của quái thường: có phản hồi (chớp đỏ, tiếng) nhưng không khựng – không cắt nhịp đánh
	var light: bool = lost and hp > 0 and health_node.last_light
	if light:
		Sfx.play(&"player_hurt", -3.0, 0.08)
	if combat_vfx != null and is_instance_valid(combat_vfx):
		if lost and quiet_hp_loss:
			combat_vfx.update_health(hp, max_hp_val)
		elif lost:
			combat_vfx.on_player_damaged(hp, max_hp_val, light)
		elif gained:
			combat_vfx.on_player_healed(hp, max_hp_val, was_dead)
		else:
			combat_vfx.update_health(hp, max_hp_val)
	if fsm == null:
		return
	if hp > 0 and fsm.current_state == fsm.states.dead:
		# Được hồi máu (Level hồi sinh / revive()) → đứng dậy
		fsm.change_state(fsm.states.idle)
	elif hp > 0 and fsm._next_state == fsm.states.dead:
		# Chết rồi được hồi máu trước khi kịp vào Dead (Level tắt physics ngay lúc chết) → bỏ lệnh chết,
		# không thì hồi sinh xong mới vào Dead và nằm im mãi
		fsm._next_state = fsm.current_state
	elif lost and hp > 0 and not is_interrupt_immune() and not suppress_hurt_state and not quiet_hp_loss and not light:
		fsm.change_state(fsm.states.hurt)


func _on_died() -> void:
	_poison_t = 0.0
	_set_poison_fx(false)
	set_gun_kameha_lighting(false)
	if fsm != null:
		fsm.change_state(fsm.states.dead)


## Hồi sinh tại vị trí xuất phát (dùng khi không có Level quản lý)
func revive() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	health_node.heal_full()
	_stamina_regen_delay_timer = 0.0
	set_stamina(max_stamina)
	if combat_vfx != null and is_instance_valid(combat_vfx):
		combat_vfx.on_player_healed(health_node.hp, health_node.max_hp, true)


# --- Ultimate (Phím Q) & Camera Lock ---

func can_cast_ultimate() -> bool:
	if not skill_ok("ult"):
		return false
	if not is_ultimate_ready():
		var now := Time.get_ticks_msec()
		if now - _ult_hint_cd_ms > 1500 and is_inside_tree():
			_ult_hint_cd_ms = now
			get_tree().call_group("hud", "flash_message", "Nộ chưa đầy – hạ thêm quái để tích Nộ cho chiêu R!", 1.6)
		return false
	if ultimate_require_target:
		return find_nearest_ultimate_target() != null
	return true


## Tìm quái gần nhất trong bán kính `ultimate_search_radius` quanh Foxy3D.
func find_nearest_ultimate_target() -> Node3D:
	var candidates := find_enemies_in_sphere(global_position, ultimate_search_radius)
	if candidates.is_empty():
		return null
	return candidates[0]


func _get_enemy_current_hp(enemy: Node) -> float:
	if enemy == null or not is_instance_valid(enemy):
		return -1.0
	if "hp" in enemy:
		return float(enemy.get("hp"))
	var h := enemy.get_node_or_null("Health")
	if h != null and "hp" in h:
		return float(h.get("hp"))
	return 1.0


## Tìm mục tiêu cho Ultimate Súng: ưu tiên quái có HP hiện tại cao nhất trong vùng;
## nếu nhiều quái có HP hiện tại bằng nhau thì chọn quái đứng gần Foxy nhất.
func find_highest_hp_ultimate_target() -> Node3D:
	var candidates := find_enemies_in_sphere(global_position, ultimate_search_radius)
	var best: Node3D = null
	var best_hp: float = -INF
	var best_dist_sq: float = INF
	for c in candidates:
		if c == null or not is_instance_valid(c):
			continue
		var cur_hp := _get_enemy_current_hp(c)
		if cur_hp <= 0.0:
			continue
		var d_sq := global_position.distance_squared_to(c.global_position)
		if cur_hp > best_hp + 0.01 or (absf(cur_hp - best_hp) <= 0.01 and d_sq < best_dist_sq):
			best = c
			best_hp = cur_hp
			best_dist_sq = d_sq
	return best


## Chọn tâm đòn đánh Ultimate: lấy vị trí mặt đất của quái gần nhất trong phạm vi;
## nếu không có quái thì đặt tâm ở phía trước mặt Foxy.
func select_ultimate_target_center() -> Vector3:
	var target := find_nearest_ultimate_target()
	last_ultimate_target = target
	if target != null and is_instance_valid(target):
		return project_to_ground(target.global_position)
	return project_to_ground(global_position + forward() * ultimate_fallback_distance)


var _sphere_query: PhysicsShapeQueryParameters3D


## Tìm toàn bộ quái trong hình cầu tâm `center`, bán kính `radius`, sắp xếp từ gần đến xa `center`.
## Gọi rất nhiều lần mỗi bước vật lý (đạn Súng, lốc, sóng gió…) nên phải nhẹ (12/2026): quái / vật đánh được lấy từ
## group và loại theo khoảng cách TRƯỚC khi xét kỹ; quét vật lý chỉ để bắt thứ ngoài group (vùng nhận đòn layer 5, thân
## quái layer 3) nên bỏ layer 1 – cây, vách đá trước đây chiếm gần hết kết quả. Cầm Quạt / đang có gió thì quét cả
## layer 1 (vật `wind_pushable`).
func find_enemies_in_sphere(center: Vector3, radius: float) -> Array[Node3D]:
	var found_map: Dictionary = {}
	if not is_inside_tree():
		return []
	var tree := get_tree()
	var r2 := radius * radius
	for g: StringName in [&"enemy", &"tail_hittable"]:
		for n: Node in tree.get_nodes_in_group(g):
			if n is Node3D and (n as Node3D).global_position.distance_squared_to(center) <= r2:
				_try_collect_enemy(n, center, radius, found_map)

	if get_world_3d() != null:
		if _sphere_query == null:
			_sphere_query = PhysicsShapeQueryParameters3D.new()
			_sphere_query.shape = SphereShape3D.new()
			_sphere_query.collide_with_bodies = true
			_sphere_query.collide_with_areas = true
		(_sphere_query.shape as SphereShape3D).radius = radius
		_sphere_query.transform = Transform3D(Basis.IDENTITY, center)
		var wind := current_weapon == WEAPON_FAN or not tree.get_nodes_in_group("fan_wind_wave").is_empty() \
				or not tree.get_nodes_in_group("fan_tornado").is_empty()
		_sphere_query.collision_mask = 0xFFFFFFFF if wind else 0xFFFFFFFE
		_sphere_query.exclude = _query_exclude()
		for hit in get_world_3d().direct_space_state.intersect_shape(_sphere_query, 32):
			_try_collect_enemy(hit["collider"] as Node, center, radius, found_map)

	var result: Array[Node3D] = []
	for enemy: Node3D in found_map.values():
		result.append(enemy)
	result.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center)
	)
	return result


## Như `find_enemies_in_sphere` cho chiêu kỹ năng tầm xa (đại bác, Kamehameha, sóng kiếm): với boss nhiều phần thân
## (group "air_skill_target" – Rồng Đỏ màn boss Núi) chỉ trúng khi vùng đòn CHẠM thật vào thân (3D) và mỗi boss trả về
## đúng 1 điểm trúng (`skill_proxy`) để chiêu đánh nhiều nhịp không trúng nhiều phần thân cùng lúc.
## `column` = true: vươn lên cao theo cột đứng bất kể độ cao (chỉ Bão Kiếm – giữ E Kiếm).
func find_enemies_in_sphere_skill(center: Vector3, radius: float, column := false) -> Array[Node3D]:
	var result := find_enemies_in_sphere(center, radius)
	if get_tree() == null:
		return result
	for owner_node in get_tree().get_nodes_in_group("air_skill_target"):
		if not owner_node.has_method("skill_proxy"):
			continue
		var proxy := owner_node.call("skill_proxy", center, radius, column) as Node3D
		var kept: Array[Node3D] = []
		for e in result:
			if not ("boss" in e and e.get("boss") == owner_node):
				kept.append(e)
		if proxy != null:
			kept.append(proxy)
		result = kept
	return result


func _try_collect_enemy(node: Node, center: Vector3, radius: float, out_map: Dictionary) -> void:
	var enemy := _resolve_enemy_node(node)
	if enemy == null or out_map.has(enemy.get_instance_id()):
		return
	# Vô Tận: Boss (cả từng phần thân rồng) và Trụ / hoa của Boss to nên đo tới MÉP thân – đo tới tâm thì Búa đứng sát vẫn hụt
	var reach := radius
	if combat_modifier != null and (enemy.is_in_group("boss") or enemy.is_in_group("gun_target") or enemy.is_in_group("gun_air_target")) and enemy.has_method("body_radius"):
		reach += float(enemy.call("body_radius"))
	if enemy.global_position.distance_to(center) <= reach:
		out_map[enemy.get_instance_id()] = enemy


func _resolve_enemy_node(node: Node) -> Node3D:
	var cur := node
	while cur != null:
		if not is_instance_valid(cur) or cur.is_queued_for_deletion():
			return null
		if cur == self or cur.is_in_group("player") or cur.is_in_group("echo"):
			return null
		if cur.has_method("is_dead") and cur.is_dead():
			return null
		# quái chưa ra trận (ẩn chờ đợt – `active` false) / đang bị khóa (tắt xử lý – ví dụ ngập nước ở ④): không nhắm, không trúng
		if cur.has_method("is_dead") and cur is Node3D and (("active" in cur and not bool(cur.get("active"))) \
				or not (cur as Node3D).is_visible_in_tree() or not cur.can_process()):
			return null
		if cur.is_in_group("no_gun_auto_aim"):
			if cur is Node3D and cur.is_in_group("wind_pushable"):
				var has_wind_proj := get_tree() != null and (
					not get_tree().get_nodes_in_group("fan_wind_wave").is_empty()
					or not get_tree().get_nodes_in_group("fan_tornado").is_empty()
				)
				if current_weapon == WEAPON_FAN or has_wind_proj:
					return cur as Node3D
			return null
		if cur is Node3D and (cur.is_in_group("enemy") or cur.is_in_group("tail_hittable") or cur.get_node_or_null("HurtArea3D") != null):
			return cur as Node3D
		cur = cur.get_parent()
	return null


## Chiếu một vị trí xuống mặt đất gần nhất bên dưới (để đặt tàu và tâm vụ nổ trên mặt đất).
func project_to_ground(pos: Vector3) -> Vector3:
	if is_inside_tree() and get_world_3d() != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 3.0, 0.0), pos + Vector3(0.0, -12.0, 0.0), 1)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.has("position"):
			var hit_pos: Vector3 = hit["position"]
			return Vector3(pos.x, hit_pos.y, pos.z)
	return Vector3(pos.x, global_position.y, pos.z)


## Khóa tạm CameraPivot vào vị trí tâm đòn đánh trong suốt thời gian Ultimate
func lock_camera_to(world_pos: Vector3) -> void:
	is_camera_locked = true
	locked_camera_pos = world_pos
	if camera_pivot != null:
		camera_pivot.top_level = true
		camera_pivot.global_position = world_pos


## Lia camera tới `world_pos` (cổng vừa mở…), giữ `hold` giây rồi về lại Foxy. Gọi qua CameraFocus.show().
## Trong lúc lia: khóa điều khiển, Foxy bất tử. Nhiều yêu cầu thì lia lần lượt.
## `travel` > 0: camera lướt đi / về trong đúng chừng ấy giây và dừng đúng `hold` (cảnh ngắn trong trận đấu); 0 = nhịp mặc định.
## `back_time` > 0: lượt về dài riêng chừng ấy giây (vd đi theo một thứ đang chạy về phía Foxy)
func focus_camera_on(world_pos: Vector3, hold := 1.8, on_arrive := Callable(), travel := 0.0, back_time := 0.0) -> void:
	if not camera_focus_enabled:
		if on_arrive.is_valid():
			on_arrive.call()
		return
	_focus_queue.append([world_pos, hold, on_arrive, travel, back_time])
	if not _focusing:
		_run_focus()


func _run_focus() -> void:
	if camera_pivot == null or not is_inside_tree():
		for item in _focus_queue:
			if (item[2] as Callable).is_valid():
				(item[2] as Callable).call()
		_focus_queue.clear()
		return
	_focusing = true
	cinematic_lock = true
	is_camera_locked = true
	camera_pivot.top_level = true
	camera_pivot.global_position = global_position
	## Thời gian camera lướt đi / về (12/2026: chậm hơn để người chơi theo kịp hướng; dừng tối thiểu FOCUS_MIN_HOLD để kịp đọc chữ)
	var travel := FOCUS_TRAVEL
	var ret := 0.0
	while not _focus_queue.is_empty():
		var item: Array = _focus_queue.pop_front()
		var quick := float(item[3]) > 0.0
		travel = float(item[3]) if quick else FOCUS_TRAVEL
		ret = float(item[4]) if float(item[4]) > 0.0 else travel
		var hold := float(item[1]) if quick else maxf(float(item[1]), FOCUS_MIN_HOLD)
		var hp := get_node_or_null("Health")
		if hp and hp.has_method("grant_quiet_immunity"):
			# bất tử không nhấp nháy trong lúc lia (không còn mượn _invuln của trúng đòn)
			hp.call("grant_quiet_immunity", travel + ret + hold + 0.3)
		_focus_traveling = true
		var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(camera_pivot, "global_position", item[0], travel)
		await tw.finished
		_focus_traveling = false
		if (item[2] as Callable).is_valid():
			(item[2] as Callable).call()
		# thông báo vừa hiện (chờ camera tới mới hiện) dài thì dừng lâu hơn cho kịp đọc
		hold = maxf(hold, _focus_text_hold)
		_focus_text_hold = 0.0
		await get_tree().create_timer(hold).timeout
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var from := camera_pivot.global_position
	var even := ret != travel          # lượt về đặt giờ riêng thì trôi đều; còn lại giữ nhịp cũ (lao nhanh về Foxy)
	back.tween_method(func(k: float) -> void: camera_pivot.global_position = (from if even else camera_pivot.global_position).lerp(global_position, k), 0.0, 1.0, ret)
	await back.finished
	camera_pivot.top_level = false
	camera_pivot.position = Vector3.ZERO
	camera_pivot.rotation = Vector3.ZERO
	is_camera_locked = false
	cinematic_lock = false
	_focusing = false


func is_focusing() -> bool:
	return _focusing


## Camera đang lướt tới chỗ cần xem (chưa tới nơi) – HUD giữ thông báo lại tới khi camera tới
func is_focus_traveling() -> bool:
	return _focusing and _focus_traveling


## HUD báo vừa hiện một thông báo dài `sec` giây trong lúc lia → camera dừng ở đó ít nhất chừng ấy
func extend_focus_hold(sec: float) -> void:
	if _focusing:
		_focus_text_hold = maxf(_focus_text_hold, sec)


var _cam_zoom := 1.0
var _cam_base := Vector3.INF
var _cam_zoom_tw: Tween

## Kéo camera ra xa / lại gần theo hệ số `factor` (1 = mặc định, 1,4 = xa hơn 40%) trong `time` giây –
## nhân vị trí cục bộ của CameraPivot/Camera3D (giữ nguyên góc chúc). Dùng cho bệ trường bắn H2.
func set_camera_zoom(factor: float, time := 0.6) -> void:
	var cam := camera_pivot.get_node_or_null("Camera3D") as Camera3D if camera_pivot != null else null
	if cam == null or is_equal_approx(factor, _cam_zoom):
		return
	if _cam_base == Vector3.INF:
		_cam_base = cam.position
	_cam_zoom = factor
	if _cam_zoom_tw != null:
		_cam_zoom_tw.kill()
	_cam_zoom_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# giữ độ chúc camera đang đặt (set_camera_tilt) – không thì zoom kéo camera về góc mặc định, nhân vật lệch khung
	var target := _cam_base * factor
	if not is_zero_approx(_cam_tilt):
		var dist := Vector2(_cam_base.y, _cam_base.z).length()
		var a := atan2(_cam_base.y, _cam_base.z) + deg_to_rad(_cam_tilt)
		target = Vector3(_cam_base.x, sin(a) * dist, cos(a) * dist) * factor
	_cam_zoom_tw.tween_property(cam, "position", target, time)


func get_camera_zoom() -> float:
	return _cam_zoom


var _cam_tilt_tw: Tween
var _cam_tilt := 0.0   # độ chúc thêm so với mặc định

## Chúc camera dốc thêm `extra_deg` độ (0 = mặc định ~50°) quanh Foxy, giữ khoảng cách – nhìn xuống hố sâu không bị
## vách phía nam che (hố chạy lũ đảo ③). Dùng chung với `set_camera_zoom` (nhân theo hệ số zoom hiện tại).
func set_camera_tilt(extra_deg: float, time := 0.8) -> void:
	var cam := camera_pivot.get_node_or_null("Camera3D") as Camera3D if camera_pivot != null else null
	if cam == null or is_equal_approx(extra_deg, _cam_tilt):
		return
	if _cam_base == Vector3.INF:
		_cam_base = cam.position
	var base_pos: Vector3 = _cam_base
	var base_rot := cam.rotation.x + deg_to_rad(_cam_tilt)
	var dist := Vector2(base_pos.y, base_pos.z).length()
	var ang0 := atan2(base_pos.y, base_pos.z)
	if _cam_tilt_tw != null:
		_cam_tilt_tw.kill()
	var from := _cam_tilt
	_cam_tilt = extra_deg
	_cam_tilt_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tilt_tw.tween_method(func(t: float) -> void:
		var a := ang0 + deg_to_rad(t)
		cam.position = Vector3(base_pos.x, sin(a) * dist, cos(a) * dist) * _cam_zoom
		cam.rotation.x = base_rot - deg_to_rad(t), from, extra_deg, time)


func get_camera_tilt() -> float:
	return _cam_tilt


const WATCH_FAR := 10.6
var _watch_at := Vector3.ZERO
var _watch_side := 0.45
var _watch_k := 0.0            # 0 = camera bám Foxy như thường · 1 = nhìn cố định vào `_watch_at`
var _watch_tw: Tween

## Camera nhìn cố định vào một chỗ của sân đấu thay vì bám Foxy (vẫn điều khiển bình thường) – cho lúc boss đứng ngoài khung hình.
## Vẫn trôi theo Foxy sang ngang `side` phần. `stop_camera_watch()` trả về như cũ. Dùng chung được với `set_camera_zoom`.
func camera_watch(at: Vector3, time := 1.0, side := 0.45) -> void:
	_watch_at = at
	_watch_side = side
	_watch_to(1.0, time)


func stop_camera_watch(time := 1.0) -> void:
	if _watch_k > 0.0:
		_watch_to(0.0, time)


func _watch_to(k: float, time: float) -> void:
	if _watch_tw != null:
		_watch_tw.kill()
	_watch_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_watch_tw.tween_property(self, "_watch_k", k, maxf(time, 0.01))
	if k <= 0.0:
		_watch_tw.tween_callback(func() -> void:
			if camera_pivot != null and not is_camera_locked:
				camera_pivot.position = Vector3.ZERO)


func _watch_offset() -> Vector3:
	var o := _watch_at - global_position
	o.x *= 1.0 - _watch_side
	o.z = clampf(o.z, -WATCH_FAR, WATCH_FAR)      # Foxy đi xa thì camera nhích theo, không để ra khỏi khung hình
	return o


## Mở khóa CameraPivot để camera đi theo Foxy3D như bình thường
func unlock_camera() -> void:
	is_camera_locked = false
	if camera_pivot != null:
		camera_pivot.top_level = false
		camera_pivot.position = Vector3.ZERO
		camera_pivot.rotation = Vector3.ZERO


# --- Hỗ trợ nhắm khi chém (soft-lock) ---

## Tìm quái / sóc gần nhất trong bán kính 360° `max_radius` (dùng lại `_melee_valid`)
func find_nearest_enemy_in_range(max_radius: float, pref_dir: Vector3 = Vector3.ZERO) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var cands: Array = get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("squirrel")
	for n in cands:
		var e := n as Node3D
		if e == null or not _melee_valid(e, max_radius, Vector3.ZERO):
			continue
		var to := melee_target_point(e) - global_position
		to.y = 0.0
		var score := to.length()
		if pref_dir != Vector3.ZERO and to.length_squared() > 0.0001:
			score += rad_to_deg(pref_dir.angle_to(to)) * 0.004
		if score < best_score:
			best_score = score
			best = e
	return best


## Chọn mục tiêu cho đòn chém cận chiến (kiểu ZZZ):
## 1. Trong vòng ưu tiên 360° (`melee_priority_radius`): bỏ qua hướng phím đang giữ (`pref_dir`),
##    ưu tiên quay sang quái/sóc gần nhất và tự lướt tới đánh.
## 2. Ngoài vòng ưu tiên (`melee_aim_radius`): xét theo nón hướng đang giữ (`pref_dir` ± `melee_aim_cone_deg`).
## 3. Vật tương tác (`tail_hittable`): chọn nếu nằm ngay phía trước hoặc khi không có quái.
func find_melee_target(pref_dir: Vector3, keep: Variant = null) -> Node3D:
	var keep_node: Node3D = keep as Node3D if (keep != null and is_instance_valid(keep)) else null
	if keep_node != null and _melee_valid(keep_node, melee_aim_radius + 1.0, Vector3.ZERO):
		return keep_node
	var best: Node3D = null
	var best_score := INF
	var cands: Array = get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("squirrel")
	# 1. Vòng tròn ưu tiên 360° quanh Foxy (không lọc theo hướng phím điều khiển)
	for n in cands:
		var e := n as Node3D
		if e == null or not _melee_valid(e, melee_priority_radius, Vector3.ZERO):
			continue
		var to := melee_target_point(e) - global_position
		to.y = 0.0
		var score := to.length()
		if pref_dir != Vector3.ZERO and to.length_squared() > 0.0001:
			# Chỉ dùng góc lệch làm tie-breaker rất nhỏ khi 2 quái đứng gần như cách đều
			score += rad_to_deg(pref_dir.angle_to(to)) * 0.004
		if score < best_score:
			best_score = score
			best = e
	# 2. Không có quái trong vòng ưu tiên → mở rộng ra `melee_aim_radius` theo hướng bấm
	if best == null:
		for n in cands:
			var e := n as Node3D
			if e == null or not _melee_valid(e, melee_aim_radius, pref_dir):
				continue
			var to := melee_target_point(e) - global_position
			to.y = 0.0
			var score := to.length()
			if pref_dir != Vector3.ZERO and to.length_squared() > 0.0001:
				score += rad_to_deg(pref_dir.angle_to(to)) * 0.05
			if score < best_score:
				best_score = score
				best = e
	# Vật tương tác (dây leo, khúc gỗ, củ rễ…): chọn khi không có quái, hoặc khi vật nằm ngay phía trước
	# (trong ±45° hướng bấm / hướng đang nhìn) và gần hơn quái – đang đứng chém cọc thì không bị quay sang quái bên cạnh
	var enemy_d := INF
	if best != null:
		var te := best.global_position - global_position
		te.y = 0.0
		enemy_d = te.length()
	var look := pref_dir if pref_dir != Vector3.ZERO else forward()
	var obj_best: Node3D = null
	var obj_d := INF
	var hl := get_node_or_null("InteractHighlight")
	if hl and hl.has_method("aim_candidates"):
		for c: Array in hl.call("aim_candidates"):
			var p: Vector3 = c[1]
			var to2 := p - global_position
			to2.y = 0.0
			var d := to2.length()
			if d > melee_aim_object_radius or d < 0.05:
				continue
			var ang := rad_to_deg(look.angle_to(to2))
			if pref_dir != Vector3.ZERO and ang > melee_aim_cone_deg:
				continue
			if best != null and (ang > 45.0 or d >= enemy_d):
				continue
			if d < obj_d:
				obj_d = d
				obj_best = c[0]
	return obj_best if obj_best != null else best


## Vật `n` (tail_hittable) có nằm trong vùng chém nếu Foxy nhìn theo `dir` không (cùng phép dò của strike_objects)
## Loại trừ cho truy vấn hình cầu: chính Foxy + địa hình liền khối (ForestTerrain – xem query_exclude)
func _query_exclude() -> Array[RID]:
	var ex: Array[RID] = [get_rid()]
	ex.append_array(ForestTerrain.query_exclude())
	return ex


func strike_would_hit(n: Node, dir: Vector3) -> bool:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return false
	var center := global_position + Vector3.UP * strike_height + dir.normalized() * strike_distance
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = strike_radius
	query.shape = sphere
	query.transform = Transform3D(Basis(), center)
	query.exclude = _query_exclude()
	query.collide_with_areas = true
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var c: Node = hit.collider
		while c != null and c != n:
			c = c.get_parent()
		if c == n:
			return true
	return false


## Mục tiêu là quái / sóc (khác vật tương tác)
func is_melee_creature(n: Node) -> bool:
	return n.is_in_group("enemy") or n.is_in_group("squirrel")


## Điểm nhắm của mục tiêu (vật tương tác có thể khai báo `highlight_point`)
func melee_target_point(n: Node3D) -> Vector3:
	if n.has_method("highlight_point") and not n.is_in_group("enemy"):
		return n.call("highlight_point", global_position)
	return n.global_position


## Khoảng hở tới mặt mục tiêu: bán kính thân quái (nếu có) + `melee_pull_gap`
func melee_stop_distance(n: Node3D) -> float:
	var r := 0.4
	if n.has_method("body_radius"):
		r = float(n.call("body_radius"))
	return r + melee_pull_gap


## Vô Tận: Boss đang có khiên / miễn sát thương thì tự ngắm (chém lẫn bắn) bỏ qua – để đánh Trụ, hoa, Cầu Cát cạnh nó
func _aim_skips_shielded(e: Node3D) -> bool:
	return combat_modifier != null and ((e.has_method("is_shield_active") and bool(e.call("is_shield_active"))) \
			or (e.has_method("is_invulnerable") and bool(e.call("is_invulnerable"))))


func _melee_valid(e: Node3D, radius: float, pref_dir: Vector3) -> bool:
	if not is_instance_valid(e) or not e.is_inside_tree() or not e.is_visible_in_tree():
		return false
	if e.has_method("is_dead") and bool(e.call("is_dead")):
		return false
	if e.is_in_group("squirrel") and e.has_method("is_hittable") and not bool(e.call("is_hittable")):
		return false
	if _aim_skips_shielded(e):
		return false
	var to := melee_target_point(e) - global_position
	if absf(to.y) > 2.5:
		return false
	to.y = 0.0
	var d := to.length()
	if d > radius:
		return false
	if pref_dir != Vector3.ZERO and d > 0.3 and rad_to_deg(pref_dir.angle_to(to)) > melee_aim_cone_deg:
		return false
	# Bị vách / cây che (chỉ xét lớp World)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, melee_target_point(e) + Vector3.UP * 0.5, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var c: Node = hit.collider
		while c != null and c != e:
			c = c.get_parent()
		if c != e:
			return false
	return true


# --- Ultimate Búa: Thần Lôi (5 s bất tử, x2 sát thương, không tốn nội tại, đòn búa kèm sấm sét) ---

func is_thunder_awakened() -> bool:
	return thunder_awaken != null and is_instance_valid(thunder_awaken)


## Bất tử hoàn toàn (PlayerHealth.damage hỏi hàm này trước khi trừ máu)
## Tung chiêu R (state Ultimate – cả cutscene) và `ult_immune_grace` giây sau đó cũng bất tử.
func is_damage_immune() -> bool:
	return is_thunder_awakened() or ult_invulnerable or _in_ultimate_state() or _ult_immune_t > 0.0


## Bật Thần Lôi (gọi sau cutscene Ultimate Búa). Gọi lại khi đang bật thì làm mới thời gian.
func start_thunder_awaken(duration: float = -1.0) -> void:
	var dur := duration if duration > 0.0 else thunder_awaken_duration
	if is_thunder_awakened():
		thunder_awaken.set("time_left", dur)
		return
	_apply_thunder_damage(true)
	var aw: Node3D = HAMMER_THUNDER_AWAKEN_SCRIPT.new()
	aw.name = "HammerThunderAwaken"
	aw.set("foxy", self)
	aw.set("duration", dur)
	aw.set("on_finished", _on_thunder_awaken_finished)
	add_child(aw)
	thunder_awaken = aw
	# Sét lớn giáng thẳng xuống người Foxy khi thức tỉnh
	var host := get_parent() if get_parent() != null else self
	var ground := project_to_ground(global_position)
	THUNDER_VFX.spawn_strike(host, ground, 3.2, 1.6)
	THUNDER_VFX.spawn_burst(host, ground, 3.6, 1.4, true)
	Sfx.play(&"thunder_awaken", 1.0, 0.03)
	trigger_screen_shake(0.32, 0.4, 46.0)


## Tắt Thần Lôi ngay (vd. khi chết / test)
func stop_thunder_awaken() -> void:
	if is_thunder_awakened():
		thunder_awaken.call("finish")


func _on_thunder_awaken_finished() -> void:
	thunder_awaken = null
	_apply_thunder_damage(false)


func _apply_thunder_damage(active: bool) -> void:
	if active:
		if _thunder_saved_damage.is_empty():
			_thunder_saved_damage = {
				"sword": sword_damage, "fan": fan_damage, "gun": gun_damage, "hammer": hammer_damage,
			}
		var m := thunder_damage_mult
		sword_damage = roundi(float(_thunder_saved_damage["sword"]) * m)
		fan_damage = roundi(float(_thunder_saved_damage["fan"]) * m)
		gun_damage = roundi(float(_thunder_saved_damage["gun"]) * m)
		hammer_damage = roundi(float(_thunder_saved_damage["hammer"]) * m)
	elif not _thunder_saved_damage.is_empty():
		sword_damage = int(_thunder_saved_damage["sword"])
		fan_damage = int(_thunder_saved_damage["fan"])
		gun_damage = int(_thunder_saved_damage["gun"])
		hammer_damage = int(_thunder_saved_damage["hammer"])
		_thunder_saved_damage.clear()
	_refresh_attack_damage()


## Sát thương Búa GỐC (chưa nhân `thunder_damage_mult`) – sét Thần Lôi tính theo số này (12/2026: sét không ×2,
## chỉ đòn Búa mới ×2)
func _thunder_base_hammer() -> float:
	if is_thunder_awakened() and _thunder_saved_damage.has("hammer"):
		return float(_thunder_saved_damage["hammer"])
	return float(hammer_damage)


## Đòn búa thường / chém lướt trong lúc Thần Lôi: nổ sét phía trước. big = đòn 2 / chém lướt (to hơn).
func thunder_on_hammer_hit(big: bool) -> void:
	if not is_thunder_awakened():
		return
	var fwd := forward()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.BACK
	var dist := thunder_hit2_distance if big else thunder_hit1_distance
	var r := thunder_hit2_radius if big else thunder_hit1_radius
	var ratio := thunder_hit2_damage_ratio if big else thunder_hit1_damage_ratio
	var center := project_to_ground(global_position + fwd * dist)
	var dmg := _thunder_base_hammer() * ratio
	var host := get_parent() if get_parent() != null else self
	var push := 9.0 if big else 6.0
	var cb := func(p: Vector3) -> void: thunder_damage_area(p, r, dmg, push)
	THUNDER_VFX.spawn_burst(host, center, r, 1.6 if big else 1.0, big, fwd, cb)
	trigger_screen_shake(0.16 if big else 0.08, 0.16, 50.0)


## Hold attack trong lúc Thần Lôi: sét giáng liên tục quanh mép vùng tròn đập búa (phạm vi giữ nguyên)
func thunder_hold_storm(center: Vector3, radius: float) -> void:
	var host := get_parent() if get_parent() != null else self
	var dmg := _thunder_base_hammer() * thunder_hold_damage_ratio
	var sr := thunder_hold_strike_radius
	var cb := func(p: Vector3) -> void:
		thunder_damage_area(p, sr, dmg, 4.0)
		trigger_screen_shake(0.07, 0.08, 55.0)
	THUNDER_VFX.spawn_ring_storm(host, center, radius, thunder_hold_strike_count, thunder_hold_storm_duration, sr, cb)


## Sét giáng xuống 1 vụ nổ của chuỗi Skill E Búa
func thunder_e_strike(pos: Vector3, radius: float) -> void:
	var host := get_parent() if get_parent() != null else self
	var dmg := _thunder_base_hammer() * thunder_e_strike_damage_ratio
	var sr := radius * 0.6
	var cb := func(p: Vector3) -> void: thunder_damage_area(p, sr, dmg, 0.0)
	THUNDER_VFX.spawn_strike(host, pos, sr, 1.2, cb)


## Sát thương sét lên quái trong vùng tròn (mỗi lần gọi trúng mỗi quái tối đa 1 lần)
func thunder_damage_area(center: Vector3, radius: float, dmg: float, push_speed: float) -> int:
	if not is_inside_tree() or dmg <= 0.0:
		return 0
	var hits := 0
	for enemy in find_enemies_in_sphere(center + Vector3.UP * 0.6, radius):
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_in_group("enemy"):
			continue
		var diff := enemy.global_position - center
		diff.y = 0.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.001 else forward()
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, dmg)
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", dmg)
		else:
			continue
		if push_speed > 0.0:
			apply_enemy_displacement(enemy, push_dir * push_speed + Vector3.UP * 2.0, 0.3)
		hits += 1
		attack_landed.emit(enemy)
	return hits
