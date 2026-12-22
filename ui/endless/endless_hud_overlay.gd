extends Control

## HUD bổ sung cho Chế độ Vô Tận (ADR 0005 – tách hoàn toàn khỏi GameHud cốt truyện):
## - Đỉnh giữa: thanh tiến độ mảnh – Giai đoạn-Trận + thời gian còn lại trước khi quái mạnh lên; quá giờ thì đỏ, ghi
##   quái mạnh thêm bao nhiêu, vạch chạy tới bậc kế. Thanh máu Boss ở trên cùng (điện thoại) → tự xuống ngay dưới nó.
## - Tắt DayNightIndicator (Mặt Trời) trong Endless, ẩn thông báo HudFeedback/HUD nền khi mở Chọn Lõi/Vũ khí.
## - Phải dưới: hình Echo Chính + tối đa 2 Echo Dự Bị, đang hồi thì tối đi kèm số giây; điện thoại: dời lên dưới cụm
##   máu trái-trên (góc phải dưới là nút Nhảy / Lướt).
## - Máy tính: hai ô chiêu E / R dưới cột vũ khí (đủ năng lượng / Nộ thì sáng); ô vũ khí nền đậm, vũ khí chưa có thì ẩn.

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const UIFx := preload("res://ui/endless/endless_ui_fx.gd")
const Touch := preload("res://ui/touch/touch_host.gd")

const HUD_LAYER_NAME := "EndlessHUD"
const HUD_SCENE_PATH := "res://ui/endless/endless_hud_overlay.tscn"

## Thanh tiến độ (canvas 1152 × 648): bề ngang, lề trên, khe dưới thanh máu Boss.
const BAR_WIDTH := 236.0
## Điện thoại, trận Boss: thanh thu gọn nằm bên phải thanh máu Boss
const BAR_WIDTH_BOSS := 132.0
const SKULL := preload("res://assets/ui/icon-skull.svg")
const POINTERS := preload("res://ui/endless/endless_enemy_pointers.gd")
const BOSS_TITLE_FONT := 17
const BAR_TOP := 10.0
const BAR_BOSS_GAP := 4.0
const ECHO_MAIN := 62.0
const ECHO_SUB := 46.0
const SKILL_SIZE := 54.0

var timer_source: Node = null

var _stage_lbl: Label
var _timer_lbl: Label
var _timer_bar: ProgressBar
var _overtime_panel: PanelContainer
var _skull: TextureRect
var _pointers: POINTERS
var _bar_rect := Rect2()
var _timer_hint_checked := false
var _echo_root: HBoxContainer
## Ô Echo: [0] = Echo Chính, còn lại = Dự Bị. {panel, icon_wrap, veil, cd_lbl}
var _echo_cards: Array[Dictionary] = []
var _main_ready_shimmer: ColorRect
var _skills: VBoxContainer
var _skill_e: TouchButton
var _skill_r: TouchButton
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

	_pointers = POINTERS.new()
	_pointers.name = "EnemyPointers"
	add_child(_pointers)

	# 1. Đỉnh giữa: thanh tiến độ mảnh, nền mờ không viền
	_overtime_panel = PanelContainer.new()
	_overtime_panel.name = "OvertimePanel"
	_overtime_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_rect = Rect2()
	_sb_ot_normal = _bar_panel_style(Color(0.03, 0.06, 0.09, 0.6))
	_sb_ot_danger = _bar_panel_style(Color(0.22, 0.04, 0.05, 0.72))
	_sb_bar_ok = UITheme.make_panel_style(Color("#38D6B4"), Color(0, 0, 0, 0), 0, 2)
	_sb_bar_warn = UITheme.make_panel_style(Color("#FFAC47"), Color(0, 0, 0, 0), 0, 2)
	_sb_bar_danger = UITheme.make_panel_style(UITheme.COLOR_DANGER, Color(0, 0, 0, 0), 0, 2)
	_last_ot_visual = -1
	_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)
	add_child(_overtime_panel)

	# một hàng: [5-2] ▬▬▬▬ (đầu lâu) 0:42 – vạch chạy tới đầu lâu = lúc quái mạnh lên (không phải hết giờ là thua)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	_overtime_panel.add_child(row)
	_stage_lbl = _lbl("1-1", 17, UITheme.COLOR_GOLD_BRIGHT, true)
	row.add_child(_stage_lbl)
	_timer_bar = ProgressBar.new()
	_timer_bar.name = "OvertimeBar"
	_timer_bar.custom_minimum_size = Vector2(0, 6)
	_timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer_bar.show_percentage = false
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_bar.max_value = 45.0
	_timer_bar.value = 0.0
	_timer_bar.add_theme_stylebox_override(&"background", UITheme.make_panel_style(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 2))
	_timer_bar.add_theme_stylebox_override(&"fill", _sb_bar_ok)
	row.add_child(_timer_bar)
	_skull = TextureRect.new()
	_skull.name = "Skull"
	_skull.texture = SKULL
	_skull.custom_minimum_size = Vector2(18, 18)
	_skull.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_skull)
	_timer_lbl = _lbl("0:45", 17, UITheme.COLOR_TEXT, true)
	row.add_child(_timer_lbl)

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
	_echo_root.offset_top = -190.0
	_echo_root.offset_bottom = -190.0 + ECHO_MAIN
	_echo_root.alignment = BoxContainer.ALIGNMENT_END
	_echo_root.add_theme_constant_override(&"separation", 8)
	add_child(_echo_root)
	_echo_cards = [_make_echo_card("MainEchoHud", ECHO_MAIN, UITheme.COLOR_ECHO_CYAN, 2, 22)]
	for i in 2:
		_echo_cards.append(_make_echo_card("SubEchoHud_%d" % i, ECHO_SUB, UITheme.COLOR_GOLD_DIM, 1, 17))
	for i: int in [1, 2, 0]:
		_echo_root.add_child(_echo_cards[i].panel)
	_main_ready_shimmer = UIFx.make_merge_shimmer_overlay(UITheme.COLOR_ECHO_CYAN, 0.56)
	(_echo_cards[0].panel as Control).add_child(_main_ready_shimmer)

	# 3. Máy tính: ô chiêu E / R
	_skills = VBoxContainer.new()
	_skills.name = "SkillSlots"
	_skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skills.add_theme_constant_override(&"separation", 8)
	_skills.visible = false
	add_child(_skills)
	_skill_e = _make_skill("SkillE", "skill")
	_skill_r = _make_skill("SkillR", "ult")


func _make_echo_card(n: String, px: float, border: Color, border_w: int, font: int) -> Dictionary:
	var p := Panel.new()
	p.name = n
	p.clip_contents = true
	p.custom_minimum_size = Vector2(px, px)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override(&"panel", UITheme.make_panel_style(Color(0.043, 0.102, 0.149, 0.8), border, border_w, 10))
	p.visible = false
	var iw := CenterContainer.new()
	iw.set_anchors_preset(Control.PRESET_FULL_RECT)
	iw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(iw)
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.02, 0.03, 0.05, 0.62)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(veil)
	var cd := _lbl("", font, UITheme.COLOR_TEXT, true)
	cd.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(cd)
	return {"panel": p, "icon_wrap": iw, "veil": veil, "cd_lbl": cd, "px": px}


func _make_skill(n: String, step: String) -> TouchButton:
	var b := TouchButton.new()
	b.name = n
	b.style = TouchButton.Style.SKILL
	b.icon_ratio = 0.62
	b.custom_minimum_size = Vector2(SKILL_SIZE, SKILL_SIZE)
	_skills.add_child(b)
	var caps: Array = TutorialOverlay.key_caps(step)
	var key := _lbl(String(caps[0]) if not caps.is_empty() else "", 16, UITheme.COLOR_TEXT, true)
	key.name = "Key"
	key.position = Vector2(2, -4)
	key.add_theme_constant_override(&"outline_size", 6)
	b.add_child(key)
	return b


## Máy tính: ô vũ khí đậm nền cho rõ trên sân sáng, vũ khí chưa có thì ẩn; hai ô chiêu nằm ngay dưới ô cuối.
func _sync_combat_slots(game_hud: Control, shown: bool) -> void:
	var bar := game_hud.get_node_or_null("%WeaponBar") as WeaponBar if game_hud != null and is_instance_valid(game_hud) else null
	var foxy := get_tree().get_first_node_in_group("player")
	var w := StringName(String(foxy.get("current_weapon"))) if foxy != null else &""
	_skills.visible = shown and bar != null and bar.is_visible_in_tree() and Touch.WEAPON_ART.has(w)
	if bar == null:
		return
	if not bar.has_meta("endless_style"):
		bar.set_meta("endless_style", true)
		for key: String in ["slot_normal_style", "slot_active_style"]:
			var sb := (bar.get(key) as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.bg_color.a = 0.72
			bar.set(key, sb)
	var bottom := 0.0
	for slot: WeaponSlot in bar.find_children("*", "WeaponSlot", true, false):
		slot.inactive_alpha = 0.8
		slot.visible = not slot.locked
		if slot.visible:
			bottom = maxf(bottom, slot.get_global_rect().end.y)
	if _skills.visible:
		var r := bar.get_global_rect()
		_skills.position = Vector2(roundf(r.get_center().x - SKILL_SIZE * 0.5), roundf(bottom + 16.0))
		Touch.paint_skills(foxy, w, _skill_e, _skill_r)


func _bar_panel_style(bg: Color) -> StyleBoxFlat:
	var sb := UITheme.make_panel_style(bg, Color(0, 0, 0, 0), 0, 7)
	sb.shadow_size = 0
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	return sb


## Xếp theo HUD nền: thanh máu Boss nằm trên cùng (điện thoại) → thanh tiến độ sang bên phải nó (không che người Boss),
## hết chỗ mới xuống dưới; bố cục cảm ứng → ô Echo lên dưới cụm máu. Chỉ gán khi đổi.
func _arrange(game_hud: Control) -> void:
	var bar_h := _overtime_panel.get_combined_minimum_size().y
	var want := Rect2(roundf((size.x - BAR_WIDTH) * 0.5), BAR_TOP, BAR_WIDTH, bar_h)
	var touch := false
	if game_hud != null and is_instance_valid(game_hud):
		touch = game_hud.has_method("is_touch_layout") and bool(game_hud.call("is_touch_layout"))
		var boss_bar := game_hud.get_node_or_null("BossBar") as Control
		if boss_bar is BossStatusBar:
			# khung thu nhỏ: tên to lên cho đọc được, bỏ con số bé xíu trên vạch máu
			(boss_bar as BossStatusBar).min_title_font = BOSS_TITLE_FONT if touch else 0
			if (boss_bar as BossStatusBar).show_value == touch:
				(boss_bar as BossStatusBar).show_value = not touch
		if boss_bar != null and boss_bar.is_visible_in_tree():
			var r := boss_bar.get_global_rect()
			if r.intersects(want):
				var side := Rect2(roundf(r.end.x + 10.0), roundf(r.get_center().y - bar_h * 0.5), BAR_WIDTH_BOSS, bar_h)
				if side.end.x <= size.x - _top_right_width(touch):
					want = side
				else:
					want.position.y = roundf(r.end.y + BAR_BOSS_GAP)
	if not want.is_equal_approx(_bar_rect):
		_bar_rect = want
		_overtime_panel.position = want.position
		_overtime_panel.size = want.size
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
		_echo_root.move_child(_echo_cards[0].panel, 0 if touch else -1)
		if not touch:
			_echo_root.offset_left = -282.0
			_echo_root.offset_right = -18.0
			_echo_root.offset_top = -190.0
			_echo_root.offset_bottom = -190.0 + ECHO_MAIN
	if touch:
		var cluster := game_hud.get_node_or_null("PlayerCluster") as Control
		if cluster != null:
			var c := cluster.get_global_rect()
			var y := roundf(c.end.y + 8.0)
			if absf(_echo_root.offset_top - y) > 1.0:
				_echo_root.offset_left = roundf(c.position.x)
				_echo_root.offset_right = roundf(c.position.x) + ECHO_MAIN + 2.0 * (ECHO_SUB + 8.0)
				_echo_root.offset_top = y
				_echo_root.offset_bottom = y + ECHO_MAIN


## Bề ngang nút Túi / Cài đặt góc phải-trên (điện thoại) – thanh tiến độ không được lấn vào
func _top_right_width(touch: bool) -> float:
	var out := 12.0
	if touch:
		for th in get_tree().get_nodes_in_group(&"touch_host"):
			var tc := th.get("controls") as TouchControls
			for id: StringName in [&"bag", &"settings"]:
				var b := tc.button(id) if tc != null else null
				if b != null and b.is_visible_in_tree():
					out = maxf(out, size.x - b.get_global_rect().position.x + 8.0)
	return out


## Quái đang sống của trận này (trận Boss: quái kèm)
func _enemies() -> Array:
	var d: Variant = timer_source
	if d != null and is_instance_valid(d) and not (d as Object).has_method("alive_enemies"):
		d = (d as Object).get("minions")
	return d.call("alive_enemies") if d != null and is_instance_valid(d) else []


## Lần đầu vạch chuyển cam: nói một lần cho biết hết giờ thì sao.
func _hint_timer() -> void:
	if _timer_hint_checked:
		return
	_timer_hint_checked = true
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm == null or bool(sm.call("get_value", "lessons", "endless_timer", false)):
		return
	sm.call("set_value", "lessons", "endless_timer", true)
	get_tree().call_group("hud", "flash_message", "Hết giờ quái sẽ mạnh lên!", 3.0)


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
	var game_hud := dn.get_parent() as Control if dn != null else null
	_arrange(game_hud)
	_sync_combat_slots(game_hud, not full_modal and not shop_open)

	# Đồng hồ La Hoàn
	var tinfo: Dictionary = {}
	if timer_source != null and is_instance_valid(timer_source) and timer_source.has_method("get_combat_timer_info"):
		tinfo = timer_source.call("get_combat_timer_info")
	var ot_tier := int(tinfo.get("overtime_tier", 0))
	var elapsed := float(tinfo.get("elapsed", 0.0))
	var par := float(tinfo.get("par_time", Rules.par_time_for(rnd)))
	var active := bool(tinfo.get("active", false))
	_stage_lbl.visible = _bar_rect.size.x >= BAR_WIDTH or ot_tier >= 1   # thu gọn cạnh thanh máu Boss: chỉ còn vạch + giờ
	_timer_lbl.visible = ot_tier == 0
	# ngoài trận thì bỏ hẳn: bảng nằm giữa-trên, che quầy Bác Thợ Rèn và mũi tên chỉ đường
	_overtime_panel.visible = active and not full_modal and not shop_open
	_pointers.enemies = _enemies() if _overtime_panel.visible else []

	if active:
		if ot_tier >= 1:
			var pct := roundi((Rules.overtime_dmg_mult(ot_tier) - 1.0) * 100.0)
			_stage_lbl.text = ("+%d%%" if _bar_rect.size.x < BAR_WIDTH else "Quái mạnh +%d%%") % pct
			_timer_lbl.text = ""
			_timer_bar.max_value = Rules.OVERTIME_STEP_SEC
			_timer_bar.value = Rules.OVERTIME_STEP_SEC - float(tinfo.get("next_step_in", 0.0))
			if _last_ot_visual != 3:
				_last_ot_visual = 3
				_stage_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.72, 0.66))
				_skull.modulate = Color("#FF5A4A")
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
				_skull.modulate = Color("#FFAC47") if mode == 2 else Color(1, 1, 1, 0.75)
				if mode == 2:
					_hint_timer()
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
	# [id, giây còn hồi] theo thứ tự ô
	var shown: Array = [[main_id, float(e_state.get("main_cd_left", 0.0))]]
	for s_entry in subs:
		shown.append([String(s_entry.get("id", "")), float(s_entry.get("cd_left", 0.0))])
	var sig := ",".join(shown.map(func(e: Array) -> String: return e[0]))
	if sig != _last_echo_sig:
		_last_echo_sig = sig
		_rebuild_echo_icons(shown)
	for i in _echo_cards.size():
		var card: Dictionary = _echo_cards[i]
		var on: bool = i < shown.size() and shown[i][0] != ""
		(card.panel as Control).visible = on
		if on:
			var left: float = shown[i][1]
			(card.veil as Control).visible = left > 0.05
			(card.cd_lbl as Label).text = str(ceili(left)) if left > 0.05 else ""
			if i == 0:
				_main_ready_shimmer.visible = left <= 0.05


func _rebuild_echo_icons(shown: Array) -> void:
	for i in _echo_cards.size():
		var iw := _echo_cards[i].icon_wrap as CenterContainer
		for c in iw.get_children():
			c.queue_free()
		if i < shown.size() and shown[i][0] != "":
			var px: float = float(_echo_cards[i].px) - 8.0
			iw.add_child(UITheme.create_icon(shown[i][0], Vector2(px, px)))
