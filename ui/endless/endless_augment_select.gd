class_name EndlessAugmentSelect
extends EndlessModalBase

## Chọn 1 / 3 Lõi Công Nghệ (TICKET-04): GĐ 1–4 rút Bể Tiêu Chuẩn, GĐ 5+ Bể Nâng Cao (EndlessRunManager lo việc
## rút). Mỗi ô có 1 nút Đổi miễn phí (1 lần / ô / Giai đoạn). Chọn → choose_augment() → Auto-Save.

signal augment_chosen(augment_id: String)

const Catalog := preload("res://data/endless/endless_catalog.gd")
const POOL_NAMES: Array[String] = ["Lõi Tiêu Chuẩn", "Lõi Nâng Cao", "Lõi Vô Tận"]


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	title_label.text = "Giai đoạn %d – Chọn 1 Lõi Công Nghệ" % int(run.get("stage"))
	var row := make_row(16)
	row.name = "Choices"
	content.add_child(row)
	var choices: Array = run.get("augment_choices")
	var rerolled: Array = run.get("augment_rerolls_used")
	for i in choices.size():
		var id := String(choices[i])
		var def: Resource = Catalog.augment(id)
		var card := VBoxContainer.new()
		card.name = "Card_%d" % i
		card.custom_minimum_size = Vector2(250, 0)
		card.add_theme_constant_override(&"separation", 8)
		card.add_child(make_label(String(def.display_name) if def != null else id, 22, ACCENT_COLOR, true))
		card.add_child(make_label(POOL_NAMES[clampi(int(def.pool), 0, 2)] if def != null else "", 14, Color(0.75, 0.8, 0.85), true))
		card.add_child(make_label(String(def.description) if def != null else "", 16))
		var pick := make_button("Chọn", true, Vector2(220, 44))
		pick.name = "Pick_%d" % i
		pick.pressed.connect(_on_pick.bind(i))
		card.add_child(pick)
		var reroll := make_button("Đổi (miễn phí)" if not bool(rerolled[i]) else "Đã đổi", false, Vector2(220, 40), 17)
		reroll.name = "Reroll_%d" % i
		reroll.disabled = bool(rerolled[i])
		reroll.pressed.connect(_on_reroll.bind(i))
		card.add_child(reroll)
		row.add_child(card)


func _on_reroll(i: int) -> void:
	var run := erm()
	if run != null and bool(run.call("reroll_augment_choice", i)):
		refresh()


func _on_pick(i: int) -> void:
	var run := erm()
	if run == null:
		return
	var choices: Array = run.get("augment_choices")
	if i < 0 or i >= choices.size():
		return
	var id := String(choices[i])
	if not bool(run.call("choose_augment", i)):
		return
	load("res://entities/endless/endless_vfx_helper.gd").sfx(&"augment")
	close()
	augment_chosen.emit(id)
