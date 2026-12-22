extends "res://ui/endless/endless_modal_base.gd"

## Màn Tổng kết lượt chơi: đạt tới đâu, 3 con số chính, rồi đội hình bằng hình (vũ khí + trang bị + sao + Thiên Phú,
## Echo, Lõi). Không ghi tên từng món: người chơi vừa dùng chúng, nhận ra bằng hình.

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
	title_label.text = "GIAI ĐOẠN %d – TRẬN %d" % [int(s.get("stage", 1)), int(s.get("round", 1))]
	UIFx.ensure_modal_backdrop(self, UITheme.COLOR_GOLD, "arcane_gold")

	if bool(s.get("new_record", false)):
		var rec := make_label("★ Kỷ lục mới ★", 22, Color(1.0, 0.92, 0.45), true, true)
		rec.name = "NewRecordLabel"
		content.add_child(rec)

	var kpi_row := make_row(44)
	kpi_row.add_child(_make_kpi("Boss đã hạ", int(s.get("bosses_defeated", 0)), "eternal_crown"))
	kpi_row.add_child(_make_kpi("Chuỗi thắng", int(s.get("best_win_streak", 0)), "streak_flame"))
	kpi_row.add_child(_make_kpi("Vàng kiếm được", int(s.get("total_gold_earned", 0)), "coin"))
	content.add_child(kpi_row)

	var build := make_row(12)
	build.name = "Build"
	content.add_child(build)
	var talents: Dictionary = s.get("weapon_talents", {})
	var items: Dictionary = s.get("weapon_items", {})
	for raw_w in s.get("unlocked_weapons", []):
		var w := String(raw_w)
		build.add_child(_make_weapon_card(w, items.get(w, []), int(talents.get(w, 0))))

	var extras := make_row(12)
	extras.name = "Extras"
	var main_id := String(s.get("main_echo", ""))
	if main_id != "":
		extras.add_child(UITheme.create_icon(main_id, Vector2(60, 60)))
		if s.get("echo_item") is Dictionary:
			extras.add_child(_make_item(s.echo_item, 44))
	for sid in s.get("sub_echoes", []):
		extras.add_child(UITheme.create_icon(String(sid), Vector2(44, 44)))
	var augs: Array = s.get("augments", [])
	if main_id != "" and not augs.is_empty():
		var gap := Control.new()
		gap.custom_minimum_size.x = 20
		extras.add_child(gap)
	for a in augs:
		extras.add_child(UIFx.make_diamond_crest(54.0, UITheme.COLOR_GOLD, UITheme.create_icon(String(a), Vector2(34, 34), UITheme.COLOR_GOLD_BRIGHT)))
	if extras.get_child_count() > 0:
		content.add_child(extras)

	var btn_row := make_row(18)
	var replay := make_button("Chơi lại", true, Vector2(240, 60), 22)
	replay.name = "ReplayButton"
	replay.pressed.connect(func() -> void: replay_chosen.emit())
	btn_row.add_child(replay)
	var menu := make_button("Về Menu", false, Vector2(180, 60), 20)
	menu.name = "MenuButton"
	menu.pressed.connect(func() -> void: menu_chosen.emit())
	btn_row.add_child(menu)
	content.add_child(btn_row)


func _make_kpi(title_str: String, value: int, icon_id: String) -> HBoxContainer:
	var hb := make_row(10)
	hb.add_child(UITheme.create_icon(icon_id, Vector2(44, 44), UITheme.COLOR_GOLD_BRIGHT))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", -4)
	for d: Array in [[str(value), 28, UITheme.COLOR_GOLD_BRIGHT, true], [title_str, 17, UITheme.COLOR_TEXT_MUTED, false]]:
		var l := make_label(d[0], d[1], d[2], false, d[3])
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		vb.add_child(l)
	hb.add_child(vb)
	return hb


## Một vũ khí: hình + 5 chấm Thiên Phú, bên dưới 3 ô Trang bị (ô trống để mờ).
func _make_weapon_card(w: String, list: Array, talent: int) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = "Weapon_%s" % w
	var sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, UITheme.COLOR_GOLD_DIM, 1, 10)
	sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override(&"panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 8)
	pc.add_child(vb)
	var head := make_row(10)
	head.add_child(UITheme.create_icon(w, Vector2(40, 40), UITheme.COLOR_GOLD_BRIGHT))
	var dots := make_row(4)
	for i in 5:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(
			Color("#FF9D4D") if i < talent else Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0, 6))
		dots.add_child(dot)
	head.add_child(dots)
	vb.add_child(head)
	var row := make_row(6)
	for i in 3:
		row.add_child(_make_item(list[i] if i < list.size() else null, 54))
	vb.add_child(row)
	return pc


## Ô Trang bị: tranh món đồ, viền theo độ hiếm, sao ở mép dưới.
func _make_item(it: Variant, px: float) -> Panel:
	var def: Resource = Catalog.item(String(it.get("id", ""))) if it is Dictionary else null
	var box := Panel.new()
	box.custom_minimum_size = Vector2(px, px)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := UITheme.rarity_color(int(def.rarity)) if def != null else Color(1, 1, 1, 0.14)
	box.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0, 0, 0, 0.35), col, 2 if def != null else 1, 6))
	if def == null:
		return box
	var ic := UITheme.create_icon(String(it.id), Vector2(px - 6, px - 6))
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	box.add_child(ic)
	var stars := make_label("★".repeat(int(it.get("star", 1))), 16, Color("#FFD94A"), true, true)
	stars.add_theme_constant_override(&"outline_size", 6)
	stars.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	stars.offset_top = -20
	stars.offset_bottom = 4
	box.add_child(stars)
	return box
