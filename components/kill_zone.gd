class_name KillZone
extends Area3D

## Vùng chết (dưới mặt nước / đáy vực): player rơi vào sẽ được Level đưa về checkpoint.

signal player_fell(body: Node3D)

## Khi bật, rơi vào vùng này đưa player về checkpoint ngay lập tức mà không chờ delay hay hồi/trừ máu.
@export var instant_respawn: bool = false
## Kiểu hiệu ứng rơi: "auto" đoán theo tên (water / lake / river / ho_ / song / dam…), "water" hoặc "void"
@export_enum("auto", "water", "void") var fall_kind := "auto"

const WATER_WORDS := ["water", "lake", "river", "sea", "pond", "swamp", "kill_ho", "_ho_", "song", "nuoc"]


func _ready() -> void:
	add_to_group("kill_zone")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		var water := fall_kind == "water"
		if fall_kind == "auto":
			var names := String(name).to_lower() + "|" + (String(get_parent().name).to_lower() if get_parent() != null else "")
			for w in WATER_WORDS:
				if names.contains(w):
					water = true
					break
		if water:
			Sfx.play_3d(&"water_splash", body.global_position, 0.0, 0.06)
		# Level đọc để chọn hiệu ứng rơi (nước bắn tung / camera nhìn rơi khuất) – FallDeathFx
		body.set_meta(&"fall_kind", "water" if water else "void")
		player_fell.emit(body)
