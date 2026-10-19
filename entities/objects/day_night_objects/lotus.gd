# Hoa súng: ban ngày nở ra làm bục (có thể nhún), ban đêm khép lại và chìm xuống.
# Đặt active_time = NIGHT để có biến thể "lá sen ánh trăng" chỉ hiện ban đêm.
extends DayNightObject

## Lực bật khi đáp xuống. 0 = bục bình thường, không nhún
@export var bounce_force := 0.0
## Độ chìm xuống khi không hoạt động
@export var sink_depth := 0.4

@onready var _flower: MeshInstance3D = $Visual/Flower
@onready var _bounce_area: Area3D = $BounceArea


func _ready() -> void:
	super()
	_bounce_area.body_entered.connect(_on_body_entered)
	if active_time == ActiveTime.NIGHT:
		_make_glow(Color(0.6, 0.5, 1.0))


func _on_state_changed(active: bool, instant: bool) -> void:
	var flower_scale := Vector3.ONE if active else Vector3(0.2, 0.2, 0.2)
	var y := 0.0 if active else -sink_depth
	if instant:
		_flower.scale = flower_scale
		$Visual.position.y = y
		return
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK)
	t.tween_property(_flower, "scale", flower_scale, transition_time)
	t.tween_property($Visual, "position:y", y, transition_time)


func _on_body_entered(body: Node3D) -> void:
	if not is_active or bounce_force <= 0.0:
		return
	if body is CharacterBody3D and body.velocity.y <= 0.0:
		body.velocity.y = bounce_force
		# Hiệu ứng nhún
		var t := create_tween()
		t.tween_property($Visual, "scale", Vector3(1.15, 0.7, 1.15), 0.08)
		t.tween_property($Visual, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC)


func _make_glow(color: Color) -> void:
	for m in _materials:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.5
