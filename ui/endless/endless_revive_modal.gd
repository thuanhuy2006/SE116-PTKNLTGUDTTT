extends "res://ui/endless/endless_modal_base.gd"

## Hồi sinh bằng Vàng (bậc giá 5 → 20 → 40 → 80, hồi 50% Máu Tối Đa + bất tử 3s). Bỏ cuộc lúc còn đủ Vàng thì hỏi lại
## một lần (nút Hồi sinh ngay cạnh, dễ bấm nhầm); không đủ Vàng thì kết thúc luôn.

signal revive_chosen
signal end_chosen

const Rules := preload("res://data/endless/endless_rules.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

var cost: int = 0
var _confirming := false


func open() -> void:
	_confirming = false
	super.open()


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	cost = int(run.call("next_revive_cost"))
	var gold_now := int(run.get("gold"))
	var next_cost := Rules.revive_cost(int(run.get("revives_used")) + 1, bool(run.call("has_augment", "life_insurance")))

	title_label.text = "KẾT THÚC LƯỢT NÀY?" if _confirming else "FOXY ĐÃ GỤC NGÃ!"
	UIFx.ensure_modal_backdrop(self, Color(0.95, 0.34, 0.24), "lava")

	var emblem_row := CenterContainer.new()
	emblem_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem_row.custom_minimum_size = Vector2(112, 112)
	emblem_row.add_child(UIFx.make_core_aura(Vector2(112, 112), Color(0.98, 0.42, 0.26), UITheme.COLOR_GOLD_BRIGHT, 0.46, 0.92))
	emblem_row.add_child(UITheme.create_icon("phoenix_heart", Vector2(100, 100)))
	content.add_child(emblem_row)

	if _confirming:
		_button_row("Chơi tiếp", "KeepButton", func() -> void: _ask(false), "Kết thúc", "ConfirmEndButton", func() -> void: end_chosen.emit())
		return

	var purse := make_row(8)
	purse.add_child(UITheme.create_icon("coin", Vector2(30, 30), UITheme.COLOR_GOLD_BRIGHT))
	var gl := make_label(str(gold_now), 26, UITheme.COLOR_GOLD_BRIGHT if gold_now >= cost else UITheme.COLOR_DANGER, true, true)
	gl.name = "GoldLabel"
	gl.autowrap_mode = TextServer.AUTOWRAP_OFF
	purse.add_child(gl)
	content.add_child(purse)

	var info := make_label("Không đủ Vàng" if gold_now < cost else "Hồi 50%% máu · Lần sau %d Vàng" % next_cost, 18,
		UITheme.COLOR_DANGER if gold_now < cost else UITheme.COLOR_TEXT, true)
	content.add_child(info)

	var row := _button_row("Hồi sinh · Miễn phí" if cost == 0 else "Hồi sinh · %d Vàng" % cost, "ReviveButton",
		func() -> void: revive_chosen.emit(),
		"Kết thúc", "EndRunButton", func() -> void:
			if gold_now >= cost:
				_ask(true)
			else:
				end_chosen.emit())
	(row.get_node("ReviveButton") as Button).disabled = gold_now < cost


func _button_row(main_text: String, main_name: String, on_main: Callable, side_text: String, side_name: String, on_side: Callable) -> HBoxContainer:
	var row := make_row(18)
	var a := make_button(main_text, true, Vector2(280, 64), 22)
	a.name = main_name
	a.pressed.connect(on_main)
	row.add_child(a)
	var b := make_button(side_text, false, Vector2(170, 64), 20)
	b.name = side_name
	b.pressed.connect(on_side)
	row.add_child(b)
	content.add_child(row)
	return row


func _ask(on: bool) -> void:
	_confirming = on
	refresh()
	_focus_first.call_deferred()
