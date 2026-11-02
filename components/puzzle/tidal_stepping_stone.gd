class_name TidalSteppingStone
extends AnimatableBody3D

## Đá Nhảy Ngọc Lam (`TidalSteppingStone`) trên mặt nước Hồ Ốc Đảo, Sông Bắc và Hồ Núi.
## - `ALWAYS_ACTIVE`: Luôn nổi và nhấp nhô nhẹ trên mặt nước.
## - `NIGHT_RISE`: Nổi lên cao vào Ban Đêm (khi kích hoạt Trụ Nhật Nguyệt sang Đêm).
## - `DAY_RISE`: Nổi lên cao vào Ban Ngày, chìm xuống vào Ban Đêm.
## - `SOURCE_DRIVEN`: Nổi lên khi công tắc/bánh xe nước `source` bật.

enum Mode { ALWAYS_ACTIVE, NIGHT_RISE, DAY_RISE, SOURCE_DRIVEN }

@export var mode: Mode = Mode.ALWAYS_ACTIVE
@export var source: NodePath
@export var submerged_depth: float = 1.65
@export var rise_height: float = 0.0
@export var bob_amplitude: float = 0.06
@export var move_speed: float = 3.5

var _base_y: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	sync_to_physics = true
	_base_y = position.y
	_phase = position.x * 0.7 + position.z * 1.1


func _physics_process(delta: float) -> void:
	var active := true
	match mode:
		Mode.ALWAYS_ACTIVE:
			active = true
		Mode.NIGHT_RISE:
			active = DayNight.is_night
		Mode.DAY_RISE:
			active = not DayNight.is_night
		Mode.SOURCE_DRIVEN:
			var src := get_node_or_null(source)
			active = src != null and bool(src.get("is_on"))

	var target_y := _base_y + rise_height if active else (_base_y - submerged_depth)
	if active and bob_amplitude > 0.0:
		target_y += sin(Time.get_ticks_msec() * 0.0025 + _phase) * bob_amplitude
	position.y = move_toward(position.y, target_y, move_speed * delta)
