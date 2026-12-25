class_name EndlessShopOverlay
extends EndlessModalBase

## Cửa hàng Vô Tận "Quầy Bác Thợ Rèn" – điều khiển: chọn để xem, mua, khóa, lắp / tháo, kéo thả, bán, đổi hàng, nâng lò.
## Hình và bố cục: ui/endless/shop/smith_shop_view.gd; chữ và số liệu: smith_shop_info.gd.
## - Chạm = xem (`focus`): bảng chi tiết bên phải, cột Foxy hiện chỉ số trước → sau. Bấm Mua mới mất vàng; nháy đúp
##   cùng một thẻ = mua nhanh. Rê chuột chỉ xem tạm (`peek_at`). Mua trang bị = lắp luôn vào ô (EndlessRunManager
##   chọn chỗ), tranh món bay từ thẻ tới ô đó; hết ô thì bay vào túi.
## - Hai tab: Vũ khí · Echo (khóa tới khi có Echo). Kéo đồ thả xuống quầy hàng hoặc chuột phải = bán.
## - Phím: 1 / 2 đổi tab, F nâng lò, D đổi hàng, B / Tab / Esc đóng.

signal start_requested
signal inventory_changed

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")
const View := preload("res://ui/endless/shop/smith_shop_view.gd")
const Info := preload("res://ui/endless/shop/smith_shop_info.gd")
## Hai lần bấm cùng một thẻ trong khoảng này (ms) = mua nhanh.
const DOUBLE_TAP_MS := 350

## Thứ đang xem (xem SmithShopInfo). Đồ của mình thì `selected_loc` là chỗ của nó.
var focus: Dictionary = {}
var selected_bench: int = -1
var selected_loc: Dictionary = {} # {"zone": "bench"|"weapon"|"echo", "weapon": StringName, "index": int}
var active_tab: String = "weapons" # "weapons" | "echo"
var last_merge_text: String = ""
var view: View
var _pending_flash: Array = []
## Món vừa mua đang chờ bay tới ô: {id, loc, from: [Rect2 tranh trên thẻ, rồi các bản ghép vào nó]}
var _placed: Dictionary = {}
const FLY_TIME := 0.32
var _last_tap := -1
var _last_tap_ms := 0
var _odds_next := false


class DraggableSlotButton extends Button:
	var slot_loc: Dictionary = {}
	var has_item: bool = false
	var allow_edit: bool = true
	var drag_icon_id: String = ""
	var sell_value: int = 0
	var is_sell_target: bool = false
	var on_drop_cb: Callable = Callable()
	var on_quick_sell_cb: Callable = Callable()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if not allow_edit or not has_item or slot_loc.is_empty():
			return null
		if get_viewport() != null and get_viewport().gui_is_dragging():
			var s := size * 1.25
			var hold := Control.new()
			var ic := UITheme.create_icon(drag_icon_id, s)
			ic.position = -s * 0.5
			hold.add_child(ic)
			set_drag_preview(hold)
		return {"kind": "endless_item", "loc": slot_loc, "sell_value": sell_value}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not allow_edit or not (data is Dictionary):
			return false
		return String((data as Dictionary).get("kind", "")) == "endless_item"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(Vector2.ZERO, data):
			return
		if on_drop_cb.is_valid():
			on_drop_cb.call((data as Dictionary).get("loc", {}), slot_loc, is_sell_target)

	func _gui_input(event: InputEvent) -> void:
		if not allow_edit or not has_item or slot_loc.is_empty():
			return
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			accept_event()
			if on_quick_sell_cb.is_valid():
				on_quick_sell_cb.call(slot_loc)


class ShopSellDropZone extends Control:
	var allow_edit: bool = true
	var on_drop_cb: Callable = Callable()
	var sell_veil: Control = null
	var sell_label: Label = null

	func _process(_delta: float) -> void:
		if sell_veil == null or not is_inside_tree():
			return
		var vp := get_viewport()
		var dragging := allow_edit and vp != null and vp.gui_is_dragging()
		var show_veil := false
		if dragging:
			var payload = vp.gui_get_drag_data()
			if payload is Dictionary and String((payload as Dictionary).get("kind", "")) == "endless_item":
				show_veil = true
				var sv := int((payload as Dictionary).get("sell_value", 0))
				if sell_label != null:
					sell_label.text = "Bán được %d vàng" % sv
		sell_veil.visible = show_veil
		if show_veil:      # đang ở trên quầy: sáng lên, buông tay là bán
			sell_veil.self_modulate = Color(1.35, 1.25, 1.1) if sell_veil.get_global_rect().has_point(get_global_mouse_position()) else Color.WHITE

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not allow_edit or not (data is Dictionary):
			return false
		return String((data as Dictionary).get("kind", "")) == "endless_item"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(Vector2.ZERO, data):
			return
		if on_drop_cb.is_valid():
			on_drop_cb.call((data as Dictionary).get("loc", {}), {}, true)


func _ready() -> void:
	super._ready()
	view = View.new(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(func() -> void:
		if is_open:
			refresh())


func open() -> void:
	var run := erm()
	if run != null and not run.is_connected("items_merged", _on_items_merged):
		run.connect("items_merged", _on_items_merged)
		run.connect("item_placed", _on_item_placed)
	super.open()


func close() -> void:
	var run := erm()
	if run != null and run.is_connected("items_merged", _on_items_merged):
		run.disconnect("items_merged", _on_items_merged)
		run.disconnect("item_placed", _on_item_placed)
	_clear_focus()
	last_merge_text = ""
	super.close()


## Không giành tiêu điểm bàn phím: phím Space (nhảy) mà bấm trúng nút là mất vàng oan.
func _focus_first() -> void:
	pass


func set_center_tab(tab_id: String) -> void:
	if tab_id == active_tab or not tab_id in ["weapons", "echo"] or (tab_id == "echo" and not _echo_open()):
		return
	active_tab = tab_id
	# bảng bên phải đi theo tab: món thuộc tab kia thì thôi xem; tab Echo mặc định xem Echo đang ra trận
	var kind := String(focus.get("kind", ""))
	var zone := String((focus.get("loc", {}) as Dictionary).get("zone", ""))
	if kind in ["talent", "echo"] or zone == ("weapon" if tab_id == "echo" else "echo"):
		_clear_focus()
	if tab_id == "echo" and focus.is_empty():
		focus = {"kind": "echo", "id": String(erm().get("main_echo"))}
	refresh()


func _echo_open() -> bool:
	var run := erm()
	return run != null and String(run.get("main_echo")) != ""


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_open or key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F:
			_on_buy_exp()
		KEY_D:
			_on_reroll()
		KEY_1:
			set_center_tab("weapons")
		KEY_2:
			set_center_tab("echo")
		KEY_B, KEY_TAB, KEY_ESCAPE:
			close()
		_:
			return
	get_viewport().set_input_as_handled()


func _is_read_only(run: Node) -> bool:
	return run == null or not bool(run.call("_can_manage_items"))


func refresh() -> void:
	var run := erm()
	if run == null or not is_inside_tree():
		return
	clear_children(content)
	if active_tab == "echo" and not _echo_open():
		active_tab = "weapons"
	if not focus.is_empty() and Info.describe(run, focus).is_empty():
		_clear_focus()
	_odds_next = false
	var host := Control.new()
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(host)
	var vp := get_viewport_rect().size
	view.build(host, vp if vp.x > 10.0 else Vector2(1152, 648), run, not _is_read_only(run))
	view.fill_side(focus)
	(_fly_to_slot if _placed.has("loc") else _flash_merged_slots).call_deferred()


# --- Chọn để xem -----------------------------------------------------------------------------------------

func _clear_focus() -> void:
	focus = {}
	selected_bench = -1
	selected_loc = {}


func look(f: Dictionary) -> void:
	_clear_focus()
	focus = f
	refresh()


func _look_item(loc: Dictionary) -> void:
	_clear_focus()
	selected_loc = loc
	selected_bench = int(loc.index) if String(loc.zone) == "bench" else -1
	focus = {"kind": "item", "loc": loc}
	refresh()


## Rê chuột: xem tạm, rời ra thì trở lại thứ đang chọn.
func peek_at(f: Dictionary) -> void:
	if not is_open or (get_viewport() != null and get_viewport().gui_is_dragging()):
		return
	view.fill_side(f if not f.is_empty() else focus)


func show_next_odds(on: bool) -> void:
	_odds_next = on
	view.fill_odds(on)


func toggle_odds() -> void:
	show_next_odds(not _odds_next)


func _on_offer(i: int) -> void:
	var now := Time.get_ticks_msec()
	var again := _last_tap == i and now - _last_tap_ms < DOUBLE_TAP_MS and int(focus.get("index", -1)) == i
	_last_tap = i
	_last_tap_ms = now
	if again:
		_last_tap = -1
		if buy_focus():
			return
	look({"kind": "offer", "index": i})


func buy_focus() -> bool:
	var run := erm()
	if run == null or String(focus.get("kind", "")) != "offer":
		return false
	last_merge_text = ""
	var card := find_child("Offer_%d" % int(focus.index), true, false) as Control
	var r := card.get_global_rect() if card != null else Rect2()
	_placed = {"from": [Rect2(r.position + r.size * Vector2(0.19, 0.12), Vector2.ONE * r.size.x * 0.62)]}
	if not bool(run.call("buy_offer", int(focus.index))):
		_placed = {}
		return false
	Vfx.sfx(&"buy")
	_clear_focus()
	if bool((_placed.get("loc", {}) as Dictionary).get("choose", false)):
		selected_loc = {"zone": "bench", "index": int(_placed.loc.index)}
		selected_bench = int(_placed.loc.index)
		focus = {"kind": "item", "loc": selected_loc}
	inventory_changed.emit()
	refresh()
	return true


## Nút Lắp: tab Vũ khí → ô trống của vũ khí đang cầm; tab Echo → ô đồ của Echo ra trận.
func _equip_target() -> Dictionary:
	var run := erm()
	if active_tab == "echo":
		return {"zone": "echo", "index": 0} if run.get("echo_item") == null else {}
	var w := StringName(String(run.get("current_weapon")))
	var n: int = ((run.get("weapon_items") as Dictionary).get(w, []) as Array).size()
	return {"zone": "weapon", "weapon": w, "index": n} if n < Rules.WEAPON_SLOTS else {}


func can_equip_focus() -> bool:
	return not _equip_target().is_empty()


func equip_focus() -> void:
	var dst := _equip_target()
	if not dst.is_empty():
		_on_slot_drop(selected_loc, dst, false)


func unequip_focus() -> void:
	var zone := String(selected_loc.get("zone", ""))
	var run := erm()
	var ok := false
	if zone == "echo":
		ok = bool(run.call("unequip_echo"))
	elif zone == "weapon":
		ok = bool(run.call("unequip_to_bench", StringName(String(selected_loc.weapon)), int(selected_loc.index)))
	if ok:
		_clear_focus()
		_sfx_unequip()
		inventory_changed.emit()
		refresh()


# --- Mảnh giao diện có kéo thả (view gọi) ----------------------------------------------------------------

func make_slot(loc: Dictionary, item: Variant, allow_edit: bool) -> Button:
	var b := DraggableSlotButton.new()
	b.slot_loc = loc
	b.allow_edit = allow_edit
	b.on_drop_cb = _on_slot_drop
	b.on_quick_sell_cb = _on_quick_sell
	if item is Dictionary:
		b.has_item = true
		b.drag_icon_id = String(item.id)
		b.sell_value = Rules.sell_price(int(Catalog.item(String(item.id)).cost), int(item.star))
	return b


func make_sell_zone(allow_edit: bool) -> Control:
	var z := ShopSellDropZone.new()
	z.allow_edit = allow_edit
	z.on_drop_cb = _on_slot_drop
	return z


# --- Mua bán, lắp tháo -------------------------------------------------------------------------------------

func _on_buy_exp() -> bool:
	var run := erm()
	if run == null or not bool(run.call("buy_exp")):
		return false
	Vfx.sfx(&"buy")
	refresh()
	_sparks("BuyExpButton", Color("#ffb23f"))
	return true


func _on_reroll() -> bool:
	var run := erm()
	if run == null or not bool(run.call("reroll_shop")):
		return false
	if String(focus.get("kind", "")) == "offer":
		_clear_focus()
	refresh()
	_sparks("RerollButton", UITheme.COLOR_GOLD_BRIGHT)
	return true


func _sparks(node_name: String, color: Color) -> void:
	var b := find_child(node_name, true, false) as Control
	if b != null:
		UIFx.spawn_spark_burst(self, b.get_global_rect().get_center(), color, 10)


func _on_toggle_lock(i: int) -> void:
	var run := erm()
	if run != null and bool(run.call("toggle_offer_lock", i)):
		refresh()


func _sfx_equip() -> void:
	Sfx.play(&"weapon_switch", -3.5, 0.06, 1.08)


func _sfx_unequip() -> void:
	Sfx.play(&"weapon_switch", -3.5, 0.06, 0.95)


func _on_bench(i: int) -> void:
	var loc := {"zone": "bench", "index": i}
	if not selected_loc.is_empty() and String(selected_loc.zone) != "bench" and _try_move(loc, false):
		return
	if selected_bench == i:
		_clear_focus()
		refresh()
	elif erm() != null and i < (erm().get("bench_items") as Array).size():
		_look_item(loc)


func _on_weapon_slot(w: StringName, i: int) -> void:
	_on_gear_slot({"zone": "weapon", "weapon": w, "index": i})


func _on_echo_item_slot() -> void:
	_on_gear_slot({"zone": "echo", "index": 0})


## Ô đồ trên vũ khí / Echo: đang chọn món khác thì lắp vào; bấm lần đầu = xem; bấm lần nữa = tháo về túi.
func _on_gear_slot(loc: Dictionary) -> void:
	var run := erm()
	if run == null:
		return
	if selected_loc == loc and not _is_read_only(run):
		unequip_focus()
	elif not _try_move(loc, true) and Info.item_at(run, loc) is Dictionary:
		_look_item(loc)


## Đang chọn một món ở chỗ khác → chuyển / đổi chỗ với `dst`.
func _try_move(dst: Dictionary, equip: bool) -> bool:
	var run := erm()
	if run == null or _is_read_only(run) or selected_loc.is_empty() or selected_loc == dst:
		return false
	if not bool(run.call("swap_or_move_item", selected_loc, dst)):
		return false
	_clear_focus()
	if equip:
		_sfx_equip()
	else:
		_sfx_unequip()
	inventory_changed.emit()
	refresh()
	return true


func _on_equip_weapon(w: StringName) -> void:
	var run := erm()
	if run == null or _is_read_only(run):
		return
	if bool(run.call("set_current_weapon", w)):
		inventory_changed.emit()
		refresh()


func _on_swap_main_echo(sid: String) -> void:
	var run := erm()
	if run != null and bool(run.call("set_main_echo", sid)):
		inventory_changed.emit()
		refresh()


func _on_slot_drop(src_loc: Dictionary, dst_loc: Dictionary, is_sell: bool) -> void:
	var run := erm()
	if run == null or _is_read_only(run) or src_loc.is_empty():
		return
	if is_sell:
		_sell_loc(run, src_loc)
		return
	if bool(run.call("swap_or_move_item", src_loc, dst_loc)):
		_clear_focus()
		_sfx_equip()
		inventory_changed.emit()
		refresh()


func _on_quick_sell(loc: Dictionary) -> void:
	var run := erm()
	if run == null or _is_read_only(run) or loc.is_empty():
		return
	_sell_loc(run, loc)


func _sell_loc(run: Node, loc: Dictionary) -> void:
	var sold_val := int(run.call("sell_equipped_item", loc))
	if sold_val > 0:
		_clear_focus()
		Sfx.play(&"pickup_material", -2.0, 0.05, 0.85)
		inventory_changed.emit()
		refresh()


func _on_sell() -> void:
	var run := erm()
	if run == null or _is_read_only(run) or selected_loc.is_empty():
		return
	_sell_loc(run, selected_loc)


func _on_start() -> void:
	start_requested.emit()


## Món vừa mua (hoặc món nó ghép thành) nằm ở `loc`. Chờ người chơi chọn vũ khí thì chọn sẵn món đó trong túi:
## mọi ô lắp được sáng dấu +, bấm một cái là lắp.
func _on_item_placed(id: String, loc: Dictionary) -> void:
	_placed["id"] = id
	_placed["loc"] = loc
	if String(loc.zone) == "weapon" or bool(loc.get("choose", false)):
		active_tab = "weapons"


func _slot_at(loc: Dictionary) -> Control:
	var n := "Bench_%d" % int(loc.index)
	if String(loc.zone) == "weapon":
		n = "Slot_%s_%d" % [loc.weapon, int(loc.index)]
	elif String(loc.zone) == "echo":
		n = "EchoItemSlot" if active_tab == "echo" else "TabEcho"
	return find_child(n, true, false) as Control


## Tranh món vừa mua – và các bản góp vào nó – bay tới ô của nó rồi ô lóe sáng: nhìn là biết món đang ở đâu, từ đâu ra.
func _fly_to_slot() -> void:
	if not _placed.has("loc") or not is_inside_tree():
		return
	var p := _placed
	_placed = {}
	for old in find_children("FlyingItem*", "TextureRect", false, false):      # mua liền tay: món trước đã nằm trên ô rồi
		old.queue_free()
	var slot := _slot_at(p.loc)
	var from: Array = p.get("from", [])
	if slot == null or from.is_empty():
		_flash_merged_slots()
		return
	var tab := slot.name == &"TabEcho"
	var to := slot.get_global_rect()
	if tab:
		to = Rect2(to.get_center() - Vector2.ONE * 20.0, Vector2.ONE * 40.0)
	else:
		slot.modulate.a = 0.0
	for i in from.size():
		var pic := TextureRect.new()
		pic.name = "FlyingItem%d" % i
		pic.texture = UITheme.item_icon_texture(String(p.id))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.z_index = 50
		add_child(pic)
		pic.global_position = (from[i] as Rect2).position
		pic.size = (from[i] as Rect2).size
		var tw := pic.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(pic, "global_position", to.position, FLY_TIME)
		tw.tween_property(pic, "size", to.size, FLY_TIME)
		tw.chain().tween_callback(func() -> void:
			pic.queue_free()
			if i == 0 and is_instance_valid(slot):
				slot.modulate.a = 1.0
				_land(slot))


func _land(slot: Control) -> void:
	_sfx_equip()
	if _pending_flash.is_empty():
		Vfx.star_flash(slot, 2)
		UIFx.spawn_spark_burst(self, slot.get_global_rect().get_center(), UITheme.COLOR_GOLD_BRIGHT, 14)
	else:
		_flash_merged_slots()


func _on_items_merged(events: Array) -> void:
	var parts: Array[String] = []
	for ev: Dictionary in events:
		var zone := String(ev.loc.zone)
		if zone == "weapon":
			active_tab = "weapons"
		elif zone == "echo" and active_tab != "weapons":
			active_tab = "echo"
		for s: Dictionary in ev.from:      # chỗ các bản đang nằm trên màn hình, trước khi vẽ lại
			var b := _slot_at(s)
			if b != null and b.has_meta("item_id") and _placed.has("from"):
				(_placed.from as Array).append(b.get_global_rect())
		var def: Resource = Catalog.item(String(ev.id))
		parts.append("Gộp %s lên %d sao!" % [String(def.display_name) if def != null else String(ev.id), int(ev.star)])
		_pending_flash.append(ev)
	last_merge_text = " ".join(parts)


func _flash_merged_slots() -> void:
	if _pending_flash.is_empty() or not is_inside_tree():
		return
	var ev: Dictionary = _pending_flash[-1]      # ghép liền hai nấc: chỉ món cuối còn trên màn hình
	_pending_flash.clear()
	var slot := _slot_at(ev.loc)
	if slot != null:
		Vfx.star_flash(slot, int(ev.star))
		UIFx.spawn_spark_burst(self, slot.get_global_rect().get_center(), UITheme.COLOR_GOLD_BRIGHT, 16)
	Vfx.sfx(&"star_up", 1.15 if int(ev.star) >= 3 else 1.0)
