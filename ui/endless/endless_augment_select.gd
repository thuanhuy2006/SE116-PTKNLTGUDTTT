extends "res://ui/endless/endless_modal_base.gd"

## Màn Chọn 1/3 Lõi Nâng Cấp (GĐ 1–3) HOẶC Chọn 1/3 Echo (GĐ 4–6).
## 3 thẻ dọc khung viền thiên nhiên lồng ghép (đầm lầy, sa mạc, dung nham, hoặc nguyệt ảnh cho Echo)
## kèm nút Đổi Lại (1/1) riêng dưới chân từng thẻ.

signal augment_chosen(augment_id: String)
signal echo_chosen(echo_id: String)

const Catalog := preload("res://data/endless/endless_catalog.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

const CAT_LABELS := {
	"combat": {"text": "Chiến Đấu", "color": Color("#FF9D6C")},
	"economy": {"text": "Kinh Tế", "color": Color("#FFE066")},
	"mutation": {"text": "Đột Biến", "color": Color("#D28EFF")},
}

var _is_echo_mode: bool = false
var _rerolled_slot: int = -1


func _ready() -> void:
	super._ready()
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
	clear_children(content)
	var run := erm()
	if run == null:
		return
	_is_echo_mode = _detect_echo_mode(run)
	var stage_no := int(run.get("stage"))
	if _is_echo_mode:
		title_label.text = "CHỌN LINH ẢNH ECHO"
	else:
		title_label.text = "CHỌN MỘT NÂNG CẤP"

	var backdrop_col := Color(0.24, 0.72, 0.96) if _is_echo_mode else Color(0.18, 0.78, 0.62)
	UIFx.ensure_modal_backdrop(self, backdrop_col, "moon_spirit" if _is_echo_mode else "arcane_gold")

	var sub_text := (
		"Giai đoạn %d · Echo đầu vào Ô Chính [Q]" % stage_no
		if _is_echo_mode else
		"Giai đoạn %d" % stage_no
	)
	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override(&"separation", 10)
	sub_row.add_child(UIFx._make_wing_divider(true))
	var sub_lbl := make_label(sub_text, 13, UITheme.COLOR_GOLD, true, true)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_row.add_child(sub_lbl)
	sub_row.add_child(UIFx._make_wing_divider(false))
	content.add_child(sub_row)

	var vp := get_viewport_rect().size
	if vp.x <= 10.0:
		vp = Vector2(1152, 648)
	var scale_k := clampf(minf(vp.x / 1152.0, vp.y / 648.0), 0.92, 1.24)
	var card_w := roundf(276.0 * scale_k)
	var card_h := roundf(414.0 * scale_k)
	var gap := roundi(22.0 * scale_k)

	var row := make_row(gap)
	row.name = "Choices"
	content.add_child(row)

	var choices: Array = run.get("echo_choices") if _is_echo_mode else run.get("augment_choices")
	var rerolled: Array = run.get("echo_rerolls_used") if _is_echo_mode else run.get("augment_rerolls_used")

	for i in choices.size():
		var id := String(choices[i])
		var col := VBoxContainer.new()
		col.name = "Card_%d" % i
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override(&"separation", 8)

		var pick := Button.new()
		pick.name = "Pick_%d" % i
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
		pick.pressed.connect(_on_pick.bind(i))
		pick.mouse_entered.connect(func() -> void: pick.modulate = Color(1.08, 1.07, 1.02))
		pick.mouse_exited.connect(func() -> void: pick.modulate = Color.WHITE)

		var def: Resource = Catalog.echo(id) if _is_echo_mode else Catalog.augment(id)
		var frame_key := "moon_spirit" if _is_echo_mode else (String(def.biome_frame) if def != null and "biome_frame" in def else "forest_swamp")
		var accent: Color = (def.color if def != null else UITheme.COLOR_ECHO_CYAN) if _is_echo_mode else Color(CAT_LABELS.get(String(def.category) if def != null else "combat", {"color": UITheme.COLOR_GOLD}).color)

		var frame_tex := TextureRect.new()
		frame_tex.name = "FrameTexture"
		frame_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame_tex.stretch_mode = TextureRect.STRETCH_SCALE
		frame_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame_tex.texture = UITheme.frame_texture(frame_key)
		pick.add_child(frame_tex)

		var sheen_mat := UIFx.add_framed_card_fx(pick, frame_key, accent, card_w, card_h, float(i) * 0.28)
		UIFx.attach_card_hover(pick, sheen_mat, 0.32, 0.74)

		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override(&"margin_left", roundi(card_w * 0.14))
		pad.add_theme_constant_override(&"margin_right", roundi(card_w * 0.14))
		pad.add_theme_constant_override(&"margin_top", roundi(card_h * (0.11 if _is_echo_mode else 0.125)))
		pad.add_theme_constant_override(&"margin_bottom", roundi(card_h * (0.125 if _is_echo_mode else 0.145)))
		pick.add_child(pad)

		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.alignment = BoxContainer.ALIGNMENT_BEGIN
		inner.add_theme_constant_override(&"separation", 4 if _is_echo_mode else 6)
		pad.add_child(inner)

		if _is_echo_mode:
			_populate_echo_card(inner, id, def, scale_k)
		else:
			_populate_augment_card(inner, id, def, scale_k)

		col.add_child(pick)

		var used := i < rerolled.size() and bool(rerolled[i])
		var reroll := _make_reroll_button(used, scale_k)
		reroll.name = "Reroll_%d" % i
		reroll.pressed.connect(_on_reroll.bind(i))
		col.add_child(reroll)
		row.add_child(col)
		if _rerolled_slot == i:
			UIFx.animate_reroll_flip([pick])
		elif _rerolled_slot < 0:
			UIFx.animate_card_reveal(col, 0.045 * float(i))
	_rerolled_slot = -1


func _populate_augment_card(inner: VBoxContainer, id: String, def: Resource, scale_k: float) -> void:
	var cat := String(def.category) if def != null else "combat"
	var badge_info: Dictionary = CAT_LABELS.get(cat, {"text": "Nâng Cấp", "color": UITheme.COLOR_GOLD})
	var accent: Color = badge_info.color

	var icon_wrap := CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.custom_minimum_size = Vector2(88, 88) * scale_k
	icon_wrap.add_child(UIFx.make_core_aura(Vector2(88, 88) * scale_k, accent, UITheme.COLOR_GOLD_BRIGHT, 0.42, 0.88))
	icon_wrap.add_child(UIFx.make_diamond_crest(roundf(62.0 * scale_k), accent, UITheme.create_icon(id, Vector2(34, 34) * scale_k, accent)))
	inner.add_child(icon_wrap)

	var title_lbl := make_label((String(def.display_name) if def != null else id).to_upper(), roundi(16 * scale_k), UITheme.COLOR_GOLD_BRIGHT, true, true)
	title_lbl.add_theme_font_override(&"font", UITheme.bold_font())
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(title_lbl)

	inner.add_child(_make_pill(String(badge_info.text), accent))

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(accent.r, accent.g, accent.b, 0.35)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sep)

	var desc := make_label(String(def.description) if def != null else "", roundi(12.5 * scale_k), UITheme.COLOR_TEXT, true)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(desc)


func _populate_echo_card(inner: VBoxContainer, id: String, def: Resource, scale_k: float) -> void:
	var accent: Color = def.color if def != null else UITheme.COLOR_ECHO_CYAN

	var icon_wrap := CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.custom_minimum_size = Vector2(68, 68) * scale_k
	icon_wrap.add_child(UIFx.make_core_aura(Vector2(68, 68) * scale_k, accent, UITheme.COLOR_GOLD_BRIGHT, 0.48, 0.92))
	icon_wrap.add_child(UIFx.make_diamond_crest(roundf(50.0 * scale_k), accent, UITheme.create_icon(id, Vector2(28, 28) * scale_k, accent)))
	inner.add_child(icon_wrap)

	var title_lbl := make_label((String(def.display_name) if def != null else id).to_upper(), roundi(15 * scale_k), UITheme.COLOR_GOLD_BRIGHT, true, true)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	inner.add_child(title_lbl)

	var hint_text := String(def.weapon_hint) if def != null else "Echo"
	inner.add_child(_make_pill("Hệ " + hint_text, accent))

	var q_body := String(def.active_description) if def != null else ""
	q_body = q_body.trim_prefix("[Q] ")
	var box_q := _make_skill_box("CHỦ ĐỘNG [Q]", q_body, Color(0.08, 0.16, 0.24, 0.85), UITheme.COLOR_ECHO_CYAN, roundi(10.0 * scale_k))
	inner.add_child(box_q)

	var p_body := String(def.passive_description) if def != null else ""
	p_body = p_body.trim_prefix("[Dự bị] ")
	var box_p := _make_skill_box("DỰ BỊ [BỊ ĐỘNG]", p_body, Color(0.14, 0.12, 0.08, 0.85), UITheme.COLOR_GOLD, roundi(10.0 * scale_k))
	inner.add_child(box_p)


func _make_skill_box(heading: String, body: String, bg: Color, border: Color, font_sz: int) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UITheme.make_panel_style(bg, Color(border.r, border.g, border.b, 0.55), 1, 6)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override(&"panel", sb)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override(&"separation", 2)
	var h := make_label(heading, maxi(font_sz - 1, 9), border, false, true)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := make_label(body, font_sz, UITheme.COLOR_TEXT, false)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(h)
	vb.add_child(b)
	pc.add_child(vb)
	return pc


func _make_pill(text: String, col: Color) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UITheme.make_panel_style(Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9), Color(col.r, col.g, col.b, 0.65), 1, 10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override(&"panel", sb)
	var l := make_label(text, 11, col.lightened(0.25), true, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	cc.add_child(pc)
	return cc


func _make_reroll_button(used: bool, scale_k: float) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(roundf(166.0 * scale_k), roundf(36.0 * scale_k))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.disabled = used
	btn.text = "    ĐÃ ĐỔI  0/1" if used else "    ĐỔI LẠI  1/1"
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if used else Control.CURSOR_POINTING_HAND
	UITheme.apply_button_styles(btn, Color(0.26, 0.19, 0.08, 0.96), UITheme.COLOR_GOLD, 6)
	btn.add_theme_font_size_override(&"font_size", roundi(13 * scale_k))
	var dice := UITheme.create_icon("dice", Vector2(18, 18), Color(0.6, 0.6, 0.6, 0.6) if used else UITheme.COLOR_GOLD_BRIGHT)
	dice.position = Vector2(14, roundf(9.0 * scale_k))
	btn.add_child(dice)
	return btn


func _on_reroll(i: int) -> void:
	var run := erm()
	if run == null:
		return
	var ok := bool(run.call("reroll_echo_choice", i)) if _is_echo_mode else bool(run.call("reroll_augment_choice", i))
	if ok:
		_rerolled_slot = i
		refresh()
		var card := content.get_node_or_null("Choices/Card_%d/Pick_%d" % [i, i]) as Control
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
