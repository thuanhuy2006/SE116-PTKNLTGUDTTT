extends "res://ui/endless/endless_modal_base.gd"

## Chọn Vũ khí đầu Giai đoạn 1–4: thẻ khung vùng đất thiên nhiên (tối đa 4 thẻ, vừa vặn 1152×648).

signal weapon_chosen(weapon: StringName)

const WEAPON_META := {
	&"Sword": {
		"frame": "forest_sword",
		"role": "Cận Chiến Linh Hoạt",
		"color": Color("#70E8DE"),
		"desc": "• Combo 3 nhát nhanh, kết thúc dứt khoát.\n• Skill E: Bão Kiếm xoáy quanh Foxy.\n• Hold: Phóng sóng kiếm khí xuyên tuyến.\n• Mở khóa Tag Trang Bị [Kiếm].",
	},
	&"Fan": {
		"frame": "forest_swamp",
		"role": "Cơ Động & Khống Chế",
		"color": Color("#6EE7A0"),
		"desc": "• Tốc chạy cao, lướt giữ thế chủ động.\n• Skill E: Triệu hồi Lốc Xoáy gom quái.\n• Hold: Thổi Cuồng Phong đẩy xa.\n• Mở khóa Tag Trang Bị [Quạt].",
	},
	&"Gun": {
		"frame": "desert",
		"role": "Xạ Thủ Tầm Xa",
		"color": Color("#6CB4FF"),
		"desc": "• Bắn xa tự khóa mục tiêu (20 viên).\n• Skill E: Bật Đạn Nổ / Đại Bác.\n• Hold: Chùm Kameha xuyên thấu.\n• Mở khóa Tag Trang Bị [Súng].",
	},
	&"Hammer": {
		"frame": "lava",
		"role": "Đập Nặng & Choáng",
		"color": Color("#FF9D4D"),
		"desc": "• Sát thương cao, làm chậm & hất văng.\n• Skill E: Chuỗi Chấn Động 7 nhịp.\n• Hold: Nhảy đập 3 tầng tụ lực.\n• Mở khóa Tag Trang Bị [Búa].",
	},
}


func _ready() -> void:
	super._ready()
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
	title_label.text = "MỞ KHÓA VŨ KHÍ CUỐI CÙNG" if single else "CHỌN VŨ KHÍ ĐỒNG HÀNH"
	content.add_child(make_label("Giai đoạn %d · Mỗi vũ khí sở hữu 3 ô Trang Bị & nhánh Thiên Phú 0–5 riêng" % stage_no, 13, UITheme.COLOR_TEXT_MUTED, true))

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
		for st_name in ["normal", "hover", "pressed", "disabled"]:
			pick.add_theme_stylebox_override(st_name, empty_sb)
		var foc := StyleBoxFlat.new()
		foc.bg_color = Color(0, 0, 0, 0)
		foc.border_color = UITheme.COLOR_GOLD_BRIGHT
		foc.set_border_width_all(2)
		foc.set_corner_radius_all(18)
		pick.add_theme_stylebox_override("focus", foc)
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

		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override(&"margin_left", roundi(card_w * 0.14))
		pad.add_theme_constant_override(&"margin_right", roundi(card_w * 0.14))
		pad.add_theme_constant_override(&"margin_top", roundi(card_h * 0.125))
		pad.add_theme_constant_override(&"margin_bottom", roundi(card_h * 0.155))
		pick.add_child(pad)

		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override(&"separation", 4)
		pad.add_child(inner)

		var icon_wrap := CenterContainer.new()
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_wrap.add_child(UITheme.create_icon(String(w), Vector2(40, 40) * scale_k, accent))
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

		var desc := make_label(String(meta.desc), roundi(11.0 * scale_k), UITheme.COLOR_TEXT, false)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(desc)

		var cta := make_label("✦ BẤM ĐỂ CHỌN ✦", roundi(11.5 * scale_k), UITheme.COLOR_GOLD_BRIGHT, true, true)
		cta.autowrap_mode = TextServer.AUTOWRAP_OFF
		inner.add_child(cta)

		card.add_child(pick)
		row.add_child(card)


func _on_pick(w: StringName) -> void:
	var run := erm()
	if run == null or not bool(run.call("choose_weapon", w)):
		return
	close()
	weapon_chosen.emit(w)
