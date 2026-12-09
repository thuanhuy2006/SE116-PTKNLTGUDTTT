class_name HazardZone
extends Node3D

## Vùng gai gây sát thương khi Foxy đứng trên mặt đất trong vùng (hình vành khăn quanh node).
## Đứng trên Echo (cao hơn mặt đất) thì an toàn.

enum ActiveTime { ALWAYS, DAY, NIGHT }

@export var active_time: ActiveTime = ActiveTime.NIGHT
@export var inner_radius := 1.8
@export var outer_radius := 8.5
@export var height := 0.8
@export var spikes: Node3D

var is_active := false


func _ready() -> void:
	_refresh(true)
	DayNight.time_changed.connect(func(_n): _refresh(false))


func _refresh(instant: bool) -> void:
	match active_time:
		ActiveTime.ALWAYS: is_active = true
		ActiveTime.DAY: is_active = not DayNight.is_night
		ActiveTime.NIGHT: is_active = DayNight.is_night
	if spikes:
		var s := Vector3.ONE if is_active else Vector3(1, 0.05, 1)
		if instant:
			spikes.scale = s
		else:
			create_tween().tween_property(spikes, "scale", s, 0.4)


func _physics_process(_delta: float) -> void:
	if not is_active:
		return
	for p in get_tree().get_nodes_in_group("player"):
		var d: Vector3 = p.global_position - global_position
		var r := Vector2(d.x, d.z).length()
		if r > inner_radius and r < outer_radius and d.y < height and d.y > -1.0:
			var health = p.get_node_or_null("Health")
			if health:
				health.damage(1, global_position)
