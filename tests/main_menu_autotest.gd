extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động MainMenu.
## Đặc tả nguồn: brain/tracks/main-menu/plan.md — bản nháp CHƯA commit (thư mục brain/ nằm ngoài git nên
## teammate không thấy file); hợp đồng ràng buộc của menu được diễn giải trực tiếp trong các
## nhóm check bên dưới: Control modal (mouse_filter STOP) với Backdrop IGNORE, cột bốn nút
## TexturedActionButton đặt tên/text theo đúng thứ tự, kích thước nút tính theo chiều cao
## canvas (ratio 0.1, min width 115, spacing 12) luôn 16:9 trong một pixel, căn giữa trừ khi
## cột tràn, tra cứu nút qua get_button.
## Chạy: godot --headless --path . --script res://tests/main_menu_autotest.gd
## Tự động được phần headless của menu-side acceptance 1, 3, 4, 5, 13; phần cần editor
## viewport thật (preview 296 px khi mở scene trong editor) để lại kiểm tra tay.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Harness facts: tắt content scale để canvas unit = pixel, rồi đặt size chính xác.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	var packed: PackedScene = load("res://ui/main_menu/main_menu.tscn")
	check(packed != null, "load được ui/main_menu/main_menu.tscn")
	if packed == null:
		_report_and_quit()
		return
	menu = packed.instantiate() as MainMenu
	root.add_child(menu)
	await frames(2)

	var column_ref := menu.get_node_or_null("Center/ButtonColumn")
	column = column_ref as VBoxContainer
	buttons.clear()
	if column != null:
		for child in column.get_children():
			buttons.append(child as TexturedActionButton)

	print("[1] Cấu trúc scene (acceptance 1)")
	check(menu != null, "gốc scene là MainMenu extends Control")
	check(menu.mouse_filter == Control.MOUSE_FILTER_STOP, "root mouse_filter = STOP (menu modal với thứ phía sau)")
	var backdrop := menu.get_node_or_null("Backdrop") as ColorRect
	check(backdrop != null, "Backdrop là ColorRect con root")
	check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Backdrop mouse_filter = IGNORE")
	check(backdrop.color.is_equal_approx(Color(0.0, 0.0, 0.0, 0.85)),
		"Backdrop là lớp phủ tối ~85%% (color = %s)" % backdrop.color)
	check(backdrop.anchor_left == 0.0 and backdrop.anchor_top == 0.0
		and backdrop.anchor_right == 1.0 and backdrop.anchor_bottom == 1.0,
		"Backdrop full rect")
	var center := menu.get_node_or_null("Center") as CenterContainer
	check(center != null, "Center là CenterContainer")
	check(center.anchor_left == 0.0 and center.anchor_top == 0.0
		and center.anchor_right == 1.0 and center.anchor_bottom == 1.0,
		"Center full rect")
	check(column != null, "ButtonColumn là VBoxContainer dưới Center")
	check(menu.get_node("%ButtonColumn") == column, "ButtonColumn đăng ký unique name (%ButtonColumn)")
	check(column.get_theme_constant("separation") == 12, "separation mặc định của cột là 12")
	check(buttons.size() == 4, "cột chứa đúng bốn nút (thực tế %d)" % buttons.size())
	var all_buttons := all_valid(buttons)
	var names_ok := buttons.size() == 4
	var texts_ok := buttons.size() == 4
	for i in buttons.size():
		if buttons[i] == null or buttons[i].name != NAMES[i]:
			names_ok = false
		if buttons[i] == null or buttons[i].text != TEXTS[i]:
			texts_ok = false
	check(all_buttons, "bốn con của cột đều là instance TexturedActionButton")
	check(names_ok, "tên node theo đúng thứ tự NewGame/Continue/Settings/Exit")
	check(texts_ok, "text theo đúng thứ tự New Game/Continue/Settings/Exit")
	var flags_ok := buttons.size() == 4
	var enabled_ok := buttons.size() == 4
	for b in buttons:
		if b == null:
			continue
		if b.size_flags_horizontal != Control.SIZE_FILL or b.size_flags_vertical != Control.SIZE_FILL:
			flags_ok = false
		if b.disabled:
			enabled_ok = false
	check(flags_ok, "bốn nút giữ SIZE_FILL cả hai trục")
	check(enabled_ok, "không nút nào bị set disabled (acceptance 8 phần scene)")

	print("[2] Export mặc định theo spec")
	check(menu.button_height_ratio == 0.1, "button_height_ratio mặc định 0.1")
	check(menu.button_min_width == 115.0, "button_min_width mặc định 115.0")
	check(menu.button_spacing == 12, "button_spacing mặc định 12")

	print("[3] Kích thước theo chiều cao canvas — bảng worked-values (acceptance 3, 4, 5)")
	# Chiều cao cột: mốc 296 / 324 là giá trị ĐÃ làm tròn, canvas 864 neo giá trị CHƯA làm
	# tròn 381.6 của spec với biên 3 px — quy tắc làm tròn của spec xem trong doc của
	# `check_height` (tests/ui_autotest_base.gd).
	await check_height(648, Vector2(115.2, 64.8), 296.0)
	await check_height(720, Vector2(128.0, 72.0), 324.0)
	await check_height(864, Vector2(153.6, 86.4), 381.6, 3.0)
	await check_height(400, Vector2(115.0, 64.6875), 296.0)
	await check_height(300, Vector2(115.0, 64.6875), 296.0)
	await check_height(280, Vector2(115.0, 64.6875), 296.0)

	print("[4] Resize chạy lại layout cả hai chiều (acceptance 4, 5)")
	await check_height(648, Vector2(115.2, 64.8), 296.0)

	print("[5] get_button tra cứu theo tên (acceptance 13)")
	var new_game := menu.get_button(&"NewGameButton")
	check(new_game != null and new_game == buttons[0], "get_button(&\"NewGameButton\") trả đúng instance")
	check(menu.get_button(&"NotExistButton") == null, "tên không tồn tại → null")
	check(menu.get_button(&"Backdrop") == null, "node không phải TexturedActionButton → null")

	print("[6] button_spacing đổi được qua refresh_layout")
	menu.button_spacing = 24
	menu.refresh_layout()
	await frames(2)
	check(column.get_theme_constant("separation") == 24, "override separation theo button_spacing mới (24)")
	var exp_column := 4.0 * buttons[0].custom_minimum_size.y + 3.0 * 24.0
	check(absf(column.size.y - exp_column) <= 1.0,
		"chiều cao cột cập nhật theo spacing mới (kỳ vọng ~%.1f, thực tế %.1f)" % [exp_column, column.size.y])
	menu.button_spacing = 12
	menu.refresh_layout()
	await frames(2)
	check(column.get_theme_constant("separation") == 12, "trả lại spacing 12 qua refresh_layout")

	menu.free()
	_report_and_quit()
