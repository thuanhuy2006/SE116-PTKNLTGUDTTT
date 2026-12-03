extends "res://ui/endless/endless_modal_base.gd"

## Cửa hàng & Kho đồ giữa các trận (TICKET-04):
## - Thanh trên: GĐ / trận (báo trước tên Boss trước phòng Boss), Vàng + Lợi tức dự kiến, Cấp Shop + EXP,
##   nút Mua EXP (4 Vàng → +4 EXP; 2 Vàng với Học Giả Đột Phá).
## - 5 ô mặt hàng (Thẻ Chỉ số / Trang bị / Thiên Phú), Làm mới (2 Vàng, ưu tiên lượt miễn phí), Khóa Shop,
##   nút Chiến trận X-Y / Vào Phòng Boss: <tên>.
## - Kho Dự Bị 10 ô + 3 ô Trang bị cho từng vũ khí đã mở + Thiên Phú x / 5: bấm ô Kho để chọn → bấm ô trống
##   của vũ khí để lắp; bấm ô đang lắp để tháo về Kho; Bán hoàn 50% giá gốc. Tự hợp nhất 1★ → 2★ → 3★ hiện
##   dòng sáng báo hợp nhất. Mọi thao tác Auto-Save (EndlessRunManager).

signal start_requested
signal inventory_changed

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")

var selected_bench: int = -1
var last_merge_text: String = ""
var _header: VBoxContainer
var _message: Label


func open() -> void:
	var run := erm()
	if run != null and not run.is_connected("items_merged", _on_items_merged):
		run.connect("items_merged", _on_items_merged)
	super.open()


func close() -> void:
	var run := erm()
	if run != null and run.is_connected("items_merged", _on_items_merged):
		run.disconnect("items_merged", _on_items_merged)
	selected_bench = -1
	super.close()


func refresh() -> void:
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var s := int(run.get("stage"))
	var r := int(run.get("round_index"))
	var boss_next := bool(run.call("is_boss_round"))
	title_label.text = "Cửa hàng & Kho đồ"
	# --- Thanh trên
	var top := make_row(24)
	top.name = "Header"
	var stage_text := "GĐ %d – Trận %d / 5" % [s, r]
	if boss_next:
		stage_text += "  ·  Boss: %s" % String(run.call("boss_name", s))
	var st := make_label(stage_text, 20, ACCENT_COLOR)
	st.name = "StageLabel"
	top.add_child(st)
	var gold := make_label("Vàng: %d  (lãi dự kiến +%d)" % [int(run.get("gold")), int(run.call("current_interest"))], 20)
	gold.name = "GoldLabel"
	top.add_child(gold)
	var lv := int(run.get("shop_level"))
	var need := Rules.shop_exp_to_next(lv)
	var shop := make_label("Shop Lv %d  (%s)" % [lv, "%d / %d EXP" % [int(run.get("shop_exp")), need] if need > 0 else "tối đa"], 20)
	shop.name = "ShopLabel"
	top.add_child(shop)
	var buy_exp := make_button("Mua EXP (%dG → +%d)" % [int(run.call("buy_exp_cost")), Rules.BUY_EXP_AMOUNT], false, Vector2(200, 40), 16)
	buy_exp.name = "BuyExpButton"
	buy_exp.disabled = need <= 0 or int(run.get("gold")) < int(run.call("buy_exp_cost"))
	buy_exp.pressed.connect(_on_buy_exp)
	top.add_child(buy_exp)
	content.add_child(top)
	var odds := Rules.shop_level_odds(lv)
	content.add_child(make_label("Tỉ lệ: Thường %d%% · Hiếm %d%% · Sử Thi %d%% · Huyền Thoại %d%%" % [
		roundi(odds[0] * 100), roundi(odds[1] * 100), roundi(odds[2] * 100), roundi(odds[3] * 100)], 14, Color(0.75, 0.8, 0.8), true))

	# --- 5 ô mặt hàng
	var offers: Array = run.get("locked_shop_offers")
	var offer_row := make_row(10)
	offer_row.name = "Offers"
	if offers.is_empty():
		offer_row.add_child(make_label("Cửa hàng mở sau trận đầu tiên của Giai đoạn.", 17, Color(0.8, 0.85, 0.8), true))
	for i in offers.size():
		var o: Dictionary = offers[i]
		var b := make_button(_offer_text(o), false, Vector2(178, 74), 14)
		b.name = "Offer_%d" % i
		b.add_theme_color_override(&"font_color", RARITY_COLORS[clampi(int(o.get("rarity", 0)), 0, 3)])
		b.disabled = bool(o.get("sold", false)) or int(run.get("gold")) < int(o.get("cost", 0)) or not run.is_active
		b.pressed.connect(_on_buy_offer.bind(i))
		offer_row.add_child(b)
	content.add_child(offer_row)
	var ctl := make_row(12)
	ctl.name = "ShopControls"
	var free_tokens := int(run.get("reroll_free_tokens"))
	var reroll := make_button("Làm mới (miễn phí ×%d)" % free_tokens if free_tokens > 0 else "Làm mới (%dG)" % Rules.REROLL_COST, false, Vector2(200, 42), 16)
	reroll.name = "RerollButton"
	reroll.disabled = offers.is_empty() or (free_tokens <= 0 and int(run.get("gold")) < Rules.REROLL_COST)
	reroll.pressed.connect(_on_reroll)
	ctl.add_child(reroll)
	var lock := make_button("Mở khóa Shop" if bool(run.get("shop_locked")) else "Khóa Shop", false, Vector2(170, 42), 16)
	lock.name = "LockButton"
	lock.disabled = offers.is_empty()
	lock.pressed.connect(_on_lock)
	ctl.add_child(lock)
	content.add_child(ctl)

	# --- Kho đồ
	content.add_child(make_label("Trang bị theo vũ khí (chỉ có tác dụng khi đang cầm vũ khí đó)", 16, ACCENT_COLOR))
	var items: Dictionary = run.get("weapon_items")
	var talents: Dictionary = run.get("weapon_talents")
	for w in run.get("unlocked_weapons"):
		var wrow := make_row(8)
		wrow.name = "Weapon_%s" % String(w)
		var tl := make_label("%s – Thiên Phú %d / 5%s" % [weapon_name(w), int(talents.get(w, 0)),
			"  (đang cầm)" if StringName(w) == StringName(String(run.get("current_weapon"))) else ""], 16)
		tl.name = "Talent_%s" % String(w)
		tl.custom_minimum_size = Vector2(300, 0)
		wrow.add_child(tl)
		var slots: Array = items.get(w, [])
		for i in Rules.WEAPON_SLOTS:
			var it = slots[i] if i < slots.size() else null
			var sb := make_button(_item_text(it) if it != null else "＋ Ô trống", false, Vector2(170, 40), 14)
			sb.name = "Slot_%s_%d" % [String(w), i]
			if it != null:
				sb.add_theme_color_override(&"font_color", _item_color(it))
			else:
				sb.disabled = selected_bench < 0
			sb.pressed.connect(_on_weapon_slot.bind(StringName(String(w)), i))
			wrow.add_child(sb)
		content.add_child(wrow)
	content.add_child(make_label("Kho Dự Bị (%d / %d) – chọn một món rồi bấm ô trống của vũ khí để lắp" % [
		(run.get("bench_items") as Array).size(), Rules.BENCH_SIZE], 16, ACCENT_COLOR))
	var bench: Array = run.get("bench_items")
	var grid := GridContainer.new()
	grid.name = "Bench"
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 6)
	for i in Rules.BENCH_SIZE:
		var it = bench[i] if i < bench.size() else null
		var bb := make_button(("▶ " if i == selected_bench else "") + (_item_text(it) if it != null else "—"), false, Vector2(170, 38), 14)
		bb.name = "Bench_%d" % i
		bb.disabled = it == null
		if it != null:
			bb.add_theme_color_override(&"font_color", _item_color(it))
		bb.pressed.connect(_on_bench.bind(i))
		grid.add_child(bb)
	content.add_child(grid)
	var bottom := make_row(14)
	bottom.name = "Bottom"
	var sell_price := 0
	if selected_bench >= 0 and selected_bench < bench.size():
		var sel: Dictionary = bench[selected_bench]
		var def: Resource = Catalog.item(String(sel.id))
		sell_price = Rules.sell_price(int(def.cost) if def != null else 0, int(sel.star))
	var sell := make_button("Bán (+%dG)" % sell_price if sell_price > 0 else "Bán", false, Vector2(150, 44), 16)
	sell.name = "SellButton"
	sell.disabled = selected_bench < 0
	sell.pressed.connect(_on_sell)
	bottom.add_child(sell)
	var close_b := make_button("Đóng (B)", false, Vector2(150, 44), 16)
	close_b.name = "CloseButton"
	close_b.pressed.connect(close)
	bottom.add_child(close_b)
	var start := make_button(("Vào Phòng Boss: %s" % String(run.call("boss_name", s))) if boss_next else ("Chiến trận %d-%d" % [s, r]), true, Vector2(300, 48), 20)
	start.name = "StartButton"
	start.disabled = int(run.get("state")) != int(run.RunState.SHOP)
	start.pressed.connect(_on_start)
	bottom.add_child(start)
	content.add_child(bottom)
	_message = make_label(last_merge_text, 18, Color(1.0, 0.85, 0.3), true)
	_message.name = "MergeMessage"
	content.add_child(_message)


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


func _item_text(it: Variant) -> String:
	if it == null:
		return ""
	var def: Resource = Catalog.item(String(it.id))
	return "%s %s" % [String(def.display_name) if def != null else String(it.id), "★".repeat(int(it.star))]


func _item_color(it: Variant) -> Color:
	var def: Resource = Catalog.item(String(it.id))
	return RARITY_COLORS[clampi(int(def.rarity), 0, 3)] if def != null else TEXT_COLOR


func _after_action() -> void:
	refresh()
	inventory_changed.emit()


func _on_buy_exp() -> void:
	var run := erm()
	if run != null and bool(run.call("buy_exp")):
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
	elif selected_bench >= 0:
		run.call("equip_from_bench", selected_bench, w)
		selected_bench = -1
	_after_action()


func _on_sell() -> void:
	var run := erm()
	if run == null or selected_bench < 0:
		return
	run.call("sell_bench_item", selected_bench)
	selected_bench = -1
	_after_action()


func _on_start() -> void:
	close()
	start_requested.emit()


func _on_items_merged(events: Array) -> void:
	var parts: Array[String] = []
	for e in events:
		var def: Resource = Catalog.item(String(e.get("id", "")))
		parts.append("%s %s" % [String(def.display_name) if def != null else String(e.get("id", "")), "★".repeat(int(e.get("star", 1)))])
	last_merge_text = "✦ Hợp nhất: " + ", ".join(parts) + "!"
	if _message != null and is_instance_valid(_message):
		_message.text = last_merge_text
		_message.modulate = Color(2.0, 1.7, 0.6)
		var tw := _message.create_tween()
		tw.tween_property(_message, "modulate", Color.WHITE, 0.8)
