extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động CHẤP NHẬN HUD (đi đủ 14 acceptance checks; hợp đồng: ADR 0001 sizing theo
## tỷ lệ chiều cao viewport + ADR 0004 component sở hữu bố cục). Suite xác thực code đã commit của T1–T3.
## Gọi duck-typed (call/get/set, không tham chiếu class_name của dự án; HudContract nạp bằng
## load().call) — suite này không thêm class_name mới nên không cần --import.
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless --fixed-fps 60 \
##        --path . --script res://tests/hud_acceptance_autotest.gd
## (--fixed-fps 60 chạy đều cả bộ HUD theo hud_test_brief; suite này không có ledger frame.)
##
## Ánh xạ nhóm → check của plan:
##   [1] check 1 (phần tự động: cấu trúc authored ở canvas cơ sở 1152x648 + Sword sáng sẵn + là tool script)
##   [2] check 2 + 13 (tỷ lệ sizing 4 canvas + neo giữ mép, tăng vào trong)
##   [3] check 3 + 4 (harmony cluster + overflow chạm sàn)
##   [4] check 7 + 8 (gauge vũ khí + active weapon + hình học thanh vũ khí)
##   [5] check 9 (ngày-đêm)   [6] check 10 (boss)   [7] check 11 (hợp đồng bind)
##   [8] check 12 (quét passivity)   [9] check 14 (cấu trúc: unique names + hygiene + scene host)
##   [10] T5 — Seam D: host wiring headless qua signal thật (Health/DayNight/WeaponHolder)
##
## JR1 (jungle HUD swap) mở rộng: [1d] authored của bốn bề mặt chữ (Counter ẩn, banner/hint
## rỗng, script banner, chuỗi footer); [1e]/[8] quét passivity thêm message_banner.gd;
## [9] unique names bốn bề mặt chữ + script banner + chuỗi footer.
##
## Phần THỦ CÔNG không automation được — ghi nhận tại đây, không phải check:
## - Check 1 (nhìn mắt trong editor): mở ui/hud/game_hud.tscn — cluster trên-trái (avatar hồng
##   caption "Foxy", ba thanh có nhãn), weapon bar trái-giữa bốn ô (Sword sáng), vòng vàng
##   phải-trên; boss ẩn (bật eye để xem chỗ đặt). [1] tự động hóa cấu trúc + số authored;
##   cảm nhận bố cục trong viewport editor là việc người xem.
## - Check 5 + 6 (cảm giác hoạt ảnh mất máu đúng ms/frame): đã chứng minh bởi
##   tests/gauge_widget_autotest.gd (ledger frame chi tiết, nhóm [3]–[7] + [9] viền/chữ) và
##   chuỗi boss của tests/hud_autotest.gd [17] — suite này CHỈ THAM CHIẾU, không nhân bản
##   ledger frame (một lần set_boss_health ở [6] đủ chứng minh đường dữ liệu).
## - Check 14 (nửa thủ công): tests/hud_host_test.tscn chạy F6; danh sách verify thủ công nằm
##   trong comment của script debug kèm scene (trúng đòn → ghost + readout; phím 1/2/4 → sáng
##   ô + màu gauge; phím ngày-đêm → màu indicator; scratch call boss/ultimate vàng). [9]
##   validate cấu trúc scene host; [10] drive đường nối host headless qua signal thật (Seam D
##   — kiểm chứng chính thức của T5; scene F6 chỉ là công cụ nhìn mắt phụ).
##
## Hai chỗ các check của plan tự va nhau (cách giải ghi rõ, không nới lỏng check nào):
## - Token cấm "Health"/"DayNight" (check 12) trúng substring của đúng tên node plan BẮT có
##   (%HealthBar, %DayNightIndicator — check 14): hai wire đó chuyển sang tham chiếu node do
##   scene gán (kênh input plan Rule 1 liệt kê sẵn) — sửa trong commit riêng TRƯỚC commit suite.
## - Quy tắc connect: plan quyết định #8 giới hạn "root and composition widgets" → áp cho bảy
##   script trình bày (chỉ resized.connect); hud_contract.gd là helper ADR 0002 nên connect
##   của nó phải là inbound source.connect(...).

const GAUGE_SCENE := "res://ui/components/gauge_widget.tscn"
const FRAME_SCENE := "res://ui/components/circular_frame_widget.tscn"
const SLOT_SCENE := "res://ui/hud/weapon_slot.tscn"
const CLUSTER_SCENE := "res://ui/hud/player_status_cluster.tscn"
const BAR_SCENE := "res://ui/hud/weapon_bar.tscn"
const BOSS_SCENE := "res://ui/hud/boss_status_bar.tscn"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const CONTRACT_GD := "res://ui/hud/hud_contract.gd"
const HOST_TEST_SCENE := "res://tests/hud_host_test.tscn"
const FOXY_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const HOST_GD := "res://ui/hud/hud_host.gd"
const BOSS_SVG_ASPECT := 1760.0 / 136.0

## Đúng danh sách plan check 12 — ui/hud/hud_host.gd là file host-side (giao T5) MIỄN quét:
## không nằm trong danh sách này dù file tồn tại hay chưa (bỏ qua im lặng cả hai trường hợp).
## JR1: message_banner.gd (script Notification) gia nhập danh sách — bề mặt chữ cũng phải
## THỤ ĐỘNG (không connect, không token gameplay).
const COMPONENT_SCRIPTS: Array[String] = [
	"res://ui/components/gauge_widget.gd",
	"res://ui/components/circular_frame_widget.gd",
	"res://ui/hud/weapon_slot.gd",
	"res://ui/hud/player_status_cluster.gd",
	"res://ui/hud/weapon_bar.gd",
	"res://ui/hud/boss_status_bar.gd",
	"res://ui/hud/game_hud.gd",
	"res://ui/hud/message_banner.gd",
	"res://ui/hud/hud_contract.gd",
]

## Script thành phần phải là tool script (xem trước trong editor). hud_contract.gd là helper
## RefCounted nên @tool vô nghĩa. Danh sách mở rộng dần: gauge / frame / slot / banner,
## cluster / bar / boss, rồi game_hud.
const TOOL_SCRIPTS: Array[String] = [
	"res://ui/components/gauge_widget.gd",
	"res://ui/components/circular_frame_widget.gd",
	"res://ui/hud/weapon_slot.gd",
	"res://ui/hud/message_banner.gd",
	"res://ui/hud/player_status_cluster.gd",
	"res://ui/hud/weapon_bar.gd",
	"res://ui/hud/boss_status_bar.gd",
	"res://ui/hud/game_hud.gd",
]

const COMPONENT_SCENES: Array[String] = [
	"res://ui/hud/game_hud.tscn",
	"res://ui/hud/player_status_cluster.tscn",
	"res://ui/hud/weapon_bar.tscn",
	"res://ui/hud/boss_status_bar.tscn",
	"res://ui/hud/weapon_slot.tscn",
	"res://ui/components/gauge_widget.tscn",
	"res://ui/components/circular_frame_widget.tscn",
]

const FORBIDDEN_TOKENS: Array[String] = [
	"change_scene", "quit", "mouse_mode", "Input.", "save", "paused",
	"get_nodes_in_group", "DayNight", "Health", "current_weapon", "tr(", "func _draw",
]


## ── Stub nguồn cho check 11 (RefCounted thuần, khai báo signal chuẩn) ──────────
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
	# Harness: tắt content scale để canvas unit = pixel. Canvas giữ mặc định trong [1] —
	# scene thành phần không tự tính lại khi vào tree nên số authored giữ nguyên.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	print("[1] Check 1: cấu trúc scene authored (canvas cơ sở 1152x648) + script là tool script")
	await _section_authored_preview()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[2] Check 2 + 13: tỷ lệ sizing 4 canvas + neo giữ mép, tăng vào trong")
	await _section_ratio_sizing_anchors()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[3] Check 3 + 4: cụm thanh giấu sau avatar + giật cấp (ADR 0007)")
	await _section_cluster_harmony_overflow()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[4] Check 7 + 8: gauge vũ khí + active weapon + hình học bar")
	await _section_weapon_gauge_bar()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[5] Check 9: ngày-đêm indicator")
	await _section_day_night()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[6] Check 10: boss bar")
	await _section_boss_bar()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[7] Check 11: hợp đồng bind nguồn→setter")
	await _section_contract()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[8] Check 12: quét passivity (token / connect / [connection] / mouse_filter)")
	await _section_passivity()
	if failures.size() > 0:
		_report_and_quit()
		return
	print("[9] Check 14: unique names + scene_file_path + host scene (T5)")
	await _section_hygiene_host_scene()
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[10] T5 — Seam D: host wiring headless (nguồn thật qua HudHost)")
	await _section_host_wiring()

	print("[11] ADR 0008: chuyển tiếp export composite, ranh giới GameHud và không Editable Children")
	await _section_composite_export_forwarding()

	_report_and_quit()


## Load scene kèm check; trả về null khi thất bại.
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


## inner = bề rộng hữu dụng giữa hai viền suy ra từ chiều cao gauge.
func _gauge_inner(gauge: Control) -> float:
	var border := float((gauge.get_node("Track") as Panel).get_theme_stylebox("panel").border_width_left)
	return gauge.size.x - 2.0 * border


func _is_slot_active(slot: Control) -> bool:
	return slot.get_theme_stylebox("panel") == (slot.get("active_style") as StyleBox)


## ── [1] check 1: cấu trúc authored của bốn scene ở canvas cơ sở 1152x648 ───────
## Scene thành phần (cluster/bar/boss) KHÔNG có _ready tính lại layout — chỉ GameHud có
## _ready → refresh_layout — nên thêm vào tree ở canvas cơ sở vẫn giữ đúng số preview
## đã authored trong .tscn (plan Rule 2: scene tree là đặc tả). Số authored là số tool script
## giải ở chiều cao 648, nên một lần lưu scene trong editor không sinh diff.
func _section_authored_preview() -> void:
	var cluster_packed := _checked_load(CLUSTER_SCENE)
	var bar_packed := _checked_load(BAR_SCENE)
	var boss_packed := _checked_load(BOSS_SCENE)
	var hud_packed := _checked_load(HUD_SCENE)
	if not all_valid([cluster_packed, bar_packed, boss_packed, hud_packed]):
		_report_and_quit()
		return

	print("    [1a] cluster: avatar hồng 'Foxy' 96x96 vẽ đè lên cột ba thanh giật cấp 318x20 / 298x16 / 278x16, separation 3")
	var cluster := cluster_packed.instantiate() as Control
	root.add_child(cluster)
	await frames(2)
	var avatar := cluster.get_node("Avatar") as Control
	var column := cluster.get_node("GaugeColumn") as VBoxContainer
	var health := cluster.get_node("GaugeColumn/HealthBar") as Control
	var ultimate := cluster.get_node("GaugeColumn/UltimateMeter") as Control
	var weapon_gauge := cluster.get_node("GaugeColumn/WeaponGauge") as Control
	check(all_valid([avatar, column, health, ultimate, weapon_gauge]),
		"cluster: Avatar + GaugeColumn + ba gauge tồn tại")
	check(column.get_index() < avatar.get_index(),
		"cluster: GaugeColumn đứng trước Avatar để vẽ phía sau khung avatar")
	check(absf(cluster.size.x - 366.0) <= 0.1 and absf(cluster.size.y - 96.0) <= 0.1,
		"cluster preview 366x96 (thực tế %s)" % cluster.size)
	check(avatar.scene_file_path == FRAME_SCENE, "Avatar là instance circular_frame_widget.tscn")
	check(avatar.size.is_equal_approx(Vector2(96.0, 96.0)),
		"avatar preview 96x96 (thực tế %s)" % avatar.size)
	var avatar_frame_tex: Texture2D = avatar.get("frame_texture")
	check(avatar_frame_tex != null and avatar_frame_tex.resource_path == "res://assets/ui/frame-player.svg",
		"avatar gắn frame-player.svg")
	check(absf(float(avatar.get("aperture_ratio")) - 0.640625) <= 0.0001
		and absf(float(avatar.get("overbleed_ratio")) - 0.01) <= 0.0001,
		"avatar aperture_ratio 0.640625 + overbleed_ratio 0.01")
	check(avatar.get("fallback_color").is_equal_approx(Color("#E8A0BF")), "avatar fallback_color #E8A0BF")
	var avatar_clip := avatar.get_node_or_null("ApertureClip") as Panel
	var avatar_circle := avatar.get_node_or_null("ApertureClip/Circle") as Panel
	var avatar_frame := avatar.get_node_or_null("Frame") as TextureRect
	check(all_valid([avatar_clip, avatar_circle, avatar_frame])
		and avatar_clip.clip_children == CanvasItem.CLIP_CHILDREN_ONLY
		and not avatar_circle.visible and avatar_frame.visible,
		"avatar ApertureClip CLIP_CHILDREN_ONLY + có ảnh Foxy nên Circle dự phòng ẩn + Frame hiện")
	var avatar_art := avatar.get_node_or_null("ApertureClip/Art") as TextureRect
	check(avatar_art != null and avatar_art.visible and avatar_art.texture != null
		and avatar_art.texture.resource_path == "res://assets/ui/avatar_hud.png",
		"avatar hiện ảnh Foxy assets/ui/avatar_hud.png")
	var avatar_style := avatar_circle.get_theme_stylebox("panel") as StyleBoxFlat if avatar_circle != null else null
	check(avatar_style != null and avatar_style.bg_color.is_equal_approx(Color("#E8A0BF")),
		"avatar đĩa tròn màu #E8A0BF (stylebox dựng lại từ export)")
	check(avatar.get("caption") == "Foxy", "avatar caption 'Foxy'")
	var avatar_caption := avatar.get_node_or_null("ApertureClip/Caption") as Label
	check(avatar_caption != null and not avatar_caption.visible,
		"caption 'Foxy' ẩn (đã có ảnh)")
	check(absf(column.position.x - 48.0) <= 0.1 and absf(column.position.y - 27.0) <= 0.1,
		"GaugeColumn authored tại (48, 27) (thực tế %s)" % column.position)
	check(column.get_theme_constant("separation") == 0, "GaugeColumn separation authored 0 (vạch Nộ dính liền dưới HP, khe 3 trước thanh Nội tại)")
	check(health.get("value") == 100.0 and health.get("max_value") == 100.0, "HealthBar authored 100/100")
	check((health.get_node("Value") as Label).text == "100 / 100", "HealthBar readout '100 / 100'")
	check(ultimate.get("value") == 0.0 and ultimate.get("max_value") == 100.0, "UltimateMeter authored 0/100")
	check(ultimate.get("highlight_full") == true, "UltimateMeter authored highlight_full = true")
	check((ultimate.get_node("Value") as Label).text == "0 / 100", "UltimateMeter readout '0 / 100'")
	check(weapon_gauge.get("value") == 20.0 and weapon_gauge.get("max_value") == 20.0, "WeaponGauge authored 20/20")
	check((weapon_gauge.get_node("Value") as Label).text == "20 / 20", "WeaponGauge readout '20 / 20'")
	check(absf(health.custom_minimum_size.x - 318.0) <= 0.1 and absf(health.custom_minimum_size.y - 20.0) <= 0.1
		and health.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN,
		"HealthBar authored 318x20 + SIZE_SHRINK_BEGIN (thực tế %s)" % health.custom_minimum_size)
	check(absf(ultimate.custom_minimum_size.x - 318.0) <= 0.1 and absf(ultimate.custom_minimum_size.y - 6.0) <= 0.1
		and ultimate.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN,
		"UltimateMeter (vạch Nộ) authored 318x6 + SIZE_SHRINK_BEGIN (thực tế %s)" % ultimate.custom_minimum_size)
	check(absf(weapon_gauge.custom_minimum_size.x - 278.0) <= 0.1 and absf(weapon_gauge.custom_minimum_size.y - 16.0) <= 0.1
		and weapon_gauge.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN,
		"WeaponGauge authored 278x16 + SIZE_SHRINK_BEGIN (thực tế %s)" % weapon_gauge.custom_minimum_size)
	for gauge in [health, ultimate, weapon_gauge]:
		check(absf(float(gauge.get("leading_inset")) - 48.0) <= 0.1
			and absf(float(gauge.get("right_corner_radius")) - 3.0) <= 0.1,
			"%s authored leading_inset ≈ 48, right_corner_radius ≈ 3" % gauge.name)
	check((health.get("fill_color") as Color).is_equal_approx(Color(0.9, 0.2, 0.24))
		and (health.get("border_color") as Color).is_equal_approx(Color(0.05, 0.02, 0.02))
		and (health.get("background_color") as Color).is_equal_approx(Color(0.06, 0.05, 0.05, 0.9))
		and (health.get("damage_indicator_color") as Color).is_equal_approx(Color("#7A1C21"))
		and (health.get("text_color") as Color).is_equal_approx(Color("#FFFFFF"))
		and health.get("highlight_full") == false,
		"HealthBar authored đúng màu tham chiếu")
	check((ultimate.get("fill_color") as Color).is_equal_approx(Color(1, 0.68, 0.1))
		and (ultimate.get("full_fill_color") as Color).is_equal_approx(Color(1, 0.86, 0.3))
		and (ultimate.get("border_color") as Color).is_equal_approx(Color(0.08, 0.05, 0))
		and (ultimate.get("background_color") as Color).is_equal_approx(Color(0.06, 0.05, 0.05, 0.9))
		and ultimate.get("show_value") == false and ultimate.get("glow_when_full") == true and int(ultimate.get("full_effect")) == 2
		and (ultimate.get("damage_indicator_color") as Color).is_equal_approx(Color("#8C6316"))
		and (ultimate.get("text_color") as Color).is_equal_approx(Color("#FFFFFF")),
		"UltimateMeter (vạch Nộ) authored màu tương phản cao, ẩn số, nhịp sáng khi đầy")
	check((weapon_gauge.get("fill_color") as Color).is_equal_approx(Color(0.25, 0.65, 1))
		and (weapon_gauge.get("full_fill_color") as Color).is_equal_approx(Color("#73B8F0"))
		and (weapon_gauge.get("border_color") as Color).is_equal_approx(Color(0.02, 0.05, 0.1))
		and (weapon_gauge.get("background_color") as Color).is_equal_approx(Color(0.06, 0.05, 0.05, 0.9))
		and (weapon_gauge.get("damage_indicator_color") as Color).is_equal_approx(Color("#2E6899"))
		and (weapon_gauge.get("text_color") as Color).is_equal_approx(Color("#FFFFFF"))
		and weapon_gauge.get("highlight_full") == true,
		"WeaponGauge authored đúng màu tham chiếu (chữ trắng, highlight_full = true)")
	for g_idx in [health, ultimate, weapon_gauge]:
		var lbl := g_idx.get_node("Value") as Label
		var lg := g_idx.get_node_or_null("Fill/LightGradient") as TextureRect
		check(lbl.get_theme_color("font_color").is_equal_approx(Color("#FFFFFF"))
			and lbl.get_theme_color("font_outline_color").is_equal_approx(Color(0.0, 0.0, 0.0, 0.9))
			and lbl.get_theme_constant("outline_size") > 0
			and lg != null and lg.texture is GradientTexture2D,
			"%s authored chữ trắng viền tối và LightGradient trên Fill" % g_idx.name)
	cluster.free()

	print("    [1b] weapon bar: bốn ô 48x48, separation 8, nhãn Sword/Fan/Gun/Hammer + icon SVG #E8EDF3 + style tối")
	var bar := bar_packed.instantiate() as Control
	root.add_child(bar)
	await frames(2)
	var slots := bar.get_node("Slots") as VBoxContainer
	check(slots != null and slots.get_child_count() == 4, "bar có 4 slot trong Slots")
	check(slots.get_theme_constant("separation") == 8, "Slots separation authored 8")
	check(absf(bar.size.x - 48.0) <= 0.1 and absf(bar.size.y - 216.0) <= 0.1,
		"bar preview 48x216 (4×48 + 3×8, thực tế %s)" % bar.size)
	var names := ["Sword", "Fan", "Gun", "Hammer"]
	var icon_paths := [
		"res://assets/ui/icon-sword.svg",
		"res://assets/ui/icon-fan.svg",
		"res://assets/ui/icon-gun.svg",
		"res://assets/ui/icon-hammer.svg",
	]
	var slots_ok := true
	var styles_ok := true
	for i in 4:
		var slot := slots.get_child(i) as Control
		if absf(slot.custom_minimum_size.x - 48.0) > 0.1 or absf(slot.custom_minimum_size.y - 48.0) > 0.1:
			slots_ok = false
		var name_lbl := slot.get_node("Name") as Label
		var icon_rect := slot.get_node("Icon") as TextureRect
		var tex: Texture2D = slot.get("icon")
		if name_lbl.text != names[i]:
			slots_ok = false
		if not name_lbl.get_theme_color("font_color").is_equal_approx(Color("#E8EDF3")):
			slots_ok = false
		if tex == null or tex.resource_path != icon_paths[i] or not icon_rect.visible or name_lbl.visible:
			slots_ok = false
		if slot.scene_file_path != SLOT_SCENE:
			slots_ok = false
		var n_style := slot.get("normal_style") as StyleBoxFlat
		var a_style := slot.get("active_style") as StyleBoxFlat
		if n_style == null or a_style == null \
				or not n_style.bg_color.is_equal_approx(Color(0, 0, 0, 0.28)) \
				or not n_style.border_color.is_equal_approx(Color(1, 1, 1, 0.14)) \
				or n_style.border_width_left != 1 or n_style.border_width_top != 1 \
				or n_style.border_width_right != 1 or n_style.border_width_bottom != 1 \
				or not a_style.bg_color.is_equal_approx(Color(0, 0, 0, 0.42)) \
				or not a_style.border_color.is_equal_approx(Color(1, 1, 1, 0.9)) \
				or a_style.border_width_left != 2 or a_style.border_width_top != 2 \
				or a_style.border_width_right != 2 or a_style.border_width_bottom != 2:
			styles_ok = false
	check(slots_ok, "bốn slot 48x48, nhãn #E8EDF3 đủ bốn tên, gắn đủ 4 SVG icon, instance weapon_slot.tscn")
	check(styles_ok, "bốn slot authored style đen mờ (normal đen 28%% viền trắng 14%% 1px, active đen 42%% viền trắng 90%% 2px)")
	var svg_light_ok := true
	for icon_path in icon_paths:
		var svg_text := FileAccess.get_file_as_string(icon_path)
		if svg_text == "" or not svg_text.contains("#E8EDF3") or svg_text.to_upper().contains("#0F2544"):
			svg_light_ok = false
	var gun_svg_text := FileAccess.get_file_as_string("res://assets/ui/icon-gun.svg")
	if not gun_svg_text.contains("fill=\"#E8EDF3\"") or not gun_svg_text.contains("stroke=\"#E8EDF3\""):
		svg_light_ok = false
	check(svg_light_ok, "bốn SVG icon dùng màu sáng #E8EDF3 (gồm cả nét cò súng, không còn #0F2544)")
	bar.free()

	print("    [1c] boss: khung ngoài 880x68, khẩu độ 788x30, Frame trên Gauge, root authored visible = false")
	var boss := boss_packed.instantiate() as Control
	root.add_child(boss)
	await frames(2)
	check(not boss.visible, "boss scene root authored visible = false")
	check(absf(boss.size.x - 880.0) <= 0.5 and absf(boss.size.y - 68.0) <= 0.5,
		"boss preview ≈ 880x68 (thực tế %s)" % boss.size)
	var boss_gauge := boss.get_node("Gauge") as Control
	var boss_frame := boss.get_node_or_null("Frame") as TextureRect
	var boss_title := boss.get_node_or_null("%Title") as Label
	var boss_pips := boss.get_node_or_null("%StagePips") as HBoxContainer
	check(boss_gauge.scene_file_path == GAUGE_SCENE, "Gauge là instance gauge_widget.tscn")
	check(absf(boss_gauge.position.x - 46.0) <= 0.5 and absf(boss_gauge.position.y - 32.0) <= 0.5,
		"boss gauge đặt đúng góc khẩu độ (46, 32) (thực tế %s)" % boss_gauge.position)
	check(absf(boss_gauge.size.x - 788.0) <= 0.5 and absf(boss_gauge.size.y - 30.0) <= 0.5,
		"boss gauge chiếm đúng khẩu độ 788x30 (thực tế %s)" % boss_gauge.size)
	check(boss_frame != null and boss_frame.get_index() > boss_gauge.get_index(),
		"boss Frame tồn tại và nằm trên Gauge")
	check(boss_title != null and not boss_title.visible and boss_title.text == "",
		"boss %Title tồn tại và ẩn mặc định")
	check(boss_pips != null and not boss_pips.visible,
		"boss %StagePips tồn tại và ẩn mặc định")
	check(boss_frame != null and boss_frame.texture != null
		and String(boss_frame.texture.resource_path).ends_with("frame-boss-hp.svg"),
		"boss Frame mang assets/ui/frame-boss-hp.svg")
	check(boss_frame != null and boss_frame.size.is_equal_approx(boss.size),
		"boss Frame phủ toàn khung 880x68 (thực tế %s)" % [boss_frame.size if boss_frame != null else Vector2.ZERO])
	check((boss_gauge.get("fill_color") as Color).is_equal_approx(Color("#EB3434")),
		"boss gauge fill_color = #EB3434")
	check((boss_gauge.get("background_color") as Color).is_equal_approx(Color("#1C1515")),
		"boss gauge background_color = #1C1515")
	check((boss_gauge.get("damage_indicator_color") as Color).is_equal_approx(Color("#8B0000")),
		"boss gauge damage_indicator_color = #8B0000")
	check((boss_gauge.get("text_color") as Color).is_equal_approx(Color("#FFFFFF")),
		"boss gauge text_color = #FFFFFF")
	var boss_lbl := boss_gauge.get_node("Value") as Label
	var boss_lg := boss_gauge.get_node_or_null("Fill/LightGradient") as TextureRect
	check(boss_lbl.get_theme_color("font_outline_color").is_equal_approx(Color(0.0, 0.0, 0.0, 0.9))
		and boss_lbl.get_theme_constant("outline_size") > 0
		and boss_lg != null and boss_lg.texture is GradientTexture2D,
		"boss gauge authored viền chữ tối và LightGradient trên Fill")
	check((boss_gauge.get("border_color") as Color).is_equal_approx(Color(0, 0, 0, 0)),
		"boss gauge border_color trong suốt")
	check((boss.get("shield_fill_color") as Color).is_equal_approx(Color(0.55, 0.6, 0.65)),
		"boss shield_fill_color = Color(0.55, 0.6, 0.65)")
	boss.free()

	print("    [1d] game_hud: bốn con giữ đúng scene + ngày authored + boss ẩn + Sword sáng sẵn")
	await _set_canvas(1152, 648)
	var hud := hud_packed.instantiate() as Control
	root.add_child(hud)
	await frames(2)
	var cluster_child := hud.get_node_or_null("PlayerCluster")
	var bar_child := hud.get_node_or_null("WeaponBar")
	var indicator := hud.get_node_or_null("DayNightIndicator")
	var boss_child := hud.get_node_or_null("BossBar")
	check(all_valid([cluster_child, bar_child, indicator, boss_child]), "game_hud đủ bốn con")
	if all_valid([cluster_child, bar_child, indicator, boss_child]):
		check(cluster_child.scene_file_path == CLUSTER_SCENE, "PlayerCluster giữ scene player_status_cluster.tscn")
		check(bar_child.scene_file_path == BAR_SCENE, "WeaponBar giữ scene weapon_bar.tscn")
		check(indicator.scene_file_path == FRAME_SCENE, "DayNightIndicator giữ scene circular_frame_widget.tscn")
		check(boss_child.scene_file_path == BOSS_SCENE, "BossBar giữ scene boss_status_bar.tscn")
		var ind_circle := indicator.get_node_or_null("ApertureClip/Circle") as Panel
		var ind_style := ind_circle.get_theme_stylebox("panel") as StyleBoxFlat if ind_circle != null else null
		check(ind_style != null and ind_style.bg_color.is_equal_approx(Color("#F5A623")),
			"DayNightIndicator authored #F5A623 (day_color đẩy lúc _ready)")
		check(ind_circle != null and not ind_circle.visible,
			"DayNightIndicator có texture ngày/đêm → đĩa dự phòng Circle ẩn")
		var ind_frame_tex: Texture2D = indicator.get("frame_texture")
		check(ind_frame_tex != null and ind_frame_tex.resource_path == "res://assets/ui/frame-day-night.svg",
			"DayNightIndicator gắn frame-day-night.svg")
		check(absf(indicator.size.x - 96.0) <= 0.5 and absf(indicator.position.x - 1031.0) <= 0.5
			and absf(indicator.position.y - 25.0) <= 0.5,
			"DayNightIndicator 96x96 tại lề 25 phải-trên (pos=%s size=%s)" % [indicator.position, indicator.size])
		var ind_pivot := indicator.get_node_or_null("ApertureClip/DialPivot") as Control
		check(ind_pivot != null and ind_pivot.visible and absf(ind_pivot.rotation_degrees) <= 0.01,
			"DayNightIndicator khởi đầu snap pha ngày (DialPivot 0 deg)")
		var ind_caption := indicator.get_node_or_null("ApertureClip/Caption") as Label
		check(indicator.get("caption") == "" and ind_caption != null and not ind_caption.visible,
			"DayNightIndicator caption rỗng → Caption ẩn")
		var zone_readout := hud.get_node_or_null("%ZoneReadout") as Label
		var amber := hud.get_node_or_null("%Amber") as Label
		check(zone_readout != null and absf(zone_readout.offset_top - 121.0) <= 0.1
			and absf(zone_readout.offset_right + 25.0) <= 0.1,
			"ZoneReadout giữ 0 px dưới indicator ở 648p (top=121, right=-25)")
		var bar_ctrl := bar_child as Control
		check(amber != null and absf(amber.offset_left - 25.0) <= 0.1
			and absf(amber.offset_top - 132.988) <= 0.1
			and amber.offset_bottom < bar_ctrl.position.y,
			"Amber thẳng hàng trái PlayerCluster (x=25), cách đáy cụm 11.988 px (y=132.988), không chạm WeaponBar")
		check(absf(bar_ctrl.position.x - 25.0) <= 0.5
			and absf(bar_ctrl.position.y - 186.0) <= 0.5
			and absf(bar_ctrl.position.y + bar_ctrl.size.y - 402.0) <= 0.5,
			"WeaponBar 48x216 tại (25, 186..402) trên 1152x648 (pos=%s size=%s)" % [bar_ctrl.position, bar_ctrl.size])
		var pc := cluster_child as Control
		check(absf(pc.position.x - 25.0) <= 0.5 and absf(pc.position.y - 25.0) <= 0.5
			and absf(pc.size.x - 366.0) <= 0.5 and absf(pc.size.y - 96.0) <= 0.5,
			"PlayerCluster 366x96 tại (25, 25) trên 1152x648 (pos=%s size=%s)" % [pc.position, pc.size])
		var h_lbl := (pc.get("health_bar") as Control).get_node("Value") as Label
		var u_lbl := (pc.get("ultimate_meter") as Control).get_node("Value") as Label
		var w_lbl := (pc.get("weapon_gauge") as Control).get_node("Value") as Label
		check(absf(h_lbl.global_position.x + h_lbl.size.x * 0.5 - 256.0) <= 0.5
			and not u_lbl.visible
			and absf(w_lbl.global_position.x + w_lbl.size.x * 0.5 - 236.0) <= 0.5,
			"tâm chữ Value phần lộ ở 648p = cx 256 (HP) / 236 (Nội tại); vạch Nộ không hiện số")
		var w_colors: Array = hud.get("weapon_colors")
		check(w_colors.size() >= 4 and (w_colors[0] as Color).is_equal_approx(Color("#58ACF0")),
			"GameHud.weapon_colors[0] (Sword) = #58ACF0")
		check(not boss_child.visible, "BossBar ẩn trong game_hud")
		# Trạng thái sáng ban đầu authored trong scene (check 1: "Sword highlighted"):
		# game_hud khởi tạo xong (_ready đã chạy) — SlotSword sáng, ba ô còn lại normal.
		var slots_box := bar_child.get_node("Slots") as VBoxContainer
		var sword := slots_box.get_child(0) as Panel
		check(_is_slot_active(sword),
			"game_hud khởi tạo: SlotSword sáng sẵn (panel == active_style export)")
		var others_normal := true
		for i in [1, 2, 3]:
			var slot := slots_box.get_child(i) as Panel
			if (slot.get_theme_stylebox("panel") as StyleBox) != (slot.get("normal_style") as StyleBox):
				others_normal = false
		check(others_normal,
			"game_hud khởi tạo: SlotFan/Gun/Hammer normal (panel == normal_style export)")
	# Bề mặt chữ authored: Counter ẩn (text rỗng), banner/hint rỗng; KeyFooter đã gỡ bỏ.
	var counter_label := hud.get_node_or_null("%Counter") as Label
	var banner_label := hud.get_node_or_null("%MessageBanner") as Label
	var hint_label := hud.get_node_or_null("%Hint") as Label
	check(all_valid([counter_label, banner_label, hint_label]),
		"game_hud: ba bề mặt chữ Counter/MessageBanner/Hint resolve")
	check(hud.get_node_or_null("%KeyFooter") == null and hud.get_node_or_null("KeyFooter") == null,
		"game_hud: KeyFooter đã bị gỡ bỏ")
	check(hud.get("footer_margin_ratio") == null and hud.get("footer_font_ratio") == null,
		"game_hud: footer_margin_ratio và footer_font_ratio đã bị gỡ bỏ")
	if all_valid([counter_label, banner_label, hint_label]):
		check(not counter_label.visible and counter_label.text == "",
			"Counter authored rỗng → ẩn")
		check(banner_label.text == "" and hint_label.text == "",
			"MessageBanner/Hint authored rỗng")
		var b_script: Script = banner_label.get_script()
		check(b_script != null and String(b_script.resource_path).ends_with("message_banner.gd"),
			"MessageBanner mang script message_banner.gd")
		if boss_child is Control:
			check(absf(boss_child.position.x - 136.0) <= 0.5 and absf(boss_child.position.y - 564.0) <= 0.5,
				"BossBar căn giữa đáy ở (136, 564) trên canvas 1152x648 (thực tế %s)" % boss_child.position)
			check(absf(boss_child.size.x - 880.0) <= 0.5 and absf(boss_child.size.y - 68.0) <= 0.5,
				"BossBar kích thước 880x68 trên canvas 1152x648 (thực tế %s)" % boss_child.size)
	hud.free()

	print("    [1e] script thành phần là tool script")
	var tool_ok := true
	for path in TOOL_SCRIPTS:
		var text := FileAccess.get_file_as_string(path)
		if text == "" or not text.contains("@tool"):
			tool_ok = false
			print("    - %s không đọc được hoặc thiếu '@tool'" % path)
	check(tool_ok, "%d script thành phần đều là tool script" % TOOL_SCRIPTS.size())


## ── [2] check 2 + 13: tỷ lệ sizing + neo ở bốn canvas ──────────────────────────
## Quy tắc ghi nhận (ADR 0001): size = ratio × chiều cao viewport, tính lại khi resize.
## Bốn canvas theo bảng plan: 1920x1080 (= số spec), 1152x648 (×0.6), 1152x864 (×0.8),
## 1536x648 (21:9 — cùng chiều cao 648 nên cùng hàng giá trị, bảng mapping canvas của plan).
func _section_ratio_sizing_anchors() -> void:
	var spec_rows := {
		Vector2i(1920, 1080): {
			"avatar": 160.0,
			"health": Vector2(530.0, 33.333),
			"ultimate": Vector2(530.0, 10.0),
			"weapon": Vector2(463.333, 26.667),
			"slot": 80.0,
			"margin": 20.0,
			"framed_margin": 41.6664,
		},
		Vector2i(1152, 648): {
			"avatar": 96.0,
			"health": Vector2(318.0, 20.0),
			"ultimate": Vector2(318.0, 6.0),
			"weapon": Vector2(278.0, 16.0),
			"slot": 48.0,
			"margin": 12.0,
			"framed_margin": 25.0,
		},
		Vector2i(1152, 864): {
			"avatar": 128.0,
			"health": Vector2(424.0, 26.667),
			"ultimate": Vector2(424.0, 8.0),
			"weapon": Vector2(370.667, 21.333),
			"slot": 64.0,
			"margin": 16.0,
			"framed_margin": 33.3331,
		},
		Vector2i(1536, 648): {
			"avatar": 96.0,
			"health": Vector2(318.0, 20.0),
			"ultimate": Vector2(318.0, 6.0),
			"weapon": Vector2(278.0, 16.0),
			"slot": 48.0,
			"margin": 12.0,
			"framed_margin": 25.0,
		},
	}
	var measured := {}  # canvas -> số đo để đối chiếu tăng vào trong giữa hai canvas cùng bề rộng
	for canvas: Vector2i in [Vector2i(1920, 1080), Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1536, 648)]:
		var packed := _checked_load(HUD_SCENE)
		if packed == null:
			_report_and_quit()
			return
		await _set_canvas(canvas.x, canvas.y)
		var hud := await _make_hud(packed)
		if hud == null:
			_report_and_quit()
			return
		await _check_canvas(hud, canvas, spec_rows[canvas], measured)
		hud.free()

	# Tăng vào trong: cùng bề rộng 1152, cao 648 → 864 — kích thước tăng theo chiều cao trong
	# khi mép neo giữ đúng khoảng cách ratio (công thức từng canvas đã đối chiếu ở trên).
	var low: Dictionary = measured[Vector2i(1152, 648)]
	var high: Dictionary = measured[Vector2i(1152, 864)]
	check(high["avatar"] > low["avatar"],
		"avatar tăng theo chiều cao: %.1f (648) → %.1f (864)" % [low["avatar"], high["avatar"]])
	check(high["cluster_right"] > low["cluster_right"],
		"cluster lớn vào trong (mép phải): %.1f → %.1f, mép trái neo" % [low["cluster_right"], high["cluster_right"]])
	check(high["indicator_left"] < low["indicator_left"],
		"indicator lớn vào trong (mép trái chạy khỏi mép phải): %.1f → %.1f"
			% [low["indicator_left"], high["indicator_left"]])
	check(high["boss_height"] <= 0.104938 * 864.0 + 0.5 and high["boss_width"] <= 1152.0 - 2.0 * 0.038580 * 864.0 + 0.5,
		"boss 4:3 nén chiều cao trong giới hạn (%.1fx%.1f) không tràn ngang"
			% [high["boss_width"], high["boss_height"]])

	# Resize giữa chừng: refresh_layout tính lại trên CÙNG instance (resized → refresh_layout)
	# và không chồng lấn giữa các bề mặt qua toàn chuỗi đổi canvas.
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	await _set_canvas(1152, 648)
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var avatar := (hud.get_node("PlayerCluster") as Control).get_node("Avatar") as Control
	check(absf(avatar.size.x - 96.0) <= 1.0,
		"trước resize: avatar ≈ 96 (thực tế %.2f)" % avatar.size.x)
	await _set_canvas(1920, 1080)
	check(absf(avatar.size.x - 160.0) <= 1.0,
		"sau resize cùng instance: avatar tính lại ≈ 160 (thực tế %.2f)" % avatar.size.x)
	await _verify_non_overlap_and_preserved_elements(hud, Vector2i(1920, 1080))
	await _set_canvas(1152, 864)
	await _verify_non_overlap_and_preserved_elements(hud, Vector2i(1152, 864))
	await _set_canvas(1536, 648)
	await _verify_non_overlap_and_preserved_elements(hud, Vector2i(1536, 648))
	await _set_canvas(1152, 648)
	await _verify_non_overlap_and_preserved_elements(hud, Vector2i(1152, 648))
	hud.free()
	await _set_canvas(1152, 648)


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


## Đối chiếu một canvas: số spec (bảng check 2), neo bốn cụm (check 13), boss theo ADR 0009.
func _check_canvas(hud: Control, canvas: Vector2i, spec: Dictionary, measured: Dictionary) -> void:
	var w := float(canvas.x)
	var h := float(canvas.y)
	var tol := 1.0
	check(hud.get_viewport_rect().size == Vector2(w, h),
		"canvas %s: viewport đúng (thực tế %s)" % [canvas, hud.get_viewport_rect().size])
	var cluster := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var indicator := hud.get_node("DayNightIndicator") as Control
	var boss := hud.get_node("BossBar") as Control
	var avatar := cluster.get_node("Avatar") as Control
	var margin: float = spec["margin"]
	var framed_margin: float = spec["framed_margin"]

	var h_bar := cluster.get("health_bar") as Control
	var u_bar := cluster.get("ultimate_meter") as Control
	var w_bar := cluster.get("weapon_gauge") as Control
	var exp_h: Vector2 = spec["health"]
	var exp_u: Vector2 = spec["ultimate"]
	var exp_w: Vector2 = spec["weapon"]
	check(absf(h_bar.custom_minimum_size.x - exp_h.x) <= tol and absf(h_bar.custom_minimum_size.y - exp_h.y) <= tol
		and absf(u_bar.custom_minimum_size.x - exp_u.x) <= tol and absf(u_bar.custom_minimum_size.y - exp_u.y) <= tol
		and absf(w_bar.custom_minimum_size.x - exp_w.x) <= tol and absf(w_bar.custom_minimum_size.y - exp_w.y) <= tol,
		"canvas %s: ba thanh giật cấp khớp spec (%s / %s / %s)"
			% [canvas, h_bar.custom_minimum_size, u_bar.custom_minimum_size, w_bar.custom_minimum_size])
	check(absf(float(h_bar.get("leading_inset")) - spec["avatar"] * 0.5) <= tol
		and absf(float(h_bar.get("right_corner_radius")) - 0.004630 * h) <= tol,
		"canvas %s: leading_inset = 0.5×avatar, right_corner_radius = 0.004630×h" % canvas)
	check(absf(avatar.size.x - spec["avatar"]) <= tol and absf(avatar.size.y - spec["avatar"]) <= tol,
		"canvas %s: avatar ≈ %.1f (thực tế %s)" % [canvas, spec["avatar"], avatar.size])
	var slot := bar.get_node("Slots/SlotSword") as Control
	check(absf(slot.custom_minimum_size.x - spec["slot"]) <= tol,
		"canvas %s: slot ≈ %.1f (thực tế %.2f)" % [canvas, spec["slot"], slot.custom_minimum_size.x])
	check(absf(cluster.position.x - framed_margin) <= tol and absf(cluster.position.y - framed_margin) <= tol,
		"canvas %s: cluster top-left margin ≈ %.1f (thực tế %s)" % [canvas, framed_margin, cluster.position])
	check(absf(indicator.position.y - framed_margin) <= tol
		and absf((indicator.position.x + indicator.size.x) - (w - framed_margin)) <= tol,
		"canvas %s: indicator top-right (mép phải cách mép %.1f)" % [canvas, framed_margin])
	var boss_margin := 0.024691 * h
	var expected_boss := _boss_expected_size(w, h)
	var expected_boss_w := expected_boss.x
	var expected_boss_h := expected_boss.y
	check(absf(boss.position.y + boss.size.y - (h - boss_margin)) <= tol
		and absf((boss.position.x + boss.size.x * 0.5) - w * 0.5) <= tol,
		"canvas %s: boss bottom-center (đáy cách mép %.1f, tâm x=%.1f)" % [canvas, boss_margin, w * 0.5])
	check(boss.position.x >= framed_margin - tol and boss.position.x + boss.size.x <= w - framed_margin + tol,
		"canvas %s: boss nằm gọn trong lề ngang %.1f" % [canvas, framed_margin])
	var bar_mid := bar.position.y + bar.size.y / 2.0
	var expected_bar_mid := h / 2.0 + (-0.046296) * h
	var bar_margin := 0.038580 * h
	check(absf(bar_mid - expected_bar_mid) <= tol and absf(bar.position.x - bar_margin) <= tol,
		"canvas %s: bar trái-giữa (mid %.2f vs %.1f, x %.2f vs %.1f)"
			% [canvas, bar_mid, expected_bar_mid, bar.position.x, bar_margin])
	var boss_gauge := boss.get_node("Gauge") as Control
	check(absf(boss.size.x - expected_boss_w) <= tol and absf(boss.size.y - expected_boss_h) <= tol,
		"canvas %s: boss outer ≈ %.1fx%.1f (thực tế %s)" % [canvas, expected_boss_w, expected_boss_h, boss.size])
	check(absf((boss.size.x / maxf(1.0, boss.size.y)) - BOSS_SVG_ASPECT) <= 0.05,
		"canvas %s: boss giữ tỷ lệ khung 1760:136" % canvas)
	check(absf(boss_gauge.size.x - expected_boss_w * (1576.0 / 1760.0)) <= tol
		and absf(boss_gauge.size.y - expected_boss_h * (60.0 / 136.0)) <= tol,
		"canvas %s: boss aperture ≈ %.1fx%.1f (thực tế %s)"
			% [canvas, expected_boss_w * (1576.0 / 1760.0), expected_boss_h * (60.0 / 136.0), boss_gauge.size])
	await _verify_non_overlap_and_preserved_elements(hud, canvas)

	measured[canvas] = {
		"avatar": avatar.size.x,
		"cluster_right": cluster.position.x + cluster.size.x,
		"indicator_left": indicator.position.x,
		"boss_width": boss.size.x,
		"boss_height": boss.size.y,
	}


## Kiểm chứng không chồng lấn (Amber vs WeaponBar, Hint vs BossBar) và giữ nguyên
## hình học + style của 5 phần tử ngoài bản tham chiếu (Amber, ZoneReadout, Counter,
## MessageBanner, Hint) trên canvas cho trước.
func _verify_non_overlap_and_preserved_elements(hud: Control, canvas: Vector2i) -> void:
	var h := float(canvas.y)
	var tol := 1.0
	var cluster := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var indicator := hud.get_node("DayNightIndicator") as Control
	var boss := hud.get_node("BossBar") as Control
	var amber := hud.get_node("%Amber") as Label
	var zone_readout := hud.get_node("%ZoneReadout") as Label
	var counter := hud.get_node("%Counter") as Label
	var banner := hud.get_node("%MessageBanner") as Label
	var hint := hud.get_node("%Hint") as Label

	hud.call("set_amber_total", 42)
	hud.call("show_hint", "Nhấn T để tương tác")
	hud.call("set_boss_active", true)
	await frames(2)

	var amber_rect := amber.get_global_rect()
	var bar_rect := bar.get_global_rect()
	var boss_rect := boss.get_global_rect()
	var hint_lines := maxi(1, hint.get_visible_line_count())
	var hint_visual_bottom := hint.global_position.y + float(hint_lines) * float(hint.get_line_height())

	check(not amber.visible or amber_rect.end.y <= bar_rect.position.y + 0.5,
		"canvas %s: Amber (end.y=%.2f) không chồng WeaponBar (top=%.2f)"
			% [canvas, amber_rect.end.y, bar_rect.position.y])
	check(hint_visual_bottom <= boss_rect.position.y + 0.5,
		"canvas %s: Hint (đáy chữ=%.2f) không chồng BossBar (top=%.2f)"
			% [canvas, hint_visual_bottom, boss_rect.position.y])

	var text_margin := 0.0185 * h
	var cluster_bottom := cluster.position.y + cluster.size.y
	var ind_bottom := indicator.position.y + indicator.size.y
	check(absf(amber.offset_left - cluster.position.x) <= tol
		and absf(amber.offset_top - (cluster_bottom + text_margin)) <= tol
		and amber.get_theme_font_size("font_size") == maxi(1, roundi(0.0157 * h))
		and amber.get_theme_color("font_color").is_equal_approx(Color(1, 0.78, 0.35, 1))
		and amber.get_theme_color("font_outline_color").is_equal_approx(Color(0, 0, 0, 0.85))
		and amber.get_theme_constant("outline_size") == 6,
		"canvas %s: Amber giữ lề trái cụm, cách đáy cụm 0.0185×h (%.2f px) và giữ nguyên style"
			% [canvas, text_margin])
	check(absf(zone_readout.offset_top - ind_bottom) <= tol
		and absf(zone_readout.offset_right + 0.038580 * h) <= tol
		and zone_readout.get_theme_font_size("font_size") == maxi(1, roundi(0.0204 * h))
		and zone_readout.get_theme_color("font_color").is_equal_approx(Color(1, 0.95, 0.7, 1))
		and zone_readout.get_theme_color("font_outline_color").is_equal_approx(Color(0, 0, 0, 0.85))
		and zone_readout.get_theme_constant("outline_size") == 6,
		"canvas %s: ZoneReadout giữ 0 px dưới đáy indicator, thẳng hàng phải và giữ nguyên style" % canvas)
	check(absf(counter.anchor_left - 0.5) <= 0.001 and absf(counter.anchor_right - 0.5) <= 0.001
		and absf(counter.offset_top - text_margin) <= tol
		and counter.get_theme_font_size("font_size") == maxi(1, roundi(0.0185 * h))
		and counter.get_theme_color("font_color").is_equal_approx(Color(1, 0.94, 0.8, 1))
		and counter.get_theme_constant("outline_size") == 0
		and counter.get_theme_stylebox("normal") is StyleBoxFlat,
		"canvas %s: Counter giữ neo 0.5, lề trên 0.0185×h, thẻ tối bo tròn chữ kem (12/2026)" % canvas)
	# 12/2026: thông báo là dải tối viền vàng mờ hai đầu, chữ kem, phía trên giữa (neo 0.165, dưới cụm HUD)
	check(absf(banner.anchor_top - 0.165) <= 0.001 and absf(banner.anchor_bottom - 0.165) <= 0.001
		and absf(banner.anchor_left - 0.5) <= 0.001 and absf(banner.anchor_right - 0.5) <= 0.001
		and banner.get_theme_font_size("font_size") == maxi(1, roundi(0.0293 * h))
		and banner.get_theme_color("font_color").is_equal_approx(Color(1, 0.95, 0.82, 1))
		and banner.get_theme_constant("outline_size") == 0
		and banner.get_theme_stylebox("normal") is StyleBoxTexture,
		"canvas %s: MessageBanner neo 0.165 giữa trên + dải tối chữ kem" % canvas)
	check(absf(hint.anchor_top - 0.82) <= 0.001 and absf(hint.anchor_bottom - 0.82) <= 0.001
		and hint.get_theme_font_size("font_size") == maxi(1, roundi(0.0185 * h))
		and hint.get_theme_color("font_color").is_equal_approx(Color(0.85, 1, 0.8, 1))
		and hint.get_theme_color("font_outline_color").is_equal_approx(Color(0, 0, 0, 0.85))
		and hint.get_theme_constant("outline_size") == 6,
		"canvas %s: Hint giữ neo 0.82 và giữ nguyên style" % canvas)

	hud.call("hide_hint", "Nhấn T để tương tác")
	hud.call("set_boss_active", false)


## ── [3] check 3 + 4: cụm thanh giấu sau avatar + giật cấp (ADR 0007 / ADR 0004) ─
func _section_cluster_harmony_overflow() -> void:
	var packed := _checked_load(CLUSTER_SCENE)
	if packed == null:
		_report_and_quit()
		return

	print("    [3a] 648p: GaugeColumn vẽ sau Avatar tại (48, 27), ba thanh giật cấp 318x20 / 298x16 / 278x16, spacing 3")
	var cluster := packed.instantiate() as Control
	root.add_child(cluster)
	cluster.call("apply_viewport_height", 648.0)
	await frames(2)
	var avatar := cluster.get_node("Avatar") as Control
	var column := cluster.get_node("GaugeColumn") as VBoxContainer
	var health := cluster.get("health_bar") as Control
	var ultimate := cluster.get("ultimate_meter") as Control
	var weapon_gauge := cluster.get("weapon_gauge") as Control
	check(column.get_index() < avatar.get_index(),
		"GaugeColumn nằm trước Avatar trong cây để vẽ phía sau")
	check(absf(column.position.x - 48.0) <= 0.5 and absf(column.position.y - 27.0) <= 0.5,
		"cột bắt đầu ở tâm ngang avatar (48, 27) (thực tế %s)" % column.position)
	check(column.get_theme_constant("separation") == 0 and absf((column.get_node("UltimateGap") as Control).custom_minimum_size.y - 3.0) <= 0.5, "spacing giải ở 648p: HP–Nộ 0, Nộ–Nội tại 3")
	check(absf(health.size.x - 318.0) <= 0.5 and absf(health.size.y - 20.0) <= 0.5
		and absf(ultimate.size.x - 318.0) <= 0.5 and absf(ultimate.size.y - 6.0) <= 0.5
		and absf(weapon_gauge.size.x - 278.0) <= 0.5 and absf(weapon_gauge.size.y - 16.0) <= 0.5,
		"ba thanh thực đo 318x20 / vạch Nộ 318x6 / 278x16 (%s / %s / %s)"
			% [health.size, ultimate.size, weapon_gauge.size])
	check(absf(cluster.size.x - 366.0) <= 0.5 and absf(cluster.size.y - 96.0) <= 0.5,
		"cụm 366x96 ở 648p (thực tế %s)" % cluster.size)
	cluster.free()

	print("    [3b] avatar nhỏ ở 1080p: giữ neo giấu ở tâm avatar, giữ bước giật cấp, cụm mở chiều cao theo cột")
	var overflow := packed.instantiate() as Control
	overflow.set("avatar_diameter_ratio", 0.0556)
	root.add_child(overflow)
	overflow.call("apply_viewport_height", 1080.0)
	await frames(2)
	var avatar2 := overflow.get_node("Avatar") as Control
	var column2 := overflow.get_node("GaugeColumn") as VBoxContainer
	var h2 := overflow.get("health_bar") as Control
	var u2 := overflow.get("ultimate_meter") as Control
	var w2 := overflow.get("weapon_gauge") as Control
	check(column2.get_theme_constant("separation") == 0 and absf((column2.get_node("UltimateGap") as Control).custom_minimum_size.y - 5.0) <= 0.5, "1080p: HP–Nộ 0, khe Nộ–Nội tại 5")
	check(absf(column2.position.x - avatar2.size.x * 0.5) <= 0.5,
		"cột vẫn giấu tại tâm ngang avatar (x=%.2f)" % column2.position.x)
	check(is_equal_approx(h2.size.x, u2.size.x) and u2.size.x > w2.size.x,
		"vạch Nộ dài bằng HP, thanh Nội tại ngắn hơn khi avatar thu nhỏ")
	check(absf(overflow.size.y - (column2.position.y + column2.size.y)) <= 1.0
		and overflow.size.y > avatar2.size.y,
		"cụm cao theo đáy cột (%.2f > avatar %.2f)" % [overflow.size.y, avatar2.size.y])
	overflow.free()


## ── [4] check 7 + 8: gauge vũ khí + active weapon + hình học bar ───────────────
func _section_weapon_gauge_bar() -> void:
	await _set_canvas(1152, 1080)
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var slots := bar.get_node("Slots") as VBoxContainer
	var weapon_gauge := cluster.get("weapon_gauge") as Control
	var fill := weapon_gauge.get_node("Fill") as ColorRect
	var slot_nodes: Array[Control] = []
	for i in 4:
		slot_nodes.append(slots.get_child(i) as Control)

	print("    [4a] check 7: gauge 2/3 + màu theo weapon_colors[1]")
	hud.call("set_weapon_resource", 2.0, 3.0)
	check(weapon_gauge.get("value") == 2.0 and weapon_gauge.get("max_value") == 3.0,
		"set_weapon_resource(2,3) → gauge 2/3")
	check(absf(fill.size.x - gauge_expected_fill(weapon_gauge, 2.0 / 3.0)) <= 1.0,
		"fill chiếm 2/3 phần lộ (thực tế %.2f)" % fill.size.x)
	check((weapon_gauge.get_node("Value") as Label).text == "2 / 3", "readout '2 / 3'")
	var colors: Array = hud.get("weapon_colors")
	hud.call("set_active_weapon", 1)
	check(_is_slot_active(slot_nodes[1]) and not _is_slot_active(slot_nodes[0])
		and not _is_slot_active(slot_nodes[2]) and not _is_slot_active(slot_nodes[3]),
		"set_active_weapon(1): chỉ slot 1 (Fan) sáng")
	check(fill.color.is_equal_approx(colors[1]), "gauge fill = weapon_colors[1] (#81C784)")
	hud.call("set_active_weapon", -1)
	var any_active := false
	for slot in slot_nodes:
		if _is_slot_active(slot):
			any_active = true
	check(not any_active, "set_active_weapon(-1): không slot nào sáng")
	check(fill.color.is_equal_approx(colors[1]), "set_active_weapon(-1): fill GIỮ nguyên màu")

	print("    [4b] check 8 canvas 1080: hình học + nhãn + icon SVG #E8EDF3 + nền tối viền active khác normal")
	var names := ["Sword", "Fan", "Gun", "Hammer"]
	var icon_paths := [
		"res://assets/ui/icon-sword.svg",
		"res://assets/ui/icon-fan.svg",
		"res://assets/ui/icon-gun.svg",
		"res://assets/ui/icon-hammer.svg",
	]
	var labels_ok := true
	var icons_ok := true
	for i in 4:
		var lbl := slot_nodes[i].get_node("Name") as Label
		var icn := slot_nodes[i].get_node("Icon") as TextureRect
		var tex: Texture2D = slot_nodes[i].get("icon")
		if lbl.text != names[i] or not lbl.get_theme_color("font_color").is_equal_approx(Color("#E8EDF3")):
			labels_ok = false
		if tex == null or tex.resource_path != icon_paths[i] or not icn.visible or lbl.visible:
			icons_ok = false
	check(labels_ok, "nhãn bốn slot Sword/Fan/Gun/Hammer màu #E8EDF3")
	check(icons_ok, "bốn slot gắn đúng icon-sword/fan/gun/hammer.svg và ẩn Name")
	var svg_light_ok := true
	for icon_path in icon_paths:
		var svg_text := FileAccess.get_file_as_string(icon_path)
		if svg_text == "" or not svg_text.contains("#E8EDF3") or svg_text.to_upper().contains("#0F2544"):
			svg_light_ok = false
	var gun_svg_text := FileAccess.get_file_as_string("res://assets/ui/icon-gun.svg")
	if not gun_svg_text.contains("fill=\"#E8EDF3\"") or not gun_svg_text.contains("stroke=\"#E8EDF3\""):
		svg_light_ok = false
	check(svg_light_ok, "bốn SVG icon dùng màu sáng #E8EDF3 (gồm cả nét cò súng, không còn #0F2544)")
	check(absf(slot_nodes[0].custom_minimum_size.x - 0.074074 * 1080.0) <= 1.0,
		"canvas 1080: slot ≈ %.1f" % [0.074074 * 1080.0])
	check(slots.get_theme_constant("separation") == roundi(0.012346 * 1080.0), "canvas 1080: spacing 13")
	check(absf(bar.position.x - 0.038580 * 1080.0) <= 1.0, "canvas 1080: margin trái ≈ 41.7")
	var bar_mid := bar.position.y + bar.size.y / 2.0
	var expected_mid_1080 := 540.0 + (-0.046296) * 1080.0
	check(absf(bar_mid - expected_mid_1080) <= 1.0,
		"canvas 1080: bar căn giữa dọc + offset_y (mid %.2f vs %.2f)" % [bar_mid, expected_mid_1080])
	var normal_style := slot_nodes[0].get_theme_stylebox("panel") as StyleBoxFlat
	var active_style := slot_nodes[0].get("active_style") as StyleBoxFlat
	check(normal_style != null and active_style != null and normal_style != active_style
		and normal_style.bg_color.is_equal_approx(Color(0, 0, 0, 0.28))
		and normal_style.border_color.is_equal_approx(Color(1, 1, 1, 0.14))
		and normal_style.border_width_left == 1 and normal_style.border_width_top == 1
		and normal_style.border_width_right == 1 and normal_style.border_width_bottom == 1
		and active_style.bg_color.is_equal_approx(Color(0, 0, 0, 0.42))
		and active_style.border_color.is_equal_approx(Color(1, 1, 1, 0.9))
		and active_style.border_width_left == 2 and active_style.border_width_top == 2
		and active_style.border_width_right == 2 and active_style.border_width_bottom == 2,
		"style đen mờ: normal đen 28%% / viền 1px vs active đen 42%% / viền trắng 2px")

	print("    [4c] check 8 canvas 648: slot 48, spacing 8, margin 25, y 186..402, font 8, offset dịch bar")
	await _set_canvas(1152, 648)
	check(absf(slot_nodes[0].custom_minimum_size.x - 48.0) <= 0.6,
		"canvas 648: slot ≈ 48.0 (thực tế %.2f)" % slot_nodes[0].custom_minimum_size.x)
	check(slots.get_theme_constant("separation") == 8, "canvas 648: spacing làm tròn 8")
	check(absf(bar.position.x - 25.0) <= 1.0, "canvas 648: margin trái ≈ 25")
	check(absf(bar.position.y - 186.0) <= 1.0 and absf(bar.position.y + bar.size.y - 402.0) <= 1.0,
		"canvas 648: bar y = 186..402 (thực tế %.2f..%.2f)" % [bar.position.y, bar.position.y + bar.size.y])
	bar_mid = bar.position.y + bar.size.y / 2.0
	check(absf(bar_mid - 294.0) <= 1.0, "canvas 648: bar mid %.2f vs 294" % bar_mid)
	var name_label := slot_nodes[0].get_node("Name") as Label
	check(name_label.get_theme_font_size("font_size") == maxi(1, roundi(48.0 * 11.0 / 64.0)),
		"canvas 648: font slot = roundi(48 × 11/64) = 8")
	var saved_oy: float = bar.get("offset_y_ratio")
	bar.set("offset_x_ratio", 0.02)
	bar.set("offset_y_ratio", 0.05)
	hud.call("refresh_layout")
	check(absf(bar.position.x - (25.0 + 0.02 * 648.0)) <= 1.0,
		"offset_x_ratio 0.02 → bar dịch phải (thực tế %.2f)" % bar.position.x)
	var expected_mid := 324.0 + 0.05 * 648.0
	bar_mid = bar.position.y + bar.size.y / 2.0
	check(absf(bar_mid - expected_mid) <= 1.0,
		"offset_y_ratio 0.05 → mid ≈ %.1f (thực tế %.2f)" % [expected_mid, bar_mid])
	bar.set("offset_x_ratio", 0.0)
	bar.set("offset_y_ratio", saved_oy)
	hud.call("refresh_layout")

	hud.free()
	await _set_canvas(1152, 648)


## ── [5] check 9: ngày-đêm ──────────────────────────────────────────────────────
func _section_day_night() -> void:
	await _set_canvas(1152, 1080)
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster") as Control
	var indicator := hud.get_node("DayNightIndicator") as Control
	var clip := indicator.get_node("ApertureClip") as Panel
	var circle := indicator.get_node("ApertureClip/Circle") as Panel
	var dial_pivot := indicator.get_node("ApertureClip/DialPivot") as Control
	var caption := indicator.get_node("ApertureClip/Caption") as Label

	check(indicator.visible, "indicator LUÔN hiện (mặc định, zone-agnostic)")
	check(hud.get("day_night_diameter_ratio") == cluster.get("avatar_diameter_ratio"),
		"day_night_diameter_ratio mặc định == avatar_diameter_ratio (cả hai 0.148148)")
	var avatar := cluster.get_node("Avatar") as Control
	check(absf(indicator.size.x - avatar.size.x) <= 0.5,
		"đường kính đo được bằng avatar (%.2f vs %.2f)" % [indicator.size.x, avatar.size.x])
	check(clip.clip_children == CanvasItem.CLIP_CHILDREN_ONLY,
		"DayNightIndicator cắt vòng tròn theo lỗ mở CLIP_CHILDREN_ONLY")
	check(dial_pivot.visible and absf(dial_pivot.rotation_degrees) <= 0.01 and not circle.visible,
		"khởi tạo có texture: DialPivot snap 0 deg, ẩn đĩa màu dự phòng")

	hud.call("set_day_phase", false)
	await frames(25)
	check(absf(dial_pivot.rotation_degrees + 180.0) <= 0.5,
		"set_day_phase(false) → DialPivot xoay ngược chiều kim đồng hồ tới -180 deg (thực tế %.2f)"
			% dial_pivot.rotation_degrees)
	var style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null and style.bg_color.is_equal_approx(Color("#1A2B4C")), "set_day_phase(false) → fallback #1A2B4C")
	hud.call("set_day_phase", true)
	await frames(25)
	check(absf(dial_pivot.rotation_degrees) <= 0.5,
		"set_day_phase(true) → DialPivot xoay tiếp về 0 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)
	style = circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null and style.bg_color.is_equal_approx(Color("#F5A623")), "set_day_phase(true) → fallback #F5A623")

	# Xóa texture → rơi ngay về đĩa màu dự phòng, không tween.
	hud.set("day_texture", null)
	hud.set("night_texture", null)
	hud.call("set_day_phase", false)
	check(circle.visible and not dial_pivot.visible, "xóa texture → Circle hiện, DialPivot ẩn")
	check(not caption.visible, "không caption hiện (indicator caption rỗng)")
	var margin := 0.038580 * 1080.0
	var diameter := 0.148148 * 1080.0
	check(absf(indicator.position.x - (1152.0 - margin - diameter)) <= 1.0
		and absf(indicator.position.y - margin) <= 1.0,
		"indicator top-right margin ≈ %.1f (thực tế %s)" % [margin, indicator.position])
	hud.free()
	await _set_canvas(1152, 648)


## ── [6] check 10: boss bar (chuỗi hoạt ảnh đầy đủ → tham chiếu header) ─────────
func _section_boss_bar() -> void:
	await _set_canvas(1152, 1080)
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var boss := hud.get_node("BossBar") as Control
	var gauge := boss.get_node("Gauge") as Control
	var frame := boss.get_node_or_null("Frame") as TextureRect
	var title_lbl := boss.get_node_or_null("%Title") as Label
	var pips_box := boss.get_node_or_null("%StagePips") as HBoxContainer
	check(not boss.visible, "boss ẨN mặc định")
	check(title_lbl != null and not title_lbl.visible, "boss %Title ẩn mặc định")
	check(pips_box != null and not pips_box.visible, "boss %StagePips ẩn mặc định")
	hud.call("set_boss_active", true)
	check(boss.visible, "set_boss_active(true) → hiện")
	var margin := 0.024691 * 1080.0
	var expected_boss := _boss_expected_size(1152.0, 1080.0)
	var bw := expected_boss.x
	var bh := expected_boss.y
	check(absf(boss.position.x - (1152.0 - bw) * 0.5) <= 1.0
		and absf(boss.position.y - (1080.0 - margin - bh)) <= 1.0,
		"boss bottom-center margin ≈ %.1f (thực tế %s)" % [margin, boss.position])
	check(frame != null and frame.get_index() > gauge.get_index() and frame.texture != null,
		"boss Frame nằm phía trên Gauge với texture hợp lệ")
	check(absf(gauge.position.x - bw * (92.0 / 1760.0)) <= 1.0
		and absf(gauge.position.y - bh * (64.0 / 136.0)) <= 1.0
		and absf(gauge.size.x - bw * (1576.0 / 1760.0)) <= 1.0
		and absf(gauge.size.y - bh * (60.0 / 136.0)) <= 1.0,
		"boss gauge nằm đúng khẩu độ khung ở 1152x1080 (pos %s, size %s)" % [gauge.position, gauge.size])
	if hud.has_method("set_boss_title"):
		hud.call("set_boss_title", "PHARAOH KHAFRA")
		check(title_lbl != null and title_lbl.visible and title_lbl.text == "PHARAOH KHAFRA",
			"set_boss_title hiện nhãn trong thanh trên")
		hud.call("set_boss_title", "")
		check(title_lbl != null and not title_lbl.visible, "set_boss_title(\"\") ẩn lại nhãn")
	else:
		check(false, "GameHud có set_boss_title")
	if hud.has_method("set_boss_stages"):
		hud.call("set_boss_stages", 1, 2)
		check(pips_box != null and pips_box.visible, "set_boss_stages(1, 2) → hiện StagePips")
		hud.call("set_boss_stages", 0, 0)
		check(pips_box != null and not pips_box.visible, "set_boss_stages(0, 0) → ẩn StagePips")
	else:
		check(false, "GameHud có set_boss_stages")
	var fill := gauge.get_node("Fill") as ColorRect
	check(fill.color.is_equal_approx(Color("#EB3434")), "boss fill màu tham chiếu #EB3434")
	hud.call("set_boss_shield", true)
	check(fill.color.is_equal_approx(Color(0.55, 0.6, 0.65)), "set_boss_shield(true) → màu khiên xám")
	hud.call("set_boss_shield", false)
	check(fill.color.is_equal_approx(Color("#EB3434")), "set_boss_shield(false) → khôi phục #EB3434")
	var cluster := hud.get_node("PlayerCluster") as Control
	var health := cluster.get("health_bar") as Control
	check(absf(health.custom_minimum_size.x - 0.490741 * 1080.0) <= 1.0,
		"cluster gauge ≈ 530 ở 1080p độc lập với boss")
	hud.call("set_boss_health", 70.0, 100.0)
	check(gauge.get("value") == 70.0, "set_boss_health(70,100) → gauge 70")
	check((gauge.get_node("Value") as Label).text == "70 / 100", "readout '70 / 100'")
	hud.call("set_boss_active", false)
	check(not boss.visible, "set_boss_active(false) → ẩn")
	hud.free()
	await _set_canvas(1152, 648)


## ── [7] check 11: hợp đồng (stub RefCounted khai báo signal chuẩn) ─────────────
func _section_contract() -> void:
	var contract_script: Script = load(CONTRACT_GD)
	check(contract_script != null, "load được " + CONTRACT_GD)
	if contract_script == null:
		_report_and_quit()
		return
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster") as Control
	var health := cluster.get("health_bar") as Control
	var boss := hud.get_node("BossBar") as Control
	var circle_of := func() -> StyleBoxFlat:
		return (hud.get_node("DayNightIndicator/ApertureClip/Circle") as Panel).get_theme_stylebox("panel") as StyleBoxFlat

	# [7a] Stub đủ 7 signal: bind trả 7 và đẩy được hiển thị.
	var full := FullSource.new()
	var count: int = contract_script.call("bind", hud, full)
	check(count == 7, "stub đủ 7 signal → bind trả 7 (thực tế %d)" % count)
	full.player_health_changed.emit(70.0, 100.0)
	check(health.get("value") == 70.0, "signal đẩy → health gauge 70")
	full.day_phase_changed.emit(false)
	var style := circle_of.call() as StyleBoxFlat
	check(style != null and style.bg_color.is_equal_approx(Color("#1A2B4C")), "day_phase_changed(false) → màu đêm")
	full.boss_active_changed.emit(true)
	full.boss_health_changed.emit(80.0, 100.0)
	check(boss.visible and (boss.get_node("Gauge") as Control).get("value") == 80.0,
		"boss_active + boss_health signals đẩy tới display (hiện + gauge 80)")

	# [7b] Idempotent: nối lại cùng nguồn không nhân đôi.
	count = contract_script.call("bind", hud, full)
	check(count == 0, "bind LẠI cùng nguồn → trả 0 (idempotent)")

	# [7c] Stub con: chỉ bind phần khai báo.
	var subset := SubsetSource.new()
	count = contract_script.call("bind", hud, subset)
	check(count == 2, "stub 2 signal → bind trả 2 (thực tế %d)" % count)
	subset.player_health_changed.emit(55.0, 100.0)
	check(health.get("value") == 55.0, "subset signal vẫn đẩy được (55)")

	# [7d] Sai arity: bỏ qua im lặng, không lỗi; signal đúng trong cùng stub vẫn nối.
	var wrong := WrongAritySource.new()
	count = contract_script.call("bind", hud, wrong)
	check(count == 1, "stub sai arity (3 tham số) + 1 đúng → bind trả 1 (thực tế %d)" % count)
	wrong.player_health_changed.emit(50.0, 100.0, 999)
	check(health.get("value") == 55.0, "signal sai arity KHÔNG nối (giữ 55)")
	wrong.day_phase_changed.emit(true)
	style = circle_of.call() as StyleBoxFlat
	check(style != null and style.bg_color.is_equal_approx(Color("#F5A623")),
		"signal đúng arity trong stub sai vẫn nối (#F5A623)")

	# [7e] bind_event_source ủy quyền cho HudContract.bind.
	var src2 := FullSource.new()
	hud.call("bind_event_source", src2)
	src2.player_health_changed.emit(65.0, 100.0)
	check(health.get("value") == 65.0, "bind_event_source ủy quyền → signal đẩy tới setter (65)")

	hud.free()
	await _set_canvas(1152, 648)


## ── [8] check 12: quét passivity ───────────────────────────────────────────────
## ui/hud/hud_host.gd là file host-side (giao T5) — MIỄN theo plan: không nằm trong danh sách
## quét, có tồn tại hay chưa cũng bỏ qua im lặng (đơn vị game được phép nhắc gameplay token).
## Quy tắc connect theo đúng phạm vi của plan (quyết định #8: "root and composition widgets"):
## bảy script trình bày chỉ được resized.connect; hud_contract.gd là helper đăng ký nguồn
## (ADR 0002 chỉ định connect trong bind()) nên connect của nó phải là
## inbound source.connect(...) nối signal nguồn vào setter HUD, không hình dạng khác.
## game_hud.gd nối layout_changed của ba composite (ADR 0004 Rule 1 đã sửa để
## cho phép đúng một output bố cục không payload này) — vẫn không nối signal gameplay/nút.
## Dòng comment không phải code — bỏ qua khi xét connect (token cấm vẫn quét cả comment).
func _section_passivity() -> void:
	var token_ok := true
	for path in COMPONENT_SCRIPTS:
		var text := FileAccess.get_file_as_string(path)
		if text == "":
			token_ok = false
			print("    - %s không đọc được" % path)
			continue
		for token in FORBIDDEN_TOKENS:
			if text.contains(token):
				token_ok = false
				print("    - token cấm '%s' trong %s" % [token, path])
		var is_contract := path == CONTRACT_GD
		var is_hud_root := path == "res://ui/hud/game_hud.gd"
		for raw_line in text.split("\n"):
			var line := raw_line.strip_edges()
			if line.begins_with("#") or not line.contains("connect("):
				continue
			var ok_line := line.contains("source.connect(") if is_contract else line.contains("resized.connect")
			if is_hud_root and line.contains("layout_changed.connect("):
				ok_line = true # output bố cục duy nhất được phép (ADR 0004 Rule 1)
			if not ok_line:
				token_ok = false
				print("    - connect sai hình dạng: %s :: '%s'" % [path, line])
	check(token_ok, "%d script thành phần: sạch %d token cấm; connect: script trình bày chỉ resized.connect + layout_changed.connect của game_hud, contract chỉ source.connect"
		% [COMPONENT_SCRIPTS.size(), FORBIDDEN_TOKENS.size()])

	var connection_ok := true
	for path in COMPONENT_SCENES:
		var text := FileAccess.get_file_as_string(path)
		if text == "" or text.contains("[connection]"):
			connection_ok = false
			print("    - %s chứa [connection] hoặc không đọc được" % path)
	check(connection_ok, "%d scene HUD: không có [connection]" % COMPONENT_SCENES.size())

	# mouse_filter walk trên game_hud vừa instantiate (instance sạch, không dùng lại).
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var mf_bad: Array[String] = []
	var stack: Array[Node] = [hud]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Control and node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			mf_bad.append(str(node.get_path()))
		for child in node.get_children():
			stack.append(child)
	check(mf_bad.is_empty(), "mọi Control trong game_hud đều mouse_filter = IGNORE (vi phạm: %s)" % [mf_bad])
	hud.free()


## ── [9] check 14: unique names + scene_file_path + host scene (T5) ─────────────
func _section_hygiene_host_scene() -> void:
	var packed := _checked_load(HUD_SCENE)
	if packed == null:
		_report_and_quit()
		return
	var hud := await _make_hud(packed)
	if hud == null:
		_report_and_quit()
		return
	var cluster := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var boss := hud.get_node("BossBar") as Control

	var unique_ok := true
	for unique_path in ["%PlayerCluster", "%WeaponBar", "%DayNightIndicator", "%BossBar",
			"%Counter", "%MessageBanner", "%Hint"]:
		if hud.get_node_or_null(unique_path) == null:
			unique_ok = false
			print("    - game_hud: %s không resolve" % unique_path)
	if hud.get_node_or_null("%KeyFooter") != null:
		unique_ok = false
		print("    - game_hud: %KeyFooter vẫn tồn tại")
	for unique_path in ["%Avatar", "%GaugeColumn", "%HealthBar", "%UltimateMeter", "%WeaponGauge"]:
		if cluster.get_node_or_null(unique_path) == null:
			unique_ok = false
			print("    - cluster: %s không resolve" % unique_path)
	if bar.get_node_or_null("%Slots") == null:
		unique_ok = false
		print("    - weapon bar: %Slots không resolve")
	for unique_path in ["%Gauge", "%Title", "%StagePips"]:
		if boss.get_node_or_null(unique_path) == null:
			unique_ok = false
			print("    - boss: %s không resolve" % unique_path)
	check(unique_ok, "unique names resolve từ scene root của từng scene (%PlayerCluster … %Hint, %Gauge/%Title/%StagePips) và %KeyFooter đã gỡ")

	# MessageBanner mang script riêng (passive); KeyFooter đã gỡ.
	var banner_hygiene := hud.get_node_or_null("%MessageBanner") as Label
	var banner_script: Script = banner_hygiene.get_script() if banner_hygiene != null else null
	check(banner_script != null and String(banner_script.resource_path).ends_with("message_banner.gd"),
		"MessageBanner mang script message_banner.gd")
	check(hud.get_node_or_null("%KeyFooter") == null, "KeyFooter đã gỡ bỏ khỏi game_hud")

	var instance_ok := true
	if (cluster.get_node("%Avatar") as Control).scene_file_path != FRAME_SCENE:
		instance_ok = false
	for prop in ["health_bar", "ultimate_meter", "weapon_gauge"]:
		if (cluster.get(prop) as Control).scene_file_path != GAUGE_SCENE:
			instance_ok = false
	for i in 4:
		if (bar.get_node("%Slots").get_child(i) as Control).scene_file_path != SLOT_SCENE:
			instance_ok = false
	if (boss.get_node("%Gauge") as Control).scene_file_path != GAUGE_SCENE:
		instance_ok = false
	check(instance_ok, "mọi instance root giữ đúng scene thành phần (không editable-children override)")

	hud.free()

	# Host scene (T5) đã đổ: validate cấu trúc bắt buộc — Foxy3D + TrainingDummy + GameHud dưới
	# CanvasLayer + HudHost. Phần drive signal thật qua host chạy ở [10] (Seam D).
	var host_packed: PackedScene = load(HOST_TEST_SCENE)
	check(host_packed != null, "load được " + HOST_TEST_SCENE)
	if host_packed == null:
		return
	var host_scene := host_packed.instantiate() as Node
	root.add_child(host_scene)
	await frames(2)
	var canvas_layer := _find_node(host_scene, func(n: Node) -> bool: return n is CanvasLayer)
	check(canvas_layer != null, "host scene: có CanvasLayer")
	var hud_in_layer := _find_node(host_scene, func(n: Node) -> bool: return n.scene_file_path == HUD_SCENE)
	check(hud_in_layer != null and hud_in_layer.get_parent() is CanvasLayer,
		"host scene: GameHud nằm dưới CanvasLayer")
	check(_find_node(host_scene, func(n: Node) -> bool: return _script_ends(n, "foxy_3d.gd")) != null,
		"host scene: có Foxy3D")
	check(_find_node(host_scene, func(n: Node) -> bool: return _script_ends(n, "training_dummy.gd")) != null,
		"host scene: có TrainingDummy")
	check(_find_node(host_scene, func(n: Node) -> bool: return _script_ends(n, "hud_host.gd")) != null,
		"host scene: có HudHost (script hud_host.gd)")
	host_scene.free()


## Tìm node đầu tiên thỏa predicate (DFS, tính cả node gốc); null khi không có.
func _find_node(from: Node, predicate: Callable) -> Node:
	var stack: Array[Node] = [from]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if predicate.call(node):
			return node
		for child in node.get_children():
			stack.append(child)
	return null


func _script_ends(node: Node, suffix: String) -> bool:
	var script: Script = node.get_script()
	return script != null and String(script.resource_path).ends_with(suffix)


## ── [10] T5 — Seam D: đường nối host headless qua nguồn thật ───────────────────
## Giao T5: wiring host được kiểm chứng headless, không chỉ nhìn mắt F6. Duck-typed suốt phần
## này: hud_host.gd nạp bằng load() + new() + set() hai export — KHÔNG tham chiếu class_name
## HudHost (suite không thêm class_name mới → không phụ thuộc class cache / --import).
## Compose thật: foxy_3d.tscn + game_hud.tscn + host; mọi giá trị đi qua signal THẬT của
## Health.changed / DayNight.time_changed / WeaponHolder.weapon_changed (không stub).
func _section_host_wiring() -> void:
	await _set_canvas(1152, 648)
	var host_script: Script = load(HOST_GD)
	var foxy_packed := _checked_load(FOXY_SCENE)
	var hud_packed := _checked_load(HUD_SCENE)
	if host_script == null or foxy_packed == null or hud_packed == null:
		_report_and_quit()
		return

	var hud := hud_packed.instantiate() as Control
	var foxy := foxy_packed.instantiate() as Node3D
	var host: Node = host_script.new()
	host.set("hud", hud)
	host.set("player", foxy)
	# Cùng một khung, không await xen vào: add foxy (Health._ready xếp phát `changed` ĐẦU TIÊN
	# vào hàng đợi deferred) → add host → bind(). Hàng đợi xả sau khi bind nối xong → HUD nhận
	# giá trị khởi tạo qua host (kiểm chứng probe C1–C2).
	root.add_child(hud)
	root.add_child(foxy)
	root.add_child(host)
	host.call("bind")
	await frames(5)

	var cluster := hud.get_node("PlayerCluster") as Control
	var health_gauge := cluster.get("health_bar") as Control
	var ultimate_gauge := cluster.get("ultimate_meter") as Control
	var weapon_gauge := cluster.get("weapon_gauge") as Control
	var boss := hud.get_node("BossBar") as Control
	var health_node := foxy.get_node("Health")

	print("    [10a] phát `changed` đầu tiên (trễ 1 khung) tới HUD qua host")
	var hp := float(health_node.get("hp"))
	var max_hp := float(health_node.get("max_hp"))
	check(health_gauge.get("value") == hp and health_gauge.get("max_value") == max_hp,
		"gauge máu = HP thật của Foxy3D qua phát trễ (%s/%s, thực tế %s/%s)"
			% [hp, max_hp, health_gauge.get("value"), health_gauge.get("max_value")])
	check((health_gauge.get_node("Value") as Label).text == "%d / %d" % [int(hp), int(max_hp)],
		"readout gauge máu = '%d / %d' (thực tế '%s')"
			% [int(hp), int(max_hp), (health_gauge.get_node("Value") as Label).text])

	print("    [10b] host để boss và ultimate NGUYÊN (chưa có nguồn); weapon gauge = Nội Tại qua passive_changed")
	check(not boss.visible, "sau bind: boss bar vẫn ẨN (host không nối boss)")
	check(ultimate_gauge.get("value") == 0.0 and ultimate_gauge.get("max_value") == 100.0,
		"sau bind: ultimate giữ nguyên preview 0/100 (chưa có nguồn ultimate)")
	check(weapon_gauge.get("value") == 0.0 and weapon_gauge.get("max_value") == 20.0,
		"sau bind: weapon gauge = passive khởi tạo 0/20 (host nối passive_changed)")

	print("    [10c] weapon_changed thật → ô sáng + màu gauge theo weapon_colors")
	var bar := hud.get_node("WeaponBar") as Control
	var slots := bar.get_node("%Slots") as Container
	var slot_nodes: Array[Control] = []
	for i in 4:
		slot_nodes.append(slots.get_child(i) as Control)
	var colors: Array = hud.get("weapon_colors")
	var fill := weapon_gauge.get_node("Fill") as ColorRect
	check(foxy.call("switch_weapon", &"Hammer"), "switch_weapon(&\"Hammer\") thành công (API Foxy3D)")
	await frames(2)
	check(_is_slot_active(slot_nodes[3]) and not _is_slot_active(slot_nodes[0])
		and not _is_slot_active(slot_nodes[1]) and not _is_slot_active(slot_nodes[2]),
		"weapon_changed(Hammer) → chỉ SlotHammer sáng")
	check(fill.color.is_equal_approx(colors[3]), "gauge fill = weapon_colors[3] (#BA68C8)")
	check(foxy.call("switch_weapon", &"Sword"), "switch_weapon(&\"Sword\") đổi về kiếm")
	await frames(2)
	check(_is_slot_active(slot_nodes[0]) and not _is_slot_active(slot_nodes[3]),
		"weapon_changed(Sword) → SlotSword sáng lại")
	check(fill.color.is_equal_approx(colors[0]) and (colors[0] as Color).is_equal_approx(Color("#58ACF0")),
		"gauge fill = weapon_colors[0] (#58ACF0)")

	print("    [10d] Health.damage thật → gauge theo sau qua host")
	health_node.call("damage", 1, (foxy.get("global_position") as Vector3) + Vector3(1.0, 0.0, 0.0))
	await frames(2)
	hp = float(health_node.get("hp"))
	check(health_gauge.get("value") == hp,
		"damage(1) → gauge máu = HP còn lại %s (thực tế %s)" % [hp, health_gauge.get("value")])
	check((health_gauge.get_node("Value") as Label).text == "%d / %d" % [int(hp), int(max_hp)],
		"readout cập nhật '%d / %d'" % [int(hp), int(max_hp)])

	print("    [10e] DayNight.set_night thật → host ĐẢO CỰC → indicator đổi màu & xoay dial")
	var dn := root.get_node("DayNight")
	var indicator_node := hud.get_node("DayNightIndicator") as Control
	var circle := indicator_node.get_node("ApertureClip/Circle") as Panel
	var dial_pivot := indicator_node.get_node("ApertureClip/DialPivot") as Control
	dn.call("set_night", true)
	await frames(75)  # warning_time 0.5s (~30 khung) + cooldown 0.2s (~12 khung) + tween 0.35s (~21 khung) + biên
	check(dn.get("is_night") == true, "DayNight.is_night == true sau set_night(true)")
	var night_style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(night_style != null and night_style.bg_color.is_equal_approx(Color("#1A2B4C")),
		"host đảo cực: is_night=true → set_day_phase(false) → #1A2B4C (thực tế %s)"
			% [night_style.bg_color if night_style != null else Color()])
	check(absf(dial_pivot.rotation_degrees + 180.0) <= 0.5,
		"host đảo cực: is_night=true → DialPivot dừng ở -180 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)
	dn.call("set_night", false)
	await frames(75)  # hoàn tác: trả autoload về NGÀY — trạng thái toàn cục dùng chung
	check(dn.get("is_night") == false, "DayNight.is_night == false — trạng thái ngày đã khôi phục")
	var day_style := circle.get_theme_stylebox("panel") as StyleBoxFlat
	check(day_style != null and day_style.bg_color.is_equal_approx(Color("#F5A623")),
		"host đảo cực: is_night=false → set_day_phase(true) → #F5A623 (thực tế %s)"
			% [day_style.bg_color if day_style != null else Color()])
	check(absf(dial_pivot.rotation_degrees) <= 0.5,
		"host đảo cực: is_night=false → DialPivot trở về 0 deg (thực tế %.2f)" % dial_pivot.rotation_degrees)

	check(not boss.visible, "boss vẫn ẩn tới cuối — không nguồn nào chạm boss")

	host.free()
	foxy.free()
	hud.free()


## ── [11] ADR 0008: chuyển tiếp export composite, ranh giới GameHud và không Editable Children ──
func _section_composite_export_forwarding() -> void:
	var editable_clean := true
	for path in COMPONENT_SCENES:
		var tscn := FileAccess.get_file_as_string(path)
		if tscn == "" or tscn.contains("editable = true") or tscn.contains("[editable path="):
			editable_clean = false
			print("    - phát hiện Editable Children trong %s" % path)
	check(editable_clean, "%d scene HUD không dùng Editable Children override" % COMPONENT_SCENES.size())

	var cluster_packed := _checked_load(CLUSTER_SCENE)
	var bar_packed := _checked_load(BAR_SCENE)
	var boss_packed := _checked_load(BOSS_SCENE)
	var hud_packed := _checked_load(HUD_SCENE)
	if not all_valid([cluster_packed, bar_packed, boss_packed, hud_packed]):
		return

	var cluster := cluster_packed.instantiate() as Control
	var bar := bar_packed.instantiate() as Control
	var boss := boss_packed.instantiate() as Control
	var hud := hud_packed.instantiate() as Control
	root.add_child(cluster)
	root.add_child(bar)
	root.add_child(boss)
	root.add_child(hud)
	await frames(2)

	var c_groups := _exported_groups(cluster)
	var c_ok: bool = (
		str(c_groups.get("avatar_caption", "")) == "Avatar"
		and str(c_groups.get("health_value", "")) == "HP Bar"
		and str(c_groups.get("ultimate_value", "")) == "Ultimate Meter"
		and str(c_groups.get("weapon_value", "")) == "Weapon Gauge"
	)
	check(c_ok, "PlayerStatusCluster phân nhóm Avatar / HP Bar / Ultimate Meter / Weapon Gauge")
	cluster.set("health_value", 75.0)
	check(((cluster.get("health_bar") as Control).get_node("Value") as Label).text == "75 / 100",
		"PlayerStatusCluster: sửa health_value live cập nhật HealthBar")

	var b_groups := _exported_groups(bar)
	var b_ok: bool = (
		str(b_groups.get("active_weapon_index", "")) == "Slots"
		and str(b_groups.get("sword_icon", "")) == "Slot Sword"
		and str(b_groups.get("fan_icon", "")) == "Slot Fan"
		and str(b_groups.get("gun_icon", "")) == "Slot Gun"
		and str(b_groups.get("hammer_icon", "")) == "Slot Hammer"
	)
	check(b_ok, "WeaponBar phân nhóm Slots và bốn Slot Sword/Fan/Gun/Hammer")
	bar.set("active_weapon_index", 2)
	check(_is_slot_active(bar.get_node("%Slots").get_child(2) as Control),
		"WeaponBar: sửa active_weapon_index live cập nhật slot sáng")

	var boss_groups := _exported_groups(boss)
	var boss_ok: bool = (
		str(boss_groups.get("value", "")) == "Gauge"
		and str(boss_groups.get("max_value", "")) == "Gauge"
		and str(boss_groups.get("shielded", "")) == "Boss State"
		and str(boss_groups.get("boss_title", "")) == "Boss State"
		and str(boss_groups.get("stage_count", "")) == "Boss State"
		and str(boss_groups.get("current_stage", "")) == "Boss State"
	)
	check(boss_ok, "BossStatusBar phân nhóm Gauge và Boss State")
	boss.set("value", 42.0)
	check((boss.get_node("%Gauge/Value") as Label).text == "42 / 100",
		"BossStatusBar: sửa value live cập nhật Gauge")

	var h_groups := _exported_groups(hud)
	var hud_clean := true
	for leaked_key: String in [
		"health_value", "ultimate_value", "weapon_value",
		"active_weapon_index", "sword_icon", "boss_title", "shielded", "value",
	]:
		if h_groups.has(leaked_key):
			hud_clean = false
			print("    - GameHud lộ export '%s'" % leaked_key)
	check(hud_clean, "GameHud không chuyển tiếp export của các composite con (ADR 0008)")

	cluster.free()
	bar.free()
	boss.free()
	hud.free()
