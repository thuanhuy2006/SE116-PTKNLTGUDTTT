extends "res://ui/endless/endless_modal_base.gd"

## Màn Tổng kết lượt chơi: tấm bản đồ cuộn. Trên đường đi là Boss đã hạ, Foxy đứng ở chặng đang tới; dưới là 3 con số chính
## và đội hình bằng hình (vũ khí + trang bị + sao + Thiên Phú, Echo, Lõi). Không ghi tên từng món.

signal replay_chosen
signal menu_chosen

const Catalog := preload("res://data/endless/endless_catalog.gd")
const SKULL := preload("res://assets/ui/icon-skull.svg")
## Các chặng trên tranh bản đồ (theo ảnh 1500 × 690, khớp tools/build_endless_map.py): cờ xuất phát rồi 4 chặng
const NODES := [Vector2(150, 236), Vector2(400, 176), Vector2(690, 250), Vector2(980, 170), Vector2(1290, 236)]
const MAP_W := 1500.0


func refresh() -> void:
	var b := begin_board()
	var run := erm()
	if run == null:
		return
	var s: Dictionary = run.get("last_summary")
	var w := kit._v(1500, 1740)
	var p := kit._group(b, "Paper", (wide.x - w) * 0.5, 60, w, 690)
	var map := kit._art(p, "map", 0, 0, w)
	map.size.y = 690.0 * kit.k
	kit._sign(p, "Giai đoạn %d – Trận %d" % [int(s.get("stage", 1)), int(s.get("round", 1))], w * 0.5, -26, 540).name = "ReachLabel"
	if bool(s.get("new_record", false)):
		kit._panel(p, &"btn_red", w * 0.5 + 290, -12, 220, 58, 14)
		kit._text(p, "Kỷ lục mới!", w * 0.5 + 290, -12, 220, 53, 28, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID).name = "NewRecordLabel"
	_journey(p, s, w / MAP_W)

	var kpis := [["bosses_defeated", "Boss đã hạ"], ["best_win_streak", "Chuỗi thắng"], ["total_gold_earned", "Vàng kiếm được"]]
	for i in 3:
		var kx := w * 0.5 - 420.0 + i * 300.0
		match i:
			0: kit._pic(p, SKULL, kx, 336, 56, Kit.RED)
			1: kit._img(p, &"flame", kx + 4, 336, 50, 57)
			2: kit._img(p, &"coin", kx, 336, 56, 56)
		kit._text(p, str(int(s.get(kpis[i][0], 0))), kx + 70, 322, 200, 52, 46, Kit.INK, Kit.FONT_H)
		kit._text(p, kpis[i][1], kx + 70, 366, 220, 34, 24, Kit.INK_SOFT, Kit.FONT_S)

	var weapons: Array = s.get("unlocked_weapons", [])
	var talents: Dictionary = s.get("weapon_talents", {})
	var items: Dictionary = s.get("weapon_items", {})
	var cw := (w - 180.0) / 4.0
	var n := weapons.size()
	var build := kit._group(p, "Build", (w - n * cw - (n - 1) * 20.0) * 0.5, 406, 0, 0)
	for i in n:
		_weapon_card(build, String(weapons[i]), items.get(weapons[i], []), int(talents.get(weapons[i], 0)), i * (cw + 20.0), cw)
	_extras(p, s, w)

	var again := board_button(b, "ReplayButton", &"btn_start", Rect2(wide.x * 0.5 - 320, 764, 380, 104), 30.0, func() -> void: replay_chosen.emit())
	kit._text(again, "Chơi lại", 0, 0, 380, 96, 50, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID, true)
	var menu := board_button(b, "MenuButton", &"btn_grey", Rect2(wide.x * 0.5 + 86, 774, 234, 84), 14.0, func() -> void: menu_chosen.emit())
	kit._text(menu, "Về Menu", 0, 0, 234, 78, 34, Kit.BTN_TEXT, Kit.FONT_H, Kit.MID)


## Boss đã hạ nằm trên đường (tối đa 3 Boss gần nhất, số còn lại gộp ở cờ xuất phát), Foxy ở chặng kế, chặng chưa tới là dấu hỏi.
func _journey(p: Control, s: Dictionary, sx: float) -> void:
	var log: Array = s.get("boss_log", [])
	var shown := log.slice(-3)
	var older := int(s.get("bosses_defeated", 0)) - shown.size()
	if older > 0:
		kit._panel(p, &"chip", NODES[0].x * sx - 52, 262, 104, 48, 20)
		kit._pic(p, SKULL, NODES[0].x * sx - 40, 272, 28)
		kit._text(p, "+%d" % older, NODES[0].x * sx - 6, 262, 54, 46, 28, Kit.CREAM, Kit.FONT_H).name = "OlderBosses"
	for i in 4:
		var at := Vector2(NODES[i + 1].x * sx, NODES[i + 1].y)
		if i < shown.size():
			var path := "res://assets/ui/endless/art/boss_%s.webp" % String(shown[i])
			if ResourceLoader.exists(path):
				kit._art(p, "boss_" + String(shown[i]), at.x - 72, at.y - 72, 144).name = "Beaten_%d" % i
			else:
				kit._pic(p, SKULL, at.x - 44, at.y - 44, 88, Kit.RED).name = "Beaten_%d" % i
			_tick(p, at + Vector2(48, 46))
		elif i == shown.size():
			kit._pic(p, UI_GLOW, at.x - 150, at.y - 150, 300)
			var foxy := kit._art(p, "foxy_win", at.x - 148, at.y - 128, 236)
			foxy.name = "FoxyHere"
			idle(foxy, "position:y", foxy.position.y + 3.0 * kit.k, foxy.position.y - 4.0 * kit.k, 1.4)
		else:
			kit._img(p, &"echo_none", at.x - 48, at.y - 48, 96, 96).modulate = Color("#6b4320")
			kit._text(p, "?", at.x - 40, at.y - 42, 80, 80, 56, Color(Kit.INK_SOFT, 0.8), Kit.FONT_H, Kit.MID)


## Dấu tích xanh: đã hạ
func _tick(p: Control, at: Vector2) -> void:
	var c := kit._group(p, "Tick", at.x - 32, at.y - 32, 64, 64)
	c.draw.connect(func() -> void:
		var r := c.size.x * 0.5
		var o := Vector2(r, r)
		c.draw_circle(o, r, Color("#fff5dc"), true, -1.0, true)
		c.draw_circle(o, r * 0.84, Color("#4f9a22"), true, -1.0, true)
		c.draw_polyline(PackedVector2Array([o + Vector2(-0.4, 0.04) * r, o + Vector2(-0.1, 0.34) * r, o + Vector2(0.42, -0.3) * r]), Color.WHITE, r * 0.24, true))


## Một vũ khí: tranh thật, đuôi cáo Thiên Phú, 3 ô Trang bị.
func _weapon_card(parent: Control, id: String, list: Array, talent: int, x: float, cw: float) -> void:
	var c := kit._group(parent, "Weapon_%s" % id, x, 0, cw, 146)
	kit._panel(c, &"bench", 0, 0, cw, 146, 14)
	kit._art(c, "weapon_" + id.to_lower(), -6, 2, 140)
	var s := minf(66.0, (cw - 158.0) / 3.0)
	var sx := cw - 14.0 - s * 3.0 - 12.0
	kit._img(c, StringName("tails%d" % clampi(talent, 0, 5)), sx + s * 1.5 + 6.0 - 50.0, 8, 100, 56)
	for i in 3:
		_item(c, list[i] if i < list.size() else null, sx + i * (s + 6.0), 70, s)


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
		parts.append(["echo", main_id, 84.0])
		if s.get("echo_item") is Dictionary:
			parts.append(["item", s.echo_item, 72.0])
	for sid in s.get("sub_echoes", []):
		parts.append(["echo", String(sid), 74.0])
	if not parts.is_empty() and not (s.get("augments", []) as Array).is_empty():
		parts.append(["gap", "", 0.0])
	for a in s.get("augments", []):
		parts.append(["core", String(a), 62.0])
	var gap := 34.0
	var total := -gap
	for d: Array in parts:
		total += float(d[2]) + gap
	var row := kit._group(p, "Extras", (w - total) * 0.5, 604, 0, 0)
	var x := 0.0
	for d: Array in parts:
		var c: float = d[2]
		match d[0]:
			"echo": kit._img(row, StringName(d[1]), x, -c * 0.5, c, c)
			"item": _item(row, d[1], x, -c * 0.5, c)
			"core":
				kit._core(row, d[1], x, -c * 0.5, c)
		x += c + gap
