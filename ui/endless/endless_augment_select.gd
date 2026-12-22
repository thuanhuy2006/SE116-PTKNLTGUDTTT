extends "res://ui/endless/endless_modal_base.gd"

## Màn Chọn 1/3 Lõi Nâng Cấp (GĐ 1–3) HOẶC Chọn 1/3 Echo (GĐ 4–6).
## 3 thẻ dọc: hình, tên, tác dụng (loại Lõi báo bằng màu, không ghi chữ); dưới mỗi thẻ có nút Đổi lại dùng 1 lần.

signal augment_chosen(augment_id: String)
signal echo_chosen(echo_id: String)

const Catalog := preload("res://data/endless/endless_catalog.gd")
const Info := preload("res://ui/endless/shop/smith_shop_info.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

## Đáy vùng chữ của thẻ (đơn vị hình phác): dưới mức này là hoa văn chân khung, chữ đè lên khó đọc
const SAFE_BOTTOM := 498.0
const CAT_COLORS := {"combat": Color("#FF9D6C"), "economy": Color("#FFE066"), "mutation": Color("#D28EFF")}

var _is_echo_mode: bool = false
var _rerolled_slot: int = -1


func _ready() -> void:
	super._ready()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(func() -> void:
		if is_open:
			refresh())


func _detect_echo_mode(run: Node) -> bool:
	var st := int(run.get("state"))
	if "RunState" in run and st == int(run.RunState.SELECT_ECHO):
		return true
	var aug_c: Array = run.get("augment_choices")
	var echo_c: Array = run.get("echo_choices")
	return aug_c.is_empty() and not echo_c.is_empty()


func refresh() -> void:
	var b := begin_board()
	var run := erm()
	if run == null:
		return
	_is_echo_mode = _detect_echo_mode(run)
	kit._sign(b, "Chọn Echo" if _is_echo_mode else "Chọn Lõi", wide.x * 0.5, 26, 470)
	var choices: Array = run.get("echo_choices") if _is_echo_mode else run.get("augment_choices")
	var rerolled: Array = run.get("echo_rerolls_used") if _is_echo_mode else run.get("augment_rerolls_used")
	var n := choices.size()
	var w := kit._v(440, 470)
	var h := 640.0
	var gap := kit._v(36, 74)
	var row := kit._group(b, "Choices", (wide.x - n * w - (n - 1) * gap) * 0.5, 132, 0, 0)
	for i in n:
		var id := String(choices[i])
		var def: Resource = Catalog.echo(id) if _is_echo_mode else Catalog.augment(id)
		var frame_key := "moon_spirit" if _is_echo_mode else (String(def.biome_frame) if def != null and "biome_frame" in def else "forest_swamp")
		var accent: Color = (def.color if def != null else UITheme.COLOR_ECHO_CYAN) if _is_echo_mode else _cat_color(def)
		var col := kit._group(row, "Card_%d" % i, i * (w + gap), 0, w, h + 90)
		var pick := frame_card(col, "Pick_%d" % i, frame_key, accent, Rect2(0, 0, w, h), _on_pick.bind(i), i * 0.28)
		if _is_echo_mode:
			_echo_card(pick, id, def, w)
		else:
			_augment_card(pick, id, def, accent, w)
		_reroll_button(col, i, i < rerolled.size() and bool(rerolled[i]), w * 0.5, h + 22)
		if _rerolled_slot == i:
			UIFx.animate_reroll_flip([pick])
		elif _rerolled_slot < 0:
			UIFx.animate_card_reveal(col, 0.045 * i)
	_rerolled_slot = -1


## Lõi: loại Lõi báo bằng màu tên
func _augment_card(p: Control, id: String, def: Resource, accent: Color, w: float) -> void:
	kit._img(p, &"core", w * 0.5 - 62, 92, 124, 124)
	kit._icon(p, id, w * 0.5 - 35, 119, 70, Kit.CREAM)
	var pad := w * 0.15
	var tw := w - pad * 2.0
	var y := 240.0
	y += kit._para_mid(p, String(def.display_name) if def != null else id, pad, y, tw, 40, accent, 100, true, Kit.FONT_H) + 10.0
	kit._para_mid(p, String(Info.describe_augment(id).effect) if def != null else "", pad, y, tw, 29, Kit.CREAM, SAFE_BOTTOM - y, true)


## Echo đầu vào Ô Chính (tự tung chiêu), các Echo sau vào ô Dự Bị: tác dụng ở ô nó sẽ vào ghi trước, chữ to hơn
func _echo_card(p: Control, id: String, def: Resource, w: float) -> void:
	kit._img(p, StringName(id), w * 0.5 - 56, 74, 112, 112)
	var pad := w * 0.145
	var tw := w - pad * 2.0
	kit._text(p, String(def.display_name) if def != null else id, pad, 198, tw, 48, 38, Kit.CREAM, Kit.FONT_H, Kit.MID, true)
	var active := String(def.active_description).replace("Tự tung mỗi", "Mỗi") if def != null else ""
	var passive := "Dự bị: " + String(Info.describe_echo(id).passive)
	var to_main := String(erm().get("main_echo")) == ""
	var y := 252.0
	y += kit._para_mid(p, active if to_main else passive, pad, y, tw, 27, Kit.CREAM, 146, true) + 8.0
	kit._img(p, &"dash", pad + 20, y, tw - 40, 2)
	y += 8.0
	kit._para_mid(p, passive if to_main else active, pad, y, tw, 23.5, Color("#a9d4f2"), SAFE_BOTTOM - y, true)


func _reroll_button(col: Control, i: int, used: bool, cx: float, y: float) -> void:
	var b := board_button(col, "Reroll_%d" % i, &"btn_teal", Rect2(cx - 104, y, 208, 66), 14.0, _on_reroll.bind(i), not used, &"btn_grey")
	kit._img(b, &"refresh", 24, 15, 34, 34).modulate.a = 0.5 if used else 1.0
	kit._text(b, "Đã đổi" if used else "Đổi lại", 68, 0, 128, 61, 28, Color(Kit.BTN_TEXT, 0.6) if used else Kit.BTN_TEXT, Kit.FONT_H)


static func _cat_color(def: Resource) -> Color:
	return CAT_COLORS.get(String(def.category) if def != null else "combat", UITheme.COLOR_GOLD)


func _on_reroll(i: int) -> void:
	var run := erm()
	if run == null:
		return
	var ok := bool(run.call("reroll_echo_choice", i)) if _is_echo_mode else bool(run.call("reroll_augment_choice", i))
	if ok:
		_rerolled_slot = i
		refresh()
		var card := content.find_child("Pick_%d" % i, true, false) as Control
		if card != null:
			UIFx.spawn_spark_burst(self, card.get_global_rect().get_center(), UITheme.COLOR_GOLD_BRIGHT, 14)


func _on_pick(i: int) -> void:
	var run := erm()
	if run == null:
		return
	var choices: Array = run.get("echo_choices") if _is_echo_mode else run.get("augment_choices")
	if i < 0 or i >= choices.size():
		return
	var id := String(choices[i])
	var ok := bool(run.call("choose_echo", i)) if _is_echo_mode else bool(run.call("choose_augment", i))
	if not ok:
		return
	load("res://entities/endless/endless_vfx_helper.gd").sfx(&"augment")
	close()
	if _is_echo_mode:
		echo_chosen.emit(id)
	else:
		augment_chosen.emit(id)
