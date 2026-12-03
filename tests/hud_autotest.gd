extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động HUD (hợp đồng: ADR 0001 sizing theo tỷ lệ chiều cao viewport + ADR 0004
## component sở hữu bố cục).
## T2: CircularFrameWidget + WeaponSlot ([1]–[9]). T3: cấu trúc game_hud + cluster / weapon bar /
## ngày-đêm / boss + bảy setter + HudContract ([10]–[19]). Suite gọi duck-typed (call/get/set,
## không tham chiếu class_name của dự án; hợp đồng nạp bằng load().call) để bước đỏ chạy được
## khi scene chưa tồn tại — load scene thất bại là FAIL, exit != 0.
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless --fixed-fps 60 \
##        --path . --script res://tests/hud_autotest.gd
## (--fixed-fps 60 cần cho chuỗi mất máu boss ở [17]; với các nhóm khác vô hại.)
## Nhóm check: [1]–[9] như T2 (frame/slot). [10] cấu trúc scene + unique names + mouse_filter;
## [11] harmony cluster ở canvas 1080; [12] overflow spacing chạm sàn; [13] tỷ lệ sizing
## 1080/648/864 + resize tính lại; [14] weapon bar hình học + nhãn + active index; [15] bảy
## setter; [16] ngày-đêm; [17] boss + chuỗi mất máu + xếp hàng khi ẩn; [18] hợp đồng bind
## (đủ / con / idempotent / sai arity / ủy quyền); [19] neo và resize giữ mép, tăng vào trong.
## JR1 bổ sung: [20] bề mặt chữ — Counter/MessageBanner/Hint/KeyFooter cấu trúc + setter
## counter (rỗng ẩn) + hint owner-match; [21] banner giữ/mờ (CẦN --fixed-fps 60: duration
## 2.5 s giữ alpha đầy ≥ 2.1 s rồi mờ 0.4 s, gọi lại giữa pha mờ restart, duration 0.3 s khởi
## điểm dưới alpha đầy); [22] layout chữ (S3): counter căn giữa nở hai chiều + lề trên, footer
## bám đáy-trái, banner đỉnh 0.165h, hint đỉnh 0.82h, font theo tỷ lệ ở 648/864/1080.
## Mở rộng: [23] boss shield — set_shield bật → fill = shield_fill_color authored
## (parity legacy xám 0.55/0.6/0.65), tắt → khôi phục màu gauge authored; màu
## authored trong scene, không phải hằng script (ADR 0004).

const FRAME_SCENE := "res://ui/components/circular_frame_widget.tscn"
const SLOT_SCENE := "res://ui/hud/weapon_slot.tscn"
const FRAME_GD := "res://ui/components/circular_frame_widget.gd"
const SLOT_GD := "res://ui/hud/weapon_slot.gd"
const GEOM_EPS := 0.05
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const CLUSTER_SCENE := "res://ui/hud/player_status_cluster.tscn"
const BAR_SCENE := "res://ui/hud/weapon_bar.tscn"
const BOSS_SCENE := "res://ui/hud/boss_status_bar.tscn"
const CONTRACT_GD := "res://ui/hud/hud_contract.gd"
const BANNER_GD := "res://ui/hud/message_banner.gd"
const BOSS_SVG_ASPECT := 1760.0 / 136.0


## ── Stub nguồn cho test hợp đồng [18] (RefCounted thuần, khai báo signal chuẩn) ──
class FullSource:
	extends RefCounted
	signal player_health_changed(current: float, max_val: float)
	signal ultimate_charge_changed(current: float, max_val: float)
	signal weapon_resource_changed(current: float, max_val: float)
	signal active_weapon_changed(weapon_index: int)
	signal day_phase_changed(is_day: bool)
	signal boss_health_changed(current: float, max_val: float)
	signal boss_active_changed(active: bool)


class SubsetSource:
	extends RefCounted
	signal player_health_changed(current: float, max_val: float)
	signal day_phase_changed(is_day: bool)


class WrongAritySource:
	extends RefCounted
	signal player_health_changed(current: float, max_val: float, extra: int)
	signal day_phase_changed(is_day: bool)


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
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[10] Cấu trúc scene game_hud + unique names + mouse_filter")
	await _section_structure()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[11] Cluster giấu sau avatar + giật cấp ở 648 / 1080")
	await _section_cluster_harmony()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[12] Cluster avatar nhỏ: giữ giật cấp + chiều cao cụm theo cột")
	await _section_cluster_overflow()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[13] GameHud: tỷ lệ sizing 1080 / 648 / 864 + resize tính lại")
	await _section_ratio_sizing()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[14] Weapon bar: hình học + nhãn + active index")
	await _section_weapon_bar()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[15] GameHud: bảy setter")
	await _section_setters()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[16] Ngày-đêm indicator")
	await _section_day_night()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[17] Boss bar + chuỗi mất máu + xếp hàng khi ẩn")
	await _section_boss_bar()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[18] Hợp đồng nguồn→setter (bind)")
	await _section_contract()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[19] Neo và resize: giữ mép, tăng vào trong")
	await _section_anchors()

	print("[20] Bề mặt chữ (JR1): cấu trúc + Counter/Hint setter")
	await _section_text_surfaces()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[21] Banner (JR1): timing giữ/mờ + gọi lại + duration ngắn")
	await _section_banner_timing()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[22] Layout bề mặt chữ (JR1 / S3): 648 / 864 / 1080")
	await _section_text_layout()

	print("[23] Boss shield: set_shield đổi/khôi phục màu fill gauge boss")
	await _section_boss_shield()

	print("[24] Chuyển tiếp export theo nhóm trên composite HUD (ADR 0008)")
	await _section_composite_export_forwarding()

	_report_and_quit()


## ── [1] frame: cấu trúc + export mặc định ──────────────────────────────────────
func _section_frame_defaults(packed: PackedScene) -> void:
	var frame := packed.instantiate() as Control
	root.add_child(frame)
	await frames(2)

	var clip := frame.get_node_or_null("ApertureClip") as Panel
	var frame_rect := frame.get_node_or_null("Frame") as TextureRect
	var circle := clip.get_node_or_null("Circle") as Panel if clip != null else null
	var art := clip.get_node_or_null("Art") as TextureRect if clip != null else null
	var dial_pivot := clip.get_node_or_null("DialPivot") as Control if clip != null else null
	var dial_primary := dial_pivot.get_node_or_null("DialPrimary") as TextureRect if dial_pivot != null else null
	var dial_secondary := dial_pivot.get_node_or_null("DialSecondary") as TextureRect if dial_pivot != null else null
	var caption := clip.get_node_or_null("Caption") as Label if clip != null else null
	check(all_valid([frame, clip, frame_rect, circle, art, dial_pivot, dial_primary, dial_secondary, caption]),
		"tree ApertureClip(Panel) → [Circle, Art, DialPivot(DialPrimary, DialSecondary), Caption] + Frame(TextureRect)")
	if not all_valid([frame, clip, frame_rect, circle, art, dial_pivot, dial_primary, dial_secondary, caption]):
		frame.free()
		return
	check(clip.get_index() == 0 and frame_rect.get_index() == 1,
		"thứ tự con root: ApertureClip (0) → Frame (1) vẽ đè lên trên")
	check(circle.get_index() == 0 and art.get_index() == 1 and dial_pivot.get_index() == 2 and caption.get_index() == 3,
		"thứ tự con ApertureClip: Circle / Art / DialPivot / Caption")
	check(clip.clip_children == CanvasItem.CLIP_CHILDREN_ONLY,
		"ApertureClip bật clip_children = CLIP_CHILDREN_ONLY")
	check(frame.mouse_filter == Control.MOUSE_FILTER_IGNORE, "frame root mouse_filter = IGNORE")
	check(clip.mouse_filter + frame_rect.mouse_filter + circle.mouse_filter + art.mouse_filter
		+ dial_pivot.mouse_filter + dial_primary.mouse_filter + dial_secondary.mouse_filter + caption.mouse_filter
		== 8 * Control.MOUSE_FILTER_IGNORE,
		"mọi node con của CircularFrameWidget đều mouse_filter = IGNORE")

	check(absf(float(frame.get("diameter")) - 96.0) <= 0.001,
		"diameter authored 96.0 (canvas cơ sở 648)")
	check(frame.get("frame_texture") == null, "frame_texture mặc định null")
	check(absf(float(frame.get("aperture_ratio")) - 1.0) <= 0.001, "aperture_ratio mặc định 1.0")
	check(absf(float(frame.get("overbleed_ratio")) - 0.01) <= 0.0001, "overbleed_ratio mặc định 0.01")
	check(frame.get("texture") == null, "texture mặc định null")
	check(frame.get("fallback_color").is_equal_approx(Color.WHITE), "fallback_color mặc định trắng")
	check(frame.get("caption") == "", "caption mặc định rỗng")

	check(frame.size.is_equal_approx(Vector2(96.0, 96.0)),
		"preview scene 96x96 (thực tế %s)" % frame.size)
	check(frame.custom_minimum_size.is_equal_approx(Vector2.ONE * 96.0),
		"custom_minimum_size = diameter (96x96, thực tế %s)" % frame.custom_minimum_size)
	check(clip.size.is_equal_approx(Vector2(96.0, 96.0)) and clip.position.is_equal_approx(Vector2.ZERO),
		"không frame_texture → ApertureClip phủ toàn bộ 96x96 tại (0, 0)")

	check(circle.visible, "texture null → Circle (đĩa dự phòng) hiện")
	check(art.texture == null and not art.visible, "texture null → Art ẩn")
	check(not dial_pivot.visible, "chưa nạp dial → DialPivot ẩn")
	check(not caption.visible, "caption rỗng → Caption ẩn")
	check(not frame_rect.visible, "frame_texture null → Frame ẩn")
	check(art.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		and art.expand_mode == TextureRect.EXPAND_IGNORE_SIZE,
		"Art KEEP_ASPECT_CENTERED + EXPAND_IGNORE_SIZE")
	check(frame_rect.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		and frame_rect.expand_mode == TextureRect.EXPAND_IGNORE_SIZE,
		"Frame KEEP_ASPECT_CENTERED + EXPAND_IGNORE_SIZE")

	var clip_style := clip.get_theme_stylebox("panel") as StyleBoxFlat
	check(clip_style != null and clip_style.bg_color.is_equal_approx(Color.WHITE)
		and clip_style.corner_radius_top_left == roundi(96.0 / 2.0),
		"ApertureClip dùng StyleBoxFlat tròn trắng đặc (corner radius 48)")
	var style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null, "Circle có stylebox panel là StyleBoxFlat")
	if style != null:
		check(style.corner_radius_top_left == roundi(96.0 / 2.0)
			and style.corner_radius_top_right == roundi(96.0 / 2.0)
			and style.corner_radius_bottom_right == roundi(96.0 / 2.0)
			and style.corner_radius_bottom_left == roundi(96.0 / 2.0),
			"bốn corner radius = roundi(diameter/2) = 48")
		check(style.bg_color.is_equal_approx(Color.WHITE),
			"circle bg_color = fallback_color (trắng)")
		check(style.anti_aliasing == true, "circle anti_aliasing bật (mặc định engine)")
	check(caption.get_theme_font_size("font_size") == maxi(1, roundi(96.0 * 0.12)),
		"caption font = roundi(96 × 0.12) = 12")

	frame.free()


## ── [2] frame: quy tắc hiển thị caption + đĩa dự phòng ─────────────────────────
func _section_frame_caption(packed: PackedScene) -> void:
	var frame := packed.instantiate() as Control
	root.add_child(frame)
	await frames(2)
	var circle := frame.get_node("ApertureClip/Circle") as Panel
	var art := frame.get_node("ApertureClip/Art") as TextureRect
	var caption := frame.get_node("ApertureClip/Caption") as Label

	frame.set("caption", "Foxy")
	check(circle.visible, "chưa có ảnh → Circle (đĩa dự phòng) hiện")
	check(caption.visible and caption.text == "Foxy", "caption đặt 'Foxy' + chưa có ảnh → hiện")
	check(caption.get_theme_font_size("font_size") == maxi(1, roundi(96.0 * 0.12)),
		"caption font giữ roundi(diameter × 0.12) = 12")

	frame.set("caption", "")
	check(not caption.visible and circle.visible, "caption rỗng → Caption ẩn, Circle vẫn hiện")

	var tex := make_texture(16, 16)
	frame.set("caption", "Foxy")
	frame.set("texture", tex)
	check(art.visible and art.texture == tex, "texture đặt → Art hiện, texture đúng identity")
	check(not circle.visible, "có texture → Circle (đĩa dự phòng) ẩn hẳn")
	check(not caption.visible, "có texture → Caption ẩn dù caption đang đặt")

	var tex2 := make_texture(16, 16)
	frame.set("texture", tex2)
	check(art.texture == tex2 and not circle.visible, "texture swap: Art.tex đổi theo identity, Circle vẫn ẩn")

	frame.set("texture", null)
	check(not art.visible and circle.visible, "texture null → Art ẩn lại, Circle hiện lại")
	check(caption.visible and caption.text == "Foxy", "caption đặt + không texture → hiện lại")
	frame.set("caption", "")
	check(not caption.visible, "caption rỗng → ẩn")

	frame.free()


## ── [3] frame: màu dự phòng + đổi diameter + khung & aperture ────────────────────
func _section_frame_fallback(packed: PackedScene) -> void:
	var frame := packed.instantiate() as Control
	frame.set("fallback_color", Color("#F5A623"))
	root.add_child(frame)
	await frames(2)
	var clip := frame.get_node("ApertureClip") as Panel
	var circle := frame.get_node("ApertureClip/Circle") as Panel
	var art := frame.get_node("ApertureClip/Art") as TextureRect
	var caption := frame.get_node("ApertureClip/Caption") as Label
	var frame_rect := frame.get_node("Frame") as TextureRect

	var style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null and style.bg_color.is_equal_approx(Color("#F5A623")),
		"fallback_color #F5A623 → stylebox bg (dựng lại từ export)")

	frame.set("diameter", 120.0)
	check(frame.custom_minimum_size.is_equal_approx(Vector2.ONE * 120.0),
		"diameter 120 → custom_minimum_size 120x120 (thực tế %s)" % frame.custom_minimum_size)
	var style_after := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style_after != null and style_after.corner_radius_top_left == roundi(120.0 / 2.0),
		"diameter 120 → corner radius roundi(60) = 60")
	check(caption.get_theme_font_size("font_size") == maxi(1, roundi(120.0 * 0.12)),
		"diameter 120 → caption font roundi(14.4) = 14")

	# Nạp frame_texture + aperture_ratio + overbleed_ratio: nội dung co vào lỗ mở + 1% overbleed.
	var frame_svg: Texture2D = load("res://assets/ui/frame-player.svg")
	check(frame_svg != null, "load được res://assets/ui/frame-player.svg")
	frame.set("diameter", 96.0)
	frame.set("aperture_ratio", 0.640625)
	frame.set("overbleed_ratio", 0.01)
	frame.set("frame_texture", frame_svg)
	var expected_inner := 96.0 * (0.640625 + 0.01)
	var expected_inset := (96.0 - expected_inner) * 0.5
	check(frame_rect.visible and frame_rect.texture == frame_svg
		and frame_rect.size.is_equal_approx(Vector2(96.0, 96.0)),
		"frame_texture đặt → Frame hiện toàn cỡ 96x96 trên cùng")
	check(absf(clip.size.x - expected_inner) <= 0.05 and absf(clip.size.y - expected_inner) <= 0.05
		and absf(clip.position.x - expected_inset) <= 0.05 and absf(clip.position.y - expected_inset) <= 0.05,
		"ApertureClip cỡ %.2f căn giữa tại %.2f (thực tế pos=%s size=%s)"
			% [expected_inner, expected_inset, clip.position, clip.size])
	check(absf(circle.size.x - expected_inner) <= 0.05 and absf(art.size.x - expected_inner) <= 0.05,
		"Circle và Art khớp kích thước lỗ mở %.2f" % expected_inner)
	var clip_style := clip.get_theme_stylebox("panel") as StyleBoxFlat
	var framed_circle_style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(clip_style != null and clip_style.corner_radius_top_left == roundi(expected_inner / 2.0)
		and framed_circle_style != null and framed_circle_style.corner_radius_top_left == roundi(expected_inner / 2.0),
		"bán kính bo tròn ApertureClip và Circle theo lỗ mở = %d" % roundi(expected_inner / 2.0))

	frame.set("frame_texture", null)
	check(not frame_rect.visible and clip.size.is_equal_approx(Vector2(96.0, 96.0))
		and clip.position.is_equal_approx(Vector2.ZERO),
		"xóa frame_texture → Frame ẩn, ApertureClip trở lại 1.0 × diameter tại (0, 0)")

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

	check(slot.size.is_equal_approx(Vector2(64.0, 64.0)),
		"preview scene 64x64 (thực tế %s)" % slot.size)
	check(slot.get("weapon_name") == "Sword", "weapon_name mặc định 'Sword'")
	check(name_label.text == "Sword", "Name text = weapon_name 'Sword'")
	check(name_label.get_theme_color("font_color").is_equal_approx(Color("#E8EDF3")),
		"Name font_color dự phòng #E8EDF3")
	check(slot.get("icon") == null, "icon mặc định null")
	check(not icon.visible and name_label.visible, "không icon → Icon ẩn, Name hiện")
	check(icon.expand_mode == TextureRect.EXPAND_IGNORE_SIZE
		and icon.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"Icon EXPAND_IGNORE_SIZE + STRETCH_KEEP_ASPECT_CENTERED")
	check(icon.offset_left > 2.0 and icon.offset_top > 2.0
		and icon.offset_right < -2.0 and icon.offset_bottom < -2.0,
		"Icon có đệm lùi trong viền 2px (offsets %.1f/%.1f/%.1f/%.1f)"
			% [icon.offset_left, icon.offset_top, icon.offset_right, icon.offset_bottom])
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
		"border màu khác nhau: normal %s vs active %s"
			% [normal_style.border_color, active_style.border_color])
	check(normal_style.bg_color.is_equal_approx(Color(0, 0, 0, 0.28)), "normal nền đen mờ 28%")
	check(normal_style.border_color.is_equal_approx(Color(1, 1, 1, 0.14)), "normal viền trắng mờ 14%")
	check(normal_style.border_width_left == 1 and normal_style.border_width_top == 1
		and normal_style.border_width_right == 1 and normal_style.border_width_bottom == 1,
		"normal viền 1px bốn cạnh")
	check(active_style.bg_color.is_equal_approx(Color(0, 0, 0, 0.42)), "active nền đen mờ 42%")
	check(active_style.border_color.is_equal_approx(Color(1, 1, 1, 0.9)), "active viền trắng 90%")
	check(active_style.border_width_left == 2 and active_style.border_width_top == 2
		and active_style.border_width_right == 2 and active_style.border_width_bottom == 2,
		"active viền 2px bốn cạnh")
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


## ═══════════════════ T3: cấu trúc + composition + hợp đồng ([10]–[19]) ════════

## Load scene kèm check; trả về null khi thất bại (section tự thoát sau khi check).
func _checked_load(path: String) -> PackedScene:
	var packed: PackedScene = load(path)
	check(packed != null, "load được " + path)
	return packed


func _make_hud(packed: PackedScene) -> Control:
	var hud := packed.instantiate() as Control
	root.add_child(hud)
	await frames(2)
	return hud


func _set_canvas(w: int, h: int) -> void:
	root.size = Vector2i(w, h)
	await frames(2)


func _gauge_inner(gauge: Control) -> float:
	var border := float((gauge.get_node("Track") as Panel).get_theme_stylebox("panel").border_width_left)
	return gauge.size.x - 2.0 * border


func _is_slot_active(slot: Control) -> bool:
	return slot.get_theme_stylebox("panel") == (slot.get("active_style") as StyleBox)


## ── [10] cấu trúc scene game_hud + unique names + mouse_filter ─────────────────
func _section_structure() -> void:
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)

	var cluster := hud.get_node_or_null("PlayerCluster")
	var bar := hud.get_node_or_null("WeaponBar")
	var indicator := hud.get_node_or_null("DayNightIndicator")
	var boss := hud.get_node_or_null("BossBar")
	check(all_valid([cluster, bar, indicator, boss]),
		"GameHud đủ bốn con: PlayerCluster/WeaponBar/DayNightIndicator/BossBar")
	if not all_valid([cluster, bar, indicator, boss]):
		hud.free()
		return
	check(cluster.scene_file_path == CLUSTER_SCENE, "PlayerCluster là instance player_status_cluster.tscn")
	check(bar.scene_file_path == BAR_SCENE, "WeaponBar là instance weapon_bar.tscn")
	check(indicator.scene_file_path == FRAME_SCENE, "DayNightIndicator là instance circular_frame_widget.tscn")
	check(boss.scene_file_path == BOSS_SCENE, "BossBar là instance boss_status_bar.tscn")
	check(not boss.visible, "BossBar authored visible = false (ẩn mặc định)")

	check(hud.get_node_or_null("%PlayerCluster") == cluster, "%PlayerCluster resolve từ root GameHud")
	check(hud.get_node_or_null("%WeaponBar") == bar, "%WeaponBar resolve từ root GameHud")
	check(hud.get_node_or_null("%DayNightIndicator") == indicator, "%DayNightIndicator resolve từ root GameHud")
	check(hud.get_node_or_null("%BossBar") == boss, "%BossBar resolve từ root GameHud")
	var avatar := cluster.get_node_or_null("%Avatar")
	var column := cluster.get_node_or_null("%GaugeColumn")
	var health := cluster.get_node_or_null("%HealthBar")
	var ultimate := cluster.get_node_or_null("%UltimateMeter")
	var weapon_gauge := cluster.get_node_or_null("%WeaponGauge")
	check(all_valid([avatar, column, health, ultimate, weapon_gauge]),
		"cluster: %Avatar/%GaugeColumn/%HealthBar/%UltimateMeter/%WeaponGauge resolve")
	check(column.get_index() < avatar.get_index(),
		"cluster: GaugeColumn vẽ phía sau Avatar (index %d < %d)" % [column.get_index(), avatar.get_index()])
	check(bar.get_node_or_null("%Slots") != null, "%Slots resolve từ WeaponBar")
	var boss_gauge_node := boss.get_node_or_null("%Gauge")
	var boss_frame_node := boss.get_node_or_null("Frame") as TextureRect
	var boss_title_node := boss.get_node_or_null("%Title") as Label
	var boss_pips_node := boss.get_node_or_null("%StagePips") as HBoxContainer
	check(boss_gauge_node != null, "%Gauge resolve từ BossBar")
	check(boss_frame_node != null and boss_frame_node.get_index() > boss_gauge_node.get_index(),
		"BossBar có Frame(TextureRect) vẽ đè trên Gauge")
	check(boss_title_node != null and not boss_title_node.visible,
		"BossBar có %Title ẩn mặc định")
	check(boss_pips_node != null and not boss_pips_node.visible,
		"BossBar có %StagePips ẩn mặc định")
	check(hud.get_node_or_null("KeyFooter") == null and hud.get_node_or_null("%KeyFooter") == null,
		"GameHud không còn %KeyFooter")

	# Walk mọi node trong cây game_hud: mọi Control đều mouse_filter = IGNORE.
	var mf_ok := true
	var stack: Array[Node] = [hud]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Control and node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			mf_ok = false
			print("    - mouse_filter != IGNORE: ", node.get_path())
		for child in node.get_children():
			stack.append(child)
	check(mf_ok, "mọi Control trong cây game_hud đều mouse_filter = IGNORE")

	hud.free()


## ── [11] cluster giấu sau avatar + giật cấp ở 648 / 1080 (ADR 0007) ────────────
func _section_cluster_harmony() -> void:
	var packed := _checked_load(CLUSTER_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var cluster := packed.instantiate() as Control
	root.add_child(cluster)
	cluster.call("apply_viewport_height", 648.0)
	await frames(2)

	var avatar := cluster.get_node("%Avatar") as Control
	var column := cluster.get_node("%GaugeColumn") as VBoxContainer
	var health := cluster.get_node("%HealthBar") as Control
	var ultimate := cluster.get_node("%UltimateMeter") as Control
	var weapon_gauge := cluster.get_node("%WeaponGauge") as Control

	check(column.get_index() < avatar.get_index(),
		"GaugeColumn nằm trước Avatar trong cây để vẽ phía sau")
	check(absf(avatar.size.x - 96.0) <= 0.5 and absf(avatar.size.y - 96.0) <= 0.5,
		"648p: avatar ≈ 96x96 (thực tế %s)" % avatar.size)
	check(absf(column.position.x - 48.0) <= 0.5 and absf(column.position.y - 27.0) <= 0.5,
		"648p: GaugeColumn bắt đầu ở tâm ngang avatar (48, 27) (thực tế %s)" % column.position)
	check(column.get_theme_constant("separation") == 0,
		"648p: vạch Nộ dính liền dưới HP (separation 0, khe 3 trước Nội tại) (thực tế %d)" % column.get_theme_constant("separation"))
	check(absf(column.size.x - 318.0) <= 0.5 and absf(column.size.y - 45.0) <= 0.5,
		"648p: GaugeColumn size ≈ 318x45 (thực tế %s)" % column.size)
	check(absf(health.size.x - 318.0) <= 0.5 and absf(health.size.y - 20.0) <= 0.5
		and health.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN,
		"648p: HealthBar 318x20, SIZE_SHRINK_BEGIN (thực tế %s, flags=%d)" % [health.size, health.size_flags_horizontal])
	check(absf(ultimate.size.x - 318.0) <= 0.5 and absf(ultimate.size.y - 6.0) <= 0.5
		and ultimate.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN,
		"648p: UltimateMeter (vạch Nộ) 318x6, SIZE_SHRINK_BEGIN (thực tế %s, flags=%d)" % [ultimate.size, ultimate.size_flags_horizontal])
	check(absf(weapon_gauge.size.x - 278.0) <= 0.5 and absf(weapon_gauge.size.y - 16.0) <= 0.5
		and weapon_gauge.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN,
		"648p: WeaponGauge 278x16, SIZE_SHRINK_BEGIN (thực tế %s, flags=%d)" % [weapon_gauge.size, weapon_gauge.size_flags_horizontal])
	for gauge in [health, ultimate, weapon_gauge]:
		check(absf(float(gauge.get("leading_inset")) - 48.0) <= 0.5
			and absf(float(gauge.get("right_corner_radius")) - 3.0) <= 0.5,
			"648p: %s leading_inset ≈ 48, right_corner_radius ≈ 3" % gauge.name)
	check(absf(cluster.size.x - 366.0) <= 0.5 and absf(cluster.size.y - 96.0) <= 0.5,
		"648p: cluster content rect ≈ 366x96 (thực tế %s)" % cluster.size)

	# Màu tham chiếu trên từng thanh (chỉ UltimateMeter bật highlight_full).
	check((health.get("fill_color") as Color).is_equal_approx(Color(0.9, 0.2, 0.24))
		and (health.get("border_color") as Color).is_equal_approx(Color(0.05, 0.02, 0.02))
		and (health.get("background_color") as Color).is_equal_approx(Color(0.06, 0.05, 0.05, 0.9))
		and (health.get("damage_indicator_color") as Color).is_equal_approx(Color("#7A1C21"))
		and (health.get("text_color") as Color).is_equal_approx(Color("#FFFFFF"))
		and health.get("highlight_full") == false,
		"HealthBar đúng bảng màu tham chiếu và highlight_full = false")
	check((ultimate.get("fill_color") as Color).is_equal_approx(Color(1, 0.68, 0.1))
		and (ultimate.get("full_fill_color") as Color).is_equal_approx(Color(1, 0.86, 0.3))
		and (ultimate.get("border_color") as Color).is_equal_approx(Color(0.08, 0.05, 0))
		and (ultimate.get("background_color") as Color).is_equal_approx(Color(0.06, 0.05, 0.05, 0.9))
		and (ultimate.get("damage_indicator_color") as Color).is_equal_approx(Color("#8C6316"))
		and (ultimate.get("text_color") as Color).is_equal_approx(Color("#FFFFFF"))
		and ultimate.get("highlight_full") == true,
		"UltimateMeter đúng bảng màu tham chiếu (chữ trắng) và highlight_full = true")
	check((weapon_gauge.get("fill_color") as Color).is_equal_approx(Color(0.25, 0.65, 1))
		and (weapon_gauge.get("full_fill_color") as Color).is_equal_approx(Color("#73B8F0"))
		and (weapon_gauge.get("border_color") as Color).is_equal_approx(Color(0.02, 0.05, 0.1))
		and (weapon_gauge.get("background_color") as Color).is_equal_approx(Color(0.06, 0.05, 0.05, 0.9))
		and (weapon_gauge.get("damage_indicator_color") as Color).is_equal_approx(Color("#2E6899"))
		and (weapon_gauge.get("text_color") as Color).is_equal_approx(Color("#FFFFFF"))
		and weapon_gauge.get("highlight_full") == true
		and weapon_gauge.get("value") == 20.0
		and weapon_gauge.get("max_value") == 20.0,
		"WeaponGauge đúng bảng màu tham chiếu (20/20, chữ trắng, highlight_full = true)")
	for g_idx in [health, ultimate, weapon_gauge]:
		var lbl := g_idx.get_node("Value") as Label
		var lg := g_idx.get_node_or_null("Fill/LightGradient") as TextureRect
		check(lbl.get_theme_color("font_color").is_equal_approx(Color("#FFFFFF"))
			and lbl.get_theme_color("font_outline_color").is_equal_approx(Color(0.0, 0.0, 0.0, 0.9))
			and lbl.get_theme_constant("outline_size") > 0
			and lg != null and lg.texture is GradientTexture2D,
			"%s có readout #FFFFFF viền tối và LightGradient trên Fill" % g_idx.name)

	# Tỉ lệ theo 1080p (× 1080/648 = 1.6667).
	cluster.call("apply_viewport_height", 1080.0)
	await frames(2)
	check(absf(avatar.size.x - 160.0) <= 1.0, "1080p: avatar ≈ 160 (thực tế %s)" % avatar.size)
	check(absf(column.position.x - 80.0) <= 1.0 and absf(column.position.y - 45.0) <= 1.0,
		"1080p: GaugeColumn ở (80, 45) (thực tế %s)" % column.position)
	check(column.get_theme_constant("separation") == 0, "1080p: separation = 0 (vạch Nộ dính liền HP)")
	check(absf(health.size.x - 530.0) <= 1.0 and absf(health.size.y - 33.33) <= 1.0,
		"1080p: HealthBar ≈ 530x33.3 (thực tế %s)" % health.size)
	check(absf(ultimate.size.x - 530.0) <= 1.0 and absf(ultimate.size.y - 10.0) <= 1.0,
		"1080p: UltimateMeter (vạch Nộ) ≈ 530x10 (thực tế %s)" % ultimate.size)
	check(absf(weapon_gauge.size.x - 463.33) <= 1.0 and absf(weapon_gauge.size.y - 26.67) <= 1.0,
		"1080p: WeaponGauge ≈ 463.3x26.7 (thực tế %s)" % weapon_gauge.size)
	check(absf(cluster.size.x - 610.0) <= 1.0 and absf(cluster.size.y - 160.0) <= 1.0,
		"1080p: cluster content rect ≈ 610x160 (thực tế %s)" % cluster.size)

	cluster.free()


## ── [12] cluster với avatar nhỏ: cột vẫn giấu ở tâm avatar, chiều cao cụm mở theo cột ──
func _section_cluster_overflow() -> void:
	var packed := _checked_load(CLUSTER_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var cluster := packed.instantiate() as Control
	cluster.set("avatar_diameter_ratio", 0.0556)
	root.add_child(cluster)
	cluster.call("apply_viewport_height", 1080.0)
	await frames(2)

	var avatar := cluster.get_node("%Avatar") as Control
	var column := cluster.get_node("%GaugeColumn") as VBoxContainer
	var health := cluster.get_node("%HealthBar") as Control
	var ultimate := cluster.get_node("%UltimateMeter") as Control
	var weapon_gauge := cluster.get_node("%WeaponGauge") as Control
	var expected_tuck := avatar.size.x * 0.5
	check(absf(column.position.x - expected_tuck) <= 0.5,
		"avatar nhỏ: cột vẫn neo tại tâm ngang avatar (%.2f vs %.2f)" % [column.position.x, expected_tuck])
	check(absf(float(health.get("leading_inset")) - expected_tuck) <= 0.5,
		"avatar nhỏ: leading_inset theo nửa đường kính mới")
	check(is_equal_approx(health.size.x, ultimate.size.x) and ultimate.size.x > weapon_gauge.size.x,
		"avatar nhỏ: vạch Nộ dài bằng HP, Nội tại ngắn hơn (%.1f = %.1f > %.1f)"
			% [health.size.x, ultimate.size.x, weapon_gauge.size.x])
	var expected_h := column.position.y + column.size.y
	check(absf(cluster.size.y - expected_h) <= 1.0 and cluster.size.y > avatar.size.y,
		"cluster mở chiều cao theo đáy cột (%.2f > avatar %.2f)" % [cluster.size.y, avatar.size.y])

	cluster.free()


## ── [13] GameHud: tỷ lệ sizing + resize tính lại (check 2) ─────────────────────
func _boss_expected_size(w: float, h: float) -> Vector2:
	var side_margin := 0.038580 * h
	var max_w := minf(0.763889 * w, maxf(1.0, w - 2.0 * side_margin))
	var max_h := 0.104938 * h
	var out_w := max_w
	var out_h := out_w / BOSS_SVG_ASPECT
	if out_h > max_h:
		out_h = max_h
		out_w = out_h * BOSS_SVG_ASPECT
	return Vector2(out_w, out_h)


func _section_ratio_sizing() -> void:
	await _set_canvas(1920, 1080)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	await _check_ratio_values(hud, 1920.0, 1080.0, 1.0, "canvas 1080")
	hud.free()

	await _set_canvas(1152, 648)
	hud = await _make_hud(_checked_load(HUD_SCENE))
	await _check_ratio_values(hud, 1152.0, 648.0, 0.6, "canvas 648")
	hud.free()

	await _set_canvas(1152, 864)
	hud = await _make_hud(_checked_load(HUD_SCENE))
	await _check_ratio_values(hud, 1152.0, 864.0, 0.8, "canvas 864")
	hud.free()

	await _set_canvas(1536, 648)
	hud = await _make_hud(_checked_load(HUD_SCENE))
	await _check_ratio_values(hud, 1536.0, 648.0, 0.6, "canvas 1536x648")
	hud.free()

	# Resize giữa chừng: refresh_layout tính lại theo kích thước mới.
	await _set_canvas(1152, 648)
	hud = await _make_hud(_checked_load(HUD_SCENE))
	await _check_ratio_values(hud, 1152.0, 648.0, 0.6, "canvas 648 (khởi tạo)")
	await _set_canvas(1920, 1080)
	await _check_ratio_values(hud, 1920.0, 1080.0, 1.0, "canvas 1080 (sau resize)")
	hud.free()
	await _set_canvas(1152, 648)


func _check_ratio_values(hud: Control, w: float, h: float, scale: float, label: String) -> void:
	var tol := 1.0
	check(hud.get_viewport_rect().size.y == h, label + ": viewport height = %.0f" % h)
	var cluster := hud.get_node("PlayerCluster") as Control
	var avatar := cluster.get_node("%Avatar") as Control
	var expected_avatar := 0.148148 * h
	check(absf(avatar.size.x - expected_avatar) <= tol and absf(avatar.size.y - expected_avatar) <= tol,
		label + ": avatar ≈ %.1f (thực tế %s)" % [expected_avatar, avatar.size])
	var h_bar := cluster.get("health_bar") as Control
	var u_bar := cluster.get("ultimate_meter") as Control
	var w_bar := cluster.get("weapon_gauge") as Control
	check(absf(h_bar.custom_minimum_size.x - 0.490741 * h) <= tol
		and absf(h_bar.custom_minimum_size.y - 0.030864 * h) <= tol,
		label + ": HealthBar ≈ %.1fx%.1f (thực tế %s)" % [0.490741 * h, 0.030864 * h, h_bar.custom_minimum_size])
	check(absf(u_bar.custom_minimum_size.x - roundf(0.490741 * h)) <= tol
		and absf(u_bar.custom_minimum_size.y - roundf(0.009259 * h)) <= tol,
		label + ": UltimateMeter (vạch Nộ) ≈ %.1fx%.1f (thực tế %s)" % [0.490741 * h, 0.009259 * h, u_bar.custom_minimum_size])
	check(absf(w_bar.custom_minimum_size.x - 0.429012 * h) <= tol
		and absf(w_bar.custom_minimum_size.y - 0.024691 * h) <= tol,
		label + ": WeaponGauge ≈ %.1fx%.1f (thực tế %s)" % [0.429012 * h, 0.024691 * h, w_bar.custom_minimum_size])
	check(absf(float(h_bar.get("leading_inset")) - expected_avatar * 0.5) <= tol
		and absf(float(h_bar.get("right_corner_radius")) - 0.004630 * h) <= tol,
		label + ": leading_inset = 0.5×avatar, right_corner_radius = 0.004630×h")
	check(absf(cluster.size.x - 0.564815 * h) <= tol and absf(cluster.size.y - expected_avatar) <= tol,
		label + ": cluster ≈ %.1fx%.1f (thực tế %s)" % [0.564815 * h, expected_avatar, cluster.size])
	var slot := hud.get_node("WeaponBar").get_node("%Slots/SlotSword") as Control
	var expected_slot := 0.074074 * h
	check(absf(slot.custom_minimum_size.x - expected_slot) <= tol and absf(slot.custom_minimum_size.y - expected_slot) <= tol,
		label + ": slot ≈ %.1f (thực tế %s)" % [expected_slot, slot.custom_minimum_size])
	var expected_cluster_margin := 0.038580 * h
	check(absf(cluster.position.x - expected_cluster_margin) <= tol and absf(cluster.position.y - expected_cluster_margin) <= tol,
		label + ": cluster margin ≈ %.1f (thực tế %s)" % [expected_cluster_margin, cluster.position])
	var boss := hud.get_node("BossBar") as Control
	var boss_gauge := boss.get_node("%Gauge") as Control
	var expected_boss := _boss_expected_size(w, h)
	var expected_boss_w := expected_boss.x
	var expected_boss_h := expected_boss.y
	check(absf(boss.size.x - expected_boss_w) <= tol and absf(boss.size.y - expected_boss_h) <= tol,
		label + ": boss outer ≈ %.1fx%.1f (thực tế %s)" % [expected_boss_w, expected_boss_h, boss.size])
	check(absf((boss.size.x / maxf(1.0, boss.size.y)) - BOSS_SVG_ASPECT) <= 0.05,
		label + ": boss giữ nguyên tỷ lệ khung SVG 1760:136")
	check(absf(boss_gauge.size.x - expected_boss_w * (1576.0 / 1760.0)) <= tol
		and absf(boss_gauge.size.y - expected_boss_h * (60.0 / 136.0)) <= tol,
		label + ": boss aperture ≈ %.1fx%.1f (thực tế %s)"
			% [expected_boss_w * (1576.0 / 1760.0), expected_boss_h * (60.0 / 136.0), boss_gauge.size])


## ── [14] Weapon bar: hình học + nhãn + active index (check 8) ──────────────────
func _section_weapon_bar() -> void:
	await _set_canvas(1152, 1080)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var bar := hud.get_node("WeaponBar") as Control
	var slots_box := bar.get_node("%Slots") as VBoxContainer
	var names := ["Sword", "Fan", "Gun", "Hammer"]

	var labels_ok := true
	var icons_ok := true
	var icon_paths := [
		"res://assets/ui/icon-sword.svg",
		"res://assets/ui/icon-fan.svg",
		"res://assets/ui/icon-gun.svg",
		"res://assets/ui/icon-hammer.svg",
	]
	for i in 4:
		var s := slots_box.get_child(i) as Control
		var name_label := s.get_node("Name") as Label
		var icon_rect := s.get_node("Icon") as TextureRect
		if name_label.text != names[i]:
			labels_ok = false
		var tex: Texture2D = s.get("icon")
		if tex == null or tex.resource_path != icon_paths[i] or not icon_rect.visible or name_label.visible:
			icons_ok = false
	check(labels_ok, "nhãn bốn slot: Sword/Fan/Gun/Hammer")
	check(icons_ok, "bốn slot gắn đúng SVG icon-sword/fan/gun/hammer và ẩn Name")
	var svg_light_ok := true
	for icon_path in icon_paths:
		var svg_text := FileAccess.get_file_as_string(icon_path)
		if svg_text == "" or not svg_text.contains("#E8EDF3") or svg_text.to_upper().contains("#0F2544"):
			svg_light_ok = false
	var gun_svg_text := FileAccess.get_file_as_string("res://assets/ui/icon-gun.svg")
	if not gun_svg_text.contains("fill=\"#E8EDF3\"") or not gun_svg_text.contains("stroke=\"#E8EDF3\""):
		svg_light_ok = false
	check(svg_light_ok, "bốn SVG icon dùng màu sáng #E8EDF3 (gồm cả nét cò súng, không còn #0F2544)")

	var slot0 := slots_box.get_child(0) as Control
	var s0_normal := slot0.get("normal_style") as StyleBoxFlat
	var s0_active := slot0.get("active_style") as StyleBoxFlat
	check(s0_normal != null and s0_active != null
		and s0_normal.bg_color.is_equal_approx(Color(0, 0, 0, 0.28))
		and s0_normal.border_color.is_equal_approx(Color(1, 1, 1, 0.14))
		and s0_normal.border_width_left == 1 and s0_normal.border_width_top == 1
		and s0_normal.border_width_right == 1 and s0_normal.border_width_bottom == 1
		and s0_active.bg_color.is_equal_approx(Color(0, 0, 0, 0.42))
		and s0_active.border_color.is_equal_approx(Color(1, 1, 1, 0.9))
		and s0_active.border_width_left == 2 and s0_active.border_width_top == 2
		and s0_active.border_width_right == 2 and s0_active.border_width_bottom == 2,
		"WeaponBar slots dùng style đen mờ (normal đen 28% viền 1px, active đen 42% viền trắng 2px)")
	var keys_ok := true
	for i in slots_box.get_child_count():
		var sl := slots_box.get_child(i) as Control
		var kl := sl.get_node_or_null("Key") as Label
		if kl == null or kl.text != str(i + 1) or not kl.visible:
			keys_ok = false
	check(keys_ok, "bốn ô vũ khí có số phím 1–4 ở góc")
	check(absf(slot0.custom_minimum_size.x - 0.074074 * 1080.0) <= 1.0,
		"canvas 1080: slot ≈ %.1f (thực tế %.2f)" % [0.074074 * 1080.0, slot0.custom_minimum_size.x])
	check(slots_box.get_theme_constant("separation") == roundi(0.012346 * 1080.0), "canvas 1080: spacing 13")
	check(absf(bar.position.x - 0.038580 * 1080.0) <= 1.0,
		"canvas 1080: margin trái ≈ %.1f (thực tế %.2f)" % [0.038580 * 1080.0, bar.position.x])
	var bar_mid := bar.position.y + bar.size.y / 2.0
	var expected_mid_1080 := 540.0 + (-0.046296) * 1080.0
	check(absf(bar_mid - expected_mid_1080) <= 1.0,
		"canvas 1080: bar căn giữa dọc + offset_y (midpoint %.2f vs %.2f)" % [bar_mid, expected_mid_1080])

	await _set_canvas(1152, 648)
	check(absf(slot0.custom_minimum_size.x - 48.0) <= 0.6,
		"canvas 648: slot ≈ 48.0 (thực tế %.2f)" % slot0.custom_minimum_size.x)
	check(slots_box.get_theme_constant("separation") == 8, "canvas 648: spacing làm tròn 8")
	check(absf(bar.position.x - 25.0) <= 1.0, "canvas 648: margin trái ≈ 25 (thực tế %.2f)" % bar.position.x)
	check(absf(bar.position.y - 186.0) <= 1.0 and absf(bar.position.y + bar.size.y - 402.0) <= 1.0,
		"canvas 648: bar y = 186..402 (thực tế %.2f..%.2f)" % [bar.position.y, bar.position.y + bar.size.y])
	bar_mid = bar.position.y + bar.size.y / 2.0
	check(absf(bar_mid - 294.0) <= 1.0, "canvas 648: bar midpoint %.2f vs 294" % bar_mid)
	check((slot0.get_node("Name") as Label).get_theme_font_size("font_size") == maxi(1, roundi(48.0 * 11.0 / 64.0)),
		"canvas 648: font slot = roundi(48 × 11/64) = 8")

	# Offset ratios dịch bar (refresh_layout đọc ratio mới).
	var saved_oy: float = bar.get("offset_y_ratio")
	bar.set("offset_x_ratio", 0.02)
	bar.set("offset_y_ratio", 0.05)
	hud.call("refresh_layout")
	check(absf(bar.position.x - (25.0 + 0.02 * 648.0)) <= 1.0,
		"offset_x_ratio 0.02 → dịch phải (thực tế %.2f)" % bar.position.x)
	var expected_mid := 324.0 + 0.05 * 648.0
	bar_mid = bar.position.y + bar.size.y / 2.0
	check(absf(bar_mid - expected_mid) <= 1.0,
		"offset_y_ratio 0.05 → midpoint dịch xuống (≈%.1f, thực tế %.2f)" % [expected_mid, bar_mid])
	bar.set("offset_x_ratio", 0.0)
	bar.set("offset_y_ratio", saved_oy)
	hud.call("refresh_layout")

	# Active index.
	var slot_nodes: Array[Control] = []
	for i in 4:
		slot_nodes.append(slots_box.get_child(i) as Control)
	hud.call("set_active_weapon", 1)
	check(_is_slot_active(slot_nodes[1]) and not _is_slot_active(slot_nodes[0])
		and not _is_slot_active(slot_nodes[2]) and not _is_slot_active(slot_nodes[3]),
		"set_active_weapon(1): chỉ SlotFan sáng")
	hud.call("set_active_weapon", -1)
	var any_active := false
	for slot in slot_nodes:
		if _is_slot_active(slot):
			any_active = true
	check(not any_active, "set_active_weapon(-1): không slot nào sáng")
	hud.call("set_active_weapon", 4)
	any_active = false
	for slot in slot_nodes:
		if _is_slot_active(slot):
			any_active = true
	check(not any_active, "set_active_weapon(4): out-of-range → không sáng")

	hud.free()
	await _set_canvas(1152, 648)


## ── [15] GameHud: bảy setter ───────────────────────────────────────────────────
func _section_setters() -> void:
	await _set_canvas(1152, 1080)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster")
	var health := cluster.get("health_bar") as Control
	var ultimate := cluster.get("ultimate_meter") as Control
	var weapon_gauge := cluster.get("weapon_gauge") as Control
	var boss := hud.get_node("BossBar") as Control
	var boss_gauge := boss.get_node("%Gauge") as Control

	hud.call("set_player_health", 150.0, 100.0)
	check(health.get("value") == 100.0, "set_player_health(150,100) → kẹp 100")
	hud.call("set_player_health", -20.0, 100.0)
	check(health.get("value") == 0.0, "set_player_health(-20,100) → kẹp 0")
	hud.call("set_player_health", 50.0, 0.0)
	check(health.get("value") == 0.0 and health.get("max_value") == 0.0, "max 0 → giá trị 0, không chia 0")
	check((health.get_node("Value") as Label).text == "0 / 0", "readout max 0: '0 / 0'")
	hud.call("set_player_health", 80.0, 100.0)
	check((health.get_node("Value") as Label).text == "80 / 100", "readout '80 / 100'")

	hud.call("set_weapon_resource", 2.0, 3.0)
	check(weapon_gauge.get("value") == 2.0 and weapon_gauge.get("max_value") == 3.0, "set_weapon_resource(2,3)")
	check(absf((weapon_gauge.get_node("Fill") as ColorRect).size.x - gauge_expected_fill(weapon_gauge, 2.0 / 3.0)) <= 1.0,
		"weapon gauge fill 2/3 phần lộ (thực tế %.2f)" % (weapon_gauge.get_node("Fill") as ColorRect).size.x)

	var colors: Array = hud.get("weapon_colors")
	check(colors.size() >= 4 and (colors[0] as Color).is_equal_approx(Color("#58ACF0"))
		and (colors[1] as Color).is_equal_approx(Color("#81C784"))
		and (colors[2] as Color).is_equal_approx(Color("#FFB74D"))
		and (colors[3] as Color).is_equal_approx(Color("#BA68C8")),
		"weapon_colors khớp chuẩn (Sword #58ACF0, Fan #81C784, Gun #FFB74D, Hammer #BA68C8)")
	hud.call("set_active_weapon", 1)
	check((weapon_gauge.get_node("Fill") as ColorRect).color.is_equal_approx(colors[1]),
		"set_active_weapon(1) → gauge fill = weapon_colors[1]")
	hud.call("set_active_weapon", -1)
	check((weapon_gauge.get_node("Fill") as ColorRect).color.is_equal_approx(colors[1]),
		"set_active_weapon(-1) → gauge fill GIỮ NGUYÊN màu")

	var full_colors: Array = hud.get("weapon_full_colors")
	check(full_colors.size() >= 4 and (full_colors[0] as Color).is_equal_approx(Color("#73B8F0"))
		and (full_colors[1] as Color).is_equal_approx(Color("#A5D6A7"))
		and (full_colors[2] as Color).is_equal_approx(Color("#FFD180"))
		and (full_colors[3] as Color).is_equal_approx(Color("#CE93D8")),
		"weapon_full_colors khớp chuẩn (Sword #73B8F0, Fan #A5D6A7, Gun #FFD180, Hammer #CE93D8)")
	hud.call("set_weapon_resource", 20.0, 20.0)
	var weapon_fill := weapon_gauge.get_node("Fill") as ColorRect
	var full_color_ok := true
	for i in 4:
		hud.call("set_active_weapon", i)
		if not weapon_fill.color.is_equal_approx(full_colors[i]):
			full_color_ok = false
			print("    - set_active_weapon(%d) tại 20/20: fill=%s != %s" % [i, weapon_fill.color, full_colors[i]])
	check(full_color_ok, "đủ 20/20 vẫn đổi đúng màu weapon_full_colors khi chuyển 4 vũ khí")
	hud.call("set_active_weapon", -1)
	check(weapon_fill.color.is_equal_approx(full_colors[3]),
		"set_active_weapon(-1) tại 20/20 → giữ nguyên full_fill_color hiện tại")
	var orig_full: Array = full_colors.duplicate()
	var empty_full: Array[Color] = []
	hud.set("weapon_full_colors", empty_full)
	hud.call("set_active_weapon", 1)
	check(weapon_fill.color.is_equal_approx((colors[1] as Color).lightened(0.2)),
		"weapon_full_colors rỗng → fallback lightened(0.2) trên weapon_colors[1]")
	var restore_full: Array[Color] = []
	restore_full.assign(orig_full)
	hud.set("weapon_full_colors", restore_full)

	hud.call("set_ultimate_charge", 100.0, 100.0)
	await frames(10)
	check(not (ultimate.get_node("Fill") as ColorRect).color.is_equal_approx(Color(1, 0.68, 0.1)) and bool(ultimate.get("_glowing")),
		"ultimate đầy → vạch Nộ nhịp sáng (màu vàng sáng/dịu, không còn màu đang tích)")
	hud.call("set_ultimate_charge", 40.0, 100.0)
	check((ultimate.get_node("Fill") as ColorRect).color.is_equal_approx(Color(1, 0.68, 0.1)) and not bool(ultimate.get("_glowing")),
		"ultimate 40/100 → hết nhịp sáng, fill cam vàng đang tích")

	check(not boss.visible, "boss ẩn mặc định")
	hud.call("set_boss_active", true)
	check(boss.visible, "set_boss_active(true) → hiện")
	hud.call("set_boss_health", 55.0, 100.0)
	check(boss_gauge.get("value") == 55.0, "set_boss_health(55,100) → gauge 55")
	hud.call("set_boss_active", false)
	check(not boss.visible, "set_boss_active(false) → ẩn")

	hud.free()
	await _set_canvas(1152, 648)


## ── [16] Ngày-đêm indicator (check 9) ──────────────────────────────────────────
func _section_day_night() -> void:
	await _set_canvas(1152, 648)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var indicator := hud.get_node("DayNightIndicator") as Control
	var clip := indicator.get_node("ApertureClip") as Panel
	var circle := indicator.get_node("ApertureClip/Circle") as Panel
	var dial_pivot := indicator.get_node("ApertureClip/DialPivot") as Control
	var dial_primary := indicator.get_node("ApertureClip/DialPivot/DialPrimary") as TextureRect
	var dial_secondary := indicator.get_node("ApertureClip/DialPivot/DialSecondary") as TextureRect
	var caption := indicator.get_node("ApertureClip/Caption") as Label
	var frame_rect := indicator.get_node("Frame") as TextureRect
	var zone_readout := hud.get_node("%ZoneReadout") as Label
	var amber := hud.get_node("%Amber") as Label

	check(indicator.visible, "indicator luôn hiện (mặc định)")
	var avatar := (hud.get_node("PlayerCluster") as Control).get_node("%Avatar") as Control
	check(absf(indicator.size.x - 96.0) <= 0.5 and absf(indicator.size.y - 96.0) <= 0.5,
		"canvas 648: DayNightIndicator 96x96 (thực tế %s)" % indicator.size)
	check(absf(indicator.size.x - avatar.size.x) <= 0.5,
		"day_night_diameter_ratio mặc định == avatar_diameter_ratio (cả hai ≈ 96, thực tế %.2f vs %.2f)"
			% [indicator.size.x, avatar.size.x])
	check(absf(indicator.position.x - 1031.0) <= 0.5 and absf(indicator.position.y - 25.0) <= 0.5,
		"canvas 648: DayNightIndicator lề 25 phải-trên (pos ≈ (1031, 25), thực tế %s)" % indicator.position)

	# Khung SVG + lỗ mở + 1% overbleed + asset ngày/đêm.
	var frame_tex: Texture2D = indicator.get("frame_texture")
	check(frame_tex != null and frame_tex.resource_path == "res://assets/ui/frame-day-night.svg"
		and frame_rect.visible,
		"DayNightIndicator gắn frame-day-night.svg và Frame hiện")
	check(absf(float(indicator.get("aperture_ratio")) - 0.6875) <= 0.0001
		and absf(float(indicator.get("overbleed_ratio")) - 0.01) <= 0.0001,
		"DayNightIndicator aperture_ratio 0.6875 + overbleed_ratio 0.01")
	var expected_dn_inner := 96.0 * (0.6875 + 0.01)
	check(clip.clip_children == CanvasItem.CLIP_CHILDREN_ONLY
		and absf(clip.size.x - expected_dn_inner) <= 0.1,
		"DayNightIndicator ApertureClip CLIP_CHILDREN_ONLY cỡ %.2f (thực tế %s)"
			% [expected_dn_inner, clip.size])
	var day_tex: Texture2D = hud.get("day_texture")
	var night_tex: Texture2D = hud.get("night_texture")
	check(day_tex != null and day_tex.resource_path == "res://assets/ui/icon-day.svg",
		"GameHud day_texture authored icon-day.svg")
	check(night_tex != null and night_tex.resource_path == "res://assets/ui/icon-night.svg",
		"GameHud night_texture authored icon-night.svg")
	var night_svg_text := FileAccess.get_file_as_string("res://assets/ui/icon-night.svg")
	check(night_svg_text.contains("translate(-5"),
		"icon-night.svg dịch ngang -5 px trong không gian 128x128")

	# Trạng thái khởi đầu: snap ngay pha ngày (0 deg), không chạy tween, ẩn đĩa màu & caption.
	check(dial_pivot.visible and dial_primary.texture == day_tex and dial_secondary.texture == night_tex,
		"khởi đầu: DialPivot hiện với cặp texture ngày/đêm")
	check(absf(dial_pivot.rotation_degrees) <= 0.01,
		"khởi đầu: DialPivot snap ngay 0 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)
	check(not circle.visible and not caption.visible,
		"có texture ngày/đêm → Circle và Caption đều ẩn")

	# Chuyển sang đêm: chạy tween ngược chiều kim đồng hồ từ 0 → -180 deg.
	hud.call("set_day_phase", false)
	await frames(10)
	check(dial_pivot.rotation_degrees < -1.0 and dial_pivot.rotation_degrees > -179.0,
		"giữa pha chuyển ngày→đêm: DialPivot xoay ngược chiều kim đồng hồ (%.2f deg)"
			% dial_pivot.rotation_degrees)
	await frames(20)
	check(absf(dial_pivot.rotation_degrees + 180.0) <= 0.5,
		"kết thúc chuyển ngày→đêm: DialPivot dừng tại -180 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)
	check(not circle.visible, "pha đêm có texture → Circle vẫn ẩn")

	# Chuyển ngược lại ngày: tiếp tục xoay ngược chiều kim đồng hồ (-180 → -360) rồi chuẩn hóa về 0 deg.
	hud.call("set_day_phase", true)
	await frames(10)
	check(dial_pivot.rotation_degrees < -181.0 and dial_pivot.rotation_degrees > -359.0,
		"giữa pha chuyển đêm→ngày: DialPivot tiếp tục xoay ngược chiều kim đồng hồ (%.2f deg)"
			% dial_pivot.rotation_degrees)
	await frames(20)
	check(absf(dial_pivot.rotation_degrees) <= 0.5,
		"kết thúc chuyển đêm→ngày: DialPivot chuẩn hóa về 0 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)

	# Đảo liên tiếp giữa chừng: hủy tween cũ gọn gàng, dừng đúng góc pha cuối.
	hud.call("set_day_phase", false)
	await frames(5)
	hud.call("set_day_phase", true)
	await frames(30)
	check(absf(dial_pivot.rotation_degrees) <= 0.5,
		"đảo nhanh giữa chừng → hủy tween cũ và dừng chuẩn tại 0 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)

	# Chế độ dự phòng khi xóa texture: đĩa màu hiện trở lại, không xoay.
	hud.set("day_texture", null)
	hud.set("night_texture", null)
	hud.call("set_day_phase", true)
	var style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(circle.visible and not dial_pivot.visible and style.bg_color.is_equal_approx(Color("#F5A623")),
		"xóa cả hai texture + ngày → Circle hiện #F5A623, DialPivot ẩn")
	hud.call("set_day_phase", false)
	style = circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(circle.visible and not dial_pivot.visible and style.bg_color.is_equal_approx(Color("#1A2B4C")),
		"xóa cả hai texture + đêm → Circle hiện #1A2B4C, DialPivot ẩn")

	# Chỉ có một slot texture (day_texture != null, night_texture == null): ngày hiện texture, đêm rơi về đĩa.
	var tex := make_texture(24, 24)
	hud.set("day_texture", tex)
	hud.call("set_day_phase", true)
	check(dial_pivot.visible and dial_primary.visible and dial_primary.texture == tex and not circle.visible,
		"chỉ có day_texture + ngày → hiện texture ngày, ẩn Circle")
	hud.call("set_day_phase", false)
	check(not dial_pivot.visible and circle.visible,
		"chỉ có day_texture + đêm → rơi về đĩa màu dự phòng, không tween")

	check(not caption.visible, "indicator không caption")

	# Kiểm tra bảo toàn vị trí ZoneReadout và Amber ở 648p.
	check(absf(zone_readout.offset_top - 121.0) <= 0.1 and absf(zone_readout.offset_right + 25.0) <= 0.1
		and zone_readout.get_theme_font_size("font_size") == 13,
		"canvas 648: ZoneReadout giữ nguyên 0 px dưới indicator (top=121, right=-25, font 13)")
	check(absf(amber.offset_left - 25.0) <= 0.1 and absf(amber.offset_top - 132.988) <= 0.1,
		"canvas 648: Amber thẳng hàng trái cụm (x=25) và cách đáy cụm 11.988 px (y=132.988)")

	await _set_canvas(1152, 1080)
	var margin := 0.038580 * 1080.0
	var diameter := 0.148148 * 1080.0
	check(absf(indicator.position.x - (1152.0 - margin - diameter)) <= 1.0
		and absf(indicator.position.y - margin) <= 1.0,
		"canvas 1080: indicator top-right: position ≈ (%.1f, %.1f) (thực tế %s)"
			% [1152.0 - margin - diameter, margin, indicator.position])

	hud.free()
	await _set_canvas(1152, 648)


## ── [17] Boss bar + chuỗi mất máu + xếp hàng khi ẩn (check 10) ─────────────────
func _section_boss_bar() -> void:
	await _set_canvas(1152, 1080)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var boss := hud.get_node("BossBar") as Control
	var gauge := boss.get_node("%Gauge") as Control
	var frame := boss.get_node_or_null("Frame") as TextureRect
	var dmg := gauge.get_node("DamageFill") as ColorRect
	var fill := gauge.get_node("Fill") as ColorRect
	var label := gauge.get_node("Value") as Label

	var boss_margin := 0.024691 * 1080.0
	var expected_boss := _boss_expected_size(1152.0, 1080.0)
	var bw := expected_boss.x
	var bh := expected_boss.y
	check(absf(boss.size.x - bw) <= 1.0 and absf(boss.size.y - bh) <= 1.0,
		"boss outer ≈ %.1fx%.1f ở 1152x1080 (thực tế %s)" % [bw, bh, boss.size])
	check(frame != null and frame.get_index() > gauge.get_index(),
		"boss Frame tồn tại và vẽ phía trên Gauge")
	check(frame != null and frame.texture != null
		and String(frame.texture.resource_path).ends_with("frame-boss-hp.svg"),
		"boss Frame gán assets/ui/frame-boss-hp.svg")
	check(frame != null and frame.size.is_equal_approx(boss.size),
		"boss Frame phủ toàn khung ngoài (thực tế %s vs %s)"
			% [frame.size if frame != null else Vector2.ZERO, boss.size])
	check(absf(gauge.position.x - bw * (92.0 / 1760.0)) <= 1.0
		and absf(gauge.position.y - bh * (64.0 / 136.0)) <= 1.0
		and absf(gauge.size.x - bw * (1576.0 / 1760.0)) <= 1.0
		and absf(gauge.size.y - bh * (60.0 / 136.0)) <= 1.0,
		"boss Gauge nằm khớp khẩu độ khung (pos %s, size %s)" % [gauge.position, gauge.size])
	var cluster := hud.get_node("PlayerCluster") as Control
	check(absf((cluster.get("health_bar") as Control).custom_minimum_size.x - 0.490741 * 1080.0) <= 1.0,
		"cluster gauge width ≈ 530 ở 1080p (độc lập với boss)")

	check(not boss.visible, "boss ẩn mặc định")
	var title_lbl := boss.get_node_or_null("%Title") as Label
	var pips_box := boss.get_node_or_null("%StagePips") as HBoxContainer
	check(title_lbl != null and not title_lbl.visible and title_lbl.text == "",
		"boss title ẩn mặc định khi rỗng")
	check(pips_box != null and not pips_box.visible,
		"boss stage pips ẩn mặc định khi stage_count <= 0")
	hud.call("set_boss_active", true)
	check(boss.visible, "set_boss_active(true) → hiện")
	check(absf(boss.position.x - (1152.0 - bw) * 0.5) <= 1.0
		and absf(boss.position.y - (1080.0 - boss_margin - bh)) <= 1.0,
		"boss bottom-center: position ≈ (%.1f, %.1f) (thực tế %s)"
			% [(1152.0 - bw) * 0.5, 1080.0 - boss_margin - bh, boss.position])
	if hud.has_method("set_boss_title"):
		hud.call("set_boss_title", "PHARAOH KHAFRA")
		check(title_lbl != null and title_lbl.visible and title_lbl.text == "PHARAOH KHAFRA",
			"set_boss_title hiện nhãn trong thanh trên")
		hud.call("set_boss_title", "")
		check(title_lbl != null and not title_lbl.visible and title_lbl.text == "",
			"set_boss_title(\"\") ẩn lại nhãn")
	else:
		check(false, "GameHud có set_boss_title")
	if hud.has_method("set_boss_stages"):
		hud.call("set_boss_stages", 1, 2)
		check(pips_box != null and pips_box.visible, "set_boss_stages(1, 2) → hiện StagePips")
		if pips_box != null and pips_box.get_child_count() >= 2:
			var p0 := pips_box.get_child(0) as Control
			var p1 := pips_box.get_child(1) as Control
			check(p0.visible and p1.visible, "set_boss_stages(1, 2) → hiện 2 pip")
			var sb0 := p0.get_theme_stylebox("panel") as StyleBoxFlat
			var sb1 := p1.get_theme_stylebox("panel") as StyleBoxFlat
			check(sb0 != null and sb1 != null and not sb0.bg_color.is_equal_approx(sb1.bg_color),
				"stage 1/2: pip 1 khác màu pip 2")
		hud.call("set_boss_stages", 0, 0)
		check(pips_box != null and not pips_box.visible, "set_boss_stages(0, 0) → ẩn StagePips")
	else:
		check(false, "GameHud có set_boss_stages")

	var inner := _gauge_inner(gauge)
	hud.call("set_boss_health", 70.0, 100.0)
	check(label.text == "70 / 100", "readout ngay: '70 / 100'")
	check(absf(fill.size.x - 0.7 * inner) <= 1.0, "Fill 70% inner ngay")
	check(absf(dmg.size.x - 0.3 * inner) <= 1.0, "DamageFill trải 70→100 ngay")
	var min_a := 1.0
	var max_a := 0.0
	for i in 24:
		await process_frame
		min_a = minf(min_a, dmg.modulate.a)
		max_a = maxf(max_a, dmg.modulate.a)
	check(min_a <= 0.55 and max_a >= 0.80, "grace: α nhấp nháy (min=%.2f, max=%.2f)" % [min_a, max_a])
	await frames(8)
	check(dmg.modulate.a == 1.0, "F32: rút bắt đầu (α=1)")
	await frames(35)
	check(dmg.size.x <= 0.5, "F67: chỉ báo ẩn sau rút")
	check(absf(fill.size.x - 0.7 * inner) <= 1.0, "Fill giữ 70/100")

	# Đẩy giá trị khi ẩn → hiện ngay đúng giá trị (story 15).
	hud.call("set_boss_active", false)
	hud.call("set_boss_health", 30.0, 100.0)
	await frames(65)
	hud.call("set_boss_active", true)
	check(boss.visible, "hiện lại")
	check(gauge.get("value") == 30.0, "giá trị xếp hàng giữ 30")
	check(dmg.size.x <= 0.5, "chỉ báo đã rút xong trong lúc ẩn (không tái hiện)")
	check(label.text == "30 / 100", "readout '30 / 100'")
	check(absf(fill.size.x - 0.3 * inner) <= 1.0, "Fill 30% ngay khi hiện")

	hud.call("set_boss_active", false)
	check(not boss.visible, "set_boss_active(false) → ẩn")

	hud.free()
	await _set_canvas(1152, 648)


## ── [18] Hợp đồng nguồn→setter (check 11) ──────────────────────────────────────
func _section_contract() -> void:
	var contract_script: Script = load(CONTRACT_GD)
	check(contract_script != null, "load được " + CONTRACT_GD)
	if contract_script == null:
		_report_and_quit()
		return
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster")
	var boss := hud.get_node("BossBar") as Control

	# [18a] Stub đầy đủ: bind trả 7 và đẩy được hiển thị.
	var full := FullSource.new()
	var count: int = contract_script.call("bind", hud, full)
	check(count == 7, "stub đủ 7 signal → bind trả 7 (thực tế %d)" % count)
	full.player_health_changed.emit(70.0, 100.0)
	check((cluster.get("health_bar") as Control).get("value") == 70.0, "signal đẩy → health gauge 70")
	full.ultimate_charge_changed.emit(40.0, 100.0)
	check((cluster.get("ultimate_meter") as Control).get("value") == 40.0, "signal đẩy → ultimate 40")
	full.weapon_resource_changed.emit(2.0, 3.0)
	check((cluster.get("weapon_gauge") as Control).get("value") == 2.0, "signal đẩy → weapon 2/3")
	full.active_weapon_changed.emit(2)
	check(_is_slot_active(hud.get_node("WeaponBar").get_node("%Slots/SlotGun") as Control),
		"active_weapon_changed(2) → SlotGun sáng")
	full.day_phase_changed.emit(false)
	var style := (hud.get_node("DayNightIndicator/ApertureClip/Circle") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	check(style.bg_color.is_equal_approx(Color("#1A2B4C")), "day_phase_changed(false) → màu đêm")
	full.boss_active_changed.emit(true)
	check(boss.visible, "boss_active_changed(true) → hiện")
	full.boss_health_changed.emit(80.0, 100.0)
	check((boss.get_node("%Gauge") as Control).get("value") == 80.0, "boss_health_changed → gauge 80")
	full.boss_active_changed.emit(false)
	check(not boss.visible, "boss_active_changed(false) → ẩn")

	# [18b] Idempotent: nối lại cùng nguồn không nhân đôi.
	count = contract_script.call("bind", hud, full)
	check(count == 0, "bind lặp lại trên cùng nguồn → trả 0 (idempotent)")

	# [18c] Stub con: chỉ bind phần khai báo.
	var subset := SubsetSource.new()
	count = contract_script.call("bind", hud, subset)
	check(count == 2, "stub 2 signal → bind trả 2 (thực tế %d)" % count)
	subset.player_health_changed.emit(55.0, 100.0)
	check((cluster.get("health_bar") as Control).get("value") == 55.0, "subset signal vẫn đẩy được")

	# [18d] Sai arity: bỏ qua im lặng, không lỗi; signal đúng trong cùng stub vẫn nối.
	var wrong := WrongAritySource.new()
	count = contract_script.call("bind", hud, wrong)
	check(count == 1, "stub sai arity (3 tham số) + 1 đúng → bind trả 1 (thực tế %d)" % count)
	wrong.player_health_changed.emit(50.0, 100.0, 999)
	check((cluster.get("health_bar") as Control).get("value") == 55.0,
		"signal sai arity KHÔNG nối → phát không đổi hiển thị")
	wrong.day_phase_changed.emit(true)
	style = (hud.get_node("DayNightIndicator/ApertureClip/Circle") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	check(style.bg_color.is_equal_approx(Color("#F5A623")), "signal đúng arity trong stub sai vẫn nối")

	# [18e] bind_event_source ủy quyền cho HudContract.bind.
	var src2 := FullSource.new()
	hud.call("bind_event_source", src2)
	src2.player_health_changed.emit(65.0, 100.0)
	check((cluster.get("health_bar") as Control).get("value") == 65.0,
		"bind_event_source ủy quyền → signal đẩy tới setter")

	hud.free()
	await _set_canvas(1152, 648)


## ── [19] Neo và resize: giữ mép, tăng vào trong (check 13) ─────────────────────
func _section_anchors() -> void:
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var indicator := hud.get_node("DayNightIndicator") as Control
	var boss := hud.get_node("BossBar") as Control

	for canvas in [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]:
		await _set_canvas(canvas.x, canvas.y)
		var h := float(canvas.y)
		var w := float(canvas.x)
		var margin := 0.0185 * h
		var framed_margin := 0.038580 * h
		check(absf(cluster.position.x - framed_margin) <= 1.0 and absf(cluster.position.y - framed_margin) <= 1.0,
			"canvas %s: cluster top-left margin ≈ %.1f (thực tế %s)" % [canvas, framed_margin, cluster.position])
		var dn_d := 0.148148 * h
		check(absf(indicator.position.x - (w - framed_margin - dn_d)) <= 1.0 and absf(indicator.position.y - framed_margin) <= 1.0,
			"canvas %s: indicator top-right (thực tế %s)" % [canvas, indicator.position])
		var boss_margin := 0.024691 * h
		var expected_boss := _boss_expected_size(w, h)
		var bw := expected_boss.x
		var bh := expected_boss.y
		check(absf(boss.position.x - (w - bw) * 0.5) <= 1.0
			and absf(boss.position.y - (h - boss_margin - bh)) <= 1.0,
			"canvas %s: boss bottom-center (thực tế %s)" % [canvas, boss.position])
		check(boss.position.x >= framed_margin - 1.0 and boss.position.x + boss.size.x <= w - framed_margin + 1.0,
			"canvas %s: boss không tràn mép ngang (x=%.1f..%.1f)" % [canvas, boss.position.x, boss.position.x + boss.size.x])
		var bar_mid := bar.position.y + bar.size.y / 2.0
		var expected_bar_mid := h / 2.0 + (-0.046296) * h
		var bar_margin := 0.038580 * h
		check(absf(bar_mid - expected_bar_mid) <= 1.0,
			"canvas %s: bar căn giữa dọc + offset_y (midpoint %.2f vs %.1f)" % [canvas, bar_mid, expected_bar_mid])
		check(absf(bar.position.x - bar_margin) <= 1.0, "canvas %s: bar margin trái ≈ %.1f" % [canvas, bar_margin])
		var avatar := cluster.get_node("%Avatar") as Control
		check(absf(avatar.size.x - 0.148148 * h) <= 1.0,
			"canvas %s: avatar ≈ %.1f (theo chiều cao viewport)" % [canvas, 0.148148 * h])

	hud.free()
	await _set_canvas(1152, 648)


## ── [20] JR1: bề mặt chữ — cấu trúc + Counter/Hint setter ──────────────────────
func _section_text_surfaces() -> void:
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var counter := hud.get_node_or_null("%Counter") as Label
	var banner := hud.get_node_or_null("%MessageBanner") as Label
	var hint := hud.get_node_or_null("%Hint") as Label
	check(all_valid([counter, banner, hint]),
		"ba bề mặt chữ %Counter/%MessageBanner/%Hint resolve")
	check(hud.get_node_or_null("%KeyFooter") == null and hud.get_node_or_null("KeyFooter") == null,
		"%KeyFooter đã được gỡ bỏ khỏi game_hud")
	check(hud.get("footer_margin_ratio") == null and hud.get("footer_font_ratio") == null,
		"footer_margin_ratio và footer_font_ratio đã được gỡ bỏ khỏi GameHud")
	if not all_valid([counter, banner, hint]):
		hud.free()
		return
	check(counter.mouse_filter + banner.mouse_filter + hint.mouse_filter
		== 3 * Control.MOUSE_FILTER_IGNORE, "ba label mouse_filter = IGNORE")
	var banner_script: Script = banner.get_script()
	check(banner_script != null and String(banner_script.resource_path).ends_with("message_banner.gd"),
		"MessageBanner mang script message_banner.gd")
	check(counter.text == "" and not counter.visible, "Counter authored rỗng → ẩn")
	check(banner.text == "" and hint.text == "", "MessageBanner/Hint authored rỗng")

	# Counter: text hiện, rỗng ẩn (kể cả sau khi đã hiện).
	hud.call("set_counter", "Còn 12 quái")
	check(counter.visible and counter.text == "Còn 12 quái", "set_counter → hiện + text đúng")
	hud.call("set_counter", "")
	check(not counter.visible, "set_counter(\"\") → ẩn")

	# Hint: owner-match legacy — hide_hint chỉ xóa khi text khớp lần show gần nhất.
	hud.call("show_hint", "Chém dây leo 2 lần để qua")
	check(hint.text == "Chém dây leo 2 lần để qua", "show_hint → text hiện")
	hud.call("hide_hint", "text khác")
	check(hint.text == "Chém dây leo 2 lần để qua", "hide_hint text KHÁC → giữ nguyên")
	hud.call("hide_hint", "Chém dây leo 2 lần để qua")
	check(hint.text == "", "hide_hint ĐÚNG text → xóa trắng")

	hud.free()


## ── [21] JR1: banner giữ/mờ (đòi --fixed-fps 60) ───────────────────────────────
func _section_banner_timing() -> void:
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var banner := hud.get_node_or_null("%MessageBanner") as Label
	var ready_ok := banner != null and banner.has_method("set_message")
	check(ready_ok, "MessageBanner resolve + có set_message (script gắn)")
	if not ready_ok:
		hud.free()
		return

	# 2.5 s: giữ alpha đầy ≥ 2.1 s rồi mờ 0.4 s — parity đếm ngược legacy
	# (alpha = clampf(msg_left / 0.4)).
	hud.call("set_message", "Bình máu +25%", 2.5)
	check(banner.text == "Bình máu +25%", "set_message → text ngay")
	check(absf(banner.modulate.a - 1.0) <= 0.001, "alpha khởi điểm đầy (duration 2.5)")
	await frames(126)
	check(banner.modulate.a >= 0.95,
		"126 khung (2.1 s): vẫn alpha đầy — pha giữ đủ dài (thực tế %.3f)" % banner.modulate.a)
	await frames(24)
	check(banner.modulate.a <= 0.1,
		"150 khung (2.5 s): đã mờ gần xong (thực tế %.3f)" % banner.modulate.a)
	await frames(6)
	check(banner.modulate.a == 0.0, "sau fade: alpha 0 hẳn")

	# Gọi lại GIỮA pha mờ: kill tween cũ, thay text, alpha đầy trở lại, timeline tính lại.
	hud.call("set_message", "đợt một", 2.5)
	await frames(146)
	check(banner.modulate.a < 0.3,
		"đã vào pha mờ (alpha < 0.3, thực tế %.3f) — tiền đề cho restart" % banner.modulate.a)
	hud.call("set_message", "đợt hai", 2.5)
	check(banner.text == "đợt hai", "gọi lại giữa pha mờ → text thay ngay")
	check(banner.modulate.a >= 0.99, "gọi lại → alpha đầy trở lại (tween cũ bị kill)")
	await frames(126)
	check(banner.modulate.a >= 0.95,
		"restart: 2.1 s sau gọi lại VẪN giữ alpha đầy (thực tế %.3f)" % banner.modulate.a)
	await frames(30)
	check(banner.modulate.a <= 0.05, "restart: 2.6 s sau gọi lại → mờ xong")

	# Duration ngắn 0.3 s: khởi điểm dưới alpha đầy (parity minf của legacy clamp), mờ nhanh.
	hud.call("set_message", "ngắn", 0.3)
	check(absf(banner.modulate.a - 0.75) <= 0.01,
		"duration 0.3 → alpha khởi điểm 0.75 < 1 (thực tế %.3f)" % banner.modulate.a)
	await frames(20)
	check(banner.modulate.a <= 0.05, "duration 0.3 → mờ xong trong ~0.33 s")

	hud.free()


## ── [22] JR1 / S3: layout bề mặt chữ ở 648 / 864 / 1080 ────────────────────────
func _section_text_layout() -> void:
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	for canvas in [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1920, 1080), Vector2i(1536, 648)]:
		await _set_canvas(canvas.x, canvas.y)
		var hud := await _make_hud(packed)
		if hud == null:
			_report_and_quit()
			return
		var w := float(canvas.x)
		var h := float(canvas.y)
		var counter := hud.get_node_or_null("%Counter") as Label
		var banner := hud.get_node_or_null("%MessageBanner") as Label
		var hint := hud.get_node_or_null("%Hint") as Label
		if not all_valid([counter, banner, hint]):
			check(false, "canvas %s: đủ ba bề mặt chữ" % canvas)
			hud.free()
			continue

		# Font theo tỷ lệ chiều cao (refresh_layout đọc ratio export).
		var counter_ratio: float = hud.get("counter_font_ratio")
		var message_ratio: float = hud.get("message_font_ratio")
		var hint_ratio: float = hud.get("hint_font_ratio")
		check(counter.get_theme_font_size("font_size") == maxi(1, roundi(counter_ratio * h)),
			"canvas %s: counter font = roundi(ratio × h) = %d"
				% [canvas, maxi(1, roundi(counter_ratio * h))])
		check(banner.get_theme_font_size("font_size") == maxi(1, roundi(message_ratio * h)),
			"canvas %s: banner font = roundi(ratio × h) = %d"
				% [canvas, maxi(1, roundi(message_ratio * h))])
		check(hint.get_theme_font_size("font_size") == maxi(1, roundi(hint_ratio * h)),
			"canvas %s: hint font = roundi(ratio × h) = %d"
				% [canvas, maxi(1, roundi(hint_ratio * h))])

		# Counter: tâm ngang đứng yên khi text nở (anchor 0.5, grow cả hai chiều).
		hud.call("set_counter", "12")
		await frames(2)
		var center_short := counter.position.x + counter.size.x / 2.0
		var width_short := counter.size.x
		hud.call("set_counter", "Còn 12 quái trong đấu trường")
		await frames(2)
		var center_long := counter.position.x + counter.size.x / 2.0
		check(absf(center_short - w / 2.0) <= 1.0 and absf(center_long - w / 2.0) <= 1.0,
			"canvas %s: counter tâm x ≈ %.0f với text ngắn lẫn dài (thực tế %.1f → %.1f)"
				% [canvas, w / 2.0, center_short, center_long])
		check(counter.size.x > width_short + 10.0,
			"canvas %s: counter nở theo text (%.1f → %.1f)"
				% [canvas, width_short, counter.size.x])
		check(absf(counter.position.y - 0.0185 * h) <= 1.0,
			"canvas %s: counter lề trên ≈ %.1f (thực tế %.1f)"
				% [canvas, 0.0185 * h, counter.position.y])

		# Banner/hint: đỉnh theo anchor legacy 0.72h / 0.82h.
		check(absf(banner.position.y - 0.165 * h) <= 1.0,
			"canvas %s: banner đỉnh ≈ %.1f (0.165 × h – thẻ thông báo dưới cụm HUD, thực tế %.1f)"
				% [canvas, 0.165 * h, banner.position.y])
		check(absf(hint.position.y - 0.82 * h) <= 1.0,
			"canvas %s: hint đỉnh ≈ %.1f (0.82 × h, thực tế %.1f)"
				% [canvas, 0.82 * h, hint.position.y])

		# Hint tách dọc phía trên BossBar căn giữa đáy trên mọi canvas.
		var boss_node := hud.get_node("BossBar") as Control
		check(hint.position.y + float(hint.get_line_height()) < boss_node.position.y,
			"canvas %s: Hint tách dọc phía trên BossBar (hint đáy dòng %.1f < boss.y %.1f)"
				% [canvas, hint.position.y + float(hint.get_line_height()), boss_node.position.y])

		hud.free()
	await _set_canvas(1152, 648)


## ── [23] Boss shield: set_shield đổi/khôi phục màu fill gauge boss ──
func _section_boss_shield() -> void:
	var boss_packed := _checked_load(BOSS_SCENE)
	if boss_packed == null:
		_report_and_quit()
		return
	var boss := boss_packed.instantiate() as Control
	root.add_child(boss)
	await frames(2)
	var gauge := boss.get_node("%Gauge") as Control
	var fill := gauge.get_node("Fill") as ColorRect
	var original: Color = gauge.get("fill_color")
	check(original.is_equal_approx(Color("#EB3434")),
		"màu gauge boss authored ban đầu là đỏ #EB3434 (thực tế %s)" % original)
	check((gauge.get("background_color") as Color).is_equal_approx(Color("#1C1515")),
		"màu nền gauge boss là #1C1515 (thực tế %s)" % gauge.get("background_color"))
	check((gauge.get("damage_indicator_color") as Color).is_equal_approx(Color("#8B0000")),
		"màu damage indicator gauge boss là #8B0000 (thực tế %s)" % gauge.get("damage_indicator_color"))
	check((gauge.get("text_color") as Color).is_equal_approx(Color("#FFFFFF")),
		"màu chữ gauge boss là #FFFFFF (thực tế %s)" % gauge.get("text_color"))
	var boss_lbl := gauge.get_node("Value") as Label
	var boss_lg := gauge.get_node_or_null("Fill/LightGradient") as TextureRect
	check(boss_lbl.get_theme_color("font_outline_color").is_equal_approx(Color(0.0, 0.0, 0.0, 0.9))
		and boss_lbl.get_theme_constant("outline_size") > 0
		and boss_lg != null and boss_lg.texture is GradientTexture2D,
		"gauge boss có viền chữ tối và LightGradient trên Fill")
	check((gauge.get("border_color") as Color).is_equal_approx(Color(0, 0, 0, 0)),
		"viền trong gauge boss trong suốt (khung rồng cung cấp viền ngoài, thực tế %s)" % gauge.get("border_color"))

	# Màu shield phải là export authored trong scene, không phải hằng script (ADR 0004):
	# .tscn phải ghi thuộc tính, giá trị parity legacy `set_boss_shield` xám 0.55/0.6/0.65.
	var scene_text := FileAccess.get_file_as_string(BOSS_SCENE)
	check(scene_text.contains("shield_fill_color"),
		"shield_fill_color được authored trong boss_status_bar.tscn (không chỉ mặc định script)")
	var shield_variant: Variant = boss.get("shield_fill_color")
	var shield_color: Color = shield_variant if shield_variant is Color else Color()
	check(shield_color.is_equal_approx(Color(0.55, 0.6, 0.65)),
		"shield_fill_color authored = parity legacy Color(0.55, 0.6, 0.65) (thực tế %s)" % shield_color)

	boss.call("set_shield", false)
	check(fill.color.is_equal_approx(original), "set_shield(false) khi chưa bật → giữ nguyên màu authored")
	boss.call("set_shield", true)
	check(fill.color.is_equal_approx(shield_color), "set_shield(true) → fill = shield_color authored")
	boss.call("set_shield", true)
	check(fill.color.is_equal_approx(shield_color), "set_shield(true) lặp lại → vẫn shield_color")
	boss.call("set_shield", false)
	check(fill.color.is_equal_approx(original), "set_shield(false) → khôi phục đúng màu gauge authored")
	boss.call("set_shield", false)
	check(fill.color.is_equal_approx(original), "set_shield(false) lặp lại → vẫn màu authored")
	boss.free()

	print("    [23b] GameHud.set_boss_shield forward tới gauge boss")
	await _set_canvas(1152, 1080)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	if hud == null:
		_report_and_quit()
		return
	var boss_bar := hud.get_node("BossBar") as Control
	var boss_gauge := boss_bar.get_node("%Gauge") as Control
	var boss_fill := boss_gauge.get_node("Fill") as ColorRect
	var hud_original: Color = boss_gauge.get("fill_color")
	var hud_shield_variant: Variant = boss_bar.get("shield_fill_color")
	var hud_shield: Color = hud_shield_variant if hud_shield_variant is Color else Color()

	# Guard has_method: call() trên method thiếu là halt error trong 4.7 — phải FAIL tường
	# minh thay vì abort im lặng (cùng mẫu với [6] của hud_bridge_autotest).
	check(hud.has_method("set_boss_shield"), "GameHud có set_boss_shield (forward)")
	if hud.has_method("set_boss_shield"):
		hud.call("set_boss_shield", true)
		check(boss_fill.color.is_equal_approx(hud_shield),
			"set_boss_shield(true) → fill gauge boss = shield_color")
		# Cập nhật máu trong lúc khiên: màu KHÔNG revert về đỏ qua _commit_display của gauge.
		hud.call("set_boss_health", 40.0, 100.0)
		check(boss_fill.color.is_equal_approx(hud_shield),
			"set_boss_health giữa khiên → fill vẫn shield_color")
		hud.call("set_boss_shield", false)
		check(boss_fill.color.is_equal_approx(hud_original),
			"set_boss_shield(false) → khôi phục đúng màu authored")
	else:
		check(false, "set_boss_shield(true) → fill gauge boss = shield_color")
		check(false, "set_boss_health giữa khiên → fill vẫn shield_color")
		check(false, "set_boss_shield(false) → khôi phục đúng màu authored")
	hud.free()
	await _set_canvas(1152, 648)


## ── [24] Chuyển tiếp export theo nhóm trên composite HUD (ADR 0008) ─────────────
func _section_composite_export_forwarding() -> void:
	print("    [24a] PlayerStatusCluster: nhóm export + đẩy live + đẩy trước _ready + giữ damage tween")
	var cluster_packed := _checked_load(CLUSTER_SCENE)
	if cluster_packed == null:
		return
	var cluster := cluster_packed.instantiate() as Control
	root.add_child(cluster)
	await frames(2)
	var c_groups := _exported_groups(cluster)
	var c_expected := {
		"avatar_texture": "Avatar",
		"avatar_color": "Avatar",
		"avatar_caption": "Avatar",
		"health_value": "HP Bar",
		"health_max_value": "HP Bar",
		"health_show_value": "HP Bar",
		"health_highlight_full": "HP Bar",
		"ultimate_value": "Ultimate Meter",
		"ultimate_max_value": "Ultimate Meter",
		"ultimate_show_value": "Ultimate Meter",
		"ultimate_highlight_full": "Ultimate Meter",
		"weapon_value": "Weapon Gauge",
		"weapon_max_value": "Weapon Gauge",
		"weapon_show_value": "Weapon Gauge",
		"weapon_highlight_full": "Weapon Gauge",
	}
	var c_group_ok := true
	for prop_name: String in c_expected:
		if c_groups.get(prop_name, null) != c_expected[prop_name]:
			c_group_ok = false
			print("    - PlayerStatusCluster: '%s' ở nhóm '%s' thay vì '%s'"
				% [prop_name, str(c_groups.get(prop_name, "<thiếu>")), c_expected[prop_name]])
	check(c_group_ok, "PlayerStatusCluster đủ 15 export chia đúng 4 nhóm (Avatar / HP Bar / Ultimate Meter / Weapon Gauge)")

	var avatar := cluster.get_node("%Avatar") as Control
	var h_bar := cluster.get("health_bar") as Control
	var u_bar := cluster.get("ultimate_meter") as Control
	var w_bar := cluster.get("weapon_gauge") as Control
	cluster.set("avatar_caption", "Scout")
	cluster.set("avatar_color", Color("#112233"))
	var av_circle_style := (avatar.get_node("ApertureClip/Circle") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	check((avatar.get_node("ApertureClip/Caption") as Label).text == "Scout"
		and av_circle_style != null and av_circle_style.bg_color.is_equal_approx(Color("#112233")),
		"PlayerStatusCluster: avatar_caption và avatar_color đẩy live vào Avatar không cần apply_viewport_height")

	cluster.set("health_value", 60.0)
	cluster.set("health_max_value", 120.0)
	cluster.set("health_show_value", false)
	cluster.set("health_highlight_full", true)
	check(h_bar.get("value") == 60.0 and h_bar.get("max_value") == 120.0
		and (h_bar.get_node("Value") as Label).text == "60 / 120"
		and not (h_bar.get_node("Value") as Label).visible
		and h_bar.get("highlight_full") == true
		and (h_bar.get_node("DamageFill") as ColorRect).size.x <= 0.5
		and h_bar.get("enable_damage_animation") == true,
		"PlayerStatusCluster: nhóm HP Bar đẩy live vào HealthBar mà không kích hoạt DamageFill và vẫn giữ enable_damage_animation")

	cluster.set("ultimate_value", 100.0)
	check(u_bar.get("value") == 100.0
		and (u_bar.get_node("Value") as Label).text == "100 / 100"
		and (u_bar.get_node("Fill") as ColorRect).color.is_equal_approx(u_bar.get("full_fill_color") as Color),
		"PlayerStatusCluster: ultimate_value = 100 đẩy live và tô sáng full_fill_color")

	cluster.set("weapon_value", 10.0)
	cluster.set("weapon_max_value", 25.0)
	check(w_bar.get("value") == 10.0 and w_bar.get("max_value") == 25.0
		and (w_bar.get_node("Value") as Label).text == "10 / 25"
		and (w_bar.get_node("Fill") as ColorRect).color.is_equal_approx(w_bar.get("fill_color") as Color),
		"PlayerStatusCluster: nhóm Weapon Gauge đẩy live 10/25 vào WeaponGauge")
	cluster.free()

	var cluster2 := cluster_packed.instantiate() as Control
	cluster2.set("health_value", 45.0)
	cluster2.set("ultimate_value", 50.0)
	cluster2.set("weapon_value", 5.0)
	root.add_child(cluster2)
	await frames(2)
	var h_bar2 := cluster2.get("health_bar") as Control
	var u_bar2 := cluster2.get("ultimate_meter") as Control
	var w_bar2 := cluster2.get("weapon_gauge") as Control
	check((h_bar2.get_node("Value") as Label).text == "45 / 100"
		and (u_bar2.get_node("Value") as Label).text == "50 / 100"
		and (w_bar2.get_node("Value") as Label).text == "5 / 20"
		and (h_bar2.get_node("DamageFill") as ColorRect).size.x <= 0.5,
		"PlayerStatusCluster: đặt export trước _ready đồng bộ cả 3 gauge khi vào cây (DamageFill không bật)")
	h_bar2.call("set_value", 20.0, 100.0)
	check((h_bar2.get_node("DamageFill") as ColorRect).size.x > 1.0,
		"PlayerStatusCluster: set_value runtime trên HealthBar vẫn chạy DamageFill bình thường")
	cluster2.set("health_show_value", false)
	cluster2.set("health_highlight_full", true)
	check(h_bar2.get("value") == 20.0
		and not (h_bar2.get_node("Value") as Label).visible
		and h_bar2.get("highlight_full") == true
		and (h_bar2.get_node("DamageFill") as ColorRect).size.x > 1.0,
		"PlayerStatusCluster: đổi health_show_value / health_highlight_full không ghi đè value runtime hay cắt DamageFill")
	cluster2.free()

	print("    [24b] WeaponBar: nhóm Slots + 4 nhóm Slot Sword/Fan/Gun/Hammer + đẩy live và trước _ready")
	var bar_packed := _checked_load(BAR_SCENE)
	if bar_packed == null:
		return
	var bar := bar_packed.instantiate() as Control
	root.add_child(bar)
	await frames(2)
	var b_groups := _exported_groups(bar)
	var b_expected := {
		"active_weapon_index": "Slots",
		"slot_normal_style": "Slots",
		"slot_active_style": "Slots",
		"sword_weapon_name": "Slot Sword",
		"sword_icon": "Slot Sword",
		"fan_weapon_name": "Slot Fan",
		"fan_icon": "Slot Fan",
		"gun_weapon_name": "Slot Gun",
		"gun_icon": "Slot Gun",
		"hammer_weapon_name": "Slot Hammer",
		"hammer_icon": "Slot Hammer",
	}
	var b_group_ok := true
	for prop_name: String in b_expected:
		if b_groups.get(prop_name, null) != b_expected[prop_name]:
			b_group_ok = false
			print("    - WeaponBar: '%s' ở nhóm '%s' thay vì '%s'"
				% [prop_name, str(b_groups.get(prop_name, "<thiếu>")), b_expected[prop_name]])
	check(b_group_ok, "WeaponBar đủ 11 export chia đúng 5 nhóm (Slots + 4 Slot)")
	check(bar.get("active_weapon_index") == 0
		and bar.get("slot_normal_style") != null and bar.get("slot_active_style") != null
		and bar.get("sword_icon") != null and bar.get("fan_icon") != null
		and bar.get("gun_icon") != null and bar.get("hammer_icon") != null,
		"WeaponBar mặc định authored khớp 4 icon, 2 style và active_weapon_index = 0")

	var slots_box := bar.get_node("%Slots") as VBoxContainer
	var slot_sword := slots_box.get_child(0) as Control
	var slot_fan := slots_box.get_child(1) as Control
	var slot_gun := slots_box.get_child(2) as Control
	var slot_hammer := slots_box.get_child(3) as Control
	bar.set("active_weapon_index", 2)
	check(_is_slot_active(slot_gun) and not _is_slot_active(slot_sword)
		and not _is_slot_active(slot_fan) and not _is_slot_active(slot_hammer),
		"WeaponBar: active_weapon_index = 2 làm sáng duy nhất SlotGun")
	bar.set("fan_weapon_name", "Quat")
	bar.set("fan_icon", null)
	check((slot_fan.get_node("Name") as Label).visible
		and (slot_fan.get_node("Name") as Label).text == "Quat"
		and not (slot_fan.get_node("Icon") as TextureRect).visible,
		"WeaponBar: fan_weapon_name + fan_icon = null đẩy live xuống SlotFan")
	var custom_normal := StyleBoxFlat.new()
	custom_normal.bg_color = Color(0.1, 0.2, 0.3)
	var custom_active := StyleBoxFlat.new()
	custom_active.bg_color = Color(0.9, 0.8, 0.1)
	bar.set("slot_normal_style", custom_normal)
	bar.set("slot_active_style", custom_active)
	var styles_propagated := true
	for slot_item: Control in [slot_sword, slot_fan, slot_gun, slot_hammer]:
		if slot_item.get("normal_style") != custom_normal or slot_item.get("active_style") != custom_active:
			styles_propagated = false
	check(styles_propagated
		and slot_gun.get_theme_stylebox("panel") == custom_active
		and slot_sword.get_theme_stylebox("panel") == custom_normal,
		"WeaponBar: slot_normal_style / slot_active_style đẩy live tới cả 4 slot")
	bar.free()

	var bar2 := bar_packed.instantiate() as Control
	bar2.set("active_weapon_index", 3)
	bar2.set("hammer_weapon_name", "Bua")
	bar2.set("hammer_icon", null)
	root.add_child(bar2)
	await frames(2)
	var slot_hammer2 := bar2.get_node("%Slots").get_child(3) as Control
	check(_is_slot_active(slot_hammer2)
		and (slot_hammer2.get_node("Name") as Label).visible
		and (slot_hammer2.get_node("Name") as Label).text == "Bua",
		"WeaponBar: đặt export trước _ready đồng bộ đúng slot sáng và nhãn dự phòng")
	bar2.free()

	print("    [24c] BossStatusBar: nhóm Gauge + Boss State + đẩy live và trước _ready")
	var boss_packed := _checked_load(BOSS_SCENE)
	if boss_packed == null:
		return
	var boss := boss_packed.instantiate() as Control
	root.add_child(boss)
	await frames(2)
	var boss_groups := _exported_groups(boss)
	var boss_expected := {
		"value": "Gauge",
		"max_value": "Gauge",
		"show_value": "Gauge",
		"highlight_full": "Gauge",
		"shielded": "Boss State",
		"boss_title": "Boss State",
		"stage_count": "Boss State",
		"current_stage": "Boss State",
	}
	var boss_group_ok := true
	for prop_name: String in boss_expected:
		if boss_groups.get(prop_name, null) != boss_expected[prop_name]:
			boss_group_ok = false
			print("    - BossStatusBar: '%s' ở nhóm '%s' thay vì '%s'"
				% [prop_name, str(boss_groups.get(prop_name, "<thiếu>")), boss_expected[prop_name]])
	check(boss_group_ok, "BossStatusBar đủ 8 export chính chia đúng nhóm Gauge và Boss State")

	var boss_gauge := boss.get_node("%Gauge") as Control
	var boss_fill := boss_gauge.get_node("Fill") as ColorRect
	var boss_shield_color: Color = boss.get("shield_fill_color")
	boss.set("value", 40.0)
	boss.set("max_value", 80.0)
	boss.set("show_value", false)
	boss.set("highlight_full", true)
	check(boss_gauge.get("value") == 40.0 and boss_gauge.get("max_value") == 80.0
		and (boss_gauge.get_node("Value") as Label).text == "40 / 80"
		and not (boss_gauge.get_node("Value") as Label).visible
		and boss_gauge.get("highlight_full") == true
		and (boss_gauge.get_node("DamageFill") as ColorRect).size.x <= 0.5
		and boss_gauge.get("enable_damage_animation") == true,
		"BossStatusBar: nhóm Gauge đẩy live vào Gauge không kích hoạt DamageFill")
	boss.set("shielded", true)
	check(boss_fill.color.is_equal_approx(boss_shield_color), "BossStatusBar: shielded = true đẩy màu khiên")
	boss.set("shielded", false)
	check(boss_fill.color.is_equal_approx(Color("#EB3434")), "BossStatusBar: shielded = false khôi phục #EB3434")
	boss.set("boss_title", "ELDERROOT")
	boss.set("stage_count", 3)
	boss.set("current_stage", 2)
	check((boss.get_node("%Title") as Label).visible
		and (boss.get_node("%Title") as Label).text == "ELDERROOT"
		and (boss.get_node("%StagePips") as HBoxContainer).visible,
		"BossStatusBar: boss_title / stage_count / current_stage đẩy live")
	boss.set("stage_count", 6)
	var pip_container := boss.get_node("%StagePips") as HBoxContainer
	var all_authored_pips_visible := pip_container.get_child_count() == 4
	for child in pip_container.get_children():
		if not (child is Control and (child as Control).visible):
			all_authored_pips_visible = false
	check(all_authored_pips_visible,
		"BossStatusBar: stage_count vượt 4 giữ nguyên 4 pip authored từ scene (ADR 0004, không tạo Panel động)")
	boss.free()

	var boss2 := boss_packed.instantiate() as Control
	boss2.set("value", 25.0)
	boss2.set("max_value", 50.0)
	boss2.set("shielded", true)
	boss2.set("boss_title", "KHAFRA")
	boss2.set("stage_count", 2)
	boss2.set("current_stage", 1)
	root.add_child(boss2)
	await frames(2)
	var boss2_gauge := boss2.get_node("%Gauge") as Control
	var boss2_fill := boss2_gauge.get_node("Fill") as ColorRect
	check((boss2_gauge.get_node("Value") as Label).text == "25 / 50"
		and boss2_fill.color.is_equal_approx(boss2.get("shield_fill_color") as Color)
		and (boss2.get_node("%Title") as Label).text == "KHAFRA"
		and (boss2.get_node("%StagePips") as HBoxContainer).visible,
		"BossStatusBar: đặt export trước _ready đồng bộ gauge, màu khiên, title và pips")
	boss2.call("set_shield", false)
	check(boss2_fill.color.is_equal_approx(Color("#EB3434")),
		"BossStatusBar: set_shield(false) sau khi khởi tạo shielded = true khôi phục #EB3434")
	boss2.call("set_value", 10.0, 50.0)
	boss2.set("show_value", false)
	boss2.set("highlight_full", true)
	check(boss2_gauge.get("value") == 10.0
		and not (boss2_gauge.get_node("Value") as Label).visible
		and boss2_gauge.get("highlight_full") == true
		and (boss2_gauge.get_node("DamageFill") as ColorRect).size.x > 1.0,
		"BossStatusBar: đổi show_value / highlight_full không ghi đè value runtime hay cắt DamageFill")
	boss2.free()

	print("    [24d] Ranh giới ADR 0008: GameHud và HudHost không chuyển tiếp export của component con")
	var hud_packed := _checked_load(HUD_SCENE)
	var host_script: Script = load("res://ui/hud/hud_host.gd")
	if hud_packed == null or host_script == null:
		return
	var hud := hud_packed.instantiate() as Control
	var host: Node = host_script.new()
	var forbidden_forwarded: Array[String] = [
		"health_value", "health_max_value", "health_show_value", "health_highlight_full",
		"ultimate_value", "ultimate_max_value", "ultimate_show_value", "ultimate_highlight_full",
		"weapon_value", "weapon_max_value", "weapon_show_value", "weapon_highlight_full",
		"active_weapon_index", "slot_normal_style", "slot_active_style",
		"sword_weapon_name", "sword_icon", "fan_weapon_name", "fan_icon",
		"gun_weapon_name", "gun_icon", "hammer_weapon_name", "hammer_icon",
		"boss_title", "stage_count", "current_stage", "shielded",
		"avatar_texture", "avatar_color", "avatar_caption",
		"value", "max_value", "show_value", "highlight_full",
	]
	var hud_groups := _exported_groups(hud)
	var host_groups := _exported_groups(host)
	var boundary_ok := true
	for key: String in forbidden_forwarded:
		if hud_groups.has(key) or host_groups.has(key):
			boundary_ok = false
			print("    - Vi phạm ranh giới ADR 0008: '%s' rò rỉ ra GameHud/HudHost" % key)
	check(boundary_ok, "GameHud và HudHost không lộ export chuyển tiếp từ component con")
	hud.free()
	host.free()
