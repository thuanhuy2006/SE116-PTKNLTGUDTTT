# Dây leo: ban ngày duỗi dài, BÁM TƯỜNG được. Ban đêm cuộn lên, không bám được.
# Đặt active_time = NIGHT để có biến thể "rêu phát quang" chỉ bám được ban đêm.
#
# Gốc của node nằm ở ĐỈNH dây leo, dây rủ xuống dưới.
# Đặt dây leo áp sát một thân cây/vách đá (bản thân thân cây KHÔNG nằm trong group "climbable").
extends DayNightObject

## Tỉ lệ chiều dài khi cuộn lại
@export var curled_scale := 0.15

@onready var _body: StaticBody3D = $Body


func _ready() -> void:
	super()
	if active_time == ActiveTime.NIGHT:
		_make_moss()


func _on_state_changed(active: bool, instant: bool) -> void:
	# Group "climbable" là thứ player kiểm tra để biết có được bám không
	if active:
		_body.add_to_group("climbable")
	else:
		_body.remove_from_group("climbable")

	var target := Vector3.ONE if active else Vector3(1.0, curled_scale, 1.0)
	if instant:
		$Visual.scale = target
		return
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property($Visual, "scale", target, transition_time)


func _make_moss() -> void:
	for m in _materials:
		m.albedo_color = Color(0.3, 0.9, 0.9, m.albedo_color.a)
		m.emission_enabled = true
		m.emission = Color(0.2, 0.8, 0.9)
		m.emission_energy_multiplier = 1.2
