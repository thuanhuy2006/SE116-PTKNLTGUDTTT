class_name GuideTour
extends Node3D

## Lần đầu Foxy tới gần (`radius`, mặt phẳng XZ, chênh cao ≤ `max_dy`) → camera lia lần lượt qua các điểm `stops`
## (giữ `hold` giây mỗi điểm), tới điểm nào hiện dòng HUD tương ứng trong `messages`. Chỉ chạy 1 lần (lưu SaveManager).
## Dùng để chỉ hướng đi ở khu có nhiều bước (vd Lòng chảo: cầu chìm → cửa hang → máng nước).

@export var radius := 5.0
@export var max_dy := 6.0
@export var stops: Array[Vector3] = []
@export var messages: Array[String] = []
@export var hold := 2.2
## Trễ (giây) sau khi Foxy vào vùng rồi mới lia – đợi Foxy đứng vững
@export var start_delay := 0.4

var played := false


func _ready() -> void:
	played = SaveManager.is_cleared(self)


func _physics_process(_delta: float) -> void:
	if played:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var d := p.global_position - global_position
	if absf(d.y) > max_dy or Vector2(d.x, d.z).length() > radius:
		return
	play()


func play() -> void:
	if played:
		return
	played = true
	SaveManager.mark_cleared(self)
	if start_delay > 0.0:
		await get_tree().create_timer(start_delay).timeout
	for i in stops.size():
		var msg := messages[i] if i < messages.size() else ""
		var cb := func() -> void:
			if msg != "":
				get_tree().call_group("hud", "flash_message", msg, hold + 1.6)
		CameraFocus.show(self, stops[i], hold, cb, true)
