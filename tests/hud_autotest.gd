extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động HUD (ticket T2 — brain/hud_tickets.md T2: CircularFrameWidget + WeaponSlot;
## hợp đồng brain/HUD_plan.md §"CircularFrameWidget" + §"WeaponBar and WeaponSlot" — nửa WeaponSlot).
## Suite gọi duck-typed (call/get/set, không tham chiếu class_name của dự án) để chạy được cả lúc
## scene chưa tồn tại (bước đỏ TDD) — load scene thất bại là FAIL, exit != 0. T3 sẽ mở rộng file này
## (cluster / weapon bar / day-night / boss / setters / contract).
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless \
##        --path . --script res://tests/hud_autotest.gd
## Nhóm check: frame — cấu trúc + export mặc định + preview 120; quy tắc caption; màu dự phòng +
## đổi diameter (cmin / bán kính / font); slot — cấu trúc + mặc định "Sword" + capture stylebox;
## set_active hoán đổi stylebox theo identity và khôi phục; active khác normal; icon che label;
## font label suy ra theo cỡ ô ở canvas 648 (38.4 → 7) và canvas 1080 (64 → 11); sạch token gameplay.

const FRAME_SCENE := "res://ui/components/circular_frame_widget.tscn"
const SLOT_SCENE := "res://ui/hud/weapon_slot.tscn"
const FRAME_GD := "res://ui/components/circular_frame_widget.gd"
const SLOT_GD := "res://ui/hud/weapon_slot.gd"
const GEOM_EPS := 0.05


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Harness: tắt content scale để canvas unit = pixel, rồi đặt size canvas chính xác.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	var packed_frame: PackedScene = load(FRAME_SCENE)
	check(packed_frame != null, "load được " + FRAME_SCENE)
	var packed_slot: PackedScene = load(SLOT_SCENE)
	check(packed_slot != null, "load được " + SLOT_SCENE)
	if packed_frame == null or packed_slot == null:
		_report_and_quit()
		return

	print("[1] Frame: cấu trúc scene + export mặc định")
	await _section_frame_defaults(packed_frame)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[2] Frame: quy tắc hiển thị caption")
	await _section_frame_caption(packed_frame)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[3] Frame: màu dự phòng + đổi diameter (cmin / bán kính / font)")
	await _section_frame_fallback(packed_frame)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[4] Slot: cấu trúc scene + export mặc định + stylebox capture")
	await _section_slot_defaults(packed_slot)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[5] Slot: set_active hoán đổi stylebox theo identity + khôi phục")
	await _section_slot_active_identity(packed_slot)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[6] Slot: style active khác normal (viền sáng vs mờ)")
	await _section_slot_styles_differ(packed_slot)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[7] Slot: icon che label")
	await _section_slot_icon_hides_label(packed_slot)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[8] Slot: font name suy ra theo cỡ ô (canvas 648 / 1080)")
	await _section_slot_font_canvases(packed_slot)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[9] Sạch token gameplay: CircularFrameWidget + WeaponSlot")
	await _section_script_clean()

	_report_and_quit()


## ── [1] frame: cấu trúc + export mặc định ──────────────────────────────────────
func _section_frame_defaults(packed: PackedScene) -> void:
	var frame := packed.instantiate() as Control
	root.add_child(frame)
	await frames(2)

	var circle := frame.get_node_or_null("Circle") as Panel
	var art := frame.get_node_or_null("Art") as TextureRect
	var caption := frame.get_node_or_null("Caption") as Label
	check(all_valid([frame, circle, art, caption]),
		"tree Circle(Panel) → Art(TextureRect) → Caption(Label) đúng thứ tự")
	check(circle.get_index() == 0 and art.get_index() == 1 and caption.get_index() == 2,
		"thứ tự con: Circle / Art / Caption (thứ tự vẽ)")
	check(frame.mouse_filter == Control.MOUSE_FILTER_IGNORE, "frame root mouse_filter = IGNORE")
	check(circle.mouse_filter + art.mouse_filter + caption.mouse_filter == 3 * Control.MOUSE_FILTER_IGNORE,
		"Circle/Art/Caption đều mouse_filter = IGNORE")

	check(frame.get("diameter") == 120.0, "diameter mặc định 120")
	check(frame.get("texture") == null, "texture mặc định null")
	check(frame.get("fallback_color").is_equal_approx(Color.WHITE), "fallback_color mặc định trắng")
	check(frame.get("caption") == "", "caption mặc định rỗng")

	check(frame.size.is_equal_approx(Vector2(120.0, 120.0)), "preview scene 120x120 (thực tế %s)" % frame.size)
	check(frame.custom_minimum_size.is_equal_approx(Vector2.ONE * 120.0),
		"custom_minimum_size = diameter (120x120, thực tế %s)" % frame.custom_minimum_size)

	check(art.texture == null and not art.visible, "texture null → Art ẩn")
	check(not caption.visible, "caption rỗng → Caption ẩn")
	check(art.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"Art KEEP_ASPECT_CENTERED")

	var style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null, "Circle có stylebox panel là StyleBoxFlat")
	if style != null:
		check(style.corner_radius_top_left == roundi(120.0 / 2.0)
			and style.corner_radius_top_right == roundi(120.0 / 2.0)
			and style.corner_radius_bottom_right == roundi(120.0 / 2.0)
			and style.corner_radius_bottom_left == roundi(120.0 / 2.0),
			"bốn corner radius = roundi(diameter/2) = 60")
		check(style.bg_color.is_equal_approx(Color.WHITE),
			"circle bg_color = fallback_color (trắng)")
		check(style.anti_aliasing == true, "circle anti_aliasing bật (mặc định engine)")
	check(caption.get_theme_font_size("font_size") == maxi(1, roundi(120.0 * 0.12)),
		"caption font = roundi(120 × 0.12) = 14")

	frame.free()


## ── [2] frame: quy tắc hiển thị caption ────────────────────────────────────────
func _section_frame_caption(packed: PackedScene) -> void:
	var frame := packed.instantiate() as Control
	root.add_child(frame)
	await frames(2)
	var art := frame.get_node("Art") as TextureRect
	var caption := frame.get_node("Caption") as Label

	frame.set("caption", "Foxy")
	check(caption.visible and caption.text == "Foxy", "caption đặt 'Foxy' + chưa có ảnh → hiện")
	check(caption.get_theme_font_size("font_size") == maxi(1, roundi(120.0 * 0.12)),
		"caption font giữ roundi(diameter × 0.12) = 14")

	frame.set("caption", "")
	check(not caption.visible, "caption rỗng → ẩn")

	var tex := make_texture(16, 16)
	frame.set("texture", tex)
	check(art.visible and art.texture == tex, "texture đặt → Art hiện, texture đúng identity")
	check(not caption.visible, "có texture → Caption ẩn dù caption đang đặt")

	var tex2 := make_texture(16, 16)
	frame.set("texture", tex2)
	check(art.texture == tex2, "texture swap: Art.tex đổi theo identity")

	frame.set("texture", null)
	check(not art.visible, "texture null → Art ẩn lại")
	check(not caption.visible, "caption vẫn rỗng → ẩn")
	frame.set("caption", "Foxy")
	check(caption.visible and caption.text == "Foxy", "caption đặt + không texture → hiện lại")

	frame.free()


## ── [3] frame: màu dự phòng + đổi diameter ─────────────────────────────────────
func _section_frame_fallback(packed: PackedScene) -> void:
	var frame := packed.instantiate() as Control
	frame.set("fallback_color", Color("#F5A623"))
	root.add_child(frame)
	await frames(2)
	var circle := frame.get_node("Circle") as Panel
	var caption := frame.get_node("Caption") as Label

	var style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null and style.bg_color.is_equal_approx(Color("#F5A623")),
		"fallback_color #F5A623 → stylebox bg (dựng lại từ export)")

	frame.set("diameter", 96.0)
	check(frame.custom_minimum_size.is_equal_approx(Vector2.ONE * 96.0),
		"diameter 96 → custom_minimum_size 96x96 (thực tế %s)" % frame.custom_minimum_size)
	# Đọc lại stylebox sau khi đổi diameter: script dựng StyleBoxFlat mới, object cũ không còn override.
	var style_after := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style_after != null and style_after.corner_radius_top_left == roundi(96.0 / 2.0),
		"diameter 96 → corner radius roundi(48) = 48")
	check(caption.get_theme_font_size("font_size") == maxi(1, roundi(96.0 * 0.12)),
		"diameter 96 → caption font roundi(11.52) = 12")

	frame.free()


## ── [4] slot: cấu trúc + export mặc định + capture ─────────────────────────────
func _section_slot_defaults(packed: PackedScene) -> void:
	var slot := packed.instantiate() as Panel
	root.add_child(slot)
	await frames(2)

	var icon := slot.get_node_or_null("Icon") as TextureRect
	var name_label := slot.get_node_or_null("Name") as Label
	check(all_valid([slot, icon, name_label]), "tree Icon(TextureRect) → Name(Label) đúng thứ tự")
	check(icon.get_index() == 0 and name_label.get_index() == 1, "thứ tự con: Icon / Name")
	check(slot.mouse_filter == Control.MOUSE_FILTER_IGNORE, "slot root (Panel) mouse_filter = IGNORE")
	check(icon.mouse_filter + name_label.mouse_filter == 2 * Control.MOUSE_FILTER_IGNORE,
		"Icon/Name đều mouse_filter = IGNORE")

	check(slot.size.is_equal_approx(Vector2(64.0, 64.0)), "preview scene 64x64 (thực tế %s)" % slot.size)
	check(slot.get("weapon_name") == "Sword", "weapon_name mặc định 'Sword'")
	check(name_label.text == "Sword", "Name text = weapon_name 'Sword'")
	check(slot.get("icon") == null, "icon mặc định null")
	check(not icon.visible and name_label.visible, "không icon → Icon ẩn, Name hiện")
	check(name_label.get_theme_font_size("font_size") == maxi(1, roundi(64.0 * 11.0 / 64.0)),
		"font Label = roundi(size.x × 11/64) = 11 khi size 64")

	var normal_style := slot.get_theme_stylebox("panel") as StyleBoxFlat
	check(normal_style != null, "slot có stylebox panel (scene authored normal)")
	var active_style := slot.get("active_style") as StyleBoxFlat
	check(active_style != null, "scene gán stylebox active qua export 'active_style'")

	slot.free()


## ── [5] slot: identity swap + khôi phục ────────────────────────────────────────
func _section_slot_active_identity(packed: PackedScene) -> void:
	var slot := packed.instantiate() as Panel
	root.add_child(slot)
	await frames(2)
	var normal_style := slot.get_theme_stylebox("panel") as StyleBoxFlat
	var active_style := slot.get("active_style") as StyleBoxFlat

	check(normal_style != null and active_style != null and normal_style != active_style,
		"normal và active là hai sub-resource khác nhau")

	slot.call("set_active", true)
	var active_now := slot.get_theme_stylebox("panel")
	check(active_now == active_style, "set_active(true) → override swap đúng object active")
	check(active_now != normal_style, "override không còn object normal")

	slot.call("set_active", true)
	check(slot.get_theme_stylebox("panel") == active_style, "set_active(true) lặp lại: vẫn object active")

	slot.call("set_active", false)
	check(slot.get_theme_stylebox("panel") == normal_style, "set_active(false) → khôi phục đúng object normal")

	slot.free()


## ── [6] slot: active khác normal ───────────────────────────────────────────────
func _section_slot_styles_differ(packed: PackedScene) -> void:
	var slot := packed.instantiate() as Panel
	root.add_child(slot)
	await frames(2)
	var normal_style := slot.get_theme_stylebox("panel") as StyleBoxFlat
	slot.call("set_active", true)
	var active_style := slot.get_theme_stylebox("panel") as StyleBoxFlat

	check(normal_style != null and active_style != null, "hai stylebox đều StyleBoxFlat")
	check(not normal_style.border_color.is_equal_approx(active_style.border_color),
		"border màu khác nhau: normal %.2f alpha vs active %.2f alpha"
			% [normal_style.border_color.a, active_style.border_color.a])
	check(normal_style.border_color.a < 1.0, "normal viền mờ (alpha < 1 → dim)")
	check(active_style.border_color.is_equal_approx(Color.WHITE), "active viền trắng đậm (bright white)")
	check(normal_style.bg_color.a < 1.0, "normal fill translucent (alpha < 1)")
	check(normal_style.bg_color.get_luminance() < 0.25, "normal fill tối (luminance < 0.25)")
	check(active_style.bg_color.is_equal_approx(normal_style.bg_color), "active giữ cùng fill tối mờ trong suốt")
	slot.call("set_active", false)
	slot.free()


## ── [7] slot: icon che label ───────────────────────────────────────────────────
func _section_slot_icon_hides_label(packed: PackedScene) -> void:
	var slot := packed.instantiate() as Panel
	root.add_child(slot)
	await frames(2)
	var icon := slot.get_node("Icon") as TextureRect
	var name_label := slot.get_node("Name") as Label

	slot.set("weapon_name", "Hammer")
	check(name_label.text == "Hammer", "weapon_name đặt 'Hammer' → label text đổi theo")

	var tex := make_texture(10, 10)
	slot.set("icon", tex)
	check(icon.visible and icon.texture == tex, "icon đặt → Icon hiện, texture đúng identity")
	check(not name_label.visible, "có icon → Name ẩn")
	check(name_label.text == "Hammer", "Name vẫn giữ text 'Hammer' khi ẩn")

	slot.set("icon", null)
	check(not icon.visible and icon.texture == null, "icon null → Icon ẩn, bỏ texture")
	check(name_label.visible and name_label.text == "Hammer", "Name hiện lại với text 'Hammer'")

	slot.free()


## ── [8] slot: font name suy ra theo cỡ ô ở các canvas ──────────────────────────
func _section_slot_font_canvases(packed: PackedScene) -> void:
	# Cỡ ô = tỷ lệ spec × chiều cao canvas (chủ sở hữu trong T3 đẩy xuống): 648 → 38.4;
	# 1080 → 64. Canvas điều khiển qua Window content scale tắt + root.size; đọc qua Control.
	root.size = Vector2i(1152, 648)
	await frames(2)
	var slot := packed.instantiate() as Panel
	slot.set("size", Vector2(38.4, 38.4))
	root.add_child(slot)
	await frames(2)
	check(slot.get_viewport_rect().size == Vector2(1152.0, 648.0),
		"đọc get_viewport_rect qua Control con: canvas 1152x648 (thực tế %s)" % slot.get_viewport_rect().size)
	check(slot.size.is_equal_approx(Vector2(38.4, 38.4)), "cỡ ô 38.4 (tỷ lệ 0.0593 × 648)")
	check(slot.get("weapon_name") == "Sword", "slot canvas 648 giữ weapon_name 'Sword'")
	var label := slot.get_node("Name") as Label
	check(label.get_theme_font_size("font_size") == maxi(1, roundi(38.4 * 11.0 / 64.0)),
		"canvas 648: font = roundi(38.4 × 11/64) = 7")
	slot.free()

	root.size = Vector2i(1152, 1080)
	await frames(2)
	var slot2 := packed.instantiate() as Panel
	slot2.set("size", Vector2(64.0, 64.0))
	root.add_child(slot2)
	await frames(2)
	check(slot2.get_viewport_rect().size == Vector2(1152.0, 1080.0),
		"canvas 1152x1080 (thực tế %s)" % slot2.get_viewport_rect().size)
	check((slot2.get_node("Name") as Label).get_theme_font_size("font_size")
		== maxi(1, roundi(64.0 * 11.0 / 64.0)), "canvas 1080: font = roundi(64 × 11/64) = 11")
	slot2.free()
	root.size = Vector2i(1152, 648)
	await frames(2)


## ── [9] sạch token gameplay: phù hợp kế hoạch check 12 (trừ hud_host) ──────────
func _section_script_clean() -> void:
	const FORBIDDEN: Array[String] = [
		"change_scene", "quit", "mouse_mode", "Input.", "save", "paused",
		"get_nodes_in_group", "DayNight", "Health", "current_weapon", "tr(", "func _draw",
	]
	for path in [FRAME_GD, SLOT_GD]:
		var text := FileAccess.get_file_as_string(path)
		check(text != "", "%s tồn tại và đọc được" % path)
		var clean := true
		for token in FORBIDDEN:
			if text.contains(token):
				clean = false
				print("    - token cấm '%s' xuất hiện trong %s" % [token, path])
		check(clean, "%s không chứa token gameplay (%d token cấm)" % [path, FORBIDDEN.size()])
		var connect_lines := 0
		var only_resized := true
		for line in text.split("\n"):
			if line.contains("connect("):
				connect_lines += 1
				if not line.contains("resized.connect"):
					only_resized = false
					print("    - connect không phải resized: '%s'" % line.strip_edges())
		check(only_resized,
			"%s: mọi dòng connect( chỉ là resized.connect (đếm %d)" % [path, connect_lines])
