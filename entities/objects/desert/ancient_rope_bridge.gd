@tool
class_name AncientRopeBridge
extends Node3D

## Cầu treo gỗ cũ kỹ bắc qua vực (phong cách cầu treo sa mạc): ván gỗ bạc màu, có tấm mất / gãy /
## lủng lẳng, dây thừng võng, dây treo đứt; hai đầu là giá treo dây bằng gỗ nghiêng ngả, nứt,
## buộc tạm bằng dây – nhìn như sắp gãy.
##
## - Gốc node = mép mặt cầu ĐẦU A (giữa bề rộng, mặt ván ở y = 0). Cầu chạy theo trục +X tới
##   ĐẦU B tại (span_length, height_difference, 0) → đặt gốc lên mép mõm đá thấp, xoay Y cho trục +X
##   hướng về mõm đá bên kia. Dùng `get_end_point()` để biết vị trí đầu B.
## - Mọi thông số @export đổi trong Inspector là cầu dựng lại ngay (script @tool). Hình và va chạm
##   được sinh bằng code (không lưu vào .tscn), cùng `random_seed` → cùng hình.
## - Va chạm: mặt cầu là chuỗi hộp nối nhau theo đường võng (đi được liên tục, kể cả chỗ ván mất –
##   tấm mất chỉ là hình); tùy chọn tường vô hình 2 bên để Foxy không rơi khỏi cầu.

@export_group("Kích thước")
## Chiều dài cầu theo phương ngang (m) – khoảng cách giữa 2 mép mõm đá.
@export_range(4.0, 90.0, 0.5, "suffix:m") var span_length := 24.0:
	set(v):
		span_length = v
		_queue_rebuild()
## Đầu B cao hơn đầu A bao nhiêu mét (âm = thấp hơn). Dùng khi 2 mõm đá không cao bằng nhau.
@export_range(-30.0, 30.0, 0.25, "suffix:m") var height_difference := 0.0:
	set(v):
		height_difference = v
		_queue_rebuild()
## Bề rộng mặt ván (m). Hành lang nối nên ≥ 2,5 m.
@export_range(1.6, 6.0, 0.1, "suffix:m") var deck_width := 3.0:
	set(v):
		deck_width = v
		_queue_rebuild()
## Độ võng giữa cầu (m).
@export_range(0.0, 6.0, 0.05, "suffix:m") var sag := 1.2:
	set(v):
		sag = v
		_queue_rebuild()
## Sàn ván phẳng thò lên mặt mõm đá ở mỗi đầu (m) – cho Foxy bước lên cầu êm.
@export_range(0.0, 5.0, 0.1, "suffix:m") var landing_length := 1.6:
	set(v):
		landing_length = v
		_queue_rebuild()
## Cọc giá treo cắm sâu xuống mõm đá (m) – che mép đá.
@export_range(0.5, 6.0, 0.1, "suffix:m") var post_depth := 1.4:
	set(v):
		post_depth = v
		_queue_rebuild()

@export_group("Giá treo dây")
## Chiều cao giá treo tính từ mặt ván (m).
@export_range(1.5, 7.0, 0.1, "suffix:m") var tower_height := 3.2:
	set(v):
		tower_height = v
		_queue_rebuild()
## Độ cao tay vịn dây thừng ở giữa cầu so với mặt ván (m).
@export_range(0.5, 2.0, 0.05, "suffix:m") var handrail_height := 1.05:
	set(v):
		handrail_height = v
		_queue_rebuild()
## Độ nghiêng giá treo về phía lòng cầu (bị dây kéo) – càng lớn càng như sắp đổ.
@export_range(0.0, 18.0, 0.5, "suffix:°") var tower_lean := 7.0:
	set(v):
		tower_lean = v
		_queue_rebuild()

@export_group("Độ cũ kỹ")
## Xác suất mất 1 tấm ván (không bao giờ mất 2 tấm liền nhau, không mất ở 2 đầu cầu).
@export_range(0.0, 0.35, 0.01) var missing_plank_chance := 0.1:
	set(v):
		missing_plank_chance = v
		_queue_rebuild()
## Xác suất tấm ván bị gãy cụt 1 đầu.
@export_range(0.0, 0.5, 0.01) var broken_plank_chance := 0.14:
	set(v):
		broken_plank_chance = v
		_queue_rebuild()
## Xác suất 1 dây treo dọc bị đứt.
@export_range(0.0, 0.7, 0.01) var broken_rope_chance := 0.3:
	set(v):
		broken_rope_chance = v
		_queue_rebuild()
## Mức bạc màu của gỗ (0 = gỗ nâu mới, 1 = xám bạc).
@export_range(0.0, 1.0, 0.05) var weathering := 0.45:
	set(v):
		weathering = v
		_queue_rebuild()
@export var random_seed := 4110:
	set(v):
		random_seed = v
		_queue_rebuild()

@export_group("Va chạm")
## Tường vô hình 2 bên mép cầu (Foxy không rơi khỏi cầu).
@export var side_walls := true:
	set(v):
		side_walls = v
		_queue_rebuild()
@export_range(0.5, 4.0, 0.1, "suffix:m") var side_wall_height := 1.6:
	set(v):
		side_wall_height = v
		_queue_rebuild()
## Lớp va chạm của mặt cầu (mặc định lớp 1 – world).
@export_flags_3d_physics var deck_collision_layer := 1:
	set(v):
		deck_collision_layer = v
		_queue_rebuild()

const PLANK_PITCH := 0.62     # khoảng cách tâm 2 tấm ván dọc cầu (m)
const PLANK_LEN := 0.5        # bề ngang 1 tấm ván theo chiều dọc cầu (m)
const PLANK_THICK := 0.1
const DECK_THICK := 0.35      # bề dày hộp va chạm mặt cầu
const POST_INSET := 0.25      # giá treo lùi ra sau mép cầu
const SIDES: Array[float] = [-1.0, 1.0]
const ENDS: Array[float] = [-1.0, 1.0]

var _rebuild_queued := false
var _generated: Node3D
var _anchors := {}   # Vector2(end_sign, side) -> điểm buộc dây trên đỉnh cột


func _ready() -> void:
	# cầu là mặt đi: Foxy đứng trên / ở hai đầu cầu không coi là bị cầu che (camera không làm mờ cầu)
	add_to_group(&"xray_ignore")
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


## Vị trí (local) mép mặt cầu đầu B.
func get_end_point() -> Vector3:
	return Vector3(span_length, height_difference, 0.0)


## Điểm trên mặt ván tại tham số t ∈ [0, 1] (local).
func deck_point(t: float) -> Vector3:
	return Vector3(t * span_length, t * height_difference - sag * sin(PI * t), 0.0)


## Độ dốc lớn nhất của mặt cầu (độ) – nên < 40° để Foxy đi được (floor_max_angle 45°).
func max_slope_degrees() -> float:
	var worst := 0.0
	for i in 41:
		var t := float(i) / 40.0
		var dy := height_difference - sag * PI * cos(PI * t)
		worst = maxf(worst, absf(rad_to_deg(atan2(dy, span_length))))
	return worst


func _rebuild() -> void:
	_rebuild_queued = false
	var old := get_node_or_null("_Generated")
	if old != null:
		remove_child(old)
		old.free()
	if _generated and is_instance_valid(_generated):
		_generated.queue_free()
		remove_child(_generated)
	_generated = Node3D.new()
	_generated.name = "_Generated"
	add_child(_generated)   # không gán owner → không lưu vào scene

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed

	var st := LowPolyKit.begin()
	_anchors.clear()
	_build_tower(st, rng, Vector3.ZERO, -1.0)
	_build_tower(st, rng, get_end_point(), 1.0)
	_build_deck_visual(st, rng)
	_build_handrails(st, rng)

	var mi := MeshInstance3D.new()
	mi.name = "BridgeMesh"
	mi.mesh = LowPolyKit.commit(st)
	_generated.add_child(mi)

	_build_collision()

	if Engine.is_editor_hint() and max_slope_degrees() > 40.0:
		push_warning("%s: mặt cầu dốc %.0f° – Foxy có thể không đi lên được (giảm sag / height_difference hoặc tăng span_length)." % [name, max_slope_degrees()])


# ---------------------------------------------------------------------
# Hình học mặt cầu
# ---------------------------------------------------------------------

## Mẫu đường võng: trả về mảng [t] cách đều theo chiều dài cung.
func _arc_samples(pitch: float) -> PackedFloat32Array:
	var steps := 240
	var lengths := PackedFloat32Array([0.0])
	var prev := deck_point(0.0)
	for i in range(1, steps + 1):
		var p := deck_point(float(i) / float(steps))
		lengths.append(lengths[i - 1] + prev.distance_to(p))
		prev = p
	var total := lengths[steps]
	var count := maxi(2, int(round(total / pitch)))
	var out := PackedFloat32Array()
	var j := 0
	for k in count + 1:
		var target := total * float(k) / float(count)
		while j < steps - 1 and lengths[j + 1] < target:
			j += 1
		var seg := maxf(lengths[j + 1] - lengths[j], 0.0001)
		out.append((float(j) + (target - lengths[j]) / seg) / float(steps))
	return out


func _deck_frame(t: float) -> Basis:
	var dy := height_difference - sag * PI * cos(PI * t)
	var x := Vector3(span_length, dy, 0.0).normalized()
	var y := Vector3(-x.y, x.x, 0.0)
	return Basis(x, y, Vector3.BACK)


func _wood_color(rng: RandomNumberGenerator) -> Color:
	var base: Color = [LowPolyKit.C_WOOD, LowPolyKit.C_WOOD.darkened(0.08), LowPolyKit.C_WOOD_DARK.lightened(0.05)][rng.randi() % 3]
	return base.lerp(LowPolyKit.C_WOOD_GREY, clampf(weathering * rng.randf_range(0.5, 1.3), 0.0, 1.0))


func _build_deck_visual(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var half_w := deck_width * 0.5
	var ts := _arc_samples(PLANK_PITCH)
	var last_missing := -10

	# Tấm ván lát mặt cầu
	for i in ts.size():
		var t := ts[i]
		var p := deck_point(t)
		var fr := _deck_frame(t)
		var near_end := i < 2 or i > ts.size() - 3
		if not near_end and i - last_missing > 1 and rng.randf() < missing_plank_chance:
			last_missing = i
			# Tấm mất: đôi khi còn lủng lẳng treo 1 đầu dưới gầm cầu
			if rng.randf() < 0.55:
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				var hang_top := p + fr.z * side * half_w * 0.8 + fr.y * -0.12
				var hang_dir := (Vector3.DOWN + fr.z * -side * 0.45 + fr.x * rng.randf_range(-0.2, 0.2)).normalized()
				LowPolyKit.beam(st, hang_top, hang_top + hang_dir * deck_width * 0.55,
						Vector2(PLANK_THICK, PLANK_LEN), _wood_color(rng).darkened(0.1), _wood_color(rng), fr.x)
				LowPolyKit.cylinder(st, hang_top + Vector3.UP * 0.14, hang_top, 0.025, 0.025, 4, LowPolyKit.C_ROPE)
			continue

		var col := _wood_color(rng)
		var w := deck_width * rng.randf_range(0.9, 1.0)
		var offset := rng.randf_range(-0.06, 0.06)
		var broken := not near_end and rng.randf() < broken_plank_chance
		if broken:
			# Tấm gãy cụt 1 đầu + dằm gỗ
			var keep := rng.randf_range(0.5, 0.75)
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			offset = side * (deck_width - deck_width * keep) * 0.5
			w = deck_width * keep
			var tip_base := p + fr.z * (offset - side * w * 0.5) + fr.y * -0.05
			for s in 3:
				var off := fr.x * (float(s) - 1.0) * PLANK_LEN * 0.3
				LowPolyKit.spike(st, tip_base + off, tip_base + off - fr.z * side * rng.randf_range(0.15, 0.35), 0.06, 3, col.lightened(0.1))
		var yaw := deg_to_rad(rng.randf_range(-4.0, 4.0))
		var roll := deg_to_rad(rng.randf_range(-2.5, 2.5))
		var b := fr * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, roll)
		var center := p + fr.y * (-PLANK_THICK * 0.5 + rng.randf_range(-0.02, 0.01)) + fr.z * offset
		LowPolyKit.box(st, Transform3D(b, center), Vector3(PLANK_LEN * rng.randf_range(0.85, 1.0), PLANK_THICK, w), col.darkened(0.12), col)
		# Đinh / dây buộc 2 đầu tấm ván vào dầm
		if rng.randf() < 0.6:
			for sgn: float in SIDES:
				var knot: Vector3 = center + fr.z * (sgn * (deck_width * 0.5 - 0.28)) + fr.y * 0.06
				if absf(knot.z - center.z) < w * 0.5:
					LowPolyKit.box(st, Transform3D(b, knot), Vector3(0.08, 0.04, 0.08), LowPolyKit.C_WOOD_DARK.darkened(0.3), LowPolyKit.C_WOOD_DARK)

	# 2 dầm dọc dưới mặt ván + 2 dây chịu lực dọc mép
	var n := maxi(6, int(ceil(span_length / 1.2)))
	for sgn: float in SIDES:
		var stringer := PackedVector3Array()
		var edge := PackedVector3Array()
		for k in n + 1:
			var t := float(k) / float(n)
			var p := deck_point(t)
			var fr := _deck_frame(t)
			stringer.append(p + fr.y * -0.2 + fr.z * sgn * (half_w - 0.3))
			edge.append(p + fr.y * -0.08 + fr.z * sgn * (half_w + 0.05))
		for k in n:
			# 1 đoạn dầm bị gãy (khúc lệch xuống) để thêm vẻ cũ nát
			var drop := Vector3.DOWN * 0.08 if (k * 7 + int(sgn) + random_seed) % 9 == 0 else Vector3.ZERO
			LowPolyKit.beam(st, stringer[k], stringer[k + 1] + drop, Vector2(0.16, 0.18), LowPolyKit.C_WOOD_DARK, LowPolyKit.C_WOOD_DARK.lightened(0.05))
		LowPolyKit.rope(st, edge, 0.05, LowPolyKit.C_ROPE.darkened(0.08))

	# Sàn phẳng thò lên mõm đá ở 2 đầu
	for end in [0, 1]:
		if landing_length < 0.05:
			continue
		var start := Vector3(-landing_length, 0, 0) if end == 0 else get_end_point()
		var count := maxi(1, int(round(landing_length / PLANK_PITCH)))
		for k in count:
			var x := start.x + (float(k) + 0.5) * landing_length / float(count)
			var col := _wood_color(rng)
			var b := Basis(Vector3.UP, deg_to_rad(rng.randf_range(-5.0, 5.0)))
			LowPolyKit.box(st, Transform3D(b, Vector3(x, start.y - PLANK_THICK * 0.5, rng.randf_range(-0.05, 0.05))),
					Vector3(PLANK_LEN, PLANK_THICK, deck_width * rng.randf_range(0.88, 1.0)), col.darkened(0.12), col)
		for sgn: float in SIDES:
			LowPolyKit.beam(st, Vector3(start.x, start.y - 0.18, sgn * (half_w - 0.3)),
					Vector3(start.x + landing_length, start.y - 0.18, sgn * (half_w - 0.3)),
					Vector2(0.14, 0.16), LowPolyKit.C_WOOD_DARK, LowPolyKit.C_WOOD_DARK)


# ---------------------------------------------------------------------
# Dây tay vịn + dây treo dọc
# ---------------------------------------------------------------------

func _post_x(end_sign: float) -> float:
	return -POST_INSET if end_sign < 0.0 else span_length + POST_INSET


## Điểm buộc dây tay vịn trên đỉnh cột giá treo (ghi lại khi dựng giá treo).
func _rope_anchor(end_sign: float, sgn: float) -> Vector3:
	var key := Vector2(end_sign, sgn)
	if _anchors.has(key):
		return _anchors[key]
	var base := Vector3.ZERO if end_sign < 0.0 else get_end_point()
	return Vector3(_post_x(end_sign), base.y + tower_height - 0.35, sgn * (deck_width * 0.5 + 0.18))


## Độ cao dây tay vịn ở tham số t (dây đi từ đỉnh giá A tới đỉnh giá B, võng xuống tới tay vịn).
func _handrail_point(t: float, sgn: float) -> Vector3:
	var a := _rope_anchor(-1.0, sgn)
	var b := _rope_anchor(1.0, sgn)
	var mid_deck := deck_point(0.5).y
	var lerp_mid := (a.y + b.y) * 0.5
	var rsag := lerp_mid - (mid_deck + handrail_height)
	var p := a.lerp(b, t)
	p.y -= rsag * sin(PI * t)
	# Bám theo hình võng của mặt cầu ở 2 bên tay vịn (không xuyên qua mặt ván)
	var dp := deck_point(clampf((p.x) / span_length, 0.0, 1.0))
	p.y = maxf(p.y, dp.y + handrail_height * 0.75)
	return p


func _build_handrails(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var half_w := deck_width * 0.5
	var steps := maxi(12, int(ceil(span_length / 0.7)))
	for sgn: float in SIDES:
		var pts := PackedVector3Array()
		for k in steps + 1:
			pts.append(_handrail_point(float(k) / float(steps), sgn))
		LowPolyKit.rope(st, pts, 0.055, LowPolyKit.C_ROPE)
		# Mối nối dây thừng (vá tạm) ở 1–2 chỗ
		for _i in 1 + rng.randi() % 2:
			var kp := pts[rng.randi_range(steps / 4, steps * 3 / 4)]
			LowPolyKit.rock(st, kp, Vector3(0.11, 0.1, 0.11), rng, LowPolyKit.C_ROPE.darkened(0.12), 0.1, 3, 5, false)

		# Dây treo dọc nối tay vịn xuống mép ván
		var hangers := maxi(3, int(round(span_length / 1.25)))
		for h in range(1, hangers):
			var t := float(h) / float(hangers)
			var top := _handrail_point(t, sgn)
			var dp := deck_point(clampf(top.x / span_length, 0.0, 1.0))
			var bottom := Vector3(top.x, dp.y - 0.05, sgn * (half_w + 0.05))
			if rng.randf() < broken_rope_chance:
				# Dây đứt: đoạn trên lủng lẳng, đoạn dưới còn mẩu ngắn
				var dangle := (top.y - bottom.y) * rng.randf_range(0.25, 0.5)
				var swing := Vector3(rng.randf_range(-0.25, 0.25), 0, sgn * rng.randf_range(0.05, 0.2))
				LowPolyKit.rope(st, PackedVector3Array([top, top + Vector3.DOWN * dangle * 0.6 + swing * 0.5, top + Vector3.DOWN * dangle + swing]), 0.03, LowPolyKit.C_ROPE.darkened(0.05), 4)
				LowPolyKit.spike(st, top + Vector3.DOWN * dangle + swing, top + Vector3.DOWN * (dangle + 0.12) + swing * 1.1, 0.04, 3, LowPolyKit.C_ROPE.lightened(0.1))
				LowPolyKit.cylinder(st, bottom, bottom + Vector3.UP * 0.22, 0.03, 0.02, 4, LowPolyKit.C_ROPE.darkened(0.05))
			else:
				LowPolyKit.cylinder(st, top, bottom, 0.03, 0.03, 4, LowPolyKit.C_ROPE.darkened(0.05))


# ---------------------------------------------------------------------
# Giá treo dây nghiêng ngả, nứt – sắp gãy
# ---------------------------------------------------------------------

func _build_tower(st: SurfaceTool, rng: RandomNumberGenerator, base: Vector3, end_sign: float) -> void:
	var half_w := deck_width * 0.5
	var post_x := _post_x(end_sign)
	var lean := deg_to_rad(tower_lean)
	var cracked_side := -1.0 if rng.randf() < 0.5 else 1.0
	var tops := {}
	var post_len := tower_height + post_depth + 0.25

	for sgn: float in SIDES:
		var z: float = sgn * (half_w + 0.18)
		var extra := deg_to_rad(rng.randf_range(-2.5, 2.5))
		var side_tilt := deg_to_rad(rng.randf_range(-3.0, 3.0))
		var dir := Vector3(sin(lean + extra) * -end_sign, cos(lean + extra), sin(side_tilt)).normalized()
		# Cột đi qua điểm (post_x, mặt ván) rồi cắm sâu post_depth xuống đá theo hướng nghiêng
		var bottom := Vector3(post_x, base.y, z) - dir * post_depth
		var r0 := 0.2
		var r1 := 0.16
		var wood := LowPolyKit.C_WOOD_DARK.lerp(LowPolyKit.C_WOOD_GREY, weathering * 0.6)

		if sgn == cracked_side:
			# Cột nứt ngang: đoạn trên lệch & gập thêm, quấn dây buộc tạm, dằm gỗ tua ra
			var crack_len := post_depth + tower_height * rng.randf_range(0.35, 0.5)
			var crack := bottom + dir * crack_len
			LowPolyKit.cylinder(st, bottom, crack, r0, r0 * 0.95, 7, wood)
			var kink := deg_to_rad(rng.randf_range(6.0, 11.0))
			var dir2 := Vector3(sin(lean + extra + kink) * -end_sign, cos(lean + extra + kink), sin(side_tilt) * 1.5).normalized()
			var shift := Vector3(0, 0, sgn * 0.06) + Vector3(-end_sign * 0.05, 0, 0)
			var upper_start := crack + shift + dir2 * 0.04
			var top := upper_start + dir2 * (post_len - crack_len)
			LowPolyKit.cylinder(st, upper_start, top, r0 * 0.92, r1, 7, wood.lightened(0.04))
			for s in 6:
				var a := TAU * float(s) / 6.0 + rng.randf() * 0.4
				var off := Vector3(cos(a), 0, sin(a)) * r0 * 0.8
				var up := 1.0 if s % 2 == 0 else -1.0
				LowPolyKit.spike(st, crack + off + shift * 0.5, crack + off * 1.25 + dir * up * rng.randf_range(0.18, 0.32), 0.05, 3, wood.lightened(0.2))
			for w in 3:
				var c := crack + dir * (float(w) - 1.0) * 0.12 + shift * 0.5
				LowPolyKit.cylinder(st, c - dir * 0.04, c + dir * 0.04, r0 + 0.05, r0 + 0.05, 7, LowPolyKit.C_ROPE.darkened(0.1))
			tops[sgn] = top
		else:
			var top := bottom + dir * post_len
			LowPolyKit.cylinder(st, bottom, top, r0, r1, 7, wood)
			tops[sgn] = top
		# Đầu cột: bó dây + đầu gỗ toe
		var tp: Vector3 = tops[sgn]
		_anchors[Vector2(end_sign, sgn)] = tp + Vector3.DOWN * 0.35
		LowPolyKit.rock(st, tp + Vector3.DOWN * 0.35, Vector3(0.24, 0.13, 0.24), rng, LowPolyKit.C_ROPE, 0.08, 3, 6, false)
		LowPolyKit.spike(st, tp, tp + Vector3(rng.randf_range(-0.05, 0.05), 0.16, rng.randf_range(-0.05, 0.05)), r1, 5, wood.lightened(0.12))
		# Cọc chân & đá chèn chân cột
		for k in 3:
			var a := TAU * float(k) / 3.0 + rng.randf()
			LowPolyKit.rock(st, Vector3(post_x, base.y + 0.05, z) + Vector3(cos(a), 0, sin(a)) * 0.38,
					Vector3(0.22, 0.16, 0.2), rng, LowPolyKit.C_ROCK_MID, 0.25, 3, 6)

	# Xà ngang: 1 đầu tuột đinh tụt xuống, hoặc nứt gãy võng giữa
	var top_l: Vector3 = tops[-1.0]
	var top_r: Vector3 = tops[1.0]
	var beam_y := -0.18
	var beam_col := LowPolyKit.C_WOOD.lerp(LowPolyKit.C_WOOD_GREY, weathering * 0.7)
	var p_l := top_l + Vector3(0, beam_y, 0) + Vector3(0, 0, -0.25)
	var p_r := top_r + Vector3(0, beam_y, 0) + Vector3(0, 0, 0.25)
	if rng.randf() < 0.5:
		var slip := Vector3.DOWN * rng.randf_range(0.35, 0.55)
		if rng.randf() < 0.5:
			p_l += slip
		else:
			p_r += slip
		LowPolyKit.beam(st, p_l, p_r, Vector2(0.2, 0.22), beam_col.darkened(0.1), beam_col)
	else:
		var mid := (p_l + p_r) * 0.5 + Vector3.DOWN * rng.randf_range(0.22, 0.35)
		LowPolyKit.beam(st, p_l, mid + Vector3(0, 0, -0.03), Vector2(0.2, 0.22), beam_col.darkened(0.1), beam_col)
		LowPolyKit.beam(st, mid + Vector3(0, 0.04, 0.03), p_r, Vector2(0.2, 0.22), beam_col.darkened(0.1), beam_col, Vector3.UP, 0.15)
		for s in 4:
			var d := Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.2, 0.15), rng.randf_range(-0.2, 0.2))
			LowPolyKit.spike(st, mid, mid + d + Vector3(0, -0.05, 0), 0.05, 3, beam_col.lightened(0.15))
	# Dây buộc xà vào cột
	for p: Vector3 in [p_l, p_r]:
		LowPolyKit.rock(st, p, Vector3(0.18, 0.18, 0.16), rng, LowPolyKit.C_ROPE.darkened(0.08), 0.1, 3, 5, false)

	# Thanh giằng chéo: 1 thanh còn, 1 thanh gãy treo lơ lửng
	var brace_side := -1.0 if rng.randf() < 0.5 else 1.0
	for sgn: float in SIDES:
		var top: Vector3 = tops[sgn]
		var foot: Vector3 = Vector3(post_x - end_sign * 1.1, base.y + 0.05, sgn * (half_w + 0.25))
		var upper: Vector3 = Vector3(post_x, base.y, sgn * (half_w + 0.18)).lerp(top, 0.62)
		if sgn == brace_side:
			LowPolyKit.beam(st, foot, upper, Vector2(0.12, 0.12), LowPolyKit.C_WOOD_DARK, LowPolyKit.C_WOOD_DARK.lightened(0.05))
		else:
			# Còn treo 1 đầu ở cột, đầu kia chĩa xuống
			var hang := upper + Vector3(-end_sign * 0.25, -1.05, sgn * 0.15)
			LowPolyKit.beam(st, upper, hang, Vector2(0.12, 0.12), LowPolyKit.C_WOOD_DARK, LowPolyKit.C_WOOD_DARK.lightened(0.05))
			LowPolyKit.spike(st, hang, hang + (hang - upper).normalized() * 0.18, 0.07, 3, LowPolyKit.C_WOOD.lightened(0.1))
			# Mẩu gãy còn cắm dưới chân
			LowPolyKit.beam(st, foot, foot.lerp(upper, 0.22), Vector2(0.12, 0.12), LowPolyKit.C_WOOD_DARK, LowPolyKit.C_WOOD_DARK)

	# Dây néo phía sau: 1 dây căng, 1 dây chùng
	var slack_side := -1.0 if rng.randf() < 0.5 else 1.0
	for sgn: float in SIDES:
		var top: Vector3 = tops[sgn] + Vector3.DOWN * 0.3
		var stake: Vector3 = Vector3(post_x - end_sign * 2.4, base.y, sgn * (half_w + 0.75))
		LowPolyKit.cylinder(st, stake + Vector3.DOWN * 0.3, stake + Vector3(-end_sign * 0.1, 0.45, 0), 0.08, 0.06, 5, LowPolyKit.C_WOOD_DARK)
		var sag_amount := 0.65 if sgn == slack_side else 0.06
		LowPolyKit.rope(st, LowPolyKit.sag_points(top, stake + Vector3.UP * 0.35, sag_amount, 8), 0.035, LowPolyKit.C_ROPE.darkened(0.04), 4)

	# Biển gỗ nứt treo lệch trên xà
	var sign_center := (p_l + p_r) * 0.5 + Vector3.DOWN * 0.55 + Vector3(-end_sign * 0.06, 0, 0)
	var sb := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(rng.randf_range(10.0, 22.0)))
	LowPolyKit.box(st, Transform3D(sb, sign_center), Vector3(1.0, 0.34, 0.05), beam_col.darkened(0.15), beam_col)
	LowPolyKit.cylinder(st, sign_center + Vector3(0, 0.12, -0.38), (p_l + p_r) * 0.5 + Vector3(0, -0.05, -0.3), 0.02, 0.02, 3, LowPolyKit.C_ROPE)


# ---------------------------------------------------------------------
# Va chạm
# ---------------------------------------------------------------------

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "DeckBody"
	body.collision_layer = deck_collision_layer
	body.collision_mask = 0
	_generated.add_child(body)

	var n := maxi(8, int(ceil(span_length / 0.8)))
	for k in n:
		var a := deck_point(float(k) / float(n))
		var b := deck_point(float(k + 1) / float(n))
		var d := b - a
		var length := d.length()
		var x := d / length
		var y := Vector3(-x.y, x.x, 0.0)
		var basis := Basis(x, y, Vector3.BACK)
		var mid := (a + b) * 0.5
		_add_box(body, Transform3D(basis, mid - y * DECK_THICK * 0.5), Vector3(length + 0.1, DECK_THICK, deck_width))
		if side_walls:
			for sgn: float in SIDES:
				_add_box(body, Transform3D(basis, mid + y * side_wall_height * 0.5 + Vector3(0, 0, sgn * (deck_width * 0.5 + 0.1))),
						Vector3(length + 0.1, side_wall_height, 0.2))

	if landing_length > 0.05:
		_add_box(body, Transform3D(Basis(), Vector3(-landing_length * 0.5, -DECK_THICK * 0.5, 0)), Vector3(landing_length, DECK_THICK, deck_width))
		var e := get_end_point()
		_add_box(body, Transform3D(Basis(), e + Vector3(landing_length * 0.5, -DECK_THICK * 0.5, 0)), Vector3(landing_length, DECK_THICK, deck_width))

	# Cột giá treo chắn (để không đi xuyên qua cột)
	for end_sign: float in ENDS:
		var base := Vector3.ZERO if end_sign < 0.0 else get_end_point()
		for sgn: float in SIDES:
			_add_box(body, Transform3D(Basis(), Vector3(_post_x(end_sign), base.y + tower_height * 0.5, sgn * (deck_width * 0.5 + 0.18))),
					Vector3(0.4, tower_height, 0.4))


func _add_box(body: StaticBody3D, xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.transform = xf
	body.add_child(cs)
