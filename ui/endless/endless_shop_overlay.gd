class_name EndlessShopOverlay
extends EndlessModalBase

## Cửa hàng & Kho đồ giữa các trận (TICKET-04, bố cục gọn + Đội hình Echo ở TICKET-06):
## Bố cục vừa khung 1152×648:
##   [Thanh trên] GĐ / trận (báo trước tên Boss) · Vàng + lãi · Cấp Shop + EXP (tỉ lệ độ hiếm ở tooltip) · Mua EXP
##   [Mặt hàng] 5 ô (Thẻ Chỉ số / Trang bị / Thiên Phú) + cột Làm mới / Khóa Shop
##   [Trái] Trang bị theo vũ khí (3 ô / vũ khí, Thiên Phú x / 5, vũ khí phụ hiện "30%" khi có Toàn Năng Vũ Khí)
##          Đội hình Echo (hiện khi có ≥ 1 Echo, tối đa 4): loại Echo (màu / nhãn) + 1 ô Trang bị;
##          đồ phòng hộ ghi rõ "→ Foxy 50%" (70% khi có Cộng Hưởng Linh Ảnh)
##   [Phải] Kho Dự Bị 10 ô (2 cột) + Bán
##   [Dưới] Đóng · Chiến trận X-Y / Vào Phòng Boss, dòng báo hợp nhất
## Thao tác: bấm ô Kho để chọn → bấm ô trống của vũ khí / ô Echo để lắp (ô Echo đã có đồ → đổi chỗ);
## không chọn gì mà bấm ô đang lắp → tháo về Kho. Mọi thao tác miễn phí, Auto-Save, tự hợp nhất 1★ → 2★ → 3★
## (ô vừa nâng sao nhấn sáng vàng + SFX – EndlessVfxHelper).
## Tab "Build Foxy": xem Lõi đang có, Thiên Phú 5 mốc của từng vũ khí đã mở, tổng chỉ số hiện tại
## (Thẻ Chỉ số & Lõi cộng vĩnh viễn trong run / Trang bị / Tổng).

signal start_requested
signal inventory_changed

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")

const ECHO_NAMES := {"companion": "Đồng Hành", "storm": "Bão Tố", "guardian": "Hộ Vệ", "striker": "Xung Kích"}
const ECHO_COLORS := {
	"companion": Color(0.25, 0.95, 0.9),
	"storm": Color(0.45, 1.0, 0.45),
	"guardian": Color(1.0, 0.82, 0.3),
	"striker": Color(0.78, 0.5, 1.0),
}
const ECHO_DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]
const SLOT_SIZE := Vector2(128, 34)
const BENCH_SLOT_SIZE := Vector2(150, 32)
const FONT_SMALL := 13
const FONT_BODY := 15
const TAB_SHOP := 0
const TAB_BUILD := 1
const AUGMENT_POOL_NAMES: Array[String] = ["Tiêu Chuẩn", "Nâng Cao", "Vô Tận"]
const AUGMENT_POOL_COLORS: Array[Color] = [Color(0.92, 0.92, 0.92), Color(0.78, 0.5, 1.0), Color(1.0, 0.8, 0.25)]
## Dòng bảng Chỉ số: [khóa, tên, kiểu hiển thị ("pct" | "flat"), giá trị gốc của Foxy].
const STAT_ROWS: Array = [
	["max_hp", "Máu tối đa", "flat", 0.0],
	["atk_pct", "Tấn công", "pct", 0.0],
	["atk_speed_pct", "Tốc độ đánh", "pct", 0.0],
	["crit_rate", "Tỉ lệ Chí mạng", "pct", 0.0],
	["crit_dmg", "ST Chí mạng", "pct", 1.5],
	["move_speed_pct", "Tốc chạy", "pct", 0.0],
	["max_stamina", "Thể lực tối đa", "flat", 0.0],
	["passive_gain_pct", "Tích Nội tại", "pct", 0.0],
]

## Tab đang mở (TAB_SHOP / TAB_BUILD).
var tab: int = TAB_SHOP

var selected_bench: int = -1
var last_merge_text: String = ""
## Ô vừa nâng sao chờ nhấn sáng sau khi dựng lại: [{zone, key, id, star}].
var _pending_flash: Array = []
var _message: Label


func open() -> void:
	var run := erm()
	if run != null and not run.is_connected("items_merged", _on_items_merged):
		run.connect("items_merged", _on_items_merged)
	if not is_open:
		tab = TAB_SHOP
	super.open()


func close() -> void:
	var run := erm()
	if run != null and run.is_connected("items_merged", _on_items_merged):
		run.disconnect("items_merged", _on_items_merged)
	selected_bench = -1
	super.close()


## Tỉ lệ đồ phòng hộ trên Echo truyền về Foxy: 50%, Cộng Hưởng Linh Ảnh +40% hiệu quả → 70%.
static func echo_transfer_ratio(augments: Array) -> float:
	var r := 0.5
	if augments.has("echo_resonance"):
		var def: Resource = Catalog.augment("echo_resonance")
		r *= 1.0 + (float(def.effect_params.get("echo_item_eff", 0.4)) if def != null else 0.4)
	return r


static func omni_ratio(augments: Array) -> float:
	if not augments.has("omni_weapon"):
		return 0.0
	var def: Resource = Catalog.augment("omni_weapon")
	return float(def.effect_params.get("offhand_ratio", 0.3)) if def != null else 0.3


func _small(text: String, color: Color = TEXT_COLOR, size: int = FONT_SMALL) -> Label:
	var l := make_label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var s := int(run.get("stage"))
	var r := int(run.get("round_index"))
	var boss_next := bool(run.call("is_boss_round"))
	var augments: Array = run.get("active_augments")
	var gold_now := int(run.get("gold"))
	title_label.text = "Cửa hàng & Kho đồ" if tab == TAB_SHOP else "Build của Foxy"
	content.add_child(_tab_row())
	if tab == TAB_BUILD:
		_refresh_build(run, s, r, boss_next)
		return

	# --- Thanh trên
	var top := make_row(18)
	top.name = "Header"
	var stage_text := "GĐ %d – Trận %d / 5" % [s, r]
	if boss_next:
		stage_text += "  ·  Boss: %s" % String(run.call("boss_name", s))
	var st := _small(stage_text, ACCENT_COLOR, 17)
	st.name = "StageLabel"
	top.add_child(st)
	var gold := _small("Vàng: %d  (lãi +%d)" % [gold_now, int(run.call("current_interest"))], TEXT_COLOR, 17)
	gold.name = "GoldLabel"
	top.add_child(gold)
	var lv := int(run.get("shop_level"))
	var need := Rules.shop_exp_to_next(lv)
	var odds := Rules.shop_level_odds(lv)
	var shop := _small("Shop Lv %d  (%s)" % [lv, "%d / %d EXP" % [int(run.get("shop_exp")), need] if need > 0 else "tối đa"], TEXT_COLOR, 17)
	shop.name = "ShopLabel"
	shop.mouse_filter = Control.MOUSE_FILTER_STOP
	shop.tooltip_text = "Tỉ lệ: Thường %d%% · Hiếm %d%% · Sử Thi %d%% · Huyền Thoại %d%%" % [
		roundi(odds[0] * 100), roundi(odds[1] * 100), roundi(odds[2] * 100), roundi(odds[3] * 100)]
	top.add_child(shop)
	var buy_exp := make_button("Mua EXP (%dG → +%d)" % [int(run.call("buy_exp_cost")), Rules.BUY_EXP_AMOUNT], false, Vector2(170, 32), FONT_SMALL)
	buy_exp.name = "BuyExpButton"
	buy_exp.disabled = need <= 0 or gold_now < int(run.call("buy_exp_cost"))
	buy_exp.pressed.connect(_on_buy_exp)
	top.add_child(buy_exp)
	content.add_child(top)
	var odds_l := _small(shop.tooltip_text, Color(0.75, 0.8, 0.8), 12)
	odds_l.name = "OddsLabel"
	odds_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(odds_l)

	# --- Mặt hàng + Làm mới / Khóa
	var offers: Array = run.get("locked_shop_offers")
	var shop_row := make_row(10)
	shop_row.name = "ShopRow"
	var offer_row := make_row(8)
	offer_row.name = "Offers"
	if offers.is_empty():
		var wait := _small("Cửa hàng mở sau trận đầu tiên của Giai đoạn.", Color(0.8, 0.85, 0.8), FONT_BODY)
		offer_row.add_child(wait)
	for i in offers.size():
		var o: Dictionary = offers[i]
		var b := make_button(_offer_text(o), false, Vector2(158, 54), FONT_SMALL)
		b.name = "Offer_%d" % i
		b.add_theme_color_override(&"font_color", RARITY_COLORS[clampi(int(o.get("rarity", 0)), 0, 3)])
		b.disabled = bool(o.get("sold", false)) or gold_now < int(o.get("cost", 0)) or not run.is_active
		b.tooltip_text = _offer_tooltip(o)
		b.pressed.connect(_on_buy_offer.bind(i))
		offer_row.add_child(b)
	shop_row.add_child(offer_row)
	var ctl := VBoxContainer.new()
	ctl.name = "ShopControls"
	ctl.add_theme_constant_override(&"separation", 4)
	var free_tokens := int(run.get("reroll_free_tokens"))
	var reroll := make_button("Làm mới (miễn phí ×%d)" % free_tokens if free_tokens > 0 else "Làm mới (%dG)" % Rules.REROLL_COST, false, Vector2(150, 25), FONT_SMALL)
	reroll.name = "RerollButton"
	reroll.disabled = offers.is_empty() or (free_tokens <= 0 and gold_now < Rules.REROLL_COST)
	reroll.pressed.connect(_on_reroll)
	ctl.add_child(reroll)
	var lock := make_button("Mở khóa Shop" if bool(run.get("shop_locked")) else "Khóa Shop", false, Vector2(150, 25), FONT_SMALL)
	lock.name = "LockButton"
	lock.disabled = offers.is_empty()
	lock.pressed.connect(_on_lock)
	ctl.add_child(lock)
	shop_row.add_child(ctl)
	content.add_child(shop_row)

	# --- Kho đồ: trái (vũ khí + Echo) | phải (Kho Dự Bị)
	var inv := HBoxContainer.new()
	inv.name = "Inventory"
	inv.add_theme_constant_override(&"separation", 18)
	inv.alignment = BoxContainer.ALIGNMENT_CENTER
	var left := VBoxContainer.new()
	left.name = "Left"
	left.add_theme_constant_override(&"separation", 4)
	inv.add_child(left)
	var omni := omni_ratio(augments)
	var wlab := _small("Trang bị theo vũ khí (tác dụng khi đang cầm%s)" % (", vũ khí khác %d%% nhờ Toàn Năng" % roundi(omni * 100) if omni > 0.0 else ""), ACCENT_COLOR, FONT_BODY)
	wlab.name = "WeaponsLabel"
	left.add_child(wlab)
	var items: Dictionary = run.get("weapon_items")
	var talents: Dictionary = run.get("weapon_talents")
	var cw := StringName(String(run.get("current_weapon")))
	for w in run.get("unlocked_weapons"):
		var wrow := make_row(6)
		wrow.alignment = BoxContainer.ALIGNMENT_BEGIN
		wrow.name = "Weapon_%s" % String(w)
		var holding := StringName(w) == cw
		var tag := "  ✋" if holding else ("  (%d%%)" % roundi(omni * 100) if omni > 0.0 else "")
		var tl := _small("%s · TP %d / 5%s" % [weapon_name(w), int(talents.get(w, 0)), tag], TEXT_COLOR if holding else Color(0.8, 0.82, 0.78), FONT_BODY)
		tl.name = "Talent_%s" % String(w)
		tl.custom_minimum_size = Vector2(150, 0)
		tl.mouse_filter = Control.MOUSE_FILTER_STOP
		tl.tooltip_text = "Đang cầm – Trang bị tác dụng 100%" if holding else (
			"Toàn Năng Vũ Khí: chỉ số Trang bị tác dụng %d%% khi cầm vũ khí khác" % roundi(omni * 100) if omni > 0.0
			else "Chỉ có tác dụng khi đang cầm %s" % weapon_name(w))
		wrow.add_child(tl)
		var slots: Array = items.get(w, [])
		for i in Rules.WEAPON_SLOTS:
			var it = slots[i] if i < slots.size() else null
			var sb := make_button(_item_text(it) if it != null else "＋ trống", false, SLOT_SIZE, FONT_SMALL)
			sb.name = "Slot_%s_%d" % [String(w), i]
			if it != null:
				sb.add_theme_color_override(&"font_color", _item_color(it))
				sb.tooltip_text = _item_tooltip(it)
				if not holding and omni > 0.0:
					sb.tooltip_text += "\nToàn Năng Vũ Khí: tác dụng %d%% khi cầm vũ khí khác" % roundi(omni * 100)
			else:
				sb.disabled = selected_bench < 0
			sb.pressed.connect(_on_weapon_slot.bind(StringName(String(w)), i))
			wrow.add_child(sb)
		left.add_child(wrow)
	var echoes: Array = run.get("echo_slots")
	if not echoes.is_empty():
		_build_echo_section(left, echoes, augments)

	var right := VBoxContainer.new()
	right.name = "Right"
	right.add_theme_constant_override(&"separation", 4)
	inv.add_child(right)
	var bench: Array = run.get("bench_items")
	var blab := _small("Kho Dự Bị (%d / %d)" % [bench.size(), Rules.BENCH_SIZE], ACCENT_COLOR, FONT_BODY)
	blab.name = "BenchLabel"
	right.add_child(blab)
	var grid := GridContainer.new()
	grid.name = "Bench"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 4)
	for i in Rules.BENCH_SIZE:
		var it = bench[i] if i < bench.size() else null
		var bb := make_button(("▶ " if i == selected_bench else "") + (_item_text(it) if it != null else "—"), false, BENCH_SLOT_SIZE, FONT_SMALL)
		bb.name = "Bench_%d" % i
		bb.disabled = it == null
		if it != null:
			bb.add_theme_color_override(&"font_color", _item_color(it))
			bb.tooltip_text = _item_tooltip(it)
		bb.pressed.connect(_on_bench.bind(i))
		grid.add_child(bb)
	right.add_child(grid)
	var sell_price := 0
	if selected_bench >= 0 and selected_bench < bench.size():
		var sel: Dictionary = bench[selected_bench]
		var def: Resource = Catalog.item(String(sel.id))
		sell_price = Rules.sell_price(int(def.cost) if def != null else 0, int(sel.star))
	var sell := make_button("Bán (+%dG)" % sell_price if sell_price > 0 else "Bán", false, Vector2(306, 30), FONT_SMALL)
	sell.name = "SellButton"
	sell.disabled = selected_bench < 0
	sell.pressed.connect(_on_sell)
	right.add_child(sell)
	content.add_child(inv)

	# --- Dưới
	var bottom := make_row(14)
	bottom.name = "Bottom"
	_message = _small(last_merge_text, Color(1.0, 0.85, 0.3), FONT_BODY)
	_message.name = "MergeMessage"
	_message.custom_minimum_size = Vector2(420, 0)
	bottom.add_child(_message)
	var close_b := make_button("Đóng (B)", false, Vector2(120, 38), FONT_BODY)
	close_b.name = "CloseButton"
	close_b.pressed.connect(close)
	bottom.add_child(close_b)
	var start := make_button(("Vào Phòng Boss: %s" % String(run.call("boss_name", s))) if boss_next else ("Chiến trận %d-%d" % [s, r]), true, Vector2(270, 40), 18)
	start.name = "StartButton"
	start.disabled = int(run.get("state")) != int(run.RunState.SHOP)
	start.pressed.connect(_on_start)
	bottom.add_child(start)
	content.add_child(bottom)
	_flash_pending()


func _build_echo_section(parent: VBoxContainer, echoes: Array, augments: Array) -> void:
	var ratio := echo_transfer_ratio(augments)
	var resonance := augments.has("echo_resonance")
	var head := _small("Đội hình Echo (%d / %d) · đồ phòng hộ → Foxy %d%%%s · đồ tấn công kích hoạt trên đòn Echo" % [
		echoes.size(), Rules.MAX_ECHOES, roundi(ratio * 100), " (Cộng Hưởng)" if resonance else ""], ACCENT_COLOR, FONT_SMALL)
	head.name = "EchoLabel"
	parent.add_child(head)
	var row := make_row(8)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.name = "EchoSquad"
	for i in echoes.size():
		var slot: Dictionary = echoes[i]
		var eid := String(slot.get("echo_id", ""))
		var cell := VBoxContainer.new()
		cell.name = "Echo_%d" % i
		cell.add_theme_constant_override(&"separation", 1)
		var it = slot.get("item")
		var transfer := ""
		if it != null and ECHO_DEFENSIVE_ITEMS.has(String(it.id)):
			transfer = "  → Foxy %d%%" % roundi(ratio * 100)
		var tl := _small("◆ %s%s" % [String(ECHO_NAMES.get(eid, eid)), transfer], ECHO_COLORS.get(eid, TEXT_COLOR), 12)
		tl.name = "EchoType_%d" % i
		cell.add_child(tl)
		var b := make_button(_item_text(it) if it != null else "＋ trống", false, Vector2(150, 32), FONT_SMALL)
		b.name = "EchoSlot_%d" % i
		if it != null:
			b.add_theme_color_override(&"font_color", _item_color(it))
			b.tooltip_text = _echo_item_tooltip(it, ratio, resonance)
		else:
			b.disabled = selected_bench < 0
			b.tooltip_text = "Ô Trang bị riêng của Echo %s" % String(ECHO_NAMES.get(eid, eid))
		b.pressed.connect(_on_echo_slot.bind(i))
		cell.add_child(b)
		row.add_child(cell)
	parent.add_child(row)


func _echo_item_tooltip(it: Variant, ratio: float, resonance: bool) -> String:
	var tip := _item_tooltip(it)
	if ECHO_DEFENSIVE_ITEMS.has(String(it.id)):
		tip += "\nĐồ phòng hộ: truyền %d%% hiệu quả + Máu tối đa về Foxy%s" % [roundi(ratio * 100), " (Cộng Hưởng Linh Ảnh)" if resonance else ""]
	else:
		tip += "\nĐồ tấn công: kích hoạt trên đòn của Echo%s" % (" (hiệu quả ×1,4 nhờ Cộng Hưởng)" if resonance else "")
	return tip


func _offer_text(o: Dictionary) -> String:
	var rarity := RARITY_NAMES[clampi(int(o.get("rarity", 0)), 0, 3)]
	var cost := int(o.get("cost", 0))
	if bool(o.get("sold", false)):
		return "Đã mua"
	match String(o.get("kind", "")):
		"item":
			var def: Resource = Catalog.item(String(o.id))
			return "%s\n%s · %dG" % [String(def.display_name) if def != null else String(o.id), rarity, cost]
		"stat":
			var card: Resource = Catalog.stat_card(String(o.id))
			return "Thẻ %s\n%s · %dG" % [String(card.display_name) if card != null else String(o.id), rarity, cost]
		"talent":
			return "Thiên Phú %s\n+1 mốc · %dG" % [weapon_name(o.get("weapon", "")), cost]
	return "?"


func _offer_tooltip(o: Dictionary) -> String:
	if String(o.get("kind", "")) == "item":
		var def: Resource = Catalog.item(String(o.id))
		if def != null and "description" in def:
			return String(def.description)
	return ""


func _item_text(it: Variant) -> String:
	if it == null:
		return ""
	var def: Resource = Catalog.item(String(it.id))
	return "%s %s" % [String(def.display_name) if def != null else String(it.id), "★".repeat(int(it.star))]


func _item_tooltip(it: Variant) -> String:
	var def: Resource = Catalog.item(String(it.id))
	if def == null:
		return String(it.id)
	var tip := "%s %s" % [String(def.display_name), "★".repeat(int(it.star))]
	if "description" in def and String(def.description) != "":
		tip += "\n" + String(def.description)
	return tip


func _item_color(it: Variant) -> Color:
	var star := int(it.star)
	if star >= 2:
		return Vfx.star_color(star)
	var def: Resource = Catalog.item(String(it.id))
	return RARITY_COLORS[clampi(int(def.rarity), 0, 3)] if def != null else TEXT_COLOR


func _after_action() -> void:
	refresh()
	inventory_changed.emit()


func _on_buy_exp() -> void:
	var run := erm()
	if run != null and bool(run.call("buy_exp")):
		Vfx.sfx(&"buy", 1.15)
		_after_action()


func _on_reroll() -> void:
	var run := erm()
	if run != null and bool(run.call("reroll_shop")):
		_after_action()


func _on_lock() -> void:
	var run := erm()
	if run != null and bool(run.call("toggle_shop_lock")):
		_after_action()


func _on_buy_offer(i: int) -> void:
	var run := erm()
	if run != null and bool(run.call("buy_offer", i)):
		Vfx.sfx(&"buy")
		_after_action()


func _on_bench(i: int) -> void:
	selected_bench = -1 if selected_bench == i else i
	refresh()


func _on_weapon_slot(w: StringName, i: int) -> void:
	var run := erm()
	if run == null:
		return
	var slots: Array = (run.get("weapon_items") as Dictionary).get(w, [])
	if i < slots.size():
		run.call("unequip_to_bench", w, i)
		Sfx.play(&"weapon_switch", -3.5, 0.06, 0.95)
	elif selected_bench >= 0:
		run.call("equip_from_bench", selected_bench, w)
		Sfx.play(&"weapon_switch", -3.5, 0.06, 1.08)
		selected_bench = -1
	_after_action()


## Ô Echo: đang chọn món trong Kho → lắp (ô có đồ thì đổi chỗ); không chọn → tháo về Kho.
func _on_echo_slot(i: int) -> void:
	var run := erm()
	if run == null:
		return
	if selected_bench >= 0:
		run.call("equip_echo_from_bench", selected_bench, i)
		Sfx.play(&"weapon_switch", -3.5, 0.06, 1.08)
		selected_bench = -1
	else:
		run.call("unequip_echo", i)
		Sfx.play(&"weapon_switch", -3.5, 0.06, 0.95)
	_after_action()


func _on_sell() -> void:
	var run := erm()
	if run == null or selected_bench < 0:
		return
	run.call("sell_bench_item", selected_bench)
	Sfx.play(&"pickup_material", -2.0, 0.05, 0.85)
	selected_bench = -1
	_after_action()


func _on_start() -> void:
	close()
	start_requested.emit()


func _on_items_merged(events: Array) -> void:
	var parts: Array[String] = []
	var top_star := 1
	for e in events:
		var def: Resource = Catalog.item(String(e.get("id", "")))
		parts.append("%s %s" % [String(def.display_name) if def != null else String(e.get("id", "")), "★".repeat(int(e.get("star", 1)))])
		top_star = maxi(top_star, int(e.get("star", 1)))
		_pending_flash.append(e)
	last_merge_text = "✦ Hợp nhất – nâng sao: " + ", ".join(parts) + "!"
	Vfx.sfx(&"star_up", 1.0 if top_star < 3 else 1.25)
	if _message != null and is_instance_valid(_message):
		_message.text = last_merge_text
		Vfx.star_flash(_message, top_star)
	if is_open and not is_queued_for_deletion():
		_flash_pending.call_deferred()


## Nhấn sáng vàng các ô vừa nâng sao (tìm theo vùng + id + sao sau khi dựng lại nội dung).
func _flash_pending() -> void:
	if _pending_flash.is_empty() or content == null:
		return
	var events := _pending_flash.duplicate()
	_pending_flash.clear()
	for e in events:
		var want := _item_text({"id": String(e.get("id", "")), "star": int(e.get("star", 1))})
		var prefix := "Bench_"
		match String(e.get("zone", "")):
			"weapon":
				prefix = "Slot_%s_" % String(e.get("key", ""))
			"echo":
				prefix = "EchoSlot_%d" % int(e.get("key", 0))
		for b in content.find_children(prefix + "*", "Button", true, false):
			if (b as Button).text.ends_with(want):
				Vfx.star_flash(b, int(e.get("star", 2)))
				break


# --- Tab -------------------------------------------------------------------------------------------

func set_tab(t: int) -> void:
	tab = clampi(t, TAB_SHOP, TAB_BUILD)
	selected_bench = -1
	if is_open:
		refresh()
		_focus_first.call_deferred()


func _tab_row() -> HBoxContainer:
	var row := make_row(8)
	row.name = "Tabs"
	for t in [[TAB_SHOP, "TabShop", "Cửa hàng & Kho đồ"], [TAB_BUILD, "TabBuild", "Build Foxy (Lõi · Thiên Phú · Chỉ số)"]]:
		var active: bool = tab == int(t[0])
		var b := make_button(String(t[2]), active, Vector2(260 if int(t[0]) == TAB_BUILD else 190, 30), FONT_SMALL)
		b.name = String(t[1])
		b.toggle_mode = true
		b.button_pressed = active
		b.pressed.connect(set_tab.bind(int(t[0])))
		row.add_child(b)
	return row


# --- Tab Build Foxy ------------------------------------------------------------------------------

func _refresh_build(run: Node, s: int, r: int, boss_next: bool) -> void:
	var augments: Array = run.get("active_augments")
	var info := _small("GĐ %d – Trận %d / 5  ·  Vàng: %d  ·  Lõi: %d  ·  Echo: %d / %d" % [s, r, int(run.get("gold")),
		augments.size(), (run.get("echo_slots") as Array).size(), Rules.MAX_ECHOES], ACCENT_COLOR, FONT_BODY)
	info.name = "BuildInfo"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(info)
	var body := HBoxContainer.new()
	body.name = "BuildPanel"
	body.add_theme_constant_override(&"separation", 14)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_column("Lõi đang có (%d)" % augments.size(), "Augments", 300, _augment_list(augments)))
	body.add_child(_column("Thiên Phú vũ khí", "Talents", 360, _talent_list(run)))
	body.add_child(_column("Chỉ số hiện tại", "Stats", 360, _stat_table(run)))
	content.add_child(body)
	var bottom := make_row(14)
	bottom.name = "Bottom"
	var note := _small("Thẻ Chỉ số & Lõi cộng vĩnh viễn đến hết run · Trang bị tính theo vũ khí đang cầm", Color(0.75, 0.8, 0.8), 12)
	note.name = "BuildNote"
	bottom.add_child(note)
	var close_b := make_button("Đóng (B)", false, Vector2(120, 38), FONT_BODY)
	close_b.name = "CloseButton"
	close_b.pressed.connect(close)
	bottom.add_child(close_b)
	var start := make_button(("Vào Phòng Boss: %s" % String(run.call("boss_name", s))) if boss_next else ("Chiến trận %d-%d" % [s, r]), true, Vector2(270, 40), 18)
	start.name = "StartButton"
	start.disabled = int(run.get("state")) != int(run.RunState.SHOP)
	start.pressed.connect(_on_start)
	bottom.add_child(start)
	content.add_child(bottom)


## Cột có tiêu đề + vùng cuộn (giữ khung trong 1152×648 dù danh sách dài).
func _column(title: String, node_name: String, width: float, inner: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = node_name + "Column"
	col.add_theme_constant_override(&"separation", 4)
	var head := _small(title, ACCENT_COLOR, FONT_BODY)
	head.name = node_name + "Title"
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.name = node_name + "Scroll"
	scroll.custom_minimum_size = Vector2(width, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.name = node_name
	inner.custom_minimum_size.x = width - 14
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	col.add_child(scroll)
	return col


func _wrap(text: String, color: Color, size: int, width: float) -> Label:
	var l := make_label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


## Danh sách Lõi đang có theo thứ tự chọn; Lõi Vô Tận chọn lặp gộp thành "×n".
func _augment_list(augments: Array) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	if augments.is_empty():
		box.add_child(_wrap("Chưa có Lõi nào – chọn Lõi ở đầu mỗi Giai đoạn.", Color(0.75, 0.8, 0.8), FONT_SMALL, 280))
		return box
	var order: Array = []
	var counts := {}
	for a in augments:
		var id := String(a)
		if not counts.has(id):
			order.append(id)
		counts[id] = int(counts.get(id, 0)) + 1
	for i in order.size():
		var id: String = order[i]
		var def: Resource = Catalog.augment(id)
		var pool := clampi(int(def.pool) if def != null else 0, 0, 2)
		var name_text := String(def.display_name) if def != null else id
		if int(counts[id]) > 1:
			name_text += "  ×%d" % int(counts[id])
		var entry := VBoxContainer.new()
		entry.name = "Aug_%d" % i
		entry.add_theme_constant_override(&"separation", 0)
		var nl := _small("◆ %s" % name_text, AUGMENT_POOL_COLORS[pool], FONT_BODY)
		nl.name = "Name"
		nl.mouse_filter = Control.MOUSE_FILTER_STOP
		nl.tooltip_text = "Lõi %s" % AUGMENT_POOL_NAMES[pool]
		entry.add_child(nl)
		if def != null and String(def.description) != "":
			var dl := _wrap(String(def.description), Color(0.85, 0.87, 0.82), 12, 280)
			dl.name = "Desc"
			entry.add_child(dl)
		box.add_child(entry)
	return box


## Thiên Phú 5 mốc của từng vũ khí đã mở: mốc đã mở sáng + mô tả, mốc chưa mở mờ (mô tả ở tooltip).
func _talent_list(run: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	var weapons: Array = run.get("unlocked_weapons")
	if weapons.is_empty():
		box.add_child(_wrap("Chưa mở vũ khí nào.", Color(0.75, 0.8, 0.8), FONT_SMALL, 340))
		return box
	var talents: Dictionary = run.get("weapon_talents")
	var cw := StringName(String(run.get("current_weapon")))
	for w in weapons:
		var lv := int(talents.get(w, talents.get(String(w), 0)))
		var def: Resource = Catalog.talent(StringName(String(w)))
		var head := _small("%s – %d / %d%s" % [weapon_name(w), lv, Rules.MAX_TALENT, "  ✋ đang cầm" if StringName(w) == cw else ""],
			TEXT_COLOR, FONT_BODY)
		head.name = "TalentHead_%s" % String(w)
		box.add_child(head)
		for t in Rules.MAX_TALENT:
			var tier_name := String(def.tier_names[t]) if def != null and t < def.tier_names.size() else "Mốc %d" % (t + 1)
			var desc := String(def.tier_descriptions[t]) if def != null and t < def.tier_descriptions.size() else ""
			var unlocked := t < lv
			var l: Label
			if unlocked:
				l = _wrap("✔ M%d %s: %s" % [t + 1, tier_name, desc], Color(1.0, 0.85, 0.4), 12, 340)
			else:
				l = _small("○ M%d %s" % [t + 1, tier_name], Color(0.6, 0.62, 0.6), 12)
				l.mouse_filter = Control.MOUSE_FILTER_STOP
				l.tooltip_text = "Chưa mở – %s" % desc
			l.name = "Talent_%s_%d" % [String(w), t + 1]
			l.set_meta("unlocked", unlocked)
			box.add_child(l)
	return box


## Tách nguồn chỉ số: Thẻ Chỉ số & Lõi (stat_bonuses – cộng vĩnh viễn) và Trang bị (vũ khí đang cầm,
## vũ khí phụ theo Toàn Năng Vũ Khí, đồ phòng hộ trên Echo theo tỉ lệ truyền). Cùng cách tính với EndlessCombatModifier.
static func stat_sources(run: Node) -> Dictionary:
	var cards := {}
	var items := {}
	var bonuses: Dictionary = run.get("stat_bonuses")
	for k in bonuses:
		cards[String(k)] = float(bonuses[k])
	var augments: Array = run.get("active_augments")
	var cw := StringName(String(run.get("current_weapon")))
	var all_items: Dictionary = run.get("weapon_items")
	_add_items(items, all_items.get(cw, all_items.get(String(cw), [])), 1.0)
	var omni := omni_ratio(augments)
	if omni > 0.0:
		for w in run.get("unlocked_weapons"):
			if StringName(w) != cw:
				_add_items(items, all_items.get(w, all_items.get(String(w), [])), omni)
	var ratio := echo_transfer_ratio(augments)
	var echo_def: Array = []
	for slot in run.get("echo_slots"):
		var it = slot.get("item")
		if it != null and ECHO_DEFENSIVE_ITEMS.has(String(it.id)):
			echo_def.append(it)
	_add_items(items, echo_def, ratio)
	return {"cards": cards, "items": items}


static func _add_items(out: Dictionary, list: Array, ratio: float) -> void:
	for it in list:
		if it == null:
			continue
		var def: Resource = Catalog.item(String(it.id))
		if def == null:
			continue
		var mult := Rules.star_mult(int(it.star)) * ratio
		for k in def.base_stats:
			out[String(k)] = float(out.get(String(k), 0.0)) + float(def.base_stats[k]) * mult


func _fmt(kind: String, v: float, signed: bool = true) -> String:
	if kind == "pct":
		var p := v * 100.0
		var txt := ("%d" % roundi(p)) if absf(p - roundf(p)) < 0.05 else ("%.1f" % p)
		return ("+" if signed and v >= 0.0 else "") + txt + "%"
	return ("+" if signed and v >= 0.0 else "") + "%d" % roundi(v)


func _stat_table(run: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	var src := stat_sources(run)
	var cards: Dictionary = src.cards
	var items: Dictionary = src.items
	var grid := GridContainer.new()
	grid.name = "StatGrid"
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 4)
	for h in ["Chỉ số", "Thẻ & Lõi", "Trang bị", "Tổng"]:
		grid.add_child(_small(h, ACCENT_COLOR, 12))
	for row in STAT_ROWS:
		var key: String = row[0]
		var kind: String = row[2]
		var base: float = row[3]
		var c := float(cards.get(key, 0.0))
		var i := float(items.get(key, 0.0))
		var total := base + c + i
		if key == "max_hp":
			# player_max_hp của run đã gồm Máu từ Thẻ / Lõi
			total = float(run.get("player_max_hp")) + i
		var name_l := _small(String(row[1]), TEXT_COLOR, 13)
		name_l.custom_minimum_size = Vector2(110, 0)
		grid.add_child(name_l)
		var cl := _small(_fmt(kind, c) if c != 0.0 else "–", Color(0.6, 0.9, 1.0) if c != 0.0 else Color(0.55, 0.57, 0.55), 13)
		cl.name = "Stat_%s_cards" % key
		grid.add_child(cl)
		var il := _small(_fmt(kind, i) if i != 0.0 else "–", Color(1.0, 0.85, 0.4) if i != 0.0 else Color(0.55, 0.57, 0.55), 13)
		il.name = "Stat_%s_items" % key
		grid.add_child(il)
		var tt := _fmt(kind, total, key != "crit_dmg") if (total != 0.0 or key == "max_hp") else "–"
		if key == "max_hp":
			tt = "%d" % roundi(total)
		elif key == "crit_rate" and total > 1.0:
			tt = "100%% (+%s ST CM)" % _fmt("pct", (total - 1.0) * 0.5, false)
		var tl := _small(tt, TEXT_COLOR, 13)
		tl.name = "Stat_%s_total" % key
		grid.add_child(tl)
	box.add_child(grid)
	var atk_total := float(cards.get("atk_pct", 0.0)) + float(items.get("atk_pct", 0.0))
	var proc := _small("Base Proc ATK (Trang bị / Lõi / Echo): %.1f" % (Rules.BASE_PROC_ATK * (1.0 + atk_total)), Color(0.85, 0.87, 0.82), 13)
	proc.name = "ProcAtk"
	box.add_child(proc)
	var hp := _small("Máu hiện tại: %d / %d" % [int(run.get("player_hp")), int(run.get("player_max_hp")) + roundi(float(items.get("max_hp", 0.0)))],
		Color(0.85, 0.87, 0.82), 13)
	hp.name = "CurrentHp"
	box.add_child(hp)
	var omni := omni_ratio(run.get("active_augments"))
	var ratio := echo_transfer_ratio(run.get("active_augments"))
	var notes: Array[String] = []
	if omni > 0.0:
		notes.append("Trang bị vũ khí phụ tính %d%% (Toàn Năng Vũ Khí)." % roundi(omni * 100))
	if not (run.get("echo_slots") as Array).is_empty():
		notes.append("Đồ phòng hộ trên Echo truyền %d%% về Foxy." % roundi(ratio * 100))
	notes.append("Thiên Phú và Lõi có điều kiện (Cuồng Chiến Sĩ, Kho Báu Tham Lam…) cộng thêm trong trận.")
	var nl := _wrap("\n".join(notes), Color(0.72, 0.76, 0.74), 12, 340)
	nl.name = "StatNotes"
	box.add_child(nl)
	return box
