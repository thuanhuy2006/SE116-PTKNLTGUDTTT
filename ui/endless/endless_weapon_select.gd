class_name EndlessWeaponSelect
extends EndlessModalBase

## Chọn Vũ khí đầu Giai đoạn 1–4 (TICKET-04): liệt kê vũ khí chưa mở (4 → 3 → 2 → 1) kèm mô tả bộ chiêu và
## thanh Thiên Phú 0/5. GĐ 4 chỉ còn 1 vũ khí → nút xác nhận mở khóa. Bấm → EndlessRunManager.choose_weapon().

signal weapon_chosen(weapon: StringName)

const DESCRIPTIONS := {
	&"Sword": "Combo chém nhanh 3 nhát · Skill E: Bão Kiếm · Hold: sóng kiếm khí · Ultimate: tàu hải tặc.",
	&"Fan": "Sóng gió đẩy lùi · Skill E: Lốc xoáy hút quái · Hold: cuồng phong · Tốc chạy cao.",
	&"Gun": "Bắn xa tự nhắm 20 viên · Skill E: đạn cường hóa / đại bác · Hold: Kameha xuyên thấu.",
	&"Hammer": "Đập nặng làm chậm · Skill E: chuỗi chấn động · Hold: nhảy đập 3 mốc tụ lực.",
}


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var choices: Array = run.get("weapon_choices")
	var single := choices.size() == 1
	title_label.text = "Giai đoạn %d – %s" % [int(run.get("stage")), "Mở khóa vũ khí cuối cùng" if single else "Chọn 1 vũ khí mới"]
	var row := make_row(16)
	row.name = "Choices"
	content.add_child(row)
	for w in choices:
		var card := VBoxContainer.new()
		card.name = "Card_%s" % String(w)
		card.custom_minimum_size = Vector2(240, 0)
		card.add_theme_constant_override(&"separation", 8)
		card.add_child(make_label(weapon_name(w), 26, ACCENT_COLOR, true))
		card.add_child(make_label(String(DESCRIPTIONS.get(StringName(String(w)), "")), 16))
		card.add_child(make_label("Thiên Phú 0 / 5", 16, Color(0.8, 0.85, 0.8), true))
		var b := make_button("Mở khóa %s" % weapon_name(w) if single else "Chọn %s" % weapon_name(w), true, Vector2(220, 46))
		b.name = "Pick_%s" % String(w)
		b.pressed.connect(_on_pick.bind(StringName(String(w))))
		card.add_child(b)
		row.add_child(card)


func _on_pick(w: StringName) -> void:
	var run := erm()
	if run == null or not bool(run.call("choose_weapon", w)):
		return
	close()
	weapon_chosen.emit(w)
