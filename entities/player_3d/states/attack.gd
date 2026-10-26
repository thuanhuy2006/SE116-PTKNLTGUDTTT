extends Foxy3DState

## Chuỗi chém kiếm 3 đòn (Attack_sword1 → 2 → 3).
## - Mỗi đòn luôn đánh hết clip; giữ / bấm liên tục KHÔNG khởi động lại clip.
## - Bấm "attack" sau mốc `combo_input_from` của đòn hiện tại → ghi nhận 1 lần, hết clip thì sang đòn kế.
##   Bấm sớm hơn mốc đó bị bỏ qua (chống spam).
## - Vùng sát thương chỉ bật trong khoảng [hit_start, hit_end] của clip; mỗi đòn chỉ quét vật giải đố 1 lần.
## - Hết chuỗi (hoặc không bấm tiếp) → Idle / Move / Fall theo input và mặt đất.
## Mốc thời gian tính theo tỉ lệ độ dài clip thật (đọc từ AnimationPlayer), không đoán cứng.

## Tên logic các đòn trong Foxy3DAnimator, theo thứ tự combo
@export var combo_clips: Array[StringName] = [&"attack_1", &"attack_2", &"attack_3"]
## Từ tỉ lệ này của đòn hiện tại trở đi, bấm attack được tính cho đòn kế tiếp
@export_range(0.0, 1.0, 0.05) var combo_input_from: float = 0.3
## Khoảng (tỉ lệ thời lượng clip) kiếm gây sát thương. Đo từ clip: đòn 1 vung ra trước ở ~0.35–0.9.
@export_range(0.0, 1.0, 0.05) var hit_start: float = 0.35
@export_range(0.0, 1.0, 0.05) var hit_end: float = 0.85
## Lướt tới trước mỗi đòn (m/s), giảm dần về 0 trong `lunge_time` giây
@export var lunge_speed: float = 4.0
@export var lunge_time: float = 0.15
## Tốc độ phát clip chém (clip trong Foxy.glb dài 2.5 s → phát 5x = 0.5 s/đòn)
@export var animation_speed: float = 5.0

var combo_index: int = 0
var _elapsed: float = 0.0
var _duration: float = 0.5
var _queued: bool = false
var _struck: bool = false


func _enter() -> void:
	combo_index = 0
	_start_swing()


func _exit() -> void:
	foxy.set_sword_active(false)
	_queued = false


func _start_swing() -> void:
	_elapsed = 0.0
	_queued = false
	_struck = false
	foxy.set_sword_active(false)
	# Chém theo hướng đang nhấn (nếu có), quay ngay không nội suy
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)
	var clip: StringName = combo_clips[combo_index]
	# Tư thế cuối đòn trước trùng tư thế đầu đòn sau → nối đòn không cần trộn
	foxy.animator.play(clip, 0.08 if combo_index == 0 else 0.0, animation_speed, true)
	_duration = foxy.animator.get_length(clip) / maxf(animation_speed, 0.01)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := _elapsed / _duration

	# Lướt tới rồi dừng lại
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

	# Đệm input cho đòn kế tiếp (chỉ 1 lần, không khởi động lại đòn hiện tại)
	if not _queued and combo_index < combo_clips.size() - 1 and t >= combo_input_from \
			and is_action_pressed("attack"):
		_queued = true

	if _elapsed < _duration:
		return
	if _queued and obj.is_on_floor():
		combo_index += 1
		_start_swing()
	else:
		change_state(next_grounded_state())
