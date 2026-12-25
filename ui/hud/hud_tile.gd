extends Control

## Ô hình trên HUD lúc đánh: vũ khí, chiêu E / R, Echo, chân dung. Vẽ bằng một shader (hud_tile.gdshader) = 1 lần vẽ;
## `key` = phím góc trên trái, `seconds` = số giây hồi giữa ô.

const HudText := preload("res://ui/hud/hud_text.gd")
const SHADER := preload("res://assets/shaders/hud_tile.gdshader")
const BLANK := preload("res://assets/ui/hud/band.png")

var texture: Texture2D:
	set(v):
		if v != texture:
			texture = v
			queue_redraw()
var round_shape := false:
	set(v): round_shape = _put(&"round_shape", v)
var frame := Color("#c99a48"):
	set(v): frame = _put(&"frame", v)
var glow_color := Color("#ffd66b"):
	set(v): glow_color = _put(&"glow_color", v)
var dimmed := false:
	set(v):
		dimmed = v
		_put(&"dim", 1.0 if v else 0.0)
var glow := false:
	set(v):
		glow = v
		_put(&"glow", 1.0 if v else 0.0)
var fill := -1.0:
	set(v): fill = _put(&"fill", snappedf(v, 0.005))
var cooldown := 0.0:
	set(v): cooldown = _put(&"cooldown", snappedf(v, 0.004))
var ring := -1.0:
	set(v): ring = _put(&"ring", snappedf(v, 0.004))
var key := "":
	set(v):
		key = v
		_label("Key", v, Vector2(3, -3), 16, false)
var seconds := "":
	set(v):
		if v != seconds:
			seconds = v
			_label("Seconds", v, Vector2.ZERO, roundi(size.y * 0.44), true)

var _mat: ShaderMaterial
var _sent := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_put(&"px", size.x)
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(texture if texture != null else BLANK, Rect2(Vector2.ZERO, size), false)


## Chỉ gửi tham số khi đổi
func _put(param: StringName, v: Variant) -> Variant:
	if _sent.get(param) != v:
		_sent[param] = v
		_mat.set_shader_parameter(param, v)
	return v


func _label(n: String, t: String, at: Vector2, px: int, centered: bool) -> void:
	var l := get_node_or_null(n) as Label
	if l == null:
		l = Label.new()
		l.name = n
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override(&"font", HudText.heavy())
		l.add_theme_color_override(&"font_color", HudText.CREAM)
		l.add_theme_color_override(&"font_outline_color", HudText.INK)
		l.add_theme_constant_override(&"outline_size", 7)
		add_child(l)
		if centered:
			l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		else:
			l.position = at
	l.add_theme_font_size_override(&"font_size", maxi(px, 1))
	l.text = t
