extends Foxy3DState

## Chuỗi chém 3 đòn (kiếm: Attack_sword1 → 2 → 3; búa: Attack_hammer1 → 2 → 1).
## Mỗi đòn có bảng thời gian riêng (tỉ lệ độ dài clip, đo từ chuyển động tay cầm vũ khí trong Foxy.glb):
##   x = phát TỪ mốc này (bỏ đoạn đứng yên đầu clip), y–z = vùng gây sát thương (đúng lúc vũ khí quét),
##   w = từ mốc này được nối sang đòn kế (nếu đã bấm), không phải chờ hết clip.
## - Bấm "attack" LÚC NÀO trong đòn cũng được ghi nhận (đệm phím), tới mốc nối thì sang đòn kế ngay.
## - Lướt tới đầu đòn giữ đà đang chạy rồi giảm dần; trong lúc chém vẫn đi / đổi hướng được `move_control` tốc độ.
## - Ngắt chiêu: LƯỚT ngắt được mọi lúc; NHẢY ngắt được mọi lúc trừ lúc vũ khí đang quét (bấm lúc đó thì nhảy ngay
##   khi quét xong). Búa nặng: chỉ ngắt (lướt / nhảy) được sau khi đập xong. Ngắt xong chém lại thì combo về đòn 1.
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
	Vector4(0.05, 0.82, 0.98, 1.00),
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
@export var hammer_atk2_speed: float = 1.8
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
## Mục tiêu soft-lock của đòn hiện tại (giữ qua các đòn trong combo)
var _target: Node3D = null
var _pull_left := 0.0
var _pull_speed := 0.0
var _dash_queued := false


func _enter() -> void:
	_target = null
	_jump_queued = false
	_dash_queued = false
	combo_index = 0
	total_gun_shots_in_combo = 0
	gun_shot_ratios_fired.clear()
	foxy._pending_hold_time = 0.0
	_held_from_start = foxy.is_attack_held()
	_start_swing(true)


func _exit() -> void:
	_jump_queued = false
	_dash_queued = false
	foxy.set_sword_active(false)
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


func _start_swing(first: bool) -> void:
	_elapsed = 0.0
	_queued = false
	_struck = false
	_fan3_wind_spawned = false
	gun_shots_fired_in_swing = 0
	foxy.set_sword_active(false)
	foxy.clear_fan_sweep_hits()
	foxy.clear_hammer_swing_hits()
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		# Khi cầm Súng: bấm chuột trái tự định hướng mục tiêu gần nhất rồi quay qua đó bắn
		foxy.aim_at_nearest_enemy()
	else:
		# Soft-lock: quay về quái hợp lý nhất (trong góc quanh hướng đang nhấn, hoặc mọi hướng nếu không nhấn);
		# không có mục tiêu thì chém theo hướng đang nhấn như cũ
		var dir := foxy.get_move_direction()
		_target = foxy.find_melee_target(dir.normalized() if dir != Vector3.ZERO else Vector3.ZERO, null if first else _target)
		# Vật tương tác (dây leo, bụi gai… có thể dài): hướng đang nhìn / đang bấm đã chém trúng thì giữ nguyên
		if _target != null and not foxy.is_melee_creature(_target):
			var look := dir if dir != Vector3.ZERO else foxy.forward()
			if foxy.strike_would_hit(_target, look):
				foxy.face_direction(look, true)
				_target = null
		if _target == null and dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
	_pull_left = 0.0
	_pull_speed = 0.0
	var clip: StringName = combo_clips[combo_index]
	_timing = _timing_for(combo_index)
	_clip_len = foxy.animator.get_length(clip)
	_speed = _current_anim_speed()
	foxy.animator.play_from(clip, _timing.x, 0.06 if first else chain_blend, _speed)
	_duration = (1.0 - _timing.x) * _clip_len / maxf(_speed, 0.01)
	# Giữ đà đang chạy cho cú lướt (Súng đứng bắn nên lướt nhẹ hơn)
	var run_speed := Vector2(obj.velocity.x, obj.velocity.z).length()
	var base_lunge := lunge_speed * (0.25 if foxy.current_weapon == Foxy3D.WEAPON_GUN else 1.0)
	_lunge0 = maxf(base_lunge, run_speed * carry_momentum)
	# Hút nhẹ về phía mục tiêu: đi nốt khoảng trống (tối đa melee_pull_max) trước lúc vũ khí quét;
	# đã sát mục tiêu thì bỏ cú lướt tới để không đẩy / xuyên qua quái
	if _target != null:
		var to := foxy.melee_target_point(_target) - obj.global_position
		to.y = 0.0
		foxy.face_direction(to, false)
		# Chỉ hút về phía quái; vật tương tác thì chỉ quay mặt
		var gap := to.length() - foxy.melee_stop_distance(_target) if foxy.is_melee_creature(_target) else 0.0
		var t_hit := maxf((_timing.y - _timing.x) * _clip_len / maxf(_speed, 0.01), 0.05)
		if gap > 0.0:
			_pull_left = minf(gap, foxy.melee_pull_max)
			_pull_speed = minf(_pull_left / t_hit, foxy.melee_pull_max_speed)
		_lunge0 = 0.0


## Tỉ lệ clip hiện tại (0..1)
func _t() -> float:
	return _timing.x + _elapsed * _speed / maxf(_clip_len, 0.01)


func _update(delta: float) -> void:
	_elapsed += delta
	if not foxy.is_attack_held():
		_held_from_start = false

	# Nếu đang giữ chuột trái từ đầu đòn 1 vượt ngưỡng ngắn → chuyển sang Hold (tụ lực) trước khi chém trúng
	var hold_trigger := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or ((foxy.current_weapon == Foxy3D.WEAPON_HAMMER or foxy.current_weapon == Foxy3D.WEAPON_GUN) and foxy.is_attack_held())
	if combo_index == 0 and _held_from_start and hold_trigger and _elapsed >= mouse_hold_threshold:
		if fsm.states.has("hold"):
			var hold_st: FSMState = fsm.states.hold
			hold_st.set("initial_hold_time", _elapsed)
			change_state(hold_st)
			return

	var t := _t()

	# Đệm phím: bấm lúc nào trong đòn cũng được tính cho đòn kế (theo số đòn của vũ khí hiện tại)
	if not _queued and combo_index < _max_combo_count() - 1 and is_action_pressed("attack"):
		_queued = true

	# Di chuyển: lướt tới (giảm dần) + một phần điều khiển của người chơi
	var dir := foxy.get_move_direction()
	if obj.knockback_timer <= 0.0:
		var k := clampf(1.0 - _elapsed / maxf(lunge_time, 0.01), 0.0, 1.0)
		var fwd := foxy.forward()
		var v := fwd * _lunge0 * k * k + dir * obj.movement_speed * move_control
		if _target != null and is_instance_valid(_target) and _pull_left > 0.0 and t < _timing.y:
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
		# Khi cầm Súng: trước lúc súng giật lên bắn đạn, tự động giữ hướng nhắm về mục tiêu gần nhất
		if t < _timing.y:
			foxy.aim_at_nearest_enemy()
	elif _target != null and is_instance_valid(_target) and t < _timing.y:
		# Xoay mượt theo mục tiêu (bám cả khi nó di chuyển); tới lúc quét thì quay đúng hẳn
		var to := foxy.melee_target_point(_target) - obj.global_position
		to.y = 0.0
		var swing_soon := t >= _timing.y - 0.08
		foxy.face_direction(to, swing_soon)
	elif aim_turn and t < _timing.y and dir != Vector3.ZERO:
		foxy.face_direction(dir)

	# Vùng sát thương / bắn đạn
	var active := t >= _timing.y and t < _timing.z
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		foxy.set_sword_active(false)
		if combo_index == 0 or combo_index == 1:
			# Attack_gun1 (F42, r=0.70) và Attack_gun2 (F43, r=0.717): mỗi đòn bắn đúng 1 viên đạn khớp frame súng giật lên
			if gun_shots_fired_in_swing == 0 and t >= _timing.y:
				gun_shots_fired_in_swing = 1
				total_gun_shots_in_combo += 1
				gun_shot_ratios_fired.append(t)
				foxy.aim_at_nearest_enemy()
				last_gun_bullet = foxy.spawn_gun_bullet(foxy.forward())
		elif combo_index == 2:
			# Attack_gun3: bắn đúng 3 viên đạn khớp 3 nhịp súng giật lên trên không (F20=0.333, F30=0.500, F39=0.650)
			while gun_shots_fired_in_swing < gun_atk3_shot_ratios.size() and t >= gun_atk3_shot_ratios[gun_shots_fired_in_swing]:
				gun_shots_fired_in_swing += 1
				total_gun_shots_in_combo += 1
				gun_shot_ratios_fired.append(t)
				foxy.aim_at_nearest_enemy()
				last_gun_bullet = foxy.spawn_gun_bullet(foxy.forward())
	elif foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		# Búa dùng collider hình tròn riêng (Attack_hammer1 tròn quanh/trước mặt Foxy; Attack_hammer2 tròn tại điểm đập búa xuống đất)
		foxy.set_sword_active(false)
		if active:
			if combo_index == 0:
				foxy.hammer_circle_strike(hammer_atk1_forward_offset, hammer_atk1_radius, hammer_atk1_push_force, false)
				if not _struck:
					_struck = true
					foxy.strike_objects()
			elif combo_index == 1 and not _struck:
				_struck = true
				foxy.hammer_circle_strike(hammer_atk2_forward_offset, hammer_atk2_radius, hammer_atk2_push_force, true)
				foxy.strike_objects()
	else:
		foxy.set_sword_active(active)
		if active:
			if not _struck:
				_struck = true
				foxy.strike_objects()
			if foxy.current_weapon == Foxy3D.WEAPON_FAN:
				foxy.sweep_fan_hitbox()
				if combo_index == 2 and not _fan3_wind_spawned and t >= fan_atk3_wind_ratio:
					_fan3_wind_spawned = true
					last_fan3_wind_wave = foxy.spawn_fan_wind_wave(false, fan_atk3_wind_distance, fan_atk3_wind_push_speed)

	# Ngắt chiêu bằng lướt / nhảy
	if _cancel_into_dash_or_jump(t):
		return

	# Nối đòn kế
	if _queued and t >= _timing.w and obj.is_on_floor():
		combo_index += 1
		_held_from_start = false
		_start_swing(false)
		return

	# Sau vùng sát thương: hủy đoạn thu vũ khí bằng di chuyển nếu không chém tiếp
	if t >= _timing.z and not _queued:
		if dir != Vector3.ZERO and t >= _timing.w and not _held_from_start:
			change_state(fsm.states.move)
			return

	if _elapsed >= _duration:
		if combo_index == 0 and _held_from_start and foxy.is_attack_held():
			foxy._pending_hold_time = _elapsed
		change_state(next_grounded_state())


## Lướt: mọi lúc (kiếm / quạt / súng). Nhảy: mọi lúc trừ trong vùng sát thương – bấm lúc đang quét thì giữ lệnh,
## quét xong nhảy ngay. Búa: cả lướt lẫn nhảy chỉ sau khi đập xong (hết vùng sát thương của đòn).
func _cancel_into_dash_or_jump(t: float) -> bool:
	var heavy := foxy.current_weapon == Foxy3D.WEAPON_HAMMER
	var swinging := t >= _timing.y and t < _timing.z
	if is_action_pressed("jump"):
		_jump_queued = true
	if is_action_pressed("dash"):
		_dash_queued = true
	var allowed := (t >= _timing.z) if heavy else true
	if _dash_queued and allowed and foxy.can_dash() and fsm.states.has("dash"):
		_dash_queued = false
		change_state(fsm.states.dash)
		return true
	if _jump_queued and allowed and not swinging and obj.is_on_floor():
		_jump_queued = false
		obj.jump()
		change_state(fsm.states.jump)
		return true
	return false
