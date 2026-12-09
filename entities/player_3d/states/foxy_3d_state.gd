class_name Foxy3DState
extends PlayerState

## State chung của Foxy3D. Kế thừa PlayerState để dùng lại `control_jump()` (coyote time + jump buffer),
## `is_action_pressed()`, `get_movement_input()`; ghi đè phần di chuyển / tấn công cho 3D.

## `obj` (kiểu BaseCharacter) dưới dạng Foxy3D để gọi hàm riêng của nhân vật 3D
var foxy: Foxy3D:
	get:
		return obj as Foxy3D


## Di chuyển theo camera với gia tốc, xoay người theo hướng đi.
## Khác bản sprite: KHÔNG tự đổi state – state gọi tự quyết. Trả về true nếu đang có input hướng.
func control_moving() -> bool:
	var dir := foxy.get_move_direction()
	var control := 1.0 if obj.is_on_floor() else foxy.air_control
	foxy.apply_horizontal_velocity(dir * obj.movement_speed, get_physics_process_delta_time(), control)
	if dir == Vector3.ZERO:
		return false
	foxy.face_direction(dir)
	obj.last_move_dir = dir.normalized()
	return true


## Bấm "attack" (chuột trái / J) → state Attack (chuỗi chém). Trả về true nếu chuyển.
func control_attack() -> bool:
	if fsm.states.has("attack") and is_action_pressed("attack"):
		change_state(fsm.states.attack)
		return true
	return false


## Nếu người chơi vẫn đang giữ phím tấn công liên tục sau đòn đầu → chuyển sang state Hold (tụ lực).
func control_hold_continuation(delta: float) -> bool:
	if foxy._pending_hold_time > 0.0:
		if foxy.is_attack_held() and foxy.can_afford_hold_passive():
			if fsm.states.has("hold"):
				var hold_st: FSMState = fsm.states.hold
				hold_st.set("initial_hold_time", foxy._pending_hold_time + delta)
				foxy._pending_hold_time = 0.0
				change_state(hold_st)
				return true
		else:
			foxy._pending_hold_time = 0.0
	return false


## Bấm "dash" (chuột phải / Shift) → state Dash. Trả về true nếu chuyển.
func control_dash() -> bool:
	if fsm.states.has("dash") and is_action_pressed("dash"):
		if foxy.can_dash():
			change_state(fsm.states.dash)
			return true
		foxy.notify_dash_blocked_if_low_stamina()
	return false


## Bấm "skill_e" (E) → state Skill_E (với Súng: nhấn nhả nhanh bật/tắt cường hóa, giữ >= gun_e_hold_threshold tụ Kameha). Trả về true nếu chuyển state.
func control_skill_e() -> bool:
	if is_action_pressed("skill_e") or is_action_pressed("interact"):
		if foxy.current_weapon == Foxy3D.WEAPON_GUN:
			foxy.begin_gun_e_input()
			return false
		if not foxy.can_afford_e_passive():
			return false
		if fsm.states.has("skill_e"):
			change_state(fsm.states.skill_e)
			return true
	return false


## Bấm "ultimate" (Q) → state Ultimate. Trả về true nếu chuyển.
func control_ultimate() -> bool:
	if fsm.states.has("ultimate") and is_action_pressed("ultimate") and foxy.can_cast_ultimate():
		change_state(fsm.states.ultimate)
		return true
	return false


## State trở về sau khi một hành động (chém, trúng đòn) kết thúc
func next_grounded_state() -> FSMState:
	if not obj.is_on_floor():
		return fsm.states.fall
	if foxy.get_move_direction() != Vector3.ZERO:
		return fsm.states.move
	return fsm.states.idle
