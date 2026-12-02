class_name KeybindOverlay
extends Control

## Bảng đổi phím (GDD 8.3).
## THỤ ĐỘNG: scene là đặc tả danh sách hành động và hai hàng phím cố định.
## Chỉ nhận chữ phím host đẩy xuống từng KeybindRow qua `set_binding()` và thông báo trùng
## phím qua `set_notice()`; không đọc manager, không nối signal, không xử lý bàn phím, không tạo control.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal của control con).

@onready var rows: VBoxContainer = $Center/Panel/Content/Scroll/Pad/Rows
@onready var notice: Label = $Center/Panel/Content/Notice
@onready var reset_button: TexturedActionButton = $Center/Panel/Content/Buttons/Reset
@onready var done_button: TexturedActionButton = $Center/Panel/Content/Buttons/Done


## Hiện thông báo trùng phím host đẩy xuống (ví dụ hành động đang giữ phím); chuỗi rỗng thì ẩn.
func set_notice(text: String) -> void:
	notice.text = text
	notice.visible = not text.is_empty()


## Trả hàng của `action`, hoặc null nếu danh sách không có hành động đó.
func get_row(action: StringName) -> KeybindRow:
	for child in rows.get_children():
		var row := child as KeybindRow
		if row != null and row.action == action:
			return row
	return null
