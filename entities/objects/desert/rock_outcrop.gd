@tool
class_name RockOutcrop
extends StaticBody3D

## Mõm đá / núi đá sa thạch nhiều tầng (dạng mesa sa mạc) có mặt trên phẳng đi được.
## - Gốc node = TÂM MẶT TRÊN (y = 0); khối đá kéo xuống `height` mét. Đặt gốc đúng độ cao mặt đất
##   muốn đứng (ví dụ mép khu vực) → phần thân tự kéo xuống đáy vực.
## - Dùng làm "mõm đá" trụ cầu (nhỏ, cao) hoặc ngọn núi trong scene thử (to).
## - Va chạm: ConvexPolygonShape3D bao toàn khối → mặt trên phẳng, sườn dốc không leo được.

## Kích thước mặt trên (X, Z) tính bằng mét.
@export var top_size := Vector2(6.0, 6.0):
	set(v):
		top_size = v
		_queue_rebuild()
## Chiều cao khối đá (m) tính từ mặt trên xuống đáy.
@export_range(1.0, 80.0, 0.5, "suffix:m") var height := 14.0:
	set(v):
		height = v
		_queue_rebuild()
## Đáy loe rộng hơn đỉnh bao nhiêu lần (1 = vách thẳng đứng).
@export_range(1.0, 2.5, 0.05) var base_flare := 1.35:
	set(v):
		base_flare = v
		_queue_rebuild()
## Số tầng đá (vân địa tầng).
@export_range(1, 12) var strata := 5:
	set(v):
		strata = v
		_queue_rebuild()
## Số cạnh đa giác của mỗi tầng.
@export_range(5, 16) var sides := 9:
	set(v):
		sides = v
		_queue_rebuild()
## Độ lởm chởm của viền đá.
@export_range(0.0, 0.35, 0.01) var roughness := 0.12:
	set(v):
		roughness = v
		_queue_rebuild()
## Rải đá nhỏ quanh mép mặt trên (trang trí, không va chạm).
@export var edge_rocks := true:
	set(v):
		edge_rocks = v
		_queue_rebuild()
## Mặt trên phủ cát (màu cát) thay vì màu đá.
@export var sandy_top := true:
	set(v):
		sandy_top = v
		_queue_rebuild()
@export var random_seed := 12:
	set(v):
		random_seed = v
		_queue_rebuild()

var _rebuild_queued := false
var _visual: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for n in [_visual, _shape]:
		if n and is_instance_valid(n):
			remove_child(n)
			n.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var st := LowPolyKit.begin()
	var hull := PackedVector3Array()

	# Mẫu góc + bán kính dùng chung cho mọi tầng (giữ dáng khối), mỗi tầng lệch thêm chút
	var base_angles := PackedFloat32Array()
	var base_k := PackedFloat32Array()
	for i in sides:
		base_angles.append(TAU * (float(i) + rng.randf_range(-0.25, 0.25)) / float(sides))
		base_k.append(1.0 + rng.randf_range(-roughness, roughness))

	var band_h := height / float(strata)
	var band_cols := [LowPolyKit.C_ROCK_MAIN, LowPolyKit.C_ROCK_MID, LowPolyKit.C_ROCK_HIGH.darkened(0.06), LowPolyKit.C_ROCK_MID.darkened(0.05)]
	var prev_bottom_scale := 0.0
	for b in strata:
		var y_top := -float(b) * band_h
		var y_bot := y_top - band_h
		var f_top := float(b) / float(strata)
		var f_bot := float(b + 1) / float(strata)
		# Tầng dưới rộng hơn tầng trên → lộ gờ đá; tầng trên cùng có mặt phẳng đúng top_size
		var s_top := 1.0 if b == 0 else maxf(lerpf(1.0, base_flare, f_top) * 1.0, prev_bottom_scale + 0.04)
		var s_bot := lerpf(1.0, base_flare, f_bot) * rng.randf_range(0.97, 1.0)
		prev_bottom_scale = s_bot
		var off := Vector2.ZERO if b == 0 else Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		var top_ring := PackedVector3Array()
		var bot_ring := PackedVector3Array()
		for i in sides:
			var a := base_angles[i]
			var k_top := base_k[i] if b == 0 else base_k[i] * (1.0 + rng.randf_range(-roughness, roughness) * 0.5)
			var k_bot := base_k[i] * (1.0 + rng.randf_range(-roughness, roughness) * 0.5)
			top_ring.append(Vector3(cos(a) * top_size.x * 0.5 * s_top * k_top + off.x, y_top, sin(a) * top_size.y * 0.5 * s_top * k_top + off.y))
			bot_ring.append(Vector3(cos(a) * top_size.x * 0.5 * s_bot * k_bot + off.x, y_bot, sin(a) * top_size.y * 0.5 * s_bot * k_bot + off.y))
		var side_col: Color = band_cols[b % band_cols.size()]
		if b == strata - 1:
			side_col = LowPolyKit.C_ROCK_DARK
		var top_col := LowPolyKit.C_SAND if (b == 0 and sandy_top) else LowPolyKit.C_ROCK_HIGH
		LowPolyKit.prism(st, top_ring, bot_ring, side_col, top_col)
		hull.append_array(top_ring)
		hull.append_array(bot_ring)

	# Đá nhỏ quanh mép mặt trên (đặt sát mép, không chắn lối giữa)
	if edge_rocks:
		var count := int(clampf((top_size.x + top_size.y) * 0.6, 3.0, 26.0))
		for i in count:
			var a := rng.randf() * TAU
			var k := rng.randf_range(0.88, 0.98)
			var p := Vector3(cos(a) * top_size.x * 0.5 * k, 0.1, sin(a) * top_size.y * 0.5 * k)
			var r := rng.randf_range(0.25, 0.6)
			LowPolyKit.rock(st, p, Vector3(r, r * 0.7, r * 0.9), rng, LowPolyKit.C_ROCK_MAIN, 0.25, 3, 6)

	_visual = MeshInstance3D.new()
	_visual.name = "_Mesh"
	_visual.mesh = LowPolyKit.commit(st)
	add_child(_visual)

	_shape = CollisionShape3D.new()
	_shape.name = "_Shape"
	var convex := ConvexPolygonShape3D.new()
	convex.points = hull
	_shape.shape = convex
	add_child(_shape)
