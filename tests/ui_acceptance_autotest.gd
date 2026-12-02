extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động chấp nhận UI — đi đủ 16 acceptance checks.
## Đặc tả nguồn: ADR 0004 và ADR 0006. Hợp đồng ràng buộc được diễn giải trực tiếp trong 16
## check bên dưới: UI sở hữu bố cục chứ không sở hữu nội dung hay luồng game (không autoload,
## InputMap, change_scene / quit / mouse_mode / pause / save / localization, không input handler,
## không load / preload / add_child, không set disabled, không connect dòng nào), cây scene là
## đặc tả và TexturedActionButton là tool script (texture thấy ngay trong editor), nút cố định
## 300x58 font 28 spacing 14 theo đúng bố cục trước migrate, texture kéo dãn một mảnh, xoá
## texture → flat trở lại, host tự connect qua get_button. Connection `pressed` do autoload
## AudioManager tự nối (SFX click / hover) là hạ tầng âm thanh nên được tách khỏi check: chỉ
## connection do component / host nối mới bị tính là hành động cứng (có negative control).
## Component registry quét toàn bộ script menu; host construction scan chứng minh host không
## dựng control, chỉ bản đồ thế giới giữ ngoại lệ lưới runtime.
## Chạy: godot --headless --path . --script res://tests/ui_acceptance_autotest.gd
##
## Phần còn MANUAL (cần editor viewport hoặc chuột thật — không tự động được headless):
## - Check 1: mở title_menu.tscn trong editor và quan sát bằng mắt: bốn nút 300x58 có nhãn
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
	{"path": "res://ui/components/menu_notice.gd", "connects": 0, "tool": true},
	{"path": "res://ui/options/keybind_row.gd", "connects": 0, "tool": true},
	{"path": "res://ui/title/title_menu.gd", "connects": 0, "tool": true},
	{"path": "res://ui/title/confirm_overlay.gd", "connects": 0, "tool": false},
	{"path": "res://ui/options/options_panel.gd", "connects": 0, "tool": true},
	{"path": "res://ui/options/keybind_overlay.gd", "connects": 0, "tool": false},
	{"path": "res://ui/level_select/level_tile.gd", "connects": 0, "tool": false},
]


func is_word_char(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_"


## Bỏ phần comment để quét mã nguồn: cả hai script không có '#' bên trong chuỗi ký tự,
## nên cắt từ '#' đầu tiên là an toàn.
func strip_comments(source: String) -> String:
	var out := PackedStringArray()
	for line in source.split("\n"):
		var hash := line.find("#")
		out.append(line.substr(0, hash) if hash != -1 else line)
	return "\n".join(out)


## Trả về connection `pressed` do AudioManager autoload nối (SFX click / hover) — hạ tầng âm
## thanh, không phải hành động của component. Lambda nối trong autoload mang đối tượng gốc là
## chính autoload, nên so khớp get_object() tách được seam SFX mà không bỏ sót connection do
## component / host nối (negative control ở Check 13 chứng minh điều này).
func autoload_pressed_connections(button: BaseButton) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var audio := root.get_node_or_null("AudioManager")
	if audio == null:
		return out
	for entry: Dictionary in button.get_signal_connection_list(&"pressed"):
		if (entry["callable"] as Callable).get_object() == audio:
			out.append(entry)
	return out


## Connection `pressed` không thuộc AudioManager — đây là thứ check "component không nối
## pressed" thực sự đo; rỗng nghĩa là nút không mang hành động nào của component.
func component_pressed_connections(button: BaseButton) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var audio := root.get_node_or_null("AudioManager")
	for entry: Dictionary in button.get_signal_connection_list(&"pressed"):
		if audio != null and (entry["callable"] as Callable).get_object() == audio:
			continue
		out.append(entry)
	return out


## Quét mã nguồn component menu: không autoload, InputMap, game flow (scene / quit / chuột /
## pause / save / localization), không input handler, không dựng cây (load / preload / add_child),
## không gán disabled, không vẽ nền bằng script, không connect dòng nào.
func check_script_clean(path: String, allowed_connects: int, expect_tool: bool) -> void:
	var raw := FileAccess.get_file_as_string(path)
	check(not raw.is_empty(), "đọc được %s" % path)
	if raw.is_empty():
		return
	var src := strip_comments(raw)
	check(src.contains("@tool") == expect_tool,
		"%s: %s tool script" % [path.get_file(), "là" if expect_tool else "không phải"])
	for token: String in ["GameManager", "AudioManager", "SettingsManager", "SaveManager",
			"InputMap", "get_tree", "change_scene", "quit", "mouse_mode", "Input.", "save",
			"paused", "process_mode", "set_disabled", "func _draw", "button_down",
			"pressed.connect", "_input", "_unhandled_input", "add_child", "load(", "preload("]:
		check(not src.contains(token), "%s: không chứa '%s'" % [path.get_file(), token])
	check(not src.contains("UITheme"), "%s: không tham chiếu UITheme đã xoá" % path.get_file())
	var bad_disabled := false
	var bad_tr := false
	var connect_lines := 0
	for line in src.split("\n"):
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
## 300x58, spacing 14, cột rộng 300 căn giữa ngang, đỉnh cột H/2 - 60. Chiều cao THỰC TẾ của
## nút do font 28 và content margin của biến thể quyết định (63 px với font mặc định), nên chỉ
## đối chiếu bề rộng và khoảng cách, không ép chiều cao thực tế về 58.
func check_fixed_column(height: int, expected_top: float) -> void:
	root.size = Vector2i(1152, height)
	await frames(2)
	check(menu.get_viewport_rect().size == Vector2(1152.0, float(height)),
		"canvas %d: viewport đúng 1152x%d (thực tế %s)" % [height, height, menu.get_viewport_rect().size])
	var cms_ok := buttons.size() == 4
	var width_ok := buttons.size() == 4
	var gap_ok := buttons.size() == 4
	for i in buttons.size():
		var b := buttons[i]
		if b == null:
			cms_ok = false
			width_ok = false
			continue
		if not b.custom_minimum_size.is_equal_approx(Vector2(300, 58)):
			cms_ok = false
		if absf(b.size.x - 300.0) > 1.0:
			width_ok = false
		if i > 0:
			var prev := buttons[i - 1]
			if prev == null or absf(b.position.y - (prev.position.y + prev.size.y) - 14.0) > 1.0:
				gap_ok = false
	check(cms_ok, "canvas %d: custom_minimum_size bốn nút = (300, 58)" % height)
	check(width_ok, "canvas %d: bốn nút rộng 300 sau layout" % height)
	check(gap_ok, "canvas %d: khoảng cách giữa các nút = 14" % height)
	check(absf(column.size.x - 300.0) <= 1.0,
		"canvas %d: cột rộng 300 (thực tế %.1f)" % [height, column.size.x])
	check(absf(column.position.x - 426.0) <= 1.0,
		"canvas %d: cột căn giữa ngang, x = 426 (thực tế %.1f)" % [height, column.position.x])
	check(absf(column.position.y - expected_top) <= 1.0,
		"canvas %d: đỉnh cột = H/2 - 60 = %.1f (thực tế %.1f)" % [height, expected_top, column.position.y])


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
	check(column_pre.anchor_left == 0.5 and column_pre.anchor_top == 0.5
		and column_pre.anchor_right == 0.5 and column_pre.anchor_bottom == 0.5,
		"cột neo giữa cả bốn phía (anchors 0.5)")
	check(column_pre.offset_left == -150.0 and column_pre.offset_top == -60.0
		and column_pre.offset_right == 150.0 and column_pre.offset_bottom == 230.0,
		"offset cột = (-150, -60, 150, 230)")
	check(column_pre.get_theme_constant("separation") == 14, "separation mặc định của cột là 14")
	var pre_buttons: Array[TexturedActionButton] = []
	for child in column_pre.get_children():
		pre_buttons.append(child as TexturedActionButton)
	# Guard null gom về một predicate: đủ bốn nút và không phần tử nào cast thất bại.
	var all_buttons := pre_buttons.size() == 4 and all_valid(pre_buttons)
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
		if b.size_flags_horizontal != Control.SIZE_FILL or b.size_flags_vertical != Control.SIZE_FILL:
			flags_ok = false
	check(all_buttons, "bốn con của cột đều là instance TexturedActionButton")
	check(names_ok, "tên node theo đúng thứ tự NewGame/Continue/Settings/Exit")
	check(texts_ok, "text theo đúng thứ tự Chơi mới/Tiếp tục/Cài đặt/Thoát")
	check(flags_ok, "bốn nút giữ SIZE_FILL cả hai trục")

	print("[Check 2] Preview cố định 300 x 58, font 28: cột nội dung 274 px")
	var preview_size_ok := pre_buttons.size() == 4
	var preview_font_ok := pre_buttons.size() == 4
	for b in pre_buttons:
		if b == null:
			continue
		if b.custom_minimum_size != Vector2(300, 58):
			preview_size_ok = false
		if b.get_theme_font_size(&"font_size") != 28:
			preview_font_ok = false
	check(preview_size_ok, "preview custom_minimum_size của cả bốn nút = (300, 58)")
	check(preview_font_ok, "preview font size của cả bốn nút = 28")
	var preview_column := 0.0
	for b in pre_buttons:
		if b != null:
			preview_column += b.custom_minimum_size.y
	preview_column += 3.0 * float(column_pre.get_theme_constant("separation"))
	check(absf(preview_column - 274.0) <= 0.001,
		"cột preview 4 x 58 + 3 x 14 = 274 px (tính được %.1f)" % preview_column)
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
	check(buttons.size() == 4, "cột vào cây vẫn chứa đúng bốn nút")
	var ngb := buttons[0]
	var primary_style := ngb.get_theme_stylebox(&"normal") as StyleBoxFlat
	var secondary_style := buttons[1].get_theme_stylebox(&"normal") as StyleBoxFlat
	check(primary_style != null and primary_style.bg_color.is_equal_approx(Color(0.95, 0.65, 0.26)),
		"NewGame dùng biến thể primary (normal cam 0.95, 0.65, 0.26)")
	check(secondary_style != null and secondary_style.bg_color.is_equal_approx(Color(0.2, 0.27, 0.23)),
		"Continue dùng biến thể secondary (normal xanh thẫm 0.2, 0.27, 0.23)")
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

	print("[Check 3] Chạy ở 1152 x 648: nút 300x58, spacing 14, đỉnh cột 264")
	await check_fixed_column(648, 264.0)
	check(column.get_theme_constant("separation") == 14, "spacing override của cột là 14")

	print("[Check 4] Canvas cao hơn: bố cục cố định, cột vẫn theo H/2 - 60")
	await check_fixed_column(720, 300.0)

	print("[Check 5] Canvas thấp hơn: cột giữ nguyên anchors, tràn đáy như bản trước migrate")
	await check_fixed_column(400, 140.0)
	await check_fixed_column(280, 80.0)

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
	check(s_hover != null and s_hover.texture == tex169 and s_hover.modulate_color == Color.WHITE,
		"hover dùng lại texture_normal, tint trắng")
	var s_disabled := base_button.get_theme_stylebox(&"disabled") as StyleBoxTexture
	check(s_disabled != null and s_disabled.texture == tex169 and s_disabled.modulate_color == Color.WHITE,
		"disabled dùng lại texture_normal, tint trắng")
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
	var cb := buttons[1]
	var s_cb_pressed := cb.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var s_cb_normal := cb.get_theme_stylebox(&"normal") as StyleBoxFlat
	check(s_cb_pressed != null and s_cb_pressed.bg_color.is_equal_approx(Color(0.16, 0.216, 0.184)),
		"secondary: pressed flat = Color(0.16, 0.216, 0.184)")
	check(s_cb_pressed.bg_color.r < s_cb_normal.bg_color.r,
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
	check(disabled_ok, "cả bốn nút disabled = false (không ai set disabled)")
	check(not FileAccess.file_exists("res://ui/ui_theme.gd")
		and not FileAccess.file_exists("res://ui/ui_theme.gd.uid"),
		"ui_theme.gd và .gd.uid đã xoá")
	for entry: Dictionary in COMPONENT_REGISTRY:
		# Ép kiểu tường minh để lỗi registry hiện ra ngay tại đây, không lọt vào check_script_clean.
		check_script_clean(String(entry["path"]), int(entry["connects"]), bool(entry["tool"]))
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
	check(root.get_node_or_null("AudioManager") != null,
		"AudioManager autoload đang chạy — seam SFX click / hover có mặt")
	var sfx_seam_ok := true
	var connected_ok := true
	for b in buttons:
		if b == null:
			sfx_seam_ok = false
			connected_ok = false
			continue
		if autoload_pressed_connections(b).size() != 1:
			sfx_seam_ok = false
		if not component_pressed_connections(b).is_empty():
			connected_ok = false
	check(sfx_seam_ok, "autoload nối đúng 1 SFX pressed mỗi nút (seam được tách, không pass rỗng)")
	check(connected_ok, "bốn nút đều không có connection signal pressed nào do component nối")
	for scene_path in ["res://ui/title/title_menu.tscn", "res://ui/components/textured_action_button.tscn"]:
		var tscn := FileAccess.get_file_as_string(scene_path)
		check(not tscn.is_empty() and not tscn.contains("[connection"),
			"%s: scene không nối signal nào" % scene_path.get_file())

	print("[Check 11] Đổi text lúc chạy — property native, không đổi kích thước")
	var old_text := ngb.text
	var min_before := ngb.get_combined_minimum_size()
	check(min_before.x == 300.0 and min_before.y >= 58.0,
		"minimum của nút không nhỏ hơn khung 300x58 (thực tế %s)" % min_before)
	ngb.text = "Bắt đầu"
	check(ngb.text == "Bắt đầu", "text đổi được lúc chạy (text = %s)" % ngb.text)
	check(ngb.get_combined_minimum_size().is_equal_approx(min_before),
		"đổi text không đổi minimum (clip_text giữ text khỏi minimum)")
	ngb.text = old_text
	check(ngb.text == TEXTS[0], "trả lại text gốc của scene")

	print("[Check 12] Đổi thứ tự bốn nút: layout vẫn đúng bố cục cố định")
	column.move_child(buttons[3], 0)
	await frames(2)
	var expected_order: Array[StringName] = [&"ExitButton", &"NewGameButton", &"ContinueButton", &"SettingsButton"]
	var reordered: Array[TexturedActionButton] = []
	for child in column.get_children():
		reordered.append(child as TexturedActionButton)
	# Guard null gom về một predicate: đủ bốn con và không phần tử nào cast thất bại.
	var four_valid := reordered.size() == 4 and all_valid(reordered)
	var order_ok := four_valid
	var reorder_size_ok := four_valid
	var reorder_gap_ok := four_valid
	for i in reordered.size():
		var child := reordered[i]
		if child == null:
			continue
		if child.name != expected_order[i]:
			order_ok = false
		if absf(child.size.x - 300.0) > 1.0:
			reorder_size_ok = false
		if i > 0:
			var prev := reordered[i - 1]
			if prev == null or absf(child.position.y - (prev.position.y + prev.size.y) - 14.0) > 1.0:
				reorder_gap_ok = false
	check(order_ok, "thứ tự con đổi thành Exit/NewGame/Continue/Settings")
	check(reorder_size_ok, "sau khi đổi thứ tự bốn nút vẫn rộng 300")
	check(reorder_gap_ok, "sau khi đổi thứ tự spacing giữa các hàng vẫn 14")
	check(absf(column.size.x - 300.0) <= 1.0, "cột vẫn rộng 300 sau khi đổi thứ tự")
	check(absf(column.position.y - 264.0) <= 1.0, "cột vẫn ở đỉnh H/2 - 60 = 264")
	check(absf(column.position.x - 426.0) <= 1.0, "cột vẫn căn giữa ngang, x = 426")
	column.move_child(buttons[3], 3)
	await frames(2)
	var restored := column.get_children().size() == 4
	for i in buttons.size():
		var child := column.get_children()[i] as TexturedActionButton
		if child == null or child.name != NAMES[i]:
			restored = false
	check(restored, "trả lại thứ tự gốc NewGame/Continue/Settings/Exit")

	print("[Check 13] get_button tra cứu + host tự connect pressed qua click thật")
	var found := menu.get_button(&"NewGameButton")
	check(found != null and found == buttons[0], "get_button(&\"NewGameButton\") trả đúng instance")
	if found == null:
		base_button.free()
		menu.free()
		_report_and_quit()
		return
	var host_hits: Array[int] = []
	var host_handler := func() -> void: host_hits.append(1)
	found.pressed.connect(host_handler)
	# Negative control: handler do chính nút (component) sở hữu không được lọc như SFX autoload,
	# nếu không check sẽ pass rỗng và bỏ sót hành động cứng thật.
	var component_handler := Callable(found, &"grab_focus")
	found.pressed.connect(component_handler)
	check(component_pressed_connections(found).size() == 2,
		"negative control: connection do component nối vẫn bị tính là vi phạm (2 connection lạ)")
	found.pressed.disconnect(component_handler)
	click(found)
	await frames(2)
	check(host_hits.size() == 1, "click thật → signal pressed bắn tới host (host_hits = %d)" % host_hits.size())
	found.pressed.disconnect(host_handler)
	check(component_pressed_connections(found).is_empty(),
		"host tự ngắt — nút trở lại không nối gì (ngoài SFX autoload)")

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
	check(s15_hover.texture == tex169 and s15_hover.modulate_color == Color.WHITE,
		"bỏ texture_hover → hover dùng lại texture_normal trắng (không đổi màu)")
	s15_pressed = base_button.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s15_pressed.texture == tex169 and s15_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"bỏ texture_pressed → pressed tối qua pressed_modulate")
	var s_cb_p := cb.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var s_cb_n := cb.get_theme_stylebox(&"normal") as StyleBoxFlat
	check(s_cb_p != null and s_cb_p.bg_color.is_equal_approx(Color(0.16, 0.216, 0.184))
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
		and p_groups.get("fullscreen_on", "") == "Fullscreen",
		"OptionsPanel phân nhóm Music / Sfx / Shake / Fullscreen")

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
	var p_music_slider := p_music.get("slider") as HSlider
	var p_sfx_slider := p_sfx.get("slider") as HSlider
	var p_shake_slider := p_shake.get("slider") as HSlider
	var p_full_btn := p_full.get("button") as Button
	p_music_slider.value_changed.connect(count_cb)
	p_sfx_slider.value_changed.connect(count_cb)
	p_shake_slider.value_changed.connect(count_cb)
	p_full_btn.toggled.connect(count_cb)

	panel.set("music_value", 35.0)
	panel.set("sfx_value", 45.0)
	panel.set("shake_value", 60.0)
	panel.set("fullscreen_on", true)
	check(is_equal_approx(p_music_slider.value, 35.0)
		and (p_music.get_node("Head/Value") as Label).text == "35%"
		and is_equal_approx(p_sfx_slider.value, 45.0)
		and is_equal_approx(p_shake_slider.value, 60.0)
		and p_full.get("on") == true
		and p_full_btn.button_pressed == true
		and p_full_btn.text == "Bật"
		and signal_hits[0] == 0,
		"OptionsPanel: sửa export đẩy live đa tầng tới slider và ToggleRow không phát signal (%d lần)" % signal_hits[0])

	panel.free()
	toggle_row.free()
	slider_row.free()

	# Đặt trước _ready cho OptionsPanel.
	var panel_pre := packed_panel.instantiate() as Control
	panel_pre.set("music_value", 25.0)
	panel_pre.set("fullscreen_on", true)
	root.add_child(panel_pre)
	await frames(2)
	var pre_music := panel_pre.get("music") as Control
	var pre_full := panel_pre.get("fullscreen") as Control
	check((pre_music.get_node("Head/Value") as Label).text == "25%"
		and (pre_music.get("slider") as HSlider).value == 25.0
		and (pre_full.get("button") as Button).button_pressed == true
		and (pre_full.get("button") as Button).text == "Bật",
		"OptionsPanel: đặt export trước _ready đồng bộ slider và ToggleRow khi vào cây")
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
		"music_value", "sfx_value", "shake_value", "fullscreen_on",
		"on", "binding_text", "button_spacing", "button_size",
	]
	for host_scene_path: String in [
		"res://ui/title/title_screen.tscn",
		"res://ui/level_select/level_select.tscn",
		"res://ui/options/options_screen.tscn",
		"res://ui/title/confirm_overlay.tscn",
		"res://ui/options/keybind_overlay.tscn",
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
