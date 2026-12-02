class_name PreviewArtwork
extends Control

## Ô vẽ hình lớn của nguyên liệu đang chọn trong khung Preview của Túi đồ. Kích thước ô do
## `inventory_ui.tscn` khai. Node do `inventory_ui.tscn` sở hữu (ADR 0004); script chỉ là lớp vẽ:
## host đẩy dữ liệu nguyên liệu đang chọn vào `set_item`, script không đọc game state, không
## dựng node con. Hình vẽ dùng chung `InventorySlot.draw_material_artwork` nên ô Preview và ô
## lưới cùng một nét.

var _data: Dictionary = {}


## Host đẩy nguyên liệu đang chọn vào; Dictionary rỗng là trang trống (không vẽ gì).
func set_item(data: Dictionary) -> void:
	_data = data.duplicate()
	queue_redraw()


## Mã nguyên liệu đang được vẽ ("" khi trang trống) — dùng cho test và cho host kiểm tra nhanh.
func get_drawn_item_id() -> String:
	return String(_data.get("id", ""))


func _draw() -> void:
	if _data.is_empty():
		return
	var rect := Rect2(Vector2(36, 36), size - Vector2(72, 72))
	var icon_type := String(_data.get("icon_type", "amber"))
	var col: Color = _data.get("color", Color("#E88823"))
	var acc: Color = _data.get("accent", Color("#FFD27D"))
	InventorySlot.draw_material_artwork(self, rect, icon_type, col, acc)