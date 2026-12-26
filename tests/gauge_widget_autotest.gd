extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động GaugeWidget (hợp đồng: ADR 0001 sizing theo tỷ lệ chiều cao viewport
## + ADR 0004 component sở hữu bố cục).
## Suite gọi kiểu duck-typed (`call` / `get` / `set`, không tham chiếu class_name) để chạy được
## cả lúc scene chưa tồn tại (bước đỏ TDD) — load scene không thành công là FAIL, exit != 0.
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless --fixed-fps 60 \
##        --path . --script res://tests/gauge_widget_autotest.gd
## Nhóm check: cấu trúc + export mặc định; kẹp giá trị + max 0 + no-op; chuỗi mất máu
## (grace nhấp nháy → rút → ẩn, đếm frame theo --fixed-fps 60, biên ±2); delay 0; tắt hoạt
## ảnh cắt ngay; đòn nối tiếp mở rộng + restart grace; hồi máu hủy; resize giữ tỉ lệ;
## viền/chữ suy ra từ chiều cao widget ở canvas 648 và 1080; highlight_full màu vàng.

const GAUGE_SCENE := "res://ui/components/gauge_widget.tscn"
const GEOM_EPS := 0.05
const GAUGE_SIZE := Vector2(300.0, 24.0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Harness: tắt content scale để canvas unit = pixel, rồi đặt size canvas chính xác.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	var packed: PackedScene = load(GAUGE_SCENE)
	check(packed != null, "load được " + GAUGE_SCENE)
	if packed == null:
		_report_and_quit()
		return

	print("[1] Cấu trúc scene + export mặc định")
	await _section_defaults(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[2] Kẹp giá trị + max <= 0 + no-op khi bằng giá trị")
	await _section_clamps(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[3] Chuỗi mất máu: grace nhấp nháy → rút → ẩn (fixed-fps 60)")
	await _section_damage_sequence(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[4] delay 0 → rút ngay")
	await _section_delay_zero(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[5] tắt hoạt ảnh → cắt ngay, không chỉ báo")
	await _section_disabled(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[6] đòn nối tiếp: chỉ báo giữ max(old, trước đó) + grace restart")
	await _section_repeated_hit(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[7] hồi máu hủy chỉ báo")
	await _section_heal_cancel(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[8] resize tính lại, giữ đúng tỉ lệ")
	await _section_resize(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[9] viền + cỡ chữ suy ra từ chiều cao widget (canvas 648 / 1080)")
	await _section_derived_metrics(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[10] highlight_full → vàng ['#FFD54F']")
	await _section_highlight_full(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[11] leading_inset + right_corner_radius: ánh xạ phần lộ, góc phải bo tròn, căn chữ")
	await _section_tucked_rounded(packed)
	if failures.size() > 0:
		_report_and_quit()
		return

	print("[12] light gradient trên Fill + viền chữ trắng")
	await _section_light_gradient(packed)

	_report_and_quit()


func _make_gauge(packed: PackedScene) -> Control:
	var gauge := packed.instantiate() as Control
	gauge.set("size", GAUGE_SIZE)
	root.add_child(gauge)
	await frames(2)
	return gauge


## inner = diện tích useful giữa hai viền suy ra (gauge 300x24 → border 2 → inner 296).
func _inner_width(gauge: Control) -> float:
	var track := gauge.get_node("Track") as Panel
	return gauge.size.x - 2.0 * float(track.get_theme_stylebox("panel").border_width_left)


func _alpha(gauge: Control) -> float:
	return (gauge.get_node("DamageFill") as ColorRect).modulate.a


func _span_checks(gauge: Control, what: String) -> void:
	# Chỉ báo trải đúng đoạn đã mất: trái = mt + value_frac×inner, phải = mt + damage_frac×inner.
	var fill := gauge.get_node("Fill") as ColorRect
	var dmg := gauge.get_node("DamageFill") as ColorRect
	var inner := _inner_width(gauge)
	check(absf(fill.position.x - 2.0) <= GEOM_EPS, what + ": Fill bám mép viền trái (x=%.2f)" % fill.position.x)
	check(absf(fill.size.x - 0.7 * inner) <= GEOM_EPS, what + ": Fill chiếm 70%% inner (%.2f)" % fill.size.x)
	check(absf(dmg.position.x - (2.0 + 0.7 * inner)) <= GEOM_EPS, what + ": DamageFill bắt đầu ở 70%% inner (x=%.2f)" % dmg.position.x)
	check(absf(dmg.size.x - 0.3 * inner) <= GEOM_EPS, what + ": DamageFill rộng 30%% inner (mất 70→100, gặp %.2f)" % dmg.size.x)


## ── [1] cấu trúc + export mặc định ─────────────────────────────────────────────
func _section_defaults(packed: PackedScene) -> void:
	var gauge := packed.instantiate() as Control
	root.add_child(gauge)
	await frames(2)

	var track := gauge.get_node_or_null("Track") as Panel
	var dmg := gauge.get_node_or_null("DamageFill") as ColorRect
	var fill := gauge.get_node_or_null("Fill") as ColorRect
	var label := gauge.get_node_or_null("Value") as Label
	check(all_valid([gauge, track, dmg, fill, label]),
		"tree Track(Panel) → DamageFill(ColorRect) → Fill(ColorRect) → Value(Label) đúng thứ tự")
	check(gauge.get_node("Track").get_index() == 0
		and gauge.get_node("DamageFill").get_index() == 1
		and gauge.get_node("Fill").get_index() == 2
		and gauge.get_node("Value").get_index() == 3,
		"thứ tự con: Track / DamageFill / Fill / Value (thứ tự vẽ)")
	check(gauge.mouse_filter == Control.MOUSE_FILTER_IGNORE, "root mouse_filter = IGNORE")
	var mf_ok := all_valid([track, dmg, fill, label]) and track.mouse_filter + dmg.mouse_filter + fill.mouse_filter + label.mouse_filter == 4 * Control.MOUSE_FILTER_IGNORE
	check(mf_ok, "Track/DamageFill/Fill/Value đều mouse_filter = IGNORE")

	print("    [1a] export theo bảng plan")
	check(gauge.get("fill_color").is_equal_approx(Color("#E53935")), "fill_color mặc định #E53935")
	check(gauge.get("text_color").is_equal_approx(Color.WHITE), "text_color mặc định trắng")
	check(gauge.get("border_color").is_equal_approx(Color.WHITE), "border_color mặc định trắng")
	check(gauge.get("background_color").is_equal_approx(Color.BLACK), "background_color mặc định đen")
	check(gauge.get("damage_indicator_color").is_equal_approx(Color("#8B0000")), "damage_indicator_color mặc định #8B0000")
	check(gauge.get("enable_damage_animation") == true, "enable_damage_animation mặc định bật")
	check(gauge.get("damage_animation_delay_ms") == 500, "damage_animation_delay_ms mặc định 500 ms")
	check(gauge.get("damage_drain_duration") == 0.5, "damage_drain_duration mặc định 0.5 s")
	check(gauge.get("value") == 100.0 and gauge.get("max_value") == 100.0, "value/max_value xem trước 100/100")
	check(gauge.get("show_value") == true, "show_value mặc định bật")
	check(gauge.get("highlight_full") == false, "highlight_full mặc định tắt")
	check(gauge.get("full_fill_color").is_equal_approx(Color("#FFD54F")), "full_fill_color mặc định #FFD54F")
	check(gauge.get("leading_inset") == 0.0, "leading_inset mặc định 0.0")
	check(gauge.get("right_corner_radius") == 0.0, "right_corner_radius mặc định 0.0")
	var overlay := gauge.get_node_or_null("BorderOverlay") as Panel
	check(overlay != null and overlay.get_index() == 4
		and overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE and not overlay.visible,
		"BorderOverlay ở index 4, mouse_filter = IGNORE, ẩn mặc định khi right_corner_radius == 0")
	var sheen := fill.get_node_or_null("FullSheen") as TextureRect
	var spark := gauge.get_node_or_null("FullSpark") as TextureRect
	check(sheen != null and not sheen.visible and sheen.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Fill/FullSheen dựng sẵn trong scene, ẩn mặc định, IGNORE")
	check(spark != null and spark.get_index() == 5 and not spark.visible
		and spark.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and spark.texture != null and spark.texture.resource_path == "res://assets/ui/icon-gauge-spark.svg",
		"FullSpark dựng sẵn ở index 5 dùng icon-gauge-spark.svg, ẩn mặc định, IGNORE")
	var gw_src := FileAccess.get_file_as_string("res://ui/components/gauge_widget.gd")
	check(not gw_src.contains("add_child"), "gauge_widget.gd không tạo node động bằng add_child")

	print("    [1b] màu áp lên node + stylebox track theo mặc định")
	check(fill.color.is_equal_approx(Color("#E53935")), "Fill color = fill_color")
	check(dmg.color.is_equal_approx(Color("#8B0000")), "DamageFill color = damage_indicator_color")
	var track_style := track.get_theme_stylebox("panel") as StyleBoxFlat
	check(track_style != null, "Track có stylebox panel là StyleBoxFlat")
	if track_style != null:
		check(track_style.bg_color.is_equal_approx(Color.BLACK), "track bg_color = background_color (đen)")
		check(track_style.border_color.is_equal_approx(Color.WHITE), "track border_color = border_color (trắng)")
	check(fill.color.is_equal_approx(Color("#E53935")) and gauge.get("highlight_full") == false,
		"đầy 100/100 mà highlight_full tắt → fill vẫn đỏ")
	check(label.get_theme_color("font_color").is_equal_approx(Color.WHITE), "Value font_color = text_color (trắng)")
	check(label.get_theme_color("font_outline_color").is_equal_approx(Color(0.0, 0.0, 0.0, 0.9)),
		"Value font_outline_color = Color(0, 0, 0, 0.9)")
	check(label.get_theme_constant("outline_size") == maxi(1, roundi(gauge.size.y / 6.0)),
		"Value outline_size theo tỷ lệ chiều cao (%d)" % label.get_theme_constant("outline_size"))
	var light_grad := fill.get_node_or_null("LightGradient") as TextureRect
	check(light_grad != null and light_grad.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Fill/LightGradient tồn tại và mouse_filter = IGNORE")
	check(label.visible and gauge.get("show_value"), "Value hiện khi show_value bật")
	check(label.text == "100 / 100", "readout định dạng \"%%d / %%d\" → \"100 / 100\" (thực tế '%s')" % label.text)
	check(dmg.size.x <= GEOM_EPS and gauge.get("value") == gauge.get("_damage_value"),
		"Idle: chỉ báo ẩn (damage_value == value, rộng ≈ 0)")

	gauge.free()


## ── [2] kẹp + max <= 0 + no-op ─────────────────────────────────────────────────
func _section_clamps(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var inner := _inner_width(gauge)
	var label := gauge.get_node("Value") as Label

	gauge.call("set_value", 150.0, 100.0)
	check(gauge.get("value") == 100.0, "150 kẹp về 100 trong [0, max]")
	check(label.text == "100 / 100", "readout sau kẹp trên: '100 / 100'")
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - inner) <= GEOM_EPS, "fill full sau khi kẹp trên")

	gauge.call("set_value", -20.0, 100.0)
	check(gauge.get("value") == 0.0, "-20 kẹp về 0")
	check(label.text == "0 / 100", "readout sau kẹp dưới: '0 / 100'")
	check((gauge.get_node("Fill") as ColorRect).size.x <= GEOM_EPS, "fill rỗng khi giá trị 0")

	gauge.call("set_value", 50.0, 0.0)
	check(gauge.get("value") == 0.0 and gauge.get("max_value") == 0.0, "max <= 0: giá trị về 0, không chia số 0")
	check(label.text == "0 / 0", "readout max <= 0: '0 / 0'")
	check((gauge.get_node("Fill") as ColorRect).size.x <= GEOM_EPS
		and (gauge.get_node("DamageFill") as ColorRect).size.x <= GEOM_EPS,
		"max <= 0: fill và chỉ báo đều rỗng (render trống)")
	gauge.free()

	# No-op "bằng giá trị": không đụng máy trạng thái — rút vẫn dừng theo đòn ĐẦU (frame 30),
	# chứ không restart theo lặp thứ hai (nếu restart thì frame 31 vẫn nhấp nháy α ≈ 0.65).
	var g2 := await _make_gauge(packed)
	var label2 := g2.get_node("Value") as Label
	var dmg2 := g2.get_node("DamageFill") as ColorRect
	g2.call("set_value", 70.0, 100.0)
	var w_before := dmg2.size.x
	var pos_before := dmg2.position.x
	await frames(10)
	g2.call("set_value", 70.0, 100.0)
	check(g2.get("value") == 70.0, "set_value bằng giá trị: value giữ 70")
	check(label2.text == "70 / 100", "readout không đổi: '70 / 100'")
	check(absf(dmg2.size.x - w_before) <= GEOM_EPS and absf(dmg2.position.x - pos_before) <= GEOM_EPS,
		"no-op: hình dạng chỉ báo không đổi ngay sau phép gọi")
	await frames(21)
	check(_alpha(g2) == 1.0, "frame 31: rút (α=1) đã chạy theo đòn ĐẦU — no-op không restart grace")
	await frames(2)
	check(_alpha(g2) == 1.0, "frame 33: vẫn α=1 (đang rút — nhấp nháy không thể α=1 ba mẫu liền)")
	await frames(30)
	check(dmg2.size.x <= GEOM_EPS, "ẩn đúng khung rút của đòn đầu (frame ~61 ± 2)")
	g2.free()


## ── [3] chuỗi mất máu chuẩn ────────────────────────────────────────────────────
func _section_damage_sequence(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var label := gauge.get_node("Value") as Label
	var dmg := gauge.get_node("DamageFill") as ColorRect

	# F0: set_value(70,100) từ 100/100.
	gauge.call("set_value", 70.0, 100.0)
	check(label.text == "70 / 100", "readout ngay sau đòn: '70 / 100'")
	_span_checks(gauge, "F0")
	check(_alpha(gauge) == 1.0, "F0: blink lấy α=1 làm mốc")

	var min_a := 1.0
	var max_a := 0.0
	for i in 24:
		await process_frame
		var a := _alpha(gauge)
		min_a = minf(min_a, a)
		max_a = maxf(max_a, a)
	check(min_a <= 0.55 and max_a >= 0.80,
		"frames 1..24: α nhấp nháy trong grace (min=%.2f, max=%.2f; biên ≤0.55 / ≥0.80, biên ±2 frame)" % [min_a, max_a])

	await frames(1)
	check(absf(dmg.size.x - 0.3 * _inner_width(gauge)) <= GEOM_EPS, "F25: grace chưa rút, chỉ báo đủ rộng 30% inner")

	# Grace hết ~frame 30 (500 ms) → rút α=1. Ba mẫu liên tiếp α=1.0 (thời nhấp nháy không thể
	# α=1 ba frame liền — chu kỳ 9.6 frame).
	await frames(8)
	check(_alpha(gauge) == 1.0, "F33: rút bắt đầu (±2), α=1")
	await frames(2)
	check(_alpha(gauge) == 1.0, "F35: α=1")
	await frames(2)
	check(_alpha(gauge) == 1.0, "F37: α=1 ba mẫu liên tiếp → không còn nhấp nháy")

	await frames(8)
	var right := dmg.position.x + dmg.size.x
	var derived_damage := (right - 2.0) / _inner_width(gauge) * 100.0
	check(derived_damage >= 78.0 and derived_damage < 92.0,
		"F45: đỉnh chỉ báo đang rút về 70 (≈84, biên ±2 → %.1f)" % derived_damage)

	await frames(18)
	check(dmg.size.x <= GEOM_EPS, "F63: chỉ báo ẩn sau khi rút xong (30 frame grace + ~31 frame rút, biên ±2)")
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - 0.7 * _inner_width(gauge)) <= GEOM_EPS,
		"F63: Fill vẫn giữ 70/100 sau khi rút")
	check(label.text == "70 / 100", "F63: readout '70 / 100'")
	await frames(7)
	check(dmg.size.x <= GEOM_EPS, "F70: đợi thêm vẫn ẩn (không tái hiện)")
	gauge.free()


## ── [4] delay 0 → rút ngay ─────────────────────────────────────────────────────
func _section_delay_zero(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var dmg := gauge.get_node("DamageFill") as ColorRect
	gauge.set("damage_animation_delay_ms", 0)
	check(gauge.get("damage_animation_delay_ms") == 0, "delay đặt 0")

	gauge.call("set_value", 70.0, 100.0)
	check(_alpha(gauge) == 1.0, "delay 0: ngay lập tức α=1 (không vào nhấp nháy)")
	_span_checks(gauge, "delay 0")
	await frames(2)
	check(_alpha(gauge) == 1.0, "F2: α=1")
	await frames(3)
	check(_alpha(gauge) == 1.0, "F5: α=1")
	await frames(3)
	check(_alpha(gauge) == 1.0, "F8: α=1 — ba mẫu liên tiếp chứng minh nhấp nháy bị bỏ qua")
	await frames(25)
	check(dmg.size.x <= GEOM_EPS, "F33: rút kéo 0.5 s từ set_value, ẩn đúng khung (~31 frame, biên ±2)")
	gauge.free()


## ── [5] tắt hoạt ảnh → cắt ngay ────────────────────────────────────────────────
func _section_disabled(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var label := gauge.get_node("Value") as Label
	var dmg := gauge.get_node("DamageFill") as ColorRect
	gauge.set("enable_damage_animation", false)

	gauge.call("set_value", 70.0, 100.0)
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - 0.7 * _inner_width(gauge)) <= GEOM_EPS,
		"Fill cắt ngay về 70/100")
	check(dmg.size.x <= GEOM_EPS and _alpha(gauge) == 1.0, "chỉ báo không bao giờ xuất hiện (rộng ≈ 0), α=1")
	check(label.text == "70 / 100", "readout '70 / 100'")
	await frames(5)
	check(dmg.size.x <= GEOM_EPS, "F5: vẫn không có chỉ báo")
	await frames(28)
	check(dmg.size.x <= GEOM_EPS, "F33: delay 500 ms bị bỏ qua — không chỗ xuất hiện muộn")
	gauge.free()


## ── [6] đòn nối tiếp ───────────────────────────────────────────────────────────
func _section_repeated_hit(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var label := gauge.get_node("Value") as Label
	var dmg := gauge.get_node("DamageFill") as ColorRect

	# F0: đòn 1 — 70/100 (chỉ báo trải 70→100).
	gauge.call("set_value", 70.0, 100.0)
	await frames(10)
	# F10: đòn 2 nhẹ hơn (50/100): đỉnh giữ max(old=100, previous=70) = 100, grace restart.
	gauge.call("set_value", 50.0, 100.0)
	var inner := _inner_width(gauge)
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - 0.5 * inner) <= GEOM_EPS, "F10: Fill nhảy 50/100")
	check(label.text == "50 / 100", "F10: readout '50 / 100'")
	check(absf(dmg.position.x - (2.0 + 0.5 * inner)) <= GEOM_EPS, "F10: chỉ báo trải 50→…")
	var right := dmg.position.x + dmg.size.x
	check(absf(right - (2.0 + inner)) <= GEOM_EPS, "F10: đỉnh giữ 100 (max(old, previous)) — không bị thu nhỏ")
	check(absf(dmg.size.x - 0.5 * inner) <= GEOM_EPS, "F10: chỉ báo rộng đúng 50% inner")
	await frames(1)
	check(_alpha(gauge) >= 0.5, "F11: blink restart (α cao ngay sau restart ≈0.86, biên ±2)")

	await frames(24)
	# F35: grace RESTART từ đòn 2 → vẫn nhấp nháy (α ≠ 1); nếu không restart thì đã vào rút (α=1).
	var a35 := _alpha(gauge)
	check(a35 <= 0.7, "F35: grace restart — vẫn trong grace (α=%.2f ≤ 0.7; nếu restart hỏng thì α=1)" % a35)

	# Rút bắt đầu ~F40 (10 + 500 ms), 0.5 s từ 100→50.
	await frames(15)
	var t := (dmg.position.x + dmg.size.x - 2.0) / inner * 100.0
	check(t >= 76.0 and t < 90.0, "F50: đỉnh rút theo đòn 2 (≈83.3, thực tế %.1f)" % t)
	await frames(15)
	check(dmg.size.x >= 1.0, "F65: vẫn còn chỉ báo (rút chưa xong — restart grace làm thời gian dãn ra)")
	await frames(8)
	check(dmg.size.x <= GEOM_EPS, "F73: ẩn xong (đòn 2 + grace 30 + rút ~31 frame, biên ±2)")
	gauge.free()


## ── [7] hồi máu hủy ────────────────────────────────────────────────────────────
func _section_heal_cancel(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var label := gauge.get_node("Value") as Label
	var dmg := gauge.get_node("DamageFill") as ColorRect

	gauge.call("set_value", 60.0, 100.0)
	await frames(5)
	# F5: hồi máu lên 100/100 — chỉ báo tan ngay.
	gauge.call("set_value", 100.0, 100.0)
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - _inner_width(gauge)) <= GEOM_EPS, "Fill đầy 100/100")
	check(dmg.size.x <= GEOM_EPS, "hồi máu: chỉ báo ẩn NGAY (không rút)")
	check(_alpha(gauge) == 1.0, "hồi máu: α về 1 (nhấp nháy hủy)")
	check(label.text == "100 / 100", "readout '100 / 100'")
	await frames(40)
	check(dmg.size.x <= GEOM_EPS, "F45: vẫn ẩn — tween rút từ đòn cũ không sống sót")
	gauge.free()


## ── [8] resize giữ tỉ lệ ───────────────────────────────────────────────────────
func _section_resize(packed: PackedScene) -> void:
	# Gán value trước khi add: khởi tạo qua _ready, không bắn hoạt ảnh mất máu.
	var gauge := packed.instantiate() as Control
	gauge.set("size", GAUGE_SIZE)
	gauge.set("value", 70.0)
	root.add_child(gauge)
	await frames(2)
	var label := gauge.get_node("Value") as Label
	var dmg := gauge.get_node("DamageFill") as ColorRect
	check(label.text == "70 / 100", "value đặt trước khi vào tree: readout '70 / 100'")
	var inner := _inner_width(gauge)
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - 0.7 * inner) <= GEOM_EPS
		and dmg.size.x <= GEOM_EPS,
		"khởi tạo 70/100: fill 70% inner, không chỉ báo")

	# Đổi kích thước: tỉ lệ value_fraction giữ nguyên (0.7), viền/ch độ cao mới tính lại.
	gauge.set("size", Vector2(300.0, 48.0))
	await frames(2)
	var inner2 := _inner_width(gauge)
	check(absf(inner2 - 292.0) <= GEOM_EPS, "size.y 48 → viền 4 → inner 292 (thực tế %.1f)" % inner2)
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - 0.7 * inner2) <= GEOM_EPS,
		"resize: fill giữ 70%% của inner mới (%.2f)" % (gauge.get_node("Fill") as ColorRect).size.x)
	check(dmg.size.x <= GEOM_EPS, "resize: chỉ báo vẫn ẩn")
	check((gauge.get_node("Track") as Panel).get_theme_stylebox("panel").border_width_left == 4,
		"resize: track stylebox tính lại viền 48/12 = 4")
	check((gauge.get_node("Value") as Label).get_theme_font_size("font_size") == 24,
		"resize: font 48/2 = 24")
	check((gauge.get_node("Value") as Label).get_theme_constant("outline_size") == 8,
		"resize: outline_size 48/6 = 8")
	gauge.free()


## ── [9] viền/chữ ở canvas 648 và 1080 ──────────────────────────────────────────
func _section_derived_metrics(packed: PackedScene) -> void:
	# Cỡ widget = tỷ lệ spec × chiều cao canvas (quy tắc cluster đẩy xuống): 648 → 180x14.4
	# (0.6×300/24); 1080 → 300x24. Canvas điều khiển qua Window content scale tắt + root.size.
	root.size = Vector2i(1152, 648)
	await frames(2)
	var gauge := packed.instantiate() as Control
	gauge.set("size", Vector2(180.0, 14.4))
	gauge.set("value", 70.0)
	root.add_child(gauge)
	await frames(2)
	check(gauge.get_viewport_rect().size == Vector2(1152.0, 648.0),
		"đọc get_viewport_rect qua Control con: canvas 1152x648 (thực tế %s)" % gauge.get_viewport_rect().size)
	var track_style := (gauge.get_node("Track") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	check(track_style.border_width_left == maxi(1, roundi(14.4 / 12.0)),
		"canvas 648: viền = roundi(14.4/12) = 1 (14.4/12 = %.2f)" % (gauge.size.y / 12.0))
	check((gauge.get_node("Value") as Label).get_theme_font_size("font_size") == maxi(1, roundi(14.4 / 2.0)),
		"canvas 648: font = roundi(14.4/2) = 7")
	var inner648 := gauge.size.x - 2.0 * float(track_style.border_width_left)
	check(absf((gauge.get_node("Fill") as ColorRect).size.x - 0.7 * inner648) <= GEOM_EPS,
		"canvas 648: fill 70%% inner (178) = %.2f" % (gauge.get_node("Fill") as ColorRect).size.x)
	gauge.free()

	root.size = Vector2i(1152, 1080)
	await frames(2)
	var gauge2 := packed.instantiate() as Control
	gauge2.set("size", GAUGE_SIZE)
	gauge2.set("value", 70.0)
	root.add_child(gauge2)
	await frames(2)
	check(gauge2.get_viewport_rect().size == Vector2(1152.0, 1080.0),
		"canvas 1152x1080 (thực tế %s)" % gauge2.get_viewport_rect().size)
	var track2 := (gauge2.get_node("Track") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	check(track2.border_width_left == maxi(1, roundi(24.0 / 12.0)), "canvas 1080: viền = roundi(24/12) = 2")
	check((gauge2.get_node("Value") as Label).get_theme_font_size("font_size") == maxi(1, roundi(24.0 / 2.0)),
		"canvas 1080: font = roundi(24/2) = 12")
	var inner1080 := gauge2.size.x - 2.0 * float(track2.border_width_left)
	check(absf((gauge2.get_node("Fill") as ColorRect).size.x - 0.7 * inner1080) <= GEOM_EPS,
		"canvas 1080: fill 70%% inner (296) = %.2f" % (gauge2.get_node("Fill") as ColorRect).size.x)
	gauge2.free()
	root.size = Vector2i(1152, 648)
	await frames(2)


## ── [10] highlight_full ────────────────────────────────────────────────────────
func _section_highlight_full(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var fill := gauge.get_node("Fill") as ColorRect
	gauge.set("highlight_full", true)
	check(fill.color.is_equal_approx(Color("#FFD54F")), "highlight_full bật + value == max → fill #FFD54F (vàng)")
	gauge.call("set_value", 70.0, 100.0)
	check(fill.color.is_equal_approx(Color("#E53935")), "value < max: fill trở lại đỏ #E53935 (fill nhảy 70)")
	gauge.call("set_value", 19.9, 20.0)
	check(fill.color.is_equal_approx(Color("#E53935")), "19.9 / 20.0: chưa đầy → fill đỏ #E53935")
	# Hồi về đầy qua set_value: heal hủy hiệu ứng, fill lại vàng.
	gauge.call("set_value", 100.0, 100.0)
	check(fill.color.is_equal_approx(Color("#FFD54F")), "quay đầy 100/100 → vàng lại")
	# 0 / 0 không được kích hoạt highlight_full giả.
	gauge.call("set_value", 0.0, 0.0)
	check(fill.color.is_equal_approx(Color("#E53935")), "0 / 0 với highlight_full bật → không tô vàng")
	gauge.free()

	# Kéo float vượt max trong inspector (value >= max_value) → vẫn tô vàng.
	var over := packed.instantiate() as Control
	over.set("size", GAUGE_SIZE)
	over.set("highlight_full", true)
	over.set("max_value", 20.0)
	over.set("value", 20.5)
	root.add_child(over)
	await frames(2)
	check((over.get_node("Fill") as ColorRect).color.is_equal_approx(Color("#FFD54F")),
		"value > max_value (20.5 >= 20.0) với highlight_full → tô vàng #FFD54F")
	over.free()

	# 0 / 0 ở trạng thái preview ban đầu → không tô vàng.
	var empty_preview := packed.instantiate() as Control
	empty_preview.set("size", GAUGE_SIZE)
	empty_preview.set("highlight_full", true)
	empty_preview.set("max_value", 0.0)
	empty_preview.set("value", 0.0)
	root.add_child(empty_preview)
	await frames(2)
	check((empty_preview.get_node("Fill") as ColorRect).color.is_equal_approx(Color("#E53935")),
		"preview 0 / 0 với highlight_full → không tô vàng giả")
	empty_preview.free()


## ── [11] leading_inset + right_corner_radius (ADR 0007) ────────────────────────
func _section_tucked_rounded(packed: PackedScene) -> void:
	var gauge := packed.instantiate() as Control
	gauge.set("size", Vector2(318.0, 20.0))
	gauge.set("leading_inset", 48.0)
	gauge.set("right_corner_radius", 3.0)
	root.add_child(gauge)
	await frames(2)

	var track := gauge.get_node("Track") as Panel
	var dmg := gauge.get_node("DamageFill") as ColorRect
	var fill := gauge.get_node("Fill") as ColorRect
	var label := gauge.get_node("Value") as Label
	var overlay := gauge.get_node_or_null("BorderOverlay") as Panel

	# Viền 20/12 -> 2; góc phải bo 3 px, góc trái vuông 0 px.
	var track_style := track.get_theme_stylebox("panel") as StyleBoxFlat
	check(track_style != null and track_style.border_width_right == 2
		and track_style.corner_radius_top_right == 3
		and track_style.corner_radius_bottom_right == 3
		and track_style.corner_radius_top_left == 0
		and track_style.corner_radius_bottom_left == 0,
		"Track bo tròn mép phải 3 px, giữ góc trái vuông 0 px")
	var overlay_style := overlay.get_theme_stylebox("panel") as StyleBoxFlat if overlay != null else null
	check(overlay != null and overlay.visible and overlay_style != null
		and not overlay_style.draw_center
		and overlay_style.corner_radius_top_right == 3
		and overlay_style.corner_radius_bottom_right == 3
		and overlay_style.corner_radius_top_left == 0
		and overlay_style.corner_radius_bottom_left == 0
		and overlay_style.border_width_right == 2,
		"BorderOverlay hiện khi right_corner_radius > 0, không vẽ nền, viền bo phải 3 px")

	# Chữ Value căn giữa theo chiều rộng lộ [48..318] -> tâm cục bộ 183 (cx=256 khi đặt tại x=73).
	check(absf(label.offset_left - 48.0) <= GEOM_EPS and absf(label.offset_right) <= GEOM_EPS,
		"Value offset_left = leading_inset (48), offset_right = 0 (thực tế %.2f / %.2f)"
			% [label.offset_left, label.offset_right])
	var label_cx := label.position.x + label.size.x * 0.5
	check(absf(label_cx - 183.0) <= GEOM_EPS,
		"tâm chữ Value nằm giữa phần lộ (cục bộ 183.0, thực tế %.2f)" % label_cx)

	# Phần lộ: [48..316] (rộng 268). Tại 100/100 fill trải [2..316] (rộng 314).
	var exposed_left := 48.0
	var exposed_width := 318.0 - 2.0 - exposed_left
	check(absf(fill.position.x - 2.0) <= GEOM_EPS
		and absf(fill.size.x - (exposed_left + exposed_width - 2.0)) <= GEOM_EPS,
		"100/100: fill phủ cả đoạn giấu + 100%% phần lộ (314, thực tế %.2f)" % fill.size.x)

	# Giá trị thấp (5/100): đoạn giấu đặc, phần lộ vẫn hiện rõ 5% = 13.4 px sau x = 48.
	gauge.set("enable_damage_animation", false)
	gauge.call("set_value", 5.0, 100.0)
	var expected_5 := (exposed_left + 0.05 * exposed_width) - 2.0
	check(absf(fill.position.x - 2.0) <= GEOM_EPS and absf(fill.size.x - expected_5) <= GEOM_EPS,
		"5/100: đoạn giấu đặc + 5%% phần lộ (%.2f, thực tế %.2f)" % [expected_5, fill.size.x])

	# Giá trị 50/100: fill kết thúc tại giữa phần lộ (48 + 134 = 182 -> rộng 180).
	gauge.call("set_value", 50.0, 100.0)
	var expected_50 := (exposed_left + 0.5 * exposed_width) - 2.0
	check(absf(fill.size.x - expected_50) <= GEOM_EPS,
		"50/100: fill kết thúc ở giữa phần lộ (%.2f, thực tế %.2f)" % [expected_50, fill.size.x])

	# Giá trị 0/100: đoạn giấu cũng rỗng hoàn toàn.
	gauge.call("set_value", 0.0, 100.0)
	check(fill.size.x <= GEOM_EPS and dmg.size.x <= GEOM_EPS,
		"0/100: fill và chỉ báo rỗng hẳn (không lộ màu trong đoạn giấu)")

	# Hoạt ảnh mất máu với leading_inset: 100 -> 70 trải DamageFill trên 30% phần lộ.
	gauge.set("enable_damage_animation", true)
	gauge.call("set_value", 100.0, 100.0)
	gauge.call("set_value", 70.0, 100.0)
	var fill_70_right := exposed_left + 0.7 * exposed_width
	check(absf(fill.size.x - (fill_70_right - 2.0)) <= GEOM_EPS,
		"mất máu 100→70: Fill tới 70%% phần lộ (rộng %.2f, thực tế %.2f)" % [fill_70_right - 2.0, fill.size.x])
	check(absf(dmg.position.x - fill_70_right) <= GEOM_EPS
		and absf(dmg.size.x - 0.3 * exposed_width) <= GEOM_EPS,
		"mất máu 100→70: DamageFill trải [70%%..100%%] phần lộ (x=%.2f, w=%.2f)" % [dmg.position.x, dmg.size.x])
	var min_a := 1.0
	var max_a := 0.0
	for i in 24:
		await process_frame
		min_a = minf(min_a, _alpha(gauge))
		max_a = maxf(max_a, _alpha(gauge))
	check(min_a <= 0.55 and max_a >= 0.80,
		"leading_inset grace: α nhấp nháy (min=%.2f, max=%.2f)" % [min_a, max_a])
	await frames(10)
	check(_alpha(gauge) == 1.0, "leading_inset F34: bắt đầu rút (α=1)")
	await frames(32)
	check(dmg.size.x <= GEOM_EPS, "leading_inset F66: chỉ báo ẩn sau khi rút xong")

	# Mất máu về 0 (50 -> 0 từ trạng thái tĩnh tại 50): Fill rỗng, DamageFill phủ [border..50% phần lộ].
	gauge.set("enable_damage_animation", false)
	gauge.call("set_value", 50.0, 100.0)
	gauge.set("enable_damage_animation", true)
	gauge.call("set_value", 0.0, 100.0)
	check(fill.size.x <= GEOM_EPS
		and absf(dmg.position.x - 2.0) <= GEOM_EPS
		and absf(dmg.size.x - expected_50) <= GEOM_EPS,
		"mất máu 50→0: Fill rỗng, DamageFill phủ [border..50%% phần lộ] (x=%.2f, w=%.2f)"
			% [dmg.position.x, dmg.size.x])

	# Xóa leading_inset và right_corner_radius -> trở về hành vi mặc định.
	gauge.set("leading_inset", 0.0)
	gauge.set("right_corner_radius", 0.0)
	var reset_style := track.get_theme_stylebox("panel") as StyleBoxFlat
	check(absf(label.offset_left) <= GEOM_EPS and not overlay.visible
		and reset_style.corner_radius_top_right == 0 and reset_style.corner_radius_bottom_right == 0,
		"đặt lại 0: Value về offset_left=0, BorderOverlay ẩn, góc phải vuông lại")
	gauge.free()


## ── [12] 4-stop light gradient chỉ trên Fill + không che DamageFill ──────────────
func _section_light_gradient(packed: PackedScene) -> void:
	var gauge := await _make_gauge(packed)
	var fill := gauge.get_node("Fill") as ColorRect
	var dmg := gauge.get_node("DamageFill") as ColorRect
	var lg := fill.get_node_or_null("LightGradient") as TextureRect
	check(lg != null, "Fill có node con LightGradient (TextureRect)")
	if lg == null:
		gauge.free()
		return

	var grad_tex := lg.texture as GradientTexture2D
	check(grad_tex != null and grad_tex.width == 1 and grad_tex.height == 64
		and grad_tex.fill_from.is_equal_approx(Vector2(0.0, 0.0))
		and grad_tex.fill_to.is_equal_approx(Vector2(0.0, 1.0)),
		"LightGradient dùng GradientTexture2D dọc 1x64 từ (0,0) tới (0,1)")
	var grad := grad_tex.gradient if grad_tex != null else null
	check(grad != null and grad.get_point_count() == 4, "Gradient có đúng 4 điểm dừng")
	if grad != null and grad.get_point_count() == 4:
		check(absf(grad.get_offset(0) - 0.0) <= 0.001
			and absf(grad.get_offset(1) - 0.25) <= 0.001
			and absf(grad.get_offset(2) - 0.62) <= 0.001
			and absf(grad.get_offset(3) - 1.0) <= 0.001,
			"4 điểm dừng ở 0.00 / 0.25 / 0.62 / 1.00")
		var c0 := grad.get_color(0)
		var c1 := grad.get_color(1)
		var c2 := grad.get_color(2)
		var c3 := grad.get_color(3)
		var base := Color("#E53935")
		var b0 := base.blend(c0)
		var b1 := base.blend(c1)
		var b2 := base.blend(c2)
		var b3 := base.blend(c3)
		check(b1.get_luminance() > b0.get_luminance()
			and b0.get_luminance() > base.get_luminance()
			and base.get_luminance() > b2.get_luminance()
			and b2.get_luminance() > b3.get_luminance()
			and b3.get_luminance() < 0.15,
			"độ sáng 4 điểm dừng sau blend lên Fill: 0.25 sáng nhất > 0.00 sáng > màu gốc > 0.62 mờ > 1.00 gần tối đen")

	var mat := lg.material as CanvasItemMaterial
	check(mat == null or mat.blend_mode == CanvasItemMaterial.BLEND_MODE_MIX,
		"LightGradient dùng alpha blend mặc định BLEND_MODE_MIX (tạo sheen sáng thực trên GL Compatibility)")
	check(lg.get_global_rect().is_equal_approx(fill.get_global_rect()),
		"100/100: LightGradient khớp khít Fill")

	# Mất máu 100 -> 60: LightGradient chỉ phủ Fill (0..60), không che DamageFill (60..100).
	gauge.call("set_value", 60.0, 100.0)
	await frames(1)
	var lg_rect := lg.get_global_rect()
	var dmg_rect := dmg.get_global_rect()
	check(lg_rect.is_equal_approx(fill.get_global_rect()) and lg_rect.end.x <= dmg_rect.position.x + GEOM_EPS,
		"60/100: LightGradient khớp Fill và không che DamageFill (lg.end.x=%.2f <= dmg.x=%.2f)"
			% [lg_rect.end.x, dmg_rect.position.x])

	# Tucked bar với leading_inset: vẫn khớp Fill và không che DamageFill.
	gauge.set("leading_inset", 48.0)
	gauge.set("size", Vector2(318.0, 20.0))
	await frames(2)
	gauge.call("set_value", 100.0, 100.0)
	gauge.call("set_value", 50.0, 100.0)
	await frames(1)
	lg_rect = lg.get_global_rect()
	dmg_rect = dmg.get_global_rect()
	check(lg_rect.is_equal_approx(fill.get_global_rect()) and lg_rect.end.x <= dmg_rect.position.x + GEOM_EPS,
		"leading_inset 50/100: LightGradient khớp Fill và không che DamageFill")

	gauge.call("set_value", 0.0, 100.0)
	await frames(1)
	check(lg.size.x <= GEOM_EPS, "0/100: LightGradient co về rộng 0 cùng Fill")

	gauge.call("set_preview_value", 45.0, 100.0)
	await frames(1)
	check(gauge.get("value") == 45.0
		and (gauge.get_node("Value") as Label).text == "45 / 100"
		and dmg.size.x <= GEOM_EPS
		and gauge.get("enable_damage_animation") == true,
		"set_preview_value(45, 100) cập nhật giá trị và readout mà không kích hoạt DamageFill hay tắt animation")
	gauge.set("glow_when_full", true)
	gauge.call("set_value", 100.0, 100.0)
	gauge.set("full_effect", 3)
	gauge.set("glow_color", Color(0.4, 0.9, 1.0, 0.9))
	await frames(1)
	var spark_node := gauge.get_node("FullSpark") as TextureRect
	check(spark_node.visible and spark_node.modulate.r < 0.6 and spark_node.modulate.b > 0.8,
		"setter full_effect = 3 và glow_color cập nhật live trên FullSpark")
	gauge.set("full_effect", 1)
	await frames(1)
	check(not spark_node.visible and (fill.get_node("FullSheen") as TextureRect).visible,
		"setter full_effect = 1 chuyển live sang FullSheen")
	gauge.free()
