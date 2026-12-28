class_name EndlessReviveModal
extends EndlessModalBase

## Hồi sinh bằng Vàng (bậc giá 5 → 20 → 40 → 80, hồi 50% Máu Tối Đa + bất tử 3s). Bỏ cuộc lúc còn đủ Vàng thì hỏi lại
## một lần (nút Hồi sinh ngay cạnh, dễ bấm nhầm); không đủ Vàng thì kết thúc luôn.

signal revive_chosen
signal end_chosen

var cost: int = 0
var _confirming := false


func open() -> void:
	_confirming = false
	super.open()


func refresh() -> void:
	var b := begin_board()
	var run := erm()
	if run == null:
		return
	cost = int(run.call("next_revive_cost"))
	var gold_now := int(run.get("gold"))
	var can := gold_now >= cost
	var w := 720.0
	var x := (wide.x - w) * 0.5
	for sx: float in [150.0, w - 150.0]:
		kit._panel(b, &"strap", x + sx - 6.0, -300, 12, 536, 4)
	var p := kit._group(b, "Paper", x, 222, w, 440)
	kit._panel(p, &"paper", 0, 0, w, 440, 14)
	kit._sign(p, "Kết thúc lượt này?" if _confirming else "Foxy gục ngã!", w * 0.5, -44, 500)
	kit._art(p, "foxy_fallen", w * 0.5 - 104, 72, 208)
	_dizzy(p, w * 0.5 - 50, 78)
	if _confirming:
		kit._text(p, "Đã tới %d – %d" % [int(run.get("stage")), int(run.get("round_index"))], 30, 222, w - 60, 50, 34, Kit.INK, Kit.FONT_H, Kit.MID)
		_main_button(p, "KeepButton", "Chơi tiếp", -1, func() -> void: _ask(false), true)
		_side_button(p, "ConfirmEndButton", func() -> void: end_chosen.emit())
		return
	kit._panel(p, &"chip", w - 178, 62, 148, 62, 20)
	kit._img(p, &"coin", w - 160, 76, 34, 34)
	kit._text(p, str(gold_now), w - 116, 62, 78, 60, 36, Color("#ffe08a") if can else Color("#ff9a80"), Kit.FONT_H).name = "GoldLabel"
	kit._text(p, "Hồi 50% máu" if can else "Không đủ Vàng", 30, 222, w - 60, 50, 34, Kit.INK if can else Kit.RED, Kit.FONT_H, Kit.MID)
	_main_button(p, "ReviveButton", "Hồi sinh", cost, func() -> void: revive_chosen.emit(), can)
	_side_button(p, "EndRunButton", func() -> void:
		if can:
			_ask(true)
		else:
			end_chosen.emit())


## Ba ngôi sao quay vòng trên đầu Foxy
func _dizzy(p: Control, cx: float, cy: float) -> void:
	for i in 3:
		var s := kit._img(p, &"star", 0, 0, 30, 30)
		var orbit := func(a: float) -> void:
			var t := a + TAU * i / 3.0
			s.position = Vector2(cx + cos(t) * 78.0, cy + sin(t) * 20.0) * kit.k - s.size * 0.5
			s.modulate.a = 0.75 + 0.25 * sin(t)
		orbit.call(0.0)
		s.create_tween().set_loops().tween_method(orbit, 0.0, TAU, 2.4)


## Nút cam lớn; `price` ≥ 0 thì kèm huy hiệu giá (0 = miễn phí).
func _main_button(p: Control, n: String, text: String, price: int, cb: Callable, enabled: bool) -> void:
	var b := board_button(p, n, &"btn_start", Rect2(40, 296, 400, 106), 30.0, cb, enabled, &"btn_start_off")
	if price < 0:
		kit._text(b, text, 0, 0, 400, 98, 46, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID, true)
		return
	kit._text(b, text, 24, 0, 220, 98, 46, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID, true)
	if price == 0:
		kit._text(b, "miễn phí", 246, 0, 134, 98, 28, Kit.CREAM, Kit.FONT_H, Kit.MID, true)
	else:
		kit._panel(b, &"chip", 258, 18, 118, 60, 20)
		kit._price(b, str(price), 317, 48, 34)


func _side_button(p: Control, n: String, cb: Callable) -> void:
	var b := board_button(p, n, &"btn_grey", Rect2(466, 306, 214, 86), 14.0, cb)
	kit._text(b, "Kết thúc", 0, 0, 214, 80, 34, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID)


func _ask(on: bool) -> void:
	_confirming = on
	refresh()
	_focus_first.call_deferred()
