class_name SkillIcons
extends RefCounted

## Biểu tượng kỹ năng vẽ bằng code (tối giản, dùng cho công cụ bake hoặc dự phòng).
## `SkillIcons.draw(canvas, rect, weapon, id, locked)` – 4 vũ khí × 5 ô (basic / e / hold / ult / dash).
## `locked` = true → mọi màu chuyển xám mờ (ô chưa học được).
## Tọa độ trong ngữ cảnh vẽ là "đơn vị" [-1, 1] quanh tâm ô (y hướng xuống).
## Không dùng static var có thể thay đổi – mọi trạng thái vẽ nằm trong `_DrawCtx` cục bộ mỗi lượt gọi.

## Màu quầng sáng / chủ đạo theo vũ khí (theo nguyên liệu map của vũ khí)
const WEAPON_GLOW := {
	&"Sword": Color("#F2A93B"),
	&"Fan": Color("#46D6C4"),
	&"Gun": Color("#8BD94E"),
	&"Hammer": Color("#FF7A3A"),
}

const INK := Color("#241A12")
const STEEL := Color("#E6EDF3")
const STEEL_DARK := Color("#8FA2B4")
const GOLD := Color("#E0AE48")
const WOOD := Color("#7A4A28")
const PAPER := Color("#F3E7C9")
const STONE := Color("#9A9CA4")


static func glow_color(weapon: StringName) -> Color:
	return WEAPON_GLOW.get(weapon, Color("#F2A93B"))


static func draw(canvas: CanvasItem, rect: Rect2, weapon: StringName, id: String, locked := false) -> void:
	if canvas == null:
		return
	var ctx := _DrawCtx.new(canvas, rect, locked)
	var g := glow_color(weapon)
	match String(weapon):
		"Sword":
			ctx.sword_icon(id, g)
		"Fan":
			ctx.fan_icon(id, g)
		"Gun":
			ctx.gun_icon(id, g)
		"Hammer":
			ctx.hammer_icon(id, g)


## Ngữ cảnh vẽ cục bộ cho một lần gọi `SkillIcons.draw`, tránh trạng thái toàn cục dùng chung.
class _DrawCtx extends RefCounted:
	var _ci: CanvasItem
	var _c: Vector2 = Vector2.ZERO
	var _r: float = 1.0
	var _locked: bool = false

	func _init(canvas: CanvasItem, rect: Rect2, locked: bool) -> void:
		_ci = canvas
		_locked = locked
		_c = rect.get_center()
		_r = minf(rect.size.x, rect.size.y) * 0.5

	# ---------- công cụ ----------

	func _t(col: Color) -> Color:
		if not _locked:
			return col
		var v := col.get_luminance() * 0.55 + 0.16
		return Color(v, v * 0.96, v * 0.9, col.a * 0.55)

	func _pts(arr: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v in arr:
			out.append(_c + (v as Vector2) * _r)
		return out

	## Đa giác có viền sẫm
	func _poly(arr: Array, fill: Color, outline := INK, ow := 0.055) -> void:
		var pts := _pts(arr)
		_ci.draw_colored_polygon(pts, _t(fill))
		if ow > 0.0:
			var closed := pts.duplicate()
			closed.append(pts[0])
			_ci.draw_polyline(closed, _t(outline), maxf(1.5, ow * _r), true)

	func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
		_ci.draw_line(_c + a * _r, _c + b * _r, _t(col), maxf(1.0, w * _r), true)

	func _stroke(arr: Array, col: Color, w: float) -> void:
		_ci.draw_polyline(_pts(arr), _t(col), maxf(1.0, w * _r), true)

	func _circle(at: Vector2, rad: float, col: Color, outline := INK, ow := 0.05) -> void:
		if ow > 0.0:
			_ci.draw_circle(_c + at * _r, rad * _r + ow * _r * 0.5, _t(outline))
		_ci.draw_circle(_c + at * _r, rad * _r, _t(col))

	func _arc(at: Vector2, rad: float, a0: float, a1: float, col: Color, w: float) -> void:
		_ci.draw_arc(_c + at * _r, rad * _r, a0, a1, 32, _t(col), maxf(1.0, w * _r), true)

	func _rot(v: Vector2, ang: float) -> Vector2:
		return v.rotated(ang)

	## Hình chữ nhật xoay (tâm, nửa dài, nửa rộng, góc)
	func _box(center: Vector2, hx: float, hy: float, ang: float, fill: Color, outline := INK, ow := 0.05) -> void:
		_poly([center + _rot(Vector2(-hx, -hy), ang), center + _rot(Vector2(hx, -hy), ang),
			center + _rot(Vector2(hx, hy), ang), center + _rot(Vector2(-hx, hy), ang)], fill, outline, ow)

	## Vệt tốc độ bên trái (lướt)
	func _speed_lines(x_end: float, ys: Array, col: Color) -> void:
		var lens := [0.55, 0.8, 0.45]
		for i in ys.size():
			var y: float = ys[i]
			_line(Vector2(x_end - lens[i % 3], y), Vector2(x_end, y), col, 0.07)

	## Ngôi sao chạm / tia lửa
	func _spark(at: Vector2, rad: float, col: Color) -> void:
		var arr: Array = []
		for i in 8:
			var a := float(i) * PI / 4.0 - PI / 2.0
			arr.append(at + Vector2(cos(a), sin(a)) * (rad if i % 2 == 0 else rad * 0.42))
		_poly(arr, col, INK, 0.035)

	# ---------- Kiếm ----------

	## Thanh kiếm từ chuôi (base) tới mũi (tip)
	func _sword(base: Vector2, tip: Vector2, w := 0.13) -> void:
		var d := (tip - base).normalized()
		var n := Vector2(-d.y, d.x)
		var guard_c := base
		# lưỡi
		var b0 := guard_c + d * 0.04
		_poly([b0 + n * w, tip - d * w * 1.6 + n * w, tip, tip - d * w * 1.6 - n * w, b0 - n * w], STEEL)
		_line(b0 + d * 0.05, tip - d * w * 1.8, STEEL_DARK, 0.035)
		# chuôi
		var grip_end := guard_c - d * 0.3
		_poly([guard_c + n * 0.055, grip_end + n * 0.055, grip_end - n * 0.055, guard_c - n * 0.055], WOOD, INK, 0.04)
		# đốc
		_poly([guard_c + n * 0.3 + d * 0.06, guard_c + n * 0.3 - d * 0.04, guard_c - n * 0.3 - d * 0.04, guard_c - n * 0.3 + d * 0.06], GOLD, INK, 0.045)
		_circle(grip_end - d * 0.05, 0.075, GOLD, INK, 0.04)

	func sword_icon(id: String, g: Color) -> void:
		match id:
			"basic":
				# 3 vệt chém sau lưỡi kiếm
				for i in 3:
					_arc(Vector2(-0.35, 0.35), 0.62 + i * 0.2, -PI * 0.5 + 0.12, -0.12, g.lightened(0.25 + i * 0.12), 0.09 - i * 0.015)
				_sword(Vector2(-0.5, 0.5), Vector2(0.62, -0.62))
			"e":
				# vòng bão kiếm: vòng xoáy + 3 thanh kiếm chạy theo vòng
				_arc(Vector2.ZERO, 0.66, 0.2, TAU - 0.4, g, 0.12)
				_arc(Vector2.ZERO, 0.44, PI * 0.3, PI * 1.6, g.lightened(0.35), 0.07)
				for k in 3:
					var a := float(k) * TAU / 3.0 - PI * 0.5
					var pos := Vector2(cos(a), sin(a)) * 0.66
					var tg := Vector2(-sin(a), cos(a))
					_sword(pos - tg * 0.24, pos + tg * 0.3, 0.07)
				_circle(Vector2.ZERO, 0.13, Color(1, 0.96, 0.82), INK, 0.04)
			"hold":
				# sóng chém hình trăng khuyết bay sang phải
				var outer: Array = []
				var inner: Array = []
				for i in 13:
					var a := lerpf(-1.25, 1.25, float(i) / 12.0)
					outer.append(Vector2(-0.35, 0.0) + Vector2(cos(a), sin(a)) * 0.95)
					inner.append(Vector2(-0.6, 0.0) + Vector2(cos(a), sin(a)) * 0.82)
				inner.reverse()
				_poly(outer + inner, g.lightened(0.3))
				_stroke(outer, Color(1, 1, 1, 0.9), 0.05)
				_speed_lines(-0.25, [-0.45, 0.0, 0.45], g.lightened(0.15))
			"ult":
				# 2 tàu ma
				_ghost_ship(Vector2(0.28, -0.18), 0.62, Color(0.78, 0.92, 1.0, 0.75))
				_ghost_ship(Vector2(-0.12, 0.12), 0.9, Color(0.86, 0.96, 1.0, 1.0))
				var wave: Array = []
				for i in 13:
					var x := lerpf(-0.95, 0.95, float(i) / 12.0)
					wave.append(Vector2(x, 0.78 + sin(x * 9.0) * 0.06))
				_stroke(wave, g, 0.08)
			"dash":
				_speed_lines(-0.3, [-0.35, 0.05, 0.45], g.lightened(0.2))
				_sword(Vector2(-0.45, 0.32), Vector2(0.82, -0.28), 0.12)
				_spark(Vector2(0.82, -0.28), 0.2, Color(1, 0.95, 0.75))

	func _ghost_ship(at: Vector2, s: float, col: Color) -> void:
		var o := at
		# thân tàu
		_poly([o + Vector2(-0.62, 0.32) * s, o + Vector2(0.62, 0.32) * s, o + Vector2(0.42, 0.62) * s, o + Vector2(-0.44, 0.62) * s],
			Color(col.r * 0.55, col.g * 0.62, col.b * 0.75, col.a), INK, 0.05)
		# cột buồm
		_line(o + Vector2(0.0, 0.34) * s, o + Vector2(0.0, -0.66) * s, INK, 0.05 * s + 0.01)
		# buồm rách
		_poly([o + Vector2(0.04, -0.6) * s, o + Vector2(0.5, -0.4) * s, o + Vector2(0.42, -0.08) * s, o + Vector2(0.52, 0.18) * s,
			o + Vector2(0.04, 0.2) * s], col, INK, 0.04)
		_poly([o + Vector2(-0.04, -0.46) * s, o + Vector2(-0.04, 0.16) * s, o + Vector2(-0.44, 0.16) * s, o + Vector2(-0.34, -0.12) * s],
			col, INK, 0.04)

	# ---------- Quạt ----------

	## Quạt xòe: chốt ở `pivot`, bán kính `rad`, góc a0..a1
	func _fan(pivot: Vector2, rad: float, a0: float, a1: float, ribs: int, g: Color) -> void:
		var outer: Array = [pivot]
		for i in 17:
			var a := lerpf(a0, a1, float(i) / 16.0)
			outer.append(pivot + Vector2(cos(a), sin(a)) * rad)
		_poly(outer, PAPER)
		# các nếp quạt so le sáng / tối
		for k in ribs:
			if k % 2 == 1:
				var aa := lerpf(a0, a1, float(k) / ribs)
				var ab := lerpf(a0, a1, float(k + 1) / ribs)
				_ci.draw_colored_polygon(_pts([pivot + Vector2(cos(aa), sin(aa)) * rad * 0.3, pivot + Vector2(cos(aa), sin(aa)) * rad,
					pivot + Vector2(cos(ab), sin(ab)) * rad, pivot + Vector2(cos(ab), sin(ab)) * rad * 0.3]), _t(Color(g, 0.35)))
		for k in ribs + 1:
			var a := lerpf(a0, a1, float(k) / ribs)
			_line(pivot, pivot + Vector2(cos(a), sin(a)) * rad, WOOD, 0.04)
		_arc(pivot, rad * 0.97, a0, a1, g.darkened(0.15), 0.08)
		_circle(pivot, 0.09, GOLD, INK, 0.04)

	func fan_icon(id: String, g: Color) -> void:
		match id:
			"basic":
				_fan(Vector2(0.0, 0.62), 1.15, -PI + 0.38, -0.38, 8, g)
			"e":
				# lốc xoáy
				for i in 6:
					var t := float(i) / 5.0
					var y := lerpf(-0.68, 0.7, t)
					var rx := lerpf(0.78, 0.13, t)
					var cx := sin(t * 3.0) * 0.12
					_ci.draw_set_transform(_c + Vector2(cx, y) * _r, 0.0, Vector2(1.0, 0.32))
					_ci.draw_arc(Vector2.ZERO, rx * _r, 0.0, TAU, 28, _t(g.lightened(0.1 + t * 0.25)), maxf(1.5, 0.08 * _r), true)
					_ci.draw_set_transform(Vector2.ZERO)
				for p in [Vector2(-0.72, -0.2), Vector2(0.66, 0.15), Vector2(-0.45, 0.45)]:
					_poly([p + Vector2(0, -0.09), p + Vector2(0.07, 0), p + Vector2(0, 0.09), p + Vector2(-0.07, 0)], Color("#9BCB5A"), INK, 0.03)
			"hold":
				# 3 luồng gió nặng có đuôi xoắn
				for i in 3:
					var y := -0.45 + i * 0.45
					var pts: Array = []
					for k in 11:
						var x := lerpf(-0.85, 0.45, float(k) / 10.0)
						pts.append(Vector2(x, y + sin(x * 4.0 + i) * 0.06))
					_stroke(pts, g.lightened(0.1 * i), 0.11)
					_arc(Vector2(0.45, y - 0.14), 0.14, PI * 0.5, PI * 2.1, g.lightened(0.1 * i), 0.1)
			"ult":
				# rồng gió: thân uốn S + đầu
				var body: Array = []
				for k in 17:
					var t := float(k) / 16.0
					body.append(Vector2(lerpf(-0.85, 0.35, t), 0.55 - t * 0.85 + sin(t * TAU * 1.1) * 0.28))
				_stroke(body, INK, 0.27)
				_stroke(body, g, 0.19)
				_stroke(body, g.lightened(0.45), 0.06)
				var h := Vector2(0.48, -0.42)
				_poly([h + Vector2(-0.2, -0.12), h + Vector2(0.1, -0.2), h + Vector2(0.42, -0.04), h + Vector2(0.38, 0.08),
					h + Vector2(0.05, 0.12), h + Vector2(-0.2, 0.12)], g)
				_poly([h + Vector2(-0.12, -0.12), h + Vector2(-0.3, -0.42), h + Vector2(0.0, -0.16)], GOLD, INK, 0.03)
				_circle(h + Vector2(0.06, -0.05), 0.045, Color(1, 1, 0.8), INK, 0.02)
				_stroke([h + Vector2(0.35, 0.06), h + Vector2(0.5, 0.25), h + Vector2(0.42, 0.42)], g.lightened(0.4), 0.035)
			"dash":
				_speed_lines(-0.2, [-0.35, 0.05, 0.45], g.lightened(0.2))
				_fan(Vector2(-0.3, 0.1), 1.05, -0.32, 0.32, 4, g)

	# ---------- Súng ----------

	func _pistol(at: Vector2, s: float) -> void:
		var metal := Color("#5B6878")
		_box(at + Vector2(0.22, -0.12) * s, 0.42 * s, 0.11 * s, 0.0, metal)
		_box(at + Vector2(-0.12, -0.05) * s, 0.22 * s, 0.17 * s, 0.0, metal.lightened(0.15))
		_poly([at + Vector2(-0.3, 0.05) * s, at + Vector2(-0.04, 0.05) * s, at + Vector2(-0.14, 0.52) * s, at + Vector2(-0.42, 0.48) * s], WOOD)
		_arc(at + Vector2(0.03, 0.15) * s, 0.1 * s, 0.0, PI, INK, 0.04)
		_line(at + Vector2(0.5, -0.24) * s, at + Vector2(0.58, -0.24) * s, INK, 0.05)

	func gun_icon(id: String, g: Color) -> void:
		match id:
			"basic":
				_pistol(Vector2(-0.32, 0.05), 1.3)
				for i in 2:
					var x := 0.68 + i * 0.2
					_box(Vector2(x, -0.11), 0.08, 0.05, 0.0, g.lightened(0.3), INK, 0.03)
			"e":
				# đạn đại bác + vệt lửa
				_poly([Vector2(-0.95, -0.12), Vector2(-0.1, -0.42), Vector2(-0.1, 0.42), Vector2(-0.95, 0.12)], Color("#FF9A3A"), INK, 0.0)
				_poly([Vector2(-0.7, -0.05), Vector2(-0.1, -0.22), Vector2(-0.1, 0.22), Vector2(-0.7, 0.05)], Color("#FFE07A"), INK, 0.0)
				_circle(Vector2(0.18, 0.05), 0.5, Color("#3C424C"), INK, 0.06)
				_circle(Vector2(0.02, -0.12), 0.13, Color(1, 1, 1, 0.55), INK, 0.0)
				_arc(Vector2(0.18, 0.05), 0.5, -PI * 0.3, PI * 0.6, g, 0.06)
				_line(Vector2(0.45, -0.38), Vector2(0.6, -0.62), WOOD, 0.06)
				_spark(Vector2(0.64, -0.68), 0.2, Color("#FFD34A"))
			"hold":
				# Kameha: quả cầu tụ khí + tia dài
				_poly([Vector2(-0.4, -0.3), Vector2(0.98, -0.18), Vector2(0.98, 0.18), Vector2(-0.4, 0.3)], g, INK, 0.05)
				_poly([Vector2(-0.4, -0.12), Vector2(0.98, -0.06), Vector2(0.98, 0.06), Vector2(-0.4, 0.12)], Color(1, 1, 0.9), INK, 0.0)
				_circle(Vector2(-0.48, 0.0), 0.42, g.lightened(0.2), INK, 0.06)
				_circle(Vector2(-0.48, 0.0), 0.24, Color(1, 1, 0.92), INK, 0.0)
				_spark(Vector2(-0.82, -0.52), 0.13, Color(1, 1, 0.85))
				_spark(Vector2(-0.12, 0.55), 0.1, Color(1, 1, 0.85))
			"ult":
				# phân thân: 3 bóng cáo
				_fox_head(Vector2(-0.48, 0.12), 0.62, Color(g, 0.55))
				_fox_head(Vector2(0.48, 0.12), 0.62, Color(g, 0.55))
				_fox_head(Vector2(0.0, 0.0), 0.82, Color("#E9873A"))
			"dash":
				_speed_lines(-0.45, [-0.4, 0.0, 0.4], g.lightened(0.2))
				_pistol(Vector2(-0.08, 0.08), 1.15)
				_spark(Vector2(0.72, -0.12), 0.2, Color("#FFE07A"))

	func _fox_head(at: Vector2, s: float, col: Color) -> void:
		_poly([at + Vector2(-0.42, -0.1) * s, at + Vector2(-0.36, -0.62) * s, at + Vector2(-0.08, -0.3) * s], col, INK, 0.04)
		_poly([at + Vector2(0.42, -0.1) * s, at + Vector2(0.36, -0.62) * s, at + Vector2(0.08, -0.3) * s], col, INK, 0.04)
		_poly([at + Vector2(-0.48, -0.18) * s, at + Vector2(0.48, -0.18) * s, at + Vector2(0.3, 0.22) * s, at + Vector2(0.0, 0.5) * s,
			at + Vector2(-0.3, 0.22) * s], col, INK, 0.045)
		_poly([at + Vector2(-0.22, 0.18) * s, at + Vector2(0.22, 0.18) * s, at + Vector2(0.0, 0.48) * s], Color(1, 0.96, 0.9, col.a), INK, 0.0)
		_circle(at + Vector2(-0.18, 0.0) * s, 0.05 * s, INK, INK, 0.0)
		_circle(at + Vector2(0.18, 0.0) * s, 0.05 * s, INK, INK, 0.0)

	# ---------- Búa ----------

	## Búa: cán từ `grip` hướng `ang` (0 = hướng lên), đầu búa ở đỉnh cán
	func _hammer(grip: Vector2, length: float, ang: float, g: Color, head := 1.0) -> void:
		var d := Vector2(0, -1).rotated(ang)
		var top := grip + d * length
		_box((grip + top) * 0.5, 0.06, length * 0.5, ang, WOOD, INK, 0.04)
		_box(top, 0.42 * head, 0.24 * head, ang, STONE)
		_box(top, 0.12 * head, 0.25 * head, ang, g, INK, 0.035)

	func hammer_icon(id: String, g: Color) -> void:
		match id:
			"basic":
				_hammer(Vector2(-0.45, 0.62), 1.05, 0.55, g)
				_spark(Vector2(0.55, 0.45), 0.26, Color("#FFE07A"))
			"e":
				# đập đất + vòng sóng chấn
				for i in 3:
					_ci.draw_set_transform(_c + Vector2(0.0, 0.62) * _r, 0.0, Vector2(1.0, 0.3))
					_ci.draw_arc(Vector2.ZERO, (0.38 + i * 0.27) * _r, PI, TAU, 24, _t(g.lightened(i * 0.15)), maxf(1.5, 0.08 * _r), true)
					_ci.draw_set_transform(Vector2.ZERO)
				_line(Vector2(-0.95, 0.66), Vector2(0.95, 0.66), INK, 0.06)
				_stroke([Vector2(-0.12, 0.66), Vector2(-0.22, 0.8), Vector2(-0.14, 0.92)], INK, 0.04)
				_stroke([Vector2(0.14, 0.66), Vector2(0.28, 0.82)], INK, 0.04)
				_hammer(Vector2(0.15, -0.72), 1.0, PI, g)
			"hold":
				# búa giơ cao + 3 nấc tích lực
				_hammer(Vector2(-0.2, 0.72), 1.15, 0.0, g)
				for i in 3:
					var y := 0.45 - i * 0.38
					var col := g.lightened(i * 0.18)
					_stroke([Vector2(0.42, y + 0.12), Vector2(0.62, y - 0.06), Vector2(0.82, y + 0.12)], col, 0.1)
			"ult":
				# Thần Lôi: tia sét lớn sau búa
				_poly([Vector2(0.18, -0.95), Vector2(-0.38, 0.05), Vector2(0.0, 0.05), Vector2(-0.28, 0.95), Vector2(0.48, -0.18),
					Vector2(0.08, -0.18), Vector2(0.42, -0.95)], Color("#FFE25A"))
				_hammer(Vector2(-0.6, 0.7), 0.95, 0.75, g, 0.85)
				_spark(Vector2(0.65, 0.55), 0.16, Color(1, 1, 0.8))
				_spark(Vector2(-0.7, -0.55), 0.12, Color(1, 1, 0.8))
			"dash":
				_speed_lines(-0.35, [-0.4, 0.05, 0.5], g.lightened(0.2))
				_hammer(Vector2(-0.4, 0.1), 1.0, PI * 0.5, g)
