class_name SkillTreePage
extends Control

## Trang Cây kỹ năng trong túi đồ (InventoryUI, tab "Kỹ năng") – một tờ giấy trải ngang 2 trang sách (1440 × 800).
## - Góc phải trên: 4 tab vũ khí (Kiếm / Quạt / Súng / Búa); vũ khí chưa nhận thì tab mờ + ổ khóa, không bấm được.
## - Giữa: các ô vuông kỹ năng (cùng kiểu ô túi đồ – nền giấy dập chìm, góc vàng khi chọn) chứa ảnh kỹ năng
##   (`WeaponSkills.icon_texture`; chưa có ảnh → hình nguyên liệu tạm) + tên và mô tả ngắn bên dưới,
##   nối bằng đường gấp khúc theo `WeaponSkills.TREES` (ô "basic" mở sẵn).
## - Bấm một ô → khung mô tả ở giữa phía dưới (tên, tác dụng, giá – đỏ khi thiếu) + nút [ Mở khóa ] sáng lên khi mở được.
## - Chưa có Bí kíp Hộ Vệ (Bác Thợ Rèn) thì cả cây bị khóa (`WeaponSkills.tree_available`).

signal unlocked(weapon: StringName, id: String)

const SLOT := preload("res://ui/inventory/inventory_slot.gd")
const PAGE_RECT := Rect2(34, 20, 1372, 760)
const GRID_ORIGIN := Vector2(163, 94)   # góc trên trái khối ô cột 0, hàng 0 – cột 0..3 căn giữa trang: 720 − (3 × COL_W + NODE_SIZE.x) / 2
const COL_W := 300.0
const ROW_H := 108.0
const SQUARE := 64.0                      # cạnh ô vuông kỹ năng chính (Cơ bản, E, R, Chém lướt, Hold)
const SQUARE_SMALL := 64.0                # = SQUARE: mọi ô cùng cỡ (ô lệch cỡ trông như lệch hàng)
const MAJOR := ["basic", "e", "ult", "dash", "hold"]
const NODE_SIZE := Vector2(214, 106)      # khối = ô vuông + 2 dòng chữ bên dưới (bấm chữ cũng chọn)
const INFO_RECT := Rect2(64, 640, 1312, 122)    # bảng chi tiết dưới cùng: ảnh lớn · tên / mô tả / giá · nút
const INFO_ICON := Rect2(84, 654, 94, 94)
const INFO_TEXT_X := 204.0
const INFO_SPLIT_X := 1066.0
const BUTTON_RECT := Rect2(1094, 664, 256, 58)
const MAT_ORDER := ["amber", "sand_gem", "swamp_scale", "fire_stone"]

const C_PAPER := Color("#E3D6BC")
const C_PAPER_EDGE := Color("#8E7B5E")
const C_INK := Color("#3A2B1C")
const C_INK_SOFT := Color("#6B5741")
const C_LINE := Color("#5A4632")
const C_LINE_ON := Color("#B9822C")
const C_OWNED := Color("#E6B65A")
const C_OPEN := Color("#F3EAD6")
const C_LOCKED := Color("#B8AC95")
const C_RED := Color("#A3321F")
const C_GREEN := Color("#3E6B2E")

var weapon: StringName = &"Sword"
var selected := "basic"

var _tabs := {}                 # weapon -> Button
var _node_btns := {}            # id -> SkillNodeButton
var _tree_layer: Control
var _info_title: Label
var _info_desc: Label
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
	var title := _label("CÂY KỸ NĂNG", _title_font, 40, C_INK)
	title.position = Vector2(70, 30)
	title.size = Vector2(520, 56)
	add_child(title)

	# số nguyên liệu đang có (4 loại)
	var mats := HBoxContainer.new()
	mats.name = "Materials"
	mats.position = Vector2(452, 44)
	mats.add_theme_constant_override("separation", 22)
	mats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mats)
	for k in MAT_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := MatIcon.new()
		ic.kind = k
		ic.custom_minimum_size = Vector2(30, 30)
		row.add_child(ic)
		var l := _label("0", _bold_font, 21, C_INK)
		l.tooltip_text = GameMaterials.display_name(k)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		_mat_labels[k] = l
		mats.add_child(row)

	# tab vũ khí góc phải trên
	var x := 1376.0 - 4 * 136.0
	for w in WeaponSkills.WEAPONS:
		var b := WeaponTab.new()
		b.name = "Tab_%s" % w
		b.text = WeaponSkills.WEAPON_NAME[w]
		b.position = Vector2(x, 34)
		b.size = Vector2(130, 50)
		b.add_theme_font_override("font", _bold_font)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(select_weapon.bind(w))
		add_child(b)
		_tabs[w] = b
		x += 136.0

	_tree_layer = TreeLines.new()
	_tree_layer.name = "Tree"
	_tree_layer.page = self
	_tree_layer.size = size
	_tree_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tree_layer)

	_lock_note = _label("", _body_font, 26, C_INK_SOFT)
	_lock_note.position = Vector2(220, 300)
	_lock_note.size = Vector2(1000, 120)
	_lock_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_note.visible = false
	add_child(_lock_note)

	# khung mô tả giữa phía dưới
	_info_title = _label("", _title_font, 26, C_INK)
	_info_title.position = Vector2(INFO_TEXT_X, INFO_RECT.position.y + 8)
	_info_title.size = Vector2(INFO_SPLIT_X - INFO_TEXT_X - 24, 34)
	add_child(_info_title)
	_info_desc = _label("", _body_font, 18, C_INK_SOFT)
	_info_desc.position = Vector2(INFO_TEXT_X, INFO_RECT.position.y + 56)
	_info_desc.size = Vector2(INFO_SPLIT_X - INFO_TEXT_X - 24, 44)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info_desc)
	_info_cost = RichTextLabel.new()
	_info_cost.name = "Cost"
	_info_cost.bbcode_enabled = true
	_info_cost.fit_content = true
	_info_cost.scroll_active = false
	_info_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_cost.position = Vector2(INFO_TEXT_X, INFO_RECT.position.y + 90)
	_info_cost.size = Vector2(INFO_SPLIT_X - INFO_TEXT_X - 24, 26)
	_info_cost.add_theme_font_override("normal_font", _bold_font)
	_info_cost.add_theme_font_size_override("normal_font_size", 18)
	_info_cost.add_theme_color_override("default_color", C_INK)
	add_child(_info_cost)

	_unlock_btn = UnlockButton.new()
	_unlock_btn.name = "UnlockButton"
	_unlock_btn.text = "[ Mở khóa ]"
	_unlock_btn.position = BUTTON_RECT.position
	_unlock_btn.size = BUTTON_RECT.size
	_unlock_btn.add_theme_font_override("font", _bold_font)
	_unlock_btn.add_theme_font_size_override("font_size", 24)
	_unlock_btn.pressed.connect(try_unlock)
	add_child(_unlock_btn)

	var hint := _label("[K] / [Esc] Đóng", SLOT.make_book_font(false, true, 400), 17, C_INK_SOFT)
	hint.position = Vector2(BUTTON_RECT.position.x, BUTTON_RECT.end.y + 4)
	hint.size = Vector2(BUTTON_RECT.size.x, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)

	# ảnh lớn của ô đang chọn (bên trái bảng chi tiết)
	_info_icon = SkillNodeButton.new()
	_info_icon.name = "InfoIcon"
	_info_icon.icon_only = true
	_info_icon.position = INFO_ICON.position
	_info_icon.size = INFO_ICON.size
	_info_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info_icon)


func _label(t: String, f: Font, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


## Vị trí (góc trên trái) của ô theo lưới cột / hàng
static func node_pos(grid: Vector2) -> Vector2:
	return GRID_ORIGIN + Vector2(grid.x * COL_W, grid.y * ROW_H)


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
		b.text = nd["name"]
		b.short = str(nd.get("short", ""))
		b.position = node_pos(nd["pos"])
		b.size = NODE_SIZE
		b.add_theme_font_override("font", _bold_font)
		b.add_theme_font_size_override("font_size", 16)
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
		t.tooltip_text = "Chưa có %s" % WeaponSkills.WEAPON_NAME[w] if t.locked else ""
		t.queue_redraw()
	var avail := WeaponSkills.tree_available()
	_lock_note.visible = not avail
	_lock_note.text = "Cây kỹ năng còn bị phong ấn.\nNhận Bí kíp Hộ Vệ từ Bác Thợ Rèn (Ngã ba, Rừng Rậm) để mở."
	for id in _node_btns:
		var b: SkillNodeButton = _node_btns[id]
		b.visible = avail
		b.owned = WeaponSkills.owned(weapon, id)
		b.reachable = WeaponSkills.reqs_met(weapon, id)
		b.affordable = WeaponSkills.can_afford(weapon, id)
		b.selected = id == selected
		b.queue_redraw()
	_tree_layer.visible = avail
	_tree_layer.queue_redraw()
	_refresh_info(avail)


func _refresh_info(avail: bool) -> void:
	var nd := WeaponSkills.node(weapon, selected)
	_info_title.visible = avail
	_info_desc.visible = avail
	_info_cost.visible = avail
	_unlock_btn.visible = avail
	_info_icon.visible = avail
	if not avail or nd.is_empty():
		return
	_info_icon.weapon = weapon
	_info_icon.node_id = selected
	_info_icon.owned = WeaponSkills.owned(weapon, selected)
	_info_icon.reachable = WeaponSkills.reqs_met(weapon, selected)
	_info_icon.queue_redraw()
	_info_title.text = str(nd["name"])
	_info_desc.text = str(nd["desc"])
	var owned := WeaponSkills.owned(weapon, selected)
	if selected == "basic":
		_info_cost.text = "[color=#3E6B2E]Kỹ năng gốc – có sẵn[/color]"
	elif owned:
		_info_cost.text = "[color=#3E6B2E]Đã mở[/color]"
	else:
		var parts: Array = []
		var cost: Dictionary = nd["cost"]
		for k in cost:
			var have := GameMaterials.count(str(k))
			var col := "#3E6B2E" if have >= int(cost[k]) else "#A3321F"
			parts.append("[color=%s]%s %d / %d[/color]" % [col, GameMaterials.display_name(str(k)), have, int(cost[k])])
		var line := "Cần: " + "   ·   ".join(parts)
		if not WeaponSkills.reqs_met(weapon, selected):
			line += "   ·   [color=#A3321F]%s[/color]" % str(WeaponSkills.check(weapon, selected)[1])
		_info_cost.text = line
	var ok := bool(WeaponSkills.check(weapon, selected)[0])
	_unlock_btn.disabled = not ok
	_unlock_btn.text = "Đã mở" if owned or selected == "basic" else "[ Mở khóa ]"
	_unlock_btn.queue_redraw()


func try_unlock() -> void:
	if not WeaponSkills.unlock(weapon, selected):
		Sfx.play(&"ui_click", -8.0, 0.02, 0.7)
		return
	Sfx.play(&"weapon_unlock", -2.0, 0.02)
	var b: SkillNodeButton = _node_btns.get(selected)
	if b:
		b.flash()
	unlocked.emit(weapon, selected)
	refresh()


# ---------- vẽ ----------

func _draw() -> void:
	# tờ giấy trải ngang 2 trang
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PAPER
	sb.border_color = C_PAPER_EDGE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 10
	draw_style_box(sb, PAGE_RECT)
	# viền mực mảnh bên trong
	draw_rect(PAGE_RECT.grow(-14), Color(C_PAPER_EDGE, 0.45), false, 1.5)
	if not WeaponSkills.tree_available():
		return
	# bảng chi tiết dưới cùng: nền giấy sậm, gạch chân tên, vạch dọc ngăn nút
	var ib := StyleBoxFlat.new()
	ib.bg_color = Color(0.55, 0.46, 0.33, 0.24)
	ib.border_color = Color(C_PAPER_EDGE, 0.75)
	ib.set_border_width_all(2)
	ib.set_corner_radius_all(10)
	draw_style_box(ib, INFO_RECT)
	draw_rect(Rect2(INFO_RECT.position.x, INFO_RECT.position.y, INFO_RECT.size.x, 4), Color(C_LINE_ON, 0.85))
	var ly := INFO_RECT.position.y + 48
	draw_line(Vector2(INFO_TEXT_X, ly), Vector2(INFO_SPLIT_X - 30, ly), Color(C_PAPER_EDGE, 0.6), 1.5)
	draw_line(Vector2(INFO_SPLIT_X, INFO_RECT.position.y + 16), Vector2(INFO_SPLIT_X, INFO_RECT.end.y - 16), Color(C_LINE_ON, 0.7), 3.0)


static func square_size(id: String) -> float:
	return SQUARE if id in MAJOR else SQUARE_SMALL


## Ô vuông của ô (cột, hàng): ô lớn / nhỏ cùng tâm dọc
static func square_rect(grid: Vector2, id: String) -> Rect2:
	var p := node_pos(grid)
	var s := square_size(id)
	return Rect2(p + Vector2((NODE_SIZE.x - s) * 0.5, (SQUARE - s) * 0.5), Vector2(s, s))


## Lớp đường nối giữa các ô vuông (đường gấp khúc kiểu sơ đồ: ngang – dọc – ngang, nối mép ô vuông)
class TreeLines extends Control:
	var page: SkillTreePage

	func _draw() -> void:
		if page == null:
			return
		for nd in WeaponSkills.nodes(page.weapon):
			for r in nd["req"]:
				var rn := WeaponSkills.node(page.weapon, str(r))
				if rn.is_empty():
					continue
				var ra := SkillTreePage.square_rect(rn["pos"], str(r))
				var rb := SkillTreePage.square_rect(nd["pos"], str(nd["id"]))
				var a := Vector2(ra.end.x, ra.get_center().y)
				var b := Vector2(rb.position.x, rb.get_center().y)
				var on := WeaponSkills.owned(page.weapon, str(nd["id"]))
				var col := C_LINE_ON if on else C_LINE
				var w := 5.0 if on else 3.5
				# đường dọc rẽ nhánh lấy giữa TÂM ô cha và tâm ô con → mọi nhánh của một ô cha dùng chung 1 đường dọc
				# (lấy theo mép ô thì ô nhỏ / ô to lệch nhau vài px, chỗ rẽ bị gãy)
				var mx := roundf((ra.get_center().x + rb.get_center().x) * 0.5)
				a = a.round()
				b = b.round()
				var pts := PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, b.y), b])
				draw_polyline(pts, col, w, true)
				# mũi tên đôi » trên đoạn cuối (hướng mở khóa)
				var ax := mx + (b.x - mx) * 0.5 if b.x - mx > 60 else a.x + (mx - a.x) * 0.5
				var ay := b.y if b.x - mx > 60 else a.y
				for k in 2:
					var cx := ax - 6 + k * 10
					draw_polyline(PackedVector2Array([Vector2(cx - 5, ay - 7), Vector2(cx + 2, ay), Vector2(cx - 5, ay + 7)]),
						col, 3.0, true)


## Ô kỹ năng = ô vuông kiểu ô túi đồ (nền giấy sậm dập chìm, 4 góc vàng khi chọn) + ảnh kỹ năng,
## dưới là tên (đậm) và mô tả ngắn. Đã mở: ảnh rõ + dấu tích xanh; mở được: ảnh hơi nhạt,
## viền vàng mảnh nếu đủ nguyên liệu; còn khóa: ảnh xám + ổ khóa.
class SkillNodeButton extends Button:
	var node_id := ""
	var weapon: StringName = &"Sword"
	var short := ""
	var small_font: Font
	var owned := false
	var reachable := false
	var affordable := false
	var selected := false
	var icon_only := false     # chỉ vẽ ô vuông phủ hết node (ảnh lớn ở bảng chi tiết)
	var _flash := 0.0

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))

	func flash() -> void:
		_flash = 1.0
		var t := create_tween()
		t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t.tween_method(func(v: float) -> void:
			_flash = v
			queue_redraw(), 1.0, 0.0, 0.6)

	func _sq() -> Rect2:
		if icon_only:
			return Rect2(Vector2.ZERO, size)
		var s := SkillTreePage.square_size(node_id)
		return Rect2(Vector2((size.x - s) * 0.5, (SQUARE - s) * 0.5), Vector2(s, s))

	func _draw() -> void:
		var r := _sq()
		if selected and not icon_only:
			# quầng vàng quanh ô đang chọn
			var gl := StyleBoxFlat.new()
			gl.draw_center = false
			gl.border_color = Color("#E8B04A")
			gl.set_border_width_all(3)
			gl.set_corner_radius_all(12)
			gl.shadow_color = Color(0.95, 0.68, 0.2, 0.55)
			gl.shadow_size = 12
			draw_style_box(gl, r.grow(5))
		# nền ô giống InventorySlot
		var bg: Color = SLOT.BG_ACTIVE if selected else (SLOT.BG_HOVER if is_hovered() else SLOT.BG_NORMAL)
		if owned:
			bg = Color(0.83, 0.63, 0.3, 0.42)
		bg = bg.lerp(Color(1, 0.95, 0.75, 0.9), _flash * 0.7)
		draw_style_box(SLOT.make_flat_style(bg), r)
		_inner_shadow(r)
		# ảnh kỹ năng (hoặc hình nguyên liệu tạm)
		var inset := r.size.x * 0.16
		var art := Rect2(r.position + Vector2(inset, inset * 0.8), r.size - Vector2(inset * 2, inset * 1.6))
		var tex := WeaponSkills.icon_texture(weapon, node_id)
		var dim := 1.0 if owned else (0.78 if reachable else 0.4)
		if tex:
			var mod := Color(dim, dim, dim, 1.0) if reachable or owned else Color(0.55, 0.55, 0.55, 0.6)
			draw_texture_rect(tex, art, false, mod)
		else:
			var kind := WeaponSkills.placeholder_material(weapon, node_id)
			for m in InventoryUI.DEFAULT_MATERIALS:
				if m["id"] == kind:
					var col: Color = m["color"]
					var acc: Color = m["accent"]
					if not (reachable or owned):
						col = _grey(col)
						acc = _grey(acc)
					elif not owned:
						col = col.lerp(Color("#D5C7AC"), 0.25)
						acc = acc.lerp(Color("#D5C7AC"), 0.25)
					InventorySlot.draw_material_artwork(self, art, str(m["icon_type"]), col, acc)
					break
		if reachable and not owned and affordable and not selected:
			var ab := StyleBoxFlat.new()
			ab.draw_center = false
			ab.border_color = C_LINE_ON
			ab.set_border_width_all(2)
			ab.set_corner_radius_all(8)
			draw_style_box(ab, r)
		if selected:
			_corners(r)
		if owned:
			var c := r.position + Vector2(r.size.x - 4, 4)
			draw_circle(c, 11, C_GREEN)
			draw_circle(c, 11, Color("#F7EFE2"), false, 2.0)
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), Color.WHITE, 2.5)
		elif not reachable:
			var lc := r.get_center() + Vector2(0, 4)
			draw_rect(Rect2(lc + Vector2(-11, -4), Vector2(22, 17)), Color(C_INK, 0.75))
			draw_arc(lc + Vector2(0, -4), 7.5, PI, TAU, 12, Color(C_INK, 0.75), 3.5)
			draw_circle(lc + Vector2(0, 4), 2.5, Color("#D5C7AC"))
		if icon_only:
			return
		# tên + mô tả ngắn bên dưới ô
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var ink := C_INK if reachable or owned else Color(C_INK, 0.5)
		var ty := SQUARE + 3 + fs   # chữ mọi ô cùng một đường, không theo cỡ ô
		draw_string(f, Vector2(0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, ink)
		if short != "" and small_font:
			draw_string(small_font, Vector2(0, ty + 16), short, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14,
				C_INK_SOFT if reachable or owned else Color(C_INK_SOFT, 0.55))

	static func _grey(c: Color) -> Color:
		var v := c.get_luminance() * 0.7 + 0.25
		return Color(v, v * 0.97, v * 0.92, c.a)

	func _inner_shadow(r: Rect2) -> void:
		var p := r.position
		var w := r.size.x
		var h := r.size.y
		draw_rect(Rect2(p + Vector2(2, 0), Vector2(w - 4, 3)), SLOT.INNER_SHADOW_TOP)
		draw_rect(Rect2(p + Vector2(0, 2), Vector2(3, h - 4)), SLOT.INNER_SHADOW_TOP)
		draw_rect(Rect2(p + Vector2(3, h - 2), Vector2(w - 6, 2)), SLOT.INNER_HIGHLIGHT_BOTTOM)
		draw_rect(Rect2(p + Vector2(w - 2, 3), Vector2(2, h - 6)), SLOT.INNER_HIGHLIGHT_BOTTOM)

	func _corners(r: Rect2) -> void:
		var pad := 4.0
		var arm := 14.0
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


## Tab vũ khí kiểu nhãn sổ: đang chọn = giấy sáng nổi lên, chưa có vũ khí = mờ + ổ khóa
class WeaponTab extends Button:
	var active := false
	var locked := false

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = C_OPEN if active else (Color(C_LOCKED, 0.55) if locked else Color("#CDBE9F"))
		sb.border_color = C_INK if active else Color(C_INK, 0.5)
		sb.set_border_width_all(3 if active else 2)
		sb.set_corner_radius_all(8)
		draw_style_box(sb, r)
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var col := C_INK if not locked else Color(C_INK, 0.35)
		draw_string(f, Vector2(0, size.y * 0.5 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
		if locked:
			var lc := Vector2(size.x - 16, 14)
			draw_rect(Rect2(lc + Vector2(-6, -1), Vector2(12, 9)), Color(C_INK, 0.5))
			draw_arc(lc + Vector2(0, -1), 4.0, PI, TAU, 8, Color(C_INK, 0.5), 2.0)


## Nút [ Mở khóa ]: sáng vàng khi mở được, xám khi chưa
class UnlockButton extends Button:
	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		if disabled:
			sb.bg_color = Color(C_LOCKED, 0.7)
			sb.border_color = Color(C_INK, 0.35)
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
