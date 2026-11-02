extends SceneTree

## Kiểm tra tự động MainMenu.
## Đặc tả nguồn: brain/UI_plan.md — bản nháp CHƯA commit (thư mục brain/ nằm ngoài git nên
## teammate không thấy file); hợp đồng ràng buộc của menu được diễn giải trực tiếp trong các
## nhóm check bên dưới: Control modal (mouse_filter STOP) với Backdrop IGNORE, cột bốn nút
## TexturedActionButton đặt tên/text theo đúng thứ tự, kích thước nút tính theo chiều cao
## canvas (ratio 0.1, min width 115, spacing 12) luôn 16:9 trong một pixel, căn giữa trừ khi
## cột tràn, tra cứu nút qua get_button.
## Chạy: godot --headless --path . --script res://tests/main_menu_autotest.gd
## Tự động được phần headless của menu-side acceptance 1, 3, 4, 5, 13; phần cần editor
## viewport thật (preview 296 px khi mở scene trong editor) để lại kiểm tra tay.

var failures: Array[String] = []
var passes: int = 0

var menu: MainMenu
var column: VBoxContainer
var buttons: Array[TexturedActionButton] = []

const NAMES: Array[StringName] = [&"NewGameButton", &"ContinueButton", &"SettingsButton", &"ExitButton"]
const TEXTS: Array[String] = ["New Game", "Continue", "Settings", "Exit"]


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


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
	var all_buttons := true
	var names_ok := buttons.size() == 4
	var texts_ok := buttons.size() == 4
	for i in buttons.size():
		if buttons[i] == null:
			all_buttons = false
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
	# Chiều cao cột: bảng worked-values của spec ghi cả giá trị CHƯA làm tròn (295.2 / 294.75 /
	# 381.6) lẫn mốc đã làm tròn; quy tắc làm tròn của spec (đoạn "Godot rounds control sizes to
	# whole pixels inside containers" ngay sau bảng): engine làm tròn từng control về số nguyên
	# pixel trong container → hàng 64.8 / 64.6875 / 86.4 đo được 65 / 65 / 87 → cột 4 hàng +
	# 3×12 spacing đo được 296 / 296 / 384. Các mốc 296 giữ ±1 px; canvas 864 neo giá trị chưa
	# làm tròn 381.6 của spec với biên 3 px (lệch làm tròn tích lũy 2.4 px).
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


## Đặt canvas về 1152 x `height`, chờ layout xong rồi đối chiếu bảng worked-values của spec:
## kích thước nút đúng công thức (±1 px làm tròn), 16:9 trong một pixel, cột cao đúng mốc,
## và cột được căn giữa (trừ canvas 280 — cột tràn, bám đỉnh theo spec). Chiều cao cột đối
## chiếu qua đạo thức từ hàng đo được (tổng hàng sau làm tròn + spacing) rồi so với mốc
## `expected_column` của spec theo biên `column_tolerance` (±1 px mặc định; canvas 864 neo
## 381.6 chưa làm tròn của spec với biên 3 px — xem quy tắc làm tròn ở comment của [3]).
func check_height(height: int, expected_button: Vector2, expected_column: float,
		column_tolerance: float = 1.0) -> void:
	root.size = Vector2i(1152, height)
	await frames(2)
	check(menu.get_viewport_rect().size == Vector2(1152.0, float(height)),
		"canvas %d: viewport đúng 1152x%d (thực tế %s)" % [height, height, menu.get_viewport_rect().size])
	var cms_ok := true
	var size_ok := true
	var ratio_ok := true
	for b in buttons:
		if b == null:
			continue
		if not b.custom_minimum_size.is_equal_approx(expected_button):
			cms_ok = false
		if absf(b.size.x - expected_button.x) > 1.0 or absf(b.size.y - expected_button.y) > 1.0:
			size_ok = false
		if absf(b.size.y - b.size.x * 9.0 / 16.0) > 1.0:
			ratio_ok = false
	check(cms_ok, "canvas %d: custom_minimum_size bốn nút = %s (công thức 16:9)" % [height, expected_button])
	check(size_ok, "canvas %d: bốn nút được đặt ~%s sau làm tròn (thực tế %s)" % [height, expected_button, buttons[0].size])
	check(ratio_ok, "canvas %d: bốn nút 16:9 trong một pixel" % height)
	# Đạo thức từ hàng đo được: chiều cao cột bằng tổng chiều cao từng hàng SAU khi engine
	# làm tròn về số nguyên pixel, cộng spacing giữa các hàng (quy tắc làm tròn của spec).
	var measured_rows := 0.0
	var measured_count := 0
	for row in buttons:
		if row != null:
			measured_rows += row.size.y
			measured_count += 1
	var derived_column := measured_rows + float(maxi(measured_count - 1, 0)) * float(menu.button_spacing)
	check(absf(column.size.y - derived_column) <= 1.0
		and absf(column.size.y - expected_column) <= column_tolerance,
		"canvas %d: chiều cao cột ~%.1f (tổng %d hàng đo được + spacing = %.1f, thực tế %.1f)" % [height, expected_column, measured_count, derived_column, column.size.y])
	if height == 280:
		var bottom := column.position.y + column.size.y
		check(absf(column.position.y) <= 1.0,
			"canvas 280: cột tràn chiều cao, bám đỉnh không re-center (y = %.1f)" % column.position.y)
		check(absf(bottom - (280.0 + 16.0)) <= 1.0,
			"canvas 280: cột tràn ~16 px dưới đáy viewport (đáy thực tế %.1f)" % bottom)
	else:
		# Căn giữa theo chiều cao cột THỰC TẾ (tổng hàng đã làm tròn + spacing), không theo
		# mốc spec: CenterContainer căn theo kích thước cột đo được.
		var expected_y := (float(height) - derived_column) / 2.0
		check(absf(column.position.y - expected_y) <= 1.0,
			"canvas %d: cột căn giữa, y ≈ %.1f (thực tế %.1f)" % [height, expected_y, column.position.y])


func _report_and_quit() -> void:
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)
