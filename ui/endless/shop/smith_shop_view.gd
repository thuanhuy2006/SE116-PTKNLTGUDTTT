extends RefCounted

## Dựng hình Cửa hàng Vô Tận "Quầy Bác Thợ Rèn" – chỉ bố cục, mọi thao tác gọi về `shop` (endless_shop_overlay.gd).
## Tọa độ viết theo hình phác 1600 x 900 (docs/superpowers/specs/2026-12-16-endless-smith-shop), nhân hệ số `k`;
## mái bạt và quầy gỗ phủ hết bề ngang, phần còn lại nằm giữa. Hình tĩnh lấy từ SmithAtlas (một ảnh duy nhất).

const Atlas := preload("res://ui/endless/shop/smith_atlas.gd")
const Info := preload("res://ui/endless/shop/smith_shop_info.gd")
const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const FONT_H := preload("res://assets/fonts/philosopher_bold.ttf")
const FONT_B := preload("res://assets/fonts/be_vietnam_pro_medium.ttf")
const FONT_S := preload("res://assets/fonts/be_vietnam_pro_semibold.ttf")

const WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]
const FRAMES := {&"Sword": "forest_sword", &"Fan": "forest_swamp", &"Gun": "desert", &"Hammer": "lava"}
const GLOWS := {&"Sword": Color("#8ff0d8"), &"Fan": Color("#8df0a8"), &"Gun": Color("#ffd98a"), &"Hammer": Color("#ff9d5c")}
const INK := Color("#4a2c17")
const INK_SOFT := Color("#8a5a2c")
const CREAM := Color("#ffe9b8")
const BTN_TEXT := Color("#fff5dc")
const GREEN := Color("#3f7d16")
const RED := Color("#b5371f")
const GEMS: Array[Color] = [Color("#b9cdc2"), Color("#4aa8ff"), Color("#d07bea"), Color("#ffc02e")]
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const OFFER_X := 314.0
const OFFER_STEP := 183.0

var shop: Control
var run: Node
var editable := true
var k := 0.72
var board: Control
var stats_box: Control
var detail_box: Control
var odds_box: Control


func _init(p_shop: Control) -> void:
	shop = p_shop


## Dựng lại toàn bộ vào `host`.
func build(host: Control, size: Vector2, p_run: Node, p_editable: bool) -> void:
	run = p_run
	editable = p_editable
	k = minf(size.x / 1600.0, size.y / 900.0)
	var wide := size / k
	var ox := (wide.x - 1600.0) * 0.5
	var root := _group(host, "Board", 0, 0, 0, 0)
	for i in ceili(wide.x / 158.0):
		_img(root, &"awning", i * 158.0, 0)
	for i in ceili(wide.x / 798.0):
		_img(root, &"counter", i * 798.0, wide.y - 320.0).flip_h = i % 2 == 1
	# màn cao hơn 16:9: quầy bám đáy, phần trên nằm giữa mái bạt và quầy
	var slack := wide.y - 900.0
	board = _group(root, "Upper", ox, slack * 0.5, 1600, 600)
	var lower := _group(root, "Lower", ox, slack, 1600, 900)
	_top_bar(_group(root, "TopBar", ox, 0, 1600, 100), ox)
	stats_box = _group(board, "StatsPanel", 24, 100, 268, 470)
	detail_box = _group(board, "DetailPanel", 1236, 94, 342, 480)
	if String(shop.get("active_tab")) == "echo":
		_echo_tab()
	else:
		_weapons_tab()
	_bench()
	_forge_corner(_group(lower, "ForgeCorner", 24, 606, 270, 290))
	_offers(lower)
	_start_button(lower)


## Vẽ lại cột Foxy + bảng chi tiết theo thứ đang xem (rê chuột chỉ cần phần này).
func fill_side(focus: Dictionary) -> void:
	for b: Control in [stats_box, detail_box]:
		for c in b.get_children():
			b.remove_child(c)
			c.queue_free()
	_stats(focus)
	_detail(focus)


# --- Khối dựng ----------------------------------------------------------------------------------------

func _place(parent: Control, c: Control, x: float, y: float, w: float, h: float) -> void:
	if not c is BaseButton:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	c.position = Vector2(x, y) * k
	c.size = Vector2(w, h) * k


func _group(parent: Control, n: String, x: float, y: float, w: float, h: float) -> Control:
	var c := Control.new()
	c.name = n
	_place(parent, c, x, y, w, h)
	return c


## Hình trong atlas, đặt theo khung (phần bóng tự tràn ra ngoài). w/h bỏ trống = cỡ gốc.
func _img(parent: Control, id: StringName, x: float, y: float, w: float = -1.0, h: float = -1.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Atlas.tex(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	var o := Atlas.spill(id)
	var base := (t.texture as AtlasTexture).region.size / Atlas.SCALE - Vector2(o, o) * 2.0
	var sx := w / base.x if w > 0.0 else 1.0
	var sy := h / base.y if h > 0.0 else 1.0
	_place(parent, t, x - o * sx, y - o * sy, (base.x + 2.0 * o) * sx, (base.y + 2.0 * o) * sy)
	return t


func _panel(parent: Control, id: StringName, x: float, y: float, w: float, h: float, corner: float) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override(&"panel", Atlas.box(id, corner, k))
	_place(parent, p, x, y, w, h)
	return p


## Chữ một dòng; dài hơn khung thì thu nhỏ vừa khít, không cắt.
func _text(parent: Control, s: String, x: float, y: float, w: float, h: float, size: float, color: Color = INK,
		font: Font = FONT_B, align: int = LEFT, outline: bool = false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override(&"font", font)
	var px := maxi(roundi(size * k), 8)
	while px > 8 and font.get_string_size(s, align, -1, px).x > w * k:
		px -= 1
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	if outline:
		l.add_theme_color_override(&"font_outline_color", Color(0.08, 0.04, 0.02, 0.9))
		l.add_theme_constant_override(&"outline_size", maxi(roundi(5 * k), 3))
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(parent, l, x, y, w, h)
	return l


## Đoạn văn nhiều dòng, trả về chiều cao đã dùng (đơn vị hình phác).
func _para(parent: Control, s: String, x: float, y: float, w: float, size: float, color: Color = INK, font: Font = FONT_B) -> float:
	var px := maxi(roundi(size * k), 8)
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_constant_override(&"line_spacing", 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var h := font.get_multiline_string_size(s, LEFT, w * k, px).y / k
	# đặt khung trước, gán chữ sau: gán lúc bề ngang còn 0 thì Label tính mỗi chữ một dòng, khung cao vọt
	_place(parent, l, x, y, w, h)
	l.text = s
	l.size = Vector2(w, h) * k
	return h


func _icon(parent: Control, id: String, x: float, y: float, s: float, tint: Color = Color.WHITE) -> Control:
	var c := UITheme.create_icon(id, Vector2.ZERO, tint)
	_place(parent, c, x, y, s, s)
	return c


## Nút vẽ bằng khung `id` trong atlas (trống = trong suốt, phủ lên hình). `into` = nút có sẵn (ô kéo thả).
func _button(parent: Control, n: String, id: StringName, x: float, y: float, w: float, h: float, corner: float, cb: Callable,
		enabled: bool = true, off_id: StringName = &"", into: Button = null) -> Button:
	var b := into if into != null else Button.new()
	b.name = n
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	var tints := {&"hover": Color(1.1, 1.08, 1.04), &"pressed": Color(0.84, 0.82, 0.8)}
	for st: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var use := off_id if st == &"disabled" and off_id != &"" else id
		var empty := use == &"" or st == &"focus"
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new() if empty else Atlas.box(use, corner, k, tints.get(st, Color.WHITE)))
	if cb.is_valid():
		b.pressed.connect(cb)
	_place(parent, b, x, y, w, h)
	return b


func _stars(parent: Control, cx: float, y: float, star: int, s: float) -> void:
	for i in star:
		_img(parent, &"star", cx - star * s * 0.5 + i * s, y, s, s)


func _price(parent: Control, cost: String, cx: float, cy: float, size: float) -> void:
	var w := FONT_H.get_string_size(cost, LEFT, -1, 100).x / 100.0 * size + 4.0
	var x := cx - (size + 6.0 + w) * 0.5
	_img(parent, &"coin", x, cy - size * 0.5, size, size)
	_text(parent, cost, x + size + 6.0, cy - size, w, size * 2.0 - 3.0, size, Color("#fff2cf"), FONT_H)


# --- Thanh trên ------------------------------------------------------------------------------------------

func _top_bar(p: Control, ox: float) -> void:
	_panel(p, &"chip", 24 - ox * 0.5, 14, 92, 42, 20)
	_text(p, "%d – %d" % [int(run.get("stage")), int(run.get("round_index"))], 24 - ox * 0.5, 14, 92, 40, 22, CREAM, FONT_H, MID)
	var right := 1576.0 + ox * 0.5
	_button(p, "CloseButton", &"btn_close", right - 46, 12, 46, 46, 20, shop.close)
	_img(p, &"close", right - 34, 24)
	var gold := str(int(run.get("gold")))
	var gw := maxf(FONT_H.get_string_size(gold, LEFT, -1, 100).x * 0.28 + 72.0, 96.0)
	var gx := right - 58.0 - gw
	_panel(p, &"chip", gx, 12, gw, 46, 20)
	_img(p, &"coin", gx + 16, 21, 28, 28)
	_text(p, gold, gx + 50, 12, gw - 62, 44, 28, Color("#ffe08a"), FONT_H).name = "GoldLabel"
	var tab := String(shop.get("active_tab"))
	var echo_open := String(run.get("main_echo")) != ""
	for t: Array in [["TabWeapons", "Vũ khí", "weapons", 566.0, true], ["TabEcho", "Echo", "echo", 808.0, echo_open]]:
		var on: bool = tab == t[2]
		var h := 64.0 if on else 54.0
		var b := _button(p, t[0], &"sign_on" if on else &"sign_off", t[3], 16.0 if on else 4.0, 228, h, 12, shop.set_center_tab.bind(t[2]), t[4])
		var col := CREAM if on else Color("#c9b28a")
		_text(b, t[1], 0, 0, 228, h - 2, 30, col if t[4] else Color(col, 0.5), FONT_H, MID, true)
		if not t[4]:
			_img(b, &"lock_off", 172, 13)


# --- Cột Foxy ----------------------------------------------------------------------------------------------

func _stats(focus: Dictionary) -> void:
	var p := stats_box
	_panel(p, &"paper", 0, 22, 268, 448, 14)
	_img(p, &"foxy", 14, 0)
	_text(p, "Foxy", 126, 40, 130, 50, 32, INK, FONT_H)
	var now := Info.stats(run)
	var then := Info.stats_if(run, focus)
	var rows: Array = Info.STAT_ROWS.filter(func(r: Array) -> bool: return r[4] or int(now[r[0]]) != 0 or int(then.get(r[0], 0)) != 0)
	var step := minf(39.0, 276.0 / rows.size())
	for i in rows.size():
		var r: Array = rows[i]
		var y := 112.0 + i * step
		var a := int(now[r[0]])
		var b := int(then.get(r[0], a))
		if a != b:
			_panel(p, &"row_hi" if b > a else &"row_hit", 14, y + 1, 240, step - 4, 9)
		var s := minf(step - 3.0, 34.0)
		_icon(p, r[2], 18 + (34 - s) * 0.5, y + (step - s) * 0.5 - 1, s)
		if a != b:
			_text(p, r[1], 58, y, 92, step - 2, 16)
			_text(p, "%d%s" % [b, r[3]], 192, y, 58, step - 2, 18, GREEN if b > a else RED, FONT_S, RIGHT)
			_text(p, "%d%s" % [a, r[3]], 150, y, 42, step - 2, 12.5, Color(INK, 0.55), FONT_S, RIGHT)
		else:
			_text(p, r[1], 58, y, 130, step - 2, 16)
			_text(p, "%d%s" % [a, r[3]], 190, y, 60, step - 2, 16, INK, FONT_S, RIGHT)
		if i < rows.size() - 1:
			_img(p, &"dash", 16, y + step - 2)
	var augs: Array = run.get("active_augments")
	_text(p, "Lõi", 18, 408, 40, 34, 17, Color("#8a3a1c"), FONT_H)
	var n := maxi(augs.size(), 3)
	var gap := minf(62.0, 190.0 / n)
	for i in n:
		var x := 68.0 + i * gap
		var own := i < augs.size()
		_img(p, &"core" if own else &"core_off", x, 402)
		if own:
			_icon(p, String(augs[i]), x + 6, 408, 32, Color("#fff6dc"))
			_button(p, "Core_%d" % i, &"", x - 6, 396, minf(56, gap), 56, 0, shop.look.bind({"kind": "augment", "id": String(augs[i])}))


# --- Tab Vũ khí --------------------------------------------------------------------------------------------

func _weapons_tab() -> void:
	var tab := _group(board, "WeaponsBoard", 0, 0, 1600, 600)
	var unlocked: Array = run.get("unlocked_weapons")
	var talents: Dictionary = run.get("weapon_talents")
	var items: Dictionary = run.get("weapon_items")
	var held := StringName(String(run.get("current_weapon")))
	var picked := _picked_item_id()
	for wi in 4:
		var w := WEAPONS[wi]
		var open := unlocked.has(w)
		var x := 308.0 + wi * 229.0
		var f := _group(tab, "Weapon_%s" % w, x, 108, 224, 376)
		if not open:
			f.modulate = Color(0.5, 0.48, 0.47)
		if w == held:
			_panel(f, &"frame_glow", 5, 8, 214, 358, 46)
		_frame(f, FRAMES[w], 0, 0, 224, 376)
		var use := _button(f, "EquipWeapon_%s" % w, &"", 40, 54, 144, 108, 0, shop._on_equip_weapon.bind(w), open and editable)
		_icon(use, String(w), 41, 8, 62)
		_text(use, Info.WEAPON_NAMES[String(w)], 0, 68, 144, 38, 27, GLOWS[w], FONT_H, MID, true)
		var own: Array = items.get(w, [])
		for i in Rules.WEAPON_SLOTS:
			var it = own[i] if i < own.size() else null
			var want := open and i == own.size() and picked != "" and Info.fits(picked, w)
			_slot(f, "Slot_%s_%d" % [w, i], it, {"zone": "weapon", "weapon": w, "index": i}, 32.0 + i * 55.0, 172, 50,
				open, shop._on_weapon_slot.bind(w, i), want)
		var lv := int(talents.get(w, 0))
		var t := _button(f, "Talent_%s" % w, &"", 36, 234, 152, 88, 0, shop.look.bind({"kind": "talent", "weapon": String(w)}), open)
		t.set_meta("tier", lv)
		_img(t, StringName("tails%d" % clampi(lv, 0, 5)), 4, 2, 143, 81)
		if not open:
			_panel(tab, &"tag_gold", x + 30, 264, 164, 34, 10)
			_text(tab, "Chọn ở giai đoạn %d" % (int(run.get("stage")) + 1), x + 37, 264, 150, 32, 16, Color("#ffe0a6"), FONT_H, MID)


func _frame(parent: Control, biome: String, x: float, y: float, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = UITheme.frame_texture(biome)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	_place(parent, t, x, y, w, h)
	return t


## Món đang định lắp (đồ trong túi đang chọn, hoặc thẻ hàng là trang bị).
func _picked_item_id() -> String:
	var f: Dictionary = shop.get("focus")
	match String(f.get("kind", "")):
		"item":
			var it = Info.item_at(run, f.loc)
			return String(it.id) if it is Dictionary and String(f.loc.zone) == "bench" else ""
		"offer":
			var o := Info.offer_at(run, int(f.index))
			return String(o.id) if String(o.get("kind", "")) == "item" and not bool(o.get("sold", false)) else ""
	return ""


func _slot(parent: Control, n: String, item: Variant, loc: Dictionary, x: float, y: float, s: float, open: bool, cb: Callable,
		want: bool = false) -> Button:
	var b: Button = shop.make_slot(loc, item, open and editable)
	var has := item is Dictionary
	var bag := String(loc.zone) == "bench"
	_button(parent, n, (&"slot_bag" if bag else &"slot") if has else &"slot_empty", x, y, s, s, 12, cb, has or (open and editable), &"", b)
	if want:
		_panel(b, &"slot_hi", 0, 0, s, s, 12)
		_img(b, &"plus", (s - 24) * 0.5, (s - 24) * 0.5)
	if not has:
		return b
	var id := String(item.id)
	_icon(b, id, -s * 0.04, -s * 0.06, s * 1.08)
	_stars(b, s * 0.5, s - 9, int(item.star), s * 0.29)
	if String(loc.zone) == "weapon" and not Info.fits(id, StringName(String(loc.weapon))):
		_panel(b, &"slot_warn", 0, 0, s, s, 12)
	if shop.get("selected_loc") == loc:
		_panel(b, &"slot_hi", 0, 0, s, s, 12)
	b.set_meta("item_id", id)
	_hover(b, {"kind": "item", "loc": loc})
	return b


func _hover(b: Control, focus: Dictionary) -> void:
	b.mouse_entered.connect(shop.peek_at.bind(focus))
	b.mouse_exited.connect(shop.peek_at.bind({}))


# --- Tab Echo ------------------------------------------------------------------------------------------------

func _echo_tab() -> void:
	var tab := _group(board, "EchoSquad", 308, 92, 916, 400)
	var main := String(run.get("main_echo"))
	var subs: Array = run.get("sub_echoes")
	_img(tab, &"link", 170, 60)
	_img(tab, &"link", 596, 60).flip_h = true
	for i in Rules.MAX_SUB_ECHOES:
		var id := String(subs[i]) if i < subs.size() else ""
		var b := _button(tab, "SubEcho_%d" % i, &"", [26.0, 664.0][i], 66, 222, 316, 0, shop.look.bind({"kind": "echo", "id": id}), id != "")
		var fr := _frame(b, "moon_spirit", 0, 0, 222, 316)
		if id == "":
			fr.modulate = Color(0.5, 0.5, 0.52)
			_img(b, &"echo_none", 67, 58)
			_panel(b, &"tag_blue", 28, 174, 166, 34, 10)
			_text(b, "Mở ở giai đoạn %d" % (Rules.ECHO_MIN_STAGE + 1 + i), 34, 174, 154, 32, 16, Color("#d8f1ff"), FONT_H, MID)
			continue
		var def: Resource = Catalog.echo(id)
		_img(b, StringName(id), 67, 58, 88, 88)
		_text(b, String(def.display_name), 20, 150, 182, 34, 24, (def.color as Color).lightened(0.55), FONT_H, MID, true)
		var sw := _button(b, "SwapEcho_%d" % i, &"btn_round", 84, 190, 54, 54, 24, shop._on_swap_main_echo.bind(id), editable)
		_img(sw, &"swap", 12, 11)
		_hover(b, {"kind": "echo", "id": id})
	var mdef: Resource = Catalog.echo(main)
	var card := _button(tab, "MainEchoCard", &"", 304, 2, 304, 396, 0, shop.look.bind({"kind": "echo", "id": main}))
	_panel(card, &"echo_glow", 8, 10, 288, 374, 60)
	_frame(card, "moon_spirit", 0, 0, 304, 396)
	_img(card, StringName(main), 90, 58)
	_text(card, String(mdef.display_name), 40, 186, 224, 42, 30, (mdef.color as Color).lightened(0.5), FONT_H, MID, true)
	_img(card, &"echo_ring", 79, 236)
	var skill: String = {"Kiếm": "Sword", "Quạt": "Fan", "Súng": "Gun", "Búa": "Hammer"}.get(String(mdef.weapon_hint), main)
	_icon(card, skill, 92, 249, 36)
	_panel(card, &"tag_blue", 118, 284, 42, 26, 8)
	_text(card, "%ds" % roundi(float(mdef.active_cooldown)), 118, 284, 42, 24, 16, Color.WHITE, FONT_H, MID)
	var item = run.get("echo_item")
	_slot(card, "EchoItemSlot", item, {"zone": "echo", "index": 0}, 165, 236, 62, true, shop._on_echo_item_slot, item == null and _picked_item_id() != "")
	_hover(card, {"kind": "echo", "id": main})


# --- Túi đồ --------------------------------------------------------------------------------------------------

func _bench() -> void:
	var p := _panel(board, &"bench", 314, 498, 904, 76, 18)
	var bag := TextureRect.new()
	bag.texture = load("res://assets/ui/icon-bag.svg")
	bag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(p, bag, 118, 18, 40, 40)
	var bench: Array = run.get("bench_items")
	for i in Rules.BENCH_SIZE:
		_slot(p, "Bench_%d" % i, bench[i] if i < bench.size() else null, {"zone": "bench", "index": i}, 176.0 + i * 62.0, 12, 50,
			true, shop._on_bench.bind(i))


# --- Bảng chi tiết + bác thợ rèn --------------------------------------------------------------------------------

func _detail(focus: Dictionary) -> void:
	var p := detail_box
	_panel(p, &"paper", 2, 102, 340, 378, 14)
	_img(p, &"smith", 0, 0)
	var merged := String(shop.get("last_merge_text"))
	_panel(p, &"bubble", 132, 8, 210, 64, 14)
	_para(p, "“%s”" % (merged if merged != "" and focus.is_empty() else Info.quote(run, focus)), 146, 17, 186, 15.5)
	var d := Info.describe(run, focus)
	if d.is_empty():
		_economy(p)
		return
	_img(p, StringName("thumb%d" % int(d.rarity)), 20, 138, 92, 92)
	var sub := String(d.sub)
	if d.has("echo"):
		_img(p, StringName(d.echo), 26, 144, 80, 80)
		sub = "Đang ra trận" if String(run.get("main_echo")) == String(d.echo) else "Đứng sau"
	elif d.has("tails"):
		_img(p, StringName("tails%d" % int(d.tails)), 23, 160, 86, 49)
	else:
		_icon(p, d.icon, 18, 136, 96, Color("#ffe9b8"))
	_text(p, d.name, 124, 146, 206, 40, 26, INK, FONT_H)
	if d.has("star"):
		for i in Rules.MAX_STAR:
			_img(p, &"star" if i < int(d.star) else &"star_off", 124 + i * 19, 190, 17, 17)
	_text(p, sub, 190 if d.has("star") else 124, 186, 140, 24, 14.5, INK_SOFT)
	var y := 244.0
	if d.has("tiers") and String(focus.kind) == "talent":
		_tiers(p, d.tiers, y)
		return
	if d.has("tiers"):      # thẻ hàng: chỉ bậc sắp mua
		var t: Array = d.tiers[int(d.tails) - 1]
		_text(p, t[0], 124, 188, 206, 26, 16, INK_SOFT)
		d["effect"] = t[1]
	if not d.lines.is_empty():
		y += _para(p, "   ".join(PackedStringArray(d.lines)), 20, y, 306, 17, GREEN, FONT_S) + 6.0
	if String(d.effect) != "":
		y += _para(p, d.effect, 20, y, 306, 15.5) + 8.0
	if d.has("passive"):
		_img(p, &"dash", 20, y + 3, 304, 2)
		_para(p, "Khi đứng sau: " + String(d.passive), 20, y + 14, 306, 15, INK_SOFT)
		return
	match String(focus.kind):
		"offer":
			_offer_actions(p, Info.offer_at(run, int(focus.index)), y)
		"item":
			_item_actions(p, d, focus.loc, y)


func _offer_actions(p: Control, o: Dictionary, y: float) -> void:
	var ok := editable and int(run.get("gold")) >= int(o.cost)
	if String(o.kind) == "item":
		_merge_row(p, String(o.id), 1, 1, y)
		ok = ok and bool(run.call("_can_receive_item", String(o.id)))
	var b := _button(p, "BuyButton", &"btn_gold", 24, 406, 294, 54, 14, shop.buy_focus, ok, &"btn_grey")
	_text(b, "Mua", 60, 0, 80, 50, 25, BTN_TEXT, FONT_H, RIGHT)
	_price(b, str(int(o.cost)), 186, 26, 25)


func _item_actions(p: Control, d: Dictionary, loc: Dictionary, y: float) -> void:
	var id := String(d.icon)
	var note := ""
	if String(loc.zone) == "weapon" and not Info.fits(id, StringName(String(loc.weapon))):
		note = "Không hợp vũ khí này, chỉ cộng chỉ số."
	elif String(loc.zone) == "echo":
		note = "Echo đeo: Foxy nhận 50% chỉ số." if Info.ECHO_DEFENSIVE_ITEMS.has(id) else "Echo đeo: chạy khi Echo ra chiêu."
	if note != "":
		y += _para(p, note, 20, y, 306, 14.5, RED) + 4.0
	_merge_row(p, id, int(d.star), 0, y)
	if String(loc.zone) == "bench":
		var e := _button(p, "EquipButton", &"btn_teal", 24, 406, 142, 54, 14, shop.equip_focus, editable and shop.can_equip_focus(), &"btn_grey")
		_text(e, "Lắp", 0, 0, 142, 50, 22, BTN_TEXT, FONT_H, MID)
	else:
		var room := (run.get("bench_items") as Array).size() < Rules.BENCH_SIZE
		var u := _button(p, "UnequipButton", &"btn_teal", 24, 406, 142, 54, 14, shop.unequip_focus, editable and room, &"btn_grey")
		_text(u, "Tháo", 0, 0, 142, 50, 22, BTN_TEXT, FONT_H, MID)
	var sell := _button(p, "SellButton", &"btn_red", 176, 406, 142, 54, 14, shop._on_sell, editable, &"btn_grey")
	_text(sell, "Bán", 14, 0, 46, 50, 22, BTN_TEXT, FONT_H, RIGHT)
	_price(sell, str(Rules.sell_price(int(Catalog.item(id).cost), int(d.star))), 98, 26, 22)


## Còn mấy bản nữa thì lên sao: hình số sao kế + "1/3".
func _merge_row(p: Control, id: String, star: int, extra: int, y: float) -> void:
	if star >= Rules.MAX_STAR:
		return
	var have := mini(int(run.call("count_owned_copies", id, star)) + extra, 3)
	for i in star + 1:
		_img(p, &"star", 20 + i * 20, y + 3, 18, 18)
	_text(p, "%d/3" % have, 26 + (star + 1) * 20, y, 60, 24, 16, GREEN if have >= 3 else RED, FONT_S)


func _tiers(p: Control, tiers: Array, y: float) -> void:
	for i in tiers.size():
		var t: Array = tiers[i]
		_img(p, &"price" if t[2] else &"price_off", 20, y + 3, 30, 30)
		_text(p, str(i + 1), 20, y + 2, 30, 30, 16, Color("#fff2cf"), FONT_H, MID)
		_para(p, t[1], 60, y, 270, 13.5, INK if t[2] else Color(INK, 0.6))
		y += 45.0


## Không chọn gì: vàng sẽ nhận khi thắng trận này.
func _economy(p: Control) -> void:
	var stage := int(run.get("stage"))
	var boss := bool(run.call("is_boss_round"))
	var locked := Rules.interest_locked_for(run.get("active_augments"))
	var rows := [["Lương", Rules.boss_reward(stage) if boss else Rules.round_reward(stage)], ["Lãi", int(run.call("current_interest"))],
		["Chuỗi thắng", Rules.streak_bonus(int(run.get("win_streak")) + 1)]]
	_text(p, "Thắng trận này", 136, 112, 190, 40, 24, INK, FONT_H)
	var total := 0
	for i in rows.size():
		var y := 172.0 + i * 50.0
		total += int(rows[i][1])
		_text(p, rows[i][0], 24, y, 170, 40, 18)
		_text(p, "Khóa" if i == 1 and locked else "+%d" % rows[i][1], 200, y, 84, 40, 20, INK, FONT_S, RIGHT)
		_img(p, &"coin", 292, y + 8, 24, 24)
		_img(p, &"dash", 24, y + 44, 294, 2)
	_text(p, "+%d" % total, 124, 336, 152, 56, 40, GREEN, FONT_H, RIGHT)
	_img(p, &"coin", 284, 348, 34, 34)


# --- Góc lò rèn -----------------------------------------------------------------------------------------------------

func _forge_corner(p: Control) -> void:
	var lv := int(run.get("shop_level"))
	var top := lv >= Rules.SHOP_MAX_LEVEL
	var need := Rules.shop_exp_to_next(lv)
	var have := int(run.get("shop_exp"))
	var gold := int(run.get("gold"))
	_img(p, &"flame", 0, 4)
	_text(p, "Cấp %d" % lv, 38, 2, 120, 38, 27, CREAM, FONT_H, LEFT, true)
	_text(p, "Tối đa" if top else "%d/%d" % [have, need], 160, 2, 110, 38, 21, Color("#ffd27a"), FONT_H, RIGHT, true)
	_panel(p, &"bar", 0, 44, 270, 13, 6)
	var fill := 1.0 if top else clampf(float(have) / maxf(need, 1.0), 0.0, 1.0)
	if fill > 0.0:
		_panel(p, &"bar_fill", 2, 46, maxf(266.0 * fill, 11.0), 9, 4)
	odds_box = _button(p, "OddsRow", &"odds", 0, 69, 270, 72, 12, shop.toggle_odds)
	fill_odds(false)
	var cost := int(run.call("buy_exp_cost"))
	var up := _button(p, "BuyExpButton", &"btn_red", 0, 156, 270, 52, 14, shop._on_buy_exp, editable and not top and gold >= cost, &"btn_grey")
	_img(up, &"up", 16, 11)
	_text(up, "Nâng lò", 54, 0, 120, 48, 22, BTN_TEXT, FONT_H)
	if not top:
		_price(up, str(cost), 226, 25, 25)
	up.mouse_entered.connect(shop.show_next_odds.bind(true))
	up.mouse_exited.connect(shop.show_next_odds.bind(false))
	var free := int(run.get("reroll_free_tokens"))
	var re := _button(p, "RerollButton", &"btn_teal", 0, 222, 270, 52, 14, shop._on_reroll, editable and (free > 0 or gold >= Rules.REROLL_COST), &"btn_grey")
	_img(re, &"refresh", 15, 10)
	_text(re, "Đổi hàng", 54, 0, 120, 48, 22, BTN_TEXT, FONT_H)
	if free > 0:
		_text(re, "Miễn phí ×%d" % free, 152, 0, 106, 48, 18, Color("#ffe08a"), FONT_H, RIGHT)
	else:
		_price(re, str(Rules.REROLL_COST), 226, 25, 25)


## Bảng tỉ lệ ra đồ; `next` = hiện thêm số của cấp kế.
func fill_odds(next: bool) -> void:
	for c in odds_box.get_children():
		odds_box.remove_child(c)
		c.queue_free()
	var lv := int(run.get("shop_level"))
	var now := Info.odds(lv)
	var then := Info.odds(lv + 1) if next and lv < Rules.SHOP_MAX_LEVEL else []
	for i in 4:
		var on: bool = int(now[i]) > 0 or (not then.is_empty() and int(then[i]) > 0)
		var cell := _group(odds_box, "Odds_%d" % i, i * 67.5, 0, 67.5, 72)
		cell.modulate.a = 1.0 if on else 0.34
		_img(cell, StringName("gem%d" % i), 24.7, 6 if not then.is_empty() else 13)
		if then.is_empty():
			_text(cell, "%d%%" % now[i], 2, 38, 63.5, 28, 18, GEMS[i], FONT_S, MID)
		else:
			_text(cell, "%d%%" % now[i], 2, 26, 63.5, 20, 13, Color(GEMS[i], 0.65), FONT_S, MID)
			_img(cell, &"next", 5, 51, 13, 10)
			_text(cell, "%d%%" % then[i], 18, 44, 47, 24, 18, GEMS[i], FONT_S, MID)


# --- Thẻ hàng ---------------------------------------------------------------------------------------------------------

func _offers(lower: Control) -> void:
	var zone: Control = shop.make_sell_zone(editable)
	zone.name = "ShopSellDropZone"
	_place(lower, zone, OFFER_X - 4, 606, 5 * OFFER_STEP, 290)
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := _group(zone, "Offers", 4, 0, 5 * OFFER_STEP, 290)
	var offers: Array = run.get("locked_shop_offers")
	for i in offers.size():
		_card(row, i, offers[i])
	var veil := _panel(zone, &"btn_red", 0, 8, 5 * OFFER_STEP - 4, 270, 14)
	veil.name = "SellDropOverlay"
	veil.modulate.a = 0.94
	zone.set("sell_veil", veil)
	zone.set("sell_label", _text(veil, "Bán", 0, 0, 5 * OFFER_STEP, 264, 44, CREAM, FONT_H, MID))
	veil.visible = false


func _card(row: Control, i: int, o: Dictionary) -> void:
	var focus: Dictionary = shop.get("focus")
	var sold := bool(o.get("sold", false))
	var sel: bool = String(focus.get("kind", "")) == "offer" and int(focus.index) == i and not sold
	var r := int(o.get("rarity", 0))
	var h := _group(row, "OfferCard_%d" % i, i * OFFER_STEP, 6 if sel else 18, 172, 262)
	_img(h, &"strap", 82, -24)
	var b := _button(h, "Offer_%d" % i, StringName("card%d" % r), 0, 0, 172, 262, 28, shop._on_offer.bind(i), not sold)
	if sold:
		h.modulate = Color(0.45, 0.42, 0.4, 0.55)
		return
	var d := Info.describe_offer(run, o)
	var copies := int(run.call("count_owned_copies", String(o.id), 1)) if String(o.kind) == "item" else 0
	if sel:
		_panel(b, &"card_glow", 0, 0, 172, 262, 28)
	elif copies >= 2:
		_panel(b, &"card_merge", 0, 0, 172, 262, 28)
	_img(b, StringName("thumb%d" % r), 28, 30)
	if d.has("tails"):
		_img(b, StringName("tails%d" % int(d.tails)), 34, 52, 104, 59)
	else:
		_icon(b, d.icon, 32, 28, 108)
	if String(d.weapon) != "":
		_img(b, &"badge", 116, 106)
		_icon(b, d.weapon, 122, 112, 22, CREAM)
	if copies >= 2:
		_img(b, &"merge", 26, 106)
	elif copies == 1:
		_text(b, "×2", 35, 112, 34, 28, 17, Color("#ffd45e"), FONT_H, LEFT, true)
	_text(b, d.name, 7, 139, 158, 28, 18.5, INK, FONT_H, MID)
	for n in d.card_lines.size():
		_text(b, d.card_lines[n], 8, 168 + n * 21, 156, 22, 15, Color("#6a3d18"), FONT_S, MID)
	_img(b, &"price_off" if int(run.get("gold")) < int(o.cost) else &"price", 132, -8)
	_text(b, str(int(o.cost)), 132, -10, 48, 48, 24, Color("#fff2cf"), FONT_H, MID)
	_hover(b, {"kind": "offer", "index": i})
	var locked := bool(o.get("locked", false))
	var l := _button(h, "Lock_%d" % i, &"", 2, 214, 46, 46, 0, shop._on_toggle_lock.bind(i), editable)
	_img(l, &"lock_on" if locked else &"lock_off", 9, 8).modulate.a = 1.0 if locked else 0.6


func _start_button(lower: Control) -> void:
	var boss := bool(run.call("is_boss_round")) and editable
	var b := _button(lower, "StartButton", &"btn_start", 1246, 672, 330, 150, 30, shop._on_start, editable, &"btn_start_off")
	b.text = "Đang đánh" if not editable else ("Gặp trùm!" if boss else "Ra sân!")
	b.add_theme_font_override(&"font", FONT_H)
	b.add_theme_font_size_override(&"font_size", roundi((54 if editable else 42) * k))
	for c in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_disabled_color"]:
		b.add_theme_color_override(c, BTN_TEXT)
	b.add_theme_color_override(&"font_outline_color", Color("#8a2f10"))
	b.add_theme_constant_override(&"outline_size", maxi(roundi(6 * k), 3))
	for st in [&"normal", &"hover", &"pressed", &"disabled"]:
		b.get_theme_stylebox(st).content_margin_bottom = (50 if boss else 8) * k
	if boss:
		_text(b, String(run.call("boss_name", int(run.get("stage")))), 15, 92, 300, 34, 21, Color("#ffe08a"), FONT_H, MID, true).name = "BossLabel"
