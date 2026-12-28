@tool
class_name DialogueBox
extends CanvasLayer

## Thành phần khung thoại thụ động tác giả hoàn toàn trong `dialogue_box.tscn`.
## - Khung chính giấy da + viền gỗ/vàng + lá `leaf_sprig.svg` + chân dung cắt tròn bằng `circle_mask.gdshader`
##   lồng trong `frame_portrait_ring.svg` + dải ruy băng tên nhân vật font `philosopher_bold.ttf`.
## - Bong bóng nhắc nổi (`%Bubble`) theo tọa độ màn hình do host chiếu và đẩy qua `set_bubble_screen_tip`.
## THỤ ĐỘNG (ADR 0004 / ADR 0006): không signal nghiệp vụ, không autoload, không input, không pause,
## không `get_tree`, không `add_child`, không `load`/`preload`, không `connect(`, không `func _draw`.

const CHARS_PER_SEC := 42.0
const TOAST_CHARS_PER_SEC := 70.0
const BUBBLE_MAX_W := 340.0
const TEXT_TOP := 32.0
const WARM_CHARS := "aàáảãạăằắẳẵặâầấẩẫậbcdđeèéẻẽẹêềếểễệfghiìíỉĩịjklmnoòóỏõọôồốổỗộơờớởỡợpqrstuùúủũụưừứửữựvwxyỳýỷỹỵz" \
	+ "AÀÁẢÃẠĂÂẤBCDĐEÊẾFGHIÍJKLMNOÔỒỐƠỚPQRSTUÚƯỨVWXYÝZ0123456789 .,:;!?…–-\"'()[]/%"

var _viewport_size := Vector2(1152.0, 648.0)
var _pages: Array = []
var _page := -1
var _typing := 0.0
var _open := false
var _blip_gap := 0
var _pending_blip_pitch := -1.0
var _toast_left := 0.0
var _toast_typing := 0.0
var _arrow_t := 0.0
var _bubble_pos := Vector2.ZERO
var _bubble_pos_ok := false
var _fade_tw: Tween
var _bubble_tw: Tween

@onready var _root: Control = %Root
@onready var _frame: Control = %Frame
@onready var _fallback_disc: Panel = %FallbackDisc
@onready var _fallback_glyph: Label = %FallbackGlyph
@onready var _portrait_art: TextureRect = %PortraitArt
@onready var _ribbon: PanelContainer = %Ribbon
@onready var _speaker_name: Label = %SpeakerName
@onready var _text: RichTextLabel = %Text
@onready var _arrow: Label = %Arrow
@onready var _bubble: Control = %Bubble
@onready var _bubble_panel: PanelContainer = %BubblePanel
@onready var _bubble_name: Label = %BubbleName
@onready var _bubble_text: RichTextLabel = %BubbleText
@onready var _bubble_tail: Polygon2D = %BubbleTail


func _ready() -> void:
	apply_viewport_size(_viewport_size)


## Host đẩy kích thước viewport hiện tại để căn khung gốc và giới hạn bong bóng.
func apply_viewport_size(vs: Vector2) -> void:
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	_viewport_size = vs
	if _root != null:
		_root.offset_left = 0.0
		_root.offset_top = 0.0
		_root.offset_right = 0.0
		_root.offset_bottom = 0.0


func is_open() -> bool:
	return _open


func is_toast_visible() -> bool:
	return _bubble != null and _bubble.visible


func current_page_index() -> int:
	return _page


func is_page_done() -> bool:
	if _text == null:
		return true
	return _text.visible_characters < 0 or _text.visible_characters >= _text.get_total_character_count()


## Chuẩn bị hiển thị dưới màn tải để nạp trước glyph tiếng Việt và shader mặt nạ tròn.
func warm_begin() -> void:
	if _frame == null or _bubble == null:
		return
	_frame.visible = true
	_frame.modulate.a = 1.0
	_text.offset_top = -260.0
	_text.text = WARM_CHARS + "[b]" + WARM_CHARS + "[/b]"
	_text.visible_characters = -1
	_apply_portrait({})
	_apply_ribbon(WARM_CHARS, Color.WHITE)
	_bubble_name.text = WARM_CHARS
	_bubble_text.text = WARM_CHARS + "[b]" + WARM_CHARS + "[/b]"
	_bubble_text.visible_characters = -1
	_bubble_text.custom_minimum_size.x = BUBBLE_MAX_W
	_bubble.visible = true
	_bubble.modulate.a = 1.0
	_toast_left = 900.0


func warm_end() -> void:
	if _text == null:
		return
	_text.offset_top = TEXT_TOP
	if _open or _toast_left < 100.0:
		return
	_frame.visible = false
	_bubble.visible = false
	_toast_left = 0.0


## Mở danh sách trang thoại dạng [[speaker_dict, text], ...]; speaker_dict có thể mang `portrait_tex`.
func open_pages(pages: Array) -> void:
	_pages = pages
	_open = true
	_pending_blip_pitch = -1.0
	_blip_gap = 0
	if _bubble != null:
		_bubble.visible = false
	if _frame == null:
		return
	_frame.visible = true
	_frame.modulate.a = 0.0
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = create_tween()
	_fade_tw.tween_property(_frame, "modulate:a", 1.0, 0.15)
	_show_page(0)


## Hiện hết chữ trang hiện tại hoặc sang trang kế / đóng hộp thoại; trả về true nếu đã đóng.
func advance() -> bool:
	if not _open:
		return false
	if not is_page_done():
		_text.visible_characters = -1
		return false
	if _page + 1 < _pages.size():
		_show_page(_page + 1)
		return false
	close()
	return true


## Hàm tương thích ngược cho các autotest gọi trực tiếp `box.call("_advance")`.
func _advance() -> void:
	advance()


## Đóng hộp thoại và mờ dần khung giấy.
func close() -> void:
	if not _open:
		return
	_open = false
	_pending_blip_pitch = -1.0
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	if _frame == null:
		return
	_fade_tw = create_tween()
	_fade_tw.tween_property(_frame, "modulate:a", 0.0, 0.12)
	_fade_tw.tween_callback(func() -> void:
		if not _open and _frame != null:
			_frame.visible = false)


## Mở bong bóng nhắc ngắn (kem viền xanh lá, cùng kiểu với popup hướng dẫn của Sylph – TutorialOverlay; người dùng chốt 28/12/2026); host chịu trách nhiệm gọi `set_bubble_screen_tip` mỗi khung.
func show_toast(speaker: Dictionary, text: String, seconds := 4.5) -> void:
	if _bubble == null:
		return
	var col: Color = speaker.get("color", Color.WHITE)
	_bubble_name.text = str(speaker.get("name", ""))
	_bubble_name.add_theme_color_override("font_color", col.darkened(0.4))
	_bubble_text.text = text
	var font := _bubble_text.get_theme_font("normal_font")
	var w := font.get_string_size(_bubble_text.get_parsed_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x if font != null else 180.0
	_bubble_text.custom_minimum_size.x = clampf(w + 26.0, 96.0, BUBBLE_MAX_W)
	_bubble_panel.reset_size()
	_bubble_text.visible_characters = 0
	_toast_typing = 0.0
	_toast_left = seconds + text.length() / TOAST_CHARS_PER_SEC
	_bubble_pos_ok = false
	_bubble.visible = true
	_bubble.modulate.a = 0.0
	set_bubble_screen_tip(Vector2(_viewport_size.x * 0.5, _viewport_size.y * 0.38), 0.0)
	if _bubble_tw != null and _bubble_tw.is_valid():
		_bubble_tw.kill()
	_bubble_tw = create_tween()
	_bubble_tw.tween_property(_bubble, "modulate:a", 1.0, 0.15)


## Ẩn ngay bong bóng nhắc.
func hide_toast() -> void:
	_toast_left = 0.0
	_bubble_pos_ok = false
	if _bubble_tw != null and _bubble_tw.is_valid():
		_bubble_tw.kill()
	if _bubble != null:
		_bubble.visible = false


## Cập nhật vị trí neo trên màn hình của bong bóng nhắc với làm mượt lò xo tắt dần.
func set_bubble_screen_tip(tip: Vector2, smooth_delta := 0.0) -> void:
	if _bubble == null or _bubble_panel == null or _bubble_tail == null:
		return
	var bsz := _bubble_panel.get_combined_minimum_size()
	_bubble_panel.size = bsz
	if not _bubble_pos_ok or smooth_delta <= 0.0:
		_bubble_pos = tip
		_bubble_pos_ok = true
	else:
		_bubble_pos = _bubble_pos.lerp(tip, 1.0 - exp(-smooth_delta * 14.0))
	var snapped := _bubble_pos.round()
	var x := roundf(clampf(snapped.x - bsz.x * 0.3, 12.0, _viewport_size.x - bsz.x - 12.0))
	var y := roundf(clampf(snapped.y - bsz.y - 17.0, 12.0, _viewport_size.y - bsz.y - 200.0))
	_bubble.position = Vector2(x, y)
	_bubble_tail.position = Vector2(roundf(clampf(snapped.x - x - 8.0, 14.0, maxf(14.0, bsz.x - 32.0))), bsz.y - 2.0)


## Host đọc và xóa yêu cầu phát tiếng bíp mỗi khung (> 0 là cao độ cần phát, -1 là không có).
func consume_blip_pitch() -> float:
	var p := _pending_blip_pitch
	_pending_blip_pitch = -1.0
	return p


func _show_page(i: int) -> void:
	_page = i
	var sp: Dictionary = _pages[i][0]
	_apply_portrait(sp)
	_apply_ribbon(str(sp.get("name", "")), sp.get("color", Color.WHITE))
	var acc := (sp.get("color", Color.WHITE) as Color).darkened(0.45).to_html(false)
	_text.text = str(_pages[i][1]).replace("[b]", "[b][color=#%s]" % acc).replace("[/b]", "[/color][/b]")
	_text.visible_characters = 0
	_typing = 0.0
	_arrow.visible = false


func _apply_portrait(sp: Dictionary) -> void:
	var tex := sp.get("portrait_tex") as Texture2D
	var col: Color = sp.get("color", Color(0.42, 0.28, 0.18))
	var glyph := str(sp.get("glyph", str(sp.get("name", "?")).substr(0, 1)))
	if _portrait_art != null:
		_portrait_art.texture = tex
		_portrait_art.visible = tex != null
	if _fallback_disc != null:
		var sb := (_fallback_disc.get_theme_stylebox("panel") as StyleBoxFlat)
		if sb != null:
			var dup := sb.duplicate() as StyleBoxFlat
			dup.bg_color = col.darkened(0.28)
			_fallback_disc.add_theme_stylebox_override("panel", dup)
		_fallback_disc.visible = tex == null
	if _fallback_glyph != null:
		_fallback_glyph.text = glyph
		_fallback_glyph.add_theme_font_size_override("font_size", 46 if glyph.length() <= 1 else 28)
		_fallback_glyph.visible = tex == null


func _apply_ribbon(speaker_name: String, col: Color) -> void:
	if _speaker_name == null or _ribbon == null:
		return
	_speaker_name.text = speaker_name
	var sb := _ribbon.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		var dup := sb.duplicate() as StyleBoxFlat
		dup.bg_color = col.darkened(0.48)
		_ribbon.add_theme_stylebox_override("panel", dup)
	_ribbon.reset_size()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _open and _text != null and _arrow != null:
		if not is_page_done():
			var before := _text.visible_characters
			_typing += delta * CHARS_PER_SEC
			_text.visible_characters = int(_typing)
			if _text.visible_characters != before:
				_queue_blip(_pages[_page][0])
		_arrow.visible = is_page_done()
		_arrow_t += delta
		_arrow.modulate.a = 0.55 + 0.45 * sin(_arrow_t * 6.0)
	if _bubble != null and _bubble.visible and not _open:
		if _bubble_text.visible_characters >= 0 and _bubble_text.visible_characters < _bubble_text.get_total_character_count():
			_toast_typing += delta * TOAST_CHARS_PER_SEC
			_bubble_text.visible_characters = int(_toast_typing)
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast_left = 999.0
			if _bubble_tw != null and _bubble_tw.is_valid():
				_bubble_tw.kill()
			_bubble_tw = create_tween()
			_bubble_tw.tween_property(_bubble, "modulate:a", 0.0, 0.3)
			_bubble_tw.tween_callback(_toast_faded)
	elif _open and _bubble != null and _bubble.visible:
		_bubble.visible = false


func _queue_blip(sp: Dictionary) -> void:
	_blip_gap += 1
	if _blip_gap % 2 != 0:
		return
	var ch := _text.get_parsed_text().substr(maxi(_text.visible_characters - 1, 0), 1)
	if ch.strip_edges() == "" or ".,…!?–-\"".contains(ch):
		return
	_pending_blip_pitch = float(sp.get("pitch", 1.0)) * randf_range(0.94, 1.06)


func _toast_faded() -> void:
	if _toast_left >= 999.0 and _bubble != null:
		_bubble.visible = false
