extends Control

## HUD bổ sung cho Chế độ Vô Tận (ADR 0005 – tách hoàn toàn khỏi GameHud cốt truyện):
## - Đỉnh giữa: thanh tiến độ mảnh – Giai đoạn-Trận + thời gian còn lại trước khi quái mạnh lên; quá giờ thì đỏ, ghi
##   quái mạnh thêm bao nhiêu, vạch chạy tới bậc kế. Thanh máu Boss ở trên cùng (điện thoại) → tự xuống ngay dưới nó.
## - Tắt DayNightIndicator (Mặt Trời) trong Endless, ẩn thông báo HudFeedback/HUD nền khi mở Chọn Lõi/Vũ khí.
## - Trái trên: khung Foxy (endless_status_panel.gd) thay cụm máu cũ.
## - Phải dưới: Echo Chính + tối đa 2 Echo Dự Bị tròn, đang hồi thì quét tối theo kim đồng hồ + số giây; điện thoại: dời
##   lên dưới cụm máu trái-trên (góc phải dưới là nút Nhảy / Lướt).
## - Máy tính: ô vũ khí là tranh vũ khí thật; hai ô chiêu E / R bên dưới (đủ năng lượng thì sáng, Nộ dâng dần trong ô R).

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const Touch := preload("res://ui/touch/touch_host.gd")

const HudText := preload("res://ui/hud/hud_text.gd")
const Tile := preload("res://ui/hud/hud_tile.gd")
const StatusPanel := preload("res://ui/endless/endless_status_panel.gd")
## vũ khí → [ô vũ khí, ô chiêu E, ô chiêu R] (tools/build_endless_hud_art.py)
const TILES := {
	&"Sword": [preload("res://assets/ui/endless/hud/tile_sword.webp"), preload("res://assets/ui/endless/hud/tile_sword_e.webp"), preload("res://assets/ui/endless/hud/tile_sword_ult.webp")],
	&"Fan": [preload("res://assets/ui/endless/hud/tile_fan.webp"), preload("res://assets/ui/endless/hud/tile_fan_e.webp"), preload("res://assets/ui/endless/hud/tile_fan_ult.webp")],
	&"Gun": [preload("res://assets/ui/endless/hud/tile_gun.webp"), preload("res://assets/ui/endless/hud/tile_gun_e.webp"), preload("res://assets/ui/endless/hud/tile_gun_ult.webp")],
	&"Hammer": [preload("res://assets/ui/endless/hud/tile_hammer.webp"), preload("res://assets/ui/endless/hud/tile_hammer_e.webp"), preload("res://assets/ui/endless/hud/tile_hammer_ult.webp")],
}
const FRAME_GOLD := Color("#e0ac50")
const FRAME_IDLE := Color("#8d7a5c")
const TILE_PAD := 5.0

const HUD_LAYER_NAME := "EndlessHUD"
const HUD_SCENE_PATH := "res://ui/endless/endless_hud_overlay.tscn"

## Thanh tiến độ (canvas 1152 × 648): bề ngang, lề trên, khe dưới thanh máu Boss.
const BAR_WIDTH := 236.0
## Điện thoại, trận Boss: thanh thu gọn nằm bên phải thanh máu Boss
const BAR_WIDTH_BOSS := 132.0
const SKULL := preload("res://assets/ui/icon-skull.svg")
const POINTERS := preload("res://ui/endless/endless_enemy_pointers.gd")
const BOSS_TITLE_FONT := 19
const BAR_TOP := 10.0
const BAR_BOSS_GAP := 4.0
const ECHO_MAIN := 72.0
const ECHO_SUB := 54.0
const SKILL_SIZE := 60.0
## Cụm Echo (máy tính): lề dưới lúc đánh thường · khi thanh Boss / cuốn sổ chiếm góc dưới
const ECHO_LOW := 20.0
const ECHO_HIGH := 128.0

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
## Ô Echo: [0] = Echo Chính, còn lại = Dự Bị
var _echo_cards: Array[Tile] = []
var _status: StatusPanel
var _skills: VBoxContainer
var _skill_e: Tile
var _skill_r: Tile
var _last_echo_sig: String = ""
var _sb_ot_normal: StyleBoxTexture
var _sb_ot_danger: StyleBoxTexture
var _sb_bar_ok: StyleBoxFlat
var _sb_bar_warn: StyleBoxFlat
var _sb_bar_danger: StyleBoxFlat
var _last_ot_visual: int = -1
var _echo_touch := false
## Góc phải-dưới trống (đang đánh trận thường: cuốn sổ ẩn)
var _corner_free := false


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
	_status = StatusPanel.new()
	_status.visible = false
	add_child(_status)

	# 1. Đỉnh giữa: thanh tiến độ mảnh, nền mờ không viền
	_overtime_panel = PanelContainer.new()
	_overtime_panel.name = "OvertimePanel"
	_overtime_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_rect = Rect2()
	_sb_ot_normal = _bar_panel_style(Color.WHITE)
	_sb_ot_danger = _bar_panel_style(Color(4.2, 0.9, 1.1))
	_sb_bar_ok = UITheme.make_panel_style(Color("#38D6B4"), Color(0, 0, 0, 0), 0, 3)
	_sb_bar_warn = UITheme.make_panel_style(Color("#FFAC47"), Color(0, 0, 0, 0), 0, 3)
	_sb_bar_danger = UITheme.make_panel_style(UITheme.COLOR_DANGER, Color(0, 0, 0, 0), 0, 3)
	_last_ot_visual = -1
	_overtime_panel.add_theme_stylebox_override(&"panel", _sb_ot_normal)
	add_child(_overtime_panel)

	# một hàng: [5-2] ▬▬▬▬ (đầu lâu) 0:42 – vạch chạy tới đầu lâu = lúc quái mạnh lên (không phải hết giờ là thua)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	_overtime_panel.add_child(row)
	_stage_lbl = _lbl("1-1", 19, UITheme.COLOR_GOLD_BRIGHT)
	row.add_child(_stage_lbl)
	_timer_bar = ProgressBar.new()
	_timer_bar.name = "OvertimeBar"
	_timer_bar.custom_minimum_size = Vector2(0, 9)
	_timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer_bar.show_percentage = false
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_bar.max_value = 45.0
	_timer_bar.value = 0.0
	_timer_bar.add_theme_stylebox_override(&"background", UITheme.make_panel_style(Color(0.07, 0.04, 0.03), FRAME_GOLD.darkened(0.25), 1, 4))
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
	_timer_lbl = _lbl("0:45", 19, HudText.CREAM)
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
	_echo_root.offset_top = -ECHO_HIGH - ECHO_MAIN
	_echo_root.offset_bottom = -ECHO_HIGH
	_echo_root.alignment = BoxContainer.ALIGNMENT_END
	_echo_root.add_theme_constant_override(&"separation", 8)
	add_child(_echo_root)
	_echo_cards = [_make_echo_card("MainEchoHud", ECHO_MAIN)]
	for i in 2:
		_echo_cards.append(_make_echo_card("SubEchoHud_%d" % i, ECHO_SUB))
	for i: int in [1, 2, 0]:
		_echo_root.add_child(_echo_cards[i])

	# 3. Máy tính: ô chiêu E / R
	_skills = VBoxContainer.new()
	_skills.name = "SkillSlots"
	_skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skills.add_theme_constant_override(&"separation", 4)
	_skills.visible = false
	add_child(_skills)
	_skill_e = _make_skill("SkillE", "skill")
	_skill_r = _make_skill("SkillR", "ult")


func _make_echo_card(n: String, px: float) -> Tile:
	var t := Tile.new()
	t.name = n
	t.round_shape = true
	t.glow_color = UITheme.COLOR_ECHO_CYAN
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.visible = false
	return t


func _make_skill(n: String, step: String) -> Tile:
	var t := Tile.new()
	t.name = n
	t.frame = FRAME_GOLD
	t.custom_minimum_size = Vector2(SKILL_SIZE, SKILL_SIZE)
	_skills.add_child(t)
	var caps: Array = TutorialOverlay.key_caps(step)
	t.key = String(caps[0]) if not caps.is_empty() else ""
	return t


## Máy tính: ô vũ khí là tranh vũ khí thật (cái đang cầm to hơn, viền vàng sáng), chưa có thì ẩn; hai ô chiêu ngay dưới ô cuối.
func _sync_combat_slots(game_hud: Control, shown: bool) -> void:
	var bar := game_hud.get_node_or_null("%WeaponBar") as WeaponBar if game_hud != null and is_instance_valid(game_hud) else null
	var foxy := get_tree().get_first_node_in_group("player")
	var w := StringName(String(foxy.get("current_weapon"))) if foxy != null else &""
	_skills.visible = shown and bar != null and bar.is_visible_in_tree() and TILES.has(w)
	if bar == null:
		return
	var bottom := 0.0
	for slot: WeaponSlot in bar.find_children("*", "WeaponSlot", true, false):
		var tile := slot.get_node_or_null("Tile") as Tile
		if tile == null:
			tile = _dress_slot(slot)
		slot.visible = not slot.locked
		tile.frame = FRAME_GOLD if slot.active else FRAME_IDLE
		tile.glow = slot.active
		tile.modulate = Color.WHITE if slot.active else Color(0.74, 0.72, 0.7)
		tile.scale = Vector2.ONE * (1.14 if slot.active else 1.0)
		tile.pivot_offset = Vector2(0.0, tile.size.y * 0.5)
		if slot.visible:
			bottom = maxf(bottom, slot.get_global_rect().end.y)
	if _skills.visible:
		_skills.position = Vector2(roundf(bar.get_global_rect().position.x - TILE_PAD), roundf(bottom + 12.0))
		_paint_skills(foxy, w)


## Phủ tranh lên ô vũ khí của HUD chung (chỉ trong Vô Tận)
func _dress_slot(slot: WeaponSlot) -> Tile:
	var tile := Tile.new()
	tile.name = "Tile"
	slot.normal_style = null
	slot.active_style = null
	slot.inactive_alpha = 1.0
	for n: String in ["Icon", "Name", "Key"]:
		var c := slot.get_node_or_null(n) as CanvasItem
		if c != null:
			c.self_modulate.a = 0.0
	slot.add_child(tile)
	tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -int(TILE_PAD))
	tile.texture = (TILES.get(StringName(slot.weapon_name), TILES[&"Sword"]) as Array)[0]
	tile.key = slot.key_label
	return tile


func _paint_skills(foxy: Node, w: StringName) -> void:
	_skill_e.texture = TILES[w][1]
	_skill_r.texture = TILES[w][2]
	var known := Touch.skill_known(foxy, "e", w)
	var enhanced: bool = w == &"Gun" and foxy.get("is_gun_enhanced") == true
	_skill_e.dimmed = not known or not (enhanced or Touch.can_pay_e(foxy, w))
	_skill_e.glow = known and enhanced
	var k := clampf(float(foxy.get("ultimate_charge")) / maxf(float(foxy.get("ultimate_charge_max")), 1.0), 0.0, 1.0)
	_skill_r.dimmed = k < 1.0 or not Touch.skill_known(foxy, "ult", w)
	_skill_r.fill = k
	_skill_r.glow = not _skill_r.dimmed


func _bar_panel_style(tint: Color) -> StyleBoxTexture:
	var sb := HudText.band(false, 26.0, 1.0)
	sb.modulate_color = tint
	return sb


## Xếp theo HUD nền: thanh máu Boss nằm trên cùng (điện thoại) → thanh tiến độ sang bên phải nó (không che người Boss),
## hết chỗ mới xuống dưới; bố cục cảm ứng → ô Echo lên dưới cụm máu. Chỉ gán khi đổi.
func _arrange(game_hud: Control) -> void:
	var bar_h := _overtime_panel.get_combined_minimum_size().y
	var want := Rect2(roundf((size.x - BAR_WIDTH) * 0.5), BAR_TOP, BAR_WIDTH, bar_h)
	var touch := false
	var boss_bar: Control = null
	if game_hud != null and is_instance_valid(game_hud):
		touch = game_hud.has_method("is_touch_layout") and bool(game_hud.call("is_touch_layout"))
		boss_bar = game_hud.get_node_or_null("BossBar") as Control
		if boss_bar is BossStatusBar:
			# khung thu nhỏ: tên to lên cho đọc được, bỏ con số bé xíu trên vạch máu
			(boss_bar as BossStatusBar).min_title_font = BOSS_TITLE_FONT
			if (boss_bar as BossStatusBar).show_value == touch:
				(boss_bar as BossStatusBar).show_value = not touch
			if not boss_bar.has_meta("endless_style"):
				boss_bar.set_meta("endless_style", true)
				(boss_bar.get_node("%Title") as Label).add_theme_font_override(&"font", HudText.heavy())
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
		_echo_root.move_child(_echo_cards[0], 0 if touch else -1)
		if not touch:
			_echo_root.offset_left = -282.0
			_echo_root.offset_right = -18.0
	if not touch:
		var low := _corner_free and not (boss_bar != null and boss_bar.is_visible_in_tree())
		_echo_root.offset_bottom = -ECHO_LOW if low else -ECHO_HIGH
		_echo_root.offset_top = _echo_root.offset_bottom - ECHO_MAIN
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


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", HudText.heavy())
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)
	l.add_theme_color_override(&"font_outline_color", HudText.INK)
	l.add_theme_constant_override(&"outline_size", 5)
	return l


func _fmt_sec(sec: float) -> String:
	var s := maxi(int(floor(sec)), 0)
	return "%d:%02d" % [s / 60, s % 60]


func _process(delta: float) -> void:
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
	_corner_free = int(erm.get("state")) == int(erm.RunState.COMBAT_WAVE)
	_arrange(game_hud)
	var cluster := game_hud.get_node_or_null("%PlayerCluster") as PlayerStatusCluster if game_hud != null else null
	_status.visible = cluster != null and not full_modal and not shop_open
	if _status.visible:
		_status.sync(cluster, erm.get("combat_modifier"), delta)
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
			_stage_lbl.text = ("+%d%%" if _bar_rect.size.x < BAR_WIDTH else "Quái +%d%%") % pct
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
	# [id, giây còn hồi, cả lượt hồi] theo thứ tự ô
	var shown: Array = [[main_id, float(e_state.get("main_cd_left", 0.0)), float(e_state.get("main_cd_total", 0.0))]]
	for s_entry in subs:
		shown.append([String(s_entry.get("id", "")), float(s_entry.get("cd_left", 0.0)), float(s_entry.get("cd_total", 0.0))])
	var sig := ",".join(shown.map(func(e: Array) -> String: return e[0]))
	if sig != _last_echo_sig:
		_last_echo_sig = sig
		_rebuild_echo_icons(shown)
	for i in _echo_cards.size():
		var card := _echo_cards[i]
		card.visible = i < shown.size() and shown[i][0] != ""
		if card.visible:
			var left: float = shown[i][1]
			card.cooldown = clampf(left / maxf(shown[i][2], left), 0.0, 1.0) if left > 0.05 else 0.0
			card.seconds = str(ceili(left)) if left > 0.05 else ""
			card.glow = i == 0 and left <= 0.05


func _rebuild_echo_icons(shown: Array) -> void:
	for i in mini(_echo_cards.size(), shown.size()):
		_echo_cards[i].texture = UITheme.item_icon_texture(shown[i][0]) if shown[i][0] != "" else null
