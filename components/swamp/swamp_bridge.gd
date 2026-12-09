@tool
class_name SwampBridge
extends StaticBody3D

## Cầu qua nước ở map Đầm lầy, dựng lúc `_ready` (không lưu vào scene) từ `a` → `b` (tọa độ cục bộ của cha, y = mặt cầu).
## Hai đầu nằm trên bờ: `land_a` / `land_b` m đầu cầu là đất (builder tính từ mép nước) – ở đó cầu tì lên thanh gối
## nằm ngang trên bùn + 2 cọc neo buộc dây; chỉ đoạn trên nước mới có cọc chống cắm xuống đáy.
## `kind` 0: các khúc gỗ tròn nằm dọc buộc dây, gác lên các cặp cọc chéo; 1: cầu ván trên hàng cọc, tay vịn dây thừng
## (chỉ để nhìn – không có tường vô hình, đi lệch thì rơi xuống nước).
## Va chạm: một hộp mặt cầu. Group "bullet_pass_through".

const BED_Y := -1.6

@export var a := Vector3.ZERO:
	set(v):
		a = v
		_rebuild()
@export var b := Vector3(0, 0, -10):
	set(v):
		b = v
		_rebuild()
@export_range(0, 1) var kind := 0:
	set(v):
		kind = v
		_rebuild()
@export var width := 3.6:
	set(v):
		width = v
		_rebuild()
@export var land_a := 1.8:
	set(v):
		land_a = v
		_rebuild()
@export var land_b := 1.8:
	set(v):
		land_b = v
		_rebuild()
## Độ cao mặt bùn ở 2 đầu (so với mặt cầu: âm = thấp hơn)
@export var ground_drop := 0.08


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("bullet_pass_through")
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("gen"):
			remove_child(c)
			c.free()
	var d := b - a
	d.y = 0.0
	var length := d.length()
	if length < 1.0:
		return
	var root := Node3D.new()
	root.set_meta("gen", true)
	add_child(root)
	root.position = (a + b) * 0.5
	root.basis = Basis.looking_at(d.normalized(), Vector3.UP)   # −Z cục bộ: từ a về b
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.3, length)
	cs.shape = bs
	cs.transform = root.transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0))
	add_child(cs)
	var deck_y := root.position.y
	var wood := _bark(Color(0.58, 0.44, 0.3))
	var dark := _bark(Color(0.36, 0.27, 0.2))
	var wet := _bark(Color(0.26, 0.22, 0.17))
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.68, 0.58, 0.4)
	rope.roughness = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	# z cục bộ: đầu a ở +length/2, đầu b ở −length/2
	var za := length * 0.5
	var zb := -length * 0.5
	var water_from := za - land_a   # đoạn trên nước: z từ water_to (gần b) tới water_from (gần a)
	var water_to := zb + land_b
	var bed := BED_Y - deck_y
	var ground := -ground_drop
	if kind == 0:
		var n := maxi(3, int(round(width / 0.56)))
		var step := width / n
		var log_r := step * 0.5
		for i in n:
			var r := log_r * rng.randf_range(0.95, 1.08)
			var lg := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = r * rng.randf_range(0.85, 1.0)
			cm.bottom_radius = r
			cm.height = length + rng.randf_range(-0.5, 0.4)
			cm.radial_segments = 9
			cm.rings = 1
			lg.mesh = cm
			lg.material_override = wood if i % 3 else dark
			lg.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			lg.position = Vector3(-width * 0.5 + (i + 0.5) * step, 0.03 - r, rng.randf_range(-0.25, 0.25))
			root.add_child(lg)
		# thanh gối nằm ngang trên bùn ở 2 đầu (cầu tì lên đó) + cọc neo buộc dây
		for zc in _land_ends(za - 0.6, zb + 0.6):
			_log_across(root, width + 0.9, 0.2, Vector3(0, -log_r * 2.0 - 0.12, zc), dark)
			for s in [-1, 1]:
				_stake(root, Vector3(s * (width * 0.5 + 0.25), ground, zc + rng.randf_range(-0.2, 0.2)), 1.15, 0.12, dark, rope, rng)
		# cặp cọc chéo đỡ dưới đoạn trên nước
		var span := water_from - water_to
		var cnt := maxi(1, int(span / 3.6))
		for k in cnt:
			var zc: float = water_to + (k + 0.5) * span / cnt
			for s in [-1, 1]:
				var top := Vector3(s * (width * 0.5 - 0.1), -log_r * 2.0, zc)
				var foot := Vector3(s * (width * 0.5 + 0.55), bed, zc + rng.randf_range(-0.15, 0.15))
				_pole(root, foot, top + Vector3(0, 0.45, 0), 0.1, wet)
			_log_across(root, width + 0.5, 0.13, Vector3(0, -log_r * 2.0 - 0.1, zc), dark)
		# dây buộc ngang mặt cầu
		var bands := maxi(2, int(length / 4.5))
		for k in bands:
			var zz := zb + (k + 0.5) * length / bands
			var band := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.04
			rc.bottom_radius = 0.04
			rc.height = width + 0.1
			rc.radial_segments = 6
			band.mesh = rc
			band.material_override = rope
			band.rotation.z = PI * 0.5
			band.position = Vector3(0, 0.05, zz)
			root.add_child(band)
	else:
		# ván mục ngang (gói ván – SwampPlankKit) trên 2 dầm dọc; chưa bake thì ván hộp cũ
		if not SwampPlankKit.deck(root, Vector3(width, 0.12, length), true, rng, true):
			var planks := int(length / 0.42)
			for k in planks:
				var zz := zb + (k + 0.5) * length / planks
				_box(root, Vector3(width + rng.randf_range(-0.12, 0.12), 0.1, 0.36), Vector3(rng.randf_range(-0.05, 0.05), -0.05, zz),
					wood if k % 4 else dark, rng.randf_range(-0.03, 0.03))
		for s in [-1, 1]:
			_box(root, Vector3(0.2, 0.24, length), Vector3(s * (width * 0.5 - 0.3), -0.22, 0), dark, 0.0)
		# hàng cọc: trên nước cắm xuống đáy, trên bờ cắm xuống bùn; tay vịn dây thừng nối đầu cọc
		var posts: Array[float] = []
		var span := water_from - water_to
		var cnt := maxi(2, int(span / 3.0) + 1)
		if land_a > 0.5:
			posts.append(za - 0.4)
		for k in cnt:
			posts.append(water_from - k * span / (cnt - 1))
		if land_b > 0.5:
			posts.append(zb + 0.4)
		for s in [-1, 1]:
			var tops: Array[Vector3] = []
			for zz in posts:
				var over_water: bool = zz < water_from - 0.2 and zz > water_to + 0.2
				var foot_y := bed if over_water else ground - 0.3
				var x: float = s * (width * 0.5 + 0.08)
				var h := 0.85 + rng.randf_range(-0.05, 0.08)
				_pole(root, Vector3(x, foot_y, zz), Vector3(x, h, zz), 0.1, wet if over_water else dark)
				tops.append(Vector3(x, h - 0.08, zz))
			for k in range(tops.size() - 1):
				_rope(root, tops[k], tops[k + 1], rope)
			# cọc neo ở 2 đầu, buộc dây vào đầu tay vịn
			for zc in _land_ends(za + 0.3, zb - 0.3):
				_stake(root, Vector3(s * (width * 0.5 + 0.35), ground, zc), 1.05, 0.13, dark, rope, rng)


## Vị trí z của các đầu cầu nằm trên bờ (đầu chìa ra nước – cầu tàu – thì bỏ)
func _land_ends(z_a: float, z_b: float) -> Array:
	var out := []
	if land_a > 0.5:
		out.append(z_a)
	if land_b > 0.5:
		out.append(z_b)
	return out


## Thanh gỗ tròn nằm ngang (theo trục x cục bộ)
func _log_across(parent: Node3D, len: float, r: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 1.08
	cm.height = len
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation.z = PI * 0.5
	mi.position = pos
	parent.add_child(mi)


## Cọc tròn từ `from` tới `to`
func _pole(parent: Node3D, from: Vector3, to: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var len := from.distance_to(to)
	cm.top_radius = r * 0.85
	cm.bottom_radius = r
	cm.height = len
	cm.radial_segments = 7
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	var up := (to - from).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	mi.basis = Basis(side, up, side.cross(up)).orthonormalized()
	mi.position = (from + to) * 0.5
	parent.add_child(mi)


## Cọc neo: cọc nghiêng nhẹ cắm xuống bùn + vòng dây quấn
func _stake(parent: Node3D, foot: Vector3, h: float, r: float, mat: Material, rope: Material, rng: RandomNumberGenerator) -> void:
	var tilt := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
	var top := foot + Vector3(0, h, 0) + tilt
	_pole(parent, foot - Vector3(0, 0.4, 0), top, r, mat)
	for k in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r * 0.9
		tm.outer_radius = r * 0.9 + 0.06
		tm.rings = 8
		tm.ring_segments = 4
		ring.mesh = tm
		ring.material_override = rope
		ring.position = foot.lerp(top, 0.7 + k * 0.1)
		parent.add_child(ring)


func _rope(parent: Node3D, p: Vector3, q: Vector3, mat: Material) -> void:
	# dây chùng nhẹ: 2 đoạn qua điểm giữa thấp hơn
	var mid := (p + q) * 0.5 - Vector3(0, 0.12, 0)
	for seg in [[p, mid], [mid, q]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var s0: Vector3 = seg[0]
		var s1: Vector3 = seg[1]
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = s0.distance_to(s1)
		cm.radial_segments = 5
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = mat
		var up := (s1 - s0).normalized()
		var side := up.cross(Vector3.UP)
		if side.length() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		mi.basis = Basis(side, up, side.cross(up)).orthonormalized()
		mi.position = (s0 + s1) * 0.5
		parent.add_child(mi)


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_y: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)


## Gỗ mục (texture ván – components/swamp/swamp_plank_kit.gd); chưa bake thì vỏ cây sơn tay như cũ
func _bark(tint: Color) -> StandardMaterial3D:
	if ResourceLoader.exists(SwampPlankKit.DIR + "planks_wood_tile.png"):
		return SwampPlankKit.wood_material(tint).duplicate() as StandardMaterial3D
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
	m.albedo_color = tint
	m.roughness = 0.95
	return m
