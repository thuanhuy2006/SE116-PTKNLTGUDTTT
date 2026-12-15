class_name TouchLayoutOverlay
extends Control

## Bảng tùy chỉnh vị trí và kích cỡ nút cảm ứng (giống Liên Quân / PUBGM).
## THỤ ĐỘNG: chỉ giữ tham chiếu node và cập nhật hiển thị do OptionsScreen đẩy xuống;
## không đọc autoload, không nối signal, không xử lý input.

@onready var preview_controls: TouchControls = %PreviewControls
@onready var canvas: Control = %Canvas
@onready var selection_frame: Panel = %SelectionFrame
@onready var selected_label: Label = %SelectedLabel
@onready var size_slider: HSlider = %SizeSlider
@onready var size_value_label: Label = %SizeValue
@onready var reset_button: TexturedActionButton = %ResetButton
@onready var cancel_button: TexturedActionButton = %CancelButton
@onready var apply_button: TexturedActionButton = %ApplyButton


func set_selected_display(title: String, scale_pct: int, rect: Rect2) -> void:
	selected_label.text = title
	size_value_label.text = "%d%%" % scale_pct
	size_slider.set_value_no_signal(float(scale_pct))
	update_selection_rect(rect, scale_pct)


func update_selection_rect(rect: Rect2, scale_pct: int) -> void:
	size_value_label.text = "%d%%" % scale_pct
	if rect.has_area():
		selection_frame.position = rect.position - Vector2(6.0, 6.0)
		selection_frame.size = rect.size + Vector2(12.0, 12.0)
		selection_frame.visible = true
	else:
		selection_frame.visible = false


func clear_selection_display(placeholder: String = "Chạm nút để chỉnh") -> void:
	selected_label.text = placeholder
	size_value_label.text = "100%"
	size_slider.set_value_no_signal(100.0)
	selection_frame.visible = false
