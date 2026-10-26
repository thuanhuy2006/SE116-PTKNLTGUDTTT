extends Foxy3DState

## Chuỗi chém 3 đòn (kiếm: Attack_sword1 → 2 → 3; búa: Attack_hammer1 → 2 → 1).
## Mỗi đòn có bảng thời gian riêng (tỉ lệ độ dài clip, đo từ chuyển động tay cầm vũ khí trong Foxy.glb):
##   x = phát TỪ mốc này (bỏ đoạn đứng yên đầu clip), y–z = vùng gây sát thương (đúng lúc vũ khí quét),
##   w = từ mốc này được nối sang đòn kế (nếu đã bấm), không phải chờ hết clip.
## - Bấm "attack" LÚC NÀO trong đòn cũng được ghi nhận (đệm phím), tới mốc nối thì sang đòn kế ngay.
## - Lướt tới đầu đòn giữ đà đang chạy rồi giảm dần; trong lúc chém vẫn đi / đổi hướng được `move_control` tốc độ.
## - Sau vùng sát thương: nhảy (hoặc đi tiếp khi không bấm chém) thì hủy đoạn thu vũ khí.

## Tên logic các đòn trong Foxy3DAnimator, theo thứ tự combo
@export var combo_clips: Array[StringName] = [&"attack_1", &"attack_2", &"attack_3"]
## Bảng thời gian theo đòn khi cầm KIẾM: (bắt đầu, sát thương từ, sát thương đến, nối được từ)
@export var sword_timings: Array[Vector4] = [
	Vector4(0.25, 0.55, 0.85, 0.85),
	Vector4(0.45, 0.62, 0.90, 0.90),
	Vector4(0.30, 0.68, 0.92, 1.00),
]
## Bảng thời gian theo đòn khi cầm BÚA (đòn 3 dùng lại clip đòn 1)
@export var hammer_timings: Array[Vector4] = [
	Vector4(0.10, 0.30, 0.58, 0.65),
	Vector4(0.00, 0.12, 0.90, 0.90),
	Vector4(0.10, 0.30, 0.58, 1.00),
]
## Tốc độ phát clip (clip trong Foxy.glb dài 2.5 s → 5x ≈ 0,3–0,4 s/đòn sau khi cắt đầu)
@export var animation_speed: float = 5.0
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
var _queued: bool = false
var _struck: bool = false
var _lunge0: float = 0.0


func _enter() -> void:
	combo_index = 0
	_start_swing(true)


func _exit() -> void:
	foxy.set_sword_active(false)
	_queued = false


func _timing_for(i: int) -> Vector4:
	var table := hammer_timings if foxy.current_weapon == Foxy3D.WEAPON_HAMMER else sword_timings
	if i < table.size():
		return table[i]
	return Vector4(0.0, 0.35, 0.85, 1.0)


func _start_swing(first: bool) -> void:
	_elapsed = 0.0
	_queued = false
	_struck = false
	foxy.set_sword_active(false)
	# Chém theo hướng đang nhấn (nếu có), quay ngay không nội suy
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)
	var clip: StringName = combo_clips[combo_index]
	_timing = _timing_for(combo_index)
	_clip_len = foxy.animator.get_length(clip)
	foxy.animator.play_from(clip, _timing.x, 0.06 if first else chain_blend, animation_speed)
	_duration = (1.0 - _timing.x) * _clip_len / maxf(animation_speed, 0.01)
	# Giữ đà đang chạy cho cú lướt
	var run_speed := Vector2(obj.velocity.x, obj.velocity.z).length()
	_lunge0 = maxf(lunge_speed, run_speed * carry_momentum)


## Tỉ lệ clip hiện tại (0..1)
func _t() -> float:
	return _timing.x + _elapsed * animation_speed / maxf(_clip_len, 0.01)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := _t()

	# Đệm phím: bấm lúc nào trong đòn cũng được tính cho đòn kế
	if not _queued and combo_index < combo_clips.size() - 1 and is_action_pressed("attack"):
		_queued = true

	# Di chuyển: lướt tới (giảm dần) + một phần điều khiển của người chơi
	var dir := foxy.get_move_direction()
	if obj.knockback_timer <= 0.0:
		var k := clampf(1.0 - _elapsed / maxf(lunge_time, 0.01), 0.0, 1.0)
		var fwd := foxy.forward()
		var v := fwd * _lunge0 * k * k + dir * obj.movement_speed * move_control
		obj.velocity.x = v.x
		obj.velocity.z = v.z
	if aim_turn and t < _timing.y and dir != Vector3.ZERO:
		foxy.face_direction(dir)

	# Vùng sát thương
	var active := t >= _timing.y and t < _timing.z
	foxy.set_sword_active(active)
	if active and not _struck:
		_struck = true
		foxy.strike_objects()

	# Nối đòn kế
	if _queued and t >= _timing.w and obj.is_on_floor():
		combo_index += 1
		_start_swing(false)
		return

	# Sau vùng sát thương: hủy đoạn thu vũ khí bằng nhảy, hoặc bằng di chuyển nếu không chém tiếp
	if t >= _timing.z and not _queued:
		if control_jump():
			return
		if dir != Vector3.ZERO and t >= _timing.w:
			change_state(fsm.states.move)
			return

	if _elapsed >= _duration:
		change_state(next_grounded_state())
