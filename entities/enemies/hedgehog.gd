class_name Hedgehog
extends AnimatableBody3D

## Nhím nhiễm canh công tắc. Đứng yên tại chỗ (đè công tắc).
## Bị quật đuôi: bị đẩy lùi `push_distance` m, sau `return_time` giây quay về.
## Ngay sau khi bị quật, nhím xù gai (báo trước `warn_time` giây) rồi phóng gai:
## Foxy trong bán kính `spike_radius` mất máu, Echo trong bán kính thì biến mất.
## Chạm vào lưng nhím (đứng sát) cũng bị đau.

@export var push_distance := 2.6
@export var return_time := 3.0
@export var warn_time := 0.5
@export var spike_radius := 1.9
@export var spikes: Node3D

var home := Vector3.ZERO
var _away_left := 0.0
var _warn_left := -1.0
var _touch_cd := 0.0
var _tween: Tween


func _ready() -> void:
	home = global_position
	add_to_group("tail_hittable")
	add_to_group("switch_weight")
	add_to_group("enemy")
	sync_to_physics = false


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	var away := global_position - from
	away.y = 0
	if away.length() < 0.05:
		away = Vector3.RIGHT
	var target := home + away.normalized() * push_distance
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "global_position", target, 0.25)
	_away_left = return_time
	_warn_left = warn_time
	if spikes:
		create_tween().tween_property(spikes, "scale", Vector3(1.6, 1.6, 1.6), warn_time)


func _physics_process(delta: float) -> void:
	_touch_cd = maxf(_touch_cd - delta, 0.0)
	if _warn_left >= 0.0:
		_warn_left -= delta
		if _warn_left < 0.0:
			_burst()
	if _away_left > 0.0:
		_away_left -= delta
		if _away_left <= 0.0:
			if _tween:
				_tween.kill()
			_tween = create_tween()
			_tween.tween_property(self, "global_position", home, 0.6)
	# chạm gai lưng
	if _touch_cd <= 0.0:
		for p in get_tree().get_nodes_in_group("player"):
			var d: Vector3 = p.global_position - global_position
			if Vector2(d.x, d.z).length() < 1.0 and absf(d.y) < 1.2:
				_touch_cd = 1.0
				p.get_node("Health").damage(1, global_position)


func _burst() -> void:
	if spikes:
		create_tween().tween_property(spikes, "scale", Vector3.ONE, 0.2)
	for e in get_tree().get_nodes_in_group("echo"):
		if global_position.distance_to(e.global_position) < spike_radius:
			e.hit()
	for p in get_tree().get_nodes_in_group("player"):
		if global_position.distance_to(p.global_position) < spike_radius:
			p.get_node("Health").damage(1, global_position)
