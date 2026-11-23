extends SceneTree

## Cơ sở chung cho các autotest UI (textured_action_button, title_menu, ui_acceptance): bộ đếm
## PASS/FAIL, `check`, `frames`, `make_texture`, predicate `all_valid`, trạng thái harness dùng
## chung (menu, cột nút, bốn nút) và phần báo cáo kết thúc. Suite con viết
## `extends "res://tests/ui_autotest_base.gd"` rồi tự định nghĩa `_initialize()` / `_run()` của mình.
## Hợp đồng ràng buộc nằm trong các nhóm check của từng suite con.

var failures: Array[String] = []
var passes: int = 0

## Trạng thái harness của các suite menu; suite không dùng tới thì bỏ mặc null / rỗng.
var menu: TitleMenu
var column: VBoxContainer
var buttons: Array[TexturedActionButton] = []

const NAMES: Array[StringName] = [&"NewGameButton", &"ContinueButton", &"SettingsButton", &"ExitButton"]
const TEXTS: Array[String] = ["Chơi mới", "Tiếp tục", "Cài đặt", "Thoát"]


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


func _report_and_quit() -> void:
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)
