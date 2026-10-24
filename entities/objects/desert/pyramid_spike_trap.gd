class_name PyramidSpikeTrap
extends Node3D

## Bẫy chông sàn trong Kim Tự Tháp:
## Chu kỳ: nghỉ (`down_time`) -> cảnh báo nhô nhẹ (`warn_time`) -> phóng chông lên gây sát thương (`up_time`).

@export var down_time := 1.6
@export var warn_time := 0.55
@export var up_time := 1.1
@export var phase_offset := 0.0
@export var damage := 1

var _timer := 0.0
var _spikes: Node3D
var _hurt_area: Area3D
var _is_up := false


func _ready() -> void:
	_spikes = get_node_or_null("Spikes") as Node3D
	_hurt_area = get_node_or_null("HurtArea") as Area3D
	_timer = phase_offset
	_apply_visual(0.0)


func _physics_process(delta: float) -> void:
	_timer += delta
	var cycle := down_time + warn_time + up_time
	var t := fposmod(_timer, cycle)

	if t < down_time:
		_is_up = false
		_apply_visual(-0.55)
	elif t < down_time + warn_time:
		_is_up = false
		# Nhô nhẹ đầu chông và rung cảnh báo
		var jitter := sin(t * 45.0) * 0.03
		_apply_visual(-0.32 + jitter)
	else:
		_is_up = true
		_apply_visual(0.0)
		_damage_overlapping()


func _apply_visual(y_offset: float) -> void:
	if _spikes != null:
		_spikes.position.y = y_offset


func _damage_overlapping() -> void:
	if _hurt_area == null:
		return
	for b: Node3D in _hurt_area.get_overlapping_bodies():
		if b.is_in_group("player") or b.name == "Player":
			var h := b.get_node_or_null("Health")
			if h and h.has_method("damage"):
				h.damage(damage, global_position)
		elif b.is_in_group("echo") and b.has_method("hit"):
			b.hit()
