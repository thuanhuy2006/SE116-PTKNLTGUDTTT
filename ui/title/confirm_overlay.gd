class_name ConfirmOverlay
extends Control

## Hộp xác nhận "Chơi mới" khi đã có tiến trình.
## THỤ ĐỘNG: chỉ dựng bố cục; không đọc autoload, không nối signal, không xử lý input,
## không tạo control. Scene là đặc tả: Dim, Center, Panel, lời nhắn, hai nút xác nhận / hủy.
## Host quyết định hiện / ẩn và nối signal của confirm_button / cancel_button.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal control con).

@onready var confirm_button: TexturedActionButton = %ConfirmButton
@onready var cancel_button: TexturedActionButton = %CancelButton
