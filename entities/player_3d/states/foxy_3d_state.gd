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


## Bấm "attack" (J) → state Attack (chuỗi chém kiếm). Trả về true nếu chuyển.
func control_attack() -> bool:
	if fsm.states.has("attack") and is_action_pressed("attack"):
		change_state(fsm.states.attack)
		return true
	return false


## Bấm "skill_e" (E) → state Skill_E. Trả về true nếu chuyển.
func control_skill_e() -> bool:
	if fsm.states.has("skill_e") and (is_action_pressed("skill_e") or is_action_pressed("interact")):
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
