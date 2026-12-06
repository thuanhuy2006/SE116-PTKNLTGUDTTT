extends "res://ui/endless/endless_modal_base.gd"

## Hồi sinh bằng Vàng (bậc giá 5 → 20 → 40 → 80G, hồi 50% Máu Tối Đa + bất tử 3s).

signal revive_chosen
signal end_chosen

const Rules := preload("res://data/endless/endless_rules.gd")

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
	var sub := make_label(
		"Giai đoạn %d – Trận %d · Số lần đã hồi sinh: %d" % [int(run.get("stage")), int(run.get("round_index")), used],
		15, UITheme.COLOR_TEXT_MUTED, true)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	content.add_child(sub)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(510, 0)
	box.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0.08, 0.11, 0.10, 0.94), UITheme.COLOR_GOLD_DIM, 1, 8))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 8)
	box.add_child(vb)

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

	var rec_lbl := make_label("✦ Hồi 50%% Máu Tối Đa · 3s Bất Tử · Đẩy lùi quái (Lần sau: %dG)" % next_cost,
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
		var warn := make_label("Không đủ Vàng để hồi sinh. Có thể bấm 'Soi Sân Đấu' ở góc phải để xem đồ.",
			13, UITheme.COLOR_DANGER, true)
		warn.autowrap_mode = TextServer.AUTOWRAP_OFF
		content.add_child(warn)
