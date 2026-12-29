extends Foxy3DState

## Di chuyển trên mặt đất (clip "Run"). Hết input → Idle, nhảy → Jump, chém → Attack, rời mặt đất → Fall.

## Tốc độ phát clip chạy (clip Run trong Foxy.glb dài 2.5 s / chu kỳ bước)
@export var animation_speed: float = 5.4
## Tốc độ phát clip chạy khi cầm quạt (clip Run_fan dài 2.5 s; *1.2 so với chuẩn)
@export var fan_animation_speed: float = 6.48
## Tốc độ phát clip chạy khi cầm búa (chậm hơn tạo cảm giác nặng nề)
@export var hammer_animation_speed: float = 3.6

var _active_weapon: StringName = &""
var _active_sprint: bool = false
var _step_timer: float = 0.0


func _get_run_animation_speed() -> float:
	var base_anim := animation_speed
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		base_anim = hammer_animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		base_anim = fan_animation_speed
	return base_anim * foxy.get_move_speed_multiplier()


func _enter() -> void:
	_active_weapon = foxy.current_weapon
	_active_sprint = foxy.is_sprinting
	_step_timer = 0.14
	foxy.animator.play(&"run", -1.0, _get_run_animation_speed())


func _footstep_sfx() -> StringName:
	var sc := foxy.get_tree().current_scene if foxy.is_inside_tree() else null
	var sp := sc.scene_file_path.to_lower() if sc != null else ""
	if sp.contains("swamp"):
		return &"footstep_water"
	if sp.get_file().begins_with("desert"):   # map ngoài trời là cát; Lăng Mộ + phòng Boss lát đá
		return &"footstep_sand"
	if sp.contains("desert") or sp.contains("pyramid") or sp.contains("boss"):
		return &"footstep_stone"
	return &"footstep_grass"


func _update(delta: float) -> void:
	if foxy.current_weapon != _active_weapon or foxy.is_sprinting != _active_sprint:
		_active_weapon = foxy.current_weapon
		_active_sprint = foxy.is_sprinting
		foxy.animator.play(&"run", -1.0, _get_run_animation_speed())
	if control_hold_continuation(delta):
		return
	if control_ultimate():
		return
	if control_skill_e():
		return
	if control_dash():
		return
	if control_attack():
		return
	if control_jump():
		return
	var moving := control_moving()
	if moving and obj.is_on_floor():
		_step_timer -= delta
		if _step_timer <= 0.0:
			var interval := 0.34 / maxf(foxy.get_move_speed_multiplier(), 0.5)
			if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
				interval *= 1.2
			_step_timer = interval
			Sfx.play(_footstep_sfx(), -9.0, 0.10)
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif not moving:
		change_state(fsm.states.idle)
