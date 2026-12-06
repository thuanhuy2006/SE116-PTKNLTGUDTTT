extends PanelContainer

## Thẻ xem chi tiết Trang bị / Chỉ số / Thiên phú kiểu ĐTCL × Chiến Tranh Tiền Tệ × Liên Minh Huyền Thoại:
## - Đầu thẻ: Icon + Tên + Sao hiện tại + Phẩm chất + Tag + Giá (Mua / Bán).
## - Chỉ số nền & Nội tại: Hiển thị dải 3 mốc (1★ / 2★ / 3★) và tô xanh ngọc (#4CE898) đúng mốc sao đang có.

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")

const HEX_ACTIVE := "#4CE898"
const HEX_DIM := "#7B909D"
const HEX_SEP := "#4D626E"
const HEX_LABEL := "#E2DAC6"
const HEX_GOLD := "#FFE27A"
const HEX_WARN := "#FFAA4C"
const HEX_CYAN := "#6BE5FF"

const STAT_META := {
	"max_hp": {"label": "Máu Tối Đa", "pct": false},
	"atk_pct": {"label": "Tấn Công", "pct": true},
	"atk_speed_pct": {"label": "Tốc Độ Đánh", "pct": true},
	"move_speed_pct": {"label": "Tốc Độ Chạy", "pct": true},
	"crit_rate": {"label": "Tỉ Lệ Chí Mạng", "pct": true},
	"crit_dmg": {"label": "Sát Thương Chí Mạng", "pct": true},
}

var _sheen_rect: ColorRect
var _vbox: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	clip_contents = true
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	custom_minimum_size = Vector2(318, 0)
	z_index = 120


func _ready() -> void:
	_ensure_skeleton()


func _ensure_skeleton() -> void:
	if _vbox != null:
		return
	var sb := UITheme.make_panel_style(Color(0.024, 0.062, 0.094, 0.97), UITheme.COLOR_GOLD, 2, 10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override(&"panel", sb)

	_sheen_rect = ColorRect.new()
	_sheen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheen_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheen_rect.color = Color(0.18, 0.68, 0.62, 0.07)
	add_child(_sheen_rect)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override(&"margin_left", 12)
	pad.add_theme_constant_override(&"margin_right", 12)
	pad.add_theme_constant_override(&"margin_top", 10)
	pad.add_theme_constant_override(&"margin_bottom", 10)
	add_child(pad)

	_vbox = VBoxContainer.new()
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_theme_constant_override(&"separation", 7)
	pad.add_child(_vbox)


func _reset_body(border_col: Color) -> void:
	_ensure_skeleton()
	var sb := get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	sb.border_color = border_col
	add_theme_stylebox_override(&"panel", sb)
	_sheen_rect.color = Color(border_col.r, border_col.g, border_col.b, 0.08)
	for c in _vbox.get_children():
		_vbox.remove_child(c)
		c.queue_free()


func show_item(
	item_id: String,
	star: int,
	options: Dictionary = {}
) -> void:
	var def: Resource = Catalog.item(item_id)
	var rarity := int(def.rarity) if def != null else 0
	var rcol := UITheme.rarity_color(rarity)
	var clamped_star := clampi(star, 1, Rules.MAX_STAR)
	var active_idx := clamped_star - 1
	var from_shop := bool(options.get("from_shop", false))
	var tag_mismatch := bool(options.get("tag_mismatch", false))
	var echo_mode := String(options.get("echo_mode", "")) # "" | "defensive" | "offensive"
	var gold_val := int(options.get("gold_value", int(def.cost) if def != null else 3))
	var gold_label := ("Mua %dG" if from_shop else "+%dG") % gold_val

	var border := Color("#FF9D4D") if tag_mismatch else rcol
	_reset_body(border)

	# 1. Đầu thẻ: Icon + Tên + Sao + Phẩm chất + Tag + Giá Vàng
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 10)
	_vbox.add_child(head)

	var icon_box := PanelContainer.new()
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.custom_minimum_size = Vector2(52, 52)
	var isb := UITheme.make_panel_style(Color(rcol.r * 0.14 + 0.02, rcol.g * 0.14 + 0.04, rcol.b * 0.14 + 0.06, 0.96), rcol, 2, 8)
	isb.content_margin_left = 4
	isb.content_margin_right = 4
	isb.content_margin_top = 4
	isb.content_margin_bottom = 4
	icon_box.add_theme_stylebox_override(&"panel", isb)
	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_cc.add_child(UITheme.create_icon(item_id, Vector2(40, 40), rcol))
	icon_box.add_child(icon_cc)
	head.add_child(icon_box)

	var title_vb := VBoxContainer.new()
	title_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override(&"separation", 2)
	head.add_child(title_vb)

	var top_title_row := HBoxContainer.new()
	top_title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_title_row.add_theme_constant_override(&"separation", 6)
	title_vb.add_child(top_title_row)

	var name_lbl := _make_plain_label(
		String(def.display_name) if def != null else item_id,
		14, rcol.lightened(0.45), true
	)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_title_row.add_child(name_lbl)

	var price_pill := _make_badge_pill(gold_label, UITheme.COLOR_GOLD_BRIGHT, true)
	top_title_row.add_child(price_pill)

	var meta_row := HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_theme_constant_override(&"separation", 6)
	title_vb.add_child(meta_row)

	var star_bb := "[color=%s]%s[/color]" % [HEX_GOLD, "★".repeat(clamped_star)]
	if clamped_star < Rules.MAX_STAR:
		star_bb += "[color=#3C4E59]%s[/color]" % "★".repeat(Rules.MAX_STAR - clamped_star)
	var star_rtl := _make_bbcode_label(star_bb, 12, false)
	star_rtl.fit_content = true
	star_rtl.autowrap_mode = TextServer.AUTOWRAP_OFF
	meta_row.add_child(star_rtl)

	meta_row.add_child(_make_badge_pill(UITheme.rarity_name(rarity), rcol))
	var tag_str := String(def.tags[0]) if def != null and not def.tags.is_empty() else "universal"
	var tinfo := UITheme.tag_label_and_color(tag_str)
	meta_row.add_child(_make_badge_pill(String(tinfo.text), tinfo.color))

	_vbox.add_child(_make_divider(Color(rcol.r, rcol.g, rcol.b, 0.42)))

	# 2. Chỉ số nền với dải 1★ / 2★ / 3★ tô xanh mốc đang sở hữu
	if def != null and def.base_stats is Dictionary and not def.base_stats.is_empty():
		_vbox.add_child(_make_plain_label("CHỈ SỐ CƠ BẢN (1★ / 2★ / 3★)", 10, UITheme.COLOR_GOLD, true))
		var stat_lines: Array[String] = []
		for stat_key in def.base_stats:
			var k_str := String(stat_key)
			var meta: Dictionary = STAT_META.get(k_str, {"label": k_str, "pct": false})
			var base_v := float(def.base_stats[stat_key])
			var tiers: Array = [
				base_v * float(Rules.STAR_MULTS[0]),
				base_v * float(Rules.STAR_MULTS[1]),
				base_v * float(Rules.STAR_MULTS[2]),
			]
			var scaled := fmt_tier_values(tiers, active_idx, bool(meta.pct), "+")
			stat_lines.append("[color=%s]• %s:[/color] %s" % [HEX_LABEL, String(meta.label), scaled])
		_vbox.add_child(_make_bbcode_label("\n".join(stat_lines), 12))

	# 3. Nội tại chi tiết theo dải sao kiểu LoL
	if def != null:
		var passive_hdr := "NỘI TẠI" if tag_str == "universal" else "NỘI TẠI [%s]" % String(tinfo.text).to_upper()
		_vbox.add_child(_make_plain_label(passive_hdr, 10, tinfo.color, true))
		var eff_bb := _format_item_effect_bbcode(def, active_idx)
		_vbox.add_child(_make_bbcode_label(eff_bb, 12))

	# 4. Cảnh báo ngữ cảnh (Lệch Tag / Echo 50% / Echo [Q])
	if tag_mismatch:
		_vbox.add_child(_make_callout_box(
			"⚠ LỆCH TAG: Chỉ nhận chỉ số nền, không kích hoạt nội tại [%s]!" % String(tinfo.text),
			Color("#FF9D4D")
		))
	elif echo_mode == "defensive":
		_vbox.add_child(_make_callout_box(
			"❖ Lắp trên Echo: Truyền 50% chỉ số phòng hộ sang Foxy.",
			Color("#6BE5FF")
		))
	elif echo_mode == "offensive":
		_vbox.add_child(_make_callout_box(
			"❖ Lắp trên Echo: Kích hoạt hiệu ứng khi Echo [Q] ra đòn.",
			Color("#6BE5FF")
		))

	# 5. Chân thẻ: Gợi ý gộp sao / thao tác nhanh
	var foot_txt := ""
	var foot_col := UITheme.COLOR_TEXT_MUTED
	if from_shop:
		var own_count := int(options.get("own_count", 0))
		if own_count >= 2:
			foot_txt = "★↑ Đã có %d bản — mua để tự hợp nhất lên 2★!" % own_count
			foot_col = UITheme.COLOR_GOLD_BRIGHT
		elif own_count == 1:
			foot_txt = "Đã có 1 bản (cần 3 bản để tự hợp nhất lên 2★)"
			foot_col = UITheme.COLOR_GOLD
		else:
			foot_txt = "Gộp 3×1★ → 2★ (×1,8) → 3★ (×3,0)"
	else:
		if bool(options.get("editable", true)):
			foot_txt = "Kéo xuống Shop hoặc Chuột phải để bán (+%dG)" % gold_val
	if foot_txt != "":
		_vbox.add_child(_make_divider(Color(0.35, 0.45, 0.50, 0.35)))
		_vbox.add_child(_make_plain_label(foot_txt, 11, foot_col, from_shop and int(options.get("own_count", 0)) >= 2))


func show_stat_offer(def: Resource, rarity: int, cost: int, sold: bool) -> void:
	var rcol := UITheme.rarity_color(rarity)
	_reset_body(rcol)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 10)
	_vbox.add_child(head)

	var sid := String(def.id) if def != null else ""
	var icon_box := PanelContainer.new()
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.custom_minimum_size = Vector2(48, 48)
	var isb := UITheme.make_panel_style(Color(rcol.r * 0.14 + 0.02, rcol.g * 0.14 + 0.04, rcol.b * 0.14 + 0.06, 0.96), rcol, 2, 8)
	icon_box.add_theme_stylebox_override(&"panel", isb)
	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_cc.add_child(UITheme.create_icon(sid, Vector2(36, 36), rcol))
	icon_box.add_child(icon_cc)
	head.add_child(icon_box)

	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override(&"separation", 2)
	head.add_child(tvb)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := _make_plain_label(String(def.display_name) if def != null else sid, 14, rcol.lightened(0.42), true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(nm)
	top_r.add_child(_make_badge_pill("ĐÃ MUA" if sold else "Mua %dG" % cost, UITheme.COLOR_TEXT_MUTED if sold else UITheme.COLOR_GOLD_BRIGHT, true))
	tvb.add_child(top_r)

	var meta_r := HBoxContainer.new()
	meta_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_r.add_theme_constant_override(&"separation", 6)
	meta_r.add_child(_make_badge_pill("Thẻ Chỉ Số", Color("#79F2A8")))
	meta_r.add_child(_make_badge_pill(UITheme.rarity_name(rarity), rcol))
	tvb.add_child(meta_r)

	_vbox.add_child(_make_divider(Color(rcol.r, rcol.g, rcol.b, 0.42)))

	if def != null and "values" in def and def.values is Dictionary:
		_vbox.add_child(_make_plain_label("TĂNG TRƯỞNG THEO PHẨM CHẤT", 10, UITheme.COLOR_GOLD, true))
		var lines: Array[String] = []
		for stat_key in def.values:
			var arr: Array = def.values[stat_key]
			var k_str := String(stat_key)
			var meta: Dictionary = STAT_META.get(k_str, {"label": "Nội Tại nhận được" if k_str == "passive_gain_pct" else ("Thể Lực Tối Đa" if k_str == "max_stamina" else k_str), "pct": k_str != "max_hp" and k_str != "max_stamina"})
			lines.append("[color=%s]• %s:[/color] %s" % [HEX_LABEL, String(meta.label), fmt_tier_values(arr, clampi(rarity, 0, arr.size() - 1), bool(meta.pct), "+")])
		_vbox.add_child(_make_bbcode_label("\n".join(lines), 12))

	if def != null and String(def.description) != "":
		_vbox.add_child(_make_bbcode_label("[color=%s]%s[/color]" % [HEX_DIM, String(def.description)], 11))


func show_talent_offer(weapon: StringName, td: Resource, cur_lv: int, cost: int, sold: bool) -> void:
	var gold := UITheme.COLOR_GOLD
	_reset_body(gold)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 10)
	_vbox.add_child(head)

	var icon_box := PanelContainer.new()
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.custom_minimum_size = Vector2(48, 48)
	icon_box.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0.14, 0.11, 0.05, 0.96), gold, 2, 8))
	var icc := CenterContainer.new()
	icc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icc.add_child(UITheme.create_icon(String(weapon), Vector2(34, 34), UITheme.COLOR_GOLD_BRIGHT))
	icon_box.add_child(icc)
	head.add_child(icon_box)

	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := _make_plain_label("Thiên Phú (%d/5)" % mini(cur_lv + 1, 5), 14, UITheme.COLOR_GOLD_BRIGHT, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(nm)
	top_r.add_child(_make_badge_pill("ĐÃ MUA" if sold else "Mua %dG" % cost, UITheme.COLOR_TEXT_MUTED if sold else UITheme.COLOR_GOLD_BRIGHT, true))
	tvb.add_child(top_r)
	tvb.add_child(_make_badge_pill("Nâng Cấp Vĩnh Viễn", gold))
	head.add_child(tvb)

	_vbox.add_child(_make_divider(Color(gold.r, gold.g, gold.b, 0.45)))

	if td != null and "tier_descriptions" in td:
		var lines: Array[String] = []
		var descs: Array = td.tier_descriptions
		for idx in descs.size():
			var d_txt := String(descs[idx])
			if idx == cur_lv:
				lines.append("[b][color=%s]▸ Mốc %d: %s[/color][/b]" % [HEX_ACTIVE, idx + 1, d_txt])
			elif idx < cur_lv:
				lines.append("[color=%s]✓ Mốc %d: %s[/color]" % [HEX_GOLD, idx + 1, d_txt])
			else:
				lines.append("[color=%s]• Mốc %d: %s[/color]" % [HEX_DIM, idx + 1, d_txt])
		_vbox.add_child(_make_bbcode_label("\n".join(lines), 11))


func position_near(anchor_rect: Rect2, viewport_size: Vector2, prefer_above: bool = true) -> void:
	visible = true
	custom_minimum_size = Vector2(318, 0)
	reset_size()
	var min_sz := get_combined_minimum_size()
	var card_sz := Vector2(maxf(318.0, min_sz.x), min_sz.y)
	size = card_sz
	var pad := 10.0
	var pos := Vector2.ZERO
	if prefer_above:
		pos.x = anchor_rect.get_center().x - card_sz.x * 0.5
		pos.y = anchor_rect.position.y - card_sz.y - pad
		if pos.y < 10.0:
			pos.y = anchor_rect.end.y + pad
	else:
		# Thử đặt bên phải hoặc trái ô trang bị, fallback trên/dưới
		pos.x = anchor_rect.end.x + pad
		if pos.x + card_sz.x > viewport_size.x - 10.0:
			pos.x = anchor_rect.position.x - card_sz.x - pad
		pos.y = anchor_rect.get_center().y - card_sz.y * 0.5
	pos.x = clampf(pos.x, 10.0, maxf(10.0, viewport_size.x - card_sz.x - 10.0))
	pos.y = clampf(pos.y, 10.0, maxf(10.0, viewport_size.y - card_sz.y - 10.0))
	global_position = pos


static func fmt_tier_values(vals: Array, active_idx: int, is_pct: bool = false, prefix: String = "") -> String:
	var parts: Array[String] = []
	for i in vals.size():
		var raw := float(vals[i]) * (100.0 if is_pct else 1.0)
		var txt := _fmt_num(raw) + ("%" if is_pct else "")
		if prefix != "" and i == 0:
			txt = prefix + txt
		if i == active_idx:
			parts.append("[b][color=%s]%s[/color][/b]" % [HEX_ACTIVE, txt])
		else:
			parts.append("[color=%s]%s[/color]" % [HEX_DIM, txt])
	return ("[color=%s]/[/color]" % HEX_SEP).join(parts)


static func _fmt_num(v: float) -> String:
	var r1 := roundf(v * 10.0) / 10.0
	if is_equal_approx(r1, roundf(r1)):
		return str(roundi(r1))
	return ("%.1f" % r1).replace(".", ",")


func _param_tiers(ep: Dictionary, key: String, active_idx: int, is_pct: bool = false, prefix: String = "") -> String:
	var raw = ep.get(key)
	var arr: Array = raw if raw is Array else [raw, raw, raw]
	return fmt_tier_values(arr, active_idx, is_pct, prefix)


func _format_item_effect_bbcode(def: Resource, active_idx: int) -> String:
	var eid := String(def.effect_id)
	var ep: Dictionary = def.effect_params if def.effect_params is Dictionary else {}
	var body := ""
	match eid:
		"armor_pen":
			body = "Bỏ qua %s kháng giáp & +%s sát thương lên Tinh anh / Boss." % [
				_param_tiers(ep, "armor_pen", active_idx, true),
				_param_tiers(ep, "elite_boss_bonus", active_idx, true)
			]
		"damage_reduction":
			body = "Giảm %s sát thương nhận vào." % _param_tiers(ep, "reduction", active_idx, true)
		"passive_cost_reduction":
			body = "Giảm %s điểm Nội tại tiêu thụ của Skill E & Hold (tối thiểu 1)." % _param_tiers(ep, "reduction", active_idx, false)
		"missing_hp_damage":
			body = "Gây thêm %s máu đã mất của quái (trần %s Base Proc ATK với Boss)." % [
				_param_tiers(ep, "ratio", active_idx, true),
				_param_tiers(ep, "boss_cap_proc_atk", active_idx, true)
			]
		"fan_cyclone_regen":
			body = "Skill E & Hold hút mạnh hơn +%s và hồi %s Max HP/giây khi xoáy." % [
				_param_tiers(ep, "pull_bonus", active_idx, true),
				_param_tiers(ep, "heal_pct_per_sec", active_idx, true)
			]
		"fan_gale_slash":
			body = "Sóng gió & Lốc đẩy lùi mạnh hơn +%s, để lại vệt gió cắt gây %s Proc ATK." % [
				_param_tiers(ep, "push_bonus", active_idx, true),
				_param_tiers(ep, "proc_atk", active_idx, true)
			]
		"burn":
			body = "Đòn đánh thiêu đốt quái gây %s Base Proc ATK/giây trong 3 giây." % _param_tiers(ep, "proc_atk_per_sec", active_idx, true)
		"slow":
			body = "Đòn đánh làm chậm quái %s trong 2 giây." % _param_tiers(ep, "slow", active_idx, true)
		"gun_mag_burst":
			body = "Tăng +%s đạn tối đa và viên cuối băng gây +%s sát thương." % [
				_param_tiers(ep, "bonus_ammo", active_idx, false),
				_param_tiers(ep, "last_shot_bonus", active_idx, true)
			]
		"gun_ricochet":
			body = "Đạn thường nảy sang %s quái gần (6m) gây %s sát thương đạn." % [
				_param_tiers(ep, "bounces", active_idx, false),
				_param_tiers(ep, "ratio", active_idx, true)
			]
		"hammer_crush_cc":
			body = "Tăng +%s thời gian làm chậm & gây thêm +%s ST lên quái đang bị chậm/choáng." % [
				_param_tiers(ep, "slow_duration_bonus", active_idx, true),
				_param_tiers(ep, "cc_bonus_dmg", active_idx, true)
			]
		"hammer_aftershock":
			body = "Hold nhảy đập & Skill E tạo vòng dư chấn sau 0,5s gây %s Proc ATK." % _param_tiers(ep, "proc_atk", active_idx, true)
		"chain_lightning":
			body = "Mỗi đòn thứ 4 phóng tia sét lan 2 quái gần gây %s Base Proc ATK." % _param_tiers(ep, "proc_atk", active_idx, true)
		"cheat_death":
			body = "Chặn đòn chí tử 1 lần/trận, hồi %s Max HP & nổ đẩy lùi quái (4m)." % _param_tiers(ep, "heal_ratio", active_idx, true)
		"crit_wind_burst":
			body = "Đòn chí mạng tạo vụ nổ gió bán kính 2,5m gây %s Base Proc ATK." % _param_tiers(ep, "proc_atk", active_idx, true)
		"dash_atk_speed":
			body = "Sau khi lướt nhận +%s Tốc độ đánh trong 2,5 giây." % _param_tiers(ep, "atk_speed_bonus", active_idx, true)
		"sword_phantom_follow":
			body = "Dash Attack & Skill E có %s cơ hội tung thêm kiếm ảnh gây %s Proc ATK." % [
				_param_tiers(ep, "chance", active_idx, true),
				_param_tiers(ep, "proc_atk", active_idx, true)
			]
		"sword_finisher":
			body = "Đòn kết thúc combo (nhát 3) gây thêm +%s ST & hồi +%s Nội tại." % [
				_param_tiers(ep, "finisher_bonus", active_idx, true),
				_param_tiers(ep, "passive_gain", active_idx, false)
			]
		"lifesteal":
			body = "Hồi %s sát thương gây ra thành HP (tối đa %s HP/đòn)." % [
				_param_tiers(ep, "ratio", active_idx, true),
				_param_tiers(ep, "cap_per_hit", active_idx, false)
			]
		"true_damage_basic":
			body = "Đòn đánh thường gây thêm %s sát thương chuẩn." % _param_tiers(ep, "true_damage", active_idx, false)
		_:
			return "[color=%s]%s[/color]" % [HEX_LABEL, String(def.description)]
	return "[color=%s]%s[/color]" % [HEX_LABEL, body]


func _make_plain_label(txt: String, sz: int, col: Color, bold: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = txt
	l.add_theme_font_override(&"font", UITheme.bold_font() if bold else UITheme.body_font())
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return l


func _make_bbcode_label(bb: String, sz: int = 12, wrap: bool = true) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	if wrap:
		r.custom_minimum_size = Vector2(290, 0)
	r.add_theme_font_override(&"normal_font", UITheme.body_font())
	r.add_theme_font_override(&"bold_font", UITheme.bold_font())
	r.add_theme_font_size_override(&"normal_font_size", sz)
	r.add_theme_font_size_override(&"bold_font_size", sz)
	r.add_theme_color_override(&"default_color", UITheme.COLOR_TEXT)
	r.text = bb
	return r


func _make_badge_pill(txt: String, col: Color, bold: bool = false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UITheme.make_panel_style(Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.92), Color(col.r, col.g, col.b, 0.58), 1, 6)
	sb.shadow_size = 0
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override(&"panel", sb)
	var l := _make_plain_label(txt, 10, col.lightened(0.28), bold)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	pc.add_child(l)
	return pc


func _make_divider(col: Color) -> ColorRect:
	var cr := ColorRect.new()
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.custom_minimum_size = Vector2(0, 1)
	cr.color = col
	return cr


func _make_callout_box(txt: String, col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UITheme.make_panel_style(Color(col.r * 0.16, col.g * 0.16, col.b * 0.16, 0.92), Color(col.r, col.g, col.b, 0.65), 1, 6)
	sb.shadow_size = 0
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override(&"panel", sb)
	var lbl := _make_plain_label(txt, 11, col.lightened(0.25), true, true)
	lbl.custom_minimum_size = Vector2(274, 0)
	pc.add_child(lbl)
	return pc
