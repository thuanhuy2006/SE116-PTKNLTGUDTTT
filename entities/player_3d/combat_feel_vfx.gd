class_name CombatFeelVfx
extends Node

## Hệ thống VFX cảm giác chiến đấu & hiệu ứng màn hình gắn kèm trên Foxy3D:
## 1. Hitstop (khựng khung hình ngắn) khi nhân vật trúng đòn hoặc đánh trúng quái/boss + rung nhẹ model.
## 2. Màn hình phủ tơ nhện trắng + làm mờ rìa khi bị Nhện rừng phun tơ trúng.
## 3. Viền màn hình đỏ nhấp nháy theo nhịp tim khi máu thấp (<= 35% HP).
## 4. Nháy đỏ viền màn hình khi vừa mất máu, sương độc khi đứng trong vũng độc, ánh xanh khi hồi máu.
## 5. Tia lửa va chạm 3D theo màu vũ khí (Hit Sparks), hạt hồi máu 3D và bụi tiếp đất 3D.

const OVERLAY_SHADER := preload("res://assets/shaders/screen_vfx_overlay.gdshader")

## Ngưỡng tỉ lệ máu bắt đầu hiện viền đỏ cảnh báo (0.35 = còn <= 35% HP)
@export_range(0.1, 0.6, 0.05) var low_hp_threshold: float = 0.35
## Bật/tắt toàn bộ hiệu ứng màn hình
@export var enable_screen_effects: bool = true
## Bật/tắt hiệu ứng khựng khung hình (hitstop)
@export var enable_hitstop: bool = true
## Thời gian nghỉ tối thiểu giữa hai lần hitstop khi đánh trúng nhiều quái liên tiếp (giây thực)
@export var outgoing_hitstop_cooldown: float = 0.12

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
	if not _is_enemy_node(entity):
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
		dur = 0.072 if is_heavy_skill else 0.058
		ts = 0.06
		shake_amp = 0.10 if is_heavy_skill else 0.075
	elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
		# Đạn bắn liên thanh thường không làm khựng khung hình để giữ nhịp mượt; chỉ khựng với đạn nổ / Kameha
		if is_heavy_skill or foxy.is_gun_enhanced:
			dur = 0.048
			ts = 0.09
			shake_amp = 0.06
	else:
		# Kiếm & Quạt
		if is_heavy_skill or is_finisher:
			dur = 0.056
			ts = 0.08
			shake_amp = 0.075
		else:
			dur = 0.040
			ts = 0.10
			shake_amp = 0.045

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
