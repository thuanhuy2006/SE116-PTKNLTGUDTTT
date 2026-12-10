class_name LevelGoal
extends Area3D

## Điểm kết thúc màn (Cổng Rễ).

signal reached

## Tắt nếu đích chỉ mở sau một sự kiện (ví dụ đánh bại boss). Gọi activate() để mở.
@export var start_active := true
## Màn kế tiếp (ví dụ màn boss): chạm đích thì chuyển cảnh sau `next_delay` s. Chỉ chuyển khi màn chứa đích là
## scene hiện tại (chạy trong autotest – màn được add tay – thì không chuyển).
@export_file("*.tscn") var next_scene := ""
@export var next_delay := 1.2

var _done := false


func _ready() -> void:
	add_to_group("level_goal")
	if not start_active:
		monitoring = false
		visible = false
	# Player nằm ở physics layer 2 ("player"), nên phải quét layer này
	set_collision_mask_value(2, true)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _done or not body.is_in_group("player"):
		return
	_done = true
	Sfx.play(&"checkpoint", 0.0, 0.03, 1.08)
	reached.emit()
	if next_scene != "" and _in_current_scene():
		get_tree().call_group("hud", "flash_message", "Tiến vào…", next_delay)
		await get_tree().create_timer(next_delay).timeout
		get_tree().change_scene_to_file(next_scene)


func _in_current_scene() -> bool:
	var cs := get_tree().current_scene
	return cs != null and (cs == self or cs.is_ancestor_of(self))


func activate() -> void:
	visible = true
	monitoring = true
