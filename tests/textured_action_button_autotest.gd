extends SceneTree

## Kiểm tra tự động TexturedActionButton.
## Đặc tả nguồn: brain/UI_plan.md — bản nháp CHƯA commit (thư mục brain/ nằm ngoài git nên
## teammate không thấy file); hợp đồng ràng buộc của component được diễn giải trực tiếp trong
## các nhóm check bên dưới: một node Button duy nhất với text native, texture chỉ áp dụng lúc
## chạy (không tool script), texture kéo dãn một mảnh (margin 0, stretch, không nine-patch),
## pressed tối qua pressed_modulate, xoá hết texture → flat của scene trở lại đúng object.
## Chạy: godot --headless --path . --script res://tests/textured_action_button_autotest.gd
## Tự động được phần headless của acceptance 2, 6, 7, 8, 9, 11, 15, 16; phần cần editor
## viewport hoặc chuột thật (thấy texture trong editor, cảm giác nhấn bằng chuột) để lại kiểm tra tay.

var failures: Array[String] = []
var passes: int = 0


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


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://ui/components/textured_action_button.tscn")
	check(packed != null, "load được ui/components/textured_action_button.tscn")
	if packed == null:
		_report_and_quit()
		return
	var btn: TexturedActionButton = packed.instantiate()

	print("[1] Cấu trúc scene & fallback phẳng (acceptance 16)")
	check(btn != null, "gốc scene là TexturedActionButton extends Button")
	check(btn.get_child_count() == 0, "một node Button duy nhất, không có Label con")
	check(btn.text == "Button", "text mặc định của scene là \"Button\" (text = %s)" % btn.text)
	check(btn.clip_text, "clip_text = true")
	check(btn.autowrap_mode == TextServer.AUTOWRAP_OFF, "autowrap_mode = AUTOWRAP_OFF")
	check(btn.alignment == HORIZONTAL_ALIGNMENT_CENTER, "alignment = center")
	check(btn.focus_mode == Control.FOCUS_ALL, "focus_mode = FOCUS_ALL")
	check(not btn.disabled, "disabled = false (nút inert, không ai set disabled)")
	check(btn.pressed_modulate == Color(0.8, 0.8, 0.8), "pressed_modulate mặc định 0.8")

	# Capture flat TRƯỚC khi gắn texture: override do scene gán có sẵn ngay sau instantiate.
	var flat_normal: StyleBox = btn.get_theme_stylebox(&"normal")
	var flat_hover: StyleBox = btn.get_theme_stylebox(&"hover")
	var flat_pressed: StyleBox = btn.get_theme_stylebox(&"pressed")
	var flat_disabled: StyleBox = btn.get_theme_stylebox(&"disabled")
	var flat_focus: StyleBox = btn.get_theme_stylebox(&"focus")
	check(flat_normal is StyleBoxFlat and flat_hover is StyleBoxFlat
		and flat_pressed is StyleBoxFlat and flat_disabled is StyleBoxFlat,
		"bốn state style là StyleBoxFlat do scene tác giả")
	check(flat_normal != flat_hover and flat_normal != flat_pressed
		and flat_normal != flat_disabled and flat_hover != flat_pressed
		and flat_hover != flat_disabled and flat_pressed != flat_disabled,
		"bốn StyleBoxFlat là resource riêng biệt")
	check((flat_normal as StyleBoxFlat).bg_color.is_equal_approx(Color(0.30, 0.30, 0.33)),
		"normal bg = Color(0.30, 0.30, 0.33)")
	check((flat_hover as StyleBoxFlat).bg_color.is_equal_approx(Color(0.38, 0.38, 0.42)),
		"hover bg = Color(0.38, 0.38, 0.42)")
	check((flat_pressed as StyleBoxFlat).bg_color.is_equal_approx(Color(0.20, 0.20, 0.23)),
		"pressed bg = Color(0.20, 0.20, 0.23) (đổi màu khi nhấn cho nút không texture)")
	check((flat_disabled as StyleBoxFlat).bg_color.is_equal_approx(Color(0.18, 0.18, 0.18)),
		"disabled bg = Color(0.18, 0.18, 0.18)")
	var focus_flat := flat_focus as StyleBoxFlat
	check(focus_flat != null and focus_flat.bg_color.a == 0.0 and focus_flat.border_width_left > 0,
		"focus = nền trong suốt + viền sáng, không bị texture")

	print("[2] Texture chỉ áp dụng lúc chạy: setter trước _ready chưa đổi style")
	var tex := make_texture(64, 36)
	btn.texture_normal = tex
	check(btn.get_theme_stylebox(&"normal") == flat_normal,
		"chưa vào cây: normal vẫn là StyleBoxFlat (texture chỉ áp dụng lúc chạy)")
	root.add_child(btn)
	await frames(2)
	var s_normal := btn.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(s_normal != null and s_normal.texture == tex, "sau _ready: normal thành StyleBoxTexture với texture đã gắn")
	check(s_normal.modulate_color == Color.WHITE, "normal tint trắng")
	check(s_normal.texture_margin_left == 0 and s_normal.texture_margin_top == 0
		and s_normal.texture_margin_right == 0 and s_normal.texture_margin_bottom == 0,
		"texture margins = 0 (một mảnh, không nine-patch)")
	check(s_normal.axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		and s_normal.axis_stretch_vertical == StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH,
		"hai trục AXIS_STRETCH_MODE_STRETCH (kéo dãn, không tile)")
	check(s_normal.region_rect == Rect2(), "region_rect = 0 (dùng nguyên texture)")

	print("[3] Không texture riêng: hover/disabled dùng texture_normal trắng, pressed tối qua pressed_modulate")
	var s_hover := btn.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s_hover != null and s_hover.texture == tex and s_hover.modulate_color == Color.WHITE,
		"hover dùng lại texture_normal, tint trắng")
	var s_disabled := btn.get_theme_stylebox(&"disabled") as StyleBoxTexture
	check(s_disabled != null and s_disabled.texture == tex and s_disabled.modulate_color == Color.WHITE,
		"disabled dùng lại texture_normal, tint trắng")
	var s_pressed := btn.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_pressed != null and s_pressed.texture == tex
		and s_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"pressed dùng lại texture_normal, tint = pressed_modulate 0.8 (tối đi 20%)")

	print("[4] Texture riêng thắng pressed_modulate (acceptance 7, 15)")
	var tex_pressed := make_texture(32, 18)
	var tex_hover := make_texture(16, 16)
	btn.texture_pressed = tex_pressed
	btn.texture_hover = tex_hover
	s_pressed = btn.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_pressed.texture == tex_pressed and s_pressed.modulate_color == Color.WHITE,
		"texture_pressed riêng được dùng, tint trắng (bỏ qua pressed_modulate)")
	s_hover = btn.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s_hover.texture == tex_hover and s_hover.modulate_color == Color.WHITE,
		"texture_hover riêng được dùng")
	btn.texture_pressed = null
	btn.texture_hover = null
	s_pressed = btn.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_pressed.texture == tex and s_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8)),
		"bỏ texture_pressed → pressed quay lại texture_normal + pressed_modulate")
	s_hover = btn.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s_hover.texture == tex and s_hover.modulate_color == Color.WHITE,
		"bỏ texture_hover → hover quay lại texture_normal trắng")
	btn.pressed_modulate = Color(0.5, 0.5, 0.5)
	s_pressed = btn.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_pressed.modulate_color.is_equal_approx(Color(0.5, 0.5, 0.5)),
		"đổi pressed_modulate → pressed tint theo (stylebox được dựng lại)")
	check((btn.get_theme_stylebox(&"hover") as StyleBoxTexture).modulate_color == Color.WHITE,
		"đổi pressed_modulate không ảnh hưởng hover")
	btn.pressed_modulate = Color(0.8, 0.8, 0.8)

	print("[5] Xoá hết texture → flat trở lại đúng object đã capture (acceptance 9)")
	btn.texture_normal = null
	check(btn.get_theme_stylebox(&"normal") == flat_normal, "normal trả về đúng object flat đã capture")
	check(btn.get_theme_stylebox(&"hover") == flat_hover, "hover trả về flat")
	check(btn.get_theme_stylebox(&"pressed") == flat_pressed, "pressed trả về flat (pressed_modulate không còn áp dụng)")
	check(btn.get_theme_stylebox(&"disabled") == flat_disabled, "disabled trả về flat")
	check(btn.get_theme_stylebox(&"focus") == flat_focus, "focus không bao giờ bị thay")

	print("[6] Texture lớn không đổi minimum size (acceptance 6)")
	var big := make_texture(4000, 2250)
	btn.texture_normal = big
	var s_big := btn.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(s_big != null and s_big.texture == big, "gắn texture 4000x2250")
	check(s_big.get_minimum_size() == Vector2.ZERO, "StyleBoxTexture margin 0 → minimum size 0")
	check(btn.get_combined_minimum_size() == Vector2(115, 65),
		"nút giữ minimum (115, 65) dù texture 4000x2250 (min thực tế: %s)" % btn.get_combined_minimum_size())
	btn.texture_normal = null
	check(btn.get_theme_stylebox(&"normal") == flat_normal, "xoá texture lớn → flat trở lại")

	print("[7] clip_text giữ text khỏi minimum size (acceptance 11)")
	var long_text := "New Game Continue Settings Exit - chuỗi dài không có chỗ xuống dòng"
	btn.text = long_text
	check(btn.text == long_text, "text là property native, đổi lúc chạy được")
	check(btn.get_combined_minimum_size() == Vector2(115, 65),
		"text dài + clip_text → minimum không đổi (min thực tế: %s)" % btn.get_combined_minimum_size())
	btn.text = "Button"

	print("[8] Preview 16:9 và nút không nối tín hiệu (acceptance 2, 8, 10)")
	var cms := btn.custom_minimum_size
	check(cms == Vector2(115, 65), "preview custom_minimum_size = (115, 65)")
	var ratio_err := absf(cms.y - cms.x * 9.0 / 16.0)
	check(ratio_err <= 1.0, "16:9 trong một pixel ở kích thước preview (chênh %.4f px)" % ratio_err)
	check(btn.get_signal_connection_list(&"pressed").is_empty(), "không connect signal pressed nào")

	btn.free()
	_report_and_quit()


func _report_and_quit() -> void:
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)
