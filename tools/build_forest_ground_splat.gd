extends SceneTree

## Tạo bản đồ trộn nền đất (splat map) cho forest_main từ bố cục thật của map (đọc forest_main.tscn):
##   R = đất lộ   : (đất mòn) giữa các bãi trống (xa cây và vách) – chỗ đánh nhau nhiều, cỏ mòn; quanh chân cầu thang
##   G = lá khô   : từng đám sát hàng cây / dưới tán, nhạt dần ra giữa bãi
##   B = rêu đậm  : dải chân vách đá, bờ sông / suối
## Ghi ra assets/textures/forest_main_splat.png (1 px = 1 m) và cập nhật `splat_rect` trong
## assets/materials/forest_terrain_material.tres. Chạy lại khi đổi bố cục cây / địa hình:
##   godot --headless --path . --script res://tools/build_forest_ground_splat.gd
## rồi chạy tools/build_forest_ground_library.gd nếu chưa có forest_ground_library.

const LEVEL := "res://levels/forest/forest_main.tscn"
const OUT := "res://assets/textures/forest_main_splat.png"
const MAT := "res://assets/materials/forest_terrain_material.tres"
const PX := 1.0          # mét / pixel
const MARGIN := 8.0

## Khoảng cách (m) tới cây: lá khô dày trong LEAF_NEAR, hết ở LEAF_FAR
const LEAF_NEAR := 1.5
const LEAF_FAR := 7.0
## Khoảng cách tới cây / vách: bắt đầu lộ đất từ DIRT_START, đậm nhất ở DIRT_FULL
const DIRT_START := 6.0
const DIRT_FULL := 12.0
## Rêu dọc chân vách
const MOSS_FAR := 2.5
## Rêu dọc bờ nước (m tính từ mép nước)
const WATER_MOSS := 3.0


var _done := false
var _noise := FastNoiseLite.new()


## Chạy trong _process (khi đó autoload như DayNight đã sẵn sàng – script trong scene mới biên dịch được)
func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	_build()
	quit()
	return false


func _build() -> void:
	_noise.seed = 31
	_noise.frequency = 0.09
	_noise.fractal_octaves = 2
	var scene: Node = (load(LEVEL) as PackedScene).instantiate()
	var trees: Array[Vector2] = []
	var walls: Array[Vector2] = []
	var stairs: Array[Vector2] = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for g: GridMap in scene.find_children("*", "GridMap", true, false):
		var xf := _global_xf(g)
		var lib := g.mesh_library
		for c in g.get_used_cells():
			var name := lib.get_item_name(g.get_cell_item(c))
			var p3 := xf * g.map_to_local(c)
			var p := Vector2(p3.x, p3.z)
			lo = lo.min(p)
			hi = hi.max(p)
			if name.begins_with("wall"):
				walls.append(p)
			elif name.begins_with("stair"):
				stairs.append(p)
	# Mặt nước (sông, hồ, đoạn phẳng trên mép thác): bờ nước phủ rêu
	var water_rects: Array[Rect2] = []
	var wnode := scene.get_node_or_null("Water")
	if wnode:
		for n in wnode.get_children():
			if not n is Node3D:
				continue
			var p3 := _global_xf(n).origin
			if n.get("lip_length") != null:
				var hw: float = float(n.get("width")) / 2.0
				water_rects.append(Rect2(p3.x - hw, p3.z - float(n.get("lip_length")), hw * 2.0, float(n.get("lip_length"))))
			elif n.get("length") != null:
				var hw: float = float(n.get("width")) / 2.0
				water_rects.append(Rect2(p3.x - hw, p3.z, hw * 2.0, float(n.get("length"))))
	var forest := scene.get_node_or_null("Forest")
	if forest:
		for t in forest.get_children():
			if t is Node3D:
				var p3 := _global_xf(t).origin
				trees.append(Vector2(p3.x, p3.z))
	scene.free()
	lo -= Vector2(MARGIN, MARGIN)
	hi += Vector2(MARGIN, MARGIN)
	var w := int(ceil((hi.x - lo.x) / PX))
	var h := int(ceil((hi.y - lo.y) / PX))
	print("splat %dx%d, cây %d, vách %d, cầu thang %d" % [w, h, trees.size(), walls.size(), stairs.size()])

	var d_tree := _distance(w, h, lo, trees, 1.0)
	var d_wall := _distance(w, h, lo, walls, 1.0)
	var d_stair := _distance(w, h, lo, stairs, 1.0)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var i := y * w + x
			var dt: float = d_tree[i]
			var dw: float = d_wall[i]
			var open := minf(dt, dw)
			var dirt := smoothstep(DIRT_START, DIRT_FULL, open) * 0.62
			dirt = maxf(dirt, 1.0 - smoothstep(1.0, 4.0, d_stair[i]))
			# Lá khô thành từng đám (nhiễu tần số thấp) chứ không thành dải đều dọc hàng cây
			var clump := smoothstep(0.35, 0.7, _noise.get_noise_2d(x, y) * 0.5 + 0.5)
			var leaves := (1.0 - smoothstep(LEAF_NEAR, LEAF_FAR, dt)) * clump
			var moss := (1.0 - smoothstep(0.5, MOSS_FAR, dw)) * 0.9
			var wp := Vector2(lo.x + (x + 0.5) * PX, lo.y + (y + 0.5) * PX)
			for r: Rect2 in water_rects:
				var dx := maxf(maxf(r.position.x - wp.x, wp.x - r.end.x), 0.0)
				var dz := maxf(maxf(r.position.y - wp.y, wp.y - r.end.y), 0.0)
				moss = maxf(moss, 1.0 - smoothstep(0.5, WATER_MOSS, Vector2(dx, dz).length()))
			img.set_pixel(x, y, Color(dirt, leaves, moss))
	img.save_png(OUT)
	var mat: ShaderMaterial = load(MAT)
	mat.set_shader_parameter("splat_rect", Vector4(lo.x, lo.y, w * PX, h * PX))
	# Gắn texture splat (lần chạy đầu tiên file PNG chưa được import – mở editor / chạy --import rồi chạy lại)
	if ResourceLoader.exists(OUT):
		mat.set_shader_parameter("splat_tex", load(OUT))
	ResourceSaver.save(mat, MAT)
	print("Đã ghi %s, splat_rect = %s" % [OUT, Vector4(lo.x, lo.y, w * PX, h * PX)])


func _global_xf(n: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur := n
	while cur:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Trường khoảng cách (mét) từ mỗi pixel tới điểm gần nhất (chamfer 2 lượt, 8 hướng)
func _distance(w: int, h: int, lo: Vector2, pts: Array[Vector2], radius: float) -> PackedFloat32Array:
	var big := 1e6
	var d := PackedFloat32Array()
	d.resize(w * h)
	d.fill(big)
	var r := int(ceil(radius / PX))
	for p in pts:
		var cx := int((p.x - lo.x) / PX)
		var cy := int((p.y - lo.y) / PX)
		for yy in range(cy - r, cy + r + 1):
			for xx in range(cx - r, cx + r + 1):
				if xx >= 0 and yy >= 0 and xx < w and yy < h:
					d[yy * w + xx] = 0.0
	var s := PX
	var dg := PX * 1.4142
	for y in h:
		for x in w:
			var i := y * w + x
			var v := d[i]
			if x > 0: v = minf(v, d[i - 1] + s)
			if y > 0:
				v = minf(v, d[i - w] + s)
				if x > 0: v = minf(v, d[i - w - 1] + dg)
				if x < w - 1: v = minf(v, d[i - w + 1] + dg)
			d[i] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := d[i]
			if x < w - 1: v = minf(v, d[i + 1] + s)
			if y < h - 1:
				v = minf(v, d[i + w] + s)
				if x < w - 1: v = minf(v, d[i + w + 1] + dg)
				if x > 0: v = minf(v, d[i + w - 1] + dg)
			d[i] = v
	return d
