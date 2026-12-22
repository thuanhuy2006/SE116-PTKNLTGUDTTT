extends "res://ui/endless/endless_modal_base.gd"

## Chọn Vũ khí đầu Giai đoạn 1–4: tối đa 4 thẻ (vừa 1152×648), mỗi thẻ chỉ có hình, tên, một câu cách đánh, Boss sẽ gặp.

signal weapon_chosen(weapon: StringName)

const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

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
	clear_children(content)
	var run := erm()
	if run == null:
		return
	var choices: Array = run.get("weapon_choices")
	var single := choices.size() == 1
	var stage_no := int(run.get("stage"))
	title_label.text = "MỞ KHÓA VŨ KHÍ" if single else "CHỌN VŨ KHÍ"
	UIFx.ensure_modal_backdrop(self, Color(0.24, 0.72, 0.68), "arcane_gold")
	var vp := get_viewport_rect().size
	if vp.x <= 10.0:
		vp = Vector2(1152, 648)
	var scale_k := clampf(minf(vp.x / 1152.0, vp.y / 648.0), 0.92, 1.24)
	var card_w := roundf((262.0 if choices.size() >= 4 else 290.0) * scale_k)
	var card_h := roundf((424.0 if choices.size() >= 4 else 450.0) * scale_k)
	var gap := roundi((14.0 if choices.size() >= 4 else 22.0) * scale_k)

	var row := make_row(gap)
	row.name = "Choices"
	content.add_child(row)

	var w_idx := 0
	for raw_w in choices:
		var w := StringName(String(raw_w))
		var meta: Dictionary = WEAPON_META.get(w, WEAPON_META[&"Sword"])
		var accent: Color = meta.color

		var card := VBoxContainer.new()
		card.name = "Card_%s" % String(w)
		card.alignment = BoxContainer.ALIGNMENT_CENTER

		var pick := Button.new()
		pick.name = "Pick_%s" % String(w)
		pick.custom_minimum_size = Vector2(card_w, card_h)
		pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_sb := StyleBoxEmpty.new()
		for st_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			pick.add_theme_stylebox_override(st_name, empty_sb)
		pick.pressed.connect(_on_pick.bind(w))
		pick.mouse_entered.connect(func() -> void: pick.modulate = Color(1.08, 1.07, 1.02))
		pick.mouse_exited.connect(func() -> void: pick.modulate = Color.WHITE)

		var frame_tex := TextureRect.new()
		frame_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame_tex.stretch_mode = TextureRect.STRETCH_SCALE
		frame_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame_tex.texture = UITheme.frame_texture(String(meta.frame))
		pick.add_child(frame_tex)

		var sheen_mat := UIFx.add_framed_card_fx(pick, String(meta.frame), accent, card_w, card_h, float(w_idx) * 0.22)
		UIFx.attach_card_hover(pick, sheen_mat, 0.30, 0.72)

		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override(&"margin_left", roundi(card_w * 0.12))
		pad.add_theme_constant_override(&"margin_right", roundi(card_w * 0.12))
		pad.add_theme_constant_override(&"margin_top", roundi(card_h * 0.125))
		pad.add_theme_constant_override(&"margin_bottom", roundi(card_h * 0.155))
		pick.add_child(pad)

		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override(&"separation", 4)
		pad.add_child(inner)

		var icon_wrap := CenterContainer.new()
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_wrap.custom_minimum_size = Vector2(136, 136) * scale_k
		icon_wrap.add_child(UIFx.make_core_aura(Vector2(136, 136) * scale_k, accent, UITheme.COLOR_GOLD_BRIGHT, 0.36, 0.85))
		icon_wrap.add_child(UIFx.make_diamond_crest(roundf(108.0 * scale_k), accent, UITheme.create_icon(String(w), Vector2(72, 72) * scale_k, accent)))
		inner.add_child(icon_wrap)

		var lbl := make_label(weapon_name(w), roundi(30 * scale_k), UITheme.COLOR_GOLD_BRIGHT, true, true)
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		inner.add_child(lbl)

		var desc := make_label(String(meta.desc), roundi(21.0 * scale_k), UITheme.COLOR_TEXT, true)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(desc)

		# GĐ 1–4: vũ khí chọn ở Giai đoạn này quyết định Boss cuối Giai đoạn (Boss của màn vũ khí đó thuộc về)
		if stage_no <= 4 and run.has_method("boss_name_for_weapon"):
			var boss_cc := CenterContainer.new()
			boss_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var boss_pill := PanelContainer.new()
			boss_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bsb := UITheme.make_panel_style(Color(0.16, 0.04, 0.03, 0.92), Color(0.95, 0.42, 0.3, 0.75), 1, 9)
			bsb.content_margin_left = 6
			bsb.content_margin_right = 6
			bsb.content_margin_top = 2
			bsb.content_margin_bottom = 3
			boss_pill.add_theme_stylebox_override(&"panel", bsb)
			var boss_lbl := make_label("Boss %s" % String(run.call("boss_name_for_weapon", w)), roundi(17 * scale_k),
				Color(1.0, 0.7, 0.58), true, true)
			boss_lbl.name = "Boss_%s" % String(w)
			boss_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			boss_pill.add_child(boss_lbl)
			boss_cc.add_child(boss_pill)
			inner.add_child(boss_cc)
		card.add_child(pick)
		row.add_child(card)
		UIFx.animate_card_reveal(card, 0.04 * float(w_idx))
		w_idx += 1


func _on_pick(w: StringName) -> void:
	var run := erm()
	if run == null or not bool(run.call("choose_weapon", w)):
		return
	close()
	weapon_chosen.emit(w)
