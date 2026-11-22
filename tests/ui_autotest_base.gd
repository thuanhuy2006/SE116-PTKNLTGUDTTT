extends SceneTree

## Cơ sở chung cho các autotest UI (textured_action_button, main_menu, ui_acceptance): bộ đếm
## PASS/FAIL, `check`, `frames`, `make_texture`, predicate `all_valid`, hàm đối chiếu chiều cao
## `check_height` (gồm cả kiểm tra khoảng cách giữa các hàng) và phần báo cáo kết thúc. Suite
## con viết `extends "res://tests/ui_autotest_base.gd"` rồi tự định nghĩa `_initialize()` /
## `_run()` của mình.
## Đặc tả nguồn: brain/tracks/main-menu/plan.md — bản nháp CHƯA commit (thư mục brain/ nằm ngoài git nên
## teammate không thấy file); hợp đồng ràng buộc nằm trong các nhóm check của từng suite con.

var failures: Array[String] = []
var passes: int = 0

## Trạng thái harness cho `check_height`; suite không dùng tới thì bỏ mặc null / rỗng.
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


func make_texture(width: int, height: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_empty(width, height, false, Image.FORMAT_RGBA8))


## Mọi phần tử của danh sách đều khác null — predicate gom các guard null lặp lại trong suite.
func all_valid(list: Array) -> bool:
	for item in list:
		if item == null:
			return false
	return true


## Đặt canvas về 1152 x `height`, chờ layout xong rồi đối chiếu bảng worked-values của spec:
## kích thước nút đúng công thức (±1 px làm tròn), 16:9 trong một pixel, spacing đúng, cột
## cao đúng mốc và được căn giữa (trừ canvas 280 — cột tràn, bám đỉnh theo spec).
##
## Chiều cao cột: bảng worked-values của spec ghi cả giá trị CHƯA làm tròn (295.2 / 294.75 /
## 381.6) lẫn mốc đã làm tròn (296 / 296 / —). Quy tắc làm tròn của spec (đoạn "Godot rounds
## control sizes to whole pixels inside containers" ngay sau bảng): engine làm tròn kích thước
## từng control về số nguyên pixel bên trong container, nên hàng 64.8 / 64.6875 / 86.4 đo được
## 65 / 65 / 87 → cột 4 hàng + 3×12 spacing đo được 296 / 296 / 384. Cột được đối chiếu qua đạo
## thức từ hàng đo được rồi so với mốc `expected_column` theo biên `column_tolerance`: các mốc
## đã làm tròn (296, 324) dùng ±1 px mặc định; canvas 864 neo giá trị chưa làm tròn 381.6 của
## spec với biên 3 px. Căn giữa cũng tính từ chiều cao cột đo được.
func check_height(height: int, expected_button: Vector2, expected_column: float,
		column_tolerance: float = 1.0) -> void:
	root.size = Vector2i(1152, height)
	await frames(2)
	check(menu.get_viewport_rect().size == Vector2(1152.0, float(height)),
		"canvas %d: viewport đúng 1152x%d (thực tế %s)" % [height, height, menu.get_viewport_rect().size])
	var cms_ok := true
	var size_ok := true
	var ratio_ok := true
	var gap_ok := true
	for i in buttons.size():
		var b := buttons[i]
		if b == null:
			cms_ok = false
			size_ok = false
			ratio_ok = false
			continue
		if not b.custom_minimum_size.is_equal_approx(expected_button):
			cms_ok = false
		if absf(b.size.x - expected_button.x) > 1.0 or absf(b.size.y - expected_button.y) > 1.0:
			size_ok = false
		if absf(b.size.y - b.size.x * 9.0 / 16.0) > 1.0:
			ratio_ok = false
		if i > 0:
			var prev := buttons[i - 1]
			if prev != null:
				var gap := b.position.y - (prev.position.y + prev.size.y)
				if absf(gap - float(menu.button_spacing)) > 1.0:
					gap_ok = false
	check(cms_ok, "canvas %d: custom_minimum_size bốn nút = %s (công thức 16:9)" % [height, expected_button])
	check(size_ok, "canvas %d: bốn nút được đặt ~%s sau làm tròn (thực tế %s)" % [height, expected_button, buttons[0].size])
	check(ratio_ok, "canvas %d: bốn nút 16:9 trong một pixel" % height)
	check(gap_ok, "canvas %d: khoảng cách giữa các nút = %d" % [height, menu.button_spacing])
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
