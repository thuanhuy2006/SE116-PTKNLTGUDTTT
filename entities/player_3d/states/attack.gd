extends Foxy3DState

## Chuỗi chém 3 đòn (kiếm: Attack_sword1 → 2 → 3; búa: Attack_hammer1 → 2 → 1).
## Mỗi đòn có bảng thời gian riêng (tỉ lệ độ dài clip, đo từ chuyển động tay cầm vũ khí trong Foxy.glb):
##   x = phát TỪ mốc này (bỏ đoạn đứng yên đầu clip), y–z = vùng gây sát thương (đúng lúc vũ khí quét),
##   w = từ mốc này được nối sang đòn kế (nếu đã bấm), không phải chờ hết clip.
## - Bấm "attack" LÚC NÀO trong đòn cũng được ghi nhận (đệm phím), tới mốc nối thì sang đòn kế ngay.
## - Lướt tới đầu đòn giữ đà đang chạy rồi giảm dần; trong lúc chém vẫn đi / đổi hướng được `move_control` tốc độ.
## - Ngắt chiêu: LƯỚT ngắt được mọi lúc; NHẢY ngắt được mọi lúc trừ lúc vũ khí đang quét (bấm lúc đó thì nhảy ngay
##   khi quét xong; Búa thì đập xong mới nhảy). Búa trước 23/12/2026 phải đập xong mới lướt được: bấm chém dồn thì chờ tới
##   1,2 s, không né nổi đòn rồng báo 0,9 s – nay lướt ngay, đổi lại nhát chưa chạm thì mất. Ngắt xong chém lại → combo về đòn 1.
## - Sau vùng sát thương: đi tiếp khi không bấm chém thì hủy đoạn thu vũ khí.

## Tên logic các đòn trong Foxy3DAnimator, theo thứ tự combo
@export var combo_clips: Array[StringName] = [&"attack_1", &"attack_2", &"attack_3"]
## Bảng thời gian theo đòn khi cầm KIẾM: (bắt đầu, sát thương từ, sát thương đến, nối được từ)
@export var sword_timings: Array[Vector4] = [
	Vector4(0.25, 0.55, 0.85, 0.85),
	Vector4(0.45, 0.62, 0.90, 0.90),
	Vector4(0.30, 0.68, 0.92, 1.00),
]
## Bảng thời gian theo đòn khi cầm BÚA (2 đòn: Attack_hammer1 quét vòng tròn → Attack_hammer2 đập búa xuống đất)
@export var hammer_timings: Array[Vector4] = [
	Vector4(0.10, 0.35, 0.85, 0.72),
	Vector4(0.08, 0.80, 0.98, 1.00),
]
## Bảng thời gian theo đòn khi cầm QUẠT (Attack_fan1 → Attack_fan2 bay 1 vòng → Attack_fan3)
@export var fan_timings: Array[Vector4] = [
	Vector4(0.15, 0.42, 0.90, 0.85),
	Vector4(0.15, 0.42, 0.94, 0.90),
	Vector4(0.10, 0.35, 0.88, 0.95),
]
## Bảng thời gian theo đòn khi cầm SÚNG (Attack_gun1 bắn 1 viên tại F42 r=0.70 → Attack_gun2 bắn 1 viên tại F43 r=0.717 → Attack_gun3 bắn 3 viên tại F20/F30/F39)
@export var gun_timings: Array[Vector4] = [
	Vector4(0.28, 0.70, 0.84, 0.82),
	Vector4(0.20, 0.717, 0.86, 0.84),
	Vector4(0.08, 0.333, 0.75, 0.95),
]
## Mốc tỉ lệ 3 lần súng giật lên bắn đạn trong `Attack_gun3` (F20 = 0.333, F30 = 0.500, F39 = 0.650)
@export var gun_atk3_shot_ratios: Array[float] = [0.333, 0.500, 0.650]
@export_group("Tốc độ từng đòn đánh (Attack Speeds)")
## Tốc độ phát animation KIẾM: Đòn 1, Đòn 2, Đòn 3
@export var sword_atk1_speed: float = 5.0
@export var sword_atk2_speed: float = 5.0
@export var sword_atk3_speed: float = 5.0
## Tốc độ phát animation QUẠT: Đòn 1, Đòn 2 (quạt bay 1 vòng), Đòn 3
@export var fan_atk1_speed: float = 5.0
@export var fan_atk2_speed: float = 3.5
@export var fan_atk3_speed: float = 4.5
## Tốc độ phát animation SÚNG: Đòn 1, Đòn 2, Đòn 3
@export var gun_atk1_speed: float = 3.2
@export var gun_atk2_speed: float = 3.2
@export var gun_atk3_speed: float = 2.6
## Tốc độ phát animation BÚA: Đòn 1, Đòn 2
@export var hammer_atk1_speed: float = 1.8
@export var hammer_atk2_speed: float = 2.4
@export_group("Làn Gió Đòn 3 Quạt (Attack_fan3 Wind)")
## Quãng đường bay của làn gió trắng mờ ở đòn đánh thứ 3 của Quạt (m)
@export var fan_atk3_wind_distance: float = 5.2
## Lực cuốn/đẩy nhẹ của làn gió ở đòn thứ 3 của Quạt (nhẹ hơn nhiều so với Hold)
@export var fan_atk3_wind_push_speed: float = 6.5
## Tỉ lệ clip `Attack_fan3` khi quạt vung ra trước để thổi làn gió trắng mờ
@export_range(0.2, 0.9, 0.02) var fan_atk3_wind_ratio: float = 0.56
@export_group("Phạm Vi Tròn & Đẩy Lùi Của Búa (Attack_hammer1 & 2)")
## [Attack_hammer1] Độ lệch tâm vòng tròn về phía trước mặt Foxy (m)
@export var hammer_atk1_forward_offset: float = 0.65
## [Attack_hammer1] Bán kính collider hình tròn bao quanh / trước mặt Foxy (m)
@export var hammer_atk1_radius: float = 2.25
## [Attack_hammer1] Lực đẩy lùi nhẹ (m/s)
@export var hammer_atk1_push_force: float = 7.5
## [Attack_hammer2] Độ lệch tâm điểm búa đập xuống đất về phía trước mặt Foxy (m)
@export var hammer_atk2_forward_offset: float = 1.15
## [Attack_hammer2] Bán kính hình tròn gây sát thương khi búa đập xuống đất (m)
@export var hammer_atk2_radius: float = 2.45
## [Attack_hammer2] Lực đẩy lùi nhẹ khi búa đập xuống (m/s)
@export var hammer_atk2_push_force: float = 8.5
@export_group("")
## Tốc độ phát clip mặc định (giữ tương thích)
@export var animation_speed: float = 5.0
## Tốc độ phát clip mặc định khi cầm BÚA (giữ tương thích)
@export var hammer_animation_speed: float = 1.8
## Ngưỡng giữ chuột trái (giây) ở đòn 1 để chuyển sang tụ lực (Hold)
@export var mouse_hold_threshold: float = 0.14
## Thời gian trộn giữa hai đòn (giây)
@export var chain_blend: float = 0.05
## Lướt tới đầu đòn (m/s): lấy max(lunge_speed, tốc độ đang chạy × carry_momentum), giảm về 0 trong lunge_time
@export var lunge_speed: float = 4.0
@export var lunge_time: float = 0.2
@export_range(0.0, 1.0, 0.05) var carry_momentum: float = 0.7
## Tỉ lệ tốc độ chạy còn điều khiển được trong lúc chém
@export_range(0.0, 1.0, 0.05) var move_control: float = 0.35
## Trước mốc sát thương còn được xoay người theo hướng bấm (chỉnh hướng chém)
@export var aim_turn: bool = true

var combo_index: int = 0
var _elapsed: float = 0.0
var _duration: float = 0.4
var _timing := Vector4(0.0, 0.35, 0.85, 1.0)
var _clip_len: float = 2.5
var _speed: float = 5.0
var _queued: bool = false
var _struck: bool = false
var _fan3_wind_spawned: bool = false
var last_fan3_wind_wave: Node3D = null
var gun_shots_fired_in_swing: int = 0
var total_gun_shots_in_combo: int = 0
var gun_shot_ratios_fired: Array[float] = []
var last_gun_bullet: Node3D = null
var _lunge0: float = 0.0
var _held_from_start: bool = false

var _jump_queued := false
## Mục tiêu soft-lock của đòn hiện tại (chọn ở đòn 1, giữ suốt combo)
var _target: Node3D = null
## Hướng tấn công đã khóa ở đòn 1 (các đòn tiếp theo trong combo giữ nguyên hướng / bám mục tiêu này)
var _locked_dir: Vector3 = Vector3.BACK
var _pull_left := 0.0
var _pull_speed := 0.0
var _dash_queued := false
var _anim_pos_elapsed := 0.0
var _gun_cooldown_timer := 0.0
var _gun_reload_timer := 0.0
var _gun_tap_timer := 0.0
var _gun_touch_wait := 0.0
var _run_gun_prev_u := 0.0
var _run_gun_shots_in_cycle := 0
const RUN_GUN_SHOT_RATIOS: Array[float] = [0.06, 0.19, 0.32, 0.45, 0.58, 0.71, 0.84, 0.96]
@export var gun_run_shoot_speed: float = 2.4


func _enter() -> void:
	_target = null
	_jump_queued = false
	_dash_queued = false
	combo_index = 0
	total_gun_shots_in_combo = 0
	gun_shots_fired_in_swing = 0
	gun_shot_ratios_fired.clear()
	_gun_cooldown_timer = 0.0
	_gun_reload_timer = 0.0
	_gun_tap_timer = 0.0
	foxy._pending_hold_time = 0.0
	_held_from_start = foxy.is_attack_held()
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		_enter_gun_attack()
		return
	_start_swing(true)


func _exit() -> void:
	_target = null
	_jump_queued = false
	_dash_queued = false
	foxy.is_reloading_gun = false
	if foxy.animator != null and foxy.animator.anim_player != null:
		foxy.animator.anim_player.speed_scale = 1.0
	foxy.set_sword_active(false)
	foxy.set_weapon_trail_active(false)
	_queued = false


func _current_anim_speed() -> float:
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		match combo_index:
			0: return hammer_atk1_speed
			1: return hammer_atk2_speed
			_: return hammer_animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		match combo_index:
			0: return fan_atk1_speed
			1: return fan_atk2_speed
			2: return fan_atk3_speed
			_: return animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
		match combo_index:
			0: return gun_atk1_speed
			1: return gun_atk2_speed
			2: return gun_atk3_speed
			_: return animation_speed
	else:
		match combo_index:
			0: return sword_atk1_speed
			1: return sword_atk2_speed
			2: return sword_atk3_speed
			_: return animation_speed


func _combo_table() -> Array[Vector4]:
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		return hammer_timings
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		return fan_timings
	elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
		return gun_timings
	return sword_timings


func _max_combo_count() -> int:
	return mini(combo_clips.size(), _combo_table().size())


func _timing_for(i: int) -> Vector4:
	var table := _combo_table()
	if i < table.size():
		return table[i]
	return Vector4(0.0, 0.35, 0.85, 1.0)


func _is_locked_target_alive() -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	if not _target.is_inside_tree() or not _target.is_visible_in_tree():
		return false
	if _target.has_method("is_dead") and bool(_target.call("is_dead")):
		return false
	if _target.is_in_group("squirrel") and _target.has_method("is_hittable") and not bool(_target.call("is_hittable")):
		return false
	return true


func _dir_to_target(t_node: Node3D) -> Vector3:
	var p := t_node.global_position if foxy.current_weapon == Foxy3D.WEAPON_GUN else foxy.melee_target_point(t_node)
	var v := p - obj.global_position
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else _locked_dir


func _start_swing(first: bool) -> void:
	_elapsed = 0.0
	_queued = false
	_struck = false
	_fan3_wind_spawned = false
	gun_shots_fired_in_swing = 0
	var is_finisher := (combo_index >= _max_combo_count() - 1) and (foxy.current_weapon != Foxy3D.WEAPON_GUN)
	foxy.begin_normal_attack_swing(is_finisher)
	foxy.set_sword_active(false)
	foxy.set_weapon_trail_active(false, true)
	foxy.clear_fan_sweep_hits()
	foxy.clear_hammer_swing_hits()
	var dir := foxy.get_move_direction()
	if first:
		# Đòn 1 xác định mục tiêu & khóa hướng tấn công cho cả chuỗi combo (kiểu Genshin / ZZZ)
		if foxy.current_weapon == Foxy3D.WEAPON_GUN:
			_target = foxy.aim_at_nearest_enemy()
			if _is_locked_target_alive():
				_locked_dir = _dir_to_target(_target)
			else:
				_target = null
				_locked_dir = dir.normalized() if dir != Vector3.ZERO else foxy.forward().normalized()
				foxy.face_direction(_locked_dir, true)
		else:
			_target = foxy.find_melee_target(dir.normalized() if dir != Vector3.ZERO else Vector3.ZERO, null)
			# Vật tương tác (dây leo, bụi gai… có thể dài): hướng đang nhìn / đang bấm đã chém trúng thì giữ nguyên hướng đó
			if _target != null and not foxy.is_melee_creature(_target):
				var look := dir if dir != Vector3.ZERO else foxy.forward()
				if foxy.strike_would_hit(_target, look):
					_target = null
					_locked_dir = look.normalized() if look.length_squared() > 0.0001 else foxy.forward().normalized()
					foxy.face_direction(_locked_dir, true)
			if _target != null:
				_locked_dir = _dir_to_target(_target)
				foxy.face_direction(_locked_dir, true)
			elif dir != Vector3.ZERO:
				_locked_dir = dir.normalized()
				foxy.face_direction(_locked_dir, true)
			else:
				_locked_dir = foxy.forward().normalized()
	else:
		# Đòn 2, 3: tiếp tục đánh theo mục tiêu đã khóa (nếu còn sống) hoặc giữ nguyên hướng đã khóa từ đòn 1
		if _is_locked_target_alive():
			_locked_dir = _dir_to_target(_target)
			foxy.face_direction(_locked_dir, foxy.current_weapon == Foxy3D.WEAPON_GUN)
		else:
			_target = null
			foxy.face_direction(_locked_dir, true)
	_pull_left = 0.0
	_pull_speed = 0.0
	var clip: StringName = combo_clips[combo_index]
	_timing = _timing_for(combo_index)
	_clip_len = foxy.animator.get_length(clip)
	_speed = _current_anim_speed() * foxy.get_attack_speed_mult()
	_anim_pos_elapsed = 0.0
	var ap := foxy.animator.anim_player
	if ap != null:
		ap.speed_scale = _hammer2_speed_multiplier(_timing.x) if _is_hammer_atk2() else 1.0
	foxy.animator.play_from(clip, _timing.x, 0.06 if first else chain_blend, _speed)
	_duration = (1.0 - _timing.x) * _clip_len / maxf(_speed, 0.01)
	# Giữ đà đang chạy cho cú lướt theo hướng đã khóa (Súng đứng bắn nên lướt nhẹ hơn)
	var run_speed := Vector2(obj.velocity.x, obj.velocity.z).length()
	var base_lunge := lunge_speed * (0.25 if foxy.current_weapon == Foxy3D.WEAPON_GUN else 1.0)
	_lunge0 = maxf(base_lunge, run_speed * carry_momentum)
	# Hút nhẹ về phía mục tiêu đã khóa: đi nốt khoảng trống (tối đa melee_pull_max) trước lúc vũ khí quét;
	# đã sát mục tiêu thì bỏ cú lướt tới để không đẩy / xuyên qua quái
	if foxy.current_weapon != Foxy3D.WEAPON_GUN and _is_locked_target_alive():
		var to := foxy.melee_target_point(_target) - obj.global_position
		to.y = 0.0
		foxy.face_direction(to, true)
		# Chỉ hút về phía quái; vật tương tác thì chỉ quay mặt
		var gap := to.length() - foxy.melee_stop_distance(_target) if foxy.is_melee_creature(_target) else 0.0
		var t_hit := maxf((_timing.y - _timing.x) * _clip_len / maxf(_speed, 0.01), 0.08)
		if gap > 0.0:
			_pull_left = minf(gap, foxy.melee_pull_max)
			_pull_speed = clampf(_pull_left / t_hit, 12.0, foxy.melee_pull_max_speed)
		_lunge0 = 0.0


func _is_hammer_atk2() -> bool:
	return foxy.current_weapon == Foxy3D.WEAPON_HAMMER and combo_index == 1


## Đường cong tốc độ mượt cho Attack_hammer2:
## nâng búa nhanh mượt (t < 0.72), rút gọn độ khựng trên đỉnh, vung đập dứt khoát (0.72..0.90) và giữ đầm lúc chạm đất
func _hammer2_speed_multiplier(t_ratio: float) -> float:
	if t_ratio < 0.35:
		return lerpf(1.12, 1.38, smoothstep(0.08, 0.35, t_ratio))
	elif t_ratio < 0.74:
		return lerpf(1.38, 1.48, smoothstep(0.35, 0.74, t_ratio))
	elif t_ratio < 0.90:
		return lerpf(1.48, 1.56, smoothstep(0.74, 0.86, t_ratio))
	return lerpf(1.56, 0.88, smoothstep(0.90, 0.98, t_ratio))


## Tỉ lệ clip hiện tại (0..1)
func _t() -> float:
	if _is_hammer_atk2():
		return clampf(_timing.x + _anim_pos_elapsed / maxf(_clip_len, 0.01), 0.0, 1.0)
	return _timing.x + _elapsed * _speed / maxf(_clip_len, 0.01)


func _fire_locked_gun_shot(t: float) -> void:
	gun_shots_fired_in_swing += 1
	total_gun_shots_in_combo += 1
	gun_shot_ratios_fired.append(t)
	if _is_locked_target_alive():
		_locked_dir = _dir_to_target(_target)
	foxy.face_direction(_locked_dir, true)
	last_gun_bullet = foxy.spawn_gun_bullet(_locked_dir)


func _resolve_gun_aim_dir(move_dir: Vector3) -> Vector3:
	var mouse_dir := foxy.get_mouse_aim_direction()
	if mouse_dir != Vector3.ZERO:
		_target = null
		return mouse_dir
	# cảm ứng: kéo nút chém = chọn hướng bắn (thắng tự nhắm và hướng joystick)
	var touch_dir := foxy.get_touch_aim_direction()
	if touch_dir != Vector3.ZERO:
		_target = foxy.find_gun_assist_target(touch_dir)
		return _dir_to_target(_target) if _is_locked_target_alive() else touch_dir
	_target = foxy.aim_at_nearest_enemy()
	if _is_locked_target_alive():
		return _dir_to_target(_target)
	if move_dir != Vector3.ZERO:
		return move_dir.normalized()
	return foxy.forward().normalized()


func _enter_gun_attack() -> void:
	foxy.set_sword_active(false)
	foxy.set_weapon_trail_active(false, true)
	_run_gun_prev_u = 0.0
	_run_gun_shots_in_cycle = 0
	# cảm ứng: ngón vừa chạm chưa kịp kéo – chờ một nhịp, không thì viên đầu (đại bác tốn Nội tại) bay sai hướng
	_gun_touch_wait = 0.0
	if foxy.touch_mode and foxy.touch_attack_held and not foxy.gun_mouse_aim_enabled and foxy.touch_aim == Vector2.ZERO:
		_gun_touch_wait = foxy.gun_touch_aim_wait
	if _gun_touch_wait <= 0.0:
		_first_gun_shot()


func _first_gun_shot() -> void:
	var move_dir := foxy.get_move_direction()
	_locked_dir = _resolve_gun_aim_dir(move_dir)
	foxy.face_direction(_locked_dir, true)

	if foxy.gun_ammo <= 0:
		_start_gun_reload()
		return

	if move_dir != Vector3.ZERO:
		foxy.animator.play(&"gun_run_shoot", 0.08, gun_run_shoot_speed)
		_run_gun_shots_in_cycle = 1
		_fire_gun_bullet(true, false)
	else:
		_fire_gun_bullet(false, true)
	if foxy.gun_ammo <= 0:
		_start_gun_reload()
	else:
		_gun_cooldown_timer = foxy.gun_enhanced_fire_interval if foxy.is_gun_enhanced else foxy.gun_fire_interval


func _resolve_cannonball_landing_pos() -> Vector3:
	# con trỏ trên thân Rồng Đỏ (màn boss Núi) → đại bác rơi đúng điểm đó trên thân (Foxy3D.spawn_gun_cannonball)
	var body := foxy.get_mouse_body_aim()
	if bool(body["valid"]):
		return body["pos"]
	var mouse_res := foxy.get_mouse_aim_world_position()
	if bool(mouse_res.get("valid", false)):
		return mouse_res["pos"]
	if _is_locked_target_alive():
		return _target.global_position
	return foxy.global_position + _locked_dir * 8.0


func _fire_gun_bullet(is_moving: bool, play_anim: bool = true) -> void:
	if foxy.gun_ammo <= 0:
		return
	_locked_dir = _resolve_gun_aim_dir(foxy.get_move_direction())
	foxy.face_direction(_locked_dir, true)
	foxy.gun_ammo = maxi(0, foxy.gun_ammo - 1)
	gun_shots_fired_in_swing += 1
	total_gun_shots_in_combo += 1
	gun_shot_ratios_fired.append(_elapsed)
	var shot_id := foxy.begin_normal_attack_swing(false)
	# đạn đại bác tốn Nội tại mỗi viên (không đủ → tự tắt, bắn đạn thường); trúng không cộng Nội tại
	if foxy.is_gun_enhanced and not foxy.spend_passive(foxy.gun_enhanced_shot_cost):
		foxy.set_gun_enhanced(false)
		Sfx.play(&"gun_enhance_toggle", -1.5, 0.04, 0.88)
	if foxy.is_gun_enhanced:
		var land_pos := _resolve_cannonball_landing_pos()
		last_gun_bullet = foxy.spawn_gun_cannonball(land_pos, 2.5, shot_id, 0)
		if foxy.get_passive() < foxy.gun_enhanced_shot_cost and not foxy.is_thunder_awakened():
			foxy.set_gun_enhanced(false)
			Sfx.play(&"gun_enhance_toggle", -1.5, 0.04, 0.88)
			foxy.get_tree().call_group("hud", "flash_message", "Hết năng lượng – trở về đạn thường", 1.2)
	else:
		# hệ số 1,0 (trước 0,5 → đạn thường chỉ 2 ST/viên, yếu hơn đại bác 12,5 + nổ lan quá nhiều)
		last_gun_bullet = foxy.spawn_gun_bullet(_locked_dir, -1.0, 1.0, 0.60, shot_id, foxy.get_active_normal_passive_gain())
	if play_anim:
		if is_moving:
			foxy.animator.play(&"gun_run_shoot", 0.08, gun_run_shoot_speed)
		else:
			foxy.animator.play(&"gun_shoot", 0.04, 1.85, true)


func _start_gun_reload() -> void:
	foxy.is_reloading_gun = true
	_gun_reload_timer = 0.0
	var clip_len := foxy.animator.get_length(&"gun_reload", 0.85)
	var spd := clip_len / maxf(foxy.gun_reload_duration, 0.1)
	foxy.animator.play(&"gun_reload", 0.06, spd, true)
	Sfx.play(&"gun_reload", -1.5, 0.04)


func _update_gun_attack(delta: float) -> void:
	_elapsed += delta
	_gun_tap_timer += delta
	if _gun_cooldown_timer > 0.0:
		_gun_cooldown_timer = maxf(_gun_cooldown_timer - delta, 0.0)

	# Cho phép nhấp/giữ E cường hóa hoặc tụ Kameha, hoặc lướt/nhảy hủy đòn bất kỳ lúc nào
	if control_skill_e():
		return
	if _cancel_into_dash_or_jump(0.0):
		return

	if _gun_touch_wait > 0.0:
		_gun_touch_wait -= delta
		if _gun_touch_wait > 0.0 and foxy.touch_attack_held and foxy.touch_aim == Vector2.ZERO:
			return
		_gun_touch_wait = 0.0
		_gun_tap_timer = 0.0
		_first_gun_shot()

	var move_dir := foxy.get_move_direction()
	_locked_dir = _resolve_gun_aim_dir(move_dir)
	foxy.face_direction(_locked_dir, true)

	# Di chuyển chậm theo phím hướng bất kỳ (tiến/lùi/ngang) trong khi người vẫn xoay nhắm mục tiêu
	if obj.knockback_timer <= 0.0:
		if move_dir != Vector3.ZERO:
			var move_spd := foxy.get_weapon_movement_speed() * foxy.gun_shoot_move_speed_mult
			var desired := move_dir.normalized() * move_spd
			obj.velocity.x = desired.x
			obj.velocity.z = desired.z
		else:
			obj.velocity.x = move_toward(obj.velocity.x, 0.0, foxy.deceleration * delta)
			obj.velocity.z = move_toward(obj.velocity.z, 0.0, foxy.deceleration * delta)

	if foxy.is_reloading_gun:
		_gun_reload_timer += delta
		if _gun_reload_timer >= foxy.gun_reload_duration:
			foxy.is_reloading_gun = false
			foxy.gun_ammo = foxy.gun_max_ammo
			foxy.gun_reload_count += 1
			_gun_cooldown_timer = 0.0
			_gun_tap_timer = 0.0
			if not foxy.is_attack_held():
				change_state(next_grounded_state())
				return
			if move_dir != Vector3.ZERO:
				_run_gun_prev_u = 0.0
				_run_gun_shots_in_cycle = 0
				foxy.animator.play(&"gun_run_shoot", 0.08, gun_run_shoot_speed)
			else:
				foxy.animator.play(&"gun_shoot", 0.06, 1.25)
		return

	var holding_fire := foxy.is_attack_held()
	if holding_fire:
		if foxy.is_gun_enhanced:
			if move_dir != Vector3.ZERO:
				var run_clip: StringName = foxy.animator.get_clip_name(&"gun_run_shoot")
				var ap_node := foxy.animator.anim_player
				if ap_node == null or ap_node.current_animation != run_clip:
					foxy.animator.play(&"gun_run_shoot", 0.08, gun_run_shoot_speed)
			if _gun_cooldown_timer <= 0.0:
				if foxy.gun_ammo <= 0:
					_start_gun_reload()
					return
				_fire_gun_bullet(move_dir != Vector3.ZERO, move_dir == Vector3.ZERO)
				if foxy.gun_ammo <= 0:
					_start_gun_reload()
					return
				_gun_cooldown_timer = foxy.gun_enhanced_fire_interval
		elif move_dir != Vector3.ZERO:
			var run_clip: StringName = foxy.animator.get_clip_name(&"gun_run_shoot")
			var ap_node := foxy.animator.anim_player
			if ap_node == null or ap_node.current_animation != run_clip:
				_run_gun_prev_u = 0.0
				_run_gun_shots_in_cycle = 0
				foxy.animator.play(&"gun_run_shoot", 0.08, gun_run_shoot_speed)
			var clip_len := maxf(foxy.animator.get_length(&"gun_run_shoot", 2.5), 0.01)
			var cur_pos := ap_node.current_animation_position if ap_node != null else 0.0
			var u := clampf(cur_pos / clip_len, 0.0, 1.0)
			if u < _run_gun_prev_u - 0.25:
				_run_gun_shots_in_cycle = 0
			_run_gun_prev_u = u
			if _run_gun_shots_in_cycle < RUN_GUN_SHOT_RATIOS.size() and u >= RUN_GUN_SHOT_RATIOS[_run_gun_shots_in_cycle]:
				_run_gun_shots_in_cycle += 1
				if foxy.gun_ammo <= 0:
					_start_gun_reload()
					return
				_fire_gun_bullet(true, false)
				if foxy.gun_ammo <= 0:
					_start_gun_reload()
					return
		elif _gun_cooldown_timer <= 0.0:
			if foxy.gun_ammo <= 0:
				_start_gun_reload()
				return
			_fire_gun_bullet(false, true)
			if foxy.gun_ammo <= 0:
				_start_gun_reload()
				return
			_gun_cooldown_timer = foxy.gun_fire_interval
	else:
		# Thả chuột trái (bắn đơn 1 viên hoặc vừa thả sau liên thanh): thoát ra Move/Idle gọn gàng
		if move_dir != Vector3.ZERO and _gun_tap_timer >= 0.12:
			change_state(fsm.states.move)
			return
		if _gun_tap_timer >= 0.22:
			change_state(next_grounded_state())
			return


func _update(delta: float) -> void:
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		_update_gun_attack(delta)
		return
	_elapsed += delta
	if _is_hammer_atk2():
		var mult := _hammer2_speed_multiplier(_t())
		var ap := foxy.animator.anim_player
		if ap != null:
			ap.speed_scale = mult
		_anim_pos_elapsed += delta * _speed * mult
	if not foxy.is_attack_held():
		_held_from_start = false

	# Nếu đang giữ chuột trái (hoặc nút chém cảm ứng) từ đầu đòn 1 vượt ngưỡng ngắn → chuyển sang Hold (tụ lực) trước khi chém trúng (Súng dùng giữ E để tụ Kameha)
	var hold_trigger := foxy.current_weapon != Foxy3D.WEAPON_GUN and (foxy.is_hold_attack_input() or (foxy.current_weapon == Foxy3D.WEAPON_HAMMER and foxy.is_attack_held()))
	# Cảm ứng: một cú chạm ngón tay dài 0,1–0,3 s (> ngưỡng chuột) → chém trọn nhát 1 trước, còn giữ tới hết nhát mới tụ lực
	# (`_pending_hold_time` cuối hàm). Rẽ sớm như chuột thì chạm bình thường cũng rơi vào Hold rồi về Idle, không chém được.
	var can_hold := foxy.can_afford_hold_passive() and not foxy.touch_mode
	if combo_index == 0 and _held_from_start and hold_trigger and can_hold and _elapsed >= mouse_hold_threshold:
		if fsm.states.has("hold"):
			var hold_st: FSMState = fsm.states.hold
			hold_st.set("initial_hold_time", _elapsed)
			change_state(hold_st)
			return

	var t := _t()

	# Đệm phím: bấm lúc nào trong đòn cũng được tính cho đòn kế (theo số đòn của vũ khí hiện tại)
	if not _queued and combo_index < _max_combo_count() - 1 and is_action_pressed("attack"):
		_queued = true

	# Di chuyển theo hướng đã khóa (không bị phím hướng kéo lệch giữa combo)
	# Khi đang giữ chuột ở đầu đòn 1 để chờ rẽ sang Hold: đứng yên tại chỗ, không lướt/hút tới quái
	var dir := foxy.get_move_direction()
	if obj.knockback_timer <= 0.0:
		var v := Vector3.ZERO
		var waiting_for_hold := (combo_index == 0 and _held_from_start and hold_trigger and can_hold and _elapsed < mouse_hold_threshold)
		if not waiting_for_hold:
			var k := clampf(1.0 - _elapsed / maxf(lunge_time, 0.01), 0.0, 1.0)
			v = _locked_dir * _lunge0 * k * k
			if foxy.current_weapon != Foxy3D.WEAPON_GUN and _is_locked_target_alive() and _pull_left > 0.0 and t < _timing.z:
				var to := foxy.melee_target_point(_target) - obj.global_position
				to.y = 0.0
				var gap := to.length() - foxy.melee_stop_distance(_target)
				if gap > 0.02:
					var step := minf(minf(_pull_speed * delta, _pull_left), gap)
					_pull_left -= step
					v = to.normalized() * (step / maxf(delta, 0.0001))
				else:
					_pull_left = 0.0
		obj.velocity.x = v.x
		obj.velocity.z = v.z
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		# Khi cầm Súng: bám hướng mục tiêu đã khóa ở đòn 1 (hoặc hướng khóa ban đầu)
		if t < _timing.y:
			if _is_locked_target_alive():
				_locked_dir = _dir_to_target(_target)
			foxy.face_direction(_locked_dir, true)
	elif _is_locked_target_alive() and t < _timing.y:
		# Xoay mượt theo mục tiêu đã khóa ở đòn 1; tới lúc quét thì quay đúng hẳn
		_locked_dir = _dir_to_target(_target)
		var swing_soon := t >= _timing.y - 0.08
		foxy.face_direction(_locked_dir, swing_soon)

	# Vùng sát thương / bắn đạn & vệt sáng vũ khí (3 món Kiếm / Quạt / Búa)
	var trail_on := foxy.current_weapon != Foxy3D.WEAPON_GUN and t >= maxf(_timing.y - 0.14, _timing.x) and t <= minf(_timing.z + 0.06, 0.98)
	foxy.set_weapon_trail_active(trail_on)
	var active := t >= _timing.y and t < _timing.z
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		foxy.set_sword_active(false)
		if combo_index == 0 or combo_index == 1:
			# Attack_gun1 (F42, r=0.70) và Attack_gun2 (F43, r=0.717): mỗi đòn bắn đúng 1 viên đạn khớp frame súng giật lên
			if gun_shots_fired_in_swing == 0 and t >= _timing.y:
				_fire_locked_gun_shot(t)
		elif combo_index == 2:
			# Attack_gun3: bắn đúng 3 viên đạn khớp 3 nhịp súng giật lên trên không (F20=0.333, F30=0.500, F39=0.650)
			while gun_shots_fired_in_swing < gun_atk3_shot_ratios.size() and t >= gun_atk3_shot_ratios[gun_shots_fired_in_swing]:
				_fire_locked_gun_shot(t)
	elif foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		# Búa dùng collider hình tròn riêng (Attack_hammer1 tròn quanh/trước mặt Foxy; Attack_hammer2 tròn tại điểm đập búa xuống đất)
		foxy.set_sword_active(false)
		if active:
			if combo_index == 0:
				foxy.hammer_circle_strike(hammer_atk1_forward_offset, hammer_atk1_radius, hammer_atk1_push_force, false, Color(1.0, 0.44, 0.06), 0.6)
				if not _struck:
					_struck = true
					Sfx.play(&"hammer_swing", -1.0, 0.06)
					foxy.strike_objects()
					foxy.thunder_on_hammer_hit(false)
			elif combo_index == 1 and not _struck:
				_struck = true
				Sfx.play(&"hammer_slam", 0.5, 0.06)
				foxy.trigger_screen_shake(0.09, 0.14, 42.0)
				foxy.hammer_circle_strike(hammer_atk2_forward_offset, hammer_atk2_radius, hammer_atk2_push_force, true, Color(1.0, 0.44, 0.06), 0.6)
				foxy.strike_objects()
				foxy.hammer_ground_slam.emit(foxy.global_position + foxy.forward() * hammer_atk2_forward_offset, foxy.forward(), false)
				foxy.thunder_on_hammer_hit(true)
	else:
		foxy.set_sword_active(active)
		if active:
			if not _struck:
				_struck = true
				if foxy.current_weapon == Foxy3D.WEAPON_FAN:
					# Nhát 1 gọn nhanh, nhát 2 trầm rộng hơn, nhát 3 nhẹ mở đà cho làn gió fan_wind_wave
					var fan_vol := -1.0 if combo_index == 0 else (-0.5 if combo_index == 1 else -2.5)
					var fan_pitch := 1.06 if combo_index == 0 else (0.94 if combo_index == 1 else 0.88)
					Sfx.play(&"fan_swing", fan_vol, 0.05, fan_pitch)
				else:
					var slash_ids: Array[StringName] = [&"sword_slash_1", &"sword_slash_2", &"sword_slash_3"]
					Sfx.play(slash_ids[mini(combo_index, slash_ids.size() - 1)], -1.0, 0.06)
				foxy.strike_objects()
			if foxy.current_weapon == Foxy3D.WEAPON_FAN:
				foxy.sweep_fan_hitbox(1.45, 1.3 if combo_index == 2 else 1.0)   # nhát 3 thổi mạnh nhất
				if combo_index == 2 and not _fan3_wind_spawned and t >= fan_atk3_wind_ratio:
					_fan3_wind_spawned = true
					last_fan3_wind_wave = foxy.spawn_fan_wind_wave(false, fan_atk3_wind_distance, fan_atk3_wind_push_speed, foxy.get_active_normal_swing_id(), foxy.get_active_normal_passive_gain())

	# Ngắt chiêu bằng lướt / nhảy
	if _cancel_into_dash_or_jump(t):
		return

	# Nối đòn kế
	if _queued and not _jump_queued and t >= _timing.w and obj.is_on_floor():
		combo_index += 1
		_held_from_start = false
		_start_swing(false)
		return

	# Sau vùng sát thương: hủy đoạn thu vũ khí bằng di chuyển nếu không chém tiếp
	if t >= _timing.z and not _queued:
		if dir != Vector3.ZERO and t >= _timing.w and not _held_from_start:
			change_state(fsm.states.move)
			return

	var finished_clip := (_t() >= 0.995) if _is_hammer_atk2() else (_elapsed >= _duration)
	if finished_clip:
		if combo_index == 0 and _held_from_start and foxy.is_attack_held() and foxy.can_afford_hold_passive():
			foxy._pending_hold_time = _elapsed
		change_state(next_grounded_state())


## Lướt: mọi lúc, mọi vũ khí. Nhảy: mọi lúc trừ trong vùng sát thương – bấm lúc đang quét thì giữ lệnh, quét xong nhảy ngay.
## Búa: nhảy chỉ sau khi đập xong (hết vùng sát thương của đòn).
func _cancel_into_dash_or_jump(t: float) -> bool:
	var heavy := foxy.current_weapon == Foxy3D.WEAPON_HAMMER
	var swinging := t >= _timing.y and t < _timing.z
	if is_action_pressed("jump"):
		_jump_queued = true
	if is_action_pressed("dash"):
		_dash_queued = true
	if _dash_queued and fsm.states.has("dash"):
		if foxy.can_dash():
			_dash_queued = false
			change_state(fsm.states.dash)
			return true
		foxy.notify_dash_blocked_if_low_stamina()
	if _jump_queued and (not heavy or t >= _timing.z) and not swinging and obj.is_on_floor():
		_jump_queued = false
		obj.jump()
		change_state(fsm.states.jump)
		return true
	return false
