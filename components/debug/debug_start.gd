@tool
class_name DebugStart
extends Node

## CHỈ ĐỂ TEST TRONG EDITOR: chọn `start_at` ở Inspector rồi chạy màn (F6) → Foxy bắt đầu ngay ở khu đó, đã có đàn đom đóm.
## `points` cũng là danh sách khu của bảng dịch chuyển F1 (DebugWarp). Game đã xuất (kể cả bản debug) bỏ qua hoàn toàn:
## `OS.has_feature("editor")` chỉ đúng khi chạy từ Godot editor. Lớp này chỉ đặt Foxy tới nơi; Rừng đêm dùng lớp con `NightDebugStart` (dựng cả tiến trình).

@export var start_at := 0:
	set(v):
		start_at = v
## [tên hiển thị, tên checkpoint] hoặc [tên hiển thị, Vector3]; thêm [.., đường dẫn node tính từ màn, tên hàm] nếu tới nơi còn phải
## gọi một hàm (vd map Sa mạc: cho bãi lún sập luôn, khỏi đánh)
@export var points: Array = []


func _validate_property(p: Dictionary) -> void:
	if p.name == "start_at":
		var names := ["Không (chơi tiếp tiến trình đã lưu)"]
		for q: Array in points:
			names.append(str(q[0]).replace(",", " "))
		p.hint = PROPERTY_HINT_ENUM
		p.hint_string = ",".join(names)


static func enabled() -> bool:
	return OS.has_feature("editor")


func _ready() -> void:
	if Engine.is_editor_hint() or not enabled() or start_at <= 0 or start_at > points.size():
		return
	var lv := get_parent()
	if lv and lv.is_inside_tree():
		_go.call_deferred(lv)


func _go(lv: Node) -> void:
	for i in 2:
		await get_tree().physics_frame
	if is_instance_valid(lv) and lv is Level:
		load("res://components/debug/debug_warp.gd").call("go", lv, points[start_at - 1])
