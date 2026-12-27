@tool
class_name LoadingBar
extends Control

## Thanh tải của LoadingScreen, vẽ bằng code (nét ở mọi độ phân giải): khung viền vàng 2 lớp bo góc, 2 đầu hoa văn
## cuộn có ngọc đỏ, phần đã tải vàng cam sáng dần về đầu thanh + kim tuyến + vệt sáng lướt qua, huy hiệu dấu chân cáo
## ở đầu thanh, sao lấp lánh. `value` 0..1 (GameManager đẩy qua LoadingScreen.set_progress). Mọi kích thước tính theo chiều cao node.

@export_range(0.0, 1.0) var value: float = 0.62:
	set(v):
		value = v
		queue_redraw()

var _t := 0.0
var _styled_size := Vector2(-1.0, -1.0)

const GOLD := Color(0.93, 0.72, 0.30)
const GOLD_LIGHT := Color(1.0, 0.92, 0.6)
const GOLD_DARK := Color(0.58, 0.36, 0.10)
const OUTLINE := Color(0.18, 0.09, 0.03)
const TRACK := Color(0.14, 0.08, 0.04, 0.94)
const FILL_DEEP := Color(0.80, 0.42, 0.08)
const FILL_BRIGHT := Color(1.0, 0.80, 0.30)
const GEM := Color(0.72, 0.10, 0.06)
const MEDAL_IN := Color(0.24, 0.13, 0.05)

var _sb_outline: StyleBoxFlat
var _sb_frame: StyleBoxFlat
var _sb_inner_dark: StyleBoxFlat
var _sb_inner_light: StyleBoxFlat
var _sb_fill: StyleBoxFlat
var _glow: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_resources()


func _ensure_resources() -> void:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 64
		_glow.height = 64
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.9, 0.55, 0.6))
		g.set_color(1, Color(1.0, 0.75, 0.3, 0.0))
		_glow.gradient = g
	if _sb_outline == null or _styled_size != size:
		_styled_size = size
		_make_styles()


func advance(dt: float) -> void:
	_t += dt
	queue_redraw()


func _make_styles() -> void:
	var h := size.y
	var r := int(round(h * 0.22))
	_sb_outline = _box(Color(0, 0, 0, 0), OUTLINE, maxi(2, int(h * 0.06)), r + 2)
	_sb_outline.shadow_color = Color(0, 0, 0, 0.45)
	_sb_outline.shadow_size = int(h * 0.16)
	_sb_outline.shadow_offset = Vector2(0, h * 0.05)
	_sb_frame = _box(TRACK, GOLD, maxi(2, int(h * 0.1)), r)
	_sb_inner_dark = _box(Color(0, 0, 0, 0), Color(OUTLINE, 0.85), maxi(1, int(h * 0.035)), maxi(r - 2, 1))
	_sb_inner_dark.draw_center = false
	_sb_inner_light = _box(Color(0, 0, 0, 0), Color(GOLD_LIGHT, 0.4), 1, maxi(r - 3, 1))
	_sb_inner_light.draw_center = false
	_sb_fill = _box(FILL_DEEP, Color(0, 0, 0, 0), 0, maxi(r - 4, 1))


static func _box(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.corner_detail = 6
	return sb


func _draw() -> void:
	_ensure_resources()
	var w := size.x
	var h := size.y
	var cy := h * 0.5
	var cap := h * 0.72                  # hoa văn mỗi đầu chiếm chừng này
	var body := Rect2(cap, h * 0.16, w - cap * 2.0, h * 0.68)
	# khung
	draw_style_box(_sb_outline, body.grow(2))
	draw_style_box(_sb_frame, body)
	var ring := maxf(h * 0.1, 2.0)
	draw_style_box(_sb_inner_dark, body.grow(-ring))
	# phần đã tải
	var inner := body.grow(-ring - maxf(h * 0.035, 1.0))
	var v := clampf(value, 0.0, 1.0)
	var fw := inner.size.x * v
	if fw > 1.0:
		var fr := Rect2(inner.position, Vector2(fw, inner.size.y))
		draw_style_box(_sb_fill, fr)
		var x0 := fr.position.x + 1.0
		var x1 := fr.end.x - 1.0
		var y0 := fr.position.y + 1.0
		var y1 := fr.end.y - 1.0
		# sáng dần về đầu thanh
		_quad(x0, y0, x1, y1, [Color(FILL_BRIGHT, 0.0), Color(FILL_BRIGHT, 0.9), Color(FILL_BRIGHT, 0.8), Color(FILL_BRIGHT, 0.0)])
		# dải sáng giữa thanh (kim loại) + tối mép dưới
		var ym := lerpf(y0, y1, 0.42)
		_quad(x0, y0, x1, ym, [Color(1, 0.95, 0.7, 0.05), Color(1, 0.97, 0.75, 0.35), Color(1, 0.97, 0.75, 0.0), Color(1, 0.95, 0.7, 0.0)])
		_quad(x0, ym, x1, y1, [Color(0.3, 0.1, 0, 0.0), Color(0.3, 0.1, 0, 0.0), Color(0.3, 0.1, 0, 0.32), Color(0.3, 0.1, 0, 0.32)])
		# kim tuyến lấp lánh trong phần đã tải
		for i in 14:
			var fx := fmod(i * 0.6180339 + 0.13, 1.0)
			var fy := fmod(i * 0.4142135 + 0.27, 1.0)
			var px := lerpf(x0, x1, fx)
			if px > x1 - h * 0.3:
				continue
			var a := 0.5 + 0.5 * sin(_t * (2.0 + fmod(i * 0.77, 1.5)) + i * 1.9)
			draw_circle(Vector2(px, lerpf(y0 + 1.0, y1 - 1.0, fy)), maxf(h * 0.035, 0.8) * (0.6 + a * 0.6), Color(1, 1, 0.85, a * 0.8))
		# vệt sáng chéo lướt dọc phần đã tải
		var period := 1.8
		var k := fmod(_t, period) / period
		var bw := h * 0.9
		var bx := lerpf(x0 - bw, x1 + bw, k)
		var sx0 := clampf(bx - bw * 0.5, x0, x1)
		var sx1 := clampf(bx + bw * 0.5, x0, x1)
		if sx1 - sx0 > 1.0:
			var sk := (y1 - y0) * 0.35
			draw_polygon(PackedVector2Array([Vector2(clampf(sx0 + sk, x0, x1), y0), Vector2(clampf(sx1 + sk, x0, x1), y0),
				Vector2(sx1, y1), Vector2(sx0, y1)]), PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.35),
				Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
	draw_style_box(_sb_inner_light, body.grow(-ring - maxf(h * 0.035, 1.0)))
	# 2 đầu hoa văn
	_cap(Vector2(cap, cy), -1.0, h)
	_cap(Vector2(w - cap, cy), 1.0, h)
	# huy hiệu dấu chân ở đầu thanh + quầng sáng
	var hx := clampf(inner.position.x + fw, inner.position.x + h * 0.3, inner.end.x)
	var head := Vector2(hx, cy)
	var gr := h * (1.05 + 0.08 * sin(_t * 3.0))
	draw_texture_rect(_glow, Rect2(head - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false)
	_paw_medallion(head, h * 0.44)
	# Sao lấp lánh quanh đầu thanh và đầu phải (hạ thấp để không chạm ký hiệu % phía trên)
	_sparkle(head + Vector2(h * 1.15, -h * 0.34), h * 0.2, 0.0)
	_sparkle(head + Vector2(-h * 1.1, h * 0.55), h * 0.14, 1.7)
	_sparkle(head + Vector2(h * 1.6, h * 0.4), h * 0.11, 3.1)
	_sparkle(Vector2(w - cap * 0.15, cy - h * 0.42), h * 0.18, 0.9)


func _quad(x0: float, y0: float, x1: float, y1: float, cols: Array) -> void:
	draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]),
		PackedColorArray(cols))


## Hoa văn đầu thanh: mũi kim cương vàng chĩa ra ngoài có ngọc đỏ + 2 lọn cuộn trên / dưới chỗ nối với thân thanh
func _cap(at: Vector2, dir: float, h: float) -> void:
	var lw := maxf(h * 0.06, 1.2)
	# lọn cuộn (vẽ trước, nằm dưới mũi)
	for sy: float in [-1.0, 1.0]:
		var c := at + Vector2(dir * h * 0.1, sy * h * 0.36)
		var pts := PackedVector2Array()
		var r := h * 0.17
		for i in 15:
			var a := lerpf(PI * 0.5, PI * 2.1, float(i) / 14.0)
			var rr := r * (1.0 - 0.35 * float(i) / 14.0)
			pts.append(c + Vector2(dir * cos(a) * rr, sy * sin(a) * rr))
		draw_polyline(pts, OUTLINE, lw * 2.6, true)
		draw_polyline(pts, GOLD, lw * 1.3, true)
		draw_circle(pts[pts.size() - 1], lw * 1.1, GOLD_LIGHT)
	var tip := at + Vector2(dir * h * 0.74, 0)
	var up := at + Vector2(dir * h * 0.3, -h * 0.3)
	var back := at + Vector2(-dir * h * 0.04, 0)
	var dn := at + Vector2(dir * h * 0.3, h * 0.3)
	draw_colored_polygon(PackedVector2Array([tip, up, back, dn]), GOLD)
	draw_colored_polygon(PackedVector2Array([tip, up, at + Vector2(dir * h * 0.3, 0)]), Color(GOLD_LIGHT, 0.7))
	draw_polyline(PackedVector2Array([tip, up, back, dn, tip]), OUTLINE, lw, true)
	# ngọc đỏ
	var c2 := at + Vector2(dir * h * 0.34, 0)
	var s := h * 0.15
	var gem := PackedVector2Array([c2 + Vector2(dir * s, 0), c2 + Vector2(0, -s), c2 + Vector2(-dir * s, 0), c2 + Vector2(0, s)])
	draw_colored_polygon(gem, GEM)
	draw_colored_polygon(PackedVector2Array([c2 + Vector2(0, -s), c2 + Vector2(-dir * s, 0), c2]), Color(1, 0.5, 0.4, 0.55))
	draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[0]]), OUTLINE, lw * 0.7, true)


## Huy hiệu: 4 cánh sao vàng (trên / dưới dài hơn) + vòng vàng + đĩa nâu sẫm + dấu chân vàng
func _paw_medallion(c: Vector2, r: float) -> void:
	var lw := maxf(r * 0.09, 1.0)
	for d: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		var length := r * (1.55 if d.x == 0.0 else 1.3)
		var side := Vector2(-d.y, d.x) * r * 0.32
		var spike := PackedVector2Array([c + d * length, c + side, c - side])
		draw_colored_polygon(spike, GOLD)
		draw_polyline(PackedVector2Array([spike[0], spike[1], spike[2], spike[0]]), OUTLINE, lw, true)
	draw_circle(c, r * 1.06, OUTLINE)
	draw_circle(c, r, GOLD)
	draw_arc(c, r * 0.92, PI * 1.1, PI * 1.9, 16, Color(GOLD_LIGHT, 0.8), lw * 1.2, true)
	draw_circle(c, r * 0.74, OUTLINE)
	draw_circle(c, r * 0.68, MEDAL_IN)
	# dấu chân vàng: đệm lớn + 4 ngón
	var pad := c + Vector2(0, r * 0.16)
	draw_set_transform(pad, 0.0, Vector2(1.15, 0.92))
	draw_circle(Vector2.ZERO, r * 0.24, GOLD_LIGHT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for t: Vector2 in [Vector2(-0.33, -0.08), Vector2(-0.12, -0.3), Vector2(0.12, -0.3), Vector2(0.33, -0.08)]:
		draw_circle(c + t * r, r * 0.115, GOLD_LIGHT)


## Sao 4 cánh nhấp nháy
func _sparkle(c: Vector2, r: float, phase: float) -> void:
	var a := 0.5 + 0.5 * sin(_t * 2.6 + phase)
	if a < 0.05:
		return
	var s := r * (0.6 + 0.4 * a)
	var col := Color(1.0, 0.97, 0.8, a)
	var pts := PackedVector2Array()
	for i in 8:
		var ang := i * TAU / 8.0 - PI * 0.5
		var rr := s if i % 2 == 0 else s * 0.22
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, col)
	draw_circle(c, s * 0.18, Color(1, 1, 1, a))
