class_name EndlessSummaryScreen
extends EndlessModalBase

## Màn Tổng kết Run (TICKET-04): Giai đoạn / trận đạt được, số Boss đã hạ, Kỷ lục mới, tổng kết Vũ khí /
## Thiên Phú / Lõi / Trang bị, nút Chơi lại và Về Menu chính. Đọc EndlessRunManager.last_summary.

signal replay_chosen
signal menu_chosen

const Catalog := preload("res://data/endless/endless_catalog.gd")


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var s: Dictionary = run.get("last_summary")
	title_label.text = "Tổng kết Run"
	var reach := make_label("Đạt Giai đoạn %d – Trận %d" % [int(s.get("stage", 1)), int(s.get("round", 1))], 26, ACCENT_COLOR, true)
	reach.name = "ReachLabel"
	content.add_child(reach)
	var bosses := make_label("Boss đã hạ: %d · Vàng kiếm được: %d · Hồi sinh: %d lần" % [int(s.get("bosses_defeated", 0)),
		int(s.get("total_gold_earned", 0)), int(s.get("revives_used", 0))], 18, TEXT_COLOR, true)
	bosses.name = "BossesLabel"
	content.add_child(bosses)
	if bool(s.get("new_record", false)):
		var rec := make_label("★ KỶ LỤC MỚI! ★", 24, Color(1.0, 0.85, 0.25), true)
		rec.name = "NewRecordLabel"
		content.add_child(rec)
	var talents: Dictionary = s.get("weapon_talents", {})
	var items: Dictionary = s.get("weapon_items", {})
	for w in s.get("unlocked_weapons", []):
		var parts: Array[String] = []
		for it in items.get(String(w), []):
			var def: Resource = Catalog.item(String(it.get("id", "")))
			parts.append("%s %s" % [String(def.display_name) if def != null else "?", "★".repeat(int(it.get("star", 1)))])
		content.add_child(make_label("%s – Thiên Phú %d / 5: %s" % [weapon_name(w), int(talents.get(String(w), 0)),
			", ".join(parts) if not parts.is_empty() else "không trang bị"], 16, TEXT_COLOR, true))
	var aug_names: Array[String] = []
	for a in s.get("augments", []):
		var d: Resource = Catalog.augment(String(a))
		aug_names.append(String(d.display_name) if d != null else String(a))
	content.add_child(make_label("Lõi: " + (", ".join(aug_names) if not aug_names.is_empty() else "—"), 16, TEXT_COLOR, true))
	var row := make_row(16)
	var replay := make_button("Chơi lại", true, Vector2(220, 50), 20)
	replay.name = "ReplayButton"
	replay.pressed.connect(func() -> void: replay_chosen.emit())
	row.add_child(replay)
	var menu := make_button("Về Menu chính", false, Vector2(220, 50), 20)
	menu.name = "MenuButton"
	menu.pressed.connect(func() -> void: menu_chosen.emit())
	row.add_child(menu)
	content.add_child(row)
