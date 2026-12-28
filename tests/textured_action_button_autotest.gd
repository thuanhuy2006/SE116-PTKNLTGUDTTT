extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động TexturedActionButton.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục; scene tree là đặc tả); hợp đồng ràng buộc của
## component được diễn giải trực tiếp trong các nhóm check bên dưới: một node Button duy nhất với
## text native, texture áp dụng cả trong editor (tool script) lẫn lúc chạy, texture kéo dãn một
## mảnh (margin 0, stretch, không nine-patch), pressed tối qua pressed_modulate, xoá hết texture
## → flat của scene trở lại đúng object.
## Chạy: godot --headless --path . --script res://tests/textured_action_button_autotest.gd
## Tự động được phần headless của acceptance 2, 6, 7, 8, 9, 11, 15, 16; phần cần editor
## viewport hoặc chuột thật (thấy texture trong editor, cảm giác nhấn bằng chuột) để lại kiểm tra tay.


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

	print("[3] Không texture riêng: hover sáng qua hover_modulate, disabled mờ qua disabled_modulate, pressed tối + lún")
	var s_hover := btn.get_theme_stylebox(&"hover") as StyleBoxTexture
	check(s_hover != null and s_hover.texture == tex
		and s_hover.modulate_color.is_equal_approx(btn.hover_modulate),
		"hover dùng lại texture_normal, tint = hover_modulate")
	var s_disabled := btn.get_theme_stylebox(&"disabled") as StyleBoxTexture
	check(s_disabled != null and s_disabled.texture == tex
		and s_disabled.modulate_color.is_equal_approx(btn.disabled_modulate),
		"disabled dùng lại texture_normal, tint = disabled_modulate (khử bão hòa / mờ)")
	var s_pressed := btn.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_pressed != null and s_pressed.texture == tex
		and s_pressed.modulate_color.is_equal_approx(Color(0.8, 0.8, 0.8))
		and is_equal_approx(s_pressed.expand_margin_top, -btn.pressed_offset_y)
		and is_equal_approx(s_pressed.expand_margin_bottom, btn.pressed_offset_y),
		"pressed dùng lại texture_normal, tint = pressed_modulate 0.8 + lún dọc pressed_offset_y")

	print("[4] Texture riêng thắng state modulate (acceptance 7, 15)")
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
	check(s_hover.texture == tex and s_hover.modulate_color.is_equal_approx(btn.hover_modulate),
		"bỏ texture_hover → hover quay lại texture_normal + hover_modulate")
	btn.pressed_modulate = Color(0.5, 0.5, 0.5)
	s_pressed = btn.get_theme_stylebox(&"pressed") as StyleBoxTexture
	check(s_pressed.modulate_color.is_equal_approx(Color(0.5, 0.5, 0.5)),
		"đổi pressed_modulate → pressed tint theo (stylebox được dựng lại)")
	check((btn.get_theme_stylebox(&"hover") as StyleBoxTexture).modulate_color.is_equal_approx(btn.hover_modulate),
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

	print("[9] Chuyển tiếp biên 9-slice + PrimaryActionButton / SecondaryActionButton trên nhãn ngắn và dài")
	btn.texture_normal = tex
	btn.texture_margin_left = 18.0
	btn.texture_margin_top = 12.0
	btn.texture_margin_right = 18.0
	btn.texture_margin_bottom = 12.0
	for st: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var st_box := btn.get_theme_stylebox(st) as StyleBoxTexture
		check(st_box != null and is_equal_approx(st_box.texture_margin_left, 18.0)
			and is_equal_approx(st_box.texture_margin_top, 12.0)
			and is_equal_approx(st_box.texture_margin_right, 18.0)
			and is_equal_approx(st_box.texture_margin_bottom, 12.0),
			"9-slice margin 18,12,18,12 áp dụng đủ lên state %s" % String(st))

	var primary_packed := load("res://ui/components/primary_action_button.tscn") as PackedScene
	var secondary_packed := load("res://ui/components/secondary_action_button.tscn") as PackedScene
	check(primary_packed != null and secondary_packed != null,
		"load được primary_action_button.tscn và secondary_action_button.tscn")
	if primary_packed != null and secondary_packed != null:
		var primary_btn := primary_packed.instantiate() as TexturedActionButton
		var secondary_btn := secondary_packed.instantiate() as TexturedActionButton
		root.add_child(primary_btn)
		root.add_child(secondary_btn)
		await frames(2)
		var p_style := primary_btn.get_theme_stylebox(&"normal") as StyleBoxTexture
		var s_style := secondary_btn.get_theme_stylebox(&"normal") as StyleBoxTexture
		check(p_style != null and p_style.texture != null
			and p_style.texture.resource_path == "res://assets/ui/common/btn_primary_9slice.svg",
			"PrimaryActionButton dùng btn_primary_9slice.svg")
		check(p_style != null and is_equal_approx(p_style.texture_margin_left, 18.0)
			and is_equal_approx(p_style.texture_margin_top, 12.0)
			and is_equal_approx(p_style.texture_margin_right, 18.0)
			and is_equal_approx(p_style.texture_margin_bottom, 12.0),
			"PrimaryActionButton áp 9-slice margin 18, 12, 18, 12")
		var p_font := primary_btn.get_theme_font(&"font")
		check(p_font != null and p_font.resource_path == "res://assets/fonts/philosopher_bold.ttf",
			"PrimaryActionButton dùng font philosopher_bold.ttf")
		check(s_style != null and s_style.texture != null
			and s_style.texture.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg",
			"SecondaryActionButton dùng btn_secondary_9slice.svg")
		check(s_style != null and is_equal_approx(s_style.texture_margin_left, 18.0)
			and is_equal_approx(s_style.texture_margin_top, 12.0)
			and is_equal_approx(s_style.texture_margin_right, 18.0)
			and is_equal_approx(s_style.texture_margin_bottom, 12.0),
			"SecondaryActionButton áp 9-slice margin 18, 12, 18, 12")
		var s_font := secondary_btn.get_theme_font(&"font")
		check(s_font != null and s_font.resource_path == "res://assets/fonts/be_vietnam_pro_medium.ttf",
			"SecondaryActionButton dùng font be_vietnam_pro_medium.ttf")
		check(primary_btn.get_signal_connection_list(&"pressed").is_empty() and not primary_btn.disabled
			and secondary_btn.get_signal_connection_list(&"pressed").is_empty() and not secondary_btn.disabled,
			"PrimaryActionButton và SecondaryActionButton giữ nguyên thụ động (inert)")
		# Kiểm tra nhãn ngắn và dài: 9-slice margin giữ cố định không bị kéo dãn góc.
		primary_btn.clip_text = false
		primary_btn.custom_minimum_size = Vector2(0, 48)
		primary_btn.text = "Hủy"
		var short_min_w := primary_btn.get_combined_minimum_size().x
		primary_btn.text = "Chế độ Vô Tận"
		var wide_min_w := primary_btn.get_combined_minimum_size().x
		var p_after := primary_btn.get_theme_stylebox(&"normal") as StyleBoxTexture
		check(wide_min_w > short_min_w and is_equal_approx(p_after.texture_margin_left, 18.0)
			and is_equal_approx(p_after.texture_margin_right, 18.0),
			"nhãn dài mở rộng chiều ngang (%.1f -> %.1f) nhưng biên 9-slice giữ nguyên 18px" % [short_min_w, wide_min_w])
		primary_btn.free()
		secondary_btn.free()

	print("[10] ToggleRow và ChoiceRow giữ style 9-slice ở trạng thái pressed / hover_pressed")
	var toggle_packed := load("res://ui/components/toggle_row.tscn") as PackedScene
	var choice_packed := load("res://ui/components/choice_row.tscn") as PackedScene
	check(toggle_packed != null and choice_packed != null,
		"load được toggle_row.tscn và choice_row.tscn")
	if toggle_packed != null and choice_packed != null:
		var toggle_row := toggle_packed.instantiate() as ToggleRow
		var choice_row := choice_packed.instantiate() as ChoiceRow
		root.add_child(toggle_row)
		root.add_child(choice_row)
		await frames(2)
		var tb := toggle_row.button
		var t_pressed := tb.get_theme_stylebox(&"pressed") as StyleBoxTexture
		var t_hover_pressed := tb.get_theme_stylebox(&"hover_pressed") as StyleBoxTexture
		check(t_pressed != null and t_pressed.texture != null
			and t_pressed.texture.resource_path == "res://assets/ui/common/btn_primary_9slice.svg"
			and is_equal_approx(t_pressed.texture_margin_left, 18.0)
			and is_equal_approx(t_pressed.texture_margin_top, 12.0)
			and is_equal_approx(t_pressed.texture_margin_right, 18.0)
			and is_equal_approx(t_pressed.texture_margin_bottom, 12.0),
			"ToggleRow pressed dùng StyleBoxTexture btn_primary_9slice.svg (18, 12, 18, 12)")
		check(t_hover_pressed != null and t_hover_pressed.texture != null
			and t_hover_pressed.texture.resource_path == "res://assets/ui/common/btn_primary_9slice.svg"
			and is_equal_approx(t_hover_pressed.texture_margin_left, 18.0)
			and is_equal_approx(t_hover_pressed.texture_margin_top, 12.0)
			and is_equal_approx(t_hover_pressed.texture_margin_right, 18.0)
			and is_equal_approx(t_hover_pressed.texture_margin_bottom, 12.0)
			and t_hover_pressed.modulate_color.is_equal_approx(tb.hover_modulate),
			"ToggleRow hover_pressed giữ StyleBoxTexture btn_primary_9slice.svg kèm hover_modulate")
		var cb := choice_row.button
		var c_hover_pressed := cb.get_theme_stylebox(&"hover_pressed") as StyleBoxTexture
		check(c_hover_pressed != null and c_hover_pressed.texture != null
			and c_hover_pressed.texture.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg"
			and is_equal_approx(c_hover_pressed.texture_margin_left, 18.0)
			and is_equal_approx(c_hover_pressed.texture_margin_top, 12.0)
			and is_equal_approx(c_hover_pressed.texture_margin_right, 18.0)
			and is_equal_approx(c_hover_pressed.texture_margin_bottom, 12.0),
			"ChoiceRow hover_pressed giữ StyleBoxTexture btn_secondary_9slice.svg (18, 12, 18, 12)")
		toggle_row.free()
		choice_row.free()

	btn.free()
	_report_and_quit()
