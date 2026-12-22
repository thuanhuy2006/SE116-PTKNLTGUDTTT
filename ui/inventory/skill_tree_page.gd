class_name SkillTreePage
extends Control

## Trang Cây kỹ năng trong túi đồ (InventoryUI, tab "Kỹ năng") – vẽ trên chính 2 trang sách của túi đồ
## (InventoryUI tô giấy sậm hơn một chút khi ở tab này để các ô kỹ năng nổi lên).
## - Trang trái: tiêu đề, 4 tab vũ khí (Kiếm / Quạt / Súng / Búa – vũ khí chưa nhận thì mờ + ổ khóa),
##   cây kỹ năng nằm ngang (trái → phải) theo `WeaponSkills.TREES`, nối bằng đường gấp khúc.
## - Mỗi ô: ô vuông nền tối + biểu tượng kỹ năng (`WeaponSkills.icon_texture`, chưa có ảnh → `SkillIcons` vẽ bằng code)
##   + quầng sáng màu vũ khí. 3 trạng thái: CHƯA HỌC ĐƯỢC = tối + ổ khóa; HỌC ĐƯỢC (đủ điều kiện + nguyên liệu) = sáng,
##   quầng sáng như ô đã học; ĐÃ HỌC = sáng + dấu tích xanh góc dưới trái.
## - Trang phải: số nguyên liệu đang có, ảnh lớn ô đang chọn, tên, giá (đỏ khi thiếu), mô tả, nút Mở khóa.
## - Chưa có Bí kíp Hộ Vệ (Bác Thợ Rèn) thì cả cây bị khóa (`WeaponSkills.tree_available`).

signal unlocked(weapon: StringName, id: String)
signal close_requested

const SLOT := preload("res://ui/inventory/inventory_slot.gd")
const ICONS := preload("res://ui/inventory/skill_icons.gd")
const SQUARE := 116.0                       # cạnh ô vuông kỹ năng
const NODE_SIZE := Vector2(196, 172)        # khối = ô vuông + tên + mô tả ngắn (bấm chữ cũng chọn)
const COL_W := 212.0
const ROW_H := 122.0
const GRID_ORIGIN := Vector2(52, 127)       # góc trên trái khối ô cột 0, hàng 0 – 3 cột căn giữa trang trái (tâm x 362)
const TAB_Y := 110.0
const INFO_ICON := Rect2(948, 104, 260, 260)
const INFO_X := 790.0
const INFO_W := 576.0
const PILL_RECT := Rect2(800, 496, 556, 42)   # nhãn giá 1 dòng – nhiều điều kiện thì cao thêm PILL_LINE / dòng
const PILL_LINE := 26.0
const BUTTON_RECT := Rect2(950, 664, 256, 58)
const DESC_RECT := Rect2(800, 542, 560, 106)   # khung mô tả (cuộn được)
const MAT_ORDER := ["amber", "sand_gem", "swamp_scale", "fire_stone"]

## Ô kỹ năng ở trang trái: dòng đậm = TÊN kỹ năng, dòng nhạt = LOẠI kỹ năng
const KIND_LABEL := {
	"basic": "Tấn công thường",
	"hold": "Trọng kích",
	"dash": "Tấn công khi lướt",
	"e": "Chiến kỹ",
	"ult": "Tuyệt kỹ",
}


const C_INK := Color("#3A2B1C")
const C_INK_SOFT := Color("#6B5741")
const C_HEADER := Color("#3B2A1A")
const C_LINE := Color("#5A4632")
const C_LINE_ON := Color("#C98F2E")
const C_OPEN := Color("#F3EAD6")
const C_LOCKED := Color("#B8AC95")
const C_RED := Color("#A3321F")
const C_GREEN := Color("#3E8B2E")
const C_SQ_DARK := Color("#2B2219")
const C_SQ_LOCKED := Color("#3A332B")
## Quầng sáng quanh ô: ô ở cây (trang trái) và ảnh lớn (trang phải – sáng hơn); độ đậm chuẩn hóa theo độ sáng màu `AURA_LUMA`
const AURA_ALPHA := 0.55
const AURA_SIZE := 16.0
const AURA_ALPHA_BIG := 0.85
const AURA_SIZE_BIG := 26.0
const AURA_LUMA := 0.7

var weapon: StringName = &"Sword"
var selected := "basic"

var _tabs := {}                 # weapon -> Button
var _node_btns := {}            # id -> SkillNodeButton
var _tree_layer: Control
var _info_title: Label
var _pill_rect := PILL_RECT
var _info_kind: Label
var _info_desc: RichTextLabel
var _info_cost: RichTextLabel
var _info_icon: SkillNodeButton
var _unlock_btn: Button
var _lock_note: Label
var _mat_labels := {}           # kind -> Label
var _title_font: Font
var _body_font: Font
var _bold_font: Font


func _init() -> void:
	name = "SkillTreePage"
	size = Vector2(1440, 800)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_font = SLOT.make_trajan_font(3)
	_body_font = SLOT.make_book_font(false, false, 400)
	_bold_font = SLOT.make_book_font(true, false, 700)
	_build()


func _build() -> void:
	# ----- trang trái -----
	var title := _label("KỸ NĂNG", SLOT.make_trajan_font(4), 44, C_HEADER)
	title.position = Vector2(62, 38)
	title.size = Vector2(600, 62)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(1.0, 0.97, 0.9, 0.5))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 2)
	add_child(title)

	var x := 62.0
	for w in WeaponSkills.WEAPONS:
		var b := WeaponTab.new()
		b.name = "Tab_%s" % w
		b.text = WeaponSkills.WEAPON_NAME[w]
		b.weapon = w
		b.position = Vector2(x, TAB_Y)
		b.size = Vector2(138, 46)
		b.add_theme_font_override("font", _bold_font)
		b.add_theme_font_size_override("font_size", 21)
		b.pressed.connect(select_weapon.bind(w))
		add_child(b)
		_tabs[w] = b
		x += 154.0

	_tree_layer = TreeLines.new()
	_tree_layer.name = "Tree"
	_tree_layer.page = self
	_tree_layer.size = size
	_tree_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tree_layer)

	_lock_note = _label("", _body_font, 26, C_INK_SOFT)
	_lock_note.position = Vector2(80, 330)
	_lock_note.size = Vector2(560, 160)
	_lock_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_note.visible = false
	add_child(_lock_note)

	# ----- trang phải -----
	var close := InventoryUI.CloseBookButton.new()
	close.name = "CloseButton"
	close.position = Vector2(1344, 42)
	close.size = Vector2(48, 48)
	close.pressed.connect(func() -> void: close_requested.emit())
	add_child(close)

	# số nguyên liệu đang có (4 loại) – hàng trên cùng trang phải
	var mats := HBoxContainer.new()
	mats.name = "Materials"
	mats.position = Vector2(INFO_X, 50)
	mats.size = Vector2(INFO_W - 40, 36)
	mats.alignment = BoxContainer.ALIGNMENT_CENTER
	mats.add_theme_constant_override("separation", 26)
	mats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mats)
	for k in MAT_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := MatIcon.new()
		ic.kind = k
		ic.custom_minimum_size = Vector2(32, 32)
		row.add_child(ic)
		var l := _label("0", _bold_font, 22, C_INK)
		l.tooltip_text = GameMaterials.display_name(k)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		_mat_labels[k] = l
		mats.add_child(row)

	# ảnh lớn của ô đang chọn
	_info_icon = SkillNodeButton.new()
	_info_icon.name = "InfoIcon"
	_info_icon.icon_only = true
	_info_icon.position = INFO_ICON.position
	_info_icon.size = INFO_ICON.size
	_info_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info_icon)

	_info_title = _label("", SLOT.make_trajan_font(2), 40, C_HEADER)
	_info_title.position = Vector2(INFO_X - 20, 388)
	_info_title.size = Vector2(INFO_W + 40, 60)
	_info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_info_title)

	# loại kỹ năng (Tấn công thường / Chiến kỹ / …) – dòng nhạt dưới tên, như ô ở trang trái
	_info_kind = _label("", SLOT.make_book_font(false, true, 400), 22, C_INK_SOFT)
	_info_kind.position = Vector2(INFO_X, 456)
	_info_kind.size = Vector2(INFO_W, 32)
	_info_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_info_kind)

	_info_cost = RichTextLabel.new()
	_info_cost.name = "Cost"
	_info_cost.bbcode_enabled = true
	_info_cost.scroll_active = false
	_info_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_cost.position = PILL_RECT.position + Vector2(10, 9)
	_info_cost.size = PILL_RECT.size - Vector2(20, 10)
	_info_cost.add_theme_font_override("normal_font", _bold_font)
	_info_cost.add_theme_font_size_override("normal_font_size", 19)
	_info_cost.add_theme_color_override("default_color", C_INK)
	add_child(_info_cost)

	# mô tả chiêu: chữ vừa đọc, dài quá thì cuộn (con lăn chuột / kéo thanh cuộn mảnh bên phải)
	_info_desc = RichTextLabel.new()
	_info_desc.name = "Desc"
	_info_desc.bbcode_enabled = true
	_info_desc.scroll_active = true
	_info_desc.fit_content = false
	_info_desc.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_desc.position = DESC_RECT.position
	_info_desc.size = DESC_RECT.size
	_info_desc.add_theme_font_override("normal_font", _body_font)
	_info_desc.add_theme_font_override("bold_font", _bold_font)
	_info_desc.add_theme_font_size_override("normal_font_size", 20)
	_info_desc.add_theme_font_size_override("bold_font_size", 20)
	_info_desc.add_theme_color_override("default_color", C_INK)
	_info_desc.add_theme_constant_override("line_separation", 3)
	var sb_bar := _info_desc.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.42, 0.33, 0.22, 0.18)
	track.set_corner_radius_all(3)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.42, 0.31, 0.18, 0.7)
	grab.set_corner_radius_all(3)
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(0.55, 0.38, 0.16, 0.9)
	sb_bar.add_theme_stylebox_override("scroll", track)
	sb_bar.add_theme_stylebox_override("grabber", grab)
	sb_bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	sb_bar.add_theme_stylebox_override("grabber_pressed", grab_hi)
	sb_bar.custom_minimum_size.x = 6
	add_child(_info_desc)

	_unlock_btn = UnlockButton.new()
	_unlock_btn.name = "UnlockButton"
	_unlock_btn.text = "Mở khóa"
	_unlock_btn.position = BUTTON_RECT.position
	_unlock_btn.size = BUTTON_RECT.size
	_unlock_btn.add_theme_font_override("font", _bold_font)
	_unlock_btn.add_theme_font_size_override("font_size", 24)
	_unlock_btn.pressed.connect(try_unlock)
	add_child(_unlock_btn)

	var hint := _label(InventoryUI.touch_words("[Chuột trái] Chọn kỹ năng   •   [K] Đóng"), SLOT.make_book_font(false, true, 400), 17, C_INK_SOFT)
	hint.position = Vector2(INFO_X, 734)
	hint.size = Vector2(INFO_W, 26)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)


func _label(t: String, f: Font, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


## Vị trí (góc trên trái) khối ô theo lưới cột / hàng (cây ngang: cột = bậc mở khóa)
static func node_pos(grid: Vector2) -> Vector2:
	return GRID_ORIGIN + Vector2(grid.x * COL_W, grid.y * ROW_H)


## Ô vuông của ô (cột, hàng)
static func square_rect(grid: Vector2, _id := "") -> Rect2:
	var p := node_pos(grid)
	return Rect2(p + Vector2((NODE_SIZE.x - SQUARE) * 0.5, 0.0), Vector2(SQUARE, SQUARE))


# ---------- dữ liệu ----------

## Mở trang: chọn vũ khí đang cầm (nếu đã có) và làm mới số liệu
func open_with(w: StringName) -> void:
	if not WeaponSkills.has_weapon(w):
		w = &"Sword"
	select_weapon(w)


func select_weapon(w: StringName) -> void:
	if not WeaponSkills.has_weapon(w):
		return
	weapon = w
	selected = "basic"
	_rebuild_nodes()
	refresh()


func _rebuild_nodes() -> void:
	for c in _node_btns.values():
		c.queue_free()
	_node_btns.clear()
	for nd in WeaponSkills.nodes(weapon):
		var b := SkillNodeButton.new()
		b.name = "Node_%s" % nd["id"]
		b.node_id = nd["id"]
		b.weapon = weapon
		b.text = str(nd["name"])
		b.short = str(KIND_LABEL.get(str(nd["id"]), ""))
		b.position = node_pos(nd["pos"])
		b.size = NODE_SIZE
		b.add_theme_font_override("font", _bold_font)
		b.add_theme_font_size_override("font_size", 19)
		b.small_font = _body_font
		b.pressed.connect(select_node.bind(str(nd["id"])))
		add_child(b)
		_node_btns[nd["id"]] = b


func select_node(id: String) -> void:
	selected = id
	Sfx.play(&"ui_click", -6.0, 0.04)
	refresh()


## Làm mới toàn bộ: số nguyên liệu, tab, trạng thái ô, khung mô tả, nút mở khóa
func refresh() -> void:
	for k in _mat_labels:
		(_mat_labels[k] as Label).text = str(GameMaterials.count(k))
	for w in _tabs:
		var t: WeaponTab = _tabs[w]
		t.locked = not WeaponSkills.has_weapon(w)
		t.active = w == weapon
		t.disabled = t.locked
		t.tooltip_text = WeaponSkills.locked_text(w) if t.locked else ""
		t.queue_redraw()
	var avail := WeaponSkills.tree_available()
	_lock_note.visible = not avail
	_lock_note.text = "Cây kỹ năng còn bị phong ấn.\nNhận Bí kíp Hộ Vệ từ Bác Thợ Rèn (Ngã ba, Rừng Rậm) để mở."
	for id in _node_btns:
		var b: SkillNodeButton = _node_btns[id]
		b.visible = avail
		_apply_state(b, id)
		b.selected = id == selected
		b.queue_redraw()
	_tree_layer.visible = avail
	_tree_layer.queue_redraw()
	_refresh_info(avail)
	queue_redraw()


func _apply_state(b: SkillNodeButton, id: String) -> void:
	b.weapon = weapon
	b.node_id = id
	b.owned = WeaponSkills.owned(weapon, id)
	b.reachable = WeaponSkills.reqs_met(weapon, id)
	b.affordable = WeaponSkills.can_afford(weapon, id)


func _refresh_info(avail: bool) -> void:
	var nd := WeaponSkills.node(weapon, selected)
	for c in [_info_title, _info_kind, _info_desc, _info_cost, _unlock_btn, _info_icon]:
		(c as Control).visible = avail
	if not avail or nd.is_empty():
		return
	_apply_state(_info_icon, selected)
	_info_icon.queue_redraw()
	_info_title.text = str(nd["name"])
	_info_kind.text = str(KIND_LABEL.get(selected, ""))
	_info_desc.text = str(nd["desc"])
	_info_desc.scroll_to_line(0)
	var owned := WeaponSkills.owned(weapon, selected)
	# nhãn giá: mỗi điều kiện mở khóa một dòng, nhãn cao thêm theo số dòng
	var lines: Array = []
	if selected == "basic":
		lines.append("[color=#3E6B2E]Kỹ năng gốc – có sẵn[/color]")
	elif owned:
		lines.append("[color=#3E6B2E]Đã học[/color]")
	else:
		var cost: Dictionary = nd["cost"]
		for k in cost:
			var have := GameMaterials.count(str(k))
			var col := "#3E6B2E" if have >= int(cost[k]) else "#A3321F"
			lines.append("Cần [color=%s]%s %d / %d[/color]" % [col, GameMaterials.display_name(str(k)), have, int(cost[k])])
		if not WeaponSkills.reqs_met(weapon, selected):
			lines.append("[color=#A3321F]%s[/color]" % str(WeaponSkills.check(weapon, selected)[1]))
	_info_cost.text = "[center]%s[/center]" % "\n".join(lines)
	_pill_rect = Rect2(PILL_RECT.position, Vector2(PILL_RECT.size.x, PILL_RECT.size.y + PILL_LINE * (lines.size() - 1)))
	_info_cost.position = _pill_rect.position + Vector2(10, 8)
	_info_cost.size = _pill_rect.size - Vector2(20, 10)
	# đã học / kỹ năng gốc: ẩn nút Mở khóa, mô tả dùng luôn chỗ của nút
	var learned := owned or selected == "basic"
	_unlock_btn.visible = not learned
	var ok := bool(WeaponSkills.check(weapon, selected)[0])
	_unlock_btn.disabled = not ok
	_unlock_btn.text = "Mở khóa"
	_unlock_btn.queue_redraw()
	var dy := _pill_rect.end.y + 12.0
	var bottom := BUTTON_RECT.end.y if learned else BUTTON_RECT.position.y - 14.0
	_info_desc.position = Vector2(DESC_RECT.position.x, dy)
	_info_desc.size = Vector2(DESC_RECT.size.x, maxf(bottom - dy, 40.0))


func try_unlock() -> void:
	if not WeaponSkills.unlock(weapon, selected):
		Sfx.play(&"ui_click", -8.0, 0.02, 0.7)
		return
	Sfx.play(&"weapon_unlock", -2.0, 0.02)
	var b: SkillNodeButton = _node_btns.get(selected)
	if b:
		b.flash()
	_info_icon.flash()
	unlocked.emit(weapon, selected)
	refresh()


# ---------- vẽ ----------

func _draw() -> void:
	if not WeaponSkills.tree_available():
		return
	# trang phải: nhãn giá bo tròn (như nhãn "Vị trí rơi" của túi đồ)
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.42, 0.33, 0.22, 0.22)
	pill.set_corner_radius_all(21)
	draw_style_box(pill, _pill_rect)


## Lớp đường nối giữa các ô vuông (đường gấp khúc kiểu sơ đồ: ngang – dọc – ngang, nối mép ô vuông)
class TreeLines extends Control:
	var page: SkillTreePage

	func _draw() -> void:
		if page == null:
			return
		var glow: Color = ICONS.glow_color(page.weapon)
		for nd in WeaponSkills.nodes(page.weapon):
			for r in nd["req"]:
				var rn := WeaponSkills.node(page.weapon, str(r))
				if rn.is_empty():
					continue
				var ra := SkillTreePage.square_rect(rn["pos"])
				var rb := SkillTreePage.square_rect(nd["pos"])
				var on := WeaponSkills.owned(page.weapon, str(nd["id"]))
				var a := Vector2(ra.end.x + 6, ra.get_center().y).round()
				var b := Vector2(rb.position.x - 6, rb.get_center().y).round()
				# đường dọc rẽ nhánh lấy giữa TÂM ô cha và tâm ô con → mọi nhánh của một ô cha dùng chung 1 đường dọc
				var mx := roundf((ra.get_center().x + rb.get_center().x) * 0.5)
				var pts := PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, b.y), b])
				if on:
					draw_polyline(pts, Color(glow, 0.35), 11.0, true)
					draw_polyline(pts, C_LINE_ON, 5.0, true)
				else:
					draw_polyline(pts, Color(C_LINE, 0.8), 3.5, true)
				var col := C_LINE_ON if on else Color(C_LINE, 0.8)
				# mũi tên đôi » đặt ĐÚNG GIỮA một đoạn thẳng: nối thẳng hàng → giữa 2 ô; rẽ nhánh → giữa đoạn ngang cuối (vào ô con)
				var mid := (a + b) * 0.5 if absf(a.y - b.y) < 0.5 else Vector2((mx + b.x) * 0.5, b.y)
				_chevrons(mid.round(), col)

	## 2 chữ V » cân giữa quanh điểm `c` (mỗi chữ rộng 7 px, cao 14 px, cách nhau 9 px)
	func _chevrons(c: Vector2, col: Color) -> void:
		for k in 2:
			var cx := c.x + (float(k) - 0.5) * 9.0
			draw_polyline(PackedVector2Array([Vector2(cx - 3.5, c.y - 7), Vector2(cx + 3.5, c.y), Vector2(cx - 3.5, c.y + 7)]),
				col, 3.0, true)


## Ô kỹ năng: ô vuông nền tối + biểu tượng + quầng sáng màu vũ khí, dưới là tên (đậm) và mô tả ngắn.
## Trạng thái: đã học (sáng + tích xanh góc dưới trái) · học được (sáng, quầng như đã học) · chưa học được (tối + ổ khóa).
class SkillNodeButton extends Button:
	var node_id := ""
	var weapon: StringName = &"Sword"
	var short := ""
	var small_font: Font
	var owned := false
	var reachable := false
	var affordable := false
	var selected := false
	var icon_only := false     # chỉ vẽ ô vuông phủ hết node (ảnh lớn ở trang phải)
	var _flash := 0.0

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)

	## Học được: đủ điều kiện + đủ nguyên liệu, chưa học
	func learnable() -> bool:
		return reachable and affordable and not owned

	func bright() -> bool:
		return owned or learnable()

	func flash() -> void:
		_flash = 1.0
		var t := create_tween()
		t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t.tween_method(func(v: float) -> void:
			_flash = v
			queue_redraw(), 1.0, 0.0, 0.7)

	func _sq() -> Rect2:
		if icon_only:
			return Rect2(Vector2.ZERO, size)
		return Rect2(Vector2((size.x - SQUARE) * 0.5, 0.0), Vector2(SQUARE, SQUARE))

	func _draw() -> void:
		var r := _sq()
		var s := r.size.x
		var k := s / SQUARE        # tỉ lệ (ảnh lớn ở trang phải to hơn)
		var glow: Color = ICONS.glow_color(weapon)
		var lit := bright()
		var hov := is_hovered() and not icon_only
		# quầng sáng ngoài ô
		# – mọi ô sáng ở trang trái cùng một mức (đã học = học được), ảnh lớn trang phải sáng hơn và cũng đều nhau;
		#   độ đậm bù theo độ sáng của màu vũ khí (cam đỏ của Búa tối hơn xanh lá của Súng) để 4 màu trông sáng ngang nhau
		if lit or _flash > 0.0:
			var a := (AURA_ALPHA_BIG if icon_only else AURA_ALPHA) * clampf(AURA_LUMA / maxf(glow.get_luminance(), 0.05), 0.6, 1.6)
			a = minf(maxf(a, _flash), 1.0)
			var aura := StyleBoxFlat.new()
			aura.bg_color = Color(glow, 0.0)
			aura.draw_center = false
			aura.set_corner_radius_all(int(14 * k))
			aura.shadow_color = Color(glow.lightened(0.15), a)
			aura.shadow_size = int(AURA_SIZE_BIG if icon_only else AURA_SIZE)
			draw_style_box(aura, r.grow(2))
		if selected and not icon_only:
			var sel := StyleBoxFlat.new()
			sel.draw_center = false
			sel.border_color = Color("#F0C060")
			sel.set_border_width_all(3)
			sel.set_corner_radius_all(14)
			draw_style_box(sel, r.grow(7))
		# nền ô tối
		var sb := StyleBoxFlat.new()
		sb.bg_color = C_SQ_DARK if lit else C_SQ_LOCKED
		if hov:
			sb.bg_color = sb.bg_color.lightened(0.08)
		sb.bg_color = sb.bg_color.lerp(Color(1, 0.95, 0.78), _flash * 0.5)
		sb.border_color = glow.lightened(0.25) if lit else Color("#1E1812")
		sb.set_border_width_all(int(maxf(2.0, 3.0 * k)) if lit else 2)
		sb.set_corner_radius_all(int(12 * k))
		draw_style_box(sb, r)
		# vầng sáng bên trong sau biểu tượng
		if lit:
			var c := r.get_center()
			for i in 6:
				draw_circle(c, s * (0.46 - i * 0.06), Color(glow, 0.06 + i * 0.012))
		# viền sáng mảnh phía trên (cảm giác ô khảm)
		draw_line(r.position + Vector2(10 * k, 3 * k), Vector2(r.end.x - 10 * k, r.position.y + 3 * k),
			Color(1, 1, 1, 0.14 if lit else 0.06), maxf(1.0, 2.0 * k))
		# biểu tượng
		var inset := s * 0.14
		var art := r.grow(-inset)
		var tex := WeaponSkills.icon_texture(weapon, node_id)
		if tex:
			draw_texture_rect(tex, art, false, Color.WHITE if lit else Color(0.5, 0.5, 0.5, 0.55))
		else:
			ICONS.draw(self, art, weapon, node_id, not lit)
		if not lit:
			# phủ tối + ổ khóa giữa ô
			var dim := StyleBoxFlat.new()
			dim.bg_color = Color(0.08, 0.06, 0.04, 0.35)
			dim.set_corner_radius_all(int(12 * k))
			draw_style_box(dim, r)
			_lock(r.get_center() + Vector2(0, 4 * k), k)
		if owned:
			var kc := minf(k, 1.35)
			_check(r.position + Vector2(4 * kc, r.size.y - 4 * kc), kc)
		if selected and not icon_only:
			_corners(r)
		if icon_only:
			return
		# tên + mô tả ngắn bên dưới ô
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var ink := C_INK      # chữ luôn rõ – chỉ biểu tượng ô khóa mới tối
		var ty := SQUARE + 10 + fs
		# tên dài: được lấn sang nửa khe giữa 2 cột, vẫn dài quá thì thu nhỏ chữ cho vừa (không đè tên ô bên cạnh)
		var span := COL_W - 26.0   # chừa khe ~26 px giữa tên 2 ô cạnh nhau
		var nfs := fs
		while nfs > 14 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > span:
			nfs -= 1
		draw_string(f, Vector2(-(span - size.x) * 0.5, ty), text, HORIZONTAL_ALIGNMENT_CENTER, span, nfs, ink)
		if short != "" and small_font:
			draw_string(small_font, Vector2(0, ty + 20), short, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15,
				C_INK_SOFT)

	func _lock(c: Vector2, k: float) -> void:
		var col := Color("#E2D5B8")
		var w := 30.0 * k
		var h := 24.0 * k
		draw_arc(c + Vector2(0, -h * 0.35), w * 0.32, PI, TAU, 16, Color(0, 0, 0, 0.6), 7.0 * k, true)
		draw_arc(c + Vector2(0, -h * 0.35), w * 0.32, PI, TAU, 16, col, 4.5 * k, true)
		var body := StyleBoxFlat.new()
		body.bg_color = col
		body.border_color = Color(0, 0, 0, 0.6)
		body.set_border_width_all(int(maxf(1.0, 2.0 * k)))
		body.set_corner_radius_all(int(4 * k))
		draw_style_box(body, Rect2(c + Vector2(-w * 0.5, -h * 0.35), Vector2(w, h)))
		draw_circle(c + Vector2(0, h * 0.2), 3.5 * k, C_SQ_LOCKED)
		draw_line(c + Vector2(0, h * 0.2), c + Vector2(0, h * 0.45), C_SQ_LOCKED, 2.5 * k)

	## Dấu tích xanh ở góc dưới trái (tâm hơi lệch vào trong ô)
	func _check(corner: Vector2, k: float) -> void:
		var rad := 15.0 * k
		var c := corner + Vector2(rad * 0.75, -rad * 0.75)
		draw_circle(c, rad + 2.5 * k, Color("#1C2A14"))
		draw_circle(c, rad, C_GREEN)
		draw_circle(c, rad * 0.78, Color(C_GREEN.lightened(0.2), 0.6))
		draw_polyline(PackedVector2Array([c + Vector2(-7, 0) * k, c + Vector2(-2, 5) * k, c + Vector2(7, -5) * k]),
			Color.WHITE, 3.5 * k, true)

	func _corners(r: Rect2) -> void:
		var pad := -2.0
		var arm := 20.0
		var t := 4.0
		var c: Color = SLOT.CORNER_COLOR
		var x0 := r.position.x + pad
		var y0 := r.position.y + pad
		var x1 := r.end.x - pad
		var y1 := r.end.y - pad
		draw_rect(Rect2(x0, y0, arm, t), c)
		draw_rect(Rect2(x0, y0, t, arm), c)
		draw_rect(Rect2(x1 - arm, y0, arm, t), c)
		draw_rect(Rect2(x1 - t, y0, t, arm), c)
		draw_rect(Rect2(x0, y1 - t, arm, t), c)
		draw_rect(Rect2(x0, y1 - arm, t, arm), c)
		draw_rect(Rect2(x1 - arm, y1 - t, arm, t), c)
		draw_rect(Rect2(x1 - t, y1 - arm, t, arm), c)


## Tab vũ khí kiểu nhãn sổ: đang chọn = giấy sáng nổi + gạch màu vũ khí, chưa có vũ khí = mờ + ổ khóa
class WeaponTab extends Button:
	var active := false
	var locked := false
	var weapon: StringName = &"Sword"

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = C_OPEN if active else (Color(C_LOCKED, 0.45) if locked else Color(0.55, 0.46, 0.33, 0.28))
		sb.border_color = C_INK if active else Color(C_INK, 0.35)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		if active:
			sb.shadow_color = Color(0, 0, 0, 0.18)
			sb.shadow_size = 4
		draw_style_box(sb, r)
		if active:
			draw_rect(Rect2(10, size.y - 6, size.x - 20, 3), ICONS.glow_color(weapon).darkened(0.1))
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var col := C_INK if not locked else Color(C_INK, 0.35)
		draw_string(f, Vector2(0, size.y * 0.5 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
		if locked:
			var lc := Vector2(size.x - 16, 14)
			draw_rect(Rect2(lc + Vector2(-6, -1), Vector2(12, 9)), Color(C_INK, 0.5))
			draw_arc(lc + Vector2(0, -1), 4.0, PI, TAU, 8, Color(C_INK, 0.5), 2.0)


## Nút Mở khóa: sáng vàng khi mở được, xám khi chưa
class UnlockButton extends Button:
	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		if disabled:
			sb.bg_color = Color(C_LOCKED, 0.6)
			sb.border_color = Color(C_INK, 0.3)
		else:
			sb.bg_color = Color("#F2C35C") if not is_hovered() else Color("#FFD77A")
			sb.border_color = Color("#7A4E12")
			sb.shadow_color = Color(1.0, 0.8, 0.3, 0.6)
			sb.shadow_size = 10
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, r)
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var col := C_INK if not disabled else Color(C_INK, 0.45)
		draw_string(f, Vector2(0, size.y * 0.5 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)


## Icon nguyên liệu (vẽ lại đúng hình trong túi đồ)
class MatIcon extends Control:
	var kind := "amber"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for m in InventoryUI.DEFAULT_MATERIALS:
			if m["id"] == kind:
				InventorySlot.draw_material_artwork(self, Rect2(Vector2.ZERO, size), str(m["icon_type"]), m["color"], m["accent"])
				return
