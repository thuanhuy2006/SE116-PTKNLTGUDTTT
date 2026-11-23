extends Control

## Menu chính (GDD 8.3): Chơi mới, Tiếp tục, Cài đặt, Thoát – cột nút ở giữa màn hình.
## - Chơi mới: bắt đầu lại từ màn 1 (hỏi xác nhận nếu đang có tiến trình) → Bản đồ thế giới.
## - Tiếp tục: về Bản đồ thế giới với tiến trình đã lưu (mờ đi khi chưa có tiến trình).
## - Cài đặt: âm lượng, đổi phím, toàn màn hình, độ rung.
## - Thoát: đóng trò chơi.

const SILHOUETTE := preload("res://ui/common/forest_silhouette.gd")
# Màn hình tiêu đề sẽ chuyển sang scene sau; nay tạm dựng OptionsScreen bằng code trong _ready.
const OPTIONS_SCREEN := preload("res://ui/options/options_screen.tscn")

var new_game_button: Button
var continue_button: Button
var settings_button: Button
var quit_button: Button
var options_menu: OptionsScreen
var confirm_panel: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UITheme.backdrop())
	var trees := SILHOUETTE.new()
	trees.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(trees)

	var title := UITheme.label("Foxy Adventure", 64, UITheme.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 56
	add_child(title)
	var sub := UITheme.label("Giải cứu các vùng đất khỏi thực thể ngoài hành tinh", 20, UITheme.PANEL_BORDER)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.anchor_left = 0.0
	sub.anchor_right = 1.0
	sub.offset_top = 142
	add_child(sub)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.offset_left = -150
	col.offset_right = 150
	col.offset_top = -60
	col.offset_bottom = 230
	add_child(col)
	new_game_button = _add(col, "Chơi mới", true, _on_new_game)
	continue_button = _add(col, "Tiếp tục", false, GameManager.continue_game)
	settings_button = _add(col, "Cài đặt", false, _open_settings)
	quit_button = _add(col, "Thoát", false, GameManager.quit_game)
	continue_button.disabled = not GameManager.has_progress()

	options_menu = OPTIONS_SCREEN.instantiate() as OptionsScreen
	options_menu.closed.connect(settings_button.grab_focus)
	add_child(options_menu)
	options_menu.hide()
	confirm_panel = _make_confirm()
	add_child(confirm_panel)

	var first := continue_button if not continue_button.disabled else new_game_button
	first.grab_focus.call_deferred()


func _add(parent: Node, text: String, primary: bool, action: Callable) -> Button:
	var b := UITheme.button(text, primary, Vector2(300, 58), 28)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _on_new_game() -> void:
	if GameManager.has_progress():
		confirm_panel.show()
		confirm_panel.find_child("Cancel", true, false).grab_focus()
	else:
		GameManager.new_game()


func _open_settings() -> void:
	options_menu.open()


func _unhandled_input(event: InputEvent) -> void:
	if confirm_panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		confirm_panel.hide()
		new_game_button.grab_focus()


## Hộp xác nhận "Chơi mới" khi đã có tiến trình.
func _make_confirm() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(UITheme.dim_layer())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := UITheme.panel(Vector2(480, 0))
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	p.add_child(col)
	var msg := UITheme.label("Chơi mới sẽ xóa tiến trình đã lưu.\nBạn có chắc không?", 24)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var ok := UITheme.button("Chơi mới", true, Vector2(180, 50), 22)
	ok.name = "Confirm"
	ok.pressed.connect(GameManager.new_game)
	row.add_child(ok)
	var cancel := UITheme.button("Hủy", false, Vector2(180, 50), 22)
	cancel.name = "Cancel"
	cancel.pressed.connect(func() -> void:
		root.hide()
		new_game_button.grab_focus())
	row.add_child(cancel)
	root.visible = false
	return root
