extends RefCounted

## Dựng hình Cửa hàng Vô Tận "Quầy Bác Thợ Rèn" – chỉ bố cục, mọi thao tác gọi về `shop` (endless_shop_overlay.gd).
## Tọa độ viết theo hình phác 1600 x 900 (docs/superpowers/specs/2026-12-16-endless-smith-shop), nhân hệ số `k`;
## mái bạt và quầy gỗ phủ hết bề ngang. Hình tĩnh lấy từ SmithAtlas (một ảnh duy nhất).
## PC và điện thoại dùng CHUNG bố cục: màn càng dài (`wide_t` 0 = 16:9 → 1 = 20:9) thì cột, ô, chữ càng nở ra lấp bề ngang dư –
## mỗi số đo viết `_v(số 16:9, số 20:9)`.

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
## Bề ngang thiết kế (cao luôn 900) của màn 16:9 và 20:9.
const WIDE_PC := 1600.0
const WIDE_PHONE := 2000.0

var shop: Control
var run: Node
var editable := true
var k := 0.72
var wide_t := 0.0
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
	k = minf(size.x / WIDE_PC, size.y / 900.0)
	var wide := size / k
	wide_t = clampf((wide.x - WIDE_PC) / (WIDE_PHONE - WIDE_PC), 0.0, 1.0)
	var w := lerpf(WIDE_PC, WIDE_PHONE, wide_t)
	var ox := (wide.x - w) * 0.5
	var root := _group(host, "Board", 0, 0, 0, 0)
	for i in ceili(wide.x / 158.0):
		_img(root, &"awning", i * 158.0, 0)
	for i in ceili(wide.x / 798.0):
		_img(root, &"counter", i * 798.0, wide.y - 320.0).flip_h = i % 2 == 1
	# màn cao hơn 16:9: quầy bám đáy, phần trên nằm giữa mái bạt và quầy
	var slack := wide.y - 900.0
	board = _group(root, "Upper", ox, slack * 0.5, w, 600)
	var lower := _group(root, "Lower", ox, slack, w, 900)
	_top_bar(_group(root, "TopBar", ox, 0, w, 100), w)
	stats_box = _group(board, "StatsPanel", _v(24, 61), _v(122, 97), _v(268, 320), _v(448, 478))
	_cores(_group(board, "Cores", _v(24, 61), _v(122, 97), _v(268, 320), _v(448, 478)))
	detail_box = _group(board, "DetailPanel", _v(1236, 1572), _v(122, 97), _v(340, 367), _v(448, 478))
	if String(shop.get("active_tab")) == "echo":
		_echo_tab()
	else:
		_weapons_tab()
	_bench()
	_forge_corner(_group(lower, "ForgeCorner", _v(24, 61), _v(606, 602), _v(270, 320), 290))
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


## Số đo theo độ dài màn hình: `pc` ở 16:9, `phone` ở 20:9.
func _v(pc: float, phone: float) -> float:
	return lerpf(pc, phone, wide_t)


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


## Đoạn văn nhiều dòng, trả về chiều cao đã dùng (đơn vị hình phác). Cao quá `max_h` thì thu nhỏ chữ.
func _para(parent: Control, s: String, x: float, y: float, w: float, size: float, color: Color = INK, font: Font = FONT_B,
		max_h: float = INF) -> float:
	var px := maxi(roundi(size * k), 8)
	var h := font.get_multiline_string_size(s, LEFT, w * k, px).y / k
	while h > max_h and px > 8:
		px -= 1
		h = font.get_multiline_string_size(s, LEFT, w * k, px).y / k
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_constant_override(&"line_spacing", 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

func _top_bar(p: Control, w: float) -> void:
	var h := _v(46, 70)
	var left := _v(24, 61)
	_panel(p, &"chip", left, 12, _v(92, 130), h, 20)
	_text(p, "%d – %d" % [int(run.get("stage")), int(run.get("round_index"))], left, 12, _v(92, 130), h - 2, _v(22, 33), CREAM, FONT_H, MID)
	var right := w - left
	_button(p, "CloseButton", &"btn_close", right - h, 12, h, h, 20, shop.close)
	var xs := _v(22, 34)
	_img(p, &"close", right - (h + xs) * 0.5, 12 + (h - xs) * 0.5, xs, xs)
	var gold := str(int(run.get("gold")))
	var fs := _v(28, 42)
	var gw := maxf(FONT_H.get_string_size(gold, LEFT, -1, 100).x / 100.0 * fs + fs * 2.5, fs * 3.4)
	var gx := right - h - 12.0 - gw
	_panel(p, &"chip", gx, 12, gw, h, 20)
	_img(p, &"coin", gx + fs * 0.55, 12 + (h - fs) * 0.5, fs, fs)
	_text(p, gold, gx + fs * 1.8, 12, gw - fs * 2.2, h - 2, fs, Color("#ffe08a"), FONT_H).name = "GoldLabel"
	var tab := String(shop.get("active_tab"))
	var echo_open := String(run.get("main_echo")) != ""
	var tw := _v(228, 300)
	for t: Array in [["TabWeapons", "Vũ khí", "weapons", -1.0, true], ["TabEcho", "Echo", "echo", 0.0, echo_open]]:
		var on: bool = tab == t[2]
		var th := _v(64, 76) if on else _v(54, 68)
		var b := _button(p, t[0], &"sign_on" if on else &"sign_off", w * 0.5 + t[3] * (tw + 14.0) + 7.0, _v(16, 12) if on else 4.0, tw, th, 12,
			shop.set_center_tab.bind(t[2]), t[4])
		var col := CREAM if on else Color("#c9b28a")
		_text(b, t[1], 0, 0, tw, th - 2, _v(30, 41), col if t[4] else Color(col, 0.5), FONT_H, MID, true)
		if not t[4]:
			_img(b, &"lock_off", tw - 56, (th - 28) * 0.5)


# --- Cột Foxy ----------------------------------------------------------------------------------------------

func _stats(focus: Dictionary) -> void:
	var p := stats_box
	var w := _v(268, 320)
	var h := _v(448, 478)
	_panel(p, &"paper", 0, 0, w, h, 14)
	_img(p, &"foxy", _v(14, 10), _v(-22, -8), _v(100, 92), _v(100, 92))
	_text(p, "Foxy", _v(126, 116), _v(18, 14), 130, 50, _v(32, 40), INK, FONT_H)
	var now := Info.stats(run)
	var then := Info.stats_if(run, focus)
	var rows: Array = Info.STAT_ROWS.filter(func(r: Array) -> bool: return r[4] or int(now[r[0]]) != 0 or int(then.get(r[0], 0)) != 0)
	var step := _v(276, 326) / maxf(rows.size(), 7.0)
	var fs := minf(_v(16, 25), step * 0.6)
	var ic := minf(step - 3.0, _v(34, 44))
	var name_x := _v(58, 64)
	var num := _v(60, 66)
	var old := _v(42, 48)
	for i in rows.size():
		var r: Array = rows[i]
		var y := _v(90, 84) + i * step
		var a := int(now[r[0]])
		var b := int(then.get(r[0], a))
		var num_x := w - _v(18, 14) - num
		if a != b:
			_panel(p, &"row_hi" if b > a else &"row_hit", _v(14, 8), y + 1, w - _v(28, 16), step - 4, 9)
		_icon(p, r[2], _v(18, 14) + (_v(34, 44) - ic) * 0.5, y + (step - ic) * 0.5 - 1, ic)
		var ny := y
		if b == Info.row_cap(r[0]):      # chữ nhỏ dưới con số, số nhích lên nhường chỗ
			ny -= step * 0.17
			_text(p, "Tối đa", num_x, y + step * 0.5, num, step * 0.42, _v(11.5, 17), Color("#b5531c"), FONT_S, RIGHT)
		if a != b:
			_text(p, r[1], name_x, y, num_x - old - name_x, step - 2, fs)
			_text(p, "%d%s" % [b, r[3]], num_x, ny, num, step - 2, fs + 2, GREEN if b > a else RED, FONT_S, RIGHT)
			_text(p, "%d%s" % [a, r[3]], num_x - old, ny, old, step - 2, _v(12.5, 20), Color(INK, 0.55), FONT_S, RIGHT)
		else:
			_text(p, r[1], name_x, y, num_x - name_x, step - 2, fs)
			_text(p, "%d%s" % [a, r[3]], num_x, ny, num, step - 2, fs, INK, FONT_S, RIGHT)
		if i < rows.size() - 1:
			_img(p, &"dash", 16, y + step - 2, w - 32, 2)
	_text(p, "Lõi", 18, _v(385, 424), 54, 34, _v(17, 25), Color("#8a3a1c"), FONT_H)


## Hàng ô Lõi, nằm ngoài `stats_box`: rê chuột vẽ lại cột Foxy, nút mà nằm trong đó thì bị xóa ngay dưới con trỏ.
func _cores(p: Control) -> void:
	var w := _v(268, 320)
	var augs: Array = run.get("active_augments")
	var cy := _v(380, 414)
	var cs := _v(44, 54)
	var n := maxi(augs.size(), 3)
	var gap := minf(_v(62, 78), (w - 82.0) / n)
	for i in n:
		var x := _v(68, 76) + i * gap
		var own := i < augs.size()
		var look := {"kind": "augment", "id": String(augs[i]) if own else "", "index": i}
		if shop.get("focus") == look:
			var hi := _panel(p, &"slot_hi", x - 4, cy - 4, cs + 8, cs + 8, 12)
			hi.name = "Picked"
			hi.pivot_offset = hi.size * 0.5
			hi.rotation_degrees = 45.0
		_img(p, &"core" if own else &"core_off", x, cy, cs, cs)
		if own:
			_icon(p, String(augs[i]), x + cs * 0.14, cy + cs * 0.14, cs * 0.72, Color("#fff6dc"))
		_hover(_button(p, "Core_%d" % i, &"", x - 6, cy - 6, minf(cs + 12, gap), cs + 12, 0, shop.look.bind(look)), look)


# --- Tab Vũ khí --------------------------------------------------------------------------------------------

func _weapons_tab() -> void:
	var tab := _group(board, "WeaponsBoard", 0, 0, 1600, 600)
	var unlocked: Array = run.get("unlocked_weapons")
	var talents: Dictionary = run.get("weapon_talents")
	var items: Dictionary = run.get("weapon_items")
	var held := StringName(String(run.get("current_weapon")))
	var picked := _picked_item_id()
	var fw := _v(224, 283)
	var fh := _v(376, 372)
	var top := _v(108, 92)
	for wi in 4:
		var w := WEAPONS[wi]
		var open := unlocked.has(w)
		var x := _v(308, 397) + wi * _v(229, 291)
		var f := _group(tab, "Weapon_%s" % w, x, top, fw, fh)
		if not open:
			f.modulate = Color(0.5, 0.48, 0.47)
		if w == held:
			_panel(f, &"frame_glow", 5, 8, fw - 10, fh - 18, 46)
		_frame(f, FRAMES[w], 0, 0, fw, fh)
		var bw := _v(144, 200)
		var ic := _v(62, 64)
		var use := _button(f, "EquipWeapon_%s" % w, &"", (fw - bw) * 0.5, _v(54, 40), bw, _v(108, 112), 0, shop._on_equip_weapon.bind(w), open and editable)
		_icon(use, String(w), (bw - ic) * 0.5, 8, ic)
		_text(use, Info.WEAPON_NAMES[String(w)], 0, _v(68, 68), bw, _v(38, 44), _v(27, 38), GLOWS[w], FONT_H, MID, true)
		var own: Array = items.get(w, [])
		var ss := _v(50, 78)
		var st := _v(55, 82)
		for i in Rules.WEAPON_SLOTS:
			var it = own[i] if i < own.size() else null
			var want := open and i == own.size() and picked != "" and Info.fits(picked, w)
			_slot(f, "Slot_%s_%d" % [w, i], it, {"zone": "weapon", "weapon": w, "index": i}, (fw - st * 2.0 - ss) * 0.5 + i * st, _v(172, 156), ss,
				open, shop._on_weapon_slot.bind(w, i), want)
		var lv := int(talents.get(w, 0))
		var tw := _v(152, 180)
		var look := {"kind": "talent", "weapon": String(w)}
		var t := _button(f, "Talent_%s" % w, &"", (fw - tw) * 0.5, _v(234, 246), tw, _v(88, 92), 0, shop.look.bind(look))
		_hover(t, look)
		if shop.get("focus") == look:
			_panel(t, &"slot_hi", 0, 0, tw, _v(88, 92), 12).name = "Picked"
		t.set_meta("tier", lv)
		var gw := _v(143, 152)
		_img(t, StringName("tails%d" % clampi(lv, 0, 5)), (tw - gw) * 0.5, 2, gw, gw * 81.0 / 143.0)
		if not open:
			var nw := _v(164, 246)
			var nh := _v(34, 50)
			var ny := top + _v(156, 170)
			_panel(tab, &"tag_gold", x + (fw - nw) * 0.5, ny, nw, nh, 10)
			_text(tab, "Chọn ở giai đoạn %d" % (int(run.get("stage")) + 1), x + (fw - nw) * 0.5 + 7, ny, nw - 14, nh - 2, _v(16, 26), Color("#ffe0a6"), FONT_H, MID)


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
		_img(b, &"plus", s * 0.26, s * 0.26, s * 0.48, s * 0.48)
	if not has:
		return b
	var id := String(item.id)
	_icon(b, id, -s * 0.04, -s * 0.06, s * 1.08)
	_stars(b, s * 0.5, s - s * 0.18, int(item.star), s * 0.29)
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
	var tab := _group(board, "EchoSquad", _v(308, 397), _v(92, 88), _v(916, 1158), _v(400, 380))
	var main := String(run.get("main_echo"))
	var subs: Array = run.get("sub_echoes")
	var sw := _v(222, 290)
	var sh := _v(316, 330)
	var mw := _v(304, 380)
	var mh := _v(396, 376)
	var mx := (_v(916, 1158) - mw) * 0.5
	_img(tab, &"link", mx - _v(134, 110), 60)
	_img(tab, &"link", mx + mw - _v(12, 40), 60).flip_h = true
	for i in Rules.MAX_SUB_ECHOES:
		var id := String(subs[i]) if i < subs.size() else ""
		var b := _button(tab, "SubEcho_%d" % i, &"", [_v(26, 30), _v(664, 838)][i], _v(66, 40), sw, sh, 0, shop.look.bind({"kind": "echo", "id": id}), id != "")
		var fr := _frame(b, "moon_spirit", 0, 0, sw, sh)
		var ss := _v(88, 98)
		if id == "":
			fr.modulate = Color(0.5, 0.5, 0.52)
			_img(b, &"echo_none", (sw - ss) * 0.5, 54, ss, ss)
			var nw := _v(166, 240)
			var nh := _v(34, 50)
			_panel(b, &"tag_blue", (sw - nw) * 0.5, 174, nw, nh, 10)
			_text(b, "Mở ở giai đoạn %d" % (Rules.ECHO_MIN_STAGE + 1 + i), (sw - nw) * 0.5 + 6, 174, nw - 12, nh - 2, _v(16, 26), Color("#d8f1ff"), FONT_H, MID)
			continue
		var def: Resource = Catalog.echo(id)
		_img(b, StringName(id), (sw - ss) * 0.5, _v(58, 48), ss, ss)
		_text(b, String(def.display_name), 20, _v(150, 148), sw - 40, _v(34, 44), _v(24, 34), (def.color as Color).lightened(0.55), FONT_H, MID, true)
		var cs := _v(54, 76)
		var swap := _button(b, "SwapEcho_%d" % i, &"btn_round", (sw - cs) * 0.5, _v(190, 198), cs, cs, 24, shop._on_swap_main_echo.bind(id), editable)
		_img(swap, &"swap", cs * 0.22, cs * 0.2, cs * 0.56, cs * 0.56)
		_hover(b, {"kind": "echo", "id": id})
	var mdef: Resource = Catalog.echo(main)
	var card := _button(tab, "MainEchoCard", &"", mx, 2, mw, mh, 0, shop.look.bind({"kind": "echo", "id": main}))
	_panel(card, &"echo_glow", 8, 10, mw - 16, mh - 22, 60)
	_frame(card, "moon_spirit", 0, 0, mw, mh)
	_img(card, StringName(main), (mw - 124) * 0.5, _v(58, 44))
	_text(card, String(mdef.display_name), 40, _v(186, 170), mw - 80, _v(42, 50), _v(30, 42), (mdef.color as Color).lightened(0.5), FONT_H, MID, true)
	var rs := _v(62, 86)
	var ry := _v(236, 224)
	var rx := mw * 0.5 - _v(12, 14) - rs
	_img(card, &"echo_ring", rx, ry, rs, rs)
	var skill: String = {"Kiếm": "Sword", "Quạt": "Fan", "Súng": "Gun", "Búa": "Hammer"}.get(String(mdef.weapon_hint), main)
	_icon(card, skill, rx + rs * 0.21, ry + rs * 0.21, rs * 0.58)
	_panel(card, &"tag_blue", rx + rs - _v(23, 36), ry + rs - _v(14, 20), _v(42, 58), _v(26, 36), 8)
	_text(card, "%ds" % roundi(float(mdef.active_cooldown)), rx + rs - _v(23, 36), ry + rs - _v(14, 20), _v(42, 58), _v(24, 34), _v(16, 25), Color.WHITE, FONT_H, MID)
	var item = run.get("echo_item")
	_slot(card, "EchoItemSlot", item, {"zone": "echo", "index": 0}, mw * 0.5 + _v(12, 26), ry, rs, true, shop._on_echo_item_slot, item == null and _picked_item_id() != "")
	_hover(card, {"kind": "echo", "id": main})


# --- Túi đồ --------------------------------------------------------------------------------------------------

func _bench() -> void:
	var p := _panel(board, &"bench", _v(314, 397), _v(498, 474), _v(904, 1158), _v(76, 101), 18)
	var bag := TextureRect.new()
	bag.texture = load("res://assets/ui/icon-bag.svg")
	bag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(p, bag, _v(118, 16), _v(18, 26), _v(40, 50), _v(40, 50))
	var bench: Array = run.get("bench_items")
	for i in Rules.BENCH_SIZE:
		_slot(p, "Bench_%d" % i, bench[i] if i < bench.size() else null, {"zone": "bench", "index": i}, _v(176, 78) + i * _v(62, 107), _v(12, 7), _v(50, 84),
			true, shop._on_bench.bind(i))


# --- Bảng chi tiết ----------------------------------------------------------------------------------------------------

func _detail(focus: Dictionary) -> void:
	var p := detail_box
	var w := _v(340, 367)
	_panel(p, &"paper", 0, 0, w, _v(448, 478), 14)
	var d := Info.describe(run, focus)
	if d.is_empty():
		_economy(p, w)
		return
	if String(focus.kind) == "talent":
		_img(p, &"thumb1", 18, 14, 76, 60)
		_img(p, StringName("tails%d" % int(d.tails)), 22, 24, 68, 39)
		_text(p, d.name, 106, 18, w - 118.0, 52, _v(26, 34), INK, FONT_H)
		_tiers(p, d.tiers, 88, w)
		return
	var sub := String(d.sub)
	if not d.has("echo"):
		_img(p, StringName("thumb%d" % int(d.rarity)), 18, 18, 92, 92)
	if d.has("echo"):
		_img(p, StringName(d.echo), 21, 21, 86, 86)
		sub = "Đang ra trận" if String(run.get("main_echo")) == String(d.echo) else "Đứng sau"
	elif d.has("tails"):
		_img(p, StringName("tails%d" % int(d.tails)), 21, 40, 86, 49)
	elif String(d.icon) == "":
		_img(p, &"core_off", 41, 41, 46, 46)
	else:
		_icon(p, d.icon, 16, 16, 96, CREAM)
	var tw := w - 136.0
	var ty := 18.0 + _para(p, d.name, 122, 18, tw, _v(26, 34), INK, FONT_H, 66) + 4.0
	var ss := _v(17, 24)
	var sx := 122.0
	if d.has("star"):
		for i in Rules.MAX_STAR:
			_img(p, &"star" if i < int(d.star) else &"star_off", 122 + i * (ss + 2.0), ty, ss, ss)
		sx += 3.0 * (ss + 2.0) + 8.0
	var y := 124.0
	if d.has("tiers"):      # thẻ hàng: chỉ bậc sắp mua
		var t: Array = d.tiers[int(d.tails) - 1]
		sub = t[0]
		d["effect"] = t[1]
	_text(p, sub, sx, ty - 3, w - sx - 10.0, ss + 6.0, _v(14.5, 22), INK_SOFT)
	var inner := w - 36.0
	if not d.lines.is_empty():
		var bonus := "   ".join(PackedStringArray(d.lines))
		if FONT_S.get_string_size(bonus, LEFT, -1, roundi(_v(17, 26) * k)).x > inner * k:
			bonus = "\n".join(PackedStringArray(d.lines))      # không ngắt giữa một chỉ số
		y += _para(p, bonus, 18, y, inner, _v(17, 26), GREEN, FONT_S, 100) + 6.0
	if String(d.effect) != "":
		y += _para(p, d.effect, 18, y, inner, _v(15.5, 23), INK, FONT_B, 150) + 8.0
	if d.has("passive"):
		_img(p, &"dash", 18, y + 3, inner, 2)
		_para(p, "Khi đứng sau: " + String(d.passive), 18, y + 14, inner, _v(15, 22), INK_SOFT, FONT_B, _v(440, 470) - y - 14)
		return
	match String(focus.kind):
		"offer":
			_offer_actions(p, Info.offer_at(run, int(focus.index)), y, w)
		"item":
			_item_actions(p, d, focus.loc, y, w)


func _offer_actions(p: Control, o: Dictionary, y: float, w: float) -> void:
	var ok := editable and int(run.get("gold")) >= int(o.cost)
	if String(o.kind) == "item":
		_merge_row(p, String(o.id), 1, 1, y)
		if not bool(run.call("_can_receive_item", String(o.id))):
			ok = false
			_text(p, "Túi đầy", w - 138, y, 120, _v(24, 32), _v(16, 25), RED, FONT_S, RIGHT)
	if String(o.kind) == "stat" and bool(run.call("stat_card_full", String(o.id))):
		ok = false
	var h := _v(54, 76)
	var b := _button(p, "BuyButton", &"btn_gold", 20, _v(380, 388), w - 40, h, 14, shop.buy_focus, ok, &"btn_grey")
	_text(b, "Mua", 40, 0, (w - 40) * 0.5 - 50, h - 4, _v(25, 38), BTN_TEXT, FONT_H, RIGHT)
	_price(b, str(int(o.cost)), (w - 40) * 0.5 + _v(39, 52), h * 0.5 - 1, _v(25, 38))


func _item_actions(p: Control, d: Dictionary, loc: Dictionary, y: float, w: float) -> void:
	var id := String(d.icon)
	var note := ""
	if String(loc.zone) == "weapon" and not Info.fits(id, StringName(String(loc.weapon))):
		note = "Không hợp vũ khí này, chỉ cộng chỉ số."
	elif String(loc.zone) == "echo":
		note = "Echo đeo: Foxy nhận 50% chỉ số." if Info.ECHO_DEFENSIVE_ITEMS.has(id) else "Echo đeo: chạy khi Echo ra chiêu."
	if note != "":
		y += _para(p, note, 18, y, w - 36.0, _v(14.5, 22), RED, FONT_B, 56) + 4.0
	_merge_row(p, id, int(d.star), 0, y)
	var bw := (w - 50.0) * 0.5
	var h := _v(54, 76)
	var by := _v(380, 388)
	var fs := _v(22, 32)
	if String(loc.zone) == "bench":
		var e := _button(p, "EquipButton", &"btn_teal", 20, by, bw, h, 14, shop.equip_focus, editable and shop.can_equip_focus(), &"btn_grey")
		_text(e, "Lắp", 0, 0, bw, h - 4, fs, BTN_TEXT, FONT_H, MID)
	else:
		var room := (run.get("bench_items") as Array).size() < Rules.BENCH_SIZE
		var u := _button(p, "UnequipButton", &"btn_teal", 20, by, bw, h, 14, shop.unequip_focus, editable and room, &"btn_grey")
		_text(u, "Tháo", 0, 0, bw, h - 4, fs, BTN_TEXT, FONT_H, MID)
	var sell := _button(p, "SellButton", &"btn_red", 30 + bw, by, bw, h, 14, shop._on_sell, editable, &"btn_grey")
	_text(sell, "Bán", 8, 0, bw * 0.42, h - 4, fs, BTN_TEXT, FONT_H, RIGHT)
	_price(sell, str(Rules.sell_price(int(Catalog.item(id).cost), int(d.star))), bw * 0.72, h * 0.5 - 1, _v(22, 29))


## Còn mấy bản nữa thì lên sao: hình số sao kế + "1/3".
func _merge_row(p: Control, id: String, star: int, extra: int, y: float) -> void:
	if star >= Rules.MAX_STAR:
		return
	var have := mini(int(run.call("count_owned_copies", id, star)) + extra, 3)
	var ss := _v(18, 27)
	for i in star + 1:
		_img(p, &"star", 18 + i * (ss + 2.0), y + 3, ss, ss)
	_text(p, "%d/3" % have, 24 + (star + 1) * (ss + 2.0), y, 70, ss + 6.0, _v(16, 25), GREEN if have >= 3 else RED, FONT_S)


func _tiers(p: Control, tiers: Array, y: float, w: float) -> void:
	var step := (_v(440, 472) - y) / tiers.size()
	var s := _v(30, 36)
	var size := _v(15.5, 21)
	for t: Array in tiers:      # cả năm bậc cùng một cỡ chữ, cỡ lớn nhất còn vừa
		while size > 10.0 and FONT_B.get_multiline_string_size(t[1], LEFT, (w - s - 36.0) * k, roundi(size * k)).y > (step - 2.0) * k:
			size -= 0.5
	for i in tiers.size():
		var t: Array = tiers[i]
		_img(p, &"price" if t[2] else &"price_off", 18, y + 3, s, s)
		_text(p, str(i + 1), 18, y + 2, s, s, _v(16, 23), Color("#fff2cf"), FONT_H, MID)
		_para(p, t[1], 26 + s, y, w - s - 36.0, size, INK if t[2] else Color(INK, 0.6))
		y += step


## Không chọn gì: vừa gộp được gì (nếu có) + vàng sẽ nhận khi thắng trận này.
func _economy(p: Control, w: float) -> void:
	var stage := int(run.get("stage"))
	var boss := bool(run.call("is_boss_round"))
	var locked := Rules.interest_locked_for(run.get("active_augments"))
	var rows := [["Lương", Rules.boss_reward(stage) if boss else Rules.round_reward(stage)], ["Lãi", int(run.call("current_interest"))],
		["Chuỗi thắng", Rules.streak_bonus(int(run.get("win_streak")) + 1)]]
	_text(p, "Thắng trận này", 22, 20, w - 44, 48, _v(26, 37), INK, FONT_H)
	var total := 0
	var step := _v(54, 66)
	for i in rows.size():
		var y := _v(84, 86) + i * step
		total += int(rows[i][1])
		_text(p, rows[i][0], 22, y, w - 170, step - 8, _v(18, 27))
		_text(p, "Khóa" if i == 1 and locked else "+%d" % rows[i][1], w - 148, y, 84, step - 8, _v(20, 29), INK, FONT_S, RIGHT)
		_img(p, &"coin", w - 54, y + (step - 8 - _v(24, 32)) * 0.5, _v(24, 32), _v(24, 32))
		_img(p, &"dash", 22, y + step - 5, w - 44, 2)
	_text(p, "+%d" % total, w - 234, _v(258, 294), 160, 64, _v(42, 54), GREEN, FONT_H, RIGHT)
	_img(p, &"coin", w - 64, _v(273, 308), _v(36, 42), _v(36, 42))
	var merged := String(shop.get("last_merge_text"))
	if merged != "":
		_para(p, merged, 22, _v(350, 376), w - 44, _v(18, 26), GREEN, FONT_S, _v(84, 90))


# --- Góc lò rèn -----------------------------------------------------------------------------------------------------

func _forge_corner(p: Control) -> void:
	var lv := int(run.get("shop_level"))
	var top := lv >= Rules.SHOP_MAX_LEVEL
	var need := Rules.shop_exp_to_next(lv)
	var have := int(run.get("shop_exp"))
	var gold := int(run.get("gold"))
	var w := _v(270, 320)
	_img(p, &"flame", 0, 4)
	_text(p, "Cấp %d" % lv, 38, 2, 130, 38, _v(27, 35), CREAM, FONT_H, LEFT, true)
	_text(p, "Tối đa" if top else "%d/%d" % [have, need], w - 130, 2, 130, 38, _v(21, 30), Color("#ffd27a"), FONT_H, RIGHT, true)
	_panel(p, &"bar", 0, 44, w, 13, 6)
	var fill := 1.0 if top else clampf(float(have) / maxf(need, 1.0), 0.0, 1.0)
	if fill > 0.0:
		_panel(p, &"bar_fill", 2, 46, maxf((w - 4.0) * fill, 11.0), 9, 4)
	odds_box = _button(p, "OddsRow", &"odds", 0, _v(69, 64), w, 72, 12, shop.toggle_odds)
	fill_odds(false)
	var h := _v(52, 66)
	var fs := _v(22, 32)
	var cost := int(run.call("buy_exp_cost"))
	var up := _button(p, "BuyExpButton", &"btn_red", 0, _v(156, 145), w, h, 14, shop._on_buy_exp, editable and not top and gold >= cost, &"btn_grey")
	_img(up, &"up", 16, (h - 30) * 0.5)
	_text(up, "Nâng lò", 54, 0, _v(120, 150), h - 4, fs, BTN_TEXT, FONT_H)
	if not top:
		_price(up, str(cost), w - _v(44, 48), h * 0.5 - 1, _v(25, 34))
	up.mouse_entered.connect(shop.show_next_odds.bind(true))
	up.mouse_exited.connect(shop.show_next_odds.bind(false))
	var free := int(run.get("reroll_free_tokens"))
	var re := _button(p, "RerollButton", &"btn_teal", 0, _v(222, 219), w, h, 14, shop._on_reroll, editable and (free > 0 or gold >= Rules.REROLL_COST), &"btn_grey")
	_img(re, &"refresh", 15, (h - 32) * 0.5)
	_text(re, "Đổi hàng", 54, 0, _v(120, 150), h - 4, fs, BTN_TEXT, FONT_H)
	if free > 0:
		_text(re, "Miễn phí ×%d" % free, w - 118, 0, 106, h - 4, _v(18, 25), Color("#ffe08a"), FONT_H, RIGHT)
	else:
		_price(re, str(Rules.REROLL_COST), w - _v(44, 48), h * 0.5 - 1, _v(25, 34))


## Bảng tỉ lệ ra đồ; `next` = hiện thêm số của cấp kế.
func fill_odds(next: bool) -> void:
	for c in odds_box.get_children():
		odds_box.remove_child(c)
		c.queue_free()
	var lv := int(run.get("shop_level"))
	var now := Info.odds(lv)
	var then := Info.odds(lv + 1) if next and lv < Rules.SHOP_MAX_LEVEL else []
	var cw := _v(67.5, 80)
	for i in 4:
		var on: bool = int(now[i]) > 0 or (not then.is_empty() and int(then[i]) > 0)
		var cell := _group(odds_box, "Odds_%d" % i, i * cw, 0, cw, 72)
		cell.modulate.a = 1.0 if on else 0.34
		if then.is_empty():
			_img(cell, StringName("gem%d" % i), cw * 0.5 - 9.0, _v(13, 9))
			_text(cell, "%d%%" % now[i], 2, _v(38, 32), cw - 4, _v(28, 36), _v(18, 28), GEMS[i], FONT_S, MID)
		else:      # số đang có (nhỏ) → số cấp kế
			_img(cell, StringName("gem%d" % i), _v(cw * 0.5 - 9.0, 8), 6)
			_text(cell, "%d%%" % now[i], _v(2, 30), _v(26, 3), _v(63.5, 46), _v(20, 28), _v(13, 20), Color(GEMS[i], 0.65), FONT_S, MID)
			_img(cell, &"next", 4, _v(51, 48), 13, 10)
			_text(cell, "%d%%" % then[i], 17, _v(44, 36), cw - 19, _v(24, 34), _v(18, 27), GEMS[i], FONT_S, MID)


# --- Thẻ hàng ---------------------------------------------------------------------------------------------------------

func _offers(lower: Control) -> void:
	var zone: Control = shop.make_sell_zone(editable)
	zone.name = "ShopSellDropZone"
	var all := 5.0 * _v(183, 232)
	_place(lower, zone, _v(310, 393), _v(606, 588), all, _v(290, 308))
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := _group(zone, "Offers", 4, 0, all, _v(290, 308))
	var offers: Array = run.get("locked_shop_offers")
	for i in offers.size():
		_card(row, i, offers[i])
	var veil := _panel(zone, &"btn_red", 0, 8, all - 4, _v(270, 292), 14)
	veil.name = "SellDropOverlay"
	veil.modulate.a = 0.94
	zone.set("sell_veil", veil)
	zone.set("sell_label", _text(veil, "Bán", 0, 0, all, 264, _v(44, 56), CREAM, FONT_H, MID))
	veil.visible = false


func _card(row: Control, i: int, o: Dictionary) -> void:
	var focus: Dictionary = shop.get("focus")
	var sold := bool(o.get("sold", false))
	var sel: bool = String(focus.get("kind", "")) == "offer" and int(focus.index) == i and not sold
	var r := int(o.get("rarity", 0))
	var w := _v(172, 222)
	var ch := _v(262, 284)
	var h := _group(row, "OfferCard_%d" % i, i * _v(183, 232), _v(6, 12) if sel else 18.0, w, ch)
	_img(h, &"strap", (w - 8) * 0.5, -24)
	var b := _button(h, "Offer_%d" % i, StringName("card%d" % r), 0, 0, w, ch, 28, shop._on_offer.bind(i), not sold)
	if sold:
		h.modulate = Color(0.45, 0.42, 0.4, 0.55)
		return
	var d := Info.describe_offer(run, o)
	if sel:
		_panel(b, &"card_glow", 0, 0, w, ch, 28)
	_star_ring(b, Info.star_after_buy(run, o), w, ch)
	var tx := (w - 116.0) * 0.5
	var ty := _v(30, 26)
	_img(b, StringName("thumb%d" % r), tx, ty)
	if d.has("tails"):
		_img(b, StringName("tails%d" % int(d.tails)), tx + 6, ty + 22, 104, 59)
	else:
		_icon(b, d.icon, tx + 4, ty - 2, 108)
	if String(d.weapon) != "":
		_img(b, &"badge", tx + 88, ty + 76)
		_icon(b, d.weapon, tx + 94, ty + 82, 22, CREAM)
	_text(b, d.name, 7, _v(139, 134), w - 14, _v(28, 36), _v(18.5, 28), INK, FONT_H, MID)
	for n in d.card_lines.size():
		_text(b, d.card_lines[n], 8, _v(168, 170) + n * _v(21, 29), w - 16, _v(22, 30), _v(15, 23.5), Color("#6a3d18"), FONT_S, MID)
	var ps := _v(48, 60)
	_img(b, &"price_off" if int(run.get("gold")) < int(o.cost) else &"price", w - ps + 8, -8, ps, ps)
	_text(b, str(int(o.cost)), w - ps + 8, -10, ps, ps, _v(24, 33), Color("#fff2cf"), FONT_H, MID)
	_hover(b, {"kind": "offer", "index": i})
	var locked := bool(o.get("locked", false))
	var ls := _v(46, 64)
	var l := _button(h, "Lock_%d" % i, &"", 2, ch - ls - 2, ls, ls, 0, shop._on_toggle_lock.bind(i), editable)
	_img(l, &"lock_on" if locked else &"lock_off", 9, ls - 38).modulate.a = 1.0 if locked else 0.6


## Vòng sáng quanh thẻ, nhấp nháy nhẹ: mua thẻ này là ghép lên `star` sao (kiểu Đấu Trường Chân Lý).
func _star_ring(b: Control, star: int, w: float, ch: float) -> void:
	if star < 2:
		return
	var ring := _panel(b, StringName("ring%d" % star), 0, 0, w, ch, 28)
	ring.name = "StarRing%d" % star
	var tw := ring.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(ring, "modulate:a", 0.72, 0.6)
	tw.tween_property(ring, "modulate:a", 1.0, 0.6)
	var ss := _v(26, 32)
	for i in star:
		_img(b, &"star", w * 0.5 + (i - star * 0.5) * (ss + 1.0), ch - ss * 0.62, ss, ss)


func _start_button(lower: Control) -> void:
	var boss := bool(run.call("is_boss_round")) and editable
	var w := _v(330, 367)
	var b := _button(lower, "StartButton", &"btn_start", _v(1246, 1572), _v(672, 640), w, _v(150, 180), 30, shop._on_start, editable, &"btn_start_off")
	b.text = "Đang đánh" if not editable else ("Gặp trùm!" if boss else "Ra sân!")
	b.add_theme_font_override(&"font", FONT_H)
	b.add_theme_font_size_override(&"font_size", roundi((_v(54, 68) if editable else _v(42, 54)) * k))
	for c in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_disabled_color"]:
		b.add_theme_color_override(c, BTN_TEXT)
	b.add_theme_color_override(&"font_outline_color", Color("#8a2f10"))
	b.add_theme_constant_override(&"outline_size", maxi(roundi(6 * k), 3))
	for st in [&"normal", &"hover", &"pressed", &"disabled"]:
		b.get_theme_stylebox(st).content_margin_bottom = (_v(50, 62) if boss else 8.0) * k
	if boss:
		_text(b, String(run.call("boss_name", int(run.get("stage")))), 15, _v(92, 108), w - 30, _v(34, 42), _v(21, 31), Color("#ffe08a"), FONT_H, MID, true).name = "BossLabel"
