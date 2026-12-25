extends Control

## Thanh máu / năng lượng vẽ bằng một shader (hud_bar.gdshader). `show_amount(cũ → mới)`: phần vừa mất để lại vệt sáng rồi rút dần.

const HudText := preload("res://ui/hud/hud_text.gd")
const SHADER := preload("res://assets/shaders/hud_bar.gdshader")
const BLANK := preload("res://assets/ui/hud/band.png")
const TRAIL_WAIT := 0.35
const TRAIL_SPEED := 0.55

## Dưới tỉ lệ này thì nhấp nháy đỏ (0 = không)
var danger_below := 0.0
var danger := false
var font_size := 17

var _mat: ShaderMaterial
var _k := -1.0
var _trail := 1.0
var _wait := 0.0
var _flash := 0.0
var _lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	_lbl = Label.new()
	_lbl.name = "Value"
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_override(&"font", HudText.heavy())
	_lbl.add_theme_color_override(&"font_color", Color.WHITE)
	_lbl.add_theme_color_override(&"font_outline_color", HudText.INK)
	_lbl.add_theme_constant_override(&"outline_size", 5)
	add_child(_lbl)


func _draw() -> void:
	draw_texture_rect(BLANK, Rect2(Vector2.ZERO, size), false)


func put(param: StringName, v: Variant) -> void:
	if _mat.get_shader_parameter(param) != v:
		_mat.set_shader_parameter(param, v)


## Đặt khung; `start` = px đầu thanh nằm dưới chân dung
func place(r: Rect2, start: float) -> void:
	if r.is_equal_approx(Rect2(position, size)):
		return
	position = r.position
	size = r.size
	put(&"px", r.size)
	put(&"start", start)
	_lbl.position = Vector2(start, -1)
	_lbl.size = Vector2(r.size.x - start, r.size.y)
	_lbl.add_theme_font_size_override(&"font_size", font_size)
	queue_redraw()


func show_amount(value: float, max_value: float, text: String, delta: float) -> void:
	var k := clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	if _k < 0.0:
		_trail = k
	elif k < _k - 0.0005:
		_wait = TRAIL_WAIT
	elif k > _k + 0.004:
		_flash = 1.0
	_k = k
	_wait -= delta
	_trail = maxf(k, _trail - TRAIL_SPEED * delta if _wait <= 0.0 else _trail)
	_flash = maxf(_flash - delta * 2.2, 0.0)
	danger = k < danger_below
	put(&"value", k)
	put(&"trail", _trail)
	put(&"flash", _flash if danger_below > 0.0 else 0.0)
	put(&"danger", 1.0 if danger else 0.0)
	if _lbl.text != text:
		_lbl.text = text
