extends "res://ui/endless/endless_modal_base.gd"

## Chọn Vũ khí đầu Giai đoạn 1–4: tối đa 4 thẻ (vừa 1152×648), mỗi thẻ chỉ có hình, tên, một câu cách đánh, Boss sẽ gặp.

signal weapon_chosen(weapon: StringName)

const UIFx := preload("res://ui/endless/endless_ui_fx.gd")
const SKULL := preload("res://assets/ui/icon-skull.svg")

## Khung = vùng đất của vũ khí (cũng là vùng của Boss đi kèm); `desc` = một câu nói cách đánh.
const WEAPON_META := {
	&"Sword": {"frame": "forest_sword", "color": Color("#9BE87A"), "desc": "Áp sát, chém nhanh"},
	&"Fan": {"frame": "desert", "color": Color("#FFD36E"), "desc": "Đẩy quái, phản đạn"},
	&"Gun": {"frame": "forest_swamp", "color": Color("#6EE0D0"), "desc": "Bắn xa, tự ngắm"},
	&"Hammer": {"frame": "lava", "color": Color("#FF9D4D"), "desc": "Đòn nặng, hất tung"},
}


func _ready() -> void:
	super._ready()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(func() -> void:
		if is_open:
			refresh())


func refresh() -> void:
	var b := begin_board()
	var run := erm()
	if run == null:
		return
	var choices: Array = run.get("weapon_choices")
	var n := choices.size()
	var w := 372.0
	var h := 640.0
	var gap := kit._v(20, 30)
	dress_board(b, "Vũ khí mới" if n == 1 else "Chọn vũ khí", 44, (n * w + (n - 1) * gap) * 0.5)
	var row := kit._group(b, "Choices", (wide.x - n * w - (n - 1) * gap) * 0.5, 178, 0, 0)
	for i in n:
		var id := StringName(String(choices[i]))
		var meta: Dictionary = WEAPON_META.get(id, WEAPON_META[&"Sword"])
		var card := kit._group(row, "Card_%s" % id, i * (w + gap), 0, w, h)
		var pick := frame_card(card, "Pick_%s" % id, String(meta.frame), meta.color, Rect2(0, 0, w, h), _on_pick.bind(id), i * 0.22)
		_painting(pick, String(id).to_lower(), w, i)
		kit._text(pick, weapon_name(id), 50, 372, w - 100, 66, 56, meta.color, Kit.FONT_H, Kit.MID, true)
		kit._text(pick, String(meta.desc), 50, 434, w - 100, 40, 27, Kit.CREAM, Kit.FONT_S, Kit.MID, true)
		# GĐ 1–4: vũ khí chọn ở Giai đoạn này quyết định Boss cuối Giai đoạn (đầu lâu + tên)
		if int(run.get("stage")) <= 4 and run.has_method("boss_name_for_weapon"):
			_boss_tag(pick, id, String(run.call("boss_name_for_weapon", id)), w)
		UIFx.animate_card_reveal(card, 0.04 * i)


## Tranh hai lớp: Boss phập phồng phía sau, Foxy cầm vũ khí nhấp nhô phía trước (hơi lấn ra khung); chỉ vào thẻ thì Foxy tiến lên.
func _painting(pick: Button, id: String, w: float, i: int) -> void:
	var back := kit._art(pick, "card_" + id, 14, 44, w - 28)
	idle(back, "scale", Vector2.ONE, Vector2(1.035, 1.035), 2.6 + i * 0.2)
	var holder := kit._group(pick, "Hero", 0, 0, w, 420)
	holder.pivot_offset = holder.size * Vector2(0.5, 0.8)
	var hero := kit._art(holder, "hero_" + id, 0, 38, w)
	idle(hero, "position:y", hero.position.y + 3.0 * kit.k, hero.position.y - 4.0 * kit.k, 1.3 + i * 0.12)
	holder.scale = Vector2(0.8, 0.8)
	holder.modulate.a = 0.0
	var tw := holder.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.34).set_delay(0.1 + 0.07 * i)
	tw.tween_property(holder, "modulate:a", 1.0, 0.16).set_delay(0.1 + 0.07 * i)
	pick.mouse_entered.connect(_lean.bind(holder, 1.07))
	pick.mouse_exited.connect(_lean.bind(holder, 1.0))


func _lean(holder: Control, s: float) -> void:
	holder.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(holder, "scale", Vector2(s, s), 0.18)


func _boss_tag(pick: Control, id: StringName, boss: String, w: float) -> void:
	var tw := minf(Kit.FONT_S.get_string_size(boss, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * 0.25 + 4.0, w - 130.0)
	var pw := tw + 78.0
	var x := (w - pw) * 0.5
	kit._panel(pick, &"btn_red", x, 482, pw, 48, 14)
	kit._pic(pick, SKULL, x + 18, 491, 27)
	kit._text(pick, boss, x + 54, 482, tw, 44, 25, Kit.BTN_TEXT, Kit.FONT_S).name = "Boss_%s" % id


func _on_pick(w: StringName) -> void:
	var run := erm()
	if run == null or not bool(run.call("choose_weapon", w)):
		return
	close()
	weapon_chosen.emit(w)
