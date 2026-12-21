extends "res://ui/endless/endless_modal_base.gd"

## Chọn Vũ khí đầu Giai đoạn 1–4: thẻ khung vùng đất thiên nhiên (tối đa 4 thẻ, vừa vặn 1152×648).

signal weapon_chosen(weapon: StringName)

const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

const WEAPON_META := {
	&"Sword": {
		"frame": "forest_sword",
		"role": "Cận Chiến Linh Hoạt",
		"color": Color("#70E8DE"),
		"desc": "• Combo 3 nhát nhanh\n• E: Bão Kiếm\n• Giữ: Sóng kiếm",
	},
	&"Fan": {
		"frame": "forest_swamp",
		"role": "Cơ Động & Khống Chế",
		"color": Color("#6EE7A0"),
		"desc": "• Đẩy quái, phản đạn\n• E: Lốc Xoáy\n• Giữ: Cuồng Phong",
	},
	&"Gun": {
		"frame": "desert",
		"role": "Xạ Thủ Tầm Xa",
		"color": Color("#6CB4FF"),
		"desc": "• Bắn xa, tự ngắm\n• E: Đạn Nổ\n• Giữ: Tia xuyên",
	},
	&"Hammer": {
		"frame": "lava",
		"role": "Đập Nặng & Choáng",
		"color": Color("#FF9D4D"),
		"desc": "• Đòn nặng, hất tung\n• E: Chấn Động 7 nhịp\n• Giữ: Đập tụ lực",
	},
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
	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override(&"separation", 10)
	sub_row.add_child(UIFx._make_wing_divider(true))
	var sub_lbl := make_label("Giai đoạn %d" % stage_no, 13, UITheme.COLOR_GOLD, true, true)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_row.add_child(sub_lbl)
	sub_row.add_child(UIFx._make_wing_divider(false))
	content.add_child(sub_row)

	var vp := get_viewport_rect().size
	if vp.x <= 10.0:
		vp = Vector2(1152, 648)
	var scale_k := clampf(minf(vp.x / 1152.0, vp.y / 648.0), 0.92, 1.24)
	var card_w := roundf((242.0 if choices.size() >= 4 else 274.0) * scale_k)
	var card_h := roundf((392.0 if choices.size() >= 4 else 418.0) * scale_k)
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
		pad.add_theme_constant_override(&"margin_left", roundi(card_w * 0.17))
		pad.add_theme_constant_override(&"margin_right", roundi(card_w * 0.17))
		pad.add_theme_constant_override(&"margin_top", roundi(card_h * 0.125))
		pad.add_theme_constant_override(&"margin_bottom", roundi(card_h * 0.155))
		pick.add_child(pad)

		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override(&"separation", 4)
		pad.add_child(inner)

		var icon_wrap := CenterContainer.new()
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_wrap.custom_minimum_size = Vector2(112, 112) * scale_k
		icon_wrap.add_child(UIFx.make_core_aura(Vector2(112, 112) * scale_k, accent, UITheme.COLOR_GOLD_BRIGHT, 0.36, 0.85))
		icon_wrap.add_child(UIFx.make_diamond_crest(roundf(88.0 * scale_k), accent, UITheme.create_icon(String(w), Vector2(58, 58) * scale_k, accent)))
		inner.add_child(icon_wrap)

		var lbl := make_label(weapon_name(w).to_upper(), roundi(19 * scale_k), UITheme.COLOR_GOLD_BRIGHT, true, true)
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		inner.add_child(lbl)

		var pill_cc := CenterContainer.new()
		pill_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UITheme.make_panel_style(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.22, 0.9), Color(accent.r, accent.g, accent.b, 0.6), 1, 9)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		pill.add_theme_stylebox_override(&"panel", sb)
		var pill_lbl := make_label(String(meta.role), roundi(10.5 * scale_k), accent.lightened(0.2), true, true)
		pill_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		pill.add_child(pill_lbl)
		pill_cc.add_child(pill)
		inner.add_child(pill_cc)

		var desc := make_label(String(meta.desc), roundi(12.0 * scale_k), UITheme.COLOR_TEXT, false)
		inner.add_child(desc)

		# GĐ 1–4: vũ khí chọn ở Giai đoạn này quyết định Boss cuối Giai đoạn (Boss của màn vũ khí đó thuộc về)
		if stage_no <= 4 and run.has_method("boss_name_for_weapon"):
			var boss_cc := CenterContainer.new()
			boss_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var boss_pill := PanelContainer.new()
			boss_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bsb := UITheme.make_panel_style(Color(0.16, 0.04, 0.03, 0.92), Color(0.95, 0.42, 0.3, 0.75), 1, 9)
			bsb.content_margin_left = 9
			bsb.content_margin_right = 9
			bsb.content_margin_top = 2
			bsb.content_margin_bottom = 3
			boss_pill.add_theme_stylebox_override(&"panel", bsb)
			var boss_lbl := make_label("Boss: %s" % String(run.call("boss_name_for_weapon", w)), roundi(11.5 * scale_k),
				Color(1.0, 0.7, 0.58), true, true)
			boss_lbl.name = "Boss_%s" % String(w)
			boss_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			boss_pill.add_child(boss_lbl)
			boss_cc.add_child(boss_pill)
			inner.add_child(boss_cc)
		var fill := Control.new()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(fill)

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
