class_name PyramidTorch
extends StaticBody3D

## Đuốc lửa cổ đại trong Kim Tự Tháp:
## Nhấp nháy nhẹ ngọn lửa 3D và đèn OmniLight3D để tạo bầu không khí hầm mộ cổ đại.

var _flame: Node3D
var _light: OmniLight3D
var _base_energy := 1.35
var _seed := 0.0


func _ready() -> void:
	_flame = get_node_or_null("Flame") as Node3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	if _light != null:
		_base_energy = _light.light_energy
	_seed = global_position.x * 1.7 + global_position.z * 2.3


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.006 + _seed
	var wave := sin(t) * 0.5 + sin(t * 2.3) * 0.3
	if _flame != null:
		_flame.scale = Vector3(1.0 + wave * 0.08, 1.0 + wave * 0.16, 1.0 - wave * 0.08)
	if _light != null:
		_light.light_energy = _base_energy + wave * 0.22
