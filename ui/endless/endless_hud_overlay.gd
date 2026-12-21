extends Control

## HUD bổ sung cho Chế độ Vô Tận (ADR 0005 – tách hoàn toàn khỏi GameHud cốt truyện):
## - Đỉnh giữa: thanh tiến độ mảnh – Giai đoạn-Trận + thời gian còn lại trước khi quái mạnh lên; quá giờ thì đỏ, ghi
##   quái mạnh thêm bao nhiêu, vạch chạy tới bậc kế. Thanh máu Boss ở trên cùng (điện thoại) → tự xuống ngay dưới nó.
## - Tắt DayNightIndicator (Mặt Trời) trong Endless, ẩn thông báo HudFeedback/HUD nền khi mở Chọn Lõi/Vũ khí.
## - Phải dưới: Kỹ năng Echo Chính (tự tung) (hình, cooldown, Đồ Echo) + tối đa 2 Echo Dự Bị [Bị động];
##   điện thoại: dời lên dưới cụm máu trái-trên (góc phải dưới là nút Nhảy / Lướt).

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")

const HUD_LAYER_NAME := "EndlessHUD"
const HUD_SCENE_PATH := "res://ui/endless/endless_hud_overlay.tscn"

## Thanh tiến độ (canvas 1152 × 648): bề ngang, lề trên, khe dưới thanh máu Boss.
const BAR_WIDTH := 200.0
const BAR_TOP := 10.0
const BAR_BOSS_GAP := 4.0

var timer_source: Node = null

var _stage_lbl: Label
var _timer_lbl: Label
var _timer_bar: ProgressBar
var _overtime_panel: PanelContainer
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
var _echo_touch := false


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


func _build_widgets() -> void:
	for c in get_children():
		c.queue_free()

	# 1. Đỉnh giữa: thanh tiến độ mảnh (1 dòng chữ + vạch 4 px, nền mờ không viền)
	_overtime_panel = PanelContainer.new()
	_overtime_panel.name = "OvertimePanel"
	_overtime_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overtime_panel.anchor_left = 0.5
	_overtime_panel.anchor_right = 0.5
	_overtime_panel.offset_left = -BAR_WIDTH * 0.5
	_overtime_panel.offset_right = BAR_WIDTH * 0.5
	_overtime_panel.offset_top = BAR_TOP
	_sb_ot_normal = _bar_panel_style(Color(0.03, 0.06, 0.09, 0.6))
	_sb_ot_danger = _bar_panel_style(Color(0.22, 0.04, 0.05, 0.72))
	_sb_bar_ok = UITheme.make_panel_style(Color("#38D6B4"), Color(0, 0, 0, 0), 0, 2)
	_sb_bar_warn = UITheme.make_panel_style(Color("#FFAC47"), Color(0, 0, 0, 0), 0, 2)
	_sb_bar_danger = UITheme.make_panel_style(UITheme.COLOR_DANGER, Color(0, 0, 0, 0), 0, 2)
	_last_ot_visual = -1
	_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)
	add_child(_overtime_panel)

	var ot_vb := VBoxContainer.new()
	ot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ot_vb.add_theme_constant_override(&"separation", 1)
	_overtime_panel.add_child(ot_vb)

	var ot_top := HBoxContainer.new()
	ot_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_lbl = _lbl("1-1", 13, UITheme.COLOR_GOLD_BRIGHT, true)
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_lbl = _lbl("0:45", 13, UITheme.COLOR_TEXT, true)
	ot_top.add_child(_stage_lbl)
	ot_top.add_child(_timer_lbl)
	ot_vb.add_child(ot_top)

	_timer_bar = ProgressBar.new()
	_timer_bar.name = "OvertimeBar"
	_timer_bar.custom_minimum_size = Vector2(0, 4)
	_timer_bar.show_percentage = false
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_bar.max_value = 45.0
	_timer_bar.value = 0.0
	_timer_bar.add_theme_stylebox_override(&"background", UITheme.make_panel_style(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 2))
	_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_ok)
	ot_vb.add_child(_timer_bar)

	# 2. Phải dưới: Cụm Echo Chính + tối đa 2 Echo Dự Bị
	_echo_root = HBoxContainer.new()
	_echo_root.name = "EchoHudBox"
	_echo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_echo_root.anchor_left = 1.0
	_echo_root.anchor_right = 1.0
	_echo_root.anchor_top = 1.0
	_echo_root.anchor_bottom = 1.0
	_echo_root.offset_left = -282.0
	_echo_root.offset_right = -18.0
	_echo_root.offset_top = -204.0
	_echo_root.offset_bottom = -116.0
	_echo_root.alignment = BoxContainer.ALIGNMENT_END
	_echo_root.add_theme_constant_override(&"separation", 8)
	add_child(_echo_root)

	# 2 ô Dự bị (bên trái ô Echo Chính)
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

	# Ô Echo Chính (tự tung chiêu)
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


func _bar_panel_style(bg: Color) -> StyleBoxFlat:
	var sb := UITheme.make_panel_style(bg, Color(0, 0, 0, 0), 0, 7)
	sb.shadow_size = 0
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 1
	sb.content_margin_bottom = 5
	return sb


## Xếp theo HUD nền: thanh máu Boss nằm trên cùng (điện thoại) → thanh tiến độ xuống dưới nó; bố cục cảm ứng → ô Echo
## lên dưới cụm máu. Chỉ gán khi đổi.
func _arrange(game_hud: Control) -> void:
	var top := BAR_TOP
	var touch := false
	if game_hud != null and is_instance_valid(game_hud):
		touch = game_hud.has_method("is_touch_layout") and bool(game_hud.call("is_touch_layout"))
		var boss_bar := game_hud.get_node_or_null("BossBar") as Control
		if boss_bar != null and boss_bar.is_visible_in_tree():
			var mine := Rect2(size.x * 0.5 - BAR_WIDTH * 0.5, BAR_TOP, BAR_WIDTH, _overtime_panel.size.y)
			var r := boss_bar.get_global_rect()
			if r.intersects(mine):
				top = roundf(r.end.y + BAR_BOSS_GAP)
	if absf(_overtime_panel.offset_top - top) > 1.0:
		var h := _overtime_panel.size.y
		_overtime_panel.offset_top = top
		_overtime_panel.offset_bottom = top + h
	# thẻ thông báo giữa-trên hiện vài giây đúng chỗ này → thanh tiến độ tạm ẩn
	var hidden_by_banner := false
	if game_hud != null and is_instance_valid(game_hud):
		var banner := game_hud.get_node_or_null("%MessageBanner") as Control
		hidden_by_banner = banner != null and banner.is_visible_in_tree() and banner.modulate.a > 0.01 \
				and banner.get_global_rect().intersects(_overtime_panel.get_global_rect())
	_overtime_panel.modulate.a = 0.0 if hidden_by_banner else 1.0
	if touch != _echo_touch:
		_echo_touch = touch
		_echo_root.anchor_left = 0.0 if touch else 1.0
		_echo_root.anchor_right = _echo_root.anchor_left
		_echo_root.anchor_top = 0.0 if touch else 1.0
		_echo_root.anchor_bottom = _echo_root.anchor_top
		_echo_root.alignment = BoxContainer.ALIGNMENT_BEGIN if touch else BoxContainer.ALIGNMENT_END
		_echo_root.move_child(_main_panel, 0 if touch else -1)
		if not touch:
			_echo_root.offset_left = -282.0
			_echo_root.offset_right = -18.0
			_echo_root.offset_top = -204.0
			_echo_root.offset_bottom = -116.0
	if touch:
		var cluster := game_hud.get_node_or_null("PlayerCluster") as Control
		if cluster != null:
			var c := cluster.get_global_rect()
			var y := roundf(c.end.y + 8.0)
			if absf(_echo_root.offset_top - y) > 1.0:
				_echo_root.offset_left = roundf(c.position.x)
				_echo_root.offset_right = roundf(c.position.x) + 242.0
				_echo_root.offset_top = y
				_echo_root.offset_bottom = y + 82.0


func _host_node() -> Node:
	var p := get_parent()
	if p is CanvasLayer and p.get_parent() != null:
		return p.get_parent()
	return p


func _find_day_night_indicator(host: Node) -> Control:
	if host != null:
		var dn := host.find_child("DayNightIndicator", true, false) as Control
		if dn != null:
			return dn
	if not is_inside_tree():
		return null
	var my_vp := get_viewport()
	for node in get_tree().get_nodes_in_group("hud"):
		if node is Node and node.get_viewport() == my_vp:
			var p := (node as Node).get_parent()
			if p != null:
				var dn := p.find_child("DayNightIndicator", true, false) as Control
				if dn != null:
					return dn
	return null


func _sync_endless_visibility(host: Node, dn: Control) -> Dictionary:
	var full_modal_open := false
	var shop_open := false
	if host != null:
		var ui_layer := host.get_node_or_null("EndlessUI")
		if ui_layer != null:
			for c in ui_layer.get_children():
				if bool(c.get("is_open")) and not bool(c.get("is_peeking")):
					if c.name == "EndlessShopOverlay":
						shop_open = true
					else:
						full_modal_open = true

	if dn != null:
		dn.visible = false
		var game_hud := dn.get_parent() as Control
		var hud_layer := game_hud.get_parent() as CanvasLayer if game_hud != null else null
		if hud_layer != null and hud_layer.name != HUD_LAYER_NAME:
			hud_layer.visible = not full_modal_open and not shop_open
			for sib in hud_layer.get_children():
				if sib != game_hud and sib is CanvasItem:
					(sib as CanvasItem).visible = not full_modal_open and not shop_open
		elif game_hud != null:
			game_hud.visible = not full_modal_open and not shop_open

	return {"full_modal": full_modal_open, "shop": shop_open}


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
	return "%d:%02d" % [s / 60, s % 60]


func _process(_delta: float) -> void:
	var erm := get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
	if erm == null or not bool(erm.get("is_active")):
		visible = false
		return
	visible = true

	var stg := int(erm.get("stage"))
	var rnd := int(erm.get("round_index"))
	var host := _host_node()
	var dn := _find_day_night_indicator(host)
	var vis_state := _sync_endless_visibility(host, dn)
	var full_modal := bool(vis_state.get("full_modal", false))
	var shop_open := bool(vis_state.get("shop", false))

	_echo_root.visible = not full_modal and not shop_open
	_arrange(dn.get_parent() as Control if dn != null else null)

	# Đồng hồ La Hoàn
	var tinfo: Dictionary = {}
	if timer_source != null and is_instance_valid(timer_source) and timer_source.has_method("get_combat_timer_info"):
		tinfo = timer_source.call("get_combat_timer_info")
	var ot_tier := int(tinfo.get("overtime_tier", 0))
	var elapsed := float(tinfo.get("elapsed", 0.0))
	var par := float(tinfo.get("par_time", Rules.par_time_for(rnd)))
	var active := bool(tinfo.get("active", false))
	# ngoài trận thì bỏ hẳn: bảng nằm giữa-trên, che quầy Bác Thợ Rèn và mũi tên chỉ đường
	_overtime_panel.visible = active and not full_modal and not shop_open

	if active:
		if ot_tier >= 1:
			var pct := roundi((Rules.overtime_dmg_mult(ot_tier) - 1.0) * 100.0)
			_stage_lbl.text = "Quái mạnh +%d%%" % pct
			_timer_lbl.text = ""
			_timer_bar.max_value = Rules.OVERTIME_STEP_SEC
			_timer_bar.value = Rules.OVERTIME_STEP_SEC - float(tinfo.get("next_step_in", 0.0))
			if _last_ot_visual != 3:
				_last_ot_visual = 3
				_stage_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.72, 0.66))
				_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_danger)
				_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_danger)
		else:
			_stage_lbl.text = "%d-%d" % [stg, rnd]
			_timer_lbl.text = _fmt_sec(ceilf(maxf(par - elapsed, 0.0)))
			_timer_bar.max_value = maxf(par, 1.0)
			_timer_bar.value = minf(elapsed, par)
			var mode := 2 if elapsed > par * 0.72 else 1
			if _last_ot_visual != mode:
				_last_ot_visual = mode
				_stage_lbl.add_theme_color_override(&"font_color", UITheme.COLOR_GOLD_BRIGHT)
				_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_warn if mode == 2 else _sb_bar_ok)
				_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)

	# Cụm Echo Chính + Dự Bị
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
