@tool
class_name MountainBat
extends InfectedBee

## Dơi hang (map Núi) – Nhỏ · Bay, Bầy. Lượn quanh tổ, vọt lên (vòng đỏ dưới đất chỗ Foxy đứng) rồi bổ nhào cắn.
## Sau cú bổ nhào ở sát đất `low_time` giây → lúc dễ chém nhất. Dùng lại đường bay của Ong rừng (`InfectedBee`),
## bay nhanh và nghỉ ngắn hơn.


func _init() -> void:
	visual_scale = 1.0
	infection = 0.0
	display_name = "Dơi hang"
	model_path = "res://assets/models/enemies/mountain/bat/bat.glb"
	model_scale = 1.0
	model_offset = Vector3(0, -0.6, 0)
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 5
	move_speed = 5.0
	turn_speed = 9.0
	attack_range = 5.0
	windup_time = 0.55
	recover_time = 0.9
	patrol_radius = 3.0
	detect_radius = 9.0
	knockback_strength = 5.0
	hover_height = 1.6
	dive_speed = 12.0
	low_time = 0.8


func body_radius() -> float:
	return 0.35

func body_height() -> float:
	return 0.6


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.25, 0.27, 0.42), Vector3(0, 0.3, 0), Vector3.ONE * 0.5)
	for s in [-1, 1]:
		add_part(box(Vector3(0.6, 0.04, 0.35)), Color(0.2, 0.22, 0.36), Vector3(0.45 * s, 0.35, 0))
