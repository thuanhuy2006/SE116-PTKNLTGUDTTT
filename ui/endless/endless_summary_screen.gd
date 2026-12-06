extends "res://ui/endless/endless_modal_base.gd"

## Màn Tổng kết Run Endless: trực quan 4 Vũ khí (3 ô Trang bị / Thiên Phú),
## đội hình Echo (1 Chính [Q] + Đồ Echo + 2 Dự Bị), 3 Lõi Nâng Cấp, Chuỗi thắng & Kỷ lục mới.

signal replay_chosen
signal menu_chosen

const Catalog := preload("res://data/endless/endless_catalog.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var s: Dictionary = run.get("last_summary")
	title_label.text = "TỔNG KẾT HÀNH TRÌNH"
	UIFx.ensure_modal_backdrop(self, UITheme.COLOR_GOLD, "arcane_gold")

	var head := make_row(12)
	head.add_child(UIFx._make_wing_divider(true))
	var reach := make_label("Đạt Giai đoạn %d – Trận %d" % [int(s.get("stage", 1)), int(s.get("round", 1))], 22, UITheme.COLOR_GOLD_BRIGHT, true, true)
	reach.name = "ReachLabel"
	reach.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(reach)
	if bool(s.get("new_record", false)):
		var rec_pill := PanelContainer.new()
		rec_pill.clip_contents = true
		var rsb := UITheme.make_panel_style(Color(0.24, 0.17, 0.04, 0.96), UITheme.COLOR_GOLD_BRIGHT, 2, 8)
		rec_pill.add_theme_stylebox_override(&"panel", rsb)
		rec_pill.add_child(UIFx.make_merge_shimmer_overlay(UITheme.COLOR_GOLD_BRIGHT, 0.85))
		var rpad := MarginContainer.new()
		rpad.add_theme_constant_override(&"margin_left", 10)
		rpad.add_theme_constant_override(&"margin_right", 10)
		rpad.add_theme_constant_override(&"margin_top", 3)
		rpad.add_theme_constant_override(&"margin_bottom", 3)
		rec_pill.add_child(rpad)
		var rec := make_label("★ KỶ LỤC MỚI ★", 16, Color(1.0, 0.92, 0.45), true, true)
		rec.name = "NewRecordLabel"
		rec.autowrap_mode = TextServer.AUTOWRAP_OFF
		rpad.add_child(rec)
		head.add_child(rec_pill)
	head.add_child(UIFx._make_wing_divider(false))
	content.add_child(head)

	# Thanh chỉ số nhanh
	var kpi_row := make_row(10)
	kpi_row.add_child(_make_kpi("Boss Đã Hạ", "%d" % int(s.get("bosses_defeated", 0)), "eternal_crown", UITheme.COLOR_GOLD_BRIGHT))
	kpi_row.add_child(_make_kpi("Chuỗi Thắng Max", "×%d" % int(s.get("best_win_streak", 0)), "streak_flame", Color("#FF8B47")))
	kpi_row.add_child(_make_kpi("Vàng Kiếm / Tiêu", "%d / %dG" % [int(s.get("total_gold_earned", 0)), int(s.get("total_gold_spent", 0))], "coin", UITheme.COLOR_GOLD))
	kpi_row.add_child(_make_kpi("Hồi Sinh", "%d lần" % int(s.get("revives_used", 0)), "phoenix_heart", Color("#FF745C")))
	var hidden_boss_lbl := Label.new()
	hidden_boss_lbl.name = "BossesLabel"
	hidden_boss_lbl.visible = false
	hidden_boss_lbl.text = "Boss đã hạ: %d · Vàng: %d · Hồi sinh: %d" % [
		int(s.get("bosses_defeated", 0)), int(s.get("total_gold_earned", 0)), int(s.get("revives_used", 0))]
	content.add_child(hidden_boss_lbl)
	content.add_child(kpi_row)

	# 2 cột chi tiết Build
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 14)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(cols)

	# Cột trái: 4 Vũ khí × 3 ô
	var left_panel := _make_section_box("VŨ KHÍ & TRANG BỊ (4 × 3 Ô)", 455)
	var left_vb := left_panel.get_child(0) as VBoxContainer
	var talents: Dictionary = s.get("weapon_talents", {})
	var items: Dictionary = s.get("weapon_items", {})
	var unlocked_w: Array = s.get("unlocked_weapons", [])
	if unlocked_w.is_empty():
		left_vb.add_child(make_label("Chưa mở khóa vũ khí nào.", 13, UITheme.COLOR_TEXT_MUTED))
	for raw_w in unlocked_w:
		var w := String(raw_w)
		var wr := HBoxContainer.new()
		wr.add_theme_constant_override(&"separation", 8)
		wr.add_child(UITheme.create_icon(w, Vector2(22, 22), UITheme.COLOR_GOLD_BRIGHT))
		var wlbl := make_label("%s (TP %d/5):" % [weapon_name(w), int(talents.get(w, 0))], 13, UITheme.COLOR_TEXT, false, true)
		wlbl.custom_minimum_size = Vector2(115, 0)
		wlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		wr.add_child(wlbl)
		var slot_list: Array = items.get(w, [])
		for idx in 3:
			if idx < slot_list.size() and slot_list[idx] is Dictionary:
				var it: Dictionary = slot_list[idx]
				var def: Resource = Catalog.item(String(it.get("id", "")))
				var r_col := UITheme.rarity_color(int(def.rarity) if def != null else 0)
				wr.add_child(_make_mini_chip(String(it.get("id", "")), "%s %s" % [String(def.display_name) if def != null else "?", "★".repeat(int(it.get("star", 1)))], r_col))
			else:
				wr.add_child(_make_mini_chip("", "Trống", Color(0.4, 0.46, 0.43, 0.6)))
		left_vb.add_child(wr)
	cols.add_child(left_panel)

	# Cột phải: Echo & Lõi
	var right_panel := _make_section_box("ECHO & LÕI NÂNG CẤP", 390)
	var right_vb := right_panel.get_child(0) as VBoxContainer
	var main_id := String(s.get("main_echo", ""))
	if main_id != "":
		var mdef: Resource = Catalog.echo(main_id)
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override(&"separation", 6)
		mrow.add_child(UITheme.create_icon(main_id, Vector2(24, 24), UITheme.COLOR_ECHO_CYAN))
		var mtxt := "Chính [Q]: " + (String(mdef.display_name) if mdef != null else main_id)
		var eitem = s.get("echo_item")
		if eitem is Dictionary:
			var edef: Resource = Catalog.item(String(eitem.get("id", "")))
			mtxt += " · [%s %s]" % [String(edef.display_name) if edef != null else "?", "★".repeat(int(eitem.get("star", 1)))]
		var m_lbl := make_label(mtxt, 13, UITheme.COLOR_ECHO_CYAN, false, true)
		m_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		mrow.add_child(m_lbl)
		right_vb.add_child(mrow)
	else:
		var me_lbl := make_label("Echo Chính [Q]: Chưa mở", 13, UITheme.COLOR_TEXT_MUTED)
		me_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		right_vb.add_child(me_lbl)

	var subs: Array = s.get("sub_echoes", [])
	if not subs.is_empty():
		var sub_names: Array[String] = []
		for sid in subs:
			var sd: Resource = Catalog.echo(String(sid))
			sub_names.append(String(sd.display_name) if sd != null else String(sid))
		var se_lbl := make_label("Echo Dự Bị: " + ", ".join(sub_names), 12, UITheme.COLOR_TEXT)
		se_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		right_vb.add_child(se_lbl)

	var aug_hdr := make_label("Lõi Nâng Cấp:", 13, UITheme.COLOR_GOLD, false, true)
	aug_hdr.autowrap_mode = TextServer.AUTOWRAP_OFF
	right_vb.add_child(aug_hdr)
	var augs: Array = s.get("augments", [])
	if augs.is_empty():
		var na := make_label("Chưa chọn Lõi nào.", 12, UITheme.COLOR_TEXT_MUTED)
		na.autowrap_mode = TextServer.AUTOWRAP_OFF
		right_vb.add_child(na)
	else:
		for a in augs:
			var aid := String(a)
			var adef: Resource = Catalog.augment(aid)
			var arow := HBoxContainer.new()
			arow.add_theme_constant_override(&"separation", 6)
			arow.add_child(UITheme.create_icon(aid, Vector2(20, 20), UITheme.COLOR_GOLD_BRIGHT))
			var al := make_label(String(adef.display_name) if adef != null else aid, 13, UITheme.COLOR_TEXT)
			al.autowrap_mode = TextServer.AUTOWRAP_OFF
			arow.add_child(al)
			right_vb.add_child(arow)
	cols.add_child(right_panel)

	var btn_row := make_row(18)
	var replay := make_button("Chơi Lại", true, Vector2(200, 44), 16)
	replay.name = "ReplayButton"
	replay.pressed.connect(func() -> void: replay_chosen.emit())
	btn_row.add_child(replay)
	var menu := make_button("Về Menu Chính", false, Vector2(200, 44), 16)
	menu.name = "MenuButton"
	menu.pressed.connect(func() -> void: menu_chosen.emit())
	btn_row.add_child(menu)
	content.add_child(btn_row)


func _make_kpi(title_str: String, val_str: String, icon_id: String, accent: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(204, 54)
	pc.clip_contents = true
	var sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, Color(accent.r, accent.g, accent.b, 0.58), 1, 8)
	pc.add_theme_stylebox_override(&"panel", sb)
	var sheen := ColorRect.new()
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheen.color = Color.WHITE
	sheen.material = UIFx.make_sheen_material(accent, UITheme.COLOR_GOLD, 0.24, 0.15, 0.16, 0.18)
	pc.add_child(sheen)
	var kpad := MarginContainer.new()
	kpad.add_theme_constant_override(&"margin_left", 10)
	kpad.add_theme_constant_override(&"margin_right", 10)
	kpad.add_theme_constant_override(&"margin_top", 6)
	kpad.add_theme_constant_override(&"margin_bottom", 6)
	pc.add_child(kpad)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 8)
	hb.add_child(UITheme.create_icon(icon_id, Vector2(28, 28), accent))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 0)
	var t_l := make_label(title_str, 11, UITheme.COLOR_TEXT_MUTED)
	t_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var v_l := make_label(val_str, 15, accent.lightened(0.15), false, true)
	v_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(t_l)
	vb.add_child(v_l)
	hb.add_child(vb)
	kpad.add_child(hb)
	return pc


func _make_section_box(heading: String, min_w: float) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(min_w, 220)
	var sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD_DIM, 2, 9)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override(&"panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 7)
	var hl := make_label(heading, 13, UITheme.COLOR_GOLD, false, true)
	hl.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(hl)
	pc.add_child(vb)
	return pc


func _make_mini_chip(icon_id: String, txt: String, col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := UITheme.make_panel_style(Color(col.r * 0.18, col.g * 0.18, col.b * 0.18, 0.9), Color(col.r, col.g, col.b, 0.55), 1, 5)
	sb.content_margin_left = 5
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override(&"panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 4)
	if icon_id != "":
		hb.add_child(UITheme.create_icon(icon_id, Vector2(15, 15), col))
	var l := make_label(txt, 11, col.lightened(0.25))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	hb.add_child(l)
	pc.add_child(hb)
	return pc
