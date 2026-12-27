extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động TitleMenu.
## Đặc tả nguồn: ADR 0004 (UI sở hữu bố cục, không sở hữu nội dung hay luồng) + ADR 0006
## (cột nút cố định của màn hình tiêu đề); hợp đồng ràng buộc của menu được diễn giải trực
## tiếp trong các nhóm check bên dưới: Control modal (mouse_filter STOP) không có Backdrop
## (host sở hữu nền) và không có Center, cột năm nút TexturedActionButton (thêm Chế độ Vô Tận – TICKET-01 Endless) đặt tên/text theo
## đúng thứ tự, kích thước tối thiểu (0, 50) font 30 spacing 10 căn phải (SIZE_SHRINK_END),
## cột neo phải-giữa với offset (-388, -36, -48, 254) nên cột rộng 340 và đỉnh cột ở H/2 - 36,
## tra cứu nút qua get_button.
## Chạy: godot --headless --path . --script res://tests/title_menu_autotest.gd


func _initialize() -> void:
	_run.call_deferred()


## Đặt canvas 1152 x `height` rồi đối chiếu bố cục neo phải-giữa: custom_minimum_size (0, 50),
## spacing 10, cột rộng 340 đặt tại x = 764 (cách mép phải 48), đỉnh cột H/2 - 36, các nút căn phải
## trong cột.
func check_column_at(height: int, expected_top: float) -> void:
	root.size = Vector2i(1152, height)
	await frames(2)
	check(menu.get_viewport_rect().size == Vector2(1152.0, float(height)),
		"canvas %d: viewport đúng 1152x%d (thực tế %s)" % [height, height, menu.get_viewport_rect().size])
	var cms_ok := buttons.size() == NAMES.size()
	var align_ok := buttons.size() == NAMES.size()
	var height_ok := buttons.size() == NAMES.size()
	var gap_ok := buttons.size() == NAMES.size()
	var first_size := Vector2.ZERO
	for i in buttons.size():
		var b := buttons[i]
		if b == null:
			cms_ok = false
			align_ok = false
			height_ok = false
			continue
		if first_size == Vector2.ZERO:
			first_size = b.size
		if not b.custom_minimum_size.is_equal_approx(Vector2(0, 50)):
			cms_ok = false
		if absf(b.position.x + b.size.x - 340.0) > 1.0:
			align_ok = false
		if b.size.y < 50.0:
			height_ok = false
		if i > 0:
			var prev := buttons[i - 1]
			if prev == null or absf(b.position.y - (prev.position.y + prev.size.y) - 10.0) > 1.0:
				gap_ok = false
	check(cms_ok, "canvas %d: custom_minimum_size năm nút = (0, 50)" % height)
	check(align_ok, "canvas %d: năm nút căn phải trong cột 340 (thực tế %s)" % [height, first_size])
	check(height_ok, "canvas %d: năm nút cao tối thiểu 50 (thực tế %.1f)" % [height, first_size.y])
	check(gap_ok, "canvas %d: khoảng cách giữa các nút = 10" % height)
	check(absf(column.size.x - 340.0) <= 1.0,
		"canvas %d: cột rộng 340 (thực tế %.1f)" % [height, column.size.x])
	check(absf(column.position.x - 764.0) <= 1.0,
		"canvas %d: cột neo phải, x = 764 (thực tế %.1f)" % [height, column.position.x])
	check(absf(column.position.y - expected_top) <= 1.0,
		"canvas %d: đỉnh cột = H/2 - 36 = %.1f (thực tế %.1f)" % [height, expected_top, column.position.y])
	var first_top := -1.0
	if not buttons.is_empty():
		first_top = buttons[0].position.y
	check(absf(first_top) <= 1.0, "canvas %d: nút đầu bám đỉnh cột (y = %.1f)" % [height, first_top])


func _run() -> void:
	# Harness facts: tắt content scale để canvas unit = pixel, rồi đặt size chính xác.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)

	var packed: PackedScene = load("res://ui/title/title_menu.tscn")
	check(packed != null, "load được ui/title/title_menu.tscn")
	if packed == null:
		_report_and_quit()
		return
	menu = packed.instantiate() as TitleMenu
	root.add_child(menu)
	await frames(2)

	var column_ref := menu.get_node_or_null("ButtonColumn")
	column = column_ref as VBoxContainer
	buttons.clear()
	if column != null:
		for child in column.get_children():
			buttons.append(child as TexturedActionButton)

	print("[1] Cấu trúc scene")
	check(menu != null, "gốc scene là TitleMenu extends Control")
	check(menu.mouse_filter == Control.MOUSE_FILTER_STOP, "root mouse_filter = STOP (menu modal với thứ phía sau)")
	check(menu.get_node_or_null("Backdrop") == null, "không có Backdrop trong component (host sở hữu nền)")
	check(menu.get_node_or_null("Center") == null, "không có Center (bố cục cũ, đã bỏ)")
	check(column != null, "ButtonColumn là VBoxContainer con trực tiếp của root")
	check(menu.get_node_or_null("%ButtonColumn") == column, "ButtonColumn đăng ký unique name (%ButtonColumn)")
	check(column != null and column.anchor_left == 1.0 and column.anchor_top == 0.5
		and column.anchor_right == 1.0 and column.anchor_bottom == 0.5,
		"cột neo phải-giữa (anchor_left/right = 1.0, top/bottom = 0.5)")
	check(column != null and column.offset_left == -388.0 and column.offset_top == -36.0
		and column.offset_right == -48.0 and column.offset_bottom == 254.0,
		"offset cột = (-388, -36, -48, 254) nên đỉnh cột ở H/2 - 36")
	check(column != null and column.get_theme_constant("separation") == 10, "separation của cột là 10")
	check(buttons.size() == NAMES.size(), "cột chứa đúng năm nút (thực tế %d)" % buttons.size())
	var all_buttons := all_valid(buttons)
	var names_ok := buttons.size() == NAMES.size()
	var texts_ok := buttons.size() == NAMES.size()
	var font_ok := buttons.size() == NAMES.size()
	for i in buttons.size():
		if buttons[i] == null or buttons[i].name != NAMES[i]:
			names_ok = false
		if buttons[i] == null or buttons[i].text != TEXTS[i]:
			texts_ok = false
		if buttons[i] == null or buttons[i].get_theme_font_size(&"font_size") != 30:
			font_ok = false
	check(all_buttons, "năm con của cột đều là instance TexturedActionButton")
	check(names_ok, "tên node theo đúng thứ tự NewGame/Continue/EndlessMode/Settings/Exit")
	check(texts_ok, "text theo đúng thứ tự Chơi mới/Tiếp tục/Chế độ Vô Tận/Cài đặt/Thoát")
	check(font_ok, "năm nút dùng font size 30")
	var flags_ok := buttons.size() == NAMES.size()
	var enabled_ok := buttons.size() == NAMES.size()
	for b in buttons:
		if b == null:
			continue
		if b.size_flags_horizontal != Control.SIZE_SHRINK_END or b.size_flags_vertical != Control.SIZE_FILL:
			flags_ok = false
		if b.disabled:
			enabled_ok = false
	check(flags_ok, "năm nút giữ SIZE_SHRINK_END ngang và SIZE_FILL dọc")
	check(enabled_ok, "không nút nào bị set disabled (acceptance 8 phần scene)")

	print("[2] Export mặc định theo bố cục neo phải")
	check(menu.button_size == Vector2(0, 50), "button_size mặc định (0, 50)")
	check(menu.button_spacing == 10, "button_spacing mặc định 10")

	print("[3] Bố cục neo phải: đỉnh cột = H/2 - 36")
	await check_column_at(648, 288.0)
	await check_column_at(720, 324.0)
	await check_column_at(400, 164.0)
	await check_column_at(280, 104.0)

	print("[4] get_button tra cứu theo tên")
	var new_game := menu.get_button(&"NewGameButton")
	check(new_game != null and new_game == buttons[0], "get_button(&\"NewGameButton\") trả đúng instance")
	check(menu.get_button(&"NotExistButton") == null, "tên không tồn tại → null")
	check(menu.get_button(&"ButtonColumn") == null, "node không phải TexturedActionButton → null")

	print("[5] button_spacing đổi được qua setter")
	root.size = Vector2i(1152, 648)
	await frames(2)
	menu.button_spacing = 24
	await frames(2)
	check(column.get_theme_constant("separation") == 24, "override separation theo button_spacing mới (24)")
	var gap_ok := buttons.size() == NAMES.size()
	for i in buttons.size():
		if i == 0:
			continue
		if buttons[i] == null or buttons[i - 1] == null:
			gap_ok = false
			continue
		var gap := buttons[i].position.y - (buttons[i - 1].position.y + buttons[i - 1].size.y)
		if absf(gap - 24.0) > 1.0:
			gap_ok = false
	check(gap_ok, "khoảng cách giữa các nút cập nhật theo spacing mới (24)")
	menu.button_spacing = 10
	await frames(2)
	check(column.get_theme_constant("separation") == 10, "trả lại spacing 10 qua setter")

	print("[6] button_size đổi được qua setter")
	menu.button_size = Vector2(280, 54)
	await frames(2)
	var size_ok := buttons.size() == NAMES.size()
	for b in buttons:
		if b == null or not b.custom_minimum_size.is_equal_approx(Vector2(280, 54)):
			size_ok = false
	check(size_ok, "custom_minimum_size theo button_size mới (280, 54)")
	menu.button_size = Vector2(0, 50)
	await frames(2)
	var restored_size_ok := buttons.size() == NAMES.size()
	for b in buttons:
		if b == null or not b.custom_minimum_size.is_equal_approx(Vector2(0, 50)):
			restored_size_ok = false
	check(restored_size_ok, "trả lại button_size (0, 50)")

	print("[7] Đổi thứ tự năm nút: khoảng cách vẫn 10, cột vẫn ở H/2 - 36")
	var last := NAMES.size() - 1
	column.move_child(buttons[last], 0)
	await frames(2)
	var expected_order: Array[StringName] = [&"ExitButton", &"NewGameButton", &"ContinueButton", &"EndlessModeButton", &"SettingsButton"]
	var reordered: Array[TexturedActionButton] = []
	for child in column.get_children():
		reordered.append(child as TexturedActionButton)
	# Guard null gom về một predicate: đủ năm con và không phần tử nào cast thất bại.
	var four_valid := reordered.size() == NAMES.size() and all_valid(reordered)
	var order_ok := four_valid
	var reorder_gap_ok := four_valid
	for i in reordered.size():
		var child := reordered[i]
		if child == null:
			continue
		if child.name != expected_order[i]:
			order_ok = false
		if i > 0:
			var prev := reordered[i - 1]
			if prev == null or absf(child.position.y - (prev.position.y + prev.size.y) - 10.0) > 1.0:
				reorder_gap_ok = false
	check(order_ok, "thứ tự con đổi thành Exit/NewGame/Continue/EndlessMode/Settings")
	check(reorder_gap_ok, "sau khi đổi thứ tự khoảng cách giữa các nút vẫn 10")
	check(absf(column.position.y - 288.0) <= 1.0, "cột vẫn ở đỉnh H/2 - 36 = 288 sau khi đổi thứ tự")
	column.move_child(buttons[last], last)
	await frames(2)
	var restored_order := column.get_child_count() == NAMES.size()
	for i in buttons.size():
		var child := column.get_children()[i] as TexturedActionButton
		if child == null or child.name != NAMES[i]:
			restored_order = false
	check(restored_order, "trả lại thứ tự gốc NewGame/Continue/EndlessMode/Settings/Exit")

	menu.free()
	_report_and_quit()
