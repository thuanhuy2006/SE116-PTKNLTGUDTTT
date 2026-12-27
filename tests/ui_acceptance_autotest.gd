extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động chấp nhận UI — đi đủ 16 acceptance checks.
## Đặc tả nguồn: ADR 0004 và ADR 0006. Hợp đồng ràng buộc được diễn giải trực tiếp trong 16
## check bên dưới: UI sở hữu bố cục chứ không sở hữu nội dung hay luồng game (không autoload,
## InputMap, change_scene / quit / mouse_mode / pause / save / localization, không input handler,
## không load / preload / add_child, không set disabled, không connect dòng nào), cây scene là
## đặc tả và TexturedActionButton là tool script (texture thấy ngay trong editor), nút cố định
## 300x58 font 28 spacing 14 theo đúng bố cục trước migrate, texture kéo dãn một mảnh, xoá
## texture → flat trở lại, host tự connect qua get_button.
## Component registry quét toàn bộ script menu; host construction scan chứng minh host không
## dựng control, chỉ bản đồ thế giới giữ ngoại lệ lưới runtime.
## Chạy: godot --headless --path . --script res://tests/ui_acceptance_autotest.gd
##
## Phần còn MANUAL (cần editor viewport hoặc chuột thật — không tự động được headless):
## - Check 1: mở title_menu.tscn trong editor và quan sát bằng mắt: năm nút 300x58 có nhãn
##   (Chơi mới màu cam, ba nút còn lại màu xanh), cột nội dung 274 px căn giữa, không Backdrop.
##   Script chỉ tự động cấu trúc + số liệu preview.
## - Check 6: texture hiện ngay trong editor vì TexturedActionButton là tool script; hình texture
##   đổ đầy / kéo dãn nút xem bằng mắt.
## - Check 7: cảm giác nhấn bằng chuột thật: giữ chuột → nền tối đi, thả ra → về màu normal/hover.
## - Check 14: viền focus vẽ ra nhìn thấy được và điều hướng focus bằng bàn phím tay không.
## Phần còn lại của cả 16 checks được tự động bên dưới.

## Năm style phẳng của base textured_action_button.tscn, capture ngay sau khi vào cây
## (trước mọi texture); TitleMenu dùng hai biến thể primary / secondary nên hợp đồng style
## gốc được đối chiếu trên scene base.
var flat_normal: StyleBox
var flat_hover: StyleBox
var flat_pressed: StyleBox
var flat_disabled: StyleBox
var flat_focus: StyleBox

## Bản base dùng cho các check texture / style / focus của hợp đồng TexturedActionButton.
var base_button: TexturedActionButton

## Registry toàn bộ component menu: đường dẫn script, số dòng connect được phép (0), và việc
## script phải là tool script. ui_theme.gd đã nghỉ nên không còn mục nào cho factory.
const COMPONENT_REGISTRY: Array[Dictionary] = [
	{"path": "res://ui/components/textured_action_button.gd", "connects": 0, "tool": true},
	{"path": "res://ui/components/labeled_slider.gd", "connects": 0, "tool": true},
	{"path": "res://ui/components/toggle_row.gd", "connects": 0, "tool": true},
	{"path": "res://ui/components/choice_row.gd", "connects": 0, "tool": true},
	{"path": "res://ui/components/menu_notice.gd", "connects": 0, "tool": true},
	{"path": "res://ui/options/keybind_row.gd", "connects": 0, "tool": true},
	{"path": "res://ui/title/title_menu.gd", "connects": 0, "tool": true},
	{"path": "res://ui/title/confirm_overlay.gd", "connects": 0, "tool": false},
	{"path": "res://ui/title/endless_entry_overlay.gd", "connects": 0, "tool": false},
	{"path": "res://ui/options/options_panel.gd", "connects": 0, "tool": true},
	{"path": "res://ui/options/keybind_overlay.gd", "connects": 0, "tool": false},
	{"path": "res://ui/options/touch_layout_overlay.gd", "connects": 0, "tool": false},
	{"path": "res://ui/level_select/level_tile.gd", "connects": 0, "tool": false},
	{"path": "res://ui/inventory/inventory_ui.gd", "connects": 0, "tool": true},
	{"path": "res://ui/inventory/inventory_slot.gd", "connects": 0, "tool": true},
	{"path": "res://ui/inventory/skill_tree_page.gd", "connects": 0, "tool": true},
	{"path": "res://ui/inventory/skill_node_card.gd", "connects": 0, "tool": true},
	{"path": "res://ui/inventory/skill_icons.gd", "connects": 0, "tool": false},
	{"path": "res://ui/dialogue/dialogue_box.gd", "connects": 0, "tool": true},
	{"path": "res://ui/tutorial/tutorial_overlay.gd", "connects": 0, "tool": true},
	{"path": "res://ui/loading/loading_screen.gd", "connects": 0, "tool": true},
	{"path": "res://ui/loading/loading_bar.gd", "connects": 0, "tool": true, "allow_draw": true},
	{"path": "res://ui/touch/touch_controls.gd", "connects": 0, "tool": true},
	{"path": "res://ui/touch/touch_button.gd", "connects": 0, "tool": true},
	{"path": "res://ui/touch/touch_stick.gd", "connects": 0, "tool": true},
]

## Các script host hợp lệ đặt trong thư mục ui/ theo ADR 0006.
const SANCTIONED_UI_HOSTS: Array[String] = [
	"res://ui/hud/hud_host.gd",
	"res://ui/title/title_screen.gd",
	"res://ui/level_select/level_select.gd",
	"res://ui/options/options_screen.gd",
	"res://ui/touch/touch_host.gd",
]

## Phần UI Chế độ Vô Tận tạm hoãn tới Ticket 11 (sau khi đối chiếu redesign_endless_mode).
const DEFERRED_ENDLESS_UI_PREFIX := "res://ui/endless/"
const DEFERRED_ENDLESS_HUD_SCRIPTS: Array[String] = [
	"res://ui/hud/hud_bar.gd",
	"res://ui/hud/hud_text.gd",
	"res://ui/hud/hud_tile.gd",
]

## Danh sách file cũ đã thu gọn ở Ticket 12 (texture + placeholder + sidecar).
const RETIRED_LEGACY_FILES: Array[String] = [
	"res://assets/ui/title_menu/btn_normal.png",
	"res://assets/ui/title_menu/btn_disabled.png",
	"res://assets/ui/title_menu/btn_hover.png",
	"res://assets/ui/title_menu/btn_pressed.png",
	"res://assets/ui/common/btn_hover_center.png",
	"res://assets/ui/common/btn_pressed_center.png",
	"res://assets/ui/level_select/tile_normal.png",
	"res://assets/ui/level_select/tile_hover.png",
	"res://assets/ui/level_select/tile_pressed.png",
	"res://assets/ui/level_select/tile_disabled.png",
	"res://assets/backgrounds/title_screen_bg.jpg",
	"res://assets/ui/avatar.jpg",
	"res://ui/common/forest_silhouette.gd",
	"res://ui/common/forest_silhouette.gd.uid",
	"res://ui/level_select/lock_icon.gd",
	"res://ui/level_select/lock_icon.gd.uid",
]


func is_word_char(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_"


## Bỏ phần comment (có nhận biết chuỗi '...' và "..." để không cắt cụt dòng chứa mã màu '#...').
func strip_comments(source: String) -> String:
	var out := PackedStringArray()
	for line in source.split("\n"):
		var in_single := false
		var in_double := false
		var escaped := false
		var cut := -1
		for k in line.length():
			var ch := line[k]
			if escaped:
				escaped = false
				continue
			if ch == "\\" and (in_single or in_double):
				escaped = true
				continue
			if ch == "\"" and not in_single:
				in_double = not in_double
				continue
			if ch == "'" and not in_double:
				in_single = not in_single
				continue
			if ch == "#" and not in_single and not in_double:
				cut = k
				break
		out.append(line.substr(0, cut) if cut != -1 else line)
	return "\n".join(out)


## Thu thập đệ quy toàn bộ file .gd dưới thư mục `dir_path` để đối soát registry.
func _collect_gd_files(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var entry := d.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full := dir_path.path_join(entry)
			if d.current_is_dir():
				_collect_gd_files(full, out)
			elif entry.ends_with(".gd"):
				out.append(full)
		entry = d.get_next()
	d.list_dir_end()


## Quét mã nguồn component menu: không autoload, InputMap, game flow (scene / quit / chuột /
## pause / save / localization), không input handler, không dựng cây (load / preload / add_child),
## không gán disabled, không vẽ nền bằng script (trừ loading_bar được phép), không khai báo signal,
## không connect dòng nào.
func check_script_clean(path: String, allowed_connects: int, expect_tool: bool, allow_draw: bool = false) -> void:
	var raw := FileAccess.get_file_as_string(path)
	check(not raw.is_empty(), "đọc được %s" % path)
	if raw.is_empty():
		return
	var src := strip_comments(raw)
	check(src.contains("@tool") == expect_tool,
		"%s: %s tool script" % [path.get_file(), "là" if expect_tool else "không phải"])
	var forbidden: Array[String] = ["GameManager", "AudioManager", "SettingsManager", "SaveManager",
			"EndlessRunManager", "DialogueManager", "DayNight",
			"InputMap", "get_tree", "change_scene", "quit", "mouse_mode", "Input.", "save",
			"paused", "process_mode", "set_disabled", "button_down",
			"pressed.connect", "_input", "_unhandled_input", "_unhandled_key_input",
			"add_child", "load(", "preload("]
	if not allow_draw:
		forbidden.append("func _draw")
	for token: String in forbidden:
		check(not src.contains(token), "%s: không chứa '%s'" % [path.get_file(), token])
	check(not src.contains("UITheme"), "%s: không tham chiếu UITheme đã xoá" % path.get_file())
	var bad_disabled := false
	var bad_tr := false
	var bad_signal := false
	var connect_lines := 0
	for line in src.split("\n"):
		if line.lstrip(" \t").begins_with("signal "):
			bad_signal = true
		var idx := line.find("disabled")
		while idx != -1:
			# "texture_disabled" có '_' trước đó → word char, không phải gán disabled.
			var word_before := idx > 0 and is_word_char(line[idx - 1])
			if not word_before and line.substr(idx + 8).lstrip(" \t").begins_with("="):
				bad_disabled = true
			idx = line.find("disabled", idx + 1)
		idx = line.find("tr(")
		while idx != -1:
			if idx == 0 or not is_word_char(line[idx - 1]):
				bad_tr = true
			idx = line.find("tr(", idx + 1)
		if line.contains("connect("):
			connect_lines += 1
	check(not bad_disabled, "%s: không gán disabled" % path.get_file())
	check(not bad_tr, "%s: không gọi localization tr()" % path.get_file())
	check(not bad_signal, "%s: không khai báo signal riêng" % path.get_file())
	check(connect_lines == allowed_connects,
		"%s: %d dòng connect (component không nối signal nào)" % [path.get_file(), allowed_connects])


## Quét host menu: host chỉ nối signal và điều khiển trạng thái, không dựng control. Bản đồ
## thế giới giữ ngoại lệ hẹp đã ghi ở ADR 0006: add_child + TILE_SCENE.instantiate cho lưới
## runtime. hud_host.gd không phải host menu nên không nằm trong lần quét này.
func check_host_clean(path: String, allow_world_map_tiles: bool) -> void:
	var raw := FileAccess.get_file_as_string(path)
	check(not raw.is_empty(), "đọc được %s" % path)
	if raw.is_empty():
		return
	var src := strip_comments(raw)
	for token: String in ["Control.new", "Label.new", "Button.new"]:
		check(not src.contains(token), "%s: không chứa '%s'" % [path.get_file(), token])
	if allow_world_map_tiles:
		check(src.contains("add_child") and src.contains("TILE_SCENE.instantiate"),
			"%s: chỉ dựng lưới runtime qua add_child + TILE_SCENE.instantiate" % path.get_file())
	else:
		check(not src.contains("add_child"), "%s: không dựng control bằng add_child" % path.get_file())


## Đặt canvas 1152 x `height` rồi đối chiếu bố cục cố định của TitleMenu: custom_minimum_size
## (0, 50), spacing 10, cột rộng 340 neo phải (x = 764, lề phải 48), đỉnh cột H/2 - 36.
func check_fixed_column(height: int, expected_top: float) -> void:
	root.size = Vector2i(1152, height)
	await frames(2)
	check(menu.get_viewport_rect().size == Vector2(1152.0, float(height)),
		"canvas %d: viewport đúng 1152x%d (thực tế %s)" % [height, height, menu.get_viewport_rect().size])
	var cms_ok := buttons.size() == NAMES.size()
	var align_ok := buttons.size() == NAMES.size()
	var gap_ok := buttons.size() == NAMES.size()
	for i in buttons.size():
		var b := buttons[i]
		if b == null:
			cms_ok = false
			align_ok = false
			continue
		if not b.custom_minimum_size.is_equal_approx(Vector2(0, 50)):
			cms_ok = false
		if b.size.x <= 0.0 or b.size.x > column.size.x + 1.0:
			align_ok = false
		if i > 0:
			var prev := buttons[i - 1]
			if prev == null or absf(b.position.y - (prev.position.y + prev.size.y) - 10.0) > 1.0:
				gap_ok = false
	check(cms_ok, "canvas %d: custom_minimum_size năm nút = (0, 50)" % height)
	check(align_ok, "canvas %d: năm nút nằm gọn trong cột rộng 340" % height)
	check(gap_ok, "canvas %d: khoảng cách giữa các nút = 10" % height)
	check(absf(column.size.x - 340.0) <= 1.0,
		"canvas %d: cột rộng 340 (thực tế %.1f)" % [height, column.size.x])
	check(absf(column.position.x - 764.0) <= 1.0,
		"canvas %d: cột neo phải, x = 764 (thực tế %.1f)" % [height, column.position.x])
	check(absf(column.position.y - expected_top) <= 1.0,
		"canvas %d: đỉnh cột = H/2 - 36 = %.1f (thực tế %.1f)" % [height, expected_top, column.position.y])


## Giả lập một cú click chuột trái tại tâm control (nhấn + nhả trong cùng lượt push_input).
func click(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = center
	press.global_position = center
	root.push_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release)


func _initialize() -> void:
	_run.call_deferred()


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

	print("[Check 1] Cấu trúc scene + cột preview (nhìn bằng mắt trong editor để kiểm tra tay)")
	var pre: TitleMenu = packed.instantiate() as TitleMenu
	check(pre != null, "gốc scene là TitleMenu extends Control")
	if pre == null:
		_report_and_quit()
		return
	check(pre.mouse_filter == Control.MOUSE_FILTER_STOP, "root mouse_filter = STOP (menu modal với thứ phía sau)")
	check(pre.get_node_or_null("Backdrop") == null, "component không có Backdrop (host sở hữu nền)")
	check(pre.get_node_or_null("Center") == null, "không có Center (bố cục cũ, đã bỏ)")
	var column_pre := pre.get_node_or_null("ButtonColumn") as VBoxContainer
	check(column_pre != null, "ButtonColumn là VBoxContainer con trực tiếp của root")
	if column_pre == null:
		pre.free()
		_report_and_quit()
		return
	check(column_pre.unique_name_in_owner, "ButtonColumn đăng ký unique name")
	check(column_pre.anchor_left == 1.0 and column_pre.anchor_top == 0.5
		and column_pre.anchor_right == 1.0 and column_pre.anchor_bottom == 0.5,
		"cột neo phải-giữa (anchor_left/right = 1.0, top/bottom = 0.5)")
	check(column_pre.offset_left == -388.0 and column_pre.offset_top == -36.0
		and column_pre.offset_right == -48.0 and column_pre.offset_bottom == 254.0,
		"offset cột = (-388, -36, -48, 254)")
	check(column_pre.get_theme_constant("separation") == 10, "separation mặc định của cột là 10")
	var pre_buttons: Array[TexturedActionButton] = []
	for child in column_pre.get_children():
		pre_buttons.append(child as TexturedActionButton)
	# Guard null gom về một predicate: đủ năm nút và không phần tử nào cast thất bại.
	var all_buttons := pre_buttons.size() == NAMES.size() and all_valid(pre_buttons)
	var names_ok := all_buttons
	var texts_ok := all_buttons
	var flags_ok := all_buttons
	for i in pre_buttons.size():
		var b := pre_buttons[i]
		if b == null:
			continue
		if b.name != NAMES[i]:
			names_ok = false
		if b.text != TEXTS[i]:
			texts_ok = false
		if b.size_flags_horizontal != Control.SIZE_SHRINK_END or b.size_flags_vertical != Control.SIZE_FILL:
			flags_ok = false
	check(all_buttons, "năm con của cột đều là instance TexturedActionButton")
	check(names_ok, "tên node theo đúng thứ tự NewGame/Continue/EndlessMode/Settings/Exit")
	check(texts_ok, "text theo đúng thứ tự Chơi mới/Tiếp tục/Chế độ Vô Tận/Cài đặt/Thoát")
	check(flags_ok, "năm nút giữ SIZE_SHRINK_END ngang và SIZE_FILL dọc")

	print("[Check 2] Preview cố định (0, 50), font 30: cột nội dung 290 px")
	var preview_size_ok := pre_buttons.size() == NAMES.size()
	var preview_font_ok := pre_buttons.size() == NAMES.size()
	for b in pre_buttons:
		if b == null:
			continue
		if b.custom_minimum_size != Vector2(0, 50):
			preview_size_ok = false
		if b.get_theme_font_size(&"font_size") != 30:
			preview_font_ok = false
	check(preview_size_ok, "preview custom_minimum_size của cả năm nút = (0, 50)")
	check(preview_font_ok, "preview font size của cả năm nút = 30")
	var preview_column := 0.0
	for b in pre_buttons:
		if b != null:
			preview_column += b.custom_minimum_size.y
	preview_column += float(NAMES.size() - 1) * float(column_pre.get_theme_constant("separation"))
	check(absf(preview_column - 290.0) <= 0.001,
		"cột preview 5 x 50 + 4 x 10 = 290 px (tính được %.1f)" % preview_column)
	pre.free()

	print("[Check 1b] Cấu trúc sau khi vào cây — unique name, biến thể nút, style phẳng của base")
	menu = packed.instantiate() as TitleMenu
	root.add_child(menu)
	await frames(2)
	column = menu.get_node_or_null("ButtonColumn") as VBoxContainer
	buttons.clear()
	if column != null:
		for child in column.get_children():
			buttons.append(child as TexturedActionButton)
	check(menu.get_node("%ButtonColumn") == column, "tra được %ButtonColumn qua unique name")
	check(buttons.size() == NAMES.size(), "cột vào cây vẫn chứa đúng năm nút")
	var ngb := buttons[0]
	var primary_probe := (load("res://ui/components/primary_action_button.tscn") as PackedScene).instantiate() as TexturedActionButton
	var secondary_probe := (load("res://ui/components/secondary_action_button.tscn") as PackedScene).instantiate() as TexturedActionButton
	root.add_child(primary_probe)
	root.add_child(secondary_probe)
	await frames(1)
	var primary_style := primary_probe.get_theme_stylebox(&"normal") as StyleBoxTexture
	var secondary_style := secondary_probe.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(primary_style != null and primary_style.texture != null
		and primary_style.texture.resource_path == "res://assets/ui/common/btn_primary_9slice.svg"
		and is_equal_approx(primary_style.texture_margin_left, 18.0),
		"biến thể primary dùng bản 9-slice btn_primary_9slice.svg (margin 18, 12, 18, 12)")
	check(secondary_style != null and secondary_style.texture != null
		and secondary_style.texture.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg"
		and is_equal_approx(secondary_style.texture_margin_left, 18.0),
		"biến thể secondary dùng bản 9-slice btn_secondary_9slice.svg (margin 18, 12, 18, 12)")
	base_button = (load("res://ui/components/textured_action_button.tscn") as PackedScene).instantiate() as TexturedActionButton
	root.add_child(base_button)
	await frames(1)
	flat_normal = base_button.get_theme_stylebox(&"normal")
	flat_hover = base_button.get_theme_stylebox(&"hover")
	flat_pressed = base_button.get_theme_stylebox(&"pressed")
	flat_disabled = base_button.get_theme_stylebox(&"disabled")
	flat_focus = base_button.get_theme_stylebox(&"focus")
	check(flat_normal is StyleBoxFlat and flat_hover is StyleBoxFlat
		and flat_pressed is StyleBoxFlat and flat_disabled is StyleBoxFlat,
		"bốn state style của base button là StyleBoxFlat do scene tác giả (fallback xám)")
	check(flat_normal != flat_hover and flat_normal != flat_pressed
		and flat_normal != flat_disabled and flat_hover != flat_pressed
		and flat_hover != flat_disabled and flat_pressed != flat_disabled,
		"bốn StyleBoxFlat là resource riêng biệt")
	check((flat_normal as StyleBoxFlat).bg_color.is_equal_approx(Color(0.30, 0.30, 0.33)),
		"base normal bg = Color(0.30, 0.30, 0.33)")
	check((flat_hover as StyleBoxFlat).bg_color.is_equal_approx(Color(0.38, 0.38, 0.42)),
		"base hover bg = Color(0.38, 0.38, 0.42)")
	check((flat_pressed as StyleBoxFlat).bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"base pressed bg = Color(0.20, 0.20, 0.23)")
	check((flat_disabled as StyleBoxFlat).bg_color.is_equal_approx(Color(0.18, 0.18, 0.18)),
		"base disabled bg = Color(0.18, 0.18, 0.18)")

	print("[Check 3] Chạy ở 1152 x 648: nút (0, 50), spacing 10, đỉnh cột 288")
	await check_fixed_column(648, 288.0)
	check(column.get_theme_constant("separation") == 10, "spacing override của cột là 10")

	print("[Check 4] Canvas cao hơn: bố cục cố định, cột vẫn theo H/2 - 36")
	await check_fixed_column(720, 324.0)

	print("[Check 5] Canvas thấp hơn: cột giữ nguyên anchors, đỉnh cột vẫn theo H/2 - 36")
	await check_fixed_column(400, 164.0)
	await check_fixed_column(280, 104.0)

	print("[Check 6] Hợp đồng texture trên base button (texture trong editor viewport để kiểm tra tay)")
	root.size = Vector2i(1152, 648)
	await frames(2)
	var tex169 := make_texture(320, 180)
	base_button.texture_normal = tex169
	var s_normal := base_button.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(s_normal != null and s_normal.texture == tex169,
		"gắn texture 16:9 → normal thành StyleBoxTexture (style xám biến mất)")
	check(s_normal.modulate_color == Color.WHITE, "normal tint trắng")
	check(s_normal.texture_margin_left == 0 and s_normal.texture_margin_top == 0
		and s_normal.texture_margin_right == 0 and s_normal.texture_margin_bottom == 0,
		"texture margins = 0 (một mảnh, không nine-patch)")
	check(s_normal.axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		and s_normal.axis_stretch_vertical == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH,
		"hai trục AXIS_STRETCH_MODE_STRETCH (đổ đầy, không tile)")
	check(s_normal.region_rect == Rect2(), "region_rect = 0 (dùng nguyên texture)")
	var s_hover := base_button.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s_hover != null and s_hover.texture == tex169
		and s_hover.modulate_color.is_equal_approx(base_button.hover_modulate),
		"hover dùng lại texture_normal, tint = hover_modulate")
	var s_disabled := base_button.get_theme_stylebox(&"disabled") as StyleBoxTexture
	check(s_disabled != null and s_disabled.texture == tex169
		and s_disabled.modulate_color.is_equal_approx(base_button.disabled_modulate),
		"disabled dùng lại texture_normal, tint = disabled_modulate")
	var tex_odd := make_texture(200, 50)
	base_button.texture_normal = tex_odd
	s_normal = base_button.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(s_normal != null and s_normal.texture == tex_odd
		and s_normal.texture_margin_left == 0 and s_normal.texture_margin_top == 0
		and s_normal.axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		and s_normal.axis_stretch_vertical == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		and s_normal.region_rect == Rect2(),
		"texture không 16:9 vẫn kéo dãn một mảnh (không letterbox / crop / tile)")
	var tex_big := make_texture(4000, 2250)
	base_button.texture_normal = tex_big
	check(base_button.get_combined_minimum_size().is_equal_approx(Vector2(115, 65)),
		"texture 4000x2250 không nâng minimum (min thực tế %s)" % base_button.get_combined_minimum_size())
	await frames(2)
	check(absf(base_button.size.x - 115.0) <= 1.0 and absf(base_button.size.y - 65.0) <= 1.0,
		"nút giữ kích thước scene dù texture lớn (thực tế %s)" % base_button.size)
	base_button.texture_normal = tex169
	var probe: TexturedActionButton = (load("res://ui/components/textured_action_button.tscn") as PackedScene).instantiate()
	probe.texture_normal = tex169
	check(probe.get_theme_stylebox(&"normal") is StyleBoxFlat,
		"gắn texture trước _ready vẫn là style phẳng (setter chỉ áp dụng sau _ready, tool script hay không)")
	probe.free()

	print("[Check 7] Feedback nhấn: fallback tối đi, texture thường tối qua pressed_modulate (giữ/thả chuột thật để kiểm tra tay)")
	var s_cb_pressed_tex := secondary_probe.get_theme_stylebox(&"pressed") as StyleBoxTexture
	var s_cb_normal_tex := secondary_probe.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(s_cb_pressed_tex != null and s_cb_normal_tex != null
		and s_cb_pressed_tex.modulate_color.is_equal_approx(secondary_probe.pressed_modulate),
		"secondary 9-slice: pressed tối qua pressed_modulate")
	secondary_probe.texture_normal = null
	var s_cb_pressed := secondary_probe.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var s_cb_normal := secondary_probe.get_theme_stylebox(&"normal") as StyleBoxFlat
	check(s_cb_pressed != null and s_cb_pressed.bg_color.is_equal_approx(Color(0.16, 0.216, 0.184)),
		"secondary khi bỏ texture: pressed flat = Color(0.16, 0.216, 0.184)")
	check(s_cb_pressed != null and s_cb_normal != null and s_cb_pressed.bg_color.r < s_cb_normal.bg_color.r,
		"pressed tối hơn normal — Godot tự chọn style pressed khi giữ, thả ra về normal/hover")
	var base_pressed := flat_pressed as StyleBoxFlat
	check(base_pressed != null and base_pressed.bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"base fallback: pressed flat = Color(0.20, 0.20, 0.23)")
	var s_ng_pressed := base_button.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_ng_pressed != null and s_ng_pressed.texture == tex169
		and s_ng_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"textured không texture_pressed: texture_normal + pressed_modulate 0.8 (tối 20%)")
	var tex_pressed := make_texture(32, 18)
	base_button.texture_pressed = tex_pressed
	s_ng_pressed = base_button.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_ng_pressed.texture == tex_pressed and s_ng_pressed.modulate_color == Color.WHITE,
		"gán texture_pressed → texture riêng thắng, tint trắng (bỏ qua pressed_modulate)")
	base_button.texture_pressed = null
	s_ng_pressed = base_button.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_ng_pressed.texture == tex169 and s_ng_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"xoá texture_pressed → quay lại texture_normal + pressed_modulate")

	print("[Check 8] Nút inert + registry component + host construction scan")
	var disabled_ok := all_valid(buttons)
	for b in buttons:
		if b != null and b.disabled:
			disabled_ok = false
	check(disabled_ok, "cả năm nút disabled = false (không ai set disabled)")
	check(not FileAccess.file_exists("res://ui/ui_theme.gd")
		and not FileAccess.file_exists("res://ui/ui_theme.gd.uid"),
		"ui_theme.gd và .gd.uid đã xoá")
	for entry: Dictionary in COMPONENT_REGISTRY:
		# Ép kiểu tường minh để lỗi registry hiện ra ngay tại đây, không lọt vào check_script_clean.
		check_script_clean(String(entry["path"]), int(entry["connects"]), bool(entry["tool"]), bool(entry.get("allow_draw", false)))
	# Đối soát toàn bộ ui/**.gd trên đĩa với COMPONENT_REGISTRY + HUD COMPONENT_SCRIPTS + hosts + Endless tạm hoãn.
	var known_scripts: Dictionary = {}
	for entry: Dictionary in COMPONENT_REGISTRY:
		known_scripts[String(entry["path"])] = true
	var hud_suite_script := load("res://tests/hud_acceptance_autotest.gd") as Script
	var hud_scripts: Array = hud_suite_script.get("COMPONENT_SCRIPTS") if hud_suite_script != null else []
	check(not hud_scripts.is_empty(), "nạp được danh sách COMPONENT_SCRIPTS từ hud_acceptance_autotest.gd")
	for hp: String in hud_scripts:
		known_scripts[hp] = true
	for hp: String in SANCTIONED_UI_HOSTS:
		known_scripts[hp] = true
	for dp: String in DEFERRED_ENDLESS_HUD_SCRIPTS:
		known_scripts[dp] = true
	var all_ui_gd: Array[String] = []
	_collect_gd_files("res://ui", all_ui_gd)
	var unregistered: Array[String] = []
	for gd_path: String in all_ui_gd:
		if gd_path.begins_with(DEFERRED_ENDLESS_UI_PREFIX):
			continue
		if not known_scripts.has(gd_path):
			unregistered.append(gd_path)
	check(unregistered.is_empty(),
		"toàn bộ script non-host ngoài ui/endless/ đều đã đăng ký (%s)" % str(unregistered))
	var leftover_retired: Array[String] = []
	for rp: String in RETIRED_LEGACY_FILES:
		if FileAccess.file_exists(rp):
			leftover_retired.append(rp)
	check(leftover_retired.is_empty(),
		"đã thu gọn toàn bộ %d file legacy Ticket 12 (%s)" % [RETIRED_LEGACY_FILES.size(), str(leftover_retired)])
	check_host_clean("res://ui/title/title_screen.gd", false)
	check_host_clean("res://ui/options/options_screen.gd", false)
	check_host_clean("res://ui/level_select/level_select.gd", true)

	print("[Check 9] Xoá hết texture → flat trở lại đúng object, pressed_modulate không còn áp dụng")
	base_button.texture_normal = null
	check(base_button.get_theme_stylebox(&"normal") == flat_normal, "normal trả về đúng object flat đã capture")
	check(base_button.get_theme_stylebox(&"hover") == flat_hover, "hover trả về flat")
	check(base_button.get_theme_stylebox(&"pressed") == flat_pressed,
		"pressed trả về flat (pressed_modulate không còn áp dụng)")
	check(base_button.get_theme_stylebox(&"disabled") == flat_disabled, "disabled trả về flat")
	check(base_button.get_theme_stylebox(&"focus") == flat_focus, "focus không bao giờ bị thay")
	check((flat_pressed as StyleBoxFlat).bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"pressed flat giữ nguyên màu tối spec (không còn modulate)")

	print("[Check 10] Không nút nào nối pressed — UI không chứa hành động cứng")
	var connected_ok := true
	for b in buttons:
		if b == null or not b.get_signal_connection_list(&"pressed").is_empty():
			connected_ok = false
	check(connected_ok, "năm nút đều không có connection signal pressed nào")
	for scene_path in ["res://ui/title/title_menu.tscn", "res://ui/components/textured_action_button.tscn"]:
		var tscn := FileAccess.get_file_as_string(scene_path)
		check(not tscn.is_empty() and not tscn.contains("[connection"),
			"%s: scene không nối signal nào" % scene_path.get_file())

	print("[Check 11] Đổi text lúc chạy — property native, clip_text giữ kích thước cố định")
	var old_text := ngb.text
	var min_before := ngb.get_combined_minimum_size()
	check(min_before.y >= 50.0,
		"minimum chiều cao của nút không nhỏ hơn 50 (thực tế %s)" % min_before)
	ngb.text = "Bắt đầu"
	check(ngb.text == "Bắt đầu", "text đổi được lúc chạy (text = %s)" % ngb.text)
	ngb.text = old_text
	check(ngb.text == TEXTS[0], "trả lại text gốc của scene")
	var base_min_before := base_button.get_combined_minimum_size()
	base_button.text = "Chuỗi rất dài để kiểm tra clip_text trên base button"
	check(base_button.get_combined_minimum_size().is_equal_approx(base_min_before),
		"đổi text không đổi minimum trên base button (clip_text giữ text khỏi minimum)")
	base_button.text = "Button"

	print("[Check 12] Đổi thứ tự năm nút: layout vẫn đúng bố cục cố định")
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
	var reorder_size_ok := four_valid
	var reorder_gap_ok := four_valid
	for i in reordered.size():
		var child := reordered[i]
		if child == null:
			continue
		if child.name != expected_order[i]:
			order_ok = false
		if child.size.x <= 0.0 or child.size.x > column.size.x + 1.0:
			reorder_size_ok = false
		if i > 0:
			var prev := reordered[i - 1]
			if prev == null or absf(child.position.y - (prev.position.y + prev.size.y) - 10.0) > 1.0:
				reorder_gap_ok = false
	check(order_ok, "thứ tự con đổi thành Exit/NewGame/Continue/EndlessMode/Settings")
	check(reorder_size_ok, "sau khi đổi thứ tự năm nút vẫn nằm gọn trong cột rộng 340")
	check(reorder_gap_ok, "sau khi đổi thứ tự spacing giữa các hàng vẫn 10")
	check(absf(column.size.x - 340.0) <= 1.0, "cột vẫn rộng 340 sau khi đổi thứ tự")
	check(absf(column.position.y - 288.0) <= 1.0, "cột vẫn ở đỉnh H/2 - 36 = 288")
	check(absf(column.position.x - 764.0) <= 1.0, "cột vẫn neo phải, x = 764")
	column.move_child(buttons[last], last)
	await frames(2)
	var restored := column.get_children().size() == NAMES.size()
	for i in buttons.size():
		var child := column.get_children()[i] as TexturedActionButton
		if child == null or child.name != NAMES[i]:
			restored = false
	check(restored, "trả lại thứ tự gốc NewGame/Continue/EndlessMode/Settings/Exit")

	print("[Check 13] get_button tra cứu + host tự connect pressed qua click thật")
	var found := menu.get_button(&"NewGameButton")
	check(found != null and found == buttons[0], "get_button(&\"NewGameButton\") trả đúng instance")
	var host_hits: Array[int] = []
	var host_handler := func() -> void: host_hits.append(1)
	found.pressed.connect(host_handler)
	click(found)
	await frames(2)
	check(host_hits.size() == 1, "click thật → signal pressed bắn tới host (host_hits = %d)" % host_hits.size())
	found.pressed.disconnect(host_handler)
	check(found.get_signal_connection_list(&"pressed").is_empty(),
		"host tự ngắt — nút trở lại không nối gì")

	print("[Check 14] Focus giữ stylebox phẳng riêng, không bị texture đè (viền nhìn thấy + bàn phím để kiểm tra tay)")
	base_button.texture_normal = tex169
	base_button.grab_focus()
	await frames(1)
	check(menu.get_viewport().gui_get_focus_owner() == base_button, "nút giữ focus của viewport")
	check(base_button.focus_mode == Control.FOCUS_ALL, "focus_mode = FOCUS_ALL (bàn phím / controller tới được)")
	check(base_button.get_theme_stylebox(&"focus") == flat_focus,
		"focus vẫn đúng stylebox phẳng của scene khi nút đang có texture")
	var ff := flat_focus as StyleBoxFlat
	check(ff != null and ff.bg_color.a == 0.0 and ff.border_width_left > 0,
		"focus = nền trong suốt + viền sáng (texture không đè lên focus)")

	print("[Check 15] texture_pressed / texture_hover riêng thắng; bỏ đi → dùng lại texture_normal")
	var tex_p15 := make_texture(48, 27)
	var tex_h15 := make_texture(48, 27)
	base_button.texture_pressed = tex_p15
	base_button.texture_hover = tex_h15
	var s15_pressed := base_button.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s15_pressed != null and s15_pressed.texture == tex_p15 and s15_pressed.modulate_color == Color.WHITE,
		"pressed hiện texture_pressed riêng, tint trắng")
	var s15_hover := base_button.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s15_hover != null and s15_hover.texture == tex_h15 and s15_hover.modulate_color == Color.WHITE,
		"hover hiện texture_hover riêng")
	base_button.texture_pressed = null
	base_button.texture_hover = null
	s15_hover = base_button.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s15_hover.texture == tex169 and s15_hover.modulate_color.is_equal_approx(base_button.hover_modulate),
		"bỏ texture_hover → hover dùng lại texture_normal + hover_modulate")
	s15_pressed = base_button.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s15_pressed.texture == tex169 and s15_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"bỏ texture_pressed → pressed tối qua pressed_modulate")
	var s_cb_p := secondary_probe.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var s_cb_n := secondary_probe.get_theme_stylebox(&"normal") as StyleBoxFlat
	check(s_cb_p != null and s_cb_n != null and s_cb_p.bg_color.is_equal_approx(Color(0.16, 0.216, 0.184))
		and s_cb_p.bg_color.r < s_cb_n.bg_color.r,
		"flat fallback (không texture) vẫn đổi màu tối hơn khi nhấn")
	base_button.texture_normal = null
	check(base_button.get_theme_stylebox(&"normal") == flat_normal
		and base_button.get_theme_stylebox(&"hover") == flat_hover
		and base_button.get_theme_stylebox(&"pressed") == flat_pressed
		and base_button.get_theme_stylebox(&"disabled") == flat_disabled,
		"dọn sạch texture → flat trở lại đúng object")

	print("[Check 16] Nút là một Button duy nhất — text native, override style, không Label con (mở inspector để kiểm tra tay)")
	var packed_btn: PackedScene = load("res://ui/components/textured_action_button.tscn")
	check(packed_btn != null, "load được ui/components/textured_action_button.tscn")
	if packed_btn == null:
		menu.free()
		_report_and_quit()
		return
	var btn16: TexturedActionButton = packed_btn.instantiate()
	check(btn16 != null and btn16 is Button, "gốc là Button (TexturedActionButton extends Button)")
	check(btn16.get_child_count() == 0, "một node duy nhất: không Label con, không nền vẽ bằng script")
	check(btn16.text == "Button", "text là property native của Button (mặc định \"Button\")")
	var overrides_ok := true
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		if btn16.get_theme_stylebox(StringName(state)) == null:
			overrides_ok = false
	check(overrides_ok, "năm state đều có theme override style trong scene")
	check(btn16.focus_mode == Control.FOCUS_ALL, "focus_mode = FOCUS_ALL")
	check(btn16.clip_text and btn16.autowrap_mode == TextServer.AUTOWRAP_OFF
		and btn16.alignment == HORIZONTAL_ALIGNMENT_CENTER,
		"clip_text, không autowrap, căn giữa")
	check(btn16.has_theme_font_size_override("font_size"), "có theme override font_size cho nhãn preview")
	btn16.free()

	print("[Check 17] Chuyển tiếp export theo nhóm trên composite menu và ranh giới màn hình (ADR 0008)")
	await _check_composite_export_forwarding()

	primary_probe.free()
	secondary_probe.free()
	base_button.free()
	menu.free()
	_report_and_quit()


func _check_composite_export_forwarding() -> void:
	var packed_panel := load("res://ui/options/options_panel.tscn") as PackedScene
	var packed_toggle := load("res://ui/components/toggle_row.tscn") as PackedScene
	var packed_keybind := load("res://ui/options/keybind_row.tscn") as PackedScene
	var packed_slider := load("res://ui/components/labeled_slider.tscn") as PackedScene
	check(all_valid([packed_panel, packed_toggle, packed_keybind, packed_slider]),
		"load được bốn scene composite menu")
	if not all_valid([packed_panel, packed_toggle, packed_keybind, packed_slider]):
		return

	var panel := packed_panel.instantiate() as Control
	var toggle_row := packed_toggle.instantiate() as Control
	var keybind_row := packed_keybind.instantiate() as Control
	var slider_row := packed_slider.instantiate() as Control
	root.add_child(panel)
	root.add_child(toggle_row)
	root.add_child(keybind_row)
	root.add_child(slider_row)
	await frames(2)

	var p_groups := _exported_groups(panel)
	check(p_groups.get("music_value", "") == "Music"
		and p_groups.get("sfx_value", "") == "Sfx"
		and p_groups.get("shake_value", "") == "Shake"
		and p_groups.get("fullscreen_on", "") == "Fullscreen"
		and p_groups.get("graphics_index", "") == "Graphics",
		"OptionsPanel phân nhóm Music / Sfx / Shake / Fullscreen / Graphics")

	var t_groups := _exported_groups(toggle_row)
	check(t_groups.get("title", "") == "Title"
		and t_groups.get("on", "") == "Button"
		and t_groups.get("text_on", "") == "Button"
		and t_groups.get("text_off", "") == "Button",
		"ToggleRow phân nhóm Title và Button (on / text_on / text_off)")

	var k_groups := _exported_groups(keybind_row)
	check(k_groups.get("title", "") == "Title"
		and k_groups.get("binding_text", "") == "Key Button",
		"KeybindRow phân nhóm Title và Key Button (binding_text)")

	var s_groups := _exported_groups(slider_row)
	check(s_groups.get("title", "") == "Title"
		and s_groups.get("value", "") == "Slider",
		"LabeledSlider phân nhóm Title và Slider")

	var m_groups := _exported_groups(menu)
	check(m_groups.get("button_spacing", "") == "Button Column"
		and m_groups.get("button_size", "") == "Button Column",
		"TitleMenu phân nhóm Button Column (button_spacing / button_size)")

	# Kiểm chứng lan truyền đa tầng trên OptionsPanel và im lặng signal tương tác.
	var signal_hits := [0]
	var count_cb := func(_v: Variant) -> void: signal_hits[0] += 1
	var p_music := panel.get("music") as Control
	var p_sfx := panel.get("sfx") as Control
	var p_shake := panel.get("shake") as Control
	var p_full := panel.get("fullscreen") as Control
	var p_graphics := panel.get("graphics") as Control
	var p_music_slider := p_music.get("slider") as HSlider
	var p_sfx_slider := p_sfx.get("slider") as HSlider
	var p_shake_slider := p_shake.get("slider") as HSlider
	var p_full_btn := p_full.get("button") as Button
	var p_graphics_btn := p_graphics.get("button") as Button
	p_music_slider.value_changed.connect(count_cb)
	p_sfx_slider.value_changed.connect(count_cb)
	p_shake_slider.value_changed.connect(count_cb)
	p_full_btn.toggled.connect(count_cb)
	p_graphics_btn.pressed.connect(func() -> void: signal_hits[0] += 1)

	panel.set("music_value", 35.0)
	panel.set("sfx_value", 45.0)
	panel.set("shake_value", 60.0)
	panel.set("fullscreen_on", true)
	panel.set("graphics_index", 2)
	check(is_equal_approx(p_music_slider.value, 35.0)
		and (p_music.get_node("Head/Value") as Label).text == "35%"
		and is_equal_approx(p_sfx_slider.value, 45.0)
		and is_equal_approx(p_shake_slider.value, 60.0)
		and p_full.get("on") == true
		and p_full_btn.button_pressed == true
		and p_full_btn.text == "Bật"
		and int(p_graphics.get("index")) == 2
		and p_graphics_btn.text == "Cao"
		and signal_hits[0] == 0,
		"OptionsPanel: sửa export đẩy live đa tầng tới slider, ToggleRow và ChoiceRow không phát signal (%d lần)" % signal_hits[0])

	panel.free()
	toggle_row.free()
	slider_row.free()

	# Đặt trước _ready cho OptionsPanel.
	var panel_pre := packed_panel.instantiate() as Control
	panel_pre.set("music_value", 25.0)
	panel_pre.set("fullscreen_on", true)
	panel_pre.set("graphics_index", 0)
	root.add_child(panel_pre)
	await frames(2)
	var pre_music := panel_pre.get("music") as Control
	var pre_full := panel_pre.get("fullscreen") as Control
	var pre_graphics := panel_pre.get("graphics") as Control
	check((pre_music.get_node("Head/Value") as Label).text == "25%"
		and (pre_music.get("slider") as HSlider).value == 25.0
		and (pre_full.get("button") as Button).button_pressed == true
		and (pre_full.get("button") as Button).text == "Bật"
		and int(pre_graphics.get("index")) == 0
		and (pre_graphics.get("button") as Button).text == "Thấp",
		"OptionsPanel: đặt export trước _ready đồng bộ slider, ToggleRow và ChoiceRow khi vào cây")
	panel_pre.free()

	# KeybindRow: đẩy live và đặt trước _ready.
	keybind_row.set("binding_text", "Space")
	check((keybind_row.get("button") as Button).text == "Space",
		"KeybindRow: binding_text đẩy live tới KeyButton")
	keybind_row.free()

	var kb_pre := packed_keybind.instantiate() as Control
	kb_pre.set("binding_text", "K")
	root.add_child(kb_pre)
	await frames(2)
	check((kb_pre.get("button") as Button).text == "K",
		"KeybindRow: đặt binding_text trước _ready đồng bộ KeyButton khi vào cây")
	kb_pre.free()

	# TitleMenu: layout export đẩy live và khôi phục nguyên trạng.
	menu.set("button_spacing", 20)
	menu.set("button_size", Vector2(320, 64))
	var menu_size_ok := true
	for b in buttons:
		if not b.custom_minimum_size.is_equal_approx(Vector2(320, 64)):
			menu_size_ok = false
	check(column.get_theme_constant("separation") == 20 and menu_size_ok,
		"TitleMenu: button_spacing và button_size đẩy live xuống ButtonColumn")
	menu.set("button_spacing", 14)
	menu.set("button_size", Vector2(300, 58))

	# Ranh giới ADR 0008: các màn hình và overlay không chuyển tiếp export của component con.
	var forbidden_menu_exports: Array[String] = [
		"music_value", "sfx_value", "shake_value", "fullscreen_on", "graphics_index",
		"on", "binding_text", "button_spacing", "button_size",
	]
	for host_scene_path: String in [
		"res://ui/title/title_screen.tscn",
		"res://ui/level_select/level_select.tscn",
		"res://ui/options/options_screen.tscn",
		"res://ui/title/confirm_overlay.tscn",
		"res://ui/title/endless_entry_overlay.tscn",
		"res://ui/options/keybind_overlay.tscn",
		"res://ui/options/touch_layout_overlay.tscn",
	]:
		var packed_host := load(host_scene_path) as PackedScene
		var inst := packed_host.instantiate() if packed_host != null else null
		check(inst != null, "instantiate được %s để kiểm tra ranh giới" % host_scene_path.get_file())
		if inst == null:
			continue
		var h_groups := _exported_groups(inst)
		var host_clean := true
		for k: String in forbidden_menu_exports:
			if h_groups.has(k):
				host_clean = false
				print("    - %s lộ export '%s'" % [host_scene_path.get_file(), k])
		check(host_clean, "%s không lộ export chuyển tiếp từ component con" % host_scene_path.get_file())
		inst.free()
