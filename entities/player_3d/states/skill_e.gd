class_name Foxy3DSkillE
extends Foxy3DState

## State thi triển Skill E (nhấn E chạy animation Skill_e_sword).
## Khi bấm E, nhân vật xoay về hướng input (nếu có), phát clip `skill_e` và bật vùng sát thương.
## Hết clip → trở về trạng thái Idle / Move / Fall.

@export var animation_speed: float = 2.5
## Khoảng thời lượng clip gây sát thương
@export_range(0.0, 1.0, 0.05) var hit_start: float = 0.25
@export_range(0.0, 1.0, 0.05) var hit_end: float = 0.85
## Lướt nhẹ tới trước khi tung chiêu (m/s)
@export var lunge_speed: float = 3.0
@export var lunge_time: float = 0.2

var _elapsed: float = 0.0
var _duration: float = 1.0
var _struck: bool = false


func _enter() -> void:
	_elapsed = 0.0
	_struck = false
	foxy.set_sword_active(false)
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)
	foxy.animator.play(&"skill_e", 0.08, animation_speed, true)
	_duration = foxy.animator.get_length(&"skill_e", 1.0) / maxf(animation_speed, 0.01)


func _exit() -> void:
	foxy.set_sword_active(false)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := _elapsed / _duration

	# Lướt nhẹ tới phía trước
	if obj.knockback_timer <= 0.0:
		var speed := lunge_speed * clampf(1.0 - _elapsed / lunge_time, 0.0, 1.0)
		var fwd := foxy.forward()
		obj.velocity.x = fwd.x * speed
		obj.velocity.z = fwd.z * speed

	# Cửa sổ sát thương
	var active := t >= hit_start and t < hit_end
	foxy.set_sword_active(active)
	if active and not _struck:
		_struck = true
		foxy.strike_objects()

	if _elapsed >= _duration:
		change_state(next_grounded_state())
