extends Control

## Bản đồ thế giới (GDD 8.1, 8.3) – bản rút gọn: 10 màn theo GDD 6.2 xếp thành lưới.
## Lúc đầu chỉ mở màn 1; hoàn thành màn nào thì mở màn kế tiếp.
## Ô đã mở: bấm để vào màn, ghi trạng thái khu vực "Bị chiếm" / "Đã hồi sinh" (đã hoàn thành).
## Ô khóa: mờ, có biểu tượng ổ khóa. Màn chưa làm: báo "sắp ra mắt".

const SILHOUETTE := preload("res://ui/common/forest_silhouette.gd")

var tiles: Array[Button] = []
var back_button: Button
var _toast: Label
var _toast_left := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UITheme.backdrop())
	var trees := SILHOUETTE.new()
	trees.set_anchors_preset(Control.PRESET_FULL_RECT)
	trees.modulate = Color(1, 1, 1, 0.6)
	add_child(trees)

	var title := UITheme.label("Bản đồ thế giới", 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 36
	add_child(title)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	center.add_child(grid)
	for i in GameManager.LEVELS.size():
		var tile := _make_tile(i)
		grid.add_child(tile)
		tiles.append(tile)

	back_button = UITheme.button("Về menu chính", false, Vector2(220, 48), 22)
	back_button.anchor_top = 1.0
	back_button.anchor_bottom = 1.0
	back_button.offset_left = 28
	back_button.offset_right = 248
	back_button.offset_top = -72
	back_button.offset_bottom = -24
	back_button.pressed.connect(GameManager.go_to_title)
	add_child(back_button)

	_toast = UITheme.label("", 24, UITheme.PANEL_BORDER)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_top = -120
	add_child(_toast)

	GameManager.progress_changed.connect(_refresh)
	_refresh()
	tiles[_last_unlocked()].grab_focus.call_deferred()


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.modulate.a = clampf(_toast_left / 0.4, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		GameManager.go_to_title()


func _make_tile(index: int) -> Button:
	var b := UITheme.button("", true, Vector2(150, 150), 22)
	b.pressed.connect(_on_tile_pressed.bind(index))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var lock := LockIcon.new()
	lock.name = "Lock"
	lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(lock)
	var code := UITheme.label("", 38, UITheme.TEXT_DARK, false)
	code.name = "Code"
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(code)
	var level_name := UITheme.label("", 17, UITheme.TEXT_DARK, false)
	level_name.name = "LevelName"
	level_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_name.custom_minimum_size = Vector2(130, 0)
	col.add_child(level_name)
	var status := UITheme.label("", 15, UITheme.TEXT_DARK, false)
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(status)
	return b


func _refresh() -> void:
	for i in tiles.size():
		var tile := tiles[i]
		var data: Dictionary = GameManager.LEVELS[i]
		var unlocked := GameManager.is_level_unlocked(i)
		var code: Label = tile.find_child("Code", true, false)
		var level_name: Label = tile.find_child("LevelName", true, false)
		tile.disabled = not unlocked
		tile.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
		var fg := UITheme.TEXT_DARK if unlocked else Color(0.7, 0.68, 0.65)
		tile.find_child("Lock", true, false).visible = not unlocked
		code.visible = unlocked
		code.text = data["code"]
		code.add_theme_color_override("font_color", fg)
		level_name.text = data["name"] if unlocked else "Chưa mở khóa"
		level_name.add_theme_color_override("font_color", fg)
		var status: Label = tile.find_child("Status", true, false)
		var done := GameManager.is_level_completed(i)
		status.visible = unlocked
		status.text = "Đã hồi sinh" if done else "Bị chiếm"
		status.add_theme_color_override("font_color", Color(0.12, 0.38, 0.2) if done else Color(0.45, 0.12, 0.3))
		tile.tooltip_text = "%s – %s" % [data["code"], data["name"]]


func _on_tile_pressed(index: int) -> void:
	if not GameManager.is_level_unlocked(index):
		return
	if not GameManager.start_level(index):
		_show_toast("Màn %s – %s: sắp ra mắt!" % [GameManager.LEVELS[index]["code"], GameManager.LEVELS[index]["name"]])


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = 2.5
	_toast.modulate.a = 1.0


func _last_unlocked() -> int:
	return clampi(GameManager.unlocked_count - 1, 0, tiles.size() - 1)


## Biểu tượng ổ khóa vẽ bằng hình (font mặc định không có emoji).
class LockIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(40, 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(0.78, 0.76, 0.72)
		draw_arc(Vector2(20, 19), 11.0, PI, TAU, 18, c, 5.0, true)
		draw_line(Vector2(9, 19), Vector2(9, 24), c, 5.0)
		draw_line(Vector2(31, 19), Vector2(31, 24), c, 5.0)
		draw_rect(Rect2(4, 22, 32, 22), c)
		draw_circle(Vector2(20, 31), 3.5, Color(0.32, 0.31, 0.3))
		draw_rect(Rect2(18.5, 32, 3, 6), Color(0.32, 0.31, 0.3))
