extends "res://ui/endless/endless_modal_base.gd"

## Màn Tổng kết lượt chơi: đạt tới đâu, 3 con số chính, rồi đội hình bằng hình (vũ khí + trang bị + sao + Thiên Phú,
## Echo, Lõi). Không ghi tên từng món: người chơi vừa dùng chúng, nhận ra bằng hình.

signal replay_chosen
signal menu_chosen

const Catalog := preload("res://data/endless/endless_catalog.gd")
const SKULL := preload("res://assets/ui/icon-skull.svg")


func refresh() -> void:
	var b := begin_board()
	var run := erm()
	if run == null:
		return
	var s: Dictionary = run.get("last_summary")
	var w := kit._v(1300, 1460)
	var x := (wide.x - w) * 0.5
	for sx: float in [200.0, w - 200.0]:
		kit._panel(b, &"strap", x + sx - 6.0, -300, 12, 430, 4)
	var p := kit._group(b, "Paper", x, 112, w, 610)
	kit._panel(p, &"paper", 0, 0, w, 610, 14)
	kit._sign(p, "Giai đoạn %d – Trận %d" % [int(s.get("stage", 1)), int(s.get("round", 1))], w * 0.5, -46, 580).name = "ReachLabel"
	if bool(s.get("new_record", false)):
		kit._panel(p, &"btn_red", w - 260, -26, 220, 58, 14)
		kit._text(p, "Kỷ lục mới!", w - 260, -26, 220, 53, 28, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID).name = "NewRecordLabel"

	var kpis := [["bosses_defeated", "Boss đã hạ"], ["best_win_streak", "Chuỗi thắng"], ["total_gold_earned", "Vàng kiếm được"]]
	for i in 3:
		var kx := w * 0.5 - 480.0 + i * 330.0
		match i:
			0: kit._pic(p, SKULL, kx, 72, 66, Kit.RED)
			1: kit._img(p, &"flame", kx + 4, 72, 58, 66)
			2: kit._img(p, &"coin", kx, 73, 64, 64)
		kit._text(p, str(int(s.get(kpis[i][0], 0))), kx + 82, 58, 220, 58, 50, Kit.INK, Kit.FONT_H)
		kit._text(p, kpis[i][1], kx + 82, 108, 230, 36, 25, Kit.INK_SOFT, Kit.FONT_S)
	kit._img(p, &"dash", 40, 164, w - 80, 2)

	var weapons: Array = s.get("unlocked_weapons", [])
	var talents: Dictionary = s.get("weapon_talents", {})
	var items: Dictionary = s.get("weapon_items", {})
	var cw := (w - 140.0) / 4.0
	var n := weapons.size()
	var build := kit._group(p, "Build", (w - n * cw - (n - 1) * 20.0) * 0.5, 184, 0, 0)
	for i in n:
		_weapon_card(build, String(weapons[i]), items.get(weapons[i], []), int(talents.get(weapons[i], 0)), i * (cw + 20.0), cw)
	_extras(p, s, w)

	var foxy := kit._art(b, "foxy_win", x - 40.0, 560, 330)
	idle(foxy, "position:y", foxy.position.y + 3.0 * kit.k, foxy.position.y - 4.0 * kit.k, 1.4)
	kit._art(b, "chest", x + w - 250.0, 600, 270)

	var again := board_button(b, "ReplayButton", &"btn_start", Rect2(wide.x * 0.5 - 320, 752, 380, 108), 30.0, func() -> void: replay_chosen.emit())
	kit._text(again, "Chơi lại", 0, 0, 380, 100, 50, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID, true)
	var menu := board_button(b, "MenuButton", &"btn_grey", Rect2(wide.x * 0.5 + 86, 764, 234, 84), 14.0, func() -> void: menu_chosen.emit())
	kit._text(menu, "Về Menu", 0, 0, 234, 78, 34, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID)


## Một vũ khí: hình, đuôi cáo Thiên Phú, 3 ô Trang bị.
func _weapon_card(parent: Control, id: String, list: Array, talent: int, x: float, cw: float) -> void:
	var c := kit._group(parent, "Weapon_%s" % id, x, 0, cw, 230)
	kit._panel(c, &"bench", 0, 0, cw, 230, 14)
	kit._icon(c, id, 26, 22, 76, Kit.CREAM)
	kit._img(c, StringName("tails%d" % clampi(talent, 0, 5)), cw - 168, 20, 146, 82)
	var s := minf(84.0, (cw - 60.0) / 3.0)
	for i in 3:
		_item(c, list[i] if i < list.size() else null, (cw - s * 3.0 - 20.0) * 0.5 + i * (s + 10.0), 122, s)


func _item(parent: Control, it: Variant, x: float, y: float, s: float) -> void:
	var def: Resource = Catalog.item(String(it.get("id", ""))) if it is Dictionary else null
	kit._img(parent, &"slot_bag" if def != null else &"slot_empty", x, y, s, s)
	if def == null:
		return
	kit._icon(parent, String(it.id), x + 2, y + 1, s - 4)
	kit._stars(parent, x + s * 0.5, y + s - s * 0.24, int(it.get("star", 1)), s * 0.29)


## Echo (Chính to hơn, kèm Đồ Echo) rồi tới Lõi, căn giữa cả hàng.
func _extras(p: Control, s: Dictionary, w: float) -> void:
	var parts: Array = []      # [loại, id, cỡ]
	var main_id := String(s.get("main_echo", ""))
	if main_id != "":
		parts.append(["echo", main_id, 116.0])
		if s.get("echo_item") is Dictionary:
			parts.append(["item", s.echo_item, 72.0])
	for sid in s.get("sub_echoes", []):
		parts.append(["echo", String(sid), 82.0])
	if not parts.is_empty() and not (s.get("augments", []) as Array).is_empty():
		parts.append(["gap", "", 0.0])
	for a in s.get("augments", []):
		parts.append(["core", String(a), 74.0])
	var gap := 34.0
	var total := -gap
	for d: Array in parts:
		total += float(d[2]) + gap
	var row := kit._group(p, "Extras", (w - total) * 0.5, 504, 0, 0)
	var x := 0.0
	for d: Array in parts:
		var c: float = d[2]
		match d[0]:
			"echo": kit._img(row, StringName(d[1]), x, -c * 0.5, c, c)
			"item": _item(row, d[1], x, -c * 0.5, c)
			"core":
				kit._core(row, d[1], x, -c * 0.5, c)
		x += c + gap
