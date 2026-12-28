class_name EndlessWeaponSelect
extends EndlessModalBase

## Chọn Vũ khí đầu Giai đoạn 1–4: tối đa 4 thẻ (vừa 1152×648), mỗi thẻ chỉ có vũ khí tung đòn, tên, một câu cách đánh, chân dung Boss sẽ gặp.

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
		_weapon(pick, String(id).to_lower(), w, i)
		kit._text(pick, weapon_name(id), 50, 372, w - 100, 66, 58, meta.color, Kit.FONT_H, Kit.MID, true)
		kit._text(pick, String(meta.desc), 46, 438, w - 92, 40, 27, Kit.CREAM, Kit.FONT_S, Kit.MID, true)
		# GĐ 1–4: vũ khí chọn ở Giai đoạn này quyết định Boss cuối Giai đoạn – chỉ chân dung, không ghi tên
		if int(run.get("stage")) <= 4 and run.has_method("boss_of_weapon"):
			_boss_medal(pick, id, String(run.call("boss_of_weapon", id)), w * 0.5, 552)
		UIFx.animate_card_reveal(card, 0.04 * i)


## Vũ khí thật phóng to, lấn ra khỏi khung, trên lớp hiệu ứng đòn đánh; lúc hiện ra và khi chỉ vào thẻ thì tung đòn riêng.
func _weapon(pick: Button, id: String, w: float, i: int) -> void:
	var burst := kit._art(pick, "burst_" + id, w * 0.5 - 212, -16, 424)
	idle(burst, "modulate:a", 1.0, 0.78, 1.1 + i * 0.1)
	var holder := kit._group(pick, "Hero", w * 0.5 - 212, -16, 424, 424)
	var art := kit._art(holder, "weapon_" + id, 0, 0, 424)
	idle(art, "position:y", 3.0 * kit.k, -4.0 * kit.k, 1.4 + i * 0.13)
	_strike(holder, burst, id, 0.12 + 0.09 * i)
	pick.mouse_entered.connect(_strike.bind(holder, burst, id, 0.0))


## Kiếm vung lên, Quạt xòe ra, Súng giật, Búa nện xuống làm rung thẻ.
func _strike(holder: Control, burst: Control, id: String, delay: float) -> void:
	if holder.has_meta(&"tw") and (holder.get_meta(&"tw") as Tween).is_running():
		return
	var home := Vector2(holder.get_meta(&"home", holder.position))
	holder.set_meta(&"home", home)
	var k := kit.k
	# tâm xoay (theo tỉ lệ tranh), dời, góc, độ xòe lúc bắt đầu, thời gian
	var m: Array = {"sword": [Vector2(0.12, 0.88), Vector2(-20, 24), 48.0, 1.0, 0.24], "fan": [Vector2(0.44, 0.72), Vector2.ZERO, 26.0, 0.12, 0.3],
		"gun": [Vector2(0.2, 0.62), Vector2(-26, 12), -13.0, 1.0, 0.26], "hammer": [Vector2(0.14, 0.1), Vector2(-10, -46), -62.0, 1.0, 0.18]}[id]
	holder.pivot_offset = holder.size * (m[0] as Vector2)
	holder.position = home + (m[1] as Vector2) * k
	holder.rotation_degrees = m[2]
	holder.scale = Vector2(m[3], 1.0)
	var slam := id == "hammer"
	burst.scale = Vector2(0.55, 0.55)
	var tw := holder.create_tween().set_parallel().set_ease(Tween.EASE_IN if slam else Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD if slam else Tween.TRANS_BACK)
	holder.set_meta(&"tw", tw)
	for p: Array in [["position", home], ["rotation_degrees", 0.0], ["scale", Vector2.ONE]]:
		tw.tween_property(holder, p[0], p[1], m[4]).set_delay(delay)
	tw.tween_property(burst, "scale", Vector2.ONE, 0.26).set_delay(delay + (0.17 if slam else 0.03)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if slam:
		for q in 5:
			tw.tween_property(holder, "position", home + (Vector2(5 - q, (4 - q) * (1 if q % 2 == 0 else -1) * 1.6) * k if q < 4 else Vector2.ZERO), 0.035).set_delay(delay + 0.18 + q * 0.035)


## Chân dung Boss trong khung vàng, kèm đầu lâu nhỏ.
func _boss_medal(pick: Control, id: StringName, boss: String, cx: float, cy: float) -> void:
	if not ResourceLoader.exists("res://assets/ui/endless/art/boss_%s.webp" % boss):
		return
	kit._pic(pick, UI_GLOW, cx - 108, cy - 108, 216)
	kit._art(pick, "boss_" + boss, cx - 66, cy - 66, 132).name = "Boss_%s" % id
	kit._img(pick, &"price", cx + 28, cy + 24, 46, 46)
	kit._pic(pick, SKULL, cx + 38, cy + 34, 26)


func _on_pick(w: StringName) -> void:
	var run := erm()
	if run == null or not bool(run.call("choose_weapon", w)):
		return
	close()
	weapon_chosen.emit(w)
