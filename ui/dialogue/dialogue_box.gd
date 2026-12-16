class_name DialogueBox
extends CanvasLayer

## Khung thoại (DialogueManager dựng 1 cái dưới root, chạy cả khi game tạm dừng):
## - Khung chính dưới màn hình – kiểu "giấy da + lá rừng": nền kem, viền gỗ nâu + chỉ vàng, cụm lá viền đậm ở góc,
##   chân dung tròn đè lên mép trái, tên trên dải ruy băng màu nhân vật, chữ chạy từng chữ + ▼ khi chờ.
##   Chuột trái / Space / T: hiện hết dòng → sang trang. Giữ Esc 0,5 s: bỏ qua cả đoạn.
## - Lời nhắc nhỏ = bong bóng nói màu kem có đuôi, nổi ngay trên quả cầu tinh linh / đầu Foxy (`bubble_anchor`),
##   không chặn điều khiển, tự tắt. Giữ lời nhắc ngắn (≤ ~60 ký tự) cho gọn.
## Tiếng "bíp" theo chữ: 1 mẫu sóng sin dựng bằng code, mỗi nhân vật một cao độ (`pitch` trong speakers.json).

signal finished
## vừa sang một trang (người nói của trang đó) – DialogueManager đổi tinh linh hiện cạnh Foxy
signal page_shown(speaker: Dictionary)

const LEAVES_TEX := preload("res://assets/ui/baked/dialogue_leaves.webp")
const LAYER := 60
const CHARS_PER_SEC := 42.0
const TOAST_CHARS_PER_SEC := 70.0
const SKIP_HOLD := 0.5
const BOX_W := 740.0
const BOX_H := 150.0
const BUBBLE_MAX_W := 340.0
const TEXT_TOP := 30.0

const PAPER := Color(0.953, 0.906, 0.788)
const PAPER_EDGE := Color(0.91, 0.85, 0.70)
const WOOD := Color(0.43, 0.29, 0.165)
const GOLD := Color(0.79, 0.64, 0.42)
const INK := Color(0.24, 0.17, 0.10)

## Neo của bong bóng nhắc (quả cầu tinh linh hoặc Foxy) – DialogueManager gán
var bubble_anchor: Node3D

var _frame: Control
var _portrait: Portrait
var _ribbon: Ribbon
var _text: RichTextLabel
var _arrow: Label
var _bubble: Control
var _bubble_panel: PanelContainer
var _bubble_name: Label
var _bubble_text: RichTextLabel
var _blip: AudioStreamPlayer

var _pages: Array = []          # [[speaker_dict, text], ...]
var _page := -1
var _typing := 0.0
var _open := false
var _esc_t := 0.0
var _blip_gap := 0
var _toast_left := 0.0
var _toast_typing := 0.0
var _arrow_t := 0.0


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100   # chạy SAU camera / tinh linh trong khung → bong bóng không trễ một khung so với nhân vật
	_build()
	_frame.visible = false
	_bubble.visible = false


func is_open() -> bool:
	return _open


# ---------------------------------------------------------------- dựng UI

static func _flat(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	return s


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# --- khung chính (lệch phải một chút để chân dung đè mép trái vẫn cân giữa màn hình)
	_frame = Control.new()
	_frame.anchor_left = 0.5
	_frame.anchor_right = 0.5
	_frame.anchor_top = 1.0
	_frame.anchor_bottom = 1.0
	_frame.offset_left = -BOX_W * 0.5 + 40.0
	_frame.offset_right = BOX_W * 0.5 + 40.0
	_frame.offset_top = -BOX_H - 26.0
	_frame.offset_bottom = -26.0
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frame)
	var paper := Panel.new()
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ps := _flat(PAPER, WOOD, 5, 12)
	ps.shadow_color = Color(0, 0, 0, 0.45)
	ps.shadow_size = 10
	ps.shadow_offset = Vector2(0, 5)
	paper.add_theme_stylebox_override("panel", ps)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(paper)
	var grain := PaperGrain.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.offset_left = 5
	grain.offset_top = 5
	grain.offset_right = -5
	grain.offset_bottom = -5
	_frame.add_child(grain)
	var inner := Panel.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 9
	inner.offset_top = 9
	inner.offset_right = -9
	inner.offset_bottom = -9
	inner.add_theme_stylebox_override("panel", _flat(Color(0, 0, 0, 0), GOLD, 2, 7))
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(inner)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.offset_left = 82
	_text.offset_top = TEXT_TOP
	_text.offset_right = -30
	_text.offset_bottom = -20
	_text.add_theme_font_size_override("normal_font_size", 21)
	_text.add_theme_font_size_override("bold_font_size", 21)
	_text.add_theme_color_override("default_color", INK)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_text)
	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_font_size_override("font_size", 17)
	_arrow.add_theme_color_override("font_color", WOOD)
	_arrow.anchor_left = 1.0
	_arrow.anchor_right = 1.0
	_arrow.anchor_top = 1.0
	_arrow.anchor_bottom = 1.0
	_arrow.offset_left = -38
	_arrow.offset_top = -36
	_arrow.offset_right = -18
	_arrow.offset_bottom = -12
	_frame.add_child(_arrow)
	var leaves := LeafCorners.new()
	leaves.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(leaves)
	_portrait = Portrait.new()
	_portrait.ring_color = WOOD
	_portrait.ring2_color = GOLD
	_portrait.position = Vector2(-78, (BOX_H - 132.0) * 0.5 - 6.0)
	_portrait.size = Vector2(132, 132)
	_frame.add_child(_portrait)
	_ribbon = Ribbon.new()
	_ribbon.position = Vector2(70, -22)
	_frame.add_child(_ribbon)
	# --- bong bóng nhắc
	_bubble = Control.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bubble)
	_bubble_panel = PanelContainer.new()
	var bs := _flat(Color(1.0, 0.98, 0.925, 0.96), Color(1, 1, 1, 0), 0, 14)
	bs.content_margin_left = 14
	bs.content_margin_right = 14
	bs.content_margin_top = 7
	bs.content_margin_bottom = 9
	bs.shadow_color = Color(0, 0, 0, 0.35)
	bs.shadow_size = 6
	bs.shadow_offset = Vector2(0, 3)
	_bubble_panel.add_theme_stylebox_override("panel", bs)
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(_bubble_panel)
	var bcol := VBoxContainer.new()
	bcol.add_theme_constant_override("separation", 0)
	_bubble_panel.add_child(bcol)
	_bubble_name = Label.new()
	_bubble_name.add_theme_font_size_override("font_size", 13)
	bcol.add_child(_bubble_name)
	_bubble_text = RichTextLabel.new()
	_bubble_text.bbcode_enabled = true
	_bubble_text.fit_content = true
	_bubble_text.scroll_active = false
	_bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_text.add_theme_font_size_override("normal_font_size", 16)
	_bubble_text.add_theme_font_size_override("bold_font_size", 16)
	_bubble_text.add_theme_color_override("default_color", Color(0.17, 0.165, 0.15))
	_bubble_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bcol.add_child(_bubble_text)
	var tail := BubbleTail.new()
	tail.name = "Tail"
	_bubble.add_child(tail)
	# --- tiếng bíp
	_blip = AudioStreamPlayer.new()
	_blip.stream = _make_blip()
	_blip.volume_db = -14.0
	_blip.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(_blip)


static func _make_blip() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.045)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := (1.0 - float(i) / n)
		env *= env
		var v := sin(TAU * 620.0 * t) * 0.7 + sin(TAU * 1240.0 * t) * 0.18
		data.encode_s16(i * 2, int(clampf(v * env, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


# ---------------------------------------------------------------- vẽ sẵn lúc màn tải

const WARM_CHARS := "aàáảãạăằắẳẵặâầấẩẫậbcdđeèéẻẽẹêềếểễệfghiìíỉĩịjklmnoòóỏõọôồốổỗộơờớởỡợpqrstuùúủũụưừứửữựvwxyỳýỷỹỵz" \
	+ "AÀÁẢÃẠĂÂẤBCDĐEÊẾFGHIÍJKLMNOÔỒỐƠỚPQRSTUÚƯỨVWXYÝZ0123456789 .,:;!?…–-\"'()[]/%"

## Hiện khung + bong bóng với đủ bộ chữ dưới màn tải (LoadingScreen lớp 110 che kín) – chữ vẽ lần đầu phải dựng hình và
## chép lại cả ảnh chữ lên GPU, làm trước để câu thoại đầu không khựng. Không tính là đang mở (`is_open` vẫn false).
func warm_begin() -> void:
	_frame.visible = true
	_frame.modulate.a = 1.0
	_text.offset_top = -260.0   # đủ cao cho mọi dòng (dòng tràn khỏi khung thì không được vẽ)
	_text.text = WARM_CHARS + "[b]" + WARM_CHARS + "[/b]"
	_text.visible_characters = -1
	_portrait.setup({})
	_ribbon.setup(WARM_CHARS, Color.WHITE)
	_bubble_name.text = WARM_CHARS
	_bubble_text.text = WARM_CHARS + "[b]" + WARM_CHARS + "[/b]"
	_bubble_text.visible_characters = -1
	_bubble_text.custom_minimum_size.x = BUBBLE_MAX_W
	_bubble.visible = true
	_bubble.modulate.a = 1.0
	_toast_left = 900.0


func warm_end() -> void:
	_text.offset_top = TEXT_TOP
	if _open or _toast_left < 100.0:   # đã có câu thoại thật
		return
	_frame.visible = false
	_bubble.visible = false
	_toast_left = 0.0


# ---------------------------------------------------------------- khung chính

## pages: [[speaker(Dictionary), text(String)], ...]
var _fade_tw: Tween


func open_pages(pages: Array) -> void:
	_pages = pages
	_open = true
	_esc_t = 0.0
	_frame.visible = true
	_frame.modulate.a = 0.0
	# khung trước vừa đóng còn đang mờ dần → hủy, không thì callback ẩn khung đè lên đoạn thoại mới (2 đoạn liền nhau)
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = create_tween()
	_fade_tw.tween_property(_frame, "modulate:a", 1.0, 0.15)
	_show_page(0)


func _show_page(i: int) -> void:
	_page = i
	var sp: Dictionary = _pages[i][0]
	_portrait.setup(sp)
	_ribbon.setup(str(sp.get("name", "")), sp.get("color", Color.WHITE))
	# chữ đậm trong khung giấy: màu nhân vật sẫm lại cho đọc được trên nền kem
	var acc := (sp.get("color", Color.WHITE) as Color).darkened(0.45).to_html(false)
	_text.text = str(_pages[i][1]).replace("[b]", "[b][color=#%s]" % acc).replace("[/b]", "[/color][/b]")
	_text.visible_characters = 0
	_typing = 0.0
	_arrow.visible = false
	page_shown.emit(sp)


func _page_done() -> bool:
	return _text.visible_characters < 0 or _text.visible_characters >= _text.get_total_character_count()


func _advance() -> void:
	if not _page_done():
		_text.visible_characters = -1
		return
	if _page + 1 < _pages.size():
		_show_page(_page + 1)
	else:
		close()


func close() -> void:
	if not _open:
		return
	_open = false
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = create_tween()
	_fade_tw.tween_property(_frame, "modulate:a", 0.0, 0.12)
	_fade_tw.tween_callback(func() -> void:
		if not _open:
			_frame.visible = false)
	finished.emit()


# ---------------------------------------------------------------- bong bóng nhắc

func show_toast(speaker: Dictionary, text: String, seconds := 4.5, anchor: Node3D = null) -> void:
	bubble_anchor = anchor
	var col: Color = speaker.get("color", Color.WHITE)
	_bubble_name.text = str(speaker.get("name", ""))
	_bubble_name.add_theme_color_override("font_color", col.darkened(0.4))
	_bubble_text.text = text
	var font := _bubble_text.get_theme_default_font()
	var w := font.get_string_size(_bubble_text.get_parsed_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_bubble_text.custom_minimum_size.x = clampf(w + 24.0, 90.0, BUBBLE_MAX_W)
	_bubble_panel.reset_size()
	_bubble_text.visible_characters = 0
	_toast_typing = 0.0
	_toast_left = seconds + text.length() / TOAST_CHARS_PER_SEC
	_bubble.visible = true
	_bubble.modulate.a = 0.0
	_place_bubble()
	create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.15)


func hide_toast() -> void:
	_toast_left = 0.0
	_bubble.visible = false


func is_toast_visible() -> bool:
	return _bubble.visible


## Vị trí bong bóng đã làm mượt (px). Bám mục tiêu mỗi khung theo kiểu lò xo tắt dần rồi LÀM TRÒN tới pixel:
## trước đây bong bóng nhảy theo tọa độ lẻ (sub-pixel) mỗi khung + chạy trước camera → chữ bị nhòe / rung khi Foxy chạy.
var _bubble_pos := Vector2.ZERO
var _bubble_pos_ok := false


func _place_bubble(delta := 0.0) -> void:
	# Người nói vừa rời cây scene (qua cổng: RegionTravel tách màn cũ ra giữ trong bộ nhớ) → cất bong bóng
	if is_instance_valid(bubble_anchor) and not bubble_anchor.is_inside_tree():
		bubble_anchor = null
		hide_toast()
		return
	var vp := get_viewport()
	var vs := vp.get_visible_rect().size
	var bsz := _bubble_panel.get_combined_minimum_size()
	_bubble_panel.size = bsz
	var tip := Vector2(vs.x * 0.5, vs.y * 0.38)
	var cam := vp.get_camera_3d()
	if is_instance_valid(bubble_anchor) and cam and not cam.is_position_behind(bubble_anchor.global_position):
		# quả cầu tinh linh: ngay trên quả cầu · Foxy / vật khác: trên đầu
		var lift := float((bubble_anchor as SpiritPresence).head_height) if bubble_anchor is SpiritPresence else 2.3
		tip = cam.unproject_position(bubble_anchor.global_position + Vector3.UP * lift)
	if not _bubble_pos_ok or delta <= 0.0:
		_bubble_pos = tip
		_bubble_pos_ok = true
	else:
		_bubble_pos = _bubble_pos.lerp(tip, 1.0 - exp(-delta * 14.0))
	tip = _bubble_pos.round()
	var x := roundf(clampf(tip.x - bsz.x * 0.3, 12.0, vs.x - bsz.x - 12.0))
	var y := roundf(clampf(tip.y - bsz.y - 14.0, 12.0, vs.y - bsz.y - 200.0))
	_bubble.position = Vector2(x, y)
	var tail := _bubble.get_node("Tail") as Control
	tail.position = Vector2(roundf(clampf(tip.x - x - 8.0, 14.0, bsz.x - 30.0)), bsz.y - 1.0)


# ---------------------------------------------------------------- vòng lặp

func _process(delta: float) -> void:
	if _open:
		if not _page_done():
			var before := _text.visible_characters
			_typing += delta * CHARS_PER_SEC
			_text.visible_characters = int(_typing)
			if _text.visible_characters != before:
				_play_blip(_pages[_page][0])
		_arrow.visible = _page_done()
		_arrow_t += delta
		_arrow.modulate.a = 0.55 + 0.45 * sin(_arrow_t * 6.0)
		if Input.is_key_pressed(KEY_ESCAPE):
			_esc_t += delta
			if _esc_t >= SKIP_HOLD:
				close()
		else:
			_esc_t = 0.0
	if _bubble.visible and not _open:
		_place_bubble(delta)
		if _bubble_text.visible_characters >= 0 and _bubble_text.visible_characters < _bubble_text.get_total_character_count():
			_toast_typing += delta * TOAST_CHARS_PER_SEC
			_bubble_text.visible_characters = int(_toast_typing)
		_toast_left -= delta
		if _toast_left <= 0.0:
			var tw := create_tween()
			tw.tween_property(_bubble, "modulate:a", 0.0, 0.3)
			tw.tween_callback(_toast_faded)
			_toast_left = 999.0
	elif _open and _bubble.visible:
		_bubble.visible = false


func _toast_faded() -> void:
	if _toast_left >= 999.0:   # không có lời nhắc mới chen vào lúc đang mờ
		_bubble.visible = false


func _play_blip(sp: Dictionary) -> void:
	_blip_gap += 1
	if _blip_gap % 2 != 0:
		return
	var ch := _text.get_parsed_text().substr(maxi(_text.visible_characters - 1, 0), 1)
	if ch.strip_edges() == "" or ".,…!?–-\"".contains(ch):
		return
	_blip.pitch_scale = float(sp.get("pitch", 1.0)) * randf_range(0.94, 1.06)
	_blip.play()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var adv := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		adv = true
	elif event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		adv = true
	if adv:
		_advance()
	# Khung thoại đang mở: nuốt mọi phím / chuột (không mở túi đồ, không đánh)
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- phần vẽ

## Chân dung: có ảnh (`portrait` trong speakers.json) thì vẽ ảnh, chưa có thì vẽ huy hiệu tròn màu nhân vật + ký hiệu.
class Portrait extends Control:
	var ring_color := Color(0.43, 0.29, 0.165)
	var ring2_color := Color(0.79, 0.64, 0.42)
	var _tex: Texture2D
	var _col := Color.WHITE
	var _glyph := "?"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(sp: Dictionary) -> void:
		_col = sp.get("color", Color.WHITE)
		_glyph = str(sp.get("glyph", str(sp.get("name", "?")).substr(0, 1)))
		_tex = null
		var p := str(sp.get("portrait", ""))
		if p != "" and ResourceLoader.exists(p):
			_tex = load(p) as Texture2D
		queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		var c := size * 0.5
		draw_circle(c + Vector2(0, 4), r + 1.0, Color(0, 0, 0, 0.35))
		draw_circle(c, r, ring2_color)
		draw_circle(c, r - 3.0, ring_color)
		var ri := r - 9.0
		if _tex:
			draw_texture_rect(_tex, Rect2(c - Vector2(ri, ri), Vector2(ri, ri) * 2.0), false)
		else:
			draw_circle(c, ri, _col.darkened(0.35))
			draw_circle(c, ri * 0.9, _col.darkened(0.08))
			draw_circle(c - Vector2(ri, ri) * 0.25, ri * 0.42, Color(1, 1, 1, 0.22))
			var font := get_theme_default_font()
			var fs := int(ri * (0.95 if _glyph.length() == 1 else 0.6))
			var w := font.get_string_size(_glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			draw_string(font, c + Vector2(-w * 0.5 + 1, fs * 0.36 + 2), _glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.25))
			draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), _glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
		draw_arc(c, ri, 0, TAU, 64, ring2_color, 2.0, true)


## Dải ruy băng tên nhân vật (2 đầu khía), màu nhân vật
class Ribbon extends Control:
	var _name := ""
	var _col := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(n: String, col: Color) -> void:
		_name = n
		_col = col
		var font := get_theme_default_font()
		size = Vector2(font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 56.0, 34.0)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var n := 12.0
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - n, h * 0.5), Vector2(w, h), Vector2(0, h), Vector2(n, h * 0.5)])
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0, 3))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.3))
		draw_colored_polygon(pts, _col.darkened(0.45))
		var top := PackedVector2Array([Vector2(3, 3), Vector2(w - 3, 3), Vector2(w - n * 0.75, h * 0.42), Vector2(n * 0.75, h * 0.42)])
		draw_colored_polygon(top, Color(1, 1, 1, 0.12))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color(0.43, 0.29, 0.165), 2.0, true)
		var font := get_theme_default_font()
		var tw := font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_string(font, Vector2((w - tw) * 0.5 + 1, h * 0.5 + 8), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0, 0, 0, 0.35))
		draw_string(font, Vector2((w - tw) * 0.5, h * 0.5 + 7), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.99, 0.93))


## Vân giấy: vài vệt sẫm nhạt ở mép cho cảm giác giấy da (vẽ cố định, không ngẫu nhiên mỗi khung)
class PaperGrain extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var e := Color(0.62, 0.48, 0.3, 0.10)
		for i in 6:
			var k := float(i) / 6.0
			draw_rect(Rect2(Vector2(0, 0), Vector2(size.x, 3.0 + k * 10.0)), Color(e.r, e.g, e.b, e.a * (1.0 - k)))
			draw_rect(Rect2(Vector2(0, size.y - 3.0 - k * 10.0), Vector2(size.x, 3.0 + k * 10.0)), Color(e.r, e.g, e.b, e.a * (1.0 - k)))


## Cụm lá ở góc khung: lá xanh đậm có viền tối + gân sáng + bóng đổ – nổi trên nền game lẫn nền giấy
class LeafCorners extends Control:
	const FILL := Color(0.20, 0.55, 0.25)
	const FILL2 := Color(0.34, 0.70, 0.30)
	const EDGE := Color(0.06, 0.20, 0.08)
	const VEIN := Color(0.66, 0.88, 0.50)
	const STEM := Color(0.36, 0.24, 0.12)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _leaf_pts(base: Vector2, ang: float, length: float, width: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var dir := Vector2.from_angle(ang)
		var nrm := dir.orthogonal()
		for i in 13:
			var t := float(i) / 12.0
			pts.append(base + dir * (t * length) + nrm * (sin(PI * t) * width * 0.5 * (1.0 - t * 0.25)))
		for i in range(11, 0, -1):
			var t := float(i) / 12.0
			pts.append(base + dir * (t * length) - nrm * (sin(PI * t) * width * 0.5 * (1.0 - t * 0.25)))
		return pts

	func _leaf(base: Vector2, ang: float, length: float, width: float, light := false) -> void:
		var pts := _leaf_pts(base, ang, length, width)
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(2, 3))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
		draw_colored_polygon(pts, FILL2 if light else FILL)
		var ol := pts.duplicate()
		ol.append(pts[0])
		draw_polyline(ol, EDGE, 3.0, true)
		var dir := Vector2.from_angle(ang)
		draw_line(base + dir * 3.0, base + dir * (length * 0.85), VEIN, 1.6, true)
		for k in [0.35, 0.6]:
			var p: Vector2 = base + dir * (length * k)
			draw_line(p, p + Vector2.from_angle(ang + 0.7) * width * 0.3, VEIN * Color(1, 1, 1, 0.8), 1.2, true)
			draw_line(p, p + Vector2.from_angle(ang - 0.7) * width * 0.3, VEIN * Color(1, 1, 1, 0.8), 1.2, true)

	func _cluster(at: Vector2, rot: float) -> void:
		# dây leo ngắn + 4 lá
		var vine := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			vine.append(at + Vector2(t * 112.0, sin(t * PI * 1.4) * 9.0).rotated(rot))
		draw_polyline(vine, Color(0, 0, 0, 0.35), 6.0, true)
		draw_polyline(vine, STEM, 4.5, true)
		_leaf(at + Vector2(8, 0).rotated(rot), rot - 2.3, 62.0, 34.0)
		_leaf(at + Vector2(30, 3).rotated(rot), rot - 0.9, 54.0, 30.0, true)
		_leaf(at + Vector2(68, 6).rotated(rot), rot + 0.55, 48.0, 27.0)
		_leaf(at + Vector2(100, 3).rotated(rot), rot - 1.4, 38.0, 22.0, true)

	## Ô trong ảnh vẽ sẵn (đơn vị khung thoại): cụm nằm ngang, gốc ở CELL_A_ORG; cụm xoay 90° kế bên, gốc ở CELL_B_ORG
	const CELL_A := Rect2(0, 0, 240, 180)
	const CELL_A_ORG := Vector2(70, 90)
	const CELL_B := Rect2(240, 0, 180, 240)
	const CELL_B_ORG := Vector2(90, 70)
	const BAKE_SCALE := 2.0
	## true: vẽ trực tiếp 2 cụm lá vào 2 ô (chỉ `tools/build_ui_bakes.gd` – sửa hình lá thì chạy lại công cụ đó)
	var live := false

	func _draw() -> void:
		if live:
			_cluster(CELL_A.position + CELL_A_ORG, 0.0)
			_cluster(CELL_B.position + CELL_B_ORG, PI * 0.5)
			return
		# vẽ trực tiếp 3 cụm = ~100 lần vẽ mỗi khung → dán ảnh vẽ sẵn (3 ô cùng ảnh = 1 lần vẽ)
		_stamp(CELL_A, CELL_A_ORG, Vector2(size.x - 132.0, -8.0))              # góc trên phải
		_stamp(CELL_B, CELL_B_ORG, Vector2(size.x + 8.0, size.y - 112.0))      # mép phải xuống góc dưới
		_stamp(CELL_A, CELL_A_ORG, Vector2(66.0, size.y + 6.0))                # chân trái, sau chân dung

	func _stamp(cell: Rect2, org: Vector2, at: Vector2) -> void:
		draw_texture_rect_region(LEAVES_TEX, Rect2(at - org, cell.size), Rect2(cell.position * BAKE_SCALE, cell.size * BAKE_SCALE))


## Đuôi bong bóng (tam giác chĩa xuống)
class BubbleTail extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(18, 12)

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(16, 0), Vector2(6, 12)]), Color(1.0, 0.98, 0.925, 0.96))
