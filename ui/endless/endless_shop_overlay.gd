extends "res://ui/endless/endless_modal_base.gd"

## Cửa hàng Chiến Tranh Tiền Tệ / Đấu Trường Chân Lý + Quản lý Trang bị & Đội hình Echo (Task 7):
## - Bố cục TFT neo đáy: Trái (Cấp Shop / Tỉ lệ / Mua EXP [F] / Đổi Lại [D]), Giữa (5 Thẻ hàng + Khóa riêng Lock_0..4 + Sáng gộp sao), Phải (Lương dự kiến + Nút Vào Trận).
## - Khu trên: Trái (4 Vũ khí × 3 ô Trang bị + Cảnh báo lệch Tag), Giữa (Đội hình 1 Echo Chính [Q] + Đồ Echo + 2 Dự Bị hoán đổi + Kho 10 ô), Phải (Chi tiết & Bán Đồ).
## - Hỗ trợ cả Bấm-chọn và Kéo-thả (Drag & Drop) giữa các ô, và mở chỉ-xem giữa trận bằng [B]/[Tab].

signal start_requested
signal inventory_changed

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")

const ECHO_DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]

var selected_bench: int = -1
var selected_loc: Dictionary = {} # {"zone": "bench"|"weapon"|"echo", "weapon": StringName, "index": int, "item": Dictionary}
var last_merge_text: String = ""
var _pending_flash: Array = []
var _message_lbl: Label = null


class DraggableSlotButton extends Button:
	var slot_loc: Dictionary = {}
	var has_item: bool = false
	var allow_edit: bool = true
	var drag_icon_id: String = ""
	var drag_tint: Color = Color.WHITE
	var is_sell_target: bool = false
	var on_drop_cb: Callable = Callable()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if not allow_edit or not has_item or slot_loc.is_empty():
			return null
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
		return {"kind": "endless_item", "loc": slot_loc}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not allow_edit or not (data is Dictionary):
			return false
		return String((data as Dictionary).get("kind", "")) == "endless_item"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(Vector2.ZERO, data):
			return
		if on_drop_cb.is_valid():
			on_drop_cb.call((data as Dictionary).get("loc", {}), slot_loc, is_sell_target)


func open() -> void:
	var run := erm()
	if run != null and not run.is_connected("items_merged", _on_items_merged):
		run.connect("items_merged", _on_items_merged)
	super.open()


func close() -> void:
	var run := erm()
	if run != null and run.is_connected("items_merged", _on_items_merged):
		run.disconnect("items_merged", _on_items_merged)
	selected_bench = -1
	selected_loc.clear()
	super.close()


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
	elif k.physical_keycode == KEY_B or k.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		close()


func _is_read_only(run: Node) -> bool:
	return run == null or not bool(run.call("_can_manage_items"))


func _small(text: String, color: Color = TEXT_COLOR, sz: int = 12, bold: bool = false) -> Label:
	var l := make_label(text, sz, color, false, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _tag_matches(item_id: String, weapon: StringName) -> bool:
	var def: Resource = Catalog.item(item_id)
	if def == null or not ("tags" in def):
		return true
	var tags: PackedStringArray = def.tags
	return tags.is_empty() or tags.has("universal") or tags.has(String(weapon).to_lower())


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var editable := not _is_read_only(run)
	var s := int(run.get("stage"))
	var r := int(run.get("round_index"))
	var boss_next := bool(run.call("is_boss_round"))
	var gold_now := int(run.get("gold"))
	var augments: Array = run.get("active_augments")
	var unlocked_w: Array = run.get("unlocked_weapons")

	# Chỉnh lại khoảng trống đỉnh phải cho PeekButton
	if selected_bench >= 0 and selected_bench >= (run.get("bench_items") as Array).size():
		selected_bench = -1
		selected_loc.clear()

	content.add_child(_build_top_bar(run, s, r, boss_next, gold_now, augments, editable))

	# Khu vực trên (Trái: 4 Vũ khí × 3 ô | Giữa: Đội hình Echo + Kho 10 ô | Phải: Chi tiết & Bán)
	var upper := HBoxContainer.new()
	upper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper.add_theme_constant_override(&"separation", 8)
	content.add_child(upper)

	upper.add_child(_build_weapons_column(run, unlocked_w, augments, editable))
	upper.add_child(_build_center_column(run, editable))
	upper.add_child(_build_inspector_column(run, editable))

	# Khu vực dưới: Dock TFT Cửa Hàng
	content.add_child(_build_shop_dock(run, s, r, boss_next, gold_now, editable))
	_flash_merged_slots()


# --- Thanh trên ---------------------------------------------------------------------------------

func _build_top_bar(run: Node, s: int, r: int, boss_next: bool, gold_now: int, augments: Array, editable: bool) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 38)
	var sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD_DIM, 1, 8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	bar.add_theme_stylebox_override(&"panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 12)
	bar.add_child(hb)

	var stg_txt := ("GĐ %d-%d · BOSS: %s" % [s, r, String(run.call("boss_name", s))]) if boss_next else ("Giai đoạn %d-%d" % [s, r])
	if not editable:
		stg_txt += "  (Chỉ xem)"
	var stg_lbl := _small(stg_txt, UITheme.COLOR_GOLD_BRIGHT, 14, true)
	stg_lbl.name = "StageLabel"
	hb.add_child(stg_lbl)

	var g_box := HBoxContainer.new()
	g_box.add_theme_constant_override(&"separation", 4)
	g_box.add_child(UITheme.create_icon("coin", Vector2(18, 18), UITheme.COLOR_GOLD_BRIGHT))
	var locked_int := Rules.interest_locked_for(augments)
	var cap_int := Rules.interest_cap_for(augments)
	var interest := int(run.call("current_interest"))
	var g_txt := "%dG (Khóa lãi)" % gold_now if locked_int else "%dG (+%d/%dG)" % [gold_now, interest, cap_int / 10]
	var g_lbl := _small(g_txt, UITheme.COLOR_GOLD_BRIGHT, 13, true)
	g_lbl.name = "GoldLabel"
	g_box.add_child(g_lbl)
	var max_pips := clampi(cap_int / 10, 0, 10)
	var pips_str := "Khóa" if locked_int else ("●".repeat(clampi(interest, 0, max_pips)) + "○".repeat(maxi(max_pips - interest, 0)))
	var pip_lbl := _small(pips_str, UITheme.COLOR_GOLD_BRIGHT if not locked_int else UITheme.COLOR_TEXT_MUTED, 10, false)
	var next_base := Rules.boss_reward(s) if boss_next else Rules.round_reward(s)
	var ws := int(run.get("win_streak"))
	var sb_bonus := Rules.streak_bonus(ws)
	g_box.mouse_filter = Control.MOUSE_FILTER_STOP
	g_box.tooltip_text = "Kinh tế cuối trận:\n• Lương cơ bản: +%dG\n• Lãi giữ vàng (+1G/10G): +%dG%s\n• Chuỗi thắng nhanh (×%d): +%dG" % [
		next_base, interest, " (Đòn Bẩy Tiền Nóng: Khóa lãi)" if locked_int else " (Trần +%dG)" % (cap_int / 10), ws, sb_bonus]
	g_box.add_child(pip_lbl)
	hb.add_child(g_box)

	var st_box := HBoxContainer.new()
	st_box.add_theme_constant_override(&"separation", 4)
	st_box.add_child(UITheme.create_icon("streak_flame", Vector2(16, 16), Color("#FF8B47")))
	st_box.add_child(_small("Chuỗi %d (+%dG)" % [ws, sb_bonus], Color("#FFAE6D"), 12, true))
	hb.add_child(st_box)

	var aug_row := HBoxContainer.new()
	aug_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aug_row.add_theme_constant_override(&"separation", 6)
	for aid in augments:
		var adef: Resource = Catalog.augment(String(aid))
		var pill := PanelContainer.new()
		var psb := UITheme.make_panel_style(Color(0.11, 0.16, 0.14, 0.9), UITheme.COLOR_GOLD_DIM, 1, 6)
		psb.content_margin_left = 5
		psb.content_margin_right = 6
		psb.content_margin_top = 1
		psb.content_margin_bottom = 1
		pill.add_theme_stylebox_override(&"panel", psb)
		var ph := HBoxContainer.new()
		ph.add_theme_constant_override(&"separation", 4)
		ph.add_child(UITheme.create_icon(String(aid), Vector2(14, 14), UITheme.COLOR_GOLD_BRIGHT))
		ph.add_child(_small(String(adef.display_name) if adef != null else String(aid), UITheme.COLOR_TEXT, 10))
		pill.add_child(ph)
		pill.tooltip_text = String(adef.description) if adef != null else ""
		aug_row.add_child(pill)
	hb.add_child(aug_row)

	var close_b := make_button("Đóng [B]", false, Vector2(92, 28), 12)
	close_b.name = "CloseButton"
	close_b.pressed.connect(close)
	hb.add_child(close_b)

	# Chừa khoảng phải cho PeekButton nằm ở góc trên phải
	var peek_spacer := Control.new()
	peek_spacer.custom_minimum_size = Vector2(162, 1)
	hb.add_child(peek_spacer)
	return bar


# --- Cột trái: 4 Vũ Khí × 3 Ô ------------------------------------------------------------------

func _build_weapons_column(run: Node, unlocked_w: Array, augments: Array, editable: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(405, 0)
	var sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD_DIM, 1, 8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override(&"panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 5)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_child(_small("TRANG BỊ VŨ KHÍ (4 × 3 Ô)", UITheme.COLOR_GOLD, 12, true))
	if augments.has("omni_weapon"):
		var ol := _small("  [Toàn Năng +30%]", UITheme.COLOR_SUCCESS, 11, true)
		ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(ol)
	vb.add_child(hdr)

	var cw := StringName(String(run.get("current_weapon")))
	var talents: Dictionary = run.get("weapon_talents")
	var all_items: Dictionary = run.get("weapon_items")

	for w in Rules.WEAPONS:
		var unlocked := unlocked_w.has(w)
		var is_cur := (w == cw)
		var row_pc := PanelContainer.new()
		var rsb := UITheme.make_panel_style(
			Color(0.11, 0.17, 0.16, 0.96) if is_cur else Color(0.06, 0.085, 0.08, 0.88),
			UITheme.COLOR_ECHO_CYAN if is_cur else (UITheme.COLOR_GOLD_DIM if unlocked else Color(0.25, 0.28, 0.27, 0.5)),
			2 if is_cur else 1, 6
		)
		rsb.content_margin_left = 7
		rsb.content_margin_right = 7
		rsb.content_margin_top = 4
		rsb.content_margin_bottom = 4
		row_pc.add_theme_stylebox_override(&"panel", rsb)
		row_pc.modulate = Color.WHITE if unlocked else Color(0.65, 0.65, 0.65, 0.72)

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override(&"separation", 4)
		row_pc.add_child(rvb)

		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override(&"separation", 6)
		top_line.add_child(UITheme.create_icon(String(w), Vector2(18, 18), UITheme.COLOR_ECHO_CYAN if is_cur else UITheme.COLOR_GOLD))
		var t_lv := int(talents.get(w, 0))
		var w_str := "%s%s" % [weapon_name(w), " (Đang cầm)" if is_cur else ("" if unlocked else " (Khóa)")]
		var w_lbl := _small(w_str, UITheme.COLOR_ECHO_CYAN if is_cur else UITheme.COLOR_TEXT, 12, true)
		w_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_line.add_child(w_lbl)
		if unlocked and not is_cur and editable:
			var eq_w := make_button("Cầm", false, Vector2(44, 20), 10)
			eq_w.name = "EquipWeapon_%s" % String(w)
			eq_w.pressed.connect(_on_equip_weapon.bind(w))
			top_line.add_child(eq_w)
		var pip_txt := "%s %d/5" % ["●".repeat(clampi(t_lv, 0, 5)) + "○".repeat(maxi(5 - t_lv, 0)), t_lv]
		var tl := _small(pip_txt, UITheme.COLOR_GOLD, 11, true)
		tl.name = "Talent_%s" % String(w)
		var td: Resource = Catalog.talent(w)
		if td != null and "tier_descriptions" in td:
			var tip_lines: Array[String] = ["Thiên Phú %s (%d/5):" % [weapon_name(w), t_lv]]
			for ti in mini(td.tier_descriptions.size(), 5):
				tip_lines.append("%s Mốc %d: %s" % ["✓" if ti < t_lv else "○", ti + 1, String(td.tier_descriptions[ti])])
			tl.mouse_filter = Control.MOUSE_FILTER_STOP
			tl.tooltip_text = "\n".join(tip_lines)
		top_line.add_child(tl)
		rvb.add_child(top_line)

		var slots_row := HBoxContainer.new()
		slots_row.add_theme_constant_override(&"separation", 5)
		var equipped: Array = all_items.get(w, [])
		for i in Rules.WEAPON_SLOTS:
			var it = equipped[i] if i < equipped.size() else null
			var loc := {"zone": "weapon", "weapon": w, "index": i}
			var mismatch := (it is Dictionary) and not _tag_matches(String(it.get("id", "")), w)
			var btn := _make_item_slot_button(
				"Slot_%s_%d" % [String(w), i],
				it, loc, editable and unlocked,
				Vector2(120, 44), mismatch,
				"Trống" if unlocked else "Khóa",
				func() -> void: _on_weapon_slot(w, i)
			)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slots_row.add_child(btn)
		rvb.add_child(slots_row)
		vb.add_child(row_pc)

	return panel


# --- Cột giữa: Đội hình Echo + Kho 10 ô ---------------------------------------------------------

func _build_center_column(run: Node, editable: bool) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 8)

	# 1. Đội hình Echo (1 Chính [Q] + Đồ Echo + 2 Dự Bị)
	var echo_box := PanelContainer.new()
	echo_box.name = "EchoSquad"
	var esb := UITheme.make_panel_style(Color(0.06, 0.09, 0.12, 0.95), Color("#4FA8C8"), 1, 8)
	esb.content_margin_left = 8
	esb.content_margin_right = 8
	esb.content_margin_top = 6
	esb.content_margin_bottom = 6
	echo_box.add_theme_stylebox_override(&"panel", esb)
	col.add_child(echo_box)

	var evb := VBoxContainer.new()
	evb.add_theme_constant_override(&"separation", 5)
	echo_box.add_child(evb)

	var main_id := String(run.get("main_echo"))
	var subs: Array = run.get("sub_echoes")
	var e_item = run.get("echo_item")

	var elbl := _small(
		"ĐỘI HÌNH ECHO · 1 CHÍNH [Q] + 2 DỰ BỊ" if main_id != "" else "ĐỘI HÌNH ECHO (Mở khóa từ GĐ 4–6)",
		UITheme.COLOR_ECHO_CYAN if main_id != "" else UITheme.COLOR_TEXT_MUTED, 12, true
	)
	elbl.name = "EchoLabel"
	evb.add_child(elbl)

	var erow := HBoxContainer.new()
	erow.add_theme_constant_override(&"separation", 6)
	evb.add_child(erow)

	# MainEchoCard
	var mdef: Resource = Catalog.echo(main_id) if main_id != "" else null
	var mcol: Color = mdef.color if mdef != null else Color(0.45, 0.55, 0.6)
	var main_card := PanelContainer.new()
	main_card.name = "MainEchoCard"
	main_card.custom_minimum_size = Vector2(126, 72)
	var msb := UITheme.make_panel_style(Color(0.07, 0.12, 0.16, 0.96), mcol if main_id != "" else Color(0.3, 0.35, 0.38, 0.6), 2 if main_id != "" else 1, 6)
	msb.content_margin_left = 6
	msb.content_margin_right = 6
	msb.content_margin_top = 4
	msb.content_margin_bottom = 4
	main_card.add_theme_stylebox_override(&"panel", msb)
	var mvb := VBoxContainer.new()
	mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mvb.add_theme_constant_override(&"separation", 2)
	main_card.add_child(mvb)
	if mdef != null:
		var m_top := HBoxContainer.new()
		m_top.alignment = BoxContainer.ALIGNMENT_CENTER
		m_top.add_theme_constant_override(&"separation", 4)
		m_top.add_child(UITheme.create_icon(main_id, Vector2(22, 22), mcol))
		m_top.add_child(_small(String(mdef.display_name), UITheme.COLOR_GOLD_BRIGHT, 12, true))
		mvb.add_child(m_top)
		mvb.add_child(_small("[Q] Chủ Động", UITheme.COLOR_ECHO_CYAN, 10, true))
		main_card.tooltip_text = "%s\n%s" % [String(mdef.display_name), String(mdef.active_description)]
	else:
		mvb.add_child(_small("Chưa Có Echo", UITheme.COLOR_TEXT_MUTED, 11, true))
		mvb.add_child(_small("Chọn ở GĐ 4–6", UITheme.COLOR_TEXT_MUTED, 10))
	erow.add_child(main_card)

	# EchoItemSlot
	var e_loc := {"zone": "echo", "index": 0}
	var e_btn := _make_item_slot_button(
		"EchoItemSlot", e_item, e_loc, editable and main_id != "",
		Vector2(98, 72), false, "Đồ Echo\n(Trống)" if main_id != "" else "Khóa",
		_on_echo_item_slot
	)
	if e_item is Dictionary:
		var eid := String(e_item.get("id", ""))
		if ECHO_DEFENSIVE_ITEMS.has(eid):
			e_btn.tooltip_text += "\n(Đồ phòng hộ trên Echo → truyền 50% sang Foxy)"
		else:
			e_btn.tooltip_text += "\n(Đồ công trên Echo → kích hoạt khi Echo [Q] ra đòn)"
	erow.add_child(e_btn)

	# 2 Echo Dự Bị
	for idx in Rules.MAX_SUB_ECHOES:
		var sub_id := String(subs[idx]) if idx < subs.size() else ""
		var sdef: Resource = Catalog.echo(sub_id) if sub_id != "" else null
		var scol: Color = sdef.color if sdef != null else Color(0.35, 0.4, 0.44, 0.6)
		var sub_pc := PanelContainer.new()
		sub_pc.name = "SubEcho_%d" % idx
		sub_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_pc.custom_minimum_size = Vector2(76, 72)
		var ssb := UITheme.make_panel_style(Color(0.06, 0.09, 0.11, 0.92), scol if sub_id != "" else Color(0.28, 0.32, 0.34, 0.5), 1, 6)
		ssb.content_margin_left = 4
		ssb.content_margin_right = 4
		ssb.content_margin_top = 4
		ssb.content_margin_bottom = 4
		sub_pc.add_theme_stylebox_override(&"panel", ssb)
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override(&"separation", 2)
		sub_pc.add_child(svb)
		if sdef != null:
			var s_top := HBoxContainer.new()
			s_top.alignment = BoxContainer.ALIGNMENT_CENTER
			s_top.add_theme_constant_override(&"separation", 3)
			s_top.add_child(UITheme.create_icon(sub_id, Vector2(18, 18), scol))
			s_top.add_child(_small(String(sdef.display_name), UITheme.COLOR_TEXT, 11, true))
			svb.add_child(s_top)
			svb.add_child(_small("Dự Bị", UITheme.COLOR_TEXT_MUTED, 9))
			var swap_b := make_button("Lên [Q]", false, Vector2(64, 20), 10)
			swap_b.name = "SwapEcho_%d" % idx
			swap_b.disabled = not editable
			swap_b.pressed.connect(_on_swap_main_echo.bind(sub_id))
			svb.add_child(swap_b)
			sub_pc.tooltip_text = "%s\n%s" % [String(sdef.display_name), String(sdef.passive_description)]
		else:
			svb.add_child(_small("Dự Bị %d" % (idx + 1), UITheme.COLOR_TEXT_MUTED, 10))
			svb.add_child(_small("(Trống)", UITheme.COLOR_TEXT_MUTED, 9))
		erow.add_child(sub_pc)

	# 2. Kho Dự Bị 10 ô (2 × 5)
	var bench_box := PanelContainer.new()
	bench_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bsb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD_DIM, 1, 8)
	bsb.content_margin_left = 8
	bsb.content_margin_right = 8
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	bench_box.add_theme_stylebox_override(&"panel", bsb)
	col.add_child(bench_box)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override(&"separation", 6)
	bench_box.add_child(bvb)

	var bench: Array = run.get("bench_items")
	bvb.add_child(_small("KHO DỰ BỊ (%d / %d) · Kéo thả hoặc bấm để lắp" % [bench.size(), Rules.BENCH_SIZE], UITheme.COLOR_GOLD, 12, true))

	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	bvb.add_child(grid)

	for i in Rules.BENCH_SIZE:
		var it = bench[i] if i < bench.size() else null
		var loc := {"zone": "bench", "index": i}
		var btn := _make_item_slot_button(
			"Bench_%d" % i, it, loc, editable,
			Vector2(66, 62), false, "Trống",
			func() -> void: _on_bench(i)
		)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(btn)

	return col


# --- Cột phải: Chi tiết & Bán Đồ ---------------------------------------------------------------

func _build_inspector_column(run: Node, editable: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "InspectorPanel"
	panel.custom_minimum_size = Vector2(236, 0)
	var sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD_DIM, 1, 8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override(&"panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 6)
	panel.add_child(vb)

	vb.add_child(_small("CHI TIẾT TRANG BỊ", UITheme.COLOR_GOLD, 12, true))

	var active_item: Variant = _resolve_selected_item(run)
	if active_item is Dictionary:
		var id := String(active_item.get("id", ""))
		var star := int(active_item.get("star", 1))
		var def: Resource = Catalog.item(id)
		var rcol := UITheme.rarity_color(int(def.rarity) if def != null else 0)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override(&"separation", 8)
		top_r.add_child(UITheme.create_icon(id, Vector2(36, 36), rcol))
		var nvb := VBoxContainer.new()
		nvb.add_theme_constant_override(&"separation", 1)
		nvb.add_child(_small("%s %s" % [String(def.display_name) if def != null else id, "★".repeat(star)], rcol.lightened(0.2), 13, true))
		var tag_str := String(def.tags[0]) if def != null and not def.tags.is_empty() else "universal"
		var tinfo := UITheme.tag_label_and_color(tag_str)
		nvb.add_child(_small("%s · Tag: %s" % [UITheme.rarity_name(int(def.rarity) if def != null else 0), tinfo.text], tinfo.color, 11, true))
		top_r.add_child(nvb)
		vb.add_child(top_r)

		var desc := make_label(String(def.description) if def != null else "", 12, UITheme.COLOR_TEXT, false)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(desc)

		if String(selected_loc.get("zone", "")) == "weapon":
			var w := StringName(String(selected_loc.get("weapon", "")))
			if not _tag_matches(id, w):
				vb.add_child(make_label("⚠ Lệch Tag: chỉ nhận 100%% chỉ số nền, không kích hoạt nội tại trên %s!" % weapon_name(w), 11, Color("#FFB347"), false))

		var sell_val := Rules.sell_price(int(def.cost) if def != null else 0, star)
		var sell := _make_sell_drop_button(sell_val, editable)
		vb.add_child(sell)
	else:
		var hint := make_label(
			"• Bấm hoặc kéo một Trang bị từ Kho / Vũ khí / Echo để xem thông số hoặc Bán.\n• Gom 3 bản giống nhau tự gộp thành 2★ → 3★!\n• Trang bị có Tag vũ khí sẽ sáng cảnh báo (!) nếu lắp lệch.",
			12, UITheme.COLOR_TEXT_MUTED, false
		)
		hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(hint)
		var sell_empty := _make_sell_drop_button(0, false, editable)
		vb.add_child(sell_empty)

	vb.add_child(_build_live_stats_strip(run))
	return panel


func _build_live_stats_strip(run: Node) -> PanelContainer:
	var strip := PanelContainer.new()
	strip.name = "LiveStatsPanel"
	var sb := UITheme.make_panel_style(Color(0.04, 0.065, 0.06, 0.92), Color(0.28, 0.36, 0.33, 0.7), 1, 6)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	strip.add_theme_stylebox_override(&"panel", sb)
	var mod = run.get("combat_modifier")
	var hp_cur := int(run.get("player_hp"))
	var hp_max := int(run.get("player_max_hp"))
	var atk_pct := 100
	var spd_pct := 100
	var crit_pct := 0
	if mod != null and is_instance_valid(mod):
		atk_pct = roundi(float(mod.get("atk_mult")) * 100.0)
		spd_pct = roundi(float(mod.get("atk_speed_mult")) * 100.0)
		crit_pct = roundi(float(mod.get("crit_chance")) * 100.0)
	else:
		var atk_b := float((run.get("stat_bonuses") as Dictionary).get("atk_pct", 0.0))
		atk_pct = roundi((1.0 + atk_b) * 100.0)
	var lbl := make_label("Foxy: %d/%d HP · ATK %d%% · Tốc %d%% · CM %d%%" % [hp_cur, hp_max, atk_pct, spd_pct, crit_pct], 10, UITheme.COLOR_TEXT_MUTED, false)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strip.add_child(lbl)
	return strip


func _make_sell_drop_button(sell_val: int, can_click: bool, accept_drop_only: bool = false) -> Button:
	var btn := DraggableSlotButton.new()
	btn.name = "SellButton"
	btn.custom_minimum_size = Vector2(0, 42)
	btn.allow_edit = can_click or accept_drop_only
	btn.is_sell_target = true
	btn.on_drop_cb = _on_slot_drop
	btn.text = "Bán (+%d Vàng)" % sell_val if can_click else "Kéo vào đây để Bán"
	btn.disabled = not can_click and not accept_drop_only
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_click else Control.CURSOR_ARROW
	UITheme.apply_button_styles(btn, Color(0.24, 0.10, 0.09, 0.96), UITheme.COLOR_DANGER, 6)
	btn.add_theme_font_size_override(&"font_size", 13)
	if can_click:
		btn.pressed.connect(_on_sell)
	return btn


# --- Dock Cửa Hàng TFT neo đáy -----------------------------------------------------------------

func _build_shop_dock(run: Node, s: int, r: int, boss_next: bool, gold_now: int, editable: bool) -> PanelContainer:
	var dock := PanelContainer.new()
	dock.custom_minimum_size = Vector2(0, 178)
	var dsb := UITheme.make_panel_style(Color(0.055, 0.08, 0.075, 0.97), UITheme.COLOR_GOLD, 2, 10)
	dsb.content_margin_left = 10
	dsb.content_margin_right = 10
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	dock.add_theme_stylebox_override(&"panel", dsb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 10)
	dock.add_child(hb)

	# 1. Cột trái Dock: Cấp Shop, EXP Bar, Tỉ lệ, Mua EXP [F], Làm Mới [D]
	var ctrl_col := VBoxContainer.new()
	ctrl_col.custom_minimum_size = Vector2(194, 0)
	ctrl_col.add_theme_constant_override(&"separation", 5)
	hb.add_child(ctrl_col)

	var lv := int(run.get("shop_level"))
	var exp_cur := int(run.get("shop_exp"))
	var exp_need := Rules.shop_exp_to_next(lv)
	ctrl_col.add_child(_small("Cấp Shop %d  (%s)" % [lv, "MAX" if lv >= Rules.SHOP_MAX_LEVEL else "%d/%d EXP" % [exp_cur, exp_need]], UITheme.COLOR_GOLD_BRIGHT, 12, true))

	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, 7)
	pb.show_percentage = false
	pb.max_value = maxf(float(exp_need), 1.0)
	pb.value = float(exp_need) if lv >= Rules.SHOP_MAX_LEVEL else float(exp_cur)
	pb.add_theme_stylebox_override(&"background", UITheme.make_panel_style(Color(0.03, 0.04, 0.04, 0.9), Color(0.25, 0.3, 0.28, 0.4), 1, 3))
	pb.add_theme_stylebox_override(&"fill", UITheme.make_panel_style(UITheme.COLOR_GOLD, Color(0, 0, 0, 0), 0, 3))
	ctrl_col.add_child(pb)

	var odds: Array = Rules.shop_level_odds(lv)
	var odds_row := HBoxContainer.new()
	odds_row.add_theme_constant_override(&"separation", 6)
	for oi in 4:
		odds_row.add_child(_small("%d%%" % roundi(float(odds[oi]) * 100.0), UITheme.rarity_color(oi), 11, true))
	ctrl_col.add_child(odds_row)

	var exp_cost := int(run.call("buy_exp_cost"))
	var buy_exp := make_button("Mua EXP [F] · %dG" % exp_cost, false, Vector2(0, 34), 12)
	buy_exp.name = "BuyExpButton"
	buy_exp.disabled = not editable or lv >= Rules.SHOP_MAX_LEVEL or gold_now < exp_cost
	buy_exp.pressed.connect(_on_buy_exp)
	ctrl_col.add_child(buy_exp)

	var free_tk := int(run.get("reroll_free_tokens"))
	var reroll := make_button("Miễn phí (%d) [D]" % free_tk if free_tk > 0 else "Làm Mới [D] · %dG" % Rules.REROLL_COST, false, Vector2(0, 34), 12)
	reroll.name = "RerollButton"
	reroll.disabled = not editable or (free_tk <= 0 and gold_now < Rules.REROLL_COST)
	reroll.pressed.connect(_on_reroll)
	ctrl_col.add_child(reroll)

	# 2. Giữa Dock: 5 Ô Mặt Hàng + Nút Khóa Riêng Lock_0..4
	var offers_row := HBoxContainer.new()
	offers_row.name = "Offers"
	offers_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offers_row.add_theme_constant_override(&"separation", 7)
	hb.add_child(offers_row)

	var offers: Array = run.get("locked_shop_offers")
	for i in offers.size():
		var o: Dictionary = offers[i]
		offers_row.add_child(_build_offer_card(run, i, o, gold_now, editable))

	# 3. Phải Dock: Thông báo gộp sao + Thu nhập sau trận + Nút Vào Trận
	var act_col := VBoxContainer.new()
	act_col.custom_minimum_size = Vector2(168, 0)
	act_col.add_theme_constant_override(&"separation", 5)
	hb.add_child(act_col)

	_message_lbl = make_label(last_merge_text if last_merge_text != "" else "Mẹo: Khóa ô muốn giữ lại cho vòng sau!", 11, UITheme.COLOR_SUCCESS if last_merge_text != "" else UITheme.COLOR_TEXT_MUTED, false)
	_message_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	act_col.add_child(_message_lbl)

	var next_pay := Rules.boss_reward(s) if boss_next else Rules.round_reward(s)
	act_col.add_child(_small("Lương trận: +%dG + Lãi" % next_pay, UITheme.COLOR_GOLD, 11))

	var start_txt := ("Vào Phòng Boss: %s" % String(run.call("boss_name", s))) if boss_next else ("Chiến trận %d-%d" % [s, r])
	if not editable:
		start_txt = "Đang Trong Trận"
	var start := make_button(start_txt, true, Vector2(0, 56), 14)
	start.name = "StartButton"
	start.disabled = not editable
	start.pressed.connect(_on_start)
	act_col.add_child(start)

	return dock


func _build_offer_card(run: Node, idx: int, o: Dictionary, gold_now: int, editable: bool) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "OfferCard_%d" % idx
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 3)

	var kind := String(o.get("kind", ""))
	var id := String(o.get("id", ""))
	var rarity := int(o.get("rarity", 0))
	var cost := int(o.get("cost", 3))
	var sold := bool(o.get("sold", false))
	var locked := bool(o.get("locked", false))
	var rcol := UITheme.rarity_color(rarity)

	var copies := int(run.call("count_owned_copies", id)) if (kind == "item" and not sold) else 0
	var merge_pair := copies == 1
	var merge_up := copies >= 2

	var offer_btn := Button.new()
	offer_btn.name = "Offer_%d" % idx
	offer_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offer_btn.disabled = (not editable) or sold or gold_now < cost
	offer_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not offer_btn.disabled else Control.CURSOR_ARROW

	var border_col := Color("#FFE268") if merge_up else (UITheme.COLOR_GOLD if merge_pair else (UITheme.COLOR_ECHO_CYAN if locked else rcol))
	var border_w := 3 if (merge_up or locked) else (2 if merge_pair else 1)
	var bg_col := UITheme.RARITY_BG_TINTS[clampi(rarity, 0, 3)]
	if sold:
		bg_col = Color(0.05, 0.06, 0.06, 0.5)
	UITheme.apply_button_styles(offer_btn, bg_col, border_col, 7)
	offer_btn.pressed.connect(_on_buy_offer.bind(idx))

	var meta := _describe_offer(o)
	offer_btn.tooltip_text = String(meta.tooltip)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override(&"separation", 2)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override(&"margin_left", 6)
	pad.add_theme_constant_override(&"margin_right", 6)
	pad.add_theme_constant_override(&"margin_top", 4)
	pad.add_theme_constant_override(&"margin_bottom", 4)
	pad.add_child(vb)
	offer_btn.add_child(pad)

	var top_strip := HBoxContainer.new()
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_lbl := _small(String(meta.tag), meta.tag_color, 10, true)
	tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_strip.add_child(tag_lbl)
	if merge_up:
		top_strip.add_child(_small("GỘP ★!", Color("#FFE66B"), 10, true))
	elif merge_pair:
		top_strip.add_child(_small("ĐÔI", UITheme.COLOR_GOLD, 10, true))
	vb.add_child(top_strip)

	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_cc.add_child(UITheme.create_icon(String(meta.icon), Vector2(30, 30), rcol))
	vb.add_child(icon_cc)

	var name_lbl := make_label(String(meta.name), 11, UITheme.COLOR_TEXT if not sold else Color(0.5, 0.55, 0.52), true, true)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.clip_text = true
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(name_lbl)

	var sub_lbl := make_label(String(meta.short), 10, UITheme.COLOR_TEXT_MUTED, true)
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub_lbl.clip_text = true
	vb.add_child(sub_lbl)

	var price_row := HBoxContainer.new()
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	price_row.add_theme_constant_override(&"separation", 4)
	if sold:
		price_row.add_child(_small("ĐÃ MUA", Color(0.55, 0.6, 0.58), 11, true))
	else:
		price_row.add_child(UITheme.create_icon("coin", Vector2(14, 14), UITheme.COLOR_GOLD_BRIGHT))
		price_row.add_child(_small("%dG" % cost, UITheme.COLOR_GOLD_BRIGHT if gold_now >= cost else UITheme.COLOR_DANGER, 12, true))
	vb.add_child(price_row)

	box.add_child(offer_btn)

	# Nút khóa riêng từng ô Lock_0..4
	var lock_b := Button.new()
	lock_b.name = "Lock_%d" % idx
	lock_b.custom_minimum_size = Vector2(0, 22)
	lock_b.disabled = not editable or sold
	lock_b.text = "  Đã Khóa" if locked else "  Khóa"
	lock_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not lock_b.disabled else Control.CURSOR_ARROW
	UITheme.apply_button_styles(
		lock_b,
		Color(0.08, 0.16, 0.21, 0.95) if locked else Color(0.07, 0.10, 0.09, 0.88),
		UITheme.COLOR_ECHO_CYAN if locked else UITheme.COLOR_GOLD_DIM, 5
	)
	lock_b.add_theme_font_size_override(&"font_size", 10)
	var lock_ic := UITheme.create_icon("lock_closed" if locked else "lock_open", Vector2(14, 14), UITheme.COLOR_ECHO_CYAN if locked else UITheme.COLOR_TEXT_MUTED)
	lock_ic.position = Vector2(18, 4)
	lock_b.add_child(lock_ic)
	lock_b.pressed.connect(_on_toggle_lock.bind(idx))
	box.add_child(lock_b)

	return box


# --- Trợ giúp dựng ô Item & chi tiết -----------------------------------------------------------

func _make_item_slot_button(node_name: String, item: Variant, loc: Dictionary, allow_edit: bool,
		min_sz: Vector2, mismatch: bool, empty_txt: String, on_press: Callable) -> Button:
	var btn := DraggableSlotButton.new()
	btn.name = node_name
	btn.custom_minimum_size = min_sz
	btn.slot_loc = loc
	btn.allow_edit = allow_edit
	btn.on_drop_cb = _on_slot_drop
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
		var bcol := UITheme.COLOR_ECHO_CYAN if is_sel else (Color("#FFB347") if mismatch else rcol)
		UITheme.apply_button_styles(btn, Color(rcol.r * 0.14, rcol.g * 0.14, rcol.b * 0.14, 0.94), bcol, 6)

		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override(&"margin_left", 4)
		pad.add_theme_constant_override(&"margin_right", 4)
		pad.add_theme_constant_override(&"margin_top", 3)
		pad.add_theme_constant_override(&"margin_bottom", 3)
		btn.add_child(pad)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override(&"separation", 1)
		pad.add_child(vb)

		var top_r := HBoxContainer.new()
		top_r.alignment = BoxContainer.ALIGNMENT_CENTER
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override(&"separation", 3)
		top_r.add_child(UITheme.create_icon(id, Vector2(18, 18), rcol))
		top_r.add_child(_small("★".repeat(star), Color("#FFE27A"), 10, true))
		if mismatch:
			top_r.add_child(_small("!", Color("#FF9D4D"), 11, true))
		vb.add_child(top_r)

		var nl := make_label(String(def.display_name) if def != null else id, 10, UITheme.COLOR_TEXT, true)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if min_sz.y >= 60.0:
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.max_lines_visible = 2
		else:
			nl.autowrap_mode = TextServer.AUTOWRAP_OFF
			nl.clip_text = true
		vb.add_child(nl)

		var tip := "%s %s (%s)\n%s" % [String(def.display_name) if def != null else id, "★".repeat(star),
			UITheme.rarity_name(int(def.rarity) if def != null else 0), String(def.description) if def != null else ""]
		if mismatch:
			tip += "\n⚠ LỆCH TAG VŨ KHÍ: Chỉ nhận chỉ số nền, không kích hoạt nội tại!"
		btn.tooltip_text = tip
	else:
		btn.has_item = false
		var empty_border := Color("#55C8A0") if (selected_bench >= 0 or not selected_loc.is_empty()) else Color(0.28, 0.34, 0.31, 0.7)
		UITheme.apply_button_styles(btn, Color(0.045, 0.065, 0.06, 0.72), empty_border, 6)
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
				"short": "Trang bị 1★",
				"tooltip": "%s\n%s" % [String(d.display_name) if d != null else id, String(d.description) if d != null else ""],
			}
		"stat":
			var d: Resource = Catalog.stat_card(id)
			return {
				"name": String(d.display_name) if d != null else id,
				"icon": id,
				"tag": "Chỉ Số",
				"tag_color": Color("#79F2A8"),
				"short": String(d.description) if d != null else "",
				"tooltip": "%s\n%s" % [String(d.display_name) if d != null else id, String(d.description) if d != null else ""],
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
				"short": desc,
				"tooltip": "Thiên Phú %s Mốc %d:\n%s" % [weapon_name(w), lv + 1, desc],
			}
	return {"name": id, "icon": id, "tag": "", "tag_color": Color.WHITE, "short": "", "tooltip": id}


# --- Tương tác ---------------------------------------------------------------------------------

func _on_buy_exp() -> bool:
	var run := erm()
	if run == null or not bool(run.call("buy_exp")):
		return false
	Vfx.sfx(&"buy")
	refresh()
	return true


func _on_reroll() -> bool:
	var run := erm()
	if run == null or not bool(run.call("reroll_shop")):
		return false
	refresh()
	return true


func _on_toggle_lock(i: int) -> void:
	var run := erm()
	if run != null and bool(run.call("toggle_offer_lock", i)):
		refresh()


func _on_buy_offer(i: int) -> void:
	var run := erm()
	if run == null or not bool(run.call("buy_offer", i)):
		return
	Vfx.sfx(&"buy")
	selected_bench = -1
	selected_loc.clear()
	inventory_changed.emit()
	refresh()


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
			# Bấm lại ô đang chọn -> tháo về Kho
			if bool(run.call("unequip_to_bench", w, i)):
				selected_bench = -1
				selected_loc.clear()
				inventory_changed.emit()
				refresh()
				return
		elif bool(run.call("swap_or_move_item", selected_loc, dst)):
			selected_bench = -1
			selected_loc.clear()
			inventory_changed.emit()
			refresh()
			return
	# Nếu không có gì đang chọn mà bấm vào ô đang có đồ: tháo nhanh hoặc chọn (khi Kho đầy)
	if selected_loc.is_empty() and i < slots.size() and slots[i] != null:
		if bool(run.call("unequip_to_bench", w, i)):
			selected_bench = -1
			selected_loc.clear()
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
				inventory_changed.emit()
				refresh()
				return
		elif bool(run.call("swap_or_move_item", selected_loc, {"zone": "echo", "index": 0})):
			selected_bench = -1
			selected_loc.clear()
			inventory_changed.emit()
			refresh()
			return
	elif run.get("echo_item") != null:
		if bool(run.call("unequip_echo")):
			selected_bench = -1
			selected_loc.clear()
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
		inventory_changed.emit()
		refresh()


func _sell_loc(run: Node, loc: Dictionary) -> void:
	var sold_val := int(run.call("sell_equipped_item", loc))
	if sold_val > 0:
		selected_bench = -1
		selected_loc.clear()
		inventory_changed.emit()
		refresh()


func _on_sell() -> void:
	var run := erm()
	if run == null or _is_read_only(run) or selected_loc.is_empty():
		return
	_sell_loc(run, selected_loc)


func _on_start() -> void:
	start_requested.emit()


func _on_items_merged(events: Array) -> void:
	if events.is_empty():
		return
	var parts: Array[String] = []
	for ev in events:
		if not (ev is Dictionary):
			continue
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
	Vfx.sfx(&"star_up", 1.15 if max_star >= 3 else 1.0)
	_pending_flash.clear()
