extends SceneTree

## Kiểm tra tự động chấp nhận UI — đi đủ 16 acceptance checks.
## Đặc tả nguồn: brain/UI_plan.md — bản nháp CHƯA commit (thư mục brain/ nằm ngoài git nên
## teammate không thấy file); hợp đồng ràng buộc được diễn giải trực tiếp trong 16 check bên
## dưới: UI sở hữu bố cục chứ không sở hữu nội dung hay luồng game (không change_scene / quit /
## mouse_mode / pause / save / localization, không set disabled, không connect pressed), cây
## scene là đặc tả (không tool script), nút 16:9 theo chiều cao canvas với minimum thắng khi
## canvas thấp, texture kéo dãn một mảnh, xoá texture → flat trở lại, host tự connect qua
## get_button.
## Chạy: godot --headless --path . --script res://tests/ui_acceptance_autotest.gd
##
## Phần còn MANUAL (cần editor viewport hoặc chuột thật — không tự động được headless):
## - Check 1: mở main_menu.tscn trong editor và quan sát bằng mắt: bốn nút xám có nhãn,
##   backdrop tối, cột preview 296 px căn giữa. Script chỉ tự động cấu trúc + số liệu preview.
## - Check 6: texture KHÔNG hiện trong editor viewport trước khi chạy scene (cố ý — không
##   phải tool script, xem "Open points" của spec); hình texture đổ đầy / kéo dãn nút xem bằng mắt.
## - Check 7: cảm giác nhấn bằng chuột thật: giữ chuột → nền tối đi, thả ra → về màu normal/hover.
## - Check 14: viền focus vẽ ra nhìn thấy được và điều hướng focus bằng bàn phím tay không.
## Phần còn lại của cả 16 checks được tự động bên dưới.

var failures: Array[String] = []
var passes: int = 0

var menu: MainMenu
var column: VBoxContainer
var buttons: Array[TexturedActionButton] = []

## Năm style phẳng do scene tác giả, capture ngay sau khi menu vào cây (trước mọi texture).
var flat_normal: StyleBox
var flat_hover: StyleBox
var flat_pressed: StyleBox
var flat_disabled: StyleBox
var flat_focus: StyleBox

const NAMES: Array[StringName] = [&"NewGameButton", &"ContinueButton", &"SettingsButton", &"ExitButton"]
const TEXTS: Array[String] = ["New Game", "Continue", "Settings", "Exit"]

## Chiều cao cột: bảng worked-values của spec ghi cả giá trị CHƯA làm tròn (295.2 / 294.75 /
## 381.6) lẫn mốc đã làm tròn (296 / 296 / —). Quy tắc làm tròn của spec (đoạn "Godot rounds
## control sizes to whole pixels inside containers" ngay sau bảng): engine làm tròn kích thước
## từng control về số nguyên pixel bên trong container, nên hàng 64.8 / 64.6875 / 86.4 đo được
## 65 / 65 / 87 → cột 4 hàng + 3×12 spacing đo được 296 / 296 / 384. Kỳ vọng dưới đây neo vào
## giá trị của spec: các mốc 296 đối chiếu ±1 px, còn canvas 864 neo 381.6 chưa làm tròn ±3 px.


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


## Quét mã nguồn UI: không game flow (scene / quit / chuột / pause / save / localization),
## không gán disabled, không vẽ nền bằng script, connect đúng giới hạn cho phép.
func check_script_clean(path: String, allowed_connects: int) -> void:
	var raw := FileAccess.get_file_as_string(path)
	check(not raw.is_empty(), "đọc được %s" % path)
	if raw.is_empty():
		return
	var src := strip_comments(raw)
	check(not src.contains("@tool"), "%s: không phải tool script (texture chỉ áp dụng lúc chạy)" % path.get_file())
	for token: String in ["change_scene", "quit", "mouse_mode", "Input.", "save", "paused",
			"process_mode", "set_disabled", "func _draw", "button_down", "pressed.connect"]:
		check(not src.contains(token), "%s: không chứa '%s'" % [path.get_file(), token])
	var bad_disabled := false
	var bad_tr := false
	var connect_lines := 0
	var connect_ok := true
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
			if not line.contains("resized.connect"):
				connect_ok = false
	check(not bad_disabled, "%s: không gán disabled" % path.get_file())
	check(not bad_tr, "%s: không gọi localization tr()" % path.get_file())
	check(connect_lines == allowed_connects and connect_ok,
		"%s: đúng %d chỗ connect (chỉ resized của root) — không nối signal nút" % [path.get_file(), allowed_connects])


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

	var packed: PackedScene = load("res://ui/main_menu/main_menu.tscn")
	check(packed != null, "load được ui/main_menu/main_menu.tscn")
	if packed == null:
		_report_and_quit()
		return

	print("[Check 1] Cấu trúc scene + cột preview (nhìn bằng mắt trong editor để kiểm tra tay)")
	var pre: MainMenu = packed.instantiate() as MainMenu
	check(pre != null, "gốc scene là MainMenu extends Control")
	if pre == null:
		_report_and_quit()
		return
	check(pre.mouse_filter == Control.MOUSE_FILTER_STOP, "root mouse_filter = STOP (menu modal với thứ phía sau)")
	var backdrop := pre.get_node_or_null("Backdrop") as ColorRect
	check(backdrop != null, "Backdrop là ColorRect con root")
	check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Backdrop mouse_filter = IGNORE")
	check(backdrop.color.is_equal_approx(Color(0.0, 0.0, 0.0, 0.85)),
		"Backdrop là lớp phủ tối ~85%% (color = %s)" % backdrop.color)
	check(backdrop.anchor_left == 0.0 and backdrop.anchor_top == 0.0
		and backdrop.anchor_right == 1.0 and backdrop.anchor_bottom == 1.0, "Backdrop full rect")
	var center := pre.get_node_or_null("Center") as CenterContainer
	check(center != null, "Center là CenterContainer")
	check(center.anchor_left == 0.0 and center.anchor_top == 0.0
		and center.anchor_right == 1.0 and center.anchor_bottom == 1.0, "Center full rect")
	var column_pre := pre.get_node_or_null("Center/ButtonColumn") as VBoxContainer
	check(column_pre != null, "ButtonColumn là VBoxContainer dưới Center")
	check(column_pre.unique_name_in_owner, "ButtonColumn đăng ký unique name")
	check(column_pre.get_theme_constant("separation") == 12, "separation mặc định của cột là 12")
	var pre_buttons: Array[TexturedActionButton] = []
	for child in column_pre.get_children():
		pre_buttons.append(child as TexturedActionButton)
	var all_buttons := pre_buttons.size() == 4
	var names_ok := pre_buttons.size() == 4
	var texts_ok := pre_buttons.size() == 4
	var flags_ok := pre_buttons.size() == 4
	for i in pre_buttons.size():
		var b := pre_buttons[i]
		if b == null:
			all_buttons = false
			names_ok = false
			texts_ok = false
			flags_ok = false
			continue
		if b.name != NAMES[i]:
			names_ok = false
		if b.text != TEXTS[i]:
			texts_ok = false
		if b.size_flags_horizontal != Control.SIZE_FILL or b.size_flags_vertical != Control.SIZE_FILL:
			flags_ok = false
	check(all_buttons, "bốn con của cột đều là instance TexturedActionButton")
	check(names_ok, "tên node theo đúng thứ tự NewGame/Continue/Settings/Exit")
	check(texts_ok, "text theo đúng thứ tự New Game/Continue/Settings/Exit")
	check(flags_ok, "bốn nút giữ SIZE_FILL cả hai trục")

	print("[Check 2] Preview 115 x 65 — 16:9 trong một pixel, cột preview cao 296 px")
	var preview_size_ok := pre_buttons.size() == 4
	var preview_ratio_ok := pre_buttons.size() == 4
	for b in pre_buttons:
		if b == null:
			continue
		if b.custom_minimum_size != Vector2(115, 65):
			preview_size_ok = false
		if absf(b.custom_minimum_size.y - b.custom_minimum_size.x * 9.0 / 16.0) > 1.0:
			preview_ratio_ok = false
	check(preview_size_ok, "preview custom_minimum_size của cả bốn nút = (115, 65)")
	check(preview_ratio_ok, "preview 16:9 trong một pixel ở kích thước 115 x 65")
	var preview_column := 0.0
	for b in pre_buttons:
		if b != null:
			preview_column += b.custom_minimum_size.y
	preview_column += 3.0 * float(column_pre.get_theme_constant("separation"))
	check(absf(preview_column - 296.0) <= 0.001,
		"cột preview 4 x 65 + 3 x 12 = 296 px (tính được %.1f)" % preview_column)
	pre.free()

	print("[Check 1b] Cấu trúc sau khi vào cây — unique name + style phẳng của scene")
	menu = packed.instantiate() as MainMenu
	root.add_child(menu)
	await frames(2)
	column = menu.get_node_or_null("Center/ButtonColumn") as VBoxContainer
	buttons.clear()
	if column != null:
		for child in column.get_children():
			buttons.append(child as TexturedActionButton)
	check(menu.get_node("%ButtonColumn") == column, "tra được %ButtonColumn qua unique name")
	check(buttons.size() == 4, "cột vào cây vẫn chứa đúng bốn nút")
	var ngb := buttons[0]
	flat_normal = ngb.get_theme_stylebox(&"normal")
	flat_hover = ngb.get_theme_stylebox(&"hover")
	flat_pressed = ngb.get_theme_stylebox(&"pressed")
	flat_disabled = ngb.get_theme_stylebox(&"disabled")
	flat_focus = ngb.get_theme_stylebox(&"focus")
	check(flat_normal is StyleBoxFlat and flat_hover is StyleBoxFlat
		and flat_pressed is StyleBoxFlat and flat_disabled is StyleBoxFlat,
		"bốn state style là StyleBoxFlat do scene tác giả (fallback xám)")
	check(flat_normal != flat_hover and flat_normal != flat_pressed
		and flat_normal != flat_disabled and flat_hover != flat_pressed
		and flat_hover != flat_disabled and flat_pressed != flat_disabled,
		"bốn StyleBoxFlat là resource riêng biệt")
	check((flat_normal as StyleBoxFlat).bg_color.is_equal_approx(Color(0.30, 0.30, 0.33)),
		"normal bg = Color(0.30, 0.30, 0.33)")
	check((flat_hover as StyleBoxFlat).bg_color.is_equal_approx(Color(0.38, 0.38, 0.42)),
		"hover bg = Color(0.38, 0.38, 0.42)")
	check((flat_pressed as StyleBoxFlat).bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"pressed bg = Color(0.20, 0.20, 0.23)")
	check((flat_disabled as StyleBoxFlat).bg_color.is_equal_approx(Color(0.18, 0.18, 0.18)),
		"disabled bg = Color(0.18, 0.18, 0.18)")

	print("[Check 3] Chạy ở 1152 x 648 — nút ~116 x 65, spacing 12, cột căn giữa y ≈ 176")
	# 296 = giá trị 295.2 của spec sau khi làm tròn (4×65 + 3×12); quy tắc làm tròn xem đầu file.
	await check_height(648, Vector2(115.2, 64.8), 296.0)
	check(column.get_theme_constant("separation") == 12, "spacing override của cột là 12")

	print("[Check 4] Resize canvas cao hơn — nút lớn theo tỉ lệ, vẫn 16:9, spacing 12")
	# spec ghi cột 381.6 CHƯA làm tròn (hàng này không có mốc "rounded to" trong bảng); hàng
	# 86.4 được engine làm tròn thành 87 → cột đo được 4×87 + 3×12 = 384, lệch 2.4 px từ spec.
	await check_height(864, Vector2(153.6, 86.4), 381.6, 3.0)
	await check_height(720, Vector2(128.0, 72.0), 324.0)

	print("[Check 5] Dưới chiều cao 646.875 — minimum thắng, 300 còn vừa, 280 tràn 16 px")
	# 296 = giá trị 294.75 của spec sau khi làm tròn (hàng 64.6875 đo được 65); biên giữ ±1 px.
	await check_height(400, Vector2(115.0, 64.6875), 296.0)
	await check_height(300, Vector2(115.0, 64.6875), 296.0)
	await check_height(280, Vector2(115.0, 64.6875), 296.0)

	print("[Check 6] Hợp đồng texture trên NewGameButton (texture trong editor viewport để kiểm tra tay)")
	root.size = Vector2i(1152, 648)
	await frames(2)
	var tex169 := make_texture(320, 180)
	ngb.texture_normal = tex169
	var s_normal := ngb.get_theme_stylebox(&"normal") as StyleBoxTexture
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
	var s_hover := ngb.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s_hover != null and s_hover.texture == tex169 and s_hover.modulate_color == Color.WHITE,
		"hover dùng lại texture_normal, tint trắng")
	var s_disabled := ngb.get_theme_stylebox(&"disabled") as StyleBoxTexture
	check(s_disabled != null and s_disabled.texture == tex169 and s_disabled.modulate_color == Color.WHITE,
		"disabled dùng lại texture_normal, tint trắng")
	var tex_odd := make_texture(200, 50)
	ngb.texture_normal = tex_odd
	s_normal = ngb.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(s_normal != null and s_normal.texture == tex_odd
		and s_normal.texture_margin_left == 0 and s_normal.texture_margin_top == 0
		and s_normal.axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		and s_normal.axis_stretch_vertical == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		and s_normal.region_rect == Rect2(),
		"texture không 16:9 vẫn kéo dãn một mảnh (không letterbox / crop / tile)")
	var tex_big := make_texture(4000, 2250)
	ngb.texture_normal = tex_big
	check(ngb.get_combined_minimum_size().is_equal_approx(Vector2(115.2, 64.8)),
		"texture 4000x2250 không nâng minimum (min thực tế %s)" % ngb.get_combined_minimum_size())
	await frames(2)
	check(absf(ngb.size.x - 115.2) <= 1.0 and absf(ngb.size.y - 64.8) <= 1.0,
		"nút giữ kích thước đã tính dù texture lớn (thực tế %s)" % ngb.size)
	ngb.texture_normal = tex169
	var probe: TexturedActionButton = (load("res://ui/components/textured_action_button.tscn") as PackedScene).instantiate()
	probe.texture_normal = tex169
	check(probe.get_theme_stylebox(&"normal") is StyleBoxFlat,
		"gắn texture trước _ready vẫn là style phẳng (texture chỉ áp dụng lúc chạy — không phải tool script)")
	probe.free()

	print("[Check 7] Feedback nhấn: fallback tối đi, texture thường tối qua pressed_modulate (giữ/thả chuột thật để kiểm tra tay)")
	var cb := buttons[1]
	var s_cb_pressed := cb.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var s_cb_normal := cb.get_theme_stylebox(&"normal") as StyleBoxFlat
	check(s_cb_pressed != null and s_cb_pressed.bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"fallback: pressed flat = Color(0.20, 0.20, 0.23)")
	check(s_cb_pressed.bg_color.r < s_cb_normal.bg_color.r,
		"pressed tối hơn normal — Godot tự chọn style pressed khi giữ, thả ra về normal/hover")
	var s_ng_pressed := ngb.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_ng_pressed != null and s_ng_pressed.texture == tex169
		and s_ng_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"textured không texture_pressed: texture_normal + pressed_modulate 0.8 (tối 20%)")
	var tex_pressed := make_texture(32, 18)
	ngb.texture_pressed = tex_pressed
	s_ng_pressed = ngb.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_ng_pressed.texture == tex_pressed and s_ng_pressed.modulate_color == Color.WHITE,
		"gán texture_pressed → texture riêng thắng, tint trắng (bỏ qua pressed_modulate)")
	ngb.texture_pressed = null
	s_ng_pressed = ngb.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_ng_pressed.texture == tex169 and s_ng_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"xoá texture_pressed → quay lại texture_normal + pressed_modulate")

	print("[Check 8] Nút inert: disabled = false, script không đọc save / set disabled / connect signal")
	var disabled_ok := true
	for b in buttons:
		if b == null or b.disabled:
			disabled_ok = false
	check(disabled_ok, "cả bốn nút disabled = false (không ai set disabled)")
	check_script_clean("res://ui/main_menu/main_menu.gd", 1)
	check_script_clean("res://ui/components/textured_action_button.gd", 0)

	print("[Check 9] Xoá hết texture → flat trở lại đúng object, pressed_modulate không còn áp dụng")
	ngb.texture_normal = null
	check(ngb.get_theme_stylebox(&"normal") == flat_normal, "normal trả về đúng object flat đã capture")
	check(ngb.get_theme_stylebox(&"hover") == flat_hover, "hover trả về flat")
	check(ngb.get_theme_stylebox(&"pressed") == flat_pressed,
		"pressed trả về flat (pressed_modulate không còn áp dụng)")
	check(ngb.get_theme_stylebox(&"disabled") == flat_disabled, "disabled trả về flat")
	check(ngb.get_theme_stylebox(&"focus") == flat_focus, "focus không bao giờ bị thay")
	check((flat_pressed as StyleBoxFlat).bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"pressed flat giữ nguyên màu tối spec (không còn modulate)")

	print("[Check 10] Không nút nào nối pressed — UI không chứa hành động cứng")
	var connected_ok := true
	for b in buttons:
		if b == null or not b.get_signal_connection_list(&"pressed").is_empty():
			connected_ok = false
	check(connected_ok, "bốn nút đều không có connection signal pressed nào")
	for scene_path in ["res://ui/main_menu/main_menu.tscn", "res://ui/components/textured_action_button.tscn"]:
		var tscn := FileAccess.get_file_as_string(scene_path)
		check(not tscn.is_empty() and not tscn.contains("[connection"),
			"%s: scene không nối signal nào" % scene_path.get_file())

	print("[Check 11] Đổi text lúc chạy — property native, không đổi kích thước")
	var old_text := ngb.text
	ngb.text = "Bắt đầu"
	check(ngb.text == "Bắt đầu", "text đổi được lúc chạy (text = %s)" % ngb.text)
	check(ngb.get_combined_minimum_size().is_equal_approx(Vector2(115.2, 64.8)),
		"đổi text không đổi minimum (clip_text giữ text khỏi minimum)")
	ngb.text = old_text
	check(ngb.text == "New Game", "trả lại text gốc của scene")

	print("[Check 12] Đổi thứ tự bốn nút — layout vẫn căn giữa và đúng kích thước")
	column.move_child(buttons[3], 0)
	await frames(2)
	var expected_order: Array[StringName] = [&"ExitButton", &"NewGameButton", &"ContinueButton", &"SettingsButton"]
	var order_ok := column.get_children().size() == 4
	var reorder_size_ok := column.get_children().size() == 4
	var reorder_ratio_ok := column.get_children().size() == 4
	var reorder_gap_ok := column.get_children().size() == 4
	for i in column.get_children().size():
		var child := column.get_children()[i] as TexturedActionButton
		if child == null:
			order_ok = false
			reorder_size_ok = false
			reorder_ratio_ok = false
			reorder_gap_ok = false
			continue
		if child.name != expected_order[i]:
			order_ok = false
		if absf(child.size.x - 115.2) > 1.0 or absf(child.size.y - 64.8) > 1.0:
			reorder_size_ok = false
		if absf(child.size.y - child.size.x * 9.0 / 16.0) > 1.0:
			reorder_ratio_ok = false
		if i > 0:
			var prev := column.get_children()[i - 1] as TexturedActionButton
			if prev == null or absf(child.position.y - (prev.position.y + prev.size.y) - 12.0) > 1.0:
				reorder_gap_ok = false
	check(order_ok, "thứ tự con đổi thành Exit/NewGame/Continue/Settings")
	check(reorder_size_ok, "sau khi đổi thứ tự bốn nút vẫn ~115.2 x 64.8")
	check(reorder_ratio_ok, "sau khi đổi thứ tự vẫn 16:9 trong một pixel")
	check(reorder_gap_ok, "sau khi đổi thứ tự spacing giữa các hàng vẫn 12")
	# 296 và 176 là mốc đã làm tròn của 295.2 và y căn giữa ở canvas 648 (quy tắc làm tròn xem đầu file).
	check(absf(column.size.y - 296.0) <= 1.0, "cột vẫn cao ~296 sau khi đổi thứ tự")
	check(absf(column.position.y - 176.0) <= 1.0, "cột vẫn căn giữa y ≈ 176")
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
	ngb.texture_normal = tex169
	ngb.grab_focus()
	await frames(1)
	check(menu.get_viewport().gui_get_focus_owner() == ngb, "nút giữ focus của viewport")
	check(ngb.focus_mode == Control.FOCUS_ALL, "focus_mode = FOCUS_ALL (bàn phím / controller tới được)")
	check(ngb.get_theme_stylebox(&"focus") == flat_focus,
		"focus vẫn đúng stylebox phẳng của scene khi nút đang có texture")
	var ff := flat_focus as StyleBoxFlat
	check(ff != null and ff.bg_color.a == 0.0 and ff.border_width_left > 0,
		"focus = nền trong suốt + viền sáng (texture không đè lên focus)")

	print("[Check 15] texture_pressed / texture_hover riêng thắng; bỏ đi → dùng lại texture_normal")
	var tex_p15 := make_texture(48, 27)
	var tex_h15 := make_texture(48, 27)
	ngb.texture_pressed = tex_p15
	ngb.texture_hover = tex_h15
	var s15_pressed := ngb.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s15_pressed != null and s15_pressed.texture == tex_p15 and s15_pressed.modulate_color == Color.WHITE,
		"pressed hiện texture_pressed riêng, tint trắng")
	var s15_hover := ngb.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s15_hover != null and s15_hover.texture == tex_h15 and s15_hover.modulate_color == Color.WHITE,
		"hover hiện texture_hover riêng")
	ngb.texture_pressed = null
	ngb.texture_hover = null
	s15_hover = ngb.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s15_hover.texture == tex169 and s15_hover.modulate_color == Color.WHITE,
		"bỏ texture_hover → hover dùng lại texture_normal trắng (không đổi màu)")
	s15_pressed = ngb.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s15_pressed.texture == tex169 and s15_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"bỏ texture_pressed → pressed tối qua pressed_modulate")
	var s_cb_p := cb.get_theme_stylebox(&"pressed") as StyleBoxFlat
	var s_cb_n := cb.get_theme_stylebox(&"normal") as StyleBoxFlat
	check(s_cb_p != null and s_cb_p.bg_color.is_equal_approx(Color(0.20, 0.20, 0.23))
		and s_cb_p.bg_color.r < s_cb_n.bg_color.r,
		"flat fallback (không texture) vẫn đổi màu tối hơn khi nhấn")
	ngb.texture_normal = null
	check(ngb.get_theme_stylebox(&"normal") == flat_normal
		and ngb.get_theme_stylebox(&"hover") == flat_hover
		and ngb.get_theme_stylebox(&"pressed") == flat_pressed
		and ngb.get_theme_stylebox(&"disabled") == flat_disabled,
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

	menu.free()
	_report_and_quit()


## Đặt canvas về 1152 x `height`, chờ layout xong rồi đối chiếu bảng worked-values của spec:
## kích thước nút đúng công thức (±1 px làm tròn), 16:9 trong một pixel, spacing đúng,
## cột cao đúng mốc và được căn giữa (trừ canvas 280 — cột tràn, bám đỉnh theo spec). Chiều
## cao cột đối chiếu qua đạo thức từ hàng đo được (tổng hàng sau làm tròn + spacing) rồi so
## với mốc `expected_column` của spec theo biên `column_tolerance` (±1 px mặc định; canvas
## 864 neo 381.6 chưa làm tròn của spec với biên 3 px — xem quy tắc làm tròn ở đầu file).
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
