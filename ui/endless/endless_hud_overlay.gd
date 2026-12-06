extends Control

## HUD bổ sung cho Chế độ Vô Tận (ADR 0005 – tách hoàn toàn khỏi GameHud cốt truyện):
## - Đỉnh giữa: Giai đoạn/Trận + Đồng hồ Cường Hóa La Hoàn (thanh tiến trình par_time + cảnh báo Cấp Overtime).
## - Phải trên (bên trái DayNightIndicator, không đè): Vàng + Lãi dự kiến + Chuỗi thắng.
## - Phải dưới: Kỹ năng Echo Chính [Q] (hình, cooldown, Đồ Echo) + tối đa 2 Echo Dự Bị [Bị động].

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

const HUD_LAYER_NAME := "EndlessHUD"
const HUD_SCENE_PATH := "res://ui/endless/endless_hud_overlay.tscn"

var timer_source: Node = null

var _stage_lbl: Label
var _timer_lbl: Label
var _timer_bar: ProgressBar
var _overtime_panel: PanelContainer
var _eco_panel: PanelContainer
var _gold_lbl: Label
var _interest_lbl: Label
var _streak_lbl: Label
var _echo_root: HBoxContainer
var _main_panel: PanelContainer
var _main_icon_wrap: CenterContainer
var _main_cd_veil: ColorRect
var _main_cd_lbl: Label
var _main_name_lbl: Label
var _main_item_lbl: Label
var _main_ready_shimmer: ColorRect
var _sub_cards: Array[Dictionary] = []
var _last_echo_sig: String = ""
var _sb_ot_normal: StyleBoxFlat
var _sb_ot_danger: StyleBoxFlat
var _sb_bar_ok: StyleBoxFlat
var _sb_bar_warn: StyleBoxFlat
var _sb_bar_danger: StyleBoxFlat
var _last_ot_visual: int = -1


static func mount(host: Node, p_timer_source: Node = null) -> Control:
	if host == null or not is_instance_valid(host):
		return null
	var layer := host.get_node_or_null(HUD_LAYER_NAME) as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = HUD_LAYER_NAME
		layer.layer = 50
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(layer)
	for c in layer.get_children():
		if c.scene_file_path == HUD_SCENE_PATH:
			if p_timer_source != null:
				c.set("timer_source", p_timer_source)
			return c as Control
	var packed: PackedScene = load(HUD_SCENE_PATH)
	var hud: Control = packed.instantiate()
	hud.name = "EndlessHudOverlay"
	layer.add_child(hud)
	if p_timer_source != null:
		hud.set("timer_source", p_timer_source)
	return hud


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_widgets()
	resized.connect(_update_top_right_layout)


func _build_widgets() -> void:
	for c in get_children():
		c.queue_free()

	# 1. Đỉnh giữa: Đồng hồ La Hoàn (x = center - 166 .. center + 166)
	_overtime_panel = PanelContainer.new()
	_overtime_panel.name = "OvertimePanel"
	_overtime_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overtime_panel.anchor_left = 0.5
	_overtime_panel.anchor_right = 0.5
	_overtime_panel.offset_left = -166.0
	_overtime_panel.offset_right = 166.0
	_overtime_panel.offset_top = 12.0
	_overtime_panel.offset_bottom = 76.0
	_sb_ot_normal = UITheme.make_panel_style(Color(0.035, 0.082, 0.122, 0.90), UITheme.COLOR_GOLD_DIM, 1, 10)
	_sb_ot_normal.content_margin_left = 12
	_sb_ot_normal.content_margin_right = 12
	_sb_ot_normal.content_margin_top = 6
	_sb_ot_normal.content_margin_bottom = 6
	_sb_ot_danger = UITheme.make_panel_style(Color(0.18, 0.045, 0.055, 0.94), UITheme.COLOR_DANGER, 2, 10)
	_sb_ot_danger.content_margin_left = 12
	_sb_ot_danger.content_margin_right = 12
	_sb_ot_danger.content_margin_top = 6
	_sb_ot_danger.content_margin_bottom = 6
	_sb_bar_ok = UITheme.make_panel_style(Color("#38D6B4"), Color(0, 0, 0, 0), 0, 4)
	_sb_bar_warn = UITheme.make_panel_style(Color("#FFAC47"), Color(0, 0, 0, 0), 0, 4)
	_sb_bar_danger = UITheme.make_panel_style(UITheme.COLOR_DANGER, Color(0, 0, 0, 0), 0, 4)
	_last_ot_visual = -1
	_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)
	add_child(_overtime_panel)

	var ot_vb := VBoxContainer.new()
	ot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ot_vb.add_theme_constant_override(&"separation", 4)
	_overtime_panel.add_child(ot_vb)

	var ot_top := HBoxContainer.new()
	ot_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_lbl = _lbl("GĐ 1-1", 13, UITheme.COLOR_GOLD_BRIGHT, true)
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_lbl = _lbl("00:00 / 00:45", 13, UITheme.COLOR_TEXT, true)
	ot_top.add_child(_stage_lbl)
	ot_top.add_child(_timer_lbl)
	ot_vb.add_child(ot_top)

	_timer_bar = ProgressBar.new()
	_timer_bar.name = "OvertimeBar"
	_timer_bar.custom_minimum_size = Vector2(0, 10)
	_timer_bar.show_percentage = false
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_bar.max_value = 45.0
	_timer_bar.value = 0.0
	_timer_bar.add_theme_stylebox_override(&"background", UITheme.make_panel_style(Color(0.03, 0.04, 0.04, 0.9), Color(0.25, 0.3, 0.28, 0.4), 1, 4))
	_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_ok)
	ot_vb.add_child(_timer_bar)

	# 2. Phải trên (trái DayNightIndicator – neo động theo chiều cao viewport để không đè ở mọi độ phân giải)
	_eco_panel = PanelContainer.new()
	var eco_panel := _eco_panel
	eco_panel.name = "EconomyPanel"
	eco_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eco_panel.anchor_left = 1.0
	eco_panel.anchor_right = 1.0
	eco_panel.offset_top = 18.0
	eco_panel.offset_bottom = 76.0
	_update_top_right_layout()
	var sb_ec := UITheme.make_panel_style(Color(0.035, 0.082, 0.122, 0.90), UITheme.COLOR_GOLD_DIM, 1, 10)
	sb_ec.content_margin_left = 10
	sb_ec.content_margin_right = 10
	sb_ec.content_margin_top = 6
	sb_ec.content_margin_bottom = 6
	eco_panel.add_theme_stylebox_override(&"panel", sb_ec)
	add_child(eco_panel)

	var ec_hb := HBoxContainer.new()
	ec_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_hb.add_theme_constant_override(&"separation", 10)
	eco_panel.add_child(ec_hb)

	var gold_col := HBoxContainer.new()
	gold_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_col.add_theme_constant_override(&"separation", 5)
	gold_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_col.add_child(UITheme.create_icon("coin", Vector2(20, 20), UITheme.COLOR_GOLD_BRIGHT))
	var g_vb := VBoxContainer.new()
	g_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g_vb.add_theme_constant_override(&"separation", 0)
	_gold_lbl = _lbl("8G", 15, UITheme.COLOR_GOLD_BRIGHT, true)
	_interest_lbl = _lbl("Lãi +0G", 10, UITheme.COLOR_TEXT_MUTED, false)
	g_vb.add_child(_gold_lbl)
	g_vb.add_child(_interest_lbl)
	gold_col.add_child(g_vb)
	ec_hb.add_child(gold_col)

	var st_col := HBoxContainer.new()
	st_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_col.add_theme_constant_override(&"separation", 4)
	st_col.add_child(UITheme.create_icon("streak_flame", Vector2(18, 18), Color("#FF8B47")))
	_streak_lbl = _lbl("×0", 14, Color("#FFAC6B"), true)
	st_col.add_child(_streak_lbl)
	ec_hb.add_child(st_col)

	# 3. Phải dưới: Cụm [Q] Echo Chính + tối đa 2 Echo Dự Bị
	_echo_root = HBoxContainer.new()
	_echo_root.name = "EchoHudBox"
	_echo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_echo_root.anchor_left = 1.0
	_echo_root.anchor_right = 1.0
	_echo_root.anchor_top = 1.0
	_echo_root.anchor_bottom = 1.0
	_echo_root.offset_left = -282.0
	_echo_root.offset_right = -18.0
	_echo_root.offset_top = -188.0
	_echo_root.offset_bottom = -100.0
	_echo_root.alignment = BoxContainer.ALIGNMENT_END
	_echo_root.add_theme_constant_override(&"separation", 8)
	add_child(_echo_root)

	# 2 ô Dự bị (bên trái của nút [Q] Chính)
	_sub_cards.clear()
	for i in 2:
		var sp := PanelContainer.new()
		sp.name = "SubEchoHud_%d" % i
		sp.custom_minimum_size = Vector2(56, 68)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0.035, 0.082, 0.122, 0.90), UITheme.COLOR_GOLD_DIM, 1, 8))
		var sv := VBoxContainer.new()
		sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override(&"separation", 2)
		var iw := CenterContainer.new()
		iw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(iw)
		var cdl := _lbl("Bị động", 10, UITheme.COLOR_TEXT_MUTED, false)
		cdl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(cdl)
		sp.add_child(sv)
		sp.visible = false
		_echo_root.add_child(sp)
		_sub_cards.append({"panel": sp, "icon_wrap": iw, "cd_lbl": cdl})

	# Ô Echo Chính [Q]
	_main_panel = PanelContainer.new()
	_main_panel.name = "MainEchoHud"
	_main_panel.clip_contents = true
	_main_panel.custom_minimum_size = Vector2(114, 82)
	_main_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_panel.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0.043, 0.102, 0.149, 0.94), UITheme.COLOR_ECHO_CYAN, 2, 10))
	_main_ready_shimmer = UIFx.make_merge_shimmer_overlay(UITheme.COLOR_ECHO_CYAN, 0.56)
	_main_ready_shimmer.visible = false
	_main_panel.add_child(_main_ready_shimmer)
	var m_vb := VBoxContainer.new()
	m_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	m_vb.add_theme_constant_override(&"separation", 1)
	_main_panel.add_child(m_vb)

	var m_top := Control.new()
	m_top.custom_minimum_size = Vector2(76, 40)
	m_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_icon_wrap = CenterContainer.new()
	_main_icon_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_top.add_child(_main_icon_wrap)

	_main_cd_veil = ColorRect.new()
	_main_cd_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_cd_veil.color = Color(0.02, 0.03, 0.05, 0.72)
	_main_cd_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_cd_veil.visible = false
	m_top.add_child(_main_cd_veil)

	var q_badge := _lbl("[Q]", 11, UITheme.COLOR_GOLD_BRIGHT, true)
	q_badge.position = Vector2(2, 0)
	m_top.add_child(q_badge)

	_main_cd_lbl = _lbl("Sẵn sàng", 12, UITheme.COLOR_ECHO_CYAN, true)
	_main_cd_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_main_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_top.add_child(_main_cd_lbl)
	m_vb.add_child(m_top)

	_main_name_lbl = _lbl("Echo", 11, UITheme.COLOR_TEXT, true)
	_main_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_vb.add_child(_main_name_lbl)

	_main_item_lbl = _lbl("", 9, UITheme.COLOR_GOLD, false)
	_main_item_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_vb.add_child(_main_item_lbl)

	_main_panel.visible = false
	_echo_root.add_child(_main_panel)


func _update_top_right_layout() -> void:
	if _eco_panel == null or not is_instance_valid(_eco_panel):
		return
	var vp_h := get_viewport_rect().size.y if is_inside_tree() else 648.0
	if vp_h <= 10.0:
		vp_h = 648.0
	var dn_reserved := roundf((0.148148 + 0.038580) * vp_h + 15.0)
	_eco_panel.offset_right = -dn_reserved
	_eco_panel.offset_left = -(dn_reserved + 250.0)


func _lbl(txt: String, sz: int, col: Color, bold: bool) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", UITheme.bold_font() if bold else UITheme.body_font())
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override(&"outline_size", 3)
	return l


func _fmt_sec(sec: float) -> String:
	var s := maxi(int(floor(sec)), 0)
	return "%02d:%02d" % [s / 60, s % 60]


func _process(_delta: float) -> void:
	var erm := get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
	if erm == null or not bool(erm.get("is_active")):
		visible = false
		return
	visible = true

	var stg := int(erm.get("stage"))
	var rnd := int(erm.get("round_index"))
	var g := int(erm.get("gold"))
	var interest := int(erm.call("current_interest"))
	var streak := int(erm.get("win_streak"))
	var locked_int := Rules.interest_locked_for(erm.get("active_augments"))

	_gold_lbl.text = "%dG" % g
	_interest_lbl.text = "Khóa lãi" if locked_int else "Lãi +%dG" % interest
	_streak_lbl.text = "×%d" % streak

	# Đồng hồ La Hoàn
	var tinfo: Dictionary = {}
	if timer_source != null and is_instance_valid(timer_source) and timer_source.has_method("get_combat_timer_info"):
		tinfo = timer_source.call("get_combat_timer_info")
	var ot_tier := int(tinfo.get("overtime_tier", 0))
	var elapsed := float(tinfo.get("elapsed", 0.0))
	var par := float(tinfo.get("par_time", Rules.par_time_for(rnd)))
	var active := bool(tinfo.get("active", false))

	if active:
		if ot_tier >= 1:
			var pct := roundi((Rules.overtime_dmg_mult(ot_tier) - 1.0) * 100.0)
			_stage_lbl.text = "CƯỜNG HÓA ×%d (+%d%% ST)" % [ot_tier, pct]
			_timer_lbl.text = "%s / +%.0fs" % [_fmt_sec(elapsed), float(tinfo.get("next_step_in", 0.0))]
			_timer_bar.max_value = Rules.OVERTIME_STEP_SEC
			_timer_bar.value = Rules.OVERTIME_STEP_SEC - float(tinfo.get("next_step_in", 0.0))
			if _last_ot_visual != 3:
				_last_ot_visual = 3
				_stage_lbl.add_theme_color_override(&"font_color", UITheme.COLOR_DANGER)
				_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_danger)
				_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_danger)
		else:
			_stage_lbl.text = "Giai đoạn %d-%d" % [stg, rnd]
			_timer_lbl.text = "%s / %s" % [_fmt_sec(elapsed), _fmt_sec(par)]
			_timer_bar.max_value = maxf(par, 1.0)
			_timer_bar.value = minf(elapsed, par)
			var mode := 2 if elapsed > par * 0.72 else 1
			if _last_ot_visual != mode:
				_last_ot_visual = mode
				_stage_lbl.add_theme_color_override(&"font_color", UITheme.COLOR_GOLD_BRIGHT)
				_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_warn if mode == 2 else _sb_bar_ok)
				_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)
	else:
		_stage_lbl.text = "GĐ %d-%d · Chuẩn Bị" % [stg, rnd]
		_timer_lbl.text = "Mở Shop [B]"
		_timer_bar.max_value = 1.0
		_timer_bar.value = 0.0
		if _last_ot_visual != 0:
			_last_ot_visual = 0
			_stage_lbl.add_theme_color_override(&"font_color", UITheme.COLOR_GOLD_BRIGHT)
			_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_ok)
			_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)

	# Cụm Echo [Q] + Dự Bị
	var mod = erm.get("combat_modifier")
	var e_state: Dictionary = mod.call("get_echo_hud_state") if (mod != null and is_instance_valid(mod) and mod.has_method("get_echo_hud_state")) else {}
	var main_id := String(e_state.get("main_echo", erm.get("main_echo")))
	var subs: Array = e_state.get("sub_echoes", [])
	if subs.is_empty():
		for sid in erm.get("sub_echoes"):
			subs.append({"id": String(sid), "cd_left": 0.0, "cd_total": 1.0})
	var echo_item = erm.get("echo_item")

	_main_panel.visible = main_id != ""
	var sub_ids: Array[String] = []
	for s_entry in subs:
		sub_ids.append(String(s_entry.get("id", "")))
	var sig := "%s|%s|%s" % [main_id, ",".join(sub_ids), var_to_str(echo_item)]
	if sig != _last_echo_sig:
		_last_echo_sig = sig
		_rebuild_echo_icons(main_id, subs, echo_item)

	if main_id != "":
		var cd_left := float(e_state.get("main_cd_left", 0.0))
		_main_cd_veil.visible = cd_left > 0.05
		if _main_ready_shimmer != null:
			_main_ready_shimmer.visible = cd_left <= 0.05
		if cd_left > 0.05:
			_main_cd_lbl.text = "%.1fs" % cd_left
			_main_cd_lbl.add_theme_color_override(&"font_color", UITheme.COLOR_GOLD_BRIGHT)
		else:
			_main_cd_lbl.text = ""
	for i in _sub_cards.size():
		var card: Dictionary = _sub_cards[i]
		var panel := card.panel as PanelContainer
		panel.visible = i < subs.size()
		if i < subs.size():
			var cdl := float(subs[i].get("cd_left", 0.0))
			(card.cd_lbl as Label).text = "%.1fs" % cdl if cdl > 0.05 else "Bị động"


func _rebuild_echo_icons(main_id: String, subs: Array, echo_item: Variant) -> void:
	for c in _main_icon_wrap.get_children():
		c.queue_free()
	if main_id != "":
		var def: Resource = Catalog.echo(main_id)
		var col: Color = def.color if def != null else UITheme.COLOR_ECHO_CYAN
		_main_icon_wrap.add_child(UITheme.create_icon(main_id, Vector2(34, 34), col))
		_main_name_lbl.text = String(def.display_name) if def != null else main_id
		if echo_item is Dictionary:
			var idf: Resource = Catalog.item(String(echo_item.get("id", "")))
			_main_item_lbl.text = "%s %s" % [String(idf.display_name) if idf != null else "Đồ", "★".repeat(int(echo_item.get("star", 1)))]
		else:
			_main_item_lbl.text = "(Chưa lắp đồ)"
	for i in _sub_cards.size():
		var iw := _sub_cards[i].icon_wrap as CenterContainer
		for c in iw.get_children():
			c.queue_free()
		if i < subs.size():
			var sid := String(subs[i].get("id", ""))
			var sdef: Resource = Catalog.echo(sid)
			var scol: Color = sdef.color if sdef != null else UITheme.COLOR_GOLD
			iw.add_child(UITheme.create_icon(sid, Vector2(28, 28), scol))
