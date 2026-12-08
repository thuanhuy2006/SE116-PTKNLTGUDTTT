class_name CombatFeelVfx
extends Node

## Hệ thống VFX cảm giác chiến đấu & hiệu ứng màn hình gắn kèm trên Foxy3D:
## 1. Hitstop (khựng khung hình ngắn) khi nhân vật trúng đòn hoặc đánh trúng quái/boss + rung nhẹ model.
## 2. Màn hình phủ tơ nhện trắng + làm mờ rìa khi bị Nhện rừng phun tơ trúng.
## 3. Viền màn hình đỏ nhấp nháy theo nhịp tim khi máu thấp (<= 35% HP).
## 4. Nháy đỏ viền màn hình khi vừa mất máu, sương độc khi đứng trong vũng độc, ánh xanh khi hồi máu.
## 5. Tia lửa va chạm 3D theo màu vũ khí (Hit Sparks), hạt hồi máu 3D và bụi tiếp đất 3D.
## 6. Khi đánh trúng quái: quái nháy trắng, văng máu (giọt + vệt loang trên nền), vệt sáng lóe ra và vòng sáng lan.

const OVERLAY_SHADER := preload("res://assets/shaders/screen_vfx_overlay.gdshader")

## Ngưỡng tỉ lệ máu bắt đầu hiện viền đỏ cảnh báo (0.35 = còn <= 35% HP)
@export_range(0.1, 0.6, 0.05) var low_hp_threshold: float = 0.35
## Bật/tắt toàn bộ hiệu ứng màn hình
@export var enable_screen_effects: bool = true
## Bật/tắt hiệu ứng khựng khung hình (hitstop)
@export var enable_hitstop: bool = true
## Thời gian nghỉ tối thiểu giữa hai lần hitstop khi đánh trúng nhiều quái liên tiếp (giây thực)
@export var outgoing_hitstop_cooldown: float = 0.12
## Bật/tắt hiệu ứng trúng quái (nháy trắng, máu văng, vệt sáng, vòng sáng)
@export var enable_enemy_hit_impact: bool = true
## Thời gian quái nháy trắng khi trúng đòn (giây thực)
@export var enemy_white_flash_duration: float = 0.12

var foxy: Foxy3D = null

var _canvas_layer: CanvasLayer = null
var _overlay_rect: ColorRect = null
var _overlay_mat: ShaderMaterial = null

# Trạng thái hiệu ứng màn hình (0..1)
var _effect_time: float = 0.0
var _web_hold_timer: float = 0.0
var _web_amount: float = 0.0
var _web_blur_strength: float = 0.0

var _low_hp_target: float = 0.0
var _low_hp_amount: float = 0.0
var _low_hp_pulse_speed: float = 4.2

var _damage_flash: float = 0.0
var _poison_hold_timer: float = 0.0
var _poison_amount: float = 0.0
var _heal_flash: float = 0.0

# Trạng thái Hitstop (đếm theo thời gian chưa nhân time_scale để luôn nhất quán)
var _hitstop_timer: float = 0.0
var _hitstop_duration: float = 0.0
var _hitstop_owns_timescale: bool = false
var _outgoing_hitstop_cd: float = 0.0
var _shudder_node: Node3D = null
var _shudder_base_pos: Vector3 = Vector3.ZERO
var _shudder_amp: float = 0.032

# Bụi tiếp đất & giới hạn spam spark mỗi khung
var _was_on_floor: bool = true
var _air_time: float = 0.0
var _spark_cd_timer: float = 0.0
var _sparks_in_window: int = 0
var _impact_cd_timer: float = 0.0
var _impacts_in_window: int = 0
var _enemy_flashes: Dictionary = {}

# Thống kê phục vụ kiểm thử / gỡ lỗi
var hitstop_count: int = 0
var player_hurt_hitstop_count: int = 0
var enemy_hit_hitstop_count: int = 0
var hit_spark_count: int = 0
var web_trigger_count: int = 0
var landing_dust_count: int = 0


func _ready() -> void:
	foxy = get_parent() as Foxy3D
	_setup_screen_overlay()
	if foxy != null:
		_was_on_floor = foxy.is_on_floor()
		if foxy.health_node != null:
			update_health(foxy.health_node.hp, foxy.health_node.max_hp)


func _exit_tree() -> void:
	_end_hitstop(true)


## Game bị dừng (mở khung thoại / menu) ngay lúc đang khựng → kết thúc khựng luôn, trả time_scale về 1.
## Không thì node này đứng yên theo game, Engine.time_scale kẹt ở ~0,08 suốt lúc dừng – khung thoại hiện / gõ chữ
## chậm ~12 lần (vd đòn kết liễu boss mở thoại cốt truyện ngay khung đó).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _hitstop_owns_timescale:
		_end_hitstop(true)


func _setup_screen_overlay() -> void:
	if not enable_screen_effects:
		return
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "ScreenVfxLayer"
	# Layer 0: vẽ đè lên thế giới 3D nhưng nằm dưới GameHud (layer 1) và StaminaHUD (layer 10)
	_canvas_layer.layer = 0
	add_child(_canvas_layer)

	_overlay_rect = ColorRect.new()
	_overlay_rect.name = "ScreenVfxOverlay"
	_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_overlay_rect.visible = false

	_overlay_mat = ShaderMaterial.new()
	_overlay_mat.shader = OVERLAY_SHADER
	_overlay_rect.material = _overlay_mat
	_canvas_layer.add_child(_overlay_rect)


func _process(delta: float) -> void:
	# Trong Godot 4, _process(delta) chạy mọi khung render và delta đã nhân với Engine.time_scale,
	# nên chia lại cho time_scale cho đúng thời gian thực (~16.7ms/khung ở 60fps) kể cả khi đang hitstop.
	var ts := maxf(Engine.time_scale, 0.04)
	var unscaled_dt := clampf(delta / ts, 0.0, 0.05)
	_effect_time += unscaled_dt

	if _outgoing_hitstop_cd > 0.0:
		_outgoing_hitstop_cd = maxf(_outgoing_hitstop_cd - unscaled_dt, 0.0)

	if _spark_cd_timer > 0.0:
		_spark_cd_timer = maxf(_spark_cd_timer - unscaled_dt, 0.0)
		if _spark_cd_timer <= 0.0:
			_sparks_in_window = 0

	if _impact_cd_timer > 0.0:
		_impact_cd_timer = maxf(_impact_cd_timer - unscaled_dt, 0.0)
		if _impact_cd_timer <= 0.0:
			_impacts_in_window = 0

	_update_hitstop(unscaled_dt)
	_update_screen_effects(unscaled_dt)


func _physics_process(delta: float) -> void:
	_update_landing_dust(delta)


# ==============================================================================
# 1. HITSTOP (Khựng lại khi trúng đòn / đánh trúng mục tiêu)
# ==============================================================================

func trigger_hitstop(
	duration: float,
	time_scale_value: float = 0.08,
	shudder_target: Node3D = null,
	is_player_hurt: bool = false
) -> bool:
	if not enable_hitstop or duration <= 0.0:
		return false
	if foxy == null or not is_instance_valid(foxy):
		return false
	# Không can thiệp vào hiệu ứng làm chậm thời gian của Ultimate
	if _is_foxy_in_ultimate():
		return false
	if not is_player_hurt and _outgoing_hitstop_cd > 0.0:
		return false

	# Nếu hệ thống khác (cutscene/slow-mo) đang giữ time_scale thấp mà không phải hitstop này → bỏ qua
	if not _hitstop_owns_timescale and Engine.time_scale < 0.92:
		return false

	_restore_shudder_node()
	_hitstop_duration = maxf(_hitstop_timer, duration)
	_hitstop_timer = _hitstop_duration
	_hitstop_owns_timescale = true
	Engine.time_scale = clampf(time_scale_value, 0.04, 0.35)

	if not is_player_hurt:
		_outgoing_hitstop_cd = outgoing_hitstop_cooldown

	if shudder_target != null and is_instance_valid(shudder_target):
		_shudder_node = shudder_target
		_shudder_base_pos = shudder_target.position
		_shudder_amp = 0.042 if is_player_hurt else 0.032

	hitstop_count += 1
	if is_player_hurt:
		player_hurt_hitstop_count += 1
	else:
		enemy_hit_hitstop_count += 1
	return true


func _update_hitstop(unscaled_dt: float) -> void:
	if _hitstop_timer <= 0.0:
		return
	if _is_foxy_in_ultimate():
		_end_hitstop(false)
		return
	_hitstop_timer -= unscaled_dt
	if _shudder_node != null and is_instance_valid(_shudder_node):
		var ratio := clampf(_hitstop_timer / maxf(_hitstop_duration, 0.001), 0.0, 1.0)
		var phase := _effect_time * 95.0
		_shudder_node.position = _shudder_base_pos + Vector3(
			sin(phase) * _shudder_amp * ratio,
			cos(phase * 1.37) * _shudder_amp * 0.35 * ratio,
			cos(phase * 0.89) * _shudder_amp * ratio
		)
	if _hitstop_timer <= 0.0:
		_end_hitstop(true)


func _end_hitstop(restore_timescale: bool) -> void:
	_hitstop_timer = 0.0
	_hitstop_duration = 0.0
	_restore_shudder_node()
	if _hitstop_owns_timescale:
		_hitstop_owns_timescale = false
		if restore_timescale and not _is_foxy_in_ultimate():
			Engine.time_scale = 1.0


func _restore_shudder_node() -> void:
	if _shudder_node != null and is_instance_valid(_shudder_node):
		_shudder_node.position = _shudder_base_pos
	_shudder_node = null


func _is_foxy_in_ultimate() -> bool:
	if foxy == null or not is_instance_valid(foxy) or foxy.fsm == null or foxy.fsm.current_state == null:
		return false
	return String(foxy.fsm.current_state.name).to_lower() == "ultimate"


# ==============================================================================
# 2. SỰ KIỆN CHIẾN ĐẤU (Nhận sát thương / Hồi máu / Đánh trúng địch)
# ==============================================================================

func update_health(hp: int, max_hp: int) -> void:
	var m := maxi(max_hp, 1)
	if hp <= 0:
		_low_hp_target = 0.58
		_low_hp_pulse_speed = 3.0
		return
	var ratio := float(hp) / float(m)
	if ratio <= low_hp_threshold:
		var severity := clampf((low_hp_threshold - ratio) / maxf(low_hp_threshold - 0.08, 0.05), 0.0, 1.0)
		_low_hp_target = lerpf(0.48, 1.0, severity)
		_low_hp_pulse_speed = lerpf(3.8, 6.8, severity)
	else:
		_low_hp_target = 0.0
		_low_hp_pulse_speed = 4.2


func on_player_damaged(hp: int, max_hp: int) -> void:
	update_health(hp, max_hp)
	var lethal := hp <= 0
	_damage_flash = 1.0 if lethal else 0.88

	# Rung nhẹ model Foxy trong lúc khựng (bỏ qua nếu đang Hold vì Hold tự quản lý rung)
	var shudder_target: Node3D = null
	if foxy != null and is_instance_valid(foxy):
		var cur_state := String(foxy.fsm.current_state.name).to_lower() if (foxy.fsm != null and foxy.fsm.current_state != null) else ""
		if cur_state != "hold":
			shudder_target = foxy.get_node_or_null("VisualRoot/Model") as Node3D

	trigger_hitstop(0.082 if lethal else 0.065, 0.06 if lethal else 0.075, shudder_target, true)
	_trigger_gentle_shake(0.22 if lethal else 0.16, 0.22 if lethal else 0.18, 48.0)

	if foxy != null and is_instance_valid(foxy):
		spawn_hit_spark(
			foxy.global_position + Vector3(0.0, 0.92, 0.0),
			Color(1.0, 0.24, 0.14),
			1.15 if lethal else 0.95
		)


func on_player_healed(hp: int, max_hp: int, is_revive: bool = false) -> void:
	update_health(hp, max_hp)
	if is_revive:
		# Hồi sinh: xóa sạch mọi hiệu ứng màn hình cũ (tơ nhện, máu thấp, nháy đỏ)
		_web_hold_timer = 0.0
		_web_amount = 0.0
		_web_blur_strength = 0.0
		_damage_flash = 0.0
		_poison_hold_timer = 0.0
		_poison_amount = 0.0
		_low_hp_amount = 0.0
		_end_hitstop(true)
	_heal_flash = 0.85
	if foxy != null and is_instance_valid(foxy):
		_spawn_heal_sparkles(foxy.global_position + Vector3(0.0, 0.75, 0.0))


func on_player_attack_hit(target: Node, force_heavy: bool = false) -> void:
	if foxy == null or not is_instance_valid(foxy) or target == null or not is_instance_valid(target):
		return
	var entity := _resolve_target_node(target)
	var hit_pos := _resolve_hit_position(entity)
	var col := _weapon_spark_color(force_heavy)
	var spark_scale := 1.25 if (force_heavy or foxy.current_weapon == Foxy3D.WEAPON_HAMMER) else 0.90
	spawn_hit_spark(hit_pos, col, spark_scale)

	# Chỉ kích hoạt khựng (hitstop) khi trúng quái/boss thực sự (nhóm "enemy")
	# (đòn kết liễu: quái đã rời nhóm "enemy" trước khi tới đây nên nhận diện thêm qua hàm take_hit)
	if not (_is_enemy_node(entity) or _is_dying_enemy(entity)):
		return

	# Quái nháy trắng + máu văng + vệt sáng + vòng sáng
	if enable_enemy_hit_impact:
		flash_enemy_white(entity, enemy_white_flash_duration)
		var impact_scale := 1.0
		if force_heavy or foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
			impact_scale = 1.3
		elif foxy.current_weapon == Foxy3D.WEAPON_GUN and not foxy.is_gun_enhanced:
			impact_scale = 0.7
		spawn_enemy_hit_impact(entity, hit_pos, col, impact_scale)

	# Đòn kết liễu (quái về 0 HP): đẩy lùi một chút + vệt máu tím kéo lê trên đất + khựng mạnh hơn
	var is_kill := _consume_kill_hit(entity)
	if is_kill and enable_enemy_hit_impact:
		spawn_enemy_kill_knockback(entity)
	if is_kill:
		var kill_vis := _find_enemy_visual(entity)
		_outgoing_hitstop_cd = 0.0
		if trigger_hitstop(0.13, 0.035, kill_vis, false):
			_trigger_gentle_shake(0.12, 0.14, 50.0)
		return

	var state_name := String(foxy.fsm.current_state.name).to_lower() if (foxy.fsm != null and foxy.fsm.current_state != null) else ""
	# Các chiêu duy trì liên tục nhiều nhịp (ví dụ vòng kiếm xoay Skill_e_sword) chỉ bật tia lửa, không làm khựng khung hình
	if state_name == "skill_e" and not force_heavy:
		return
	var is_finisher := false
	if state_name == "attack" and foxy.fsm.states.attack != null:
		is_finisher = int(foxy.fsm.states.attack.combo_index) >= 2
	var is_heavy_skill := force_heavy or state_name in ["knockup", "attack_dash", "skill_e"]

	var dur := 0.0
	var ts := 0.10
	var shake_amp := 0.0
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		dur = 0.105 if is_heavy_skill else 0.082
		ts = 0.04
		shake_amp = 0.10 if is_heavy_skill else 0.075
	elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
		# Đạn bắn liên thanh thường không làm khựng khung hình để giữ nhịp mượt; chỉ khựng với đạn nổ / Kameha
		if is_heavy_skill or foxy.is_gun_enhanced:
			dur = 0.06
			ts = 0.07
			shake_amp = 0.06
	else:
		# Kiếm & Quạt
		if is_heavy_skill or is_finisher:
			dur = 0.095
			ts = 0.04
			shake_amp = 0.08
		else:
			dur = 0.072
			ts = 0.05
			shake_amp = 0.05

	if dur > 0.0:
		var enemy_vis := _find_enemy_visual(entity)
		if trigger_hitstop(dur, ts, enemy_vis, false) and shake_amp > 0.0:
			_trigger_gentle_shake(shake_amp, 0.11, 50.0)


# ==============================================================================
# 3. HIỆU ỨNG MÀN HÌNH (Tơ nhện + Làm mờ / Đỏ máu thấp / Độc / Hồi máu)
# ==============================================================================

func trigger_web_screen_effect(duration: float = 2.0) -> void:
	var hold := maxf(duration, 0.45)
	_web_hold_timer = maxf(_web_hold_timer, hold)
	# Nhảy nhanh lên ngay khung đầu để tạo cảm giác tơ bắn dính vào màn hình tức thì
	_web_amount = maxf(_web_amount, 0.45)
	_web_blur_strength = maxf(_web_blur_strength, 0.40)
	web_trigger_count += 1
	_trigger_gentle_shake(0.14, 0.18, 42.0)
	if foxy != null and is_instance_valid(foxy):
		spawn_hit_spark(foxy.global_position + Vector3(0.0, 0.95, 0.0), Color(0.95, 0.98, 1.0), 1.05)


func trigger_poison_screen_effect(duration: float = 0.65) -> void:
	_poison_hold_timer = maxf(_poison_hold_timer, maxf(duration, 0.25))


func _update_screen_effects(unscaled_dt: float) -> void:
	# Tơ nhện + làm mờ rìa
	if _web_hold_timer > 0.0:
		_web_hold_timer = maxf(_web_hold_timer - unscaled_dt, 0.0)
		_web_amount = move_toward(_web_amount, 1.0, unscaled_dt * 7.5)
	else:
		_web_amount = move_toward(_web_amount, 0.0, unscaled_dt * 1.85)
	_web_blur_strength = _web_amount * 0.90

	# Đỏ viền màn hình khi máu thấp
	var low_hp_speed := 3.5 if _low_hp_target > _low_hp_amount else 2.2
	_low_hp_amount = move_toward(_low_hp_amount, _low_hp_target, unscaled_dt * low_hp_speed)

	# Nháy đỏ khi vừa mất máu
	if _damage_flash > 0.0:
		_damage_flash = maxf(_damage_flash - unscaled_dt * 3.1, 0.0)

	# Sương độc khi đứng trong vũng độc
	if _poison_hold_timer > 0.0:
		_poison_hold_timer = maxf(_poison_hold_timer - unscaled_dt, 0.0)
		_poison_amount = move_toward(_poison_amount, 1.0, unscaled_dt * 4.5)
	else:
		_poison_amount = move_toward(_poison_amount, 0.0, unscaled_dt * 2.0)

	# Ánh hồi máu nhẹ
	if _heal_flash > 0.0:
		_heal_flash = maxf(_heal_flash - unscaled_dt * 2.2, 0.0)

	if _overlay_rect == null or _overlay_mat == null:
		return

	var any_active := (
		_web_amount > 0.002
		or _low_hp_amount > 0.002
		or _damage_flash > 0.002
		or _poison_amount > 0.002
		or _heal_flash > 0.002
	)
	_overlay_rect.visible = any_active
	if not any_active:
		return

	_overlay_mat.set_shader_parameter("web_amount", _web_amount)
	_overlay_mat.set_shader_parameter("web_blur_strength", _web_blur_strength)
	_overlay_mat.set_shader_parameter("low_hp_amount", _low_hp_amount)
	_overlay_mat.set_shader_parameter("low_hp_pulse_speed", _low_hp_pulse_speed)
	_overlay_mat.set_shader_parameter("damage_flash", _damage_flash)
	_overlay_mat.set_shader_parameter("poison_amount", _poison_amount)
	_overlay_mat.set_shader_parameter("heal_flash", _heal_flash)
	_overlay_mat.set_shader_parameter("effect_time", _effect_time)


func get_screen_vfx_state() -> Dictionary:
	return {
		"overlay_visible": _overlay_rect.visible if _overlay_rect != null else false,
		"web_amount": _web_amount,
		"web_blur_strength": _web_blur_strength,
		"low_hp_amount": _low_hp_amount,
		"low_hp_target": _low_hp_target,
		"damage_flash": _damage_flash,
		"poison_amount": _poison_amount,
		"heal_flash": _heal_flash,
		"hitstop_active": _hitstop_timer > 0.0,
		"hitstop_count": hitstop_count,
		"player_hurt_hitstop_count": player_hurt_hitstop_count,
		"enemy_hit_hitstop_count": enemy_hit_hitstop_count,
		"hit_spark_count": hit_spark_count,
		"web_trigger_count": web_trigger_count,
		"landing_dust_count": landing_dust_count,
	}


# ==============================================================================
# 4. VFX 3D NHẸ (Hit Sparks, Bụi tiếp đất, Hạt hồi máu)
# ==============================================================================

func spawn_hit_spark(world_pos: Vector3, color: Color, scale_mult: float = 1.0) -> void:
	if foxy == null or not is_instance_valid(foxy) or not foxy.is_inside_tree():
		return
	if _sparks_in_window >= 4:
		return
	if _spark_cd_timer <= 0.0:
		_spark_cd_timer = 0.045
	_sparks_in_window += 1
	hit_spark_count += 1

	var host := foxy.get_parent() if foxy.get_parent() != null else foxy
	var burst := _HitSparkBurst.new()
	burst.name = "CombatHitSpark"
	burst.spark_color = color
	burst.scale_mult = scale_mult
	host.add_child(burst)
	burst.global_position = world_pos


## Làm quái nháy trắng trong `duration` giây (thời gian thực). Phủ một lớp trắng lên mọi mesh của quái qua
## `material_overlay` (giữ overlay cũ làm next_pass rồi trả lại khi hết) → chạy được với mọi loại quái mà không sửa code quái.
func flash_enemy_white(target: Node, duration: float = 0.12) -> void:
	var root := _enemy_root(_resolve_target_node(target))
	if root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var id := root.get_instance_id()
	var existing = _enemy_flashes.get(id)
	if existing != null and is_instance_valid(existing):
		existing.restart(duration)
		return
	if _enemy_flashes.size() > 24:
		for k in _enemy_flashes.keys():
			if not is_instance_valid(_enemy_flashes[k]):
				_enemy_flashes.erase(k)
	var f := _EnemyWhiteFlash.new()
	f.name = "EnemyWhiteFlash"
	add_child(f)
	if f.setup(root, duration):
		_enemy_flashes[id] = f
	else:
		f.queue_free()


## Máu văng + vệt sáng lóe ra + vòng sáng tại điểm trúng quái
func spawn_enemy_hit_impact(target: Node, world_pos: Vector3, color: Color, scale_mult: float = 1.0) -> void:
	if foxy == null or not is_instance_valid(foxy) or not foxy.is_inside_tree():
		return
	if _impacts_in_window >= 3:
		return
	if _impact_cd_timer <= 0.0:
		_impact_cd_timer = 0.05
	_impacts_in_window += 1

	var entity := _resolve_target_node(target)
	var dir := Vector3.ZERO
	if entity is Node3D:
		dir = (entity as Node3D).global_position - foxy.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = foxy.forward()
		dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD

	# Dò mặt đất bên dưới điểm trúng để đặt vệt máu loang
	var has_ground := false
	var ground_y := 0.0
	var space: PhysicsDirectSpaceState3D = null
	if foxy.get_world_3d() != null:
		space = foxy.get_world_3d().direct_space_state
	if space != null:
		var excl: Array[RID] = [foxy.get_rid()]
		var root := _enemy_root(entity)
		if root is CollisionObject3D:
			excl.append((root as CollisionObject3D).get_rid())
		var q := PhysicsRayQueryParameters3D.create(world_pos, world_pos + Vector3(0.0, -6.0, 0.0), 1, excl)
		var res := space.intersect_ray(q)
		if not res.is_empty():
			var gp: Vector3 = res["position"]
			if gp.y < world_pos.y:
				has_ground = true
				ground_y = gp.y

	var host := foxy.get_parent() if foxy.get_parent() != null else foxy
	var fx := _EnemyHitImpact.new()
	fx.name = "EnemyHitImpact"
	fx.tint = color
	fx.scale_mult = scale_mult
	fx.hit_dir = dir
	fx.has_ground = has_ground
	fx.ground_y = ground_y
	host.add_child(fx)
	fx.global_position = world_pos
	fx.build()


## Quái bị đánh về 0 HP lần đầu → true (chỉ 1 lần cho mỗi con, các nhịp đánh sau bỏ qua)
func _consume_kill_hit(entity: Node) -> bool:
	var root := _enemy_root(entity)
	if root == null or not is_instance_valid(root):
		return false
	if root.has_meta("_foxy_kill_fx"):
		return false
	var dead := false
	var hp_val = root.get("hp")
	if hp_val is float or hp_val is int:
		dead = float(hp_val) <= 0.0
	elif not root.is_in_group("enemy"):
		dead = true
	if dead:
		root.set_meta("_foxy_kill_fx", true)
	return dead


## Đẩy lùi quái vừa bị kết liễu ra một đoạn ngắn và để lại vệt máu tím kéo lê trên mặt đất
func spawn_enemy_kill_knockback(entity: Node, distance: float = 3.0) -> void:
	if foxy == null or not is_instance_valid(foxy) or not foxy.is_inside_tree():
		return
	var root := _enemy_root(entity)
	if root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var dir := root.global_position - foxy.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = foxy.forward()
		dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()

	var has_ground := false
	var ground_y := root.global_position.y
	var space: PhysicsDirectSpaceState3D = null
	if foxy.get_world_3d() != null:
		space = foxy.get_world_3d().direct_space_state
	if space != null:
		var excl: Array[RID] = [foxy.get_rid()]
		if root is CollisionObject3D:
			excl.append((root as CollisionObject3D).get_rid())
		var from := root.global_position + Vector3(0.0, 0.6, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, -4.0, 0.0), 1, excl)
		var res := space.intersect_ray(q)
		if not res.is_empty():
			has_ground = true
			ground_y = (res["position"] as Vector3).y

	var host := foxy.get_parent() if foxy.get_parent() != null else foxy
	var kb := _EnemyKillKnockback.new()
	kb.name = "EnemyKillKnockback"
	kb.target = root
	kb.dir = dir
	kb.distance = distance
	kb.has_ground = has_ground
	kb.ground_y = ground_y
	host.add_child(kb)
	kb.global_position = Vector3(root.global_position.x, ground_y, root.global_position.z)
	kb.build()


func _update_landing_dust(unscaled_dt: float) -> void:
	if foxy == null or not is_instance_valid(foxy) or not foxy.is_inside_tree():
		return
	var on_floor := foxy.is_on_floor()
	if not on_floor:
		_air_time += unscaled_dt
	elif not _was_on_floor and _air_time >= 0.24:
		var state_name := String(foxy.fsm.current_state.name).to_lower() if (foxy.fsm != null and foxy.fsm.current_state != null) else ""
		if state_name != "ultimate" and state_name != "dead":
			_spawn_landing_dust(foxy.global_position, clampf(_air_time / 0.55, 0.7, 1.35))
		_air_time = 0.0
	else:
		_air_time = 0.0
	_was_on_floor = on_floor


func _spawn_landing_dust(world_pos: Vector3, strength: float) -> void:
	if foxy == null or not is_instance_valid(foxy) or not foxy.is_inside_tree():
		return
	landing_dust_count += 1
	var host := foxy.get_parent() if foxy.get_parent() != null else foxy
	var dust := _LandingDustBurst.new()
	dust.name = "LandingDustVfx"
	dust.strength = strength
	host.add_child(dust)
	dust.global_position = world_pos


func _spawn_heal_sparkles(world_pos: Vector3) -> void:
	if foxy == null or not is_instance_valid(foxy) or not foxy.is_inside_tree():
		return
	var host := foxy.get_parent() if foxy.get_parent() != null else foxy
	var vfx := _HealSparkleBurst.new()
	vfx.name = "HealSparkleVfx"
	host.add_child(vfx)
	vfx.global_position = world_pos


# ==============================================================================
# 5. TIỆN ÍCH NỘI BỘ
# ==============================================================================

func _trigger_gentle_shake(intensity: float, duration: float, frequency: float = 48.0) -> void:
	if foxy == null or not is_instance_valid(foxy):
		return
	# Không ghi đè các cú rung mạnh hơn đang chạy (ví dụ Hammer Tier 2/3, Ult)
	if foxy.screen_shake_timer > 0.0 and intensity <= foxy.screen_shake_intensity:
		return
	foxy.trigger_screen_shake(intensity, duration, frequency)


func _weapon_spark_color(force_heavy: bool) -> Color:
	if foxy == null:
		return Color(1.0, 0.92, 0.55)
	match foxy.current_weapon:
		Foxy3D.WEAPON_HAMMER:
			return Color(1.0, 0.52, 0.14) if not force_heavy else Color(1.0, 0.34, 0.08)
		Foxy3D.WEAPON_FAN:
			return Color(0.42, 0.96, 0.72)
		Foxy3D.WEAPON_GUN:
			return Color(1.0, 0.54, 0.16) if foxy.is_gun_enhanced else Color(0.40, 0.92, 1.0)
		_:
			return Color(1.0, 0.88, 0.45) if not force_heavy else Color(0.55, 0.90, 1.0)


func _resolve_target_node(target: Node) -> Node:
	if target is Area3D and target.get_parent() != null:
		return target.get_parent()
	return target


func _is_enemy_node(node: Node) -> bool:
	var cur := node
	var depth := 0
	while cur != null and depth < 4:
		if cur.is_in_group("enemy"):
			return true
		cur = cur.get_parent()
		depth += 1
	return false


func _is_dying_enemy(node: Node) -> bool:
	var cur := node
	var depth := 0
	while cur != null and depth < 3:
		if cur.has_method("take_hit"):
			return true
		cur = cur.get_parent()
		depth += 1
	return false


## Node gốc của quái (node thuộc nhóm "enemy" gần nhất phía trên), không thấy thì trả về chính node
func _enemy_root(node: Node) -> Node3D:
	var cur := node
	var depth := 0
	while cur != null and depth < 4:
		if cur.is_in_group("enemy") or cur.has_method("take_hit"):
			return cur as Node3D
		cur = cur.get_parent()
		depth += 1
	return node as Node3D


func _find_enemy_visual(node: Node) -> Node3D:
	if node == null or not is_instance_valid(node):
		return null
	for child_name in ["Visual", "Body", "Model"]:
		var found := node.get_node_or_null(child_name) as Node3D
		if found != null:
			return found
	return null


func _resolve_hit_position(entity: Node) -> Vector3:
	if entity is Node3D:
		var e3 := entity as Node3D
		var p := e3.global_position + Vector3(0.0, 0.85, 0.0)
		if foxy != null and is_instance_valid(foxy):
			# Dịch nhẹ điểm nổ về phía Foxy để dễ thấy hơn trên bề mặt địch
			var to_foxy := foxy.global_position - e3.global_position
			to_foxy.y = 0.0
			if to_foxy.length_squared() > 0.01:
				p += to_foxy.normalized() * 0.32
		return p
	if foxy != null and is_instance_valid(foxy):
		return foxy.global_position + foxy.forward() * 1.1 + Vector3(0.0, 0.9, 0.0)
	return Vector3.ZERO


# ==============================================================================
# LỚP HIỆU ỨNG 3D TỰ DỌN DẸP (Nhẹ, không cần texture ngoài)
# ==============================================================================

class _HitSparkBurst:
	extends Node3D

	var spark_color: Color = Color(1.0, 0.9, 0.5)
	var scale_mult: float = 1.0
	var _age: float = 0.0
	var _life: float = 0.24
	var _core: MeshInstance3D = null
	var _core_mat: StandardMaterial3D = null
	var _slashes: Array[MeshInstance3D] = []
	var _slash_mat: StandardMaterial3D = null
	var _sparks: Array[Dictionary] = []

	func _ready() -> void:
		# 1. Tâm lóe sáng tròn trắng-vàng
		_core_mat = StandardMaterial3D.new()
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_core_mat.albedo_color = Color(1.0, 0.98, 0.92, 0.95)
		_core_mat.emission_enabled = true
		_core_mat.emission = spark_color.lightened(0.35)
		_core_mat.emission_energy_multiplier = 2.6

		var sm := SphereMesh.new()
		sm.radius = 0.18 * scale_mult
		sm.height = 0.36 * scale_mult
		sm.radial_segments = 8
		sm.rings = 4
		_core = MeshInstance3D.new()
		_core.mesh = sm
		_core.material_override = _core_mat
		_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_core)

		# 2. Vệt chữ X cắt ngang (hit-flash kiểu anime)
		_slash_mat = StandardMaterial3D.new()
		_slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_slash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_slash_mat.albedo_color = Color(spark_color.r, spark_color.g, spark_color.b, 0.92)
		_slash_mat.emission_enabled = true
		_slash_mat.emission = spark_color
		_slash_mat.emission_energy_multiplier = 2.2

		var base_rot := randf() * TAU
		for i in 2:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.95 * scale_mult, 0.055 * scale_mult, 0.055 * scale_mult)
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = _slash_mat
			mi.rotation = Vector3(randf_range(-0.4, 0.4), base_rot + float(i) * (PI * 0.5), randf_range(-0.5, 0.5))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_slashes.append(mi)

		# 3. Các tia lửa nhỏ bắn tỏa xung quanh
		var shard_mesh := BoxMesh.new()
		shard_mesh.size = Vector3(0.045 * scale_mult, 0.045 * scale_mult, 0.24 * scale_mult)
		for i in 6:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.albedo_color = Color(spark_color.r, spark_color.g, spark_color.b, 0.95)
			mat.emission_enabled = true
			mat.emission = spark_color.lightened(0.2)
			mat.emission_energy_multiplier = 2.0

			var mi := MeshInstance3D.new()
			mi.mesh = shard_mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

			var yaw := (TAU / 6.0) * float(i) + randf_range(-0.35, 0.35)
			var elev := randf_range(-0.25, 0.75)
			var dir := Vector3(cos(yaw) * cos(elev), sin(elev), sin(yaw) * cos(elev)).normalized()
			var spd := randf_range(4.2, 7.6) * scale_mult
			if dir.length_squared() > 0.01:
				mi.look_at_from_position(Vector3.ZERO, dir, Vector3.UP)
			_sparks.append({
				"node": mi,
				"mat": mat,
				"vel": dir * spd,
			})

	func _process(delta: float) -> void:
		var dt := clampf(delta / maxf(Engine.time_scale, 0.04), 0.0, 0.05)
		_age += dt
		var t := clampf(_age / _life, 0.0, 1.0)
		var fade := 1.0 - t

		if _core != null:
			var core_s := lerpf(1.45, 0.12, pow(t, 0.65))
			_core.scale = Vector3.ONE * core_s
			_core_mat.albedo_color.a = fade * 0.95

		if _slash_mat != null:
			_slash_mat.albedo_color.a = fade * fade * 0.92
		for mi in _slashes:
			mi.scale = Vector3(lerpf(0.6, 1.65, t), lerpf(1.2, 0.15, t), lerpf(1.2, 0.15, t))

		for item in _sparks:
			var mi := item["node"] as MeshInstance3D
			var mat := item["mat"] as StandardMaterial3D
			var vel: Vector3 = item["vel"]
			vel.y -= 11.0 * dt
			item["vel"] = vel
			mi.position += vel * dt
			mi.scale = Vector3(fade, fade, maxf(fade * 1.15, 0.15))
			mat.albedo_color.a = fade

		if _age >= _life:
			queue_free()


class _LandingDustBurst:
	extends Node3D

	var strength: float = 1.0
	var _age: float = 0.0
	var _life: float = 0.34
	var _puffs: Array[Dictionary] = []

	func _ready() -> void:
		var sm := SphereMesh.new()
		sm.radius = 0.16 * strength
		sm.height = 0.24 * strength
		sm.radial_segments = 7
		sm.rings = 4
		for i in 6:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0.86, 0.82, 0.74, 0.52)

			var mi := MeshInstance3D.new()
			mi.mesh = sm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ang := (TAU / 6.0) * float(i) + randf_range(-0.22, 0.22)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			mi.position = dir * 0.26 + Vector3(0.0, 0.08, 0.0)
			add_child(mi)
			_puffs.append({
				"node": mi,
				"mat": mat,
				"vel": dir * randf_range(1.6, 2.5) * strength + Vector3(0.0, randf_range(0.45, 0.9), 0.0),
			})

	func _process(delta: float) -> void:
		_age += delta
		var t := clampf(_age / _life, 0.0, 1.0)
		var fade := 1.0 - t
		for item in _puffs:
			var mi := item["node"] as MeshInstance3D
			var mat := item["mat"] as StandardMaterial3D
			var vel: Vector3 = item["vel"]
			mi.position += vel * delta
			item["vel"] = vel * maxf(1.0 - 4.2 * delta, 0.0)
			mi.scale = Vector3.ONE * lerpf(0.75, 1.65, t)
			mat.albedo_color.a = 0.52 * fade * fade
		if _age >= _life:
			queue_free()


class _HealSparkleBurst:
	extends Node3D

	var _age: float = 0.0
	var _life: float = 0.55
	var _dots: Array[Dictionary] = []

	func _ready() -> void:
		var sm := SphereMesh.new()
		sm.radius = 0.075
		sm.height = 0.15
		sm.radial_segments = 6
		sm.rings = 3
		for i in 6:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.albedo_color = Color(0.45, 1.0, 0.62, 0.92)
			mat.emission_enabled = true
			mat.emission = Color(0.55, 1.0, 0.68)
			mat.emission_energy_multiplier = 2.0

			var mi := MeshInstance3D.new()
			mi.mesh = sm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ang := (TAU / 6.0) * float(i)
			mi.position = Vector3(cos(ang) * 0.48, randf_range(-0.2, 0.25), sin(ang) * 0.48)
			add_child(mi)
			_dots.append({
				"node": mi,
				"mat": mat,
				"ang": ang,
				"speed_y": randf_range(1.6, 2.5),
			})

	func _process(delta: float) -> void:
		_age += delta
		var t := clampf(_age / _life, 0.0, 1.0)
		var fade := 1.0 - t
		for item in _dots:
			var mi := item["node"] as MeshInstance3D
			var mat := item["mat"] as StandardMaterial3D
			var ang: float = float(item["ang"]) + delta * 3.5
			item["ang"] = ang
			var r := lerpf(0.48, 0.28, t)
			mi.position = Vector3(cos(ang) * r, mi.position.y + float(item["speed_y"]) * delta, sin(ang) * r)
			mi.scale = Vector3.ONE * lerpf(1.1, 0.2, t)
			mat.albedo_color.a = fade * 0.92
		if _age >= _life:
			queue_free()


## Nháy trắng quái: phủ material trắng lên mọi MeshInstance3D của quái, mờ dần rồi trả lại overlay cũ
class _EnemyWhiteFlash:
	extends Node

	const SKIP_KEYWORDS := ["ring", "hpbar", "healthbar", "warn", "alert", "lane", "shadow", "indicator", "marker"]

	var _life: float = 0.12
	var _age: float = 0.0
	var _entries: Array[Dictionary] = []
	var _mats: Array[StandardMaterial3D] = []

	func setup(root: Node3D, duration: float) -> bool:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_life = maxf(duration, 0.03)
		var base := StandardMaterial3D.new()
		base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		base.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		base.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
		base.render_priority = 2
		_mats.append(base)
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if _entries.size() >= 40:
				break
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
				continue
			if _should_skip(root, mi):
				continue
			var orig: Material = mi.material_overlay
			var m := base
			if orig != null:
				m = base.duplicate() as StandardMaterial3D
				m.next_pass = orig
				_mats.append(m)
			mi.material_overlay = m
			_entries.append({"mi": mi, "orig": orig, "mat": m})
		return not _entries.is_empty()

	func restart(duration: float) -> void:
		_age = 0.0
		_life = maxf(duration, 0.03)

	func _should_skip(root: Node, mi: Node) -> bool:
		# Hiệu ứng gắn vào quái nhưng không thuộc thân (sương Nấm Hồi, dây nối, khiên, vòng hồi máu – 12/2026): node
		# `top_level` hoặc thuộc group "no_hit_flash" (tính cả node cha tới gốc quái) → không phủ trắng
		var n := mi
		while n != null and n != root:
			if n.is_in_group("no_hit_flash") or (n is Node3D and (n as Node3D).top_level):
				return true
			n = n.get_parent()
		var path := String(root.get_path_to(mi)).to_lower()
		for kw in SKIP_KEYWORDS:
			if path.contains(kw):
				return true
		return false

	func _process(delta: float) -> void:
		var dt := clampf(delta / maxf(Engine.time_scale, 0.04), 0.0, 0.05)
		_age += dt
		var t := clampf(_age / _life, 0.0, 1.0)
		# Giữ trắng gắt ~35% đầu rồi mờ nhanh
		var a := 0.95 if t < 0.35 else 0.95 * pow(1.0 - (t - 0.35) / 0.65, 1.4)
		for m in _mats:
			m.albedo_color.a = a
		if _age >= _life:
			_restore()
			queue_free()

	func _exit_tree() -> void:
		_restore()

	func _restore() -> void:
		for e in _entries:
			var node = e["mi"]
			if not is_instance_valid(node):
				continue
			var mi := node as MeshInstance3D
			if mi.material_overlay == e["mat"]:
				mi.material_overlay = e["orig"]
		_entries.clear()


## Máu văng (giọt + vệt loang trên nền), vệt sáng lóe ra và vòng sáng lan rộng tại điểm trúng
class _EnemyHitImpact:
	extends Node3D

	var tint: Color = Color(1.0, 0.9, 0.5)
	var scale_mult: float = 1.0
	var hit_dir: Vector3 = Vector3.FORWARD
	var has_ground: bool = false
	var ground_y: float = 0.0

	const BLOOD_COLOR := Color(0.50, 0.08, 0.78, 0.95)
	const LIFE := 2.2
	const SPLAT_HOLD := 1.3
	const MAX_SPLATS := 8

	var _built: bool = false
	var _age: float = 0.0
	var _rings: Array[Dictionary] = []
	var _streaks: Array[Dictionary] = []
	var _drops: Array[Dictionary] = []
	var _splats: Array[Dictionary] = []
	var _mist: MeshInstance3D = null
	var _mist_mat: StandardMaterial3D = null
	var _right: Vector3 = Vector3.RIGHT
	var _up: Vector3 = Vector3.UP
	var _view: Vector3 = Vector3.BACK

	static func _make_mat(col: Color, additive: bool) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = col
		return m

	func _add_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		return mi

	func build() -> void:
		# Hệ trục hướng về camera để vòng sáng & vệt sáng luôn nằm trên mặt phẳng màn hình
		var cam: Camera3D = null
		if get_viewport() != null:
			cam = get_viewport().get_camera_3d()
		if cam != null:
			var to_cam := cam.global_position - global_position
			if to_cam.length_squared() > 0.001:
				_view = to_cam.normalized()
		else:
			_view = Vector3(0.0, 0.7, 0.7).normalized()
		_right = _view.cross(Vector3.UP)
		if _right.length_squared() < 0.0001:
			_right = Vector3.RIGHT
		_right = _right.normalized()
		_up = _right.cross(_view).normalized()

		_build_rings()
		_build_streaks()
		_build_blood()
		_built = true

	func _build_rings() -> void:
		var ring_basis := Basis(_right, _view, _up)
		var specs := [
			{"col": Color(1.0, 1.0, 1.0, 0.95), "delay": 0.0, "life": 0.24, "end": 3.0},
			{"col": Color(tint.r, tint.g, tint.b, 0.85), "delay": 0.035, "life": 0.32, "end": 4.0},
		]
		for spec in specs:
			var tm := TorusMesh.new()
			tm.inner_radius = 0.40
			tm.outer_radius = 0.47
			tm.rings = 32
			tm.ring_segments = 4
			var mat := _make_mat(spec["col"], true)
			var mi := _add_mesh(tm, mat)
			mi.basis = ring_basis
			mi.scale = Vector3.ONE * 0.01
			_rings.append({
				"node": mi, "mat": mat, "a": float(spec["col"].a),
				"delay": float(spec["delay"]), "life": float(spec["life"]), "end": float(spec["end"]) * scale_mult,
			})

	func _build_streaks() -> void:
		var count := 12 if scale_mult >= 1.2 else 9
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.032, 0.032, 1.0)
		# Hướng tia ưu tiên lệch theo hướng đòn đánh (chiếu lên mặt phẳng màn hình)
		var bias := Vector2(hit_dir.dot(_right), hit_dir.dot(_up))
		var bias_ang := atan2(bias.y, bias.x) if bias.length_squared() > 0.0001 else 0.0
		for i in count:
			var ang := (TAU / float(count)) * float(i) + randf_range(-0.25, 0.25)
			if i % 3 == 0:
				ang = bias_ang + randf_range(-0.6, 0.6)
			var d := (_right * cos(ang) + _up * sin(ang) + _view * randf_range(-0.15, 0.25)).normalized()
			var x := d.cross(_view)
			if x.length_squared() < 0.0001:
				x = d.cross(Vector3.UP)
			x = x.normalized()
			var y := d.cross(x).normalized()
			var col := Color(1.0, 1.0, 1.0, 0.95) if i % 2 == 0 else Color(tint.r, tint.g, tint.b, 0.95)
			var mat := _make_mat(col, true)
			var mi := _add_mesh(mesh, mat)
			mi.transform = Transform3D(Basis(x, y, d), d * 0.12 * scale_mult)
			mi.scale = Vector3(1.0, 1.0, 0.01)
			_streaks.append({
				"node": mi, "mat": mat, "dir": d,
				"speed": randf_range(15.0, 23.0) * scale_mult,
				"len": randf_range(0.8, 1.5) * scale_mult,
				"thick": randf_range(0.8, 1.5) * scale_mult,
				"life": randf_range(0.28, 0.40),
			})

	func _build_blood() -> void:
		# Sương máu bung nhanh tại điểm trúng
		var ms := SphereMesh.new()
		ms.radius = 0.2 * scale_mult
		ms.height = 0.4 * scale_mult
		ms.radial_segments = 10
		ms.rings = 5
		_mist_mat = _make_mat(Color(0.62, 0.18, 0.92, 0.55), false)
		_mist = _add_mesh(ms, _mist_mat)
		_mist.position = hit_dir * 0.12

		var count := 14 if scale_mult >= 1.2 else 10
		var side := hit_dir.cross(Vector3.UP).normalized()
		for i in count:
			var sm := SphereMesh.new()
			var r := randf_range(0.03, 0.06) * scale_mult
			sm.radius = r
			sm.height = r * 2.0
			sm.radial_segments = 6
			sm.rings = 3
			var mat := _make_mat(BLOOD_COLOR, false)
			var mi := _add_mesh(sm, mat)
			mi.position = hit_dir * 0.1 + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), randf_range(-0.08, 0.08))
			var vel := hit_dir * randf_range(5.5, 9.5) + side * randf_range(-2.8, 2.8) + Vector3(0.0, randf_range(1.8, 3.8), 0.0)
			_drops.append({"node": mi, "mat": mat, "vel": vel * clampf(scale_mult, 0.7, 1.3), "r": r, "alive": true})

		# Một vệt máu loang ngay dưới quái, hơi lệch theo hướng đòn
		if has_ground:
			_add_splat(global_position + hit_dir * randf_range(0.25, 0.5), randf_range(0.16, 0.24) * scale_mult)

	func _add_splat(world_pos: Vector3, radius: float) -> void:
		if not has_ground or _splats.size() >= MAX_SPLATS:
			return
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.01
		cm.radial_segments = 10
		cm.rings = 1
		var mat := _make_mat(Color(0.36, 0.05, 0.58, 0.85), false)
		mat.render_priority = 1
		var mi := _add_mesh(cm, mat)
		mi.global_position = Vector3(world_pos.x, ground_y + 0.012, world_pos.z)
		mi.rotation.y = randf() * TAU
		var sx := randf_range(0.8, 1.35)
		mi.scale = Vector3(sx * 0.4, 1.0, (2.0 - sx) * 0.4)
		_splats.append({"node": mi, "mat": mat, "born": _age, "sx": sx})

	func _process(delta: float) -> void:
		if not _built:
			return
		var udt := clampf(delta / maxf(Engine.time_scale, 0.04), 0.0, 0.05)
		var sdt := minf(delta, 0.05)
		_age += udt

		# Vòng sáng lan rộng
		for ring in _rings:
			var rt := clampf((_age - float(ring["delay"])) / float(ring["life"]), 0.0, 1.0)
			var rmi := ring["node"] as MeshInstance3D
			var rmat := ring["mat"] as StandardMaterial3D
			if _age < float(ring["delay"]):
				rmi.visible = false
				continue
			rmi.visible = rt < 1.0
			var grow := 1.0 - pow(1.0 - rt, 3.0)
			rmi.scale = Vector3.ONE * lerpf(0.2, float(ring["end"]), grow)
			rmat.albedo_color.a = float(ring["a"]) * (1.0 - rt) * (1.0 - rt)

		# Vệt sáng lóe ra
		for st in _streaks:
			var smi := st["node"] as MeshInstance3D
			if not smi.visible:
				continue
			var stt := clampf(_age / float(st["life"]), 0.0, 1.0)
			var sd: Vector3 = st["dir"]
			# Bay nhanh, giảm tốc nhẹ; giữ sáng phần lớn quãng đường rồi mới tắt
			smi.position += sd * float(st["speed"]) * (1.0 - 0.7 * stt) * udt
			var l := float(st["len"]) * clampf(stt / 0.15, 0.0, 1.0) * (1.0 - 0.6 * stt)
			var th := float(st["thick"]) * (1.0 - pow(stt, 2.0))
			smi.scale = Vector3(maxf(th, 0.01), maxf(th, 0.01), maxf(l, 0.01))
			(st["mat"] as StandardMaterial3D).albedo_color.a = 0.95 * (1.0 - pow(stt, 3.0))
			if stt >= 1.0:
				smi.visible = false

		# Sương máu
		if _mist != null and _mist.visible:
			var mt := clampf(_age / 0.16, 0.0, 1.0)
			_mist.scale = Vector3.ONE * lerpf(0.5, 1.7, mt)
			_mist_mat.albedo_color.a = 0.55 * (1.0 - mt)
			if mt >= 1.0:
				_mist.visible = false

		# Giọt máu bay theo trọng lực (theo thời gian game → khựng cùng hitstop)
		for dr in _drops:
			if not bool(dr["alive"]):
				continue
			var dmi := dr["node"] as MeshInstance3D
			var v: Vector3 = dr["vel"]
			v.y -= 24.0 * sdt
			dr["vel"] = v
			dmi.position += v * sdt
			# Kéo dài giọt máu theo hướng bay → nhìn như tia máu bắn dứt khoát
			var spd := v.length()
			if spd > 0.5:
				var vn := v / spd
				var up_hint := Vector3.RIGHT if absf(vn.y) > 0.98 else Vector3.UP
				dmi.basis = Basis.looking_at(vn, up_hint)
				dmi.scale = Vector3(1.0, 1.0, clampf(1.0 + spd * 0.3, 1.0, 3.5))
			var gp := dmi.global_position
			if has_ground and gp.y <= ground_y + 0.03 and v.y < 0.0:
				_add_splat(gp, float(dr["r"]) * randf_range(1.8, 3.0))
				dr["alive"] = false
				dmi.visible = false
			elif _age > 0.9:
				dr["alive"] = false
				dmi.visible = false
			else:
				(dr["mat"] as StandardMaterial3D).albedo_color.a = BLOOD_COLOR.a * clampf((0.9 - _age) / 0.3, 0.0, 1.0)

		# Vệt máu loang: loang nhẹ ra rồi mờ dần
		for sp in _splats:
			var pmi := sp["node"] as MeshInstance3D
			var sa := _age - float(sp["born"])
			var spread := lerpf(0.4, 1.0, clampf(sa / 0.08, 0.0, 1.0))
			var sx := float(sp["sx"])
			pmi.scale = Vector3(sx * spread, 1.0, (2.0 - sx) * spread)
			var fade := 1.0 - clampf((_age - SPLAT_HOLD) / (LIFE - SPLAT_HOLD), 0.0, 1.0)
			(sp["mat"] as StandardMaterial3D).albedo_color.a = 0.85 * fade

		if _age >= LIFE:
			queue_free()


## Đòn kết liễu: trượt quái lùi ra sau (cộng dồn vị trí nên không phá chuyển động chết của quái)
## và vẽ vệt máu tím trên đất kiểu "blood splatter": vệt kéo lê nhọn đuôi theo đường trượt,
## chùm tia nhọn bắn hình quạt về phía trước, giọt hình giọt nước văng rải rác và vũng máu chỗ quái dừng.
class _EnemyKillKnockback:
	extends Node3D

	var target: Node3D = null
	var dir: Vector3 = Vector3.FORWARD
	var distance: float = 3.0
	var has_ground: bool = false
	var ground_y: float = 0.0

	const SLIDE_TIME := 0.42
	const SPLASH_TIME := 0.14
	const HOLD := 3.5
	const FADE := 1.5
	const COL_DARK := Color(0.24, 0.02, 0.40, 0.92)
	const COL_MID := Color(0.36, 0.05, 0.58, 0.90)
	const COL_LIGHT := Color(0.50, 0.12, 0.76, 0.85)

	var _age: float = 0.0
	var _slid: float = 0.0
	var _stopped: bool = false
	var _built: bool = false
	var _pool_added: bool = false
	var _spike_mesh: ArrayMesh = null
	var _dot_mesh: CylinderMesh = null
	var _drag: Array[Dictionary] = []
	var _splash: Array[Dictionary] = []
	var _marks: Array[Dictionary] = []

	## Mesh "gai máu" phẳng nằm trên mặt XZ, dài 1 theo +Z, rộng 1: đầu tròn ở gốc, thon nhọn dần tới mũi.
	## Co giãn bằng scale.x (độ rộng) và scale.z (độ dài).
	static func _build_spike_mesh() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		# Đầu tròn (nửa hình elip phía -Z, nối liền thân ở z = 0)
		var head_seg := 8
		for i in head_seg:
			var a0 := PI + PI * float(i) / float(head_seg)
			var a1 := PI + PI * float(i + 1) / float(head_seg)
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(Vector3(cos(a1) * 0.5, 0.0, sin(a1) * 0.25))
			st.add_vertex(Vector3(cos(a0) * 0.5, 0.0, sin(a0) * 0.25))
		# Thân thon nhọn (cong lõm như vệt máu bắn)
		var seg := 10
		for i in seg:
			var s0 := float(i) / float(seg)
			var s1 := float(i + 1) / float(seg)
			var w0 := 0.5 * pow(1.0 - s0, 1.7)
			var w1 := 0.5 * pow(1.0 - s1, 1.7)
			var l0 := Vector3(-w0, 0.0, s0)
			var r0 := Vector3(w0, 0.0, s0)
			var l1 := Vector3(-w1, 0.0, s1)
			var r1 := Vector3(w1, 0.0, s1)
			st.add_vertex(l0)
			st.add_vertex(r0)
			st.add_vertex(r1)
			st.add_vertex(l0)
			st.add_vertex(r1)
			st.add_vertex(l1)
		return st.commit()

	static func _blood_mat(col: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = col
		m.render_priority = 1
		return m

	func _add_mark(mesh: Mesh, col: Color, local_pos: Vector3, yaw: float, width: float, length: float) -> MeshInstance3D:
		var mat := _blood_mat(col)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = local_pos
		mi.rotation = Vector3(0.0, yaw, 0.0)
		mi.scale = Vector3(maxf(width, 0.001), 1.0, maxf(length, 0.001))
		_marks.append({"node": mi, "mat": mat, "a": col.a})
		return mi

	func build() -> void:
		top_level = true
		# Hệ trục vệt: +Z dọc theo hướng trượt, nằm phẳng trên mặt đất
		var x := Vector3.UP.cross(dir).normalized()
		basis = Basis(x, Vector3.UP, dir)
		if has_ground:
			_spike_mesh = _build_spike_mesh()
			_dot_mesh = CylinderMesh.new()
			_dot_mesh.top_radius = 0.5
			_dot_mesh.bottom_radius = 0.5
			_dot_mesh.height = 0.002
			_dot_mesh.radial_segments = 12
			_dot_mesh.rings = 1

			# Vệt kéo lê chính theo đường trượt (2 lớp: nền đậm rộng + lõi sáng mảnh lệch nhẹ)
			var drag_main := _add_mark(_spike_mesh, COL_DARK, Vector3(0.0, 0.012, 0.0), 0.0, 0.55, 0.01)
			_drag.append({"node": drag_main, "w": 0.55})
			var drag_core := _add_mark(_spike_mesh, COL_MID, Vector3(randf_range(-0.06, 0.06), 0.014, 0.0), randf_range(-0.03, 0.03), 0.26, 0.01)
			_drag.append({"node": drag_core, "w": 0.26})

			# Chùm tia nhọn bắn hình quạt về phía trước tại chỗ trúng đòn
			var spikes := randi_range(7, 10)
			for i in spikes:
				var yaw := randf_range(-0.75, 0.75)
				var w := randf_range(0.06, 0.2)
				var l := randf_range(0.7, 2.1) * (1.0 - absf(yaw) * 0.45)
				var col := COL_MID if i % 3 != 0 else COL_DARK
				var mi := _add_mark(_spike_mesh, col, Vector3(randf_range(-0.12, 0.12), 0.016 + 0.0005 * float(i), randf_range(0.0, 0.2)), yaw, w, 0.01)
				_splash.append({"node": mi, "len": l, "w": w, "delay": randf_range(0.0, 0.05)})

			# Giọt máu văng rải rác dạng giọt nước, nhọn đuôi chĩa về hướng bay
			var drops := randi_range(12, 18)
			for i in drops:
				var yaw := randf_range(-0.9, 0.9)
				var dist := randf_range(0.5, 2.8)
				var pos := Vector3(sin(yaw) * dist, 0.02, cos(yaw) * dist)
				var size := randf_range(0.035, 0.11) * (1.0 - dist * 0.15)
				var mi: MeshInstance3D
				if randf() < 0.65:
					mi = _add_mark(_spike_mesh, COL_LIGHT if i % 2 == 0 else COL_MID, pos, yaw + randf_range(-0.15, 0.15), size, size * randf_range(2.5, 5.0))
				else:
					mi = _add_mark(_dot_mesh, COL_MID, pos, randf() * TAU, size, size * randf_range(0.8, 1.3))
				mi.visible = false
				_splash.append({"node": mi, "len": mi.scale.z, "w": mi.scale.x, "delay": 0.03 + dist * 0.03, "drop": true})

			# Vũng loang ngay chỗ quái gục
			_add_mark(_dot_mesh, COL_DARK, Vector3(0.0, 0.013, 0.0), randf() * TAU, randf_range(0.5, 0.65), randf_range(0.4, 0.55))
		_built = true

	func _process(delta: float) -> void:
		if not _built:
			return
		# Thời gian game (đứng yên trong lúc hitstop rồi mới văng ra)
		var dt := minf(delta, 0.05)
		_age += dt

		# Trượt lùi (ease-out: văng mạnh lúc đầu rồi khựng lại)
		if not _stopped and _slid < distance:
			var t0 := clampf((_age - dt) / SLIDE_TIME, 0.0, 1.0)
			var t1 := clampf(_age / SLIDE_TIME, 0.0, 1.0)
			var e0 := 1.0 - pow(1.0 - t0, 3.0)
			var e1 := 1.0 - pow(1.0 - t1, 3.0)
			var step := distance * (e1 - e0)
			if step > 0.0 and target != null and is_instance_valid(target) and target.is_inside_tree():
				var motion := dir * step
				var blocked := false
				if target is PhysicsBody3D and (target as PhysicsBody3D).collision_mask != 0:
					blocked = (target as PhysicsBody3D).test_move(target.global_transform, motion)
				if blocked:
					_stopped = true
				else:
					target.global_position += motion
					var prev := _slid
					_slid += step
					# Đốm nhỏ văng hai bên đường trượt
					if has_ground and int(prev / 0.35) != int(_slid / 0.35):
						var side := randf_range(-0.35, 0.35)
						var sz := randf_range(0.04, 0.09)
						_add_mark(_spike_mesh, COL_MID, Vector3(side, 0.018, _slid), side * 0.6, sz, sz * randf_range(2.0, 3.5))
			elif step > 0.0:
				_stopped = true
			if t1 >= 1.0:
				_stopped = true

		if has_ground:
			# Vệt kéo lê dài theo quãng đã trượt
			for d in _drag:
				var dm := d["node"] as MeshInstance3D
				dm.scale = Vector3(float(d["w"]), 1.0, maxf(_slid, 0.01))
			# Vũng máu nhỏ chỗ quái dừng lại
			if _stopped and not _pool_added and _slid > 0.2:
				_pool_added = true
				_add_mark(_dot_mesh, COL_DARK, Vector3(0.0, 0.015, _slid), randf() * TAU, randf_range(0.32, 0.45), randf_range(0.25, 0.35))
			# Tia quạt bắn ra nhanh, giọt nước bật hiện theo khoảng cách
			for sp in _splash:
				var smi := sp["node"] as MeshInstance3D
				var k := clampf((_age - float(sp["delay"])) / SPLASH_TIME, 0.0, 1.0)
				if sp.has("drop"):
					smi.visible = k > 0.0
					continue
				var grow := 1.0 - pow(1.0 - k, 3.0)
				smi.scale = Vector3(float(sp["w"]), 1.0, maxf(float(sp["len"]) * grow, 0.001))

		if _age > HOLD:
			var f := 1.0 - clampf((_age - HOLD) / FADE, 0.0, 1.0)
			for m in _marks:
				(m["mat"] as StandardMaterial3D).albedo_color.a = float(m["a"]) * f
			if f <= 0.0:
				queue_free()
		elif not has_ground and _stopped:
			queue_free()
