@tool
class_name DesertVulture
extends InfectedBee

## Kền kền (GDD 5.1.4) – Nhỏ · Bay. Lượn vòng rộng trên cao quanh tổ, báo đòn (vọt lên, vòng đỏ dưới đất
## chỗ Foxy đứng) rồi sà xuống mổ. Sau cú sà ở sát đất `low_time` giây → lúc dễ chém nhất (nhảy chém khi đang bay).
## Dùng lại đường bay / bổ nhào của Ong rừng (`InfectedBee`), chỉ đổi thông số và model.


func _init() -> void:
	display_name = "Kền kền"
	model_path = "res://assets/models/enemies/desert/vulture/vulture.glb"
	model_scale = 1.0
	model_offset = Vector3(0, -0.55, 0)
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 5
	move_speed = 4.6
	turn_speed = 7.0
	attack_range = 5.5
	windup_time = 0.7
	recover_time = 1.4
	patrol_radius = 4.5
	detect_radius = 9.0
	knockback_strength = 4.0
	hover_height = 2.0
	dive_speed = 11.0
	low_time = 1.0


func body_radius() -> float:
	return 0.35

func body_height() -> float:
	return 0.6


## Model kền kền có sẵn vỗ cánh trong clip – không cần cánh dựng bằng code
func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.3, 0.24, 0.3), Vector3(0, 0.3, 0), Vector3(0.5, 0.45, 0.7))
	add_part(sphere(0.5), Color(0.85, 0.7, 0.75), Vector3(0, 0.45, 0.38), Vector3.ONE * 0.28)
	for s in [-1, 1]:
		add_part(box(Vector3(0.7, 0.04, 0.35)), Color(0.22, 0.18, 0.24), Vector3(0.5 * s, 0.4, 0))
