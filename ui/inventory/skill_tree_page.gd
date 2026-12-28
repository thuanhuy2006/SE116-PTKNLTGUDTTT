@tool
class_name SkillTreePage
extends Control

## Trang Cây kỹ năng trong cuốn sách túi đồ (tab "Kỹ năng").
## Toàn bộ cây node, đường nối, 4 tab vũ khí, thanh nguyên liệu, ô ảnh tĩnh phóng lớn (`InfoIcon` –
## không dùng video preview), mô tả và nút Mở khóa (`TexturedActionButton`) đều được tác giả trong
## `skill_tree_page.tscn`.
## THỤ ĐỘNG: không autoload, không input, không `disabled =`, không `connect(`, không `func _draw`,
## không `load`/`preload`, không signal nghiệp vụ.

const MAT_ORDER: Array[String] = ["amber", "sand_gem", "swamp_scale", "fire_stone"]
const WEAPON_ORDER: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]
const CONN_COLOR_OFF := Color(0.352941, 0.27451, 0.196078, 0.8)
const CONN_COLOR_ON := Color(0.788235, 0.560784, 0.180392, 1.0)
const PILL_MIN_H := 44.0
const DESC_X := 800.0
const DESC_W := 560.0
const BUTTON_TOP_Y := 660.0
const BUTTON_END_Y := 716.0

@export_group("Weapon Tab Styles")
@export var tab_active_style: StyleBoxFlat
@export var tab_unlocked_style: StyleBoxFlat
@export var tab_locked_style: StyleBoxFlat
@export_group("")

@export_group("Scroll Styles")
@export var scroll_track_style: StyleBoxFlat
@export var scroll_grabber_style: StyleBoxFlat
@export var scroll_grabber_hover_style: StyleBoxFlat
@export_group("")

var weapon: StringName = &"Sword"
var selected: String = "basic"

@onready var close_button: Button = %SkillsCloseButton
@onready var unlock_button: TexturedActionButton = %UnlockButton
@onready var _tree_root: Control = $TreeRoot
@onready var _lock_note: Label = %LockNote
@onready var _info_icon: SkillNodeCard = %InfoIcon
@onready var _info_title: Label = %InfoTitle
@onready var _info_kind: Label = %InfoKind
@onready var _cost_pill: PanelContainer = %CostPill
@onready var _info_cost: RichTextLabel = %InfoCost
@onready var _info_desc: RichTextLabel = %InfoDesc
@onready var _hint_label: Label = %SkillsHintLabel
@onready var _tab_sword: Button = $WeaponTabs/Tab_Sword
@onready var _tab_fan: Button = $WeaponTabs/Tab_Fan
@onready var _tab_gun: Button = $WeaponTabs/Tab_Gun
@onready var _tab_hammer: Button = $WeaponTabs/Tab_Hammer
@onready var _node_basic: SkillNodeCard = $TreeRoot/Node_basic
@onready var _node_e: SkillNodeCard = $TreeRoot/Node_e
@onready var _node_hold: SkillNodeCard = $TreeRoot/Node_hold
@onready var _node_ult: SkillNodeCard = $TreeRoot/Node_ult
@onready var _node_dash: SkillNodeCard = $TreeRoot/Node_dash
@onready var _conn_basic_e: Node = $TreeRoot/TreeLines/Conn_basic_e
@onready var _conn_basic_hold: Node = $TreeRoot/TreeLines/Conn_basic_hold
@onready var _conn_e_ult: Node = $TreeRoot/TreeLines/Conn_e_ult
@onready var _conn_hold_dash: Node = $TreeRoot/TreeLines/Conn_hold_dash
@onready var _mat_amber: Label = %MaterialsBar/Mat_amber/Count
@onready var _mat_sand: Label = %MaterialsBar/Mat_sand_gem/Count
@onready var _mat_swamp: Label = %MaterialsBar/Mat_swamp_scale/Count
@onready var _mat_fire: Label = %MaterialsBar/Mat_fire_stone/Count


func _ready() -> void:
	_apply_scroll_styles()


func _apply_scroll_styles() -> void:
	if _info_desc == null:
		return
	var sb_bar := _info_desc.get_v_scroll_bar()
	if sb_bar == null:
		return
	sb_bar.custom_minimum_size.x = 6.0
	if scroll_track_style != null:
		sb_bar.add_theme_stylebox_override(&"scroll", scroll_track_style)
	if scroll_grabber_style != null:
		sb_bar.add_theme_stylebox_override(&"grabber", scroll_grabber_style)
	if scroll_grabber_hover_style != null:
		sb_bar.add_theme_stylebox_override(&"grabber_highlight", scroll_grabber_hover_style)
		sb_bar.add_theme_stylebox_override(&"grabber_pressed", scroll_grabber_hover_style)


func get_weapon_tabs() -> Dictionary:
	return {
		&"Sword": _tab_sword,
		&"Fan": _tab_fan,
		&"Gun": _tab_gun,
		&"Hammer": _tab_hammer,
	}


func get_node_buttons() -> Dictionary:
	return {
		"basic": _node_basic,
		"e": _node_e,
		"hold": _node_hold,
		"ult": _node_ult,
		"dash": _node_dash,
	}


func get_info_icon() -> SkillNodeCard:
	return _info_icon


func set_material_counts(counts: Dictionary, tooltips: Dictionary = {}) -> void:
	var labels := {
		"amber": _mat_amber,
		"sand_gem": _mat_sand,
		"swamp_scale": _mat_swamp,
		"fire_stone": _mat_fire,
	}
	for k: String in MAT_ORDER:
		var lbl := labels.get(k) as Label
		if lbl == null:
			continue
		lbl.text = str(int(counts.get(k, 0)))
		if tooltips.has(k):
			lbl.tooltip_text = String(tooltips[k])


## Host giữ quyền gán `tab.disabled`; hàm này chỉ cập nhật giao diện (nền, gạch màu vũ khí, ổ khóa).
func set_weapon_tabs_state(active_weapon: StringName, states: Dictionary) -> void:
	weapon = active_weapon
	var tabs := get_weapon_tabs()
	for w: StringName in WEAPON_ORDER:
		var btn := tabs.get(w) as Button
		if btn == null:
			continue
		var st: Dictionary = states.get(w, {})
		var is_active := w == active_weapon
		var is_locked := bool(st.get("locked", false))
		var accent_col: Color = st.get("glow", Color(0.94902, 0.662745, 0.231373, 1.0))
		btn.tooltip_text = String(st.get("tooltip", ""))
		var style: StyleBoxFlat = tab_active_style if is_active else (tab_locked_style if is_locked else tab_unlocked_style)
		if style != null:
			for sn: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
				btn.add_theme_stylebox_override(sn, style)
		var text_col := Color(0.227451, 0.168627, 0.109804, 1.0) if not is_locked else Color(0.227451, 0.168627, 0.109804, 0.42)
		for cn: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_disabled_color", &"font_focus_color"]:
			btn.add_theme_color_override(cn, text_col)
		var bar := btn.get_node_or_null("AccentBar") as ColorRect
		if bar != null:
			bar.visible = is_active
			bar.color = accent_col.darkened(0.1)
		var lock_ic := btn.get_node_or_null("LockIcon") as TextureRect
		if lock_ic != null:
			lock_ic.visible = is_locked


func set_tree_available(avail: bool, note_text := "") -> void:
	if _tree_root != null:
		_tree_root.visible = avail
	if _lock_note != null:
		_lock_note.visible = not avail
		if note_text != "":
			_lock_note.text = note_text
	for c: Control in [_info_icon, _info_title, _info_kind, _cost_pill, _info_desc]:
		if c != null:
			c.visible = avail
	if not avail and unlock_button != null:
		unlock_button.visible = false


func set_tree_state(node_states: Dictionary, selected_id: String, glow: Color) -> void:
	selected = selected_id
	var nodes := get_node_buttons()
	for id: String in nodes:
		var card := nodes[id] as SkillNodeCard
		if card == null:
			continue
		var st: Dictionary = node_states.get(id, {})
		card.set_state(
			bool(st.get("owned", false)),
			bool(st.get("reachable", false)),
			bool(st.get("affordable", false)),
			id == selected_id,
			glow,
			st.get("icon") as Texture2D,
			String(st.get("name", "")),
			String(st.get("kind", ""))
		)
	var conns := {
		"e": _conn_basic_e,
		"hold": _conn_basic_hold,
		"ult": _conn_e_ult,
		"dash": _conn_hold_dash,
	}
	for target_id: String in conns:
		var conn := conns[target_id] as Node
		if conn == null:
			continue
		var owned_target := bool((node_states.get(target_id, {}) as Dictionary).get("owned", false))
		_paint_connector(conn, owned_target, glow)


func _paint_connector(conn: Node, on: bool, glow: Color) -> void:
	var glow_line := conn.get_node_or_null("GlowLine") as Line2D
	var main_line := conn.get_node_or_null("MainLine") as Line2D
	var chev := conn.get_node_or_null("Chevron") as Label
	if glow_line != null:
		glow_line.visible = on
		glow_line.default_color = Color(glow.r, glow.g, glow.b, 0.35)
	if main_line != null:
		main_line.default_color = CONN_COLOR_ON if on else CONN_COLOR_OFF
		main_line.width = 5.0 if on else 3.5
	if chev != null:
		chev.add_theme_color_override(&"font_color", CONN_COLOR_ON if on else CONN_COLOR_OFF)


## Cập nhật trang phải với ảnh tĩnh phóng lớn (`InfoIcon` icon-only) và thông tin kỹ năng.
## Host tự gán `unlock_button.disabled`.
func set_detail_state(data: Dictionary) -> void:
	var avail := bool(data.get("available", true))
	if not avail:
		return
	if _info_icon != null:
		_info_icon.set_state(
			bool(data.get("owned", false)),
			bool(data.get("reachable", false)),
			bool(data.get("affordable", false)),
			false,
			data.get("glow", Color(0.94902, 0.662745, 0.231373, 1.0)) as Color,
			data.get("icon") as Texture2D
		)
	if _info_title != null:
		_info_title.text = String(data.get("name", ""))
	if _info_kind != null:
		_info_kind.text = String(data.get("kind", ""))
	if _info_desc != null:
		_info_desc.text = String(data.get("desc", ""))
		_info_desc.scroll_to_line(0)
	if _info_cost != null:
		_info_cost.text = String(data.get("cost_bbcode", ""))
	var line_count := maxi(1, int(data.get("cost_lines", 1)))
	var pill_h := maxf(PILL_MIN_H, 16.0 + 26.0 * float(line_count))
	if _info_cost != null:
		_info_cost.custom_minimum_size = Vector2(528.0, 26.0 * float(line_count))
		_info_cost.size = Vector2(528.0, 26.0 * float(line_count))
	if _cost_pill != null:
		_cost_pill.custom_minimum_size = Vector2(556.0, pill_h)
		_cost_pill.size = Vector2(556.0, pill_h)
		_cost_pill.position = Vector2(800.0, 478.0)
	var learned := bool(data.get("learned", false))
	if unlock_button != null:
		unlock_button.visible = not learned
		unlock_button.text = String(data.get("unlock_text", "Mở khóa"))
	if _info_desc != null and _cost_pill != null:
		var dy := _cost_pill.position.y + pill_h + 12.0
		var bottom := BUTTON_END_Y if learned else (BUTTON_TOP_Y - 12.0)
		_info_desc.position = Vector2(DESC_X, dy)
		_info_desc.size = Vector2(DESC_W, maxf(bottom - dy, 48.0))


func set_hint_text(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


func flash_unlocked(id: String) -> void:
	var card := get_node_buttons().get(id) as SkillNodeCard
	if card != null:
		card.flash()
	if _info_icon != null:
		_info_icon.flash()
