extends "res://ui/endless/endless_modal_base.gd"

## Hồi sinh bằng Vàng (bậc giá 5 → 20 → 40 → 80G, hồi 50% Máu Tối Đa + bất tử 3s).

signal revive_chosen
signal end_chosen

const Rules := preload("res://data/endless/endless_rules.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

var cost: int = 0


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	cost = int(run.call("next_revive_cost"))
	var used := int(run.get("revives_used"))
	var gold_now := int(run.get("gold"))
	var insured := bool(run.call("has_augment", "life_insurance"))
	var next_cost := Rules.revive_cost(used + 1, insured)

	title_label.text = "FOXY ĐÃ GỤC NGÃ!"
	UIFx.ensure_modal_backdrop(self, Color(0.95, 0.34, 0.24), "lava")

	var emblem_row := CenterContainer.new()
	emblem_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem_row.custom_minimum_size = Vector2(92, 92)
	emblem_row.add_child(UIFx.make_core_aura(Vector2(92, 92), Color(0.98, 0.42, 0.26), UITheme.COLOR_GOLD_BRIGHT, 0.46, 0.92))
	emblem_row.add_child(UIFx.make_diamond_crest(66.0, Color(0.98, 0.42, 0.26), UITheme.create_icon("phoenix_heart", Vector2(36, 36), UITheme.COLOR_GOLD_BRIGHT)))
	content.add_child(emblem_row)

	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override(&"separation", 10)
	sub_row.add_child(UIFx._make_wing_divider(true))
	var sub := make_label(
		"GĐ %d-%d · Đã hồi sinh: %d" % [int(run.get("stage")), int(run.get("round_index")), used],
		14, UITheme.COLOR_GOLD, true, true)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_row.add_child(sub)
	sub_row.add_child(UIFx._make_wing_divider(false))
	content.add_child(sub_row)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.clip_contents = true
	var box_sb := UITheme.make_panel_style(UITheme.COLOR_PANEL, Color(0.92, 0.45, 0.30, 0.72), 2, 10)
	box.add_theme_stylebox_override(&"panel", box_sb)
	var sheen := ColorRect.new()
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheen.color = Color.WHITE
	sheen.material = UIFx.make_sheen_material(Color(0.95, 0.38, 0.25), UITheme.COLOR_GOLD, 0.28, 0.1, 0.18, 0.22)
	box.add_child(sheen)
	var box_pad := MarginContainer.new()
	box_pad.add_theme_constant_override(&"margin_left", 18)
	box_pad.add_theme_constant_override(&"margin_right", 18)
	box_pad.add_theme_constant_override(&"margin_top", 14)
	box_pad.add_theme_constant_override(&"margin_bottom", 14)
	box.add_child(box_pad)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 8)
	box_pad.add_child(vb)

	var cost_row := make_row(10)
	cost_row.add_child(UITheme.create_icon("coin", Vector2(22, 22), UITheme.COLOR_GOLD_BRIGHT))
	var cost_txt := "Vàng hiện có: %dG  ·  Chi phí: %s" % [
		gold_now,
		"MIỄN PHÍ (Bảo Hiểm Sinh Mệnh)" if cost == 0 else "%dG" % cost
	]
	var gl := make_label(cost_txt, 18, UITheme.COLOR_GOLD_BRIGHT, true, true)
	gl.name = "CostLabel"
	gl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cost_row.add_child(gl)
	vb.add_child(cost_row)

	var rec_lbl := make_label("Hồi 50%% HP · 3s Bất tử · Lần sau: %dG" % next_cost,
		13, UITheme.COLOR_SUCCESS, true)
	rec_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(rec_lbl)
	content.add_child(box)

	var row := make_row(14)
	var revive_lbl := "Hồi Sinh (Miễn phí)" if cost == 0 else "Hồi Sinh (%d Vàng)" % cost
	var revive := make_button(revive_lbl, true, Vector2(240, 48), 17)
	revive.name = "ReviveButton"
	revive.disabled = gold_now < cost
	revive.pressed.connect(func() -> void: revive_chosen.emit())
	row.add_child(revive)

	var end := make_button("Kết Thúc Run", false, Vector2(210, 48), 17)
	end.name = "EndRunButton"
	end.pressed.connect(func() -> void: end_chosen.emit())
	row.add_child(end)
	content.add_child(row)

	if gold_now < cost:
		var warn := make_label("Không đủ Vàng",
			13, UITheme.COLOR_DANGER, true)
		warn.autowrap_mode = TextServer.AUTOWRAP_OFF
		content.add_child(warn)
