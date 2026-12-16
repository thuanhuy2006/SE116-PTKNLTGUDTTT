extends "res://ui/endless/endless_modal_base.gd"

## Cửa hàng ĐTCL tinh gọn + Bảng trung tâm 3 Tab (Vũ Khí 4 góc · Echo · Chỉ Số) + 10 ô Kho Dự Bị.
## - Bố cục trên->dưới: Thanh góc GĐ / Đóng [B] → Khung 3 Tab gọn giữa màn hình (nền mờ nhẹ thấy sân 3D)
##   → Hàng ngang 10 ô Kho Dự Bị + nút Bán nhanh → Thanh Vàng nổi & Dock Shop ĐTCL neo đáy.
## - Kéo bất kỳ món đồ nào xuống Dock Shop để mở vùng đỏ THẢ ĐỂ BÁN (+XG); chuột phải món đồ cũng bán nhanh.

signal start_requested
signal inventory_changed

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")
const ItemTooltip := preload("res://ui/endless/endless_item_tooltip.gd")

const ECHO_DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]
const QUAD_WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

var selected_bench: int = -1
var selected_loc: Dictionary = {} # {"zone": "bench"|"weapon"|"echo", "weapon": StringName, "index": int}
var active_tab: String = "weapons" # "weapons" | "echo" | "stats"
var last_merge_text: String = ""
var _pending_flash: Array = []
var _hover_tooltip: Control = null


class DraggableSlotButton extends Button:
	var slot_loc: Dictionary = {}
	var has_item: bool = false
	var allow_edit: bool = true
	var drag_icon_id: String = ""
	var drag_tint: Color = Color.WHITE
	var sell_value: int = 0
	var is_sell_target: bool = false
	var on_drop_cb: Callable = Callable()
	var on_quick_sell_cb: Callable = Callable()
	var on_drag_started_cb: Callable = Callable()

	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if not allow_edit or not has_item or slot_loc.is_empty():
			return null
		if on_drag_started_cb.is_valid():
			on_drag_started_cb.call()
		if get_viewport() != null and get_viewport().gui_is_dragging():
			var preview := PanelContainer.new()
			var sb := UITheme.make_panel_style(Color(0.08, 0.12, 0.11, 0.92), UITheme.COLOR_GOLD_BRIGHT, 2, 8)
			sb.content_margin_left = 6
			sb.content_margin_right = 6
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			preview.add_theme_stylebox_override(&"panel", sb)
			preview.add_child(UITheme.create_icon(drag_icon_id, Vector2(36, 36), drag_tint))
			set_drag_preview(preview)
		return {"kind": "endless_item", "loc": slot_loc, "sell_value": sell_value}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not allow_edit or not (data is Dictionary):
			return false
		return String((data as Dictionary).get("kind", "")) == "endless_item"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(Vector2.ZERO, data):
			return
		if on_drop_cb.is_valid():
			on_drop_cb.call((data as Dictionary).get("loc", {}), slot_loc, is_sell_target)

	func _gui_input(event: InputEvent) -> void:
		if not allow_edit or not has_item or slot_loc.is_empty():
			return
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			accept_event()
			if on_quick_sell_cb.is_valid():
				on_quick_sell_cb.call(slot_loc)


class OfferCardButton extends Button:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""


class ShopSellDropZone extends Control:
	var allow_edit: bool = true
	var on_drop_cb: Callable = Callable()
	var sell_veil: PanelContainer = null
	var sell_label: Label = null

	func _process(_delta: float) -> void:
		if sell_veil == null or not is_inside_tree():
			return
		var vp := get_viewport()
		var dragging := allow_edit and vp != null and vp.gui_is_dragging()
		var show_veil := false
		if dragging:
			var payload = vp.gui_get_drag_data()
			if payload is Dictionary and String((payload as Dictionary).get("kind", "")) == "endless_item":
				show_veil = true
				var sv := int((payload as Dictionary).get("sell_value", 0))
				if sell_label != null:
					sell_label.text = "THẢ ĐỂ BÁN (+%dG)" % sv
		sell_veil.visible = show_veil

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not allow_edit or not (data is Dictionary):
			return false
		return String((data as Dictionary).get("kind", "")) == "endless_item"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(Vector2.ZERO, data):
			return
		if on_drop_cb.is_valid():
			on_drop_cb.call((data as Dictionary).get("loc", {}), {}, true)


class WeaponQuadrantCanvas extends Control:
	var active_quad: int = -1
	var unlocked_quads: Array[bool] = [true, true, true, true]
	var circle_radius: float = 64.0
	var pad_outer: float = 10.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 20.0 or h <= 20.0:
			return
		var cx := w * 0.5
		var cy := h * 0.5
		var center := Vector2(cx, cy)
		var r := circle_radius

		# Làm mờ nhẹ các góc phần tư vũ khí chưa mở khóa
		for qi in 4:
			if qi < unlocked_quads.size() and not unlocked_quads[qi]:
				var lock_rect := Rect2()
				match qi:
					0: lock_rect = Rect2(4, 4, cx - 4, cy - 4)
					1: lock_rect = Rect2(cx, 4, w - cx - 4, cy - 4)
					2: lock_rect = Rect2(4, cy, cx - 4, h - cy - 4)
					3: lock_rect = Rect2(cx, cy, w - cx - 4, h - cy - 4)
				draw_rect(lock_rect, Color(0.010, 0.020, 0.028, 0.48), true)

		# Làm nổi góc phần tư của vũ khí đang cầm
		if active_quad >= 0 and active_quad < 4:
			var q_rect := Rect2()
			match active_quad:
				0: q_rect = Rect2(4, 4, cx - 4, cy - 4)
				1: q_rect = Rect2(cx, 4, w - cx - 4, cy - 4)
				2: q_rect = Rect2(4, cy, cx - 4, h - cy - 4)
				3: q_rect = Rect2(cx, cy, w - cx - 4, h - cy - 4)
			draw_rect(q_rect, Color(0.14, 0.58, 0.68, 0.14), true)

		# Viền góc đồng cổ trang trí 4 góc bảng
		var bracket_col := Color(0.784, 0.667, 0.431, 0.65)
		var b_len := 18.0
		var m := 5.0
		for corner in [Vector2(m, m), Vector2(w - m, m), Vector2(m, h - m), Vector2(w - m, h - m)]:
			var sx := 1.0 if corner.x < cx else -1.0
			var sy := 1.0 if corner.y < cy else -1.0
			draw_line(corner, corner + Vector2(sx * b_len, 0.0), bracket_col, 2.0, true)
			draw_line(corner, corner + Vector2(0.0, sy * b_len), bracket_col, 2.0, true)

		# Đường chia 4 góc phần tư dừng ngoài viền vòng tròn tâm
		var line_col := Color(0.784, 0.667, 0.431, 0.52)
		draw_line(Vector2(cx, pad_outer), Vector2(cx, cy - r), line_col, 1.5, true)
		draw_line(Vector2(cx, cy + r), Vector2(cx, h - pad_outer), line_col, 1.5, true)
		draw_line(Vector2(pad_outer, cy), Vector2(cx - r, cy), line_col, 1.5, true)
		draw_line(Vector2(cx + r, cy), Vector2(w - pad_outer, cy), line_col, 1.5, true)

		# Vòng tròn tâm Hextech / Obsidian chứa 4 ô VK
		draw_circle(center, r + 5.0, Color(0.784, 0.667, 0.431, 0.08))
		draw_circle(center, r, Color(0.020, 0.047, 0.075, 0.96))
		# Cung sáng & hào quang cho góc phần tư đang cầm trong vòng tròn tâm
		if active_quad >= 0 and active_quad < 4:
			var start_a: float = [PI, -PI * 0.5, PI * 0.5, 0.0][active_quad]
			draw_arc(center, r - 4.0, start_a + 0.06, start_a + PI * 0.5 - 0.06, 20, Color(0.42, 0.90, 1.0, 0.28), 6.0, true)
			draw_arc(center, r - 3.0, start_a + 0.06, start_a + PI * 0.5 - 0.06, 20, UITheme.COLOR_ECHO_CYAN, 2.8, true)

		draw_arc(center, r, 0.0, TAU, 56, UITheme.COLOR_GOLD, 2.2, true)
		draw_arc(center, r - 6.0, 0.0, TAU, 48, UITheme.COLOR_GOLD_DIM, 1.1, true)
		# Điểm nhấn 45 độ trên vành vòng tròn tâm
		for k_ang in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
			var pt := center + Vector2(cos(k_ang), sin(k_ang)) * (r + 1.5)
			draw_circle(pt, 2.4, UITheme.COLOR_GOLD_BRIGHT)

		# Đường chữ thập bên trong vòng tròn tâm (chừa hình thoi nhỏ ở chính giữa như phác thảo)
		var gap := 11.0
		draw_line(Vector2(cx, cy - r), Vector2(cx, cy - gap), line_col, 1.5, true)
		draw_line(Vector2(cx, cy + gap), Vector2(cx, cy + r), line_col, 1.5, true)
		draw_line(Vector2(cx - r, cy), Vector2(cx - gap, cy), line_col, 1.5, true)
		draw_line(Vector2(cx + gap, cy), Vector2(cx + r, cy), line_col, 1.5, true)
		var diamond := PackedVector2Array([
			Vector2(cx, cy - gap), Vector2(cx + gap, cy), Vector2(cx, cy + gap), Vector2(cx - gap, cy)
		])
		draw_colored_polygon(diamond, Color(0.043, 0.102, 0.149, 0.98))
		draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), UITheme.COLOR_GOLD, 1.5, true)


func _ready() -> void:
	super._ready()
	resized.connect(func() -> void:
		if is_open:
			refresh())


func open() -> void:
	var run := erm()
	if run != null and not run.is_connected("items_merged", _on_items_merged):
		run.connect("items_merged", _on_items_merged)
	allow_peek = not _is_read_only(run)
	super.open()
	if _peek_btn != null:
		_peek_btn.visible = allow_peek


func close() -> void:
	_hide_hover_tooltip()
	var run := erm()
	if run != null and run.is_connected("items_merged", _on_items_merged):
		run.disconnect("items_merged", _on_items_merged)
	selected_bench = -1
	selected_loc.clear()
	super.close()


func set_center_tab(tab_id: String) -> void:
	if tab_id in ["weapons", "echo", "stats"] and active_tab != tab_id:
		active_tab = tab_id
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or is_peeking:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_F:
		if _on_buy_exp():
			get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_D:
		if _on_reroll():
			get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_1:
		set_center_tab("weapons")
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_2:
		set_center_tab("echo")
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_3:
		set_center_tab("stats")
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_B or k.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		close()


func _is_read_only(run: Node) -> bool:
	return run == null or not bool(run.call("_can_manage_items"))


func _small(text: String, color: Color = TEXT_COLOR, sz: int = 12, bold: bool = false) -> Label:
	var l := make_label(text, sz, color, false, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _scale_k() -> float:
	var vp := get_viewport_rect().size
	if vp.x <= 10.0:
		vp = Vector2(1152, 648)
	return clampf(minf(vp.x / 1152.0, vp.y / 648.0), 0.94, 1.32)


func refresh() -> void:
	_hide_hover_tooltip()
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var editable := not _is_read_only(run)
	allow_peek = editable
	if not allow_peek and is_peeking:
		set_peek(false)
	elif _peek_btn != null:
		_peek_btn.visible = allow_peek
	var s := int(run.get("stage"))
	var r := int(run.get("round_index"))
	var gold_now := int(run.get("gold"))
	var unlocked_w: Array = run.get("unlocked_weapons")
	var augments: Array = run.get("active_augments")
	var k := _scale_k()

	# 1. Khoảng trống đỉnh (nhường chỗ cho thanh GĐ giữa màn hình; ẩn hoàn toàn GĐ góc trái & Đóng [B])
	var top_spacer := Control.new()
	top_spacer.custom_minimum_size = Vector2(0, roundf(38.0 * minf(k, 1.15)))
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(top_spacer)

	# 2. Khung Trung Tâm 3 Tab (Vũ Khí 4 góc | Echo | Chỉ Số) — nền xung quanh mở thoáng thấy sân 3D
	var mid_wrap := VBoxContainer.new()
	mid_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_wrap.add_theme_constant_override(&"separation", 5)
	content.add_child(mid_wrap)

	mid_wrap.add_child(_build_tab_strip())

	var board_cc := CenterContainer.new()
	mid_wrap.add_child(board_cc)
	match active_tab:
		"echo":
			board_cc.add_child(_build_echo_tab(run, editable, k))
		"stats":
			board_cc.add_child(_build_stats_tab(run, unlocked_w, augments, k))
		_:
			board_cc.add_child(_build_weapons_tab(run, unlocked_w, k))

	# 3. Hàng ngang 10 ô Kho Dự Bị + nút Bán nhanh
	content.add_child(_build_bench_strip(run, editable, k))

	# 4. Thanh Vàng/Lãi/Chuỗi nổi + Dock Shop ĐTCL neo đáy (căn giữa gọn cả trên màn hình rộng 1080p)
	var dock_cc := CenterContainer.new()
	dock_cc.add_child(_build_tft_dock_block(run, s, r, gold_now, augments, editable, k))
	content.add_child(dock_cc)

	_flash_merged_slots.call_deferred()


# --- 2. Thanh 3 Tab & Khung Trung Tâm ---------------------------------------------------------

func _build_tab_strip() -> CenterContainer:
	var cc := CenterContainer.new()
	var pill := PanelContainer.new()
	var sb := UITheme.make_panel_style(Color(0.045, 0.07, 0.065, 0.92), UITheme.COLOR_GOLD_DIM, 1, 10)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pill.add_theme_stylebox_override(&"panel", sb)
	cc.add_child(pill)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 4)
	pill.add_child(hb)

	var tabs := [
		{"id": "weapons", "name": "TabWeapons", "label": "Vũ Khí [1]"},
		{"id": "echo", "name": "TabEcho", "label": "Echo [2]"},
		{"id": "stats", "name": "TabStats", "label": "Chỉ Số [3]"},
	]
	for t in tabs:
		var is_sel := active_tab == String(t.id)
		var btn := make_button(String(t.label), is_sel, Vector2(104, 26), 12)
		btn.name = String(t.name)
		if not is_sel:
			UITheme.apply_button_styles(btn, Color(0.07, 0.10, 0.095, 0.7), Color(0.3, 0.36, 0.33, 0.4), 7)
		btn.pressed.connect(set_center_tab.bind(String(t.id)))
		hb.add_child(btn)
	return cc


# --- Tab 1: Bảng 4 góc Vũ Khí đúng phác thảo -----------------------------------------------

func _build_weapons_tab(run: Node, unlocked_w: Array, k: float) -> PanelContainer:
	var bw := roundf(588.0 * minf(k, 1.24))
	var bh := roundf(284.0 * minf(k, 1.24))
	var s := bw / 588.0

	var panel := PanelContainer.new()
	panel.name = "WeaponsBoard"
	panel.custom_minimum_size = Vector2(bw, bh)
	var psb := UITheme.make_panel_style(Color(0.045, 0.072, 0.068, 0.88), UITheme.COLOR_GOLD_DIM, 1, 16)
	psb.content_margin_left = 0
	psb.content_margin_right = 0
	psb.content_margin_top = 0
	psb.content_margin_bottom = 0
	panel.add_theme_stylebox_override(&"panel", psb)

	var cw := StringName(String(run.get("current_weapon")))
	var talents: Dictionary = run.get("weapon_talents")
	var all_items: Dictionary = run.get("weapon_items")
	var editable := not _is_read_only(run)

	var canvas := WeaponQuadrantCanvas.new()
	canvas.custom_minimum_size = Vector2(bw, bh)
	canvas.size = Vector2(bw, bh)
	canvas.circle_radius = 65.0 * s
	canvas.pad_outer = 10.0 * s
	canvas.active_quad = QUAD_WEAPONS.find(cw)
	canvas.unlocked_quads = [
		unlocked_w.has(&"Sword"),
		unlocked_w.has(&"Fan"),
		unlocked_w.has(&"Gun"),
		unlocked_w.has(&"Hammer"),
	]
	panel.add_child(canvas)

	var cx := bw * 0.5
	var cy := bh * 0.5
	var slot_sz := roundf(52.0 * s)
	var slot_gap := roundf(6.0 * s)
	var row_w := slot_sz * 3.0 + slot_gap * 2.0
	var pad_x := roundf(14.0 * s)
	var pad_y := roundf(14.0 * s)

	var wedge_w := roundf(44.0 * s)
	var wedge_h := roundf(36.0 * s)
	var wedge_off_x := 8.0 * s
	var wedge_off_y := 8.0 * s

	for qi in 4:
		var w := QUAD_WEAPONS[qi]
		var unlocked := unlocked_w.has(w)
		var is_cur := w == cw
		var t_lv := int(talents.get(w, 0))
		var is_right := (qi == 1 or qi == 3)
		var is_bottom := (qi == 2 or qi == 3)

		# 1. Ô VK nằm bên trong 1/4 vòng tròn tâm
		var wx := cx + wedge_off_x if is_right else (cx - wedge_off_x - wedge_w)
		var wy := cy + wedge_off_y if is_bottom else (cy - wedge_off_y - wedge_h)
		var wbtn := Button.new()
		wbtn.name = "EquipWeapon_%s" % String(w)
		wbtn.position = Vector2(wx, wy)
		wbtn.size = Vector2(wedge_w, wedge_h)
		wbtn.disabled = not unlocked or not editable
		wbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (unlocked and editable) else Control.CURSOR_ARROW
		wbtn.tooltip_text = "%s%s · TP %d/5" % [weapon_name(w), " (Đang cầm)" if is_cur else (" (Bấm để cầm)" if unlocked else " (Chưa mở)"), t_lv]
		var w_bg := Color(0.10, 0.34, 0.38, 0.92) if is_cur else (Color(0.08, 0.13, 0.12, 0.85) if unlocked else Color(0.04, 0.05, 0.05, 0.55))
		var w_bd := UITheme.COLOR_ECHO_CYAN if is_cur else (UITheme.COLOR_GOLD_DIM if unlocked else Color(0.24, 0.28, 0.26, 0.45))
		UITheme.apply_button_styles(wbtn, w_bg, w_bd, 8)
		var wvb := VBoxContainer.new()
		wvb.set_anchors_preset(Control.PRESET_FULL_RECT)
		wvb.alignment = BoxContainer.ALIGNMENT_CENTER
		wvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wvb.add_theme_constant_override(&"separation", 0)
		var ic_col := UITheme.COLOR_ECHO_CYAN if is_cur else (UITheme.COLOR_GOLD_BRIGHT if unlocked else Color(0.42, 0.45, 0.44))
		var wic_cc := CenterContainer.new()
		wic_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wic_cc.add_child(UITheme.create_icon(String(w), Vector2(18 * s, 18 * s), ic_col))
		wvb.add_child(wic_cc)
		var wnm := _small(weapon_name(w), ic_col, maxi(roundi(9.5 * s), 9), true)
		wnm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wvb.add_child(wnm)
		wbtn.add_child(wvb)
		wbtn.pressed.connect(_on_equip_weapon.bind(w))
		if not unlocked:
			wbtn.modulate = Color(0.62, 0.64, 0.66, 0.55)
		canvas.add_child(wbtn)

		# 2. 3 ô Trang bị + thanh chấm Thiên Phú kéo ra góc tương ứng bên ngoài
		var gx := (bw - pad_x - row_w) if is_right else pad_x
		var sy := (bh - pad_y - slot_sz) if is_bottom else pad_y
		var ty := (sy - roundf(22.0 * s)) if is_bottom else (sy + slot_sz + roundf(5.0 * s))

		var equipped: Array = all_items.get(w, [])
		for si in Rules.WEAPON_SLOTS:
			var it = equipped[si] if si < equipped.size() else null
			var loc := {"zone": "weapon", "weapon": w, "index": si}
			var mismatch := (it is Dictionary) and not _tag_matches(String(it.get("id", "")), w)
			var slot_btn := _make_item_slot_button(
				"Slot_%s_%d" % [String(w), si],
				it, loc, editable and unlocked,
				Vector2(slot_sz, slot_sz), mismatch,
				"",
				func() -> void: _on_weapon_slot(w, si),
				true
			)
			slot_btn.position = Vector2(gx + float(si) * (slot_sz + slot_gap), sy)
			slot_btn.size = Vector2(slot_sz, slot_sz)
			if not unlocked:
				slot_btn.modulate = Color(0.55, 0.58, 0.60, 0.45)
			canvas.add_child(slot_btn)

		var pip_txt := "%s %d/5" % ["●".repeat(clampi(t_lv, 0, 5)) + "○".repeat(maxi(5 - t_lv, 0)), t_lv]
		var tl := _small(pip_txt, UITheme.COLOR_ECHO_CYAN if is_cur else (UITheme.COLOR_GOLD if unlocked else UITheme.COLOR_TEXT_MUTED), maxi(roundi(11.0 * s), 10), true)
		tl.name = "Talent_%s" % String(w)
		tl.position = Vector2(gx, ty)
		tl.size = Vector2(row_w, roundf(18.0 * s))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_right else HORIZONTAL_ALIGNMENT_LEFT
		tl.mouse_filter = Control.MOUSE_FILTER_STOP
		if not unlocked:
			tl.modulate = Color(0.60, 0.62, 0.64, 0.45)
		var td: Resource = Catalog.talent(w)
		if td != null and "tier_descriptions" in td:
			var tip_lines: Array[String] = ["Thiên Phú %s (%d/5):" % [weapon_name(w), t_lv]]
			for ti in mini(td.tier_descriptions.size(), 5):
				tip_lines.append("%s Mốc %d: %s" % ["✓" if ti < t_lv else "○", ti + 1, String(td.tier_descriptions[ti])])
			tl.tooltip_text = "\n".join(tip_lines)
		canvas.add_child(tl)

	return panel


# --- Tab 2: Đội hình Echo ---------------------------------------------------------------------

func _build_echo_tab(run: Node, editable: bool, k: float) -> PanelContainer:
	var bw := roundf(588.0 * minf(k, 1.24))
	var bh := roundf(284.0 * minf(k, 1.24))
	var s := bw / 588.0

	var panel := PanelContainer.new()
	panel.name = "EchoSquad"
	panel.custom_minimum_size = Vector2(bw, bh)
	var sb := UITheme.make_panel_style(Color(0.045, 0.072, 0.095, 0.90), Color("#4FA8C8"), 1, 16)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 10)
	panel.add_child(vb)

	var main_id := String(run.get("main_echo"))
	var subs: Array = run.get("sub_echoes")
	var e_item = run.get("echo_item")

	var elbl := _small(
		"1 CHÍNH [Q] · 2 DỰ BỊ" if main_id != "" else "Mở khóa từ GĐ 4–6",
		UITheme.COLOR_ECHO_CYAN if main_id != "" else UITheme.COLOR_TEXT_MUTED, 13, true
	)
	elbl.name = "EchoLabel"
	elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(elbl)

	# Hàng trên: Echo Chính [Q] + Đồ Echo
	var top_hb := HBoxContainer.new()
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override(&"separation", 12)
	vb.add_child(top_hb)

	var mdef: Resource = Catalog.echo(main_id) if main_id != "" else null
	var mcol: Color = mdef.color if mdef != null else Color(0.45, 0.55, 0.6)
	var main_card := PanelContainer.new()
	main_card.name = "MainEchoCard"
	main_card.custom_minimum_size = Vector2(roundf(290 * s), roundf(92 * s))
	var msb := UITheme.make_panel_style(Color(0.06, 0.11, 0.16, 0.94), mcol if main_id != "" else Color(0.3, 0.35, 0.38, 0.6), 2 if main_id != "" else 1, 10)
	msb.content_margin_left = 12
	msb.content_margin_right = 12
	msb.content_margin_top = 8
	msb.content_margin_bottom = 8
	main_card.add_theme_stylebox_override(&"panel", msb)
	var m_hb := HBoxContainer.new()
	m_hb.add_theme_constant_override(&"separation", 12)
	main_card.add_child(m_hb)
	if mdef != null:
		m_hb.add_child(UITheme.create_icon(main_id, Vector2(44, 44), mcol))
		var m_txts := VBoxContainer.new()
		m_txts.alignment = BoxContainer.ALIGNMENT_CENTER
		m_txts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_txts.add_theme_constant_override(&"separation", 3)
		m_txts.add_child(_small(String(mdef.display_name), UITheme.COLOR_GOLD_BRIGHT, 16, true))
		m_txts.add_child(_small("[Q] Chủ Động · Hồi %.0fs" % float(mdef.active_cooldown), UITheme.COLOR_ECHO_CYAN, 12, true))
		m_hb.add_child(m_txts)
		main_card.tooltip_text = "%s\n%s" % [String(mdef.display_name), String(mdef.active_description)]
	else:
		var empty_cc := CenterContainer.new()
		empty_cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_cc.add_child(_small("Chưa Có Echo Chính", UITheme.COLOR_TEXT_MUTED, 13, true))
		m_hb.add_child(empty_cc)
	top_hb.add_child(main_card)

	var e_loc := {"zone": "echo", "index": 0}
	var e_btn := _make_item_slot_button(
		"EchoItemSlot", e_item, e_loc, editable and main_id != "",
		Vector2(roundf(92 * s), roundf(92 * s)), false, "Khóa" if main_id == "" else "Đồ Echo",
		_on_echo_item_slot, false
	)
	if e_item is Dictionary:
		var eid := String(e_item.get("id", ""))
		if ECHO_DEFENSIVE_ITEMS.has(eid):
			e_btn.tooltip_text += "\n(Phòng hộ trên Echo → truyền 50%% sang Foxy)"
		else:
			e_btn.tooltip_text += "\n(Công trên Echo → kích hoạt khi Echo [Q] ra đòn)"
	top_hb.add_child(e_btn)

	# Hàng dưới: 2 Echo Dự Bị
	var sub_hb := HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_hb.add_theme_constant_override(&"separation", 12)
	vb.add_child(sub_hb)

	for idx in Rules.MAX_SUB_ECHOES:
		var sub_id := String(subs[idx]) if idx < subs.size() else ""
		var sdef: Resource = Catalog.echo(sub_id) if sub_id != "" else null
		var scol: Color = sdef.color if sdef != null else Color(0.35, 0.4, 0.44, 0.6)
		var sub_pc := PanelContainer.new()
		sub_pc.name = "SubEcho_%d" % idx
		sub_pc.custom_minimum_size = Vector2(roundf(240 * s), roundf(88 * s))
		var ssb := UITheme.make_panel_style(Color(0.055, 0.085, 0.11, 0.92), scol if sub_id != "" else Color(0.28, 0.32, 0.34, 0.5), 1, 10)
		ssb.content_margin_left = 10
		ssb.content_margin_right = 10
		ssb.content_margin_top = 8
		ssb.content_margin_bottom = 8
		sub_pc.add_theme_stylebox_override(&"panel", ssb)

		var shb := HBoxContainer.new()
		shb.add_theme_constant_override(&"separation", 10)
		sub_pc.add_child(shb)
		if sdef != null:
			shb.add_child(UITheme.create_icon(sub_id, Vector2(32, 32), scol))
			var svb := VBoxContainer.new()
			svb.alignment = BoxContainer.ALIGNMENT_CENTER
			svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			svb.add_child(_small(String(sdef.display_name), UITheme.COLOR_TEXT, 14, true))
			svb.add_child(_small("Dự Bị", UITheme.COLOR_TEXT_MUTED, 11))
			shb.add_child(svb)
			var swap_b := make_button("Lên [Q]", false, Vector2(72, 30), 11)
			swap_b.name = "SwapEcho_%d" % idx
			swap_b.disabled = not editable
			swap_b.pressed.connect(_on_swap_main_echo.bind(sub_id))
			shb.add_child(swap_b)
			sub_pc.tooltip_text = "%s\n%s" % [String(sdef.display_name), String(sdef.passive_description)]
		else:
			var ecc := CenterContainer.new()
			ecc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ecc.add_child(_small("Dự Bị %d · Trống" % (idx + 1), UITheme.COLOR_TEXT_MUTED, 12))
			shb.add_child(ecc)
		sub_hb.add_child(sub_pc)

	return panel


# --- Tab 3: Chỉ Số Foxy & Dải Icon Lõi ------------------------------------------------------

func _build_stats_tab(run: Node, unlocked_w: Array, augments: Array, k: float) -> PanelContainer:
	var bw := roundf(588.0 * minf(k, 1.24))
	var bh := roundf(284.0 * minf(k, 1.24))

	var panel := PanelContainer.new()
	panel.name = "StatsPanel"
	panel.custom_minimum_size = Vector2(bw, bh)
	var sb := UITheme.make_panel_style(Color(0.045, 0.072, 0.068, 0.90), UITheme.COLOR_GOLD_DIM, 1, 16)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 10)
	panel.add_child(vb)

	var st := _gather_player_stats(run, unlocked_w)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 6)
	vb.add_child(grid)

	var rows := [
		["Máu Tối Đa", "%d / %d" % [st.hp, st.max_hp], Color("#79F2A8")],
		["Sát Thương", "%d%%" % st.atk_pct, UITheme.COLOR_GOLD_BRIGHT],
		["Tốc Đánh", "%d%%" % st.atk_spd_pct, Color("#70E8DE")],
		["Tỉ Lệ Chí Mạng", "%d%%" % st.crit_pct, Color("#FFB347")],
		["Tốc Chạy", "%d%%" % st.move_spd_pct, UITheme.COLOR_TEXT],
		["ST Chí Mạng", "%d%%" % st.crit_dmg_pct, Color("#FF8B47")],
		["Thể Lực Cộng Thêm", "+%d" % st.stamina_bonus, Color("#8CE8B8")],
		["Giảm Sát Thương", "%d%%" % st.dr_pct, Color("#6CB4FF")],
		["Nội Tại Tối Đa", "%d" % st.max_passive, UITheme.COLOR_ECHO_CYAN],
		["Hút Máu", "%d%%" % st.lifesteal_pct, Color("#FF745C")],
	]
	for entry in rows:
		var row_pc := PanelContainer.new()
		row_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rsb := UITheme.make_panel_style(Color(0.065, 0.10, 0.095, 0.85), Color(0.24, 0.30, 0.28, 0.45), 1, 6)
		rsb.content_margin_left = 10
		rsb.content_margin_right = 10
		rsb.content_margin_top = 4
		rsb.content_margin_bottom = 4
		row_pc.add_theme_stylebox_override(&"panel", rsb)
		var rhb := HBoxContainer.new()
		row_pc.add_child(rhb)
		var kl := _small(String(entry[0]), UITheme.COLOR_TEXT_MUTED, 12)
		kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vl := _small(String(entry[1]), entry[2], 13, true)
		rhb.add_child(kl)
		rhb.add_child(vl)
		grid.add_child(row_pc)

	# Dải icon Lõi đang sở hữu (không chữ rườm rà, rê chuột xem mô tả)
	var aug_bar := HBoxContainer.new()
	aug_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	aug_bar.add_theme_constant_override(&"separation", 8)
	aug_bar.add_child(_small("Lõi:", UITheme.COLOR_GOLD, 12, true))
	if augments.is_empty():
		aug_bar.add_child(_small("Chưa có", UITheme.COLOR_TEXT_MUTED, 12))
	else:
		for aid in augments:
			var adef: Resource = Catalog.augment(String(aid))
			var pill := PanelContainer.new()
			var psb := UITheme.make_panel_style(Color(0.09, 0.14, 0.12, 0.92), UITheme.COLOR_GOLD_DIM, 1, 8)
			psb.content_margin_left = 6
			psb.content_margin_right = 6
			psb.content_margin_top = 4
			psb.content_margin_bottom = 4
			pill.add_theme_stylebox_override(&"panel", psb)
			pill.mouse_filter = Control.MOUSE_FILTER_STOP
			pill.tooltip_text = "%s\n%s" % [String(adef.display_name) if adef != null else String(aid), String(adef.description) if adef != null else ""]
			pill.add_child(UITheme.create_icon(String(aid), Vector2(22, 22), UITheme.COLOR_GOLD_BRIGHT))
			aug_bar.add_child(pill)
	vb.add_child(aug_bar)

	return panel


func _gather_player_stats(run: Node, unlocked_w: Array) -> Dictionary:
	var mod = run.get("combat_modifier")
	var hp_cur := int(run.get("player_hp"))
	var hp_max := int(run.get("player_max_hp"))
	if mod != null and is_instance_valid(mod):
		return {
			"hp": hp_cur,
			"max_hp": hp_max + int(mod.get("item_max_hp")),
			"atk_pct": roundi(float(mod.get("atk_mult")) * 100.0),
			"atk_spd_pct": roundi(float(mod.get("atk_speed_mult")) * 100.0),
			"move_spd_pct": roundi(float(mod.get("move_speed_mult")) * 100.0),
			"crit_pct": roundi(float(mod.get("crit_chance")) * 100.0),
			"crit_dmg_pct": roundi(float(mod.get("crit_dmg")) * 100.0),
			"stamina_bonus": roundi(float(mod.get("max_stamina_bonus"))),
			"dr_pct": roundi(float(mod.get("damage_reduction")) * 100.0),
			"lifesteal_pct": roundi(float(mod.get("lifesteal_ratio")) * 100.0),
			"max_passive": int(mod.get("max_passive")),
		}

	# Tính trực tiếp khi đang ở Shop (chưa vào combat)
	var bonuses: Dictionary = run.get("stat_bonuses")
	var atk := float(bonuses.get("atk_pct", 0.0))
	var spd := float(bonuses.get("atk_speed_pct", 0.0))
	var mspd := float(bonuses.get("move_speed_pct", 0.0))
	var crit := float(bonuses.get("crit_rate", 0.0))
	var cdmg := float(bonuses.get("crit_dmg", 0.0))
	var stam := float(bonuses.get("max_stamina", 0.0))
	var dr := float(bonuses.get("damage_reduction", 0.0))
	var item_hp := 0.0
	var ls := 0.0

	var cw := StringName(String(run.get("current_weapon")))
	var all_items: Dictionary = run.get("weapon_items")
	var has_omni := bool(run.call("has_augment", "omni_weapon"))
	for w in unlocked_w:
		var ratio := 1.0 if w == cw else (0.3 if has_omni else 0.0)
		if ratio <= 0.0:
			continue
		for it in all_items.get(w, []):
			if not (it is Dictionary):
				continue
			var id := String(it.get("id", ""))
			var mult := Rules.star_mult(int(it.get("star", 1))) * ratio
			var def: Resource = Catalog.item(id)
			if def == null:
				continue
			atk += float(def.base_stats.get("atk_pct", 0.0)) * mult
			spd += float(def.base_stats.get("atk_speed_pct", 0.0)) * mult
			mspd += float(def.base_stats.get("move_speed_pct", 0.0)) * mult
			crit += float(def.base_stats.get("crit_rate", 0.0)) * mult
			cdmg += float(def.base_stats.get("crit_dmg", 0.0)) * mult
			stam += float(def.base_stats.get("max_stamina", 0.0)) * mult
			item_hp += float(def.base_stats.get("max_hp", 0.0)) * mult
			if w == cw and _tag_matches(id, cw):
				var star := int(it.get("star", 1))
				if id == "badge_endurance" and star - 1 < def.effect_params.get("reduction", []).size():
					dr += float(def.effect_params.reduction[star - 1])
				elif id == "vampiric_blade" and star - 1 < def.effect_params.get("ratio", []).size():
					ls += float(def.effect_params.ratio[star - 1])

	var e_item = run.get("echo_item")
	if e_item is Dictionary:
		var eid := String(e_item.get("id", ""))
		if ECHO_DEFENSIVE_ITEMS.has(eid):
			var edef: Resource = Catalog.item(eid)
			var estar := int(e_item.get("star", 1))
			if edef != null:
				item_hp += float(edef.base_stats.get("max_hp", 0.0)) * Rules.star_mult(estar) * 0.5
				if eid == "badge_endurance" and estar - 1 < edef.effect_params.get("reduction", []).size():
					dr += float(edef.effect_params.reduction[estar - 1]) * 0.5
				elif eid == "vampiric_blade" and estar - 1 < edef.effect_params.get("ratio", []).size():
					ls += float(edef.effect_params.ratio[estar - 1]) * 0.5

	for sid in run.get("sub_echoes"):
		var sdef: Resource = Catalog.echo(String(sid))
		if sdef != null and "passive_stats" in sdef:
			atk += float(sdef.passive_stats.get("atk_pct", 0.0))
			spd += float(sdef.passive_stats.get("atk_speed_pct", 0.0))
			mspd += float(sdef.passive_stats.get("move_speed_pct", 0.0))
			crit += float(sdef.passive_stats.get("crit_rate", 0.0))
			dr += float(sdef.passive_stats.get("damage_reduction", 0.0))

	if bool(run.call("has_augment", "root_aegis")):
		dr += 0.10
	if bool(run.call("has_augment", "enduring_gladiator")):
		stam += 30.0

	return {
		"hp": hp_cur,
		"max_hp": hp_max + roundi(item_hp),
		"atk_pct": roundi((1.0 + atk) * 100.0),
		"atk_spd_pct": roundi(maxf(1.0 + spd, 0.2) * 100.0),
		"move_spd_pct": roundi((1.0 + mspd) * 100.0),
		"crit_pct": roundi(clampf(crit, 0.0, 1.0) * 100.0),
		"crit_dmg_pct": roundi((1.5 + cdmg + maxf(crit - 1.0, 0.0) * 1.0) * 100.0),
		"stamina_bonus": roundi(stam),
		"dr_pct": roundi(clampf(dr, 0.0, 0.75) * 100.0),
		"lifesteal_pct": roundi(ls * 100.0),
		"max_passive": 30 if bool(run.call("has_augment", "endless_passive")) else 20,
	}


# --- 3. Hàng ngang 10 ô Kho Dự Bị (chỉ Icon + Sao) + Bán nhanh ------------------------------

func _build_bench_strip(run: Node, editable: bool, k: float) -> CenterContainer:
	var cc := CenterContainer.new()
	var panel := PanelContainer.new()
	var sb := UITheme.make_panel_style(Color(0.045, 0.068, 0.065, 0.88), Color(0.32, 0.38, 0.35, 0.65), 1, 10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	panel.add_theme_stylebox_override(&"panel", sb)
	cc.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", roundi(6.0 * k))
	panel.add_child(hb)

	var bench: Array = run.get("bench_items")
	var slot_px := roundf(52.0 * minf(k, 1.24))
	for i in Rules.BENCH_SIZE:
		var it = bench[i] if i < bench.size() else null
		var loc := {"zone": "bench", "index": i}
		var b := _make_item_slot_button(
			"Bench_%d" % i,
			it, loc, editable,
			Vector2(slot_px, slot_px), false, "",
			func() -> void: _on_bench(i),
			true
		)
		hb.add_child(b)
	return cc


# --- 4. Thanh Vàng/Lãi/Chuỗi + Dock Shop ĐTCL neo đáy ----------------------------------------

func _build_tft_dock_block(run: Node, s: int, r: int, gold_now: int, augments: Array, editable: bool, k: float) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override(&"separation", 0)

	# 4a. Thanh Vàng nổi neo giữa đỉnh Dock
	var eco_cc := CenterContainer.new()
	wrap.add_child(eco_cc)

	var eco_pill := PanelContainer.new()
	var esb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD, 1, 10)
	esb.corner_radius_bottom_left = 0
	esb.corner_radius_bottom_right = 0
	esb.content_margin_left = 14
	esb.content_margin_right = 14
	esb.content_margin_top = 3
	esb.content_margin_bottom = 3
	eco_pill.add_theme_stylebox_override(&"panel", esb)
	eco_cc.add_child(eco_pill)

	var ehb := HBoxContainer.new()
	ehb.add_theme_constant_override(&"separation", 12)
	eco_pill.add_child(ehb)

	var g_box := HBoxContainer.new()
	g_box.add_theme_constant_override(&"separation", 5)
	g_box.add_child(UITheme.create_icon("coin", Vector2(16, 16), UITheme.COLOR_GOLD_BRIGHT))
	var g_lbl := _small(str(gold_now), UITheme.COLOR_GOLD_BRIGHT, 14, true)
	g_lbl.name = "GoldLabel"
	g_box.add_child(g_lbl)

	var locked_int := Rules.interest_locked_for(augments)
	var cap_int := Rules.interest_cap_for(augments)
	var interest := int(run.call("current_interest"))
	var max_pips := clampi(cap_int / 10, 0, 10)
	var pip_str := "Khóa" if locked_int else ("●".repeat(clampi(interest, 0, max_pips)) + "○".repeat(maxi(max_pips - interest, 0)))
	g_box.add_child(_small(pip_str, UITheme.COLOR_GOLD if not locked_int else UITheme.COLOR_TEXT_MUTED, 11, false))
	var boss_next := bool(run.call("is_boss_round"))
	var next_base := Rules.boss_reward(s) if boss_next else Rules.round_reward(s)
	var ws := int(run.get("win_streak"))
	var sb_bonus := Rules.streak_bonus(ws)
	eco_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	eco_pill.tooltip_text = "Kinh tế cuối trận:\n• Lương: +%dG\n• Lãi: +%dG%s\n• Chuỗi thắng (×%d): +%dG" % [
		next_base, interest, " (Khóa)" if locked_int else " (Trần +%dG)" % max_pips, ws, sb_bonus]
	ehb.add_child(g_box)

	var st_box := HBoxContainer.new()
	st_box.add_theme_constant_override(&"separation", 4)
	st_box.add_child(UITheme.create_icon("streak_flame", Vector2(15, 15), Color("#FF8B47")))
	st_box.add_child(_small(str(ws), Color("#FFAE6D"), 13, true))
	ehb.add_child(st_box)

	if last_merge_text != "":
		ehb.add_child(_small(last_merge_text, UITheme.COLOR_SUCCESS, 12, true))

	# 4b. Khung Dock Shop ĐTCL chính
	var vp_x := get_viewport_rect().size.x
	if vp_x <= 10.0:
		vp_x = 1152.0
	var dock_w := minf(vp_x - 24.0, roundf(1128.0 * minf(k, 1.24)))
	var dock := PanelContainer.new()
	dock.custom_minimum_size = Vector2(dock_w, roundf(138.0 * minf(k, 1.18)))
	var dsb := UITheme.make_panel_style(UITheme.COLOR_BG_DEEP, UITheme.COLOR_GOLD, 2, 10)
	dsb.content_margin_left = 10
	dsb.content_margin_right = 10
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	dock.add_theme_stylebox_override(&"panel", dsb)
	wrap.add_child(dock)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 10)
	dock.add_child(hb)

	# Trái: Cấp, EXP bar, Tỉ lệ, Mua EXP [F] (xanh lam), Đổi Lại [D] (vàng đồng)
	var ctrl_col := VBoxContainer.new()
	ctrl_col.custom_minimum_size = Vector2(roundf(182.0 * minf(k, 1.18)), 0)
	ctrl_col.add_theme_constant_override(&"separation", 4)
	hb.add_child(ctrl_col)

	var lv := int(run.get("shop_level"))
	var exp_cur := int(run.get("shop_exp"))
	var exp_need := Rules.shop_exp_to_next(lv)

	var lv_hb := HBoxContainer.new()
	lv_hb.add_child(_small("Lv.%d" % lv, UITheme.COLOR_GOLD_BRIGHT, 14, true))
	var exp_lbl := _small("MAX" if lv >= Rules.SHOP_MAX_LEVEL else "%d/%d" % [exp_cur, exp_need], UITheme.COLOR_TEXT_MUTED, 11)
	exp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv_hb.add_child(exp_lbl)
	ctrl_col.add_child(lv_hb)

	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, 5)
	pb.show_percentage = false
	pb.max_value = maxf(float(exp_need), 1.0)
	pb.value = float(exp_need) if lv >= Rules.SHOP_MAX_LEVEL else float(exp_cur)
	pb.add_theme_stylebox_override(&"background", UITheme.make_panel_style(Color(0.025, 0.04, 0.04, 0.9), Color(0.25, 0.3, 0.28, 0.4), 1, 2))
	pb.add_theme_stylebox_override(&"fill", UITheme.make_panel_style(Color("#4BA3E3"), Color(0, 0, 0, 0), 0, 2))
	ctrl_col.add_child(pb)

	var odds: Array = Rules.shop_level_odds(lv)
	var odds_row := HBoxContainer.new()
	odds_row.add_theme_constant_override(&"separation", 8)
	for oi in 4:
		odds_row.add_child(_small("%d%%" % roundi(float(odds[oi]) * 100.0), UITheme.rarity_color(oi), 10, true))
	ctrl_col.add_child(odds_row)

	var exp_cost := int(run.call("buy_exp_cost"))
	var buy_exp := make_button("Mua EXP · %dG [F]" % exp_cost, false, Vector2(0, 32), 12)
	buy_exp.name = "BuyExpButton"
	buy_exp.disabled = not editable or lv >= Rules.SHOP_MAX_LEVEL or gold_now < exp_cost
	UITheme.apply_button_styles(buy_exp, Color(0.11, 0.24, 0.36, 0.96), Color("#58B2EE"), 6)
	buy_exp.pressed.connect(_on_buy_exp)
	ctrl_col.add_child(buy_exp)

	var free_tk := int(run.get("reroll_free_tokens"))
	var reroll := make_button("Miễn Phí (%d) [D]" % free_tk if free_tk > 0 else "Đổi Lại · %dG [D]" % Rules.REROLL_COST, false, Vector2(0, 32), 12)
	reroll.name = "RerollButton"
	reroll.disabled = not editable or (free_tk <= 0 and gold_now < Rules.REROLL_COST)
	UITheme.apply_button_styles(reroll, Color(0.28, 0.20, 0.08, 0.96), UITheme.COLOR_GOLD, 6)
	reroll.pressed.connect(_on_reroll)
	ctrl_col.add_child(reroll)

	# Giữa: Vùng 5 Thẻ Shop + Lớp phủ THẢ ĐỂ BÁN khi đang kéo đồ
	var drop_zone := ShopSellDropZone.new()
	drop_zone.name = "ShopSellDropZone"
	drop_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop_zone.allow_edit = editable
	drop_zone.on_drop_cb = _on_slot_drop
	hb.add_child(drop_zone)

	var offers_row := HBoxContainer.new()
	offers_row.name = "Offers"
	offers_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	offers_row.add_theme_constant_override(&"separation", 8)
	drop_zone.add_child(offers_row)

	var offers: Array = run.get("locked_shop_offers")
	for i in offers.size():
		offers_row.add_child(_build_tft_offer_card(run, i, offers[i], gold_now, editable))

	var veil := PanelContainer.new()
	veil.name = "SellDropOverlay"
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.visible = false
	veil.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0.36, 0.07, 0.07, 0.88), UITheme.COLOR_DANGER, 2, 8))
	var v_cc := CenterContainer.new()
	v_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v_lbl := _small("THẢ ĐỂ BÁN (+0G)", Color(1.0, 0.92, 0.88), 18, true)
	v_cc.add_child(v_lbl)
	veil.add_child(v_cc)
	drop_zone.add_child(veil)
	drop_zone.sell_veil = veil
	drop_zone.sell_label = v_lbl

	# Phải: Nút Chiến Trận / Boss gọn sạch
	var start_txt := ("Vào Phòng Boss: %s" % String(run.call("boss_name", s))) if boss_next else ("Chiến trận %d-%d" % [s, r])
	if not editable:
		start_txt = "Đang Trong Trận"
	var start := make_button(start_txt, true, Vector2(roundf(152.0 * minf(k, 1.18)), 0), 14)
	start.name = "StartButton"
	start.size_flags_vertical = Control.SIZE_EXPAND_FILL
	start.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start.disabled = not editable
	start.tooltip_text = "Lương cơ bản sau trận: +%dG + Lãi (+%dG) + Chuỗi (+%dG)" % [next_base, interest, sb_bonus]
	start.pressed.connect(_on_start)
	hb.add_child(start)

	return wrap


func _build_tft_offer_card(run: Node, idx: int, o: Dictionary, gold_now: int, editable: bool) -> Control:
	var sold := bool(o.get("sold", false))
	var locked := bool(o.get("locked", false))
	var cost := int(o.get("cost", 0))
	var rarity := int(o.get("rarity", 0))
	var rcol := UITheme.rarity_color(rarity)
	var id := String(o.get("id", ""))
	var kind := String(o.get("kind", ""))

	var own_count := int(run.call("count_owned_copies", id)) if kind == "item" else 0
	var merge_up := not sold and own_count >= 2
	var merge_pair := not sold and own_count == 1
	var meta := _describe_offer(o)

	var holder := Control.new()
	holder.name = "OfferCard_%d" % idx
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var offer_btn := OfferCardButton.new()
	offer_btn.name = "Offer_%d" % idx
	offer_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	offer_btn.clip_contents = true
	offer_btn.disabled = not editable or sold or gold_now < cost
	offer_btn.tooltip_text = String(meta.tooltip)
	offer_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if offer_btn.disabled else Control.CURSOR_POINTING_HAND

	var border_col := Color("#FFE26A") if merge_up else (UITheme.COLOR_ECHO_CYAN if locked else rcol)
	var bg_col := Color(0.03, 0.05, 0.07, 0.45) if sold else Color(rcol.r * 0.14 + 0.03, rcol.g * 0.14 + 0.06, rcol.b * 0.14 + 0.09, 0.96)
	UITheme.apply_button_styles(offer_btn, bg_col, border_col if not sold else Color(0.22, 0.28, 0.30, 0.4), 8)
	offer_btn.pressed.connect(_on_buy.bind(idx))
	offer_btn.set_meta("hover_kind", "offer")
	offer_btn.set_meta("hover_offer", o.duplicate())
	offer_btn.set_meta("hover_own_count", own_count)
	offer_btn.mouse_entered.connect(_on_offer_mouse_entered.bind(offer_btn, o.duplicate(), own_count))
	offer_btn.mouse_exited.connect(_hide_hover_tooltip)
	holder.add_child(offer_btn)

	if not sold:
		var sheen_rect := ColorRect.new()
		sheen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		sheen_rect.color = Color.WHITE
		var sheen_mat := UIFx.make_sheen_material(rcol, border_col, 0.36 if merge_up else 0.24, float(idx) * 0.19, 0.22, 0.30)
		sheen_rect.material = sheen_mat
		offer_btn.add_child(sheen_rect)
		if merge_up:
			offer_btn.add_child(UIFx.make_merge_shimmer_overlay(Color("#FFB830"), 0.88))
		offer_btn.mouse_entered.connect(func() -> void: sheen_mat.set_shader_parameter("glow_intensity", 0.56))
		offer_btn.mouse_exited.connect(func() -> void: sheen_mat.set_shader_parameter("glow_intensity", 0.36 if merge_up else 0.24))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override(&"separation", 2)
	offer_btn.add_child(vb)

	# Dải trên: Tag + Huy hiệu Gộp (chừa góc phải cho nút Lock nhỏ)
	var top_pad := MarginContainer.new()
	top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_pad.add_theme_constant_override(&"margin_left", 6)
	top_pad.add_theme_constant_override(&"margin_right", 31)
	top_pad.add_theme_constant_override(&"margin_top", 5)
	var top_hb := HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_theme_constant_override(&"separation", 4)
	var tag_lbl := _small(String(meta.tag), meta.tag_color, 10, true)
	tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(tag_lbl)
	if merge_up:
		top_hb.add_child(_small("★↑", Color("#FFE66B"), 11, true))
	elif merge_pair:
		top_hb.add_child(_small("×2", UITheme.COLOR_GOLD, 10, true))
	top_pad.add_child(top_hb)
	vb.add_child(top_pad)

	# Giữa thẻ: với Chỉ số hiện Icon + Giá trị tăng (vd: Tim + "Máu +45"), loại khác hiện Icon lớn
	var icon_tint := rcol if not sold else Color(0.4, 0.44, 0.42)
	if kind == "stat":
		var stat_vb := VBoxContainer.new()
		stat_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stat_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stat_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		stat_vb.add_theme_constant_override(&"separation", 2)
		var sic := CenterContainer.new()
		sic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sic.add_child(UITheme.create_icon(String(meta.icon), Vector2(38, 38), icon_tint))
		stat_vb.add_child(sic)
		var stat_lbl := _small(
			String(meta.get("stat_summary", meta.name)),
			rcol.lightened(0.45) if not sold else Color(0.5, 0.54, 0.52),
			12,
			true
		)
		stat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_vb.add_child(stat_lbl)
		vb.add_child(stat_vb)
	else:
		var icon_cc := CenterContainer.new()
		icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		icon_cc.add_child(UITheme.create_icon(String(meta.icon), Vector2(46, 46), icon_tint))
		vb.add_child(icon_cc)

	# Dải chân thẻ kiểu ĐTCL: Tên ngắn (hoặc phẩm chất cho Thẻ Chỉ số) + Giá G
	var foot := PanelContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := UITheme.make_panel_style(Color(0.025, 0.035, 0.035, 0.92), Color(0, 0, 0, 0), 0, 6)
	fsb.corner_radius_top_left = 0
	fsb.corner_radius_top_right = 0
	fsb.content_margin_left = 6
	fsb.content_margin_right = 6
	fsb.content_margin_top = 3
	fsb.content_margin_bottom = 4
	foot.add_theme_stylebox_override(&"panel", fsb)
	var fhb := HBoxContainer.new()
	fhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fhb.add_theme_constant_override(&"separation", 4)
	var foot_txt := String(meta.get("footer_name", meta.name))
	var foot_col := (meta.get("footer_color", UITheme.COLOR_TEXT) as Color) if not sold else Color(0.5, 0.54, 0.52)
	var name_lbl := _small(foot_txt, foot_col, 11, true)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	fhb.add_child(name_lbl)
	if sold:
		fhb.add_child(_small("ĐÃ MUA", Color(0.5, 0.54, 0.52), 10, true))
	else:
		fhb.add_child(_small("%dG" % cost, UITheme.COLOR_GOLD_BRIGHT if gold_now >= cost else UITheme.COLOR_DANGER, 11, true))
	foot.add_child(fhb)
	vb.add_child(foot)

	# Nút khóa icon nhỏ ở góc trên-phải thẻ
	var lock_b := Button.new()
	lock_b.name = "Lock_%d" % idx
	lock_b.anchor_left = 1.0
	lock_b.anchor_right = 1.0
	lock_b.offset_left = -26.0
	lock_b.offset_top = 3.0
	lock_b.offset_right = -3.0
	lock_b.offset_bottom = 25.0
	lock_b.disabled = not editable or sold
	lock_b.tooltip_text = "Bỏ khóa ô" if locked else "Khóa ô này qua vòng sau"
	lock_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not lock_b.disabled else Control.CURSOR_ARROW
	UITheme.apply_button_styles(
		lock_b,
		Color(0.08, 0.22, 0.28, 0.96) if locked else Color(0.05, 0.08, 0.075, 0.78),
		UITheme.COLOR_ECHO_CYAN if locked else Color(0.4, 0.44, 0.42, 0.5), 5
	)
	var lic := UITheme.create_icon("lock_closed" if locked else "lock_open", Vector2(14, 14), UITheme.COLOR_ECHO_CYAN if locked else UITheme.COLOR_TEXT_MUTED)
	lic.position = Vector2(4, 4)
	lock_b.add_child(lic)
	lock_b.pressed.connect(_on_toggle_lock.bind(idx))
	holder.add_child(lock_b)

	return holder


# --- Trợ giúp ô Item tinh gọn (chỉ Icon + Sao + ! lệch Tag) -----------------------------------

func _make_item_slot_button(node_name: String, item: Variant, loc: Dictionary, allow_edit: bool,
		min_sz: Vector2, mismatch: bool, empty_txt: String, on_press: Callable, compact_icon_only: bool = true) -> Button:
	var btn := DraggableSlotButton.new()
	btn.name = node_name
	btn.custom_minimum_size = min_sz
	btn.slot_loc = loc
	btn.allow_edit = allow_edit
	btn.on_drop_cb = _on_slot_drop
	btn.on_quick_sell_cb = _on_quick_sell
	btn.on_drag_started_cb = _hide_hover_tooltip
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if allow_edit else Control.CURSOR_ARROW
	btn.pressed.connect(on_press)

	var is_sel := (not selected_loc.is_empty() and String(selected_loc.get("zone", "")) == String(loc.get("zone", ""))
		and int(selected_loc.get("index", -9)) == int(loc.get("index", -1))
		and String(selected_loc.get("weapon", "")) == String(loc.get("weapon", "")))

	if item is Dictionary:
		var id := String(item.get("id", ""))
		var star := int(item.get("star", 1))
		var def: Resource = Catalog.item(id)
		var rcol := UITheme.rarity_color(int(def.rarity) if def != null else 0)
		btn.has_item = true
		btn.drag_icon_id = id
		btn.drag_tint = rcol
		btn.sell_value = Rules.sell_price(int(def.cost) if def != null else 0, star)
		var bcol := UITheme.COLOR_ECHO_CYAN if is_sel else (Color("#FFB347") if mismatch else rcol)
		UITheme.apply_button_styles(btn, Color(rcol.r * 0.16, rcol.g * 0.16, rcol.b * 0.16, 0.94), bcol, 8)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override(&"separation", 1)
		btn.add_child(vb)

		var ic_sz := Vector2(28, 28) if compact_icon_only else Vector2(34, 34)
		var ic_cc := CenterContainer.new()
		ic_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_cc.add_child(UITheme.create_icon(id, ic_sz, rcol))
		vb.add_child(ic_cc)

		var star_lbl := _small("★".repeat(star), Color("#FFE27A"), 10, true)
		star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(star_lbl)

		if mismatch:
			var warn := _small("!", Color("#FF9D4D"), 13, true)
			warn.anchor_left = 1.0
			warn.anchor_right = 1.0
			warn.offset_left = -12.0
			warn.offset_right = -2.0
			warn.offset_top = 0.0
			btn.add_child(warn)

		var zone := String(loc.get("zone", ""))
		var echo_mode := ""
		if zone == "echo":
			echo_mode = "defensive" if ECHO_DEFENSIVE_ITEMS.has(id) else "offensive"
		var tip := "%s %s (%s · Bán +%dG)\n%s\n(Chuột phải để Bán nhanh)" % [
			String(def.display_name) if def != null else id, "★".repeat(star),
			UITheme.rarity_name(int(def.rarity) if def != null else 0), btn.sell_value,
			String(def.description) if def != null else ""]
		if mismatch:
			tip += "\n⚠ LỆCH TAG: Chỉ nhận chỉ số nền, không kích hoạt nội tại!"
		btn.tooltip_text = tip
		var hover_opts := {
			"from_shop": false,
			"gold_value": btn.sell_value,
			"tag_mismatch": mismatch,
			"echo_mode": echo_mode,
			"editable": allow_edit,
			"prefer_above": zone == "bench",
		}
		btn.set_meta("hover_kind", "item")
		btn.set_meta("hover_id", id)
		btn.set_meta("hover_star", star)
		btn.set_meta("hover_opts", hover_opts)
		btn.mouse_entered.connect(_on_item_mouse_entered.bind(btn, id, star, hover_opts))
		btn.mouse_exited.connect(_hide_hover_tooltip)
	else:
		btn.has_item = false
		var empty_border := Color("#55C8A0") if (selected_bench >= 0 or not selected_loc.is_empty()) else Color(0.28, 0.36, 0.40, 0.65)
		UITheme.apply_button_styles(btn, Color(0.035, 0.075, 0.11, 0.78), empty_border, 8)
		btn.text = empty_txt
		btn.add_theme_font_size_override(&"font_size", 10)
		btn.add_theme_color_override(&"font_color", UITheme.COLOR_TEXT_MUTED)
		btn.disabled = not allow_edit and String(loc.get("zone", "")) != "bench"

	return btn


func _resolve_selected_item(run: Node) -> Variant:
	if selected_loc.is_empty():
		return null
	var z := String(selected_loc.get("zone", ""))
	if z == "bench":
		var bench: Array = run.get("bench_items")
		var i := int(selected_loc.get("index", -1))
		return bench[i] if (i >= 0 and i < bench.size()) else null
	elif z == "weapon":
		var w := StringName(String(selected_loc.get("weapon", "")))
		var i := int(selected_loc.get("index", -1))
		var arr: Array = (run.get("weapon_items") as Dictionary).get(w, [])
		return arr[i] if (i >= 0 and i < arr.size()) else null
	elif z == "echo":
		return run.get("echo_item")
	return null


func _format_stat_card_summary(def: Resource, rarity: int) -> String:
	if def == null or not def.has_method("stats_for"):
		return "+?"
	var st: Dictionary = def.call("stats_for", rarity)
	match String(def.id):
		"stat_max_hp":
			return "Máu +%d" % roundi(float(st.get("max_hp", 0)))
		"stat_atk":
			return "Tấn Công +%d%%" % roundi(float(st.get("atk_pct", 0.0)) * 100.0)
		"stat_atk_speed":
			return "Tốc Đánh +%d%%" % roundi(float(st.get("atk_speed_pct", 0.0)) * 100.0)
		"stat_crit_rate":
			return "TL Chí Mạng +%d%%" % roundi(float(st.get("crit_rate", 0.0)) * 100.0)
		"stat_crit_dmg":
			return "ST Chí Mạng +%d%%" % roundi(float(st.get("crit_dmg", 0.0)) * 100.0)
		"stat_move_stamina":
			return "Tốc +%d%% · TL +%d" % [
				roundi(float(st.get("move_speed_pct", 0.0)) * 100.0),
				roundi(float(st.get("max_stamina", 0)))
			]
		"stat_passive":
			return "Nội Tại +%d%%" % roundi(float(st.get("passive_gain_pct", 0.0)) * 100.0)
	return String(def.display_name)


func _describe_offer(o: Dictionary) -> Dictionary:
	var id := String(o.get("id", ""))
	match String(o.get("kind", "")):
		"item":
			var d: Resource = Catalog.item(id)
			var tag_str := String(d.tags[0]) if d != null and not d.tags.is_empty() else "universal"
			var tinfo := UITheme.tag_label_and_color(tag_str)
			return {
				"name": String(d.display_name) if d != null else id,
				"icon": id,
				"tag": String(tinfo.text),
				"tag_color": tinfo.color,
				"tooltip": "%s (%s)\n%s" % [String(d.display_name) if d != null else id, String(tinfo.text), String(d.description) if d != null else ""],
			}
		"stat":
			var d: Resource = Catalog.stat_card(id)
			var rarity := int(o.get("rarity", 0))
			var summary := _format_stat_card_summary(d, rarity)
			var r_name := UITheme.rarity_name(rarity)
			var r_col := UITheme.rarity_color(rarity).lightened(0.24)
			return {
				"name": String(d.display_name) if d != null else id,
				"stat_summary": summary,
				"footer_name": r_name,
				"footer_color": r_col,
				"icon": id,
				"tag": "Chỉ Số",
				"tag_color": Color("#79F2A8"),
				"tooltip": "%s (%s · %s)\n%s" % [
					String(d.display_name) if d != null else id,
					r_name,
					summary,
					String(d.description) if d != null else ""
				],
			}
		"talent":
			var w := StringName(id)
			var td: Resource = Catalog.talent(w)
			var lv := int(erm().get("weapon_talents").get(w, 0)) if erm() != null else 0
			var desc := String(td.tier_descriptions[lv]) if td != null and lv < td.tier_descriptions.size() else ""
			return {
				"name": "TP %s (%d/5)" % [weapon_name(w), lv + 1],
				"icon": String(w),
				"tag": "Thiên Phú",
				"tag_color": UITheme.COLOR_GOLD_BRIGHT,
				"tooltip": "Thiên Phú %s Mốc %d:\n%s" % [weapon_name(w), lv + 1, desc],
			}
	return {"name": id, "icon": id, "tag": "", "tag_color": Color.WHITE, "tooltip": id}


# --- Tương tác ---------------------------------------------------------------------------------

func _on_buy_exp() -> bool:
	var run := erm()
	if run == null or not bool(run.call("buy_exp")):
		return false
	Vfx.sfx(&"buy")
	refresh()
	var exp_btn := find_child("BuyExpButton", true, false) as Control
	if exp_btn != null and is_inside_tree():
		UIFx.spawn_spark_burst(self, exp_btn.get_global_rect().get_center(), Color("#54A8FF"), 10)
	return true


func _on_reroll() -> bool:
	var run := erm()
	if run == null or not bool(run.call("reroll_shop")):
		return false
	refresh()
	var rr_btn := find_child("RerollShopButton", true, false) as Control
	if rr_btn != null and is_inside_tree():
		UIFx.spawn_spark_burst(self, rr_btn.get_global_rect().get_center(), UITheme.COLOR_GOLD_BRIGHT, 10)
	return true


func _on_toggle_lock(i: int) -> void:
	var run := erm()
	if run != null and bool(run.call("toggle_offer_lock", i)):
		refresh()


func _on_buy(i: int) -> void:
	var run := erm()
	if run == null:
		return
	last_merge_text = ""
	if bool(run.call("buy_offer", i)):
		Vfx.sfx(&"buy")
		selected_bench = -1
		selected_loc.clear()
		inventory_changed.emit()
		refresh()


func _sfx_equip() -> void:
	Sfx.play(&"weapon_switch", -3.5, 0.06, 1.08)


func _sfx_unequip() -> void:
	Sfx.play(&"weapon_switch", -3.5, 0.06, 0.95)


func _on_bench(i: int) -> void:
	var run := erm()
	if run == null or _is_read_only(run):
		return
	var bench: Array = run.get("bench_items")
	if not selected_loc.is_empty():
		var src_z := String(selected_loc.get("zone", ""))
		if src_z == "weapon" or src_z == "echo":
			if bool(run.call("swap_or_move_item", selected_loc, {"zone": "bench", "index": i})):
				selected_bench = -1
				selected_loc.clear()
				_sfx_unequip()
				inventory_changed.emit()
				refresh()
				return
	selected_bench = -1 if selected_bench == i else i
	if selected_bench >= 0 and selected_bench < bench.size():
		selected_loc = {"zone": "bench", "index": i}
	else:
		selected_bench = -1
		selected_loc.clear()
	refresh()


func _on_weapon_slot(w: StringName, i: int) -> void:
	var run := erm()
	if run == null or _is_read_only(run):
		return
	var slots: Array = (run.get("weapon_items") as Dictionary).get(w, [])
	if not selected_loc.is_empty():
		var dst := {"zone": "weapon", "weapon": w, "index": i}
		if String(selected_loc.get("zone", "")) == "weapon" and selected_loc.get("weapon") == w and int(selected_loc.get("index", -1)) == i:
			if bool(run.call("unequip_to_bench", w, i)):
				selected_bench = -1
				selected_loc.clear()
				_sfx_unequip()
				inventory_changed.emit()
				refresh()
				return
		elif bool(run.call("swap_or_move_item", selected_loc, dst)):
			selected_bench = -1
			selected_loc.clear()
			_sfx_equip()
			inventory_changed.emit()
			refresh()
			return
	if selected_loc.is_empty() and i < slots.size() and slots[i] != null:
		if bool(run.call("unequip_to_bench", w, i)):
			selected_bench = -1
			selected_loc.clear()
			_sfx_unequip()
			inventory_changed.emit()
		else:
			selected_bench = -1
			selected_loc = {"zone": "weapon", "weapon": w, "index": i}
		refresh()


func _on_echo_item_slot() -> void:
	var run := erm()
	if run == null or _is_read_only(run):
		return
	if not selected_loc.is_empty():
		var sz := String(selected_loc.get("zone", ""))
		if sz == "echo":
			if bool(run.call("unequip_echo")):
				selected_bench = -1
				selected_loc.clear()
				_sfx_unequip()
				inventory_changed.emit()
				refresh()
				return
		elif bool(run.call("swap_or_move_item", selected_loc, {"zone": "echo", "index": 0})):
			selected_bench = -1
			selected_loc.clear()
			_sfx_equip()
			inventory_changed.emit()
			refresh()
			return
	elif run.get("echo_item") != null:
		if bool(run.call("unequip_echo")):
			selected_bench = -1
			selected_loc.clear()
			_sfx_unequip()
			inventory_changed.emit()
		else:
			selected_bench = -1
			selected_loc = {"zone": "echo", "index": 0}
		refresh()


func _on_equip_weapon(w: StringName) -> void:
	var run := erm()
	if run == null or _is_read_only(run):
		return
	if bool(run.call("set_current_weapon", w)):
		inventory_changed.emit()
		refresh()


func _on_swap_main_echo(sid: String) -> void:
	var run := erm()
	if run != null and bool(run.call("set_main_echo", sid)):
		inventory_changed.emit()
		refresh()


func _on_slot_drop(src_loc: Dictionary, dst_loc: Dictionary, is_sell: bool) -> void:
	var run := erm()
	if run == null or _is_read_only(run) or src_loc.is_empty():
		return
	if is_sell:
		_sell_loc(run, src_loc)
		return
	if bool(run.call("swap_or_move_item", src_loc, dst_loc)):
		selected_bench = -1
		selected_loc.clear()
		_sfx_equip()
		inventory_changed.emit()
		refresh()


func _on_quick_sell(loc: Dictionary) -> void:
	var run := erm()
	if run == null or _is_read_only(run) or loc.is_empty():
		return
	_sell_loc(run, loc)


func _sell_loc(run: Node, loc: Dictionary) -> void:
	var sold_val := int(run.call("sell_equipped_item", loc))
	if sold_val > 0:
		selected_bench = -1
		selected_loc.clear()
		Sfx.play(&"pickup_material", -2.0, 0.05, 0.85)
		inventory_changed.emit()
		refresh()


func _on_sell() -> void:
	var run := erm()
	if run == null or _is_read_only(run) or selected_loc.is_empty():
		return
	_sell_loc(run, selected_loc)


func _on_start() -> void:
	start_requested.emit()


func _tag_matches(item_id: String, weapon: StringName) -> bool:
	var def: Resource = Catalog.item(item_id)
	if def == null or not ("tags" in def) or def.tags.is_empty():
		return true
	return Rules.item_effect_active_for_weapon(def.tags, weapon)


func _on_items_merged(events: Array) -> void:
	if events.is_empty():
		return
	var parts: Array[String] = []
	for ev in events:
		if not (ev is Dictionary):
			continue
		var z := String(ev.get("zone", ""))
		if z == "weapon":
			active_tab = "weapons"
		elif z == "echo" and active_tab != "weapons":
			active_tab = "echo"
		var def: Resource = Catalog.item(String(ev.get("id", "")))
		parts.append("✦ Gộp %s %d★!" % [String(def.display_name) if def != null else String(ev.get("id", "")), int(ev.get("star", 2))])
		_pending_flash.append(ev)
	last_merge_text = " ".join(parts)


func _flash_merged_slots() -> void:
	if _pending_flash.is_empty():
		return
	var max_star := 2
	for ev in _pending_flash:
		max_star = maxi(max_star, int(ev.get("star", 2)))
		var slot_btn: Button = null
		match String(ev.get("zone", "")):
			"weapon":
				var arr := find_children("Slot_%s_*" % String(ev.get("key", "")), "Button", true, false)
				for b in arr:
					if b.tooltip_text.contains(String(Catalog.item(String(ev.get("id", ""))).display_name)):
						slot_btn = b as Button
						break
			"echo":
				slot_btn = find_child("EchoItemSlot", true, false) as Button
			"bench":
				slot_btn = find_child("Bench_%d" % int(ev.get("key", 0)), true, false) as Button
		if slot_btn != null:
			Vfx.star_flash(slot_btn, int(ev.get("star", 2)))
			if is_inside_tree():
				UIFx.spawn_spark_burst(self, slot_btn.get_global_rect().get_center(), UITheme.COLOR_GOLD_BRIGHT, 16)
	Vfx.sfx(&"star_up", 1.15 if max_star >= 3 else 1.0)
	_pending_flash.clear()


func _ensure_hover_tooltip() -> Control:
	if _hover_tooltip == null or not is_instance_valid(_hover_tooltip):
		_hover_tooltip = ItemTooltip.new()
		_hover_tooltip.name = "ItemInspectTooltip"
		_hover_tooltip.top_level = true
		add_child(_hover_tooltip)
	return _hover_tooltip


func _hide_hover_tooltip() -> void:
	if _hover_tooltip != null and is_instance_valid(_hover_tooltip):
		_hover_tooltip.visible = false


func _on_item_mouse_entered(anchor: Control, item_id: String, star: int, opts: Dictionary) -> void:
	if not is_inside_tree() or anchor == null or not is_instance_valid(anchor):
		return
	var vp := get_viewport()
	if vp != null and vp.gui_is_dragging():
		return
	var tip := _ensure_hover_tooltip()
	tip.call("show_item", item_id, star, opts)
	tip.call("position_near", anchor.get_global_rect(), get_viewport_rect().size, bool(opts.get("prefer_above", false)))


func _on_offer_mouse_entered(anchor: Control, offer: Dictionary, own_count: int) -> void:
	if not is_inside_tree() or anchor == null or not is_instance_valid(anchor):
		return
	var vp := get_viewport()
	if vp != null and vp.gui_is_dragging():
		return
	var tip := _ensure_hover_tooltip()
	var kind := String(offer.get("kind", ""))
	var id := String(offer.get("id", ""))
	var cost := int(offer.get("cost", 0))
	var sold := bool(offer.get("sold", false))
	match kind:
		"item":
			tip.call("show_item", id, 1, {"from_shop": true, "gold_value": cost, "own_count": own_count})
		"stat":
			tip.call("show_stat_offer", Catalog.stat_card(id), int(offer.get("rarity", 0)), cost, sold)
		"talent":
			var w := StringName(id)
			var cur_lv := int(erm().get("weapon_talents").get(w, 0)) if erm() != null else 0
			tip.call("show_talent_offer", w, Catalog.talent(w), cur_lv, cost, sold)
		_:
			return
	tip.call("position_near", anchor.get_global_rect(), get_viewport_rect().size, true)


func preview_hover_for(node_name: String) -> void:
	var btn := find_child(node_name, true, false) as Control
	if btn == null:
		_hide_hover_tooltip()
		return
	var kind := String(btn.get_meta("hover_kind", ""))
	if kind == "item":
		_on_item_mouse_entered(btn, String(btn.get_meta("hover_id", "")), int(btn.get_meta("hover_star", 1)), btn.get_meta("hover_opts", {}))
	elif kind == "offer":
		_on_offer_mouse_entered(btn, btn.get_meta("hover_offer", {}), int(btn.get_meta("hover_own_count", 0)))
