class_name LavaHazardZone
extends Area3D

## Vùng dung nham gây sát thương và đưa Foxy về vị trí đứng an toàn gần nhất.
## Đặt bên dưới các phiến đá nhảy parkour (`BasaltSteppingStone`) trên Sông Dung Nham.

@export var damage_amount: int = 15
@export var safe_return_pos: Vector3 = Vector3.ZERO
@export var burn_cooldown: float = 0.85
@export var hazard_message: String = "Chạm dung nham nóng rực!"
@export var prefer_last_safe_pos: bool = false

var _cd: float = 0.0
var _last_safe_pos: Vector3 = Vector3.ZERO
var _has_safe_pos: bool = false


func _ready() -> void:
	add_to_group("lava_hazard")
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _cd > 0.0:
		_cd -= delta
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		return
	var p := ps[0] as CharacterBody3D
	if p == null or not is_instance_valid(p):
		return
	if p.is_on_floor() and not overlaps_body(p):
		# Chỉ lưu điểm an toàn khi không đang đứng sát mép dung nham
		if global_position.distance_to(p.global_position) > 4.0:
			_last_safe_pos = p.global_position
			_has_safe_pos = true


func _on_body_entered(body: Node3D) -> void:
	if _cd > 0.0 or not body.is_in_group("player"):
		return
	trigger_burn(body)


func trigger_burn(body: Node3D) -> void:
	_cd = burn_cooldown
	if damage_amount > 0:
		Sfx.play_3d(&"water_splash", body.global_position, -1.5, 0.08, 0.72)
	else:
		Sfx.play_3d(&"water_splash", body.global_position, -2.5, 0.08, 1.0)
	var health := body.get_node_or_null("Health")
	if health != null and health.has_method("damage"):
		health.call("damage", damage_amount, global_position)
	get_tree().call_group("hud", "flash_message", hazard_message, 1.5)
	var dest := _last_safe_pos if (prefer_last_safe_pos and _has_safe_pos) else (safe_return_pos if safe_return_pos != Vector3.ZERO else _last_safe_pos)
	if dest != Vector3.ZERO and body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
		body.global_position = dest + Vector3(0.0, 0.35, 0.0)
