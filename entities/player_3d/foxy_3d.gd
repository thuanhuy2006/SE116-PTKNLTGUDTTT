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
const GUN_BULLET_SCRIPT := preload("res://entities/player_3d/gun_bullet.gd")
const GUN_KAMEHA_BEAM_SCRIPT := preload("res://entities/player_3d/gun_kameha_beam.gd")

@export_group("Movement 3D")
## Gia tốc khi có input (m/s²)
@export var acceleration: float = 45.0
## Giảm tốc khi thả phím (m/s²)
@export var deceleration: float = 60.0
## Hệ số điều khiển trên không (0 = không đổi hướng được, 1 = như dưới đất)
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.6
## Tốc độ xoay người về hướng di chuyển (càng lớn càng xoay nhanh)
@export var turn_speed: float = 14.0
@export_group("Combat 3D")
## Tâm và bán kính vùng quét vật thể giải đố (group `tail_hittable`) phía trước mặt, khi chém
@export var strike_distance: float = 1.0
@export var strike_height: float = 0.8
@export var strike_radius: float = 1.0
## Sát thương đòn đánh theo từng loại vũ khí (búa gấp 3 lần kiếm)
@export var sword_damage: int = 1
@export var fan_damage: int = 1
@export var gun_damage: int = 1
@export var hammer_damage: int = 3
## Chém lướt (Attack_Dash / Hammer_dash / Gun_dash: đang lướt bấm chém) là kỹ năng MỞ KHÓA sau này.
## Chưa mở khóa: bấm chém trong lúc lướt → hết lướt mới ra đòn chém thường (đòn 1).
@export var dash_attack_unlocked: bool = false
@export_group("Hỗ trợ nhắm khi chém (soft-lock)")
## Tầm tìm quái khi bắt đầu đòn chém (m, tính từ tâm Foxy)
@export var melee_aim_radius: float = 3.5
## Đang giữ phím hướng: chỉ xét quái lệch khỏi hướng đó tối đa bấy nhiêu độ
@export var melee_aim_cone_deg: float = 60.0
## Tầm nhắm vật tương tác (dây leo, khúc gỗ, củ rễ…) khi không có quái
@export var melee_aim_object_radius: float = 2.6
## Hút về phía mục tiêu trước lúc vũ khí quét: dừng cách mặt quái bấy nhiêu mét, hút xa nhất bấy nhiêu mét
@export var melee_pull_gap: float = 0.75
@export var melee_pull_max: float = 2.0
@export var melee_pull_max_speed: float = 11.0
@export_group("")
## Tốc độ bay của đạn Súng (m/s)
@export var gun_bullet_speed: float = 38.0
## Tốc độ đẩy lùi của đạn Súng khi bật trạng thái cường hóa (Skill E) (m/s)
@export var gun_enhanced_push_speed: float = 16.0
## Bán kính tự động tìm và nhắm mục tiêu gần nhất khi bắn Súng (m)
@export var gun_auto_aim_radius: float = 18.0
## Thời gian làm chậm quái sau khi trúng bất kỳ đòn tấn công nào của Búa (giây)
@export var hammer_slow_duration: float = 1.0
## Tỉ lệ tốc độ di chuyển còn lại của quái khi bị Búa làm chậm (0.45 = 45% tốc độ gốc)
@export_range(0.1, 0.95, 0.05) var hammer_slow_multiplier: float = 0.45
@export_group("Fall damage")
## Rơi từ độ cao này (m, tính từ điểm cao nhất lúc ở trên không tới chỗ đáp) trở lên thì mất máu
@export var fall_damage_height: float = 6.0
## Máu mất khi rơi đúng `fall_damage_height`; cứ thêm `fall_damage_step` m thì mất thêm 1
@export var fall_damage_base: int = 2
@export var fall_damage_step: float = 4.0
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
@export_group("")
## In log mỗi lần đổi state
@export var debug_fsm: bool = false

var _target_yaw: float = 0.0
var _spawn_transform: Transform3D
## Điểm cao nhất trong lần ở trên không hiện tại (tính sát thương rơi)
var _air_top_y: float = 0.0
var _was_on_floor: bool = true
var _last_pos: Vector3 = Vector3.ZERO
## Bị làm chậm (tơ nhện…): còn bao nhiêu giây
var _player_slow_t: float = 0.0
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
## Tắt để bỏ qua mọi lần lia camera (autotest)
var camera_focus_enabled := true
var _focus_queue: Array = []
var _focusing := false
## Tên vũ khí đang cầm: &"Sword" (phím 1, mặc định), &"Fan" (phím 2/3), hoặc &"Hammer" (phím 4)
var current_weapon: StringName = WEAPON_SWORD
var _pending_hold_time: float = 0.0
var _fan_sweep_hit_ids: Dictionary = {}
var _hammer_swing_hit_ids: Dictionary = {}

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

## Trạng thái cường hóa của Súng (bật/tắt bằng phím E): xung quanh cây súng phát sáng, đạn bắn ra có tác dụng đẩy lùi
var is_gun_enhanced: bool = false
## Trạng thái phát sáng nhẹ ở đầu nòng súng khi giữ chuột trái (`Hold_gun`) đủ >= 1.0 giây
var is_gun_barrel_glowing: bool = false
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
@onready var ultimate_range_area: Area3D = get_node_or_null("UltimateRangeArea")
@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot")


func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	movement_speed = base_movement_speed
	_spawn_transform = global_transform
	_target_yaw = visual_root.rotation.y
	set_sword_active(false)
	_setup_weapons()
	_setup_ultimate_range_area()
	# Vật tương tác được (group tail_hittable) sáng nhẹ khi Foxy đứng gần
	var hl := InteractHighlight.new()
	hl.name = "InteractHighlight"
	add_child(hl)
	add_state_node("Ultimate", ULTIMATE_STATE)
	add_state_node("Skill_E", SKILL_E_STATE)
	add_state_node("Dash", DASH_STATE)
	add_state_node("Attack_Dash", ATTACK_DASH_STATE)
	add_state_node("Hold", HOLD_STATE)
	add_state_node("Knockup", KNOCKUP_STATE)

	health_node.max_hp = max_health
	health_node.hp = max_health   # Health._ready chạy trước nên phải đặt lại máu theo max_health của màn
	health_node.changed.connect(_on_health_changed)
	health_node.died.connect(_on_died)
	hurt_area.hurt.connect(_on_hurt)
	sword_hitbox.hitted.connect(func(area: Area3D) -> void: attack_landed.emit(area))
	if fan_hitbox != null:
		fan_hitbox.hitted.connect(func(area: Area3D) -> void: attack_landed.emit(area))

	fsm = FSM.new(self, $States, $States/Idle, debug_fsm)
	super._ready()


func _exit_tree() -> void:
	if fsm != null and is_instance_valid(fsm) and fsm.get_parent() == null:
		fsm.free()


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
	_update_fall_damage()
	if _player_slow_t > 0.0:
		_player_slow_t -= delta
		if _player_slow_t <= 0.0:
			movement_speed = base_movement_speed
	_update_facing(delta)
	_update_screen_shake(delta)


## Làm chậm Foxy `secs` giây (tơ nhện quấn chân): tốc độ chạy = base × `mult`
func apply_player_slow(mult: float, secs: float) -> void:
	movement_speed = base_movement_speed * clampf(mult, 0.1, 1.0)
	_player_slow_t = maxf(_player_slow_t, secs)


func is_slowed() -> bool:
	return _player_slow_t > 0.0


## Rơi cao thì mất máu (GDD: rơi không về checkpoint, chỉ trừ một lượng máu).
## Đo từ điểm cao nhất lúc ở trên không → nhảy thường trên mặt phẳng không tính. Bị dịch chuyển (hồi sinh, cutscene)
## thì đo lại từ chỗ mới.
func _update_fall_damage() -> void:
	var pos := global_position
	var on_floor := is_on_floor()
	if pos.distance_to(_last_pos) > 3.0 or ignore_gravity:
		_air_top_y = pos.y
	_last_pos = pos
	if on_floor:
		if not _was_on_floor:
			var drop := _air_top_y - pos.y
			if drop >= fall_damage_height and health_node.hp > 0:
				var dmg := fall_damage_base + int((drop - fall_damage_height) / maxf(fall_damage_step, 0.1))
				health_node.damage(dmg, pos + forward() * 0.5)
				trigger_screen_shake(0.25, 0.2, 40.0)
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


## Kiểm tra nút tấn công (chuột trái / action "attack") có đang được nhấn giữ hay không
func is_attack_held() -> bool:
	if cinematic_lock:
		return false
	return Input.is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


## Kiểm tra nút kỹ năng E (action "skill_e" hoặc phím E) có đang được nhấn giữ hay không
func is_skill_e_held() -> bool:
	return (InputMap.has_action("skill_e") and Input.is_action_pressed("skill_e")) or Input.is_key_pressed(KEY_E)


## Hướng di chuyển trong thế giới (mặt phẳng XZ), tính theo camera đang dùng.
## "up" = hướng camera nhìn tới, "right" = bên phải màn hình. Độ dài = độ lớn input (0..1).
## Không có camera thì dùng quy ước của project: up = -Z, right = +X.
func get_move_direction() -> Vector3:
	var input := get_movement_input()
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
		sword_hitbox_shape.set_deferred("disabled", not active)
	if fan_hitbox_shape != null:
		fan_hitbox_shape.set_deferred("disabled", not (active and current_weapon == WEAPON_FAN))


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
	ring_color: Color = Color(1.0, 0.62, 0.18)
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

	if show_ring:
		var host := get_parent() if get_parent() != null else self
		var ring_holder := Node3D.new()
		ring_holder.name = "HammerCircleRing"
		ring_holder.top_level = true
		host.add_child(ring_holder)
		ring_holder.global_position = strike_center + Vector3(0.0, 0.05, 0.0)

		var ring_mat := StandardMaterial3D.new()
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.albedo_color = Color(ring_color.r, ring_color.g, ring_color.b, 0.62)
		ring_mat.emission_enabled = true
		ring_mat.emission = ring_color
		ring_mat.emission_energy_multiplier = 2.6

		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.10
		cyl.radial_segments = 28
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = ring_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring_holder.add_child(mi)

		var tw := ring_holder.create_tween()
		tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.26)
		tw.tween_callback(ring_holder.queue_free)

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

		apply_enemy_displacement(enemy, vel, 0.34)
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, float(hammer_damage))
			apply_enemy_displacement(enemy, vel, 0.34)
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", float(hammer_damage))
			apply_enemy_displacement(enemy, vel, 0.34)

		if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
			enemy.call("on_tail_hit", strike_center, false)

		apply_enemy_slow(enemy, hammer_slow_duration, hammer_slow_multiplier)
		attack_landed.emit(enemy)

	return hits


## Tạo một luồng gió tròn trắng mờ quanh Foxy và hất văng mọi quái xung quanh ra xa (dùng khi `Dash_fan` và khi `Knockup_fan` nhảy xoay 1 vòng)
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
	burst_holder.global_position = Vector3(center.x, center.y + 0.15, center.z)

	var wind_mat := StandardMaterial3D.new()
	wind_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wind_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wind_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wind_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wind_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.46)
	wind_mat.emission_enabled = true
	wind_mat.emission = Color(0.85, 0.96, 1.0)
	wind_mat.emission_energy_multiplier = 1.8

	# Vòng gió tròn mở rộng nhanh quanh người chơi
	for layer in range(2):
		var cyl := CylinderMesh.new()
		var r_base := radius * (0.42 if layer == 0 else 0.28)
		cyl.top_radius = r_base * 1.12
		cyl.bottom_radius = r_base * 0.88
		cyl.height = 0.45 + float(layer) * 0.35
		cyl.radial_segments = 24
		cyl.cap_top = false
		cyl.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = wind_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, 0.25 + float(layer) * 0.22, 0.0)
		burst_holder.add_child(mi)

	burst_holder.scale = Vector3(0.45, 0.85, 0.45)
	var tw := burst_holder.create_tween()
	tw.tween_property(burst_holder, "scale", Vector3(2.25, 1.15, 2.25), 0.26)
	tw.parallel().tween_property(wind_mat, "albedo_color:a", 0.0, 0.26)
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
		apply_enemy_displacement(enemy, vel, 0.32)
		if deal_hit_damage:
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if hurt != null:
				hurt.take_damage(push_dir, float(fan_damage))
				apply_enemy_displacement(enemy, vel, 0.32)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", float(fan_damage))
				apply_enemy_displacement(enemy, vel, 0.32)
		pushed += 1

	return pushed


## Quét sát thương theo vị trí cây quạt đang bay (đặc biệt cho Attack_fan2 khi quạt bay 1 vòng rộng quanh trước mặt)
func sweep_fan_hitbox(radius: float = 1.45) -> void:
	if weapon_holder == null or not is_inside_tree() or get_world_3d() == null:
		return
	var fan_pos := weapon_holder.global_position
	var sweep_center := Vector3(fan_pos.x, global_position.y + strike_height, fan_pos.z)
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
		var n: Node = col
		while n != null and not n.is_in_group("tail_hittable"):
			n = n.get_parent()
		if n != null and n.has_method("on_tail_hit"):
			var tiid := n.get_instance_id()
			if not _fan_sweep_hit_ids.has(tiid):
				_fan_sweep_hit_ids[tiid] = true
				n.on_tail_hit(fan_pos, false)
				attack_landed.emit(n)


## Nhát chém tác động lên vật giải đố / quái của màn Rừng (group `tail_hittable`,
## hàm `on_tail_hit(vị_trí_người_đánh, từ_Echo)`) – cùng giao tiếp với state Attack của Foxy sprite.
func strike_objects() -> void:
	var center := global_position + Vector3.UP * strike_height + forward() * strike_distance
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = strike_radius
	query.shape = sphere
	query.transform = Transform3D(Basis(), center)
	query.exclude = _query_exclude()
	query.collide_with_areas = true
	var done := {}
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var n: Node = hit.collider
		while n != null and not n.is_in_group("tail_hittable"):
			n = n.get_parent()
		if n != null and not done.has(n) and n.has_method("on_tail_hit"):
			done[n] = true
			n.on_tail_hit(global_position, false)
			attack_landed.emit(n)


## Đổi vũ khí đang cầm (ví dụ thay kiếm khác). Xem WeaponHolder.equip().
func equip_weapon(weapon_scene: PackedScene, local_transform: Transform3D = Transform3D.IDENTITY) -> Node3D:
	return weapon_holder.equip(weapon_scene, local_transform)


# --- Đổi vũ khí: phím 1 = kiếm (mặc định), phím 2/3 = quạt, phím 4 = búa ---

func _setup_weapons() -> void:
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

	switch_weapon(WEAPON_SWORD)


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
	if weapon_holder.switch_to(weapon_name) == null:
		return false
	current_weapon = weapon_name
	var dmg := sword_damage
	if weapon_name == WEAPON_HAMMER:
		dmg = hammer_damage
	elif weapon_name == WEAPON_FAN:
		dmg = fan_damage
	elif weapon_name == WEAPON_GUN:
		dmg = gun_damage
	attack_damage = dmg
	if sword_hitbox != null:
		sword_hitbox.damage = dmg
	if fan_hitbox != null:
		fan_hitbox.damage = dmg
	if animator != null:
		animator.set_weapon(weapon_name)
	return true


## Tác động vận tốc cưỡng bức (đẩy lùi hoặc hút vào lốc xoáy) lên mọi loại quái
func apply_enemy_displacement(enemy: Node3D, vel: Vector3, stun_duration: float = 0.45) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.has_method("apply_wind_impulse"):
		var has_wind_proj := get_tree() != null and (
			not get_tree().get_nodes_in_group("fan_wind_wave").is_empty()
			or not get_tree().get_nodes_in_group("fan_tornado").is_empty()
		)
		if current_weapon == WEAPON_FAN or has_wind_proj:
			enemy.call("apply_wind_impulse", vel)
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
		if enemy is CharacterBody3D:
			(enemy as CharacterBody3D).velocity.y = maxf((enemy as CharacterBody3D).velocity.y, up_speed)
		elif enemy.has_method("launch_up"):
			enemy.call("launch_up", up_speed)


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
		apply_enemy_displacement(enemy, vel, 0.65)
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, float(attack_damage))
			# Ghi đè lại vận tốc đẩy xa sau khi HurtArea3D xử lý knockback mặc định
			apply_enemy_displacement(enemy, vel, 0.65)


## Triệu hồi Lốc Xoáy (`FanTornado`) bắn ra từ người chơi, to dần về vị trí mục tiêu rồi trôi chậm về phía trước
func spawn_fan_tornado(
	spawn_dist: float = 5.5,
	pull_radius: float = 6.5,
	duration: float = 3.0,
	pull_speed: float = 11.5,
	push_from_player_speed: float = 14.5,
	slow_drift_speed: float = 1.25
) -> Node3D:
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
	return tornado


## Thổi ra một làn gió trắng mờ (`FanWindWave`) cuốn quái trên đường đi về phía trước, lan rộng và tan dần
func spawn_fan_wind_wave(
	is_heavy_gust: bool = true,
	max_dist: float = -1.0,
	carry_spd: float = -1.0
) -> Node3D:
	var wave: Node3D = FAN_WIND_WAVE_SCRIPT.new()
	wave.name = "FanWindWave_Heavy" if is_heavy_gust else "FanWindWave_Light"
	var fwd := forward()
	wave.caster = self
	wave.cast_forward = fwd
	wave.is_heavy_gust = is_heavy_gust
	wave.damage = float(fan_damage)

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

	var host := get_parent() if get_parent() != null else self
	host.add_child(wave)
	var start_pos := project_to_ground(global_position + fwd * 0.75)
	wave.global_position = start_pos
	wave.rotation.y = atan2(fwd.x, fwd.z)
	wave._sweep_enemies_along_path(fwd, 0.0)
	return wave


## Triệu hồi Bão Kiếm (`SwordStorm`) bao quanh người chơi (dùng cho Skill E của Kiếm)
func spawn_sword_storm(
	layers: int = 3,
	swords_per_layer_count: int = 10,
	orbit_speed: float = 8.2,
	ring_radius: float = 2.85,
	explode_mult: float = 3.0
) -> Node3D:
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


## Cú đập vòng tròn của `Knockup_hammer` theo mốc tụ lực (1s Xanh / 3s Vàng / 5s Đỏ)
func hammer_knockup_slam(
	radius: float,
	push_speed: float,
	stun_duration: float = 0.0,
	knockdown: bool = false,
	ring_color: Color = Color(0.25, 0.95, 0.45)
) -> void:
	var fwd := forward()
	var slam_center := project_to_ground(global_position + fwd * 1.1)

	# Hiệu ứng vòng chấn động mặt đất theo màu Aura và bán kính tương ứng
	var host := get_parent() if get_parent() != null else self
	var ring_holder := Node3D.new()
	ring_holder.name = "HammerSlamRing"
	host.add_child(ring_holder)
	ring_holder.global_position = slam_center + Vector3(0.0, 0.05, 0.0)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(ring_color.r, ring_color.g, ring_color.b, 0.72)
	ring_mat.emission_enabled = true
	ring_mat.emission = ring_color
	ring_mat.emission_energy_multiplier = 3.2

	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.14
	cyl.radial_segments = 32
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = ring_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_holder.add_child(mi)

	var tw := ring_holder.create_tween()
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.38)
	tw.tween_callback(ring_holder.queue_free)

	var enemies := find_enemies_in_sphere(slam_center + Vector3.UP * 0.7, radius)
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var diff := enemy.global_position - slam_center
		diff.y = 0.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		var vel := push_dir * push_speed + Vector3(0.0, 2.4 if knockdown else 1.4, 0.0)
		var eff_stun := maxf(0.45, stun_duration)

		apply_enemy_displacement(enemy, vel, eff_stun)
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, float(hammer_damage))
			apply_enemy_displacement(enemy, vel, eff_stun)
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", float(hammer_damage))
			apply_enemy_displacement(enemy, vel, eff_stun)

		if (stun_duration > 0.0 or knockdown) and enemy.has_method("apply_stun"):
			enemy.call("apply_stun", stun_duration, knockdown)
		apply_enemy_slow(enemy, hammer_slow_duration, hammer_slow_multiplier)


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
	chain.damage_per_explosion = float(hammer_damage)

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
	set_gun_enhanced(not is_gun_enhanced)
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


## Bật / tắt hiệu ứng phát sáng nhẹ ở đầu nòng súng khi giữ chuột trái (`Hold_gun`) đủ >= 1.0 giây
func set_gun_barrel_glow(active: bool, intensity: float = 1.0) -> void:
	is_gun_barrel_glowing = active
	var gun_node := get_gun_node()
	if gun_node == null or not is_instance_valid(gun_node):
		return

	if active:
		if gun_barrel_glow_node == null or not is_instance_valid(gun_barrel_glow_node):
			var muzzle := gun_node.find_child("MuzzlePoint", true, false) as Node3D
			var attach_parent: Node3D = muzzle if muzzle != null else gun_node
			gun_barrel_glow_node = Node3D.new()
			gun_barrel_glow_node.name = "GunBarrelGlow"
			attach_parent.add_child(gun_barrel_glow_node)

			var glow_mat := StandardMaterial3D.new()
			glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glow_mat.albedo_color = Color(0.35, 0.92, 1.0, 0.72)
			glow_mat.emission_enabled = true
			glow_mat.emission = Color(0.28, 0.88, 1.0)
			glow_mat.emission_energy_multiplier = 3.2

			var sph := SphereMesh.new()
			sph.radius = 0.085
			sph.height = 0.17
			sph.radial_segments = 14
			sph.rings = 7
			var mi := MeshInstance3D.new()
			mi.name = "BarrelGlowMesh"
			mi.mesh = sph
			mi.material_override = glow_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gun_barrel_glow_node.add_child(mi)

			var light := OmniLight3D.new()
			light.name = "BarrelLight"
			light.light_color = Color(0.35, 0.92, 1.0)
			light.light_energy = 1.4
			light.omni_range = 1.8
			gun_barrel_glow_node.add_child(light)

		gun_barrel_glow_node.visible = true
		var s := clampf(intensity, 0.7, 1.5)
		gun_barrel_glow_node.scale = Vector3.ONE * s
	else:
		if gun_barrel_glow_node != null and is_instance_valid(gun_barrel_glow_node):
			gun_barrel_glow_node.visible = false


## Tự động tìm mục tiêu gần nhất trong phạm vi và xoay mặt Foxy về hướng mục tiêu đó ngay lập tức
func aim_at_nearest_enemy(max_range: float = -1.0) -> Node3D:
	var search_rad := gun_auto_aim_radius if max_range <= 0.0 else max_range
	var candidates := find_enemies_in_sphere(global_position, search_rad)
	# Ưu tiên quái sống (group "enemy" hoặc có HurtArea3D) trước các vật thể phụ,
	# bỏ qua các khối đẩy/đụn cát/gương phản xạ (no_gun_auto_aim) và mục tiêu bị tường chặn.
	var best_target: Node3D = null
	for c in candidates:
		if c != null and is_instance_valid(c):
			if c.is_in_group("no_gun_auto_aim") or c.has_method("try_reflect_bullet"):
				continue
			if c.is_in_group("enemy") or c.get_node_or_null("HurtArea3D") != null:
				best_target = c
				break
	if best_target == null:
		for c in candidates:
			if c != null and is_instance_valid(c):
				if c.is_in_group("no_gun_auto_aim") or c.has_method("try_reflect_bullet"):
					continue
				if _has_gun_line_of_sight(c):
					best_target = c
					break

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


## Kiểm tra đường ngắm từ Foxy tới mục tiêu không bị tường hoặc vật cản (layer 1 / bullet_blocker) chặn
func _has_gun_line_of_sight(target: Node3D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var from_pos := global_position + Vector3(0.0, 1.0, 0.0)
	var to_pos := Vector3(target.global_position.x, global_position.y + 1.0, target.global_position.z)
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var col := hit.get("collider") as Node
	if col == null:
		return true
	var cur := col
	while cur != null:
		if cur == target or target.is_ancestor_of(cur):
			return true
		cur = cur.get_parent()
	return false


## Bắn ra 1 viên đạn tốc độ cao (`GunBullet`) theo hướng `dir` (mặc định là hướng nhìn hiện tại của Foxy)
func spawn_gun_bullet(
	dir: Vector3 = Vector3.ZERO,
	spd: float = -1.0,
	damage_mult: float = 1.0,
	spawn_offset_forward: float = 0.60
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
	bullet.damage = float(gun_damage) * damage_mult
	bullet.is_enhanced = is_gun_enhanced
	bullet.enhanced_push_speed = gun_enhanced_push_speed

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
	return bullet


## Bắn ra luồng đạn năng lượng xuyên thấu kiểu Kamehameha (`GunKamehaBeam`) khi buông chuột sau `Hold_gun` >= 1s
func spawn_gun_kameha_beam(
	dir: Vector3 = Vector3.ZERO,
	max_len: float = 18.0,
	radius: float = 1.15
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
	beam.max_length = max_len
	beam.beam_radius = radius
	beam.damage = float(gun_damage) * 3.0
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
	return beam


func _spawn_gun_muzzle_flash(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := get_parent() if get_parent() != null else self
	var flash := Node3D.new()
	flash.name = "GunMuzzleFlash"
	host.add_child(flash)
	flash.global_position = pos

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var col := Color(1.0, 0.48, 0.18, 0.85) if is_gun_enhanced else Color(0.45, 0.92, 1.0, 0.80)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 3.6

	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	sph.radial_segments = 10
	sph.rings = 5
	var mi := MeshInstance3D.new()
	mi.mesh = sph
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.add_child(mi)

	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector3.ONE * 1.8, 0.09)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(flash.queue_free)


func is_dead() -> bool:
	return health_node.hp <= 0


## Nhận đòn từ HurtArea3D → Health xử lý (trừ máu, bất tử, đẩy lùi), giống player.gd
func _on_hurt(hit_direction: Vector3, damage: float) -> void:
	health_node.damage(int(damage), global_position - hit_direction)


func _on_health_changed(hp: int, _max_hp: int) -> void:
	var lost := hp < health
	health = hp
	if fsm == null:
		return
	if hp > 0 and fsm.current_state == fsm.states.dead:
		# Được hồi máu (Level hồi sinh / revive()) → đứng dậy
		fsm.change_state(fsm.states.idle)
	elif lost and hp > 0:
		fsm.change_state(fsm.states.hurt)


func _on_died() -> void:
	if fsm != null:
		fsm.change_state(fsm.states.dead)


## Hồi sinh tại vị trí xuất phát (dùng khi không có Level quản lý)
func revive() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	health_node.heal_full()


# --- Ultimate (Phím Q) & Camera Lock ---

func _setup_ultimate_range_area() -> void:
	if ultimate_range_area == null:
		ultimate_range_area = Area3D.new()
		ultimate_range_area.name = "UltimateRangeArea"
		ultimate_range_area.collision_layer = 0
		# Quét cả body thế giới / quái (layer 1, 4) và HurtArea3D của quái (layer 5 = mask 16)
		ultimate_range_area.collision_mask = 25
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var sph := SphereShape3D.new()
		sph.radius = ultimate_search_radius
		cs.shape = sph
		ultimate_range_area.add_child(cs)
		add_child(ultimate_range_area)
	else:
		var cs := ultimate_range_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs != null and cs.shape is SphereShape3D:
			(cs.shape as SphereShape3D).radius = ultimate_search_radius


func can_cast_ultimate() -> bool:
	if ultimate_require_target:
		return find_nearest_ultimate_target() != null
	return true


## Tìm quái gần nhất trong vùng collision rộng `UltimateRangeArea` của Foxy3D.
func find_nearest_ultimate_target() -> Node3D:
	var candidates := find_enemies_in_sphere(global_position, ultimate_search_radius)
	if candidates.is_empty():
		return null
	return candidates[0]


## Chọn tâm đòn đánh Ultimate: lấy vị trí mặt đất của quái gần nhất trong phạm vi;
## nếu không có quái thì đặt tâm ở phía trước mặt Foxy.
func select_ultimate_target_center() -> Vector3:
	var target := find_nearest_ultimate_target()
	last_ultimate_target = target
	if target != null and is_instance_valid(target):
		return project_to_ground(target.global_position)
	return project_to_ground(global_position + forward() * ultimate_fallback_distance)


## Tìm toàn bộ quái trong hình cầu tâm `center`, bán kính `radius`, sắp xếp từ gần đến xa `center`.
func find_enemies_in_sphere(center: Vector3, radius: float) -> Array[Node3D]:
	var found_map: Dictionary = {}

	# 1. Lấy từ UltimateRangeArea nếu vùng đang active
	if ultimate_range_area != null and is_inside_tree():
		for body in ultimate_range_area.get_overlapping_bodies():
			_try_collect_enemy(body, center, radius, found_map)
		for area in ultimate_range_area.get_overlapping_areas():
			_try_collect_enemy(area, center, radius, found_map)

	# 2. Quét hình cầu vật lý trực tiếp tại `center` với bán kính `radius`
	if is_inside_tree() and get_world_3d() != null:
		var query := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = radius
		query.shape = sphere
		query.transform = Transform3D(Basis.IDENTITY, center)
		query.exclude = _query_exclude()
		query.collide_with_bodies = true
		query.collide_with_areas = true
		for hit in get_world_3d().direct_space_state.intersect_shape(query, 32):
			if hit.has("collider"):
				_try_collect_enemy(hit["collider"] as Node, center, radius, found_map)

	# 3. Quét thêm theo group "enemy" và "tail_hittable" (cho các quái Node3D / AnimatableBody3D)
	if get_tree() != null:
		for g in ["enemy", "tail_hittable"]:
			for n in get_tree().get_nodes_in_group(g):
				_try_collect_enemy(n, center, radius, found_map)

	var result: Array[Node3D] = []
	for enemy: Node3D in found_map.values():
		result.append(enemy)
	result.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center)
	)
	return result


func _try_collect_enemy(node: Node, center: Vector3, radius: float, out_map: Dictionary) -> void:
	var enemy := _resolve_enemy_node(node)
	if enemy == null or out_map.has(enemy.get_instance_id()):
		return
	if enemy.global_position.distance_to(center) <= radius:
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
func focus_camera_on(world_pos: Vector3, hold := 1.8, on_arrive := Callable()) -> void:
	if not camera_focus_enabled:
		if on_arrive.is_valid():
			on_arrive.call()
		return
	_focus_queue.append([world_pos, hold, on_arrive])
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
	## Thời gian camera lướt đi / về (chậm để người chơi theo kịp hướng)
	var travel := 1.1
	while not _focus_queue.is_empty():
		var item: Array = _focus_queue.pop_front()
		var hp := get_node_or_null("Health")
		if hp:
			hp.set("_invuln", maxf(float(hp.get("_invuln")), travel * 2.0 + float(item[1]) + 0.3))
		var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(camera_pivot, "global_position", item[0], travel)
		await tw.finished
		if (item[2] as Callable).is_valid():
			(item[2] as Callable).call()
		await get_tree().create_timer(float(item[1])).timeout
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_method(func(k: float) -> void: camera_pivot.global_position = camera_pivot.global_position.lerp(global_position, k), 0.0, 1.0, travel)
	await back.finished
	camera_pivot.top_level = false
	camera_pivot.position = Vector3.ZERO
	camera_pivot.rotation = Vector3.ZERO
	is_camera_locked = false
	cinematic_lock = false
	_focusing = false


func is_focusing() -> bool:
	return _focusing


## Mở khóa CameraPivot để camera đi theo Foxy3D như bình thường
func unlock_camera() -> void:
	is_camera_locked = false
	if camera_pivot != null:
		camera_pivot.top_level = false
		camera_pivot.position = Vector3.ZERO
		camera_pivot.rotation = Vector3.ZERO


# --- Hỗ trợ nhắm khi chém (soft-lock) ---

## Chọn mục tiêu cho đòn chém cận chiến. `pref_dir` = hướng phím đang giữ (ZERO = không giữ → xét mọi hướng).
## `keep` = mục tiêu của đòn trước trong combo (giữ nếu còn hợp lệ). Ưu tiên quái / sóc; không có thì vật tương tác
## đang sáng viền. Bỏ qua quái đã hạ, đang ẩn, hoặc bị vách / cây che.
func find_melee_target(pref_dir: Vector3, keep: Node3D = null) -> Node3D:
	if keep != null and _melee_valid(keep, melee_aim_radius + 1.0, Vector3.ZERO):
		return keep
	var best: Node3D = null
	var best_score := INF
	var cands: Array = get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("squirrel")
	for n in cands:
		var e := n as Node3D
		if e == null or not _melee_valid(e, melee_aim_radius, pref_dir):
			continue
		var to := e.global_position - global_position
		to.y = 0.0
		var score := to.length()
		if pref_dir != Vector3.ZERO:
			# Ưu tiên quái gần hướng bấm (mỗi 10° lệch ~ 0,5 m)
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


func _melee_valid(e: Node3D, radius: float, pref_dir: Vector3) -> bool:
	if not is_instance_valid(e) or not e.is_inside_tree() or not e.is_visible_in_tree():
		return false
	if e.has_method("is_dead") and bool(e.call("is_dead")):
		return false
	if e.is_in_group("squirrel") and e.has_method("is_hittable") and not bool(e.call("is_hittable")):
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
