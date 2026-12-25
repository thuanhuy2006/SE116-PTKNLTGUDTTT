class_name EndlessReviveModal
extends EndlessModalBase

## Hồi sinh bằng Vàng (TICKET-04): hiện khi Foxy hết máu trong trận (game tạm dừng). Giá Cost(n) theo số lần đã
## hồi sinh (Bảo Hiểm Sinh Mệnh: lần đầu miễn phí, sau giảm 35%). Nút Hồi sinh mờ khi thiếu Vàng.

signal revive_chosen
signal end_chosen

var cost: int = 0


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	cost = int(run.call("next_revive_cost"))
	title_label.text = "Foxy đã gục ngã!"
	content.add_child(make_label("Giai đoạn %d – Trận %d · Đã hồi sinh %d lần" % [int(run.get("stage")),
		int(run.get("round_index")), int(run.get("revives_used"))], 18, TEXT_COLOR, true))
	var gl := make_label("Vàng hiện có: %d · Giá hồi sinh: %d" % [int(run.get("gold")), cost], 20, ACCENT_COLOR, true)
	gl.name = "CostLabel"
	content.add_child(gl)
	var row := make_row(16)
	var revive := make_button("Hồi sinh (%d Vàng)" % cost if cost > 0 else "Hồi sinh (miễn phí)", true, Vector2(260, 50), 20)
	revive.name = "ReviveButton"
	revive.disabled = int(run.get("gold")) < cost
	revive.pressed.connect(func() -> void: revive_chosen.emit())
	row.add_child(revive)
	var end := make_button("Kết thúc Run", false, Vector2(220, 50), 20)
	end.name = "EndRunButton"
	end.pressed.connect(func() -> void: end_chosen.emit())
	row.add_child(end)
	content.add_child(row)
	if int(run.get("gold")) < cost:
		content.add_child(make_label("Không đủ Vàng để hồi sinh.", 16, Color(1.0, 0.55, 0.5), true))
