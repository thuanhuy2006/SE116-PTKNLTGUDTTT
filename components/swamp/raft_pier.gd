@tool
class_name RaftPier
extends StaticBody3D

## Bến gỗ nơi bè trận mở màn cập vào Bến Cổ ①: gốc node = đầu bến trên bờ (mặt ván cao ngang mặt bãi A), bến chạy
## ra nước theo +z: cầu ván trên hàng cọc `upper_len` m → cầu dốc có nẹp chống trượt `gang_len` m hạ `drop` m →
## sàn cập bè `landing_len` × `landing_w` m sát mặt nước (bè cập vào mép +z của sàn – `landing_edge()`), có 2 cọc buộc
## dây + đèn lồng. Cọc chống cắm xuống đáy bùn; tay vịn dây thừng 2 bên cầu (chỉ để nhìn). Va chạm: 3 hộp mặt ván
## (hộp cầu dốc nghiêng theo dốc). Dựng lúc `_ready` (không lưu vào scene). Group "bullet_pass_through".

const BED_Y := -1.6

@export var width := 3.6:
	set(v):
		width = v
		_rebuild()
@export var upper_len := 9.0:
	set(v):
		upper_len = v
		_rebuild()
@export var gang_len := 5.0:
	set(v):
		gang_len = v
		_rebuild()
@export var drop := 1.9:
	set(v):
		drop = v
		_rebuild()
@export var landing_len := 3.0:
	set(v):
		landing_len = v
		_rebuild()
@export var landing_w := 5.2:
	set(v):
		landing_w = v
		_rebuild()
## Độ dài đoạn đầu bến nằm trên đất (không có cọc chống, có thanh gối trên bùn)
@export var on_land := 3.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("bullet_pass_through")
	_rebuild()


## Mép ngoài sàn cập bè (z cục bộ) – bè cập sát mép này
func landing_edge() -> float:
	return upper_len + gang_len + landing_len


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("gen"):
			remove_child(c)
			c.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	var dark := _wood(Color(0.34, 0.26, 0.18))
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.66, 0.56, 0.38)
	rope.roughness = 1.0
	var root := Node3D.new()
	_gen(root)
	add_child(root)
	var z1 := upper_len
	var z2 := upper_len + gang_len
	var z3 := z2 + landing_len
	var low := -drop
	# --- mặt ván
	_deck(root, Vector3(width, 0.3, upper_len), Vector3(0, 0, upper_len * 0.5), 0.0, false, rng)
	var slope := atan2(drop, gang_len)
	var glen := sqrt(gang_len * gang_len + drop * drop)
	var gmid := Vector3(0, low * 0.5, (z1 + z2) * 0.5)
	_deck(root, Vector3(width, 0.3, glen), gmid, slope, false, rng)
	_deck(root, Vector3(landing_w, 0.3, landing_len), Vector3(0, low, (z2 + z3) * 0.5), 0.0, true, rng)
	# nẹp chống trượt trên cầu dốc
	var gb := Basis(Vector3.RIGHT, slope)
	var k := 0.4
	while k < glen - 0.2:
		var at := gmid + gb * Vector3(0, 0.02, -glen * 0.5 + k)
		_box(root, Vector3(width - 0.2, 0.06, 0.09), Transform3D(gb, at), dark)
		k += 0.5
	# dầm ngang dưới mặt ván
	var zz := 0.4
	while zz < upper_len:
		_box(root, Vector3(width + 0.3, 0.2, 0.22), Transform3D(Basis.IDENTITY, Vector3(0, -0.3, zz)), dark)
		zz += 2.2
	for z in [z2 + 0.25, z3 - 0.25]:
		_box(root, Vector3(landing_w + 0.3, 0.2, 0.22), Transform3D(Basis.IDENTITY, Vector3(0, low - 0.3, z)), dark)
	# thanh gối trên bùn ở đầu bờ
	_box(root, Vector3(width + 0.8, 0.28, 0.4), Transform3D(Basis.IDENTITY, Vector3(0, -0.32, 0.25)), dark)
	# --- cọc chống xuống đáy bùn (đoạn trên nước) + cọc tay vịn
	var rail_pts: Array = [[], []]   # [bên trái, bên phải] – đỉnh cọc tay vịn
	var z := on_land
	while z <= z1 + 0.01:
		for s in [-1.0, 1.0]:
			_post(root, Vector3(s * (width * 0.5 - 0.15), -0.15, z), 0.0, rng)
		z += 2.4
	for s in [0, 1]:
		var sx := -1.0 if s == 0 else 1.0
		var zr := 0.3
		while zr <= z2 + 0.01:
			var yb := 0.0 if zr <= z1 else lerpf(0.0, low, (zr - z1) / gang_len)
			var top := Vector3(sx * (width * 0.5 + 0.08), yb + 1.0, zr)
			_post_up(root, top, 1.15, rng)
			(rail_pts[s] as Array).append(top)
			zr += 2.2 if zr < z1 else gang_len * 0.5
		for i in range((rail_pts[s] as Array).size() - 1):
			var a: Vector3 = rail_pts[s][i] + Vector3(0, -0.05, 0)
			var b: Vector3 = rail_pts[s][i + 1] + Vector3(0, -0.05, 0)
			_rope(root, a, b, rope)
	for sx in [-1.0, 1.0]:
		for zc in [z2 + 0.3, z3 - 0.3]:
			_post(root, Vector3(sx * (landing_w * 0.5 - 0.2), low - 0.15, zc), 0.0, rng)
	# --- cọc buộc bè (nhô lên khỏi sàn) + dây quấn, đèn lồng
	for sx in [-1.0, 1.0]:
		var bp := Vector3(sx * (landing_w * 0.5 - 0.35), low + 0.55, z3 - 0.4)
		_post_up(root, bp, 0.7, rng)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.16
		tm.outer_radius = 0.24
		ring.mesh = tm
		ring.material_override = rope
		ring.position = bp + Vector3(0, -0.2, 0)
		root.add_child(ring)
	# cột đèn: 1 ở sàn cập bè, 1 ở đầu bến trên bờ
	for base in [Vector3(-(landing_w * 0.5 - 0.3), low, z2 + 0.35), Vector3(-(width * 0.5 + 0.3), 0.0, 0.5)]:
		_post_up(root, base + Vector3(0, 1.75, 0), 1.75 + 0.2, rng)
		_box(root, Vector3(0.5, 0.08, 0.08), Transform3D(Basis.IDENTITY, base + Vector3(0.22, 1.7, 0)), dark)
		_lantern(root, base + Vector3(0.42, 1.45, 0))
	# --- va chạm
	_shape(Vector3(width, 0.3, upper_len), Transform3D(Basis.IDENTITY, Vector3(0, -0.15, upper_len * 0.5)))
	_shape(Vector3(width, 0.3, glen), Transform3D(gb, gmid + gb * Vector3(0, -0.15, 0)))
	_shape(Vector3(landing_w, 0.3, landing_len), Transform3D(Basis.IDENTITY, Vector3(0, low - 0.15, (z2 + z3) * 0.5)))


func _gen(n: Node) -> void:
	n.set_meta("gen", true)


func _wood(tint: Color) -> Material:
	if ResourceLoader.exists(SwampPlankKit.DIR + "planks_wood_tile.png"):
		return SwampPlankKit.wood_material(tint)
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	return m


## Mặt ván (gốc mặt ván ở giữa) – ván thật từ SwampPlankKit, chưa bake thì hộp gỗ
func _deck(root: Node3D, size: Vector3, center: Vector3, pitch: float, along_x: bool, rng: RandomNumberGenerator) -> void:
	var h := Node3D.new()
	h.position = center
	h.basis = Basis(Vector3.RIGHT, pitch)
	root.add_child(h)
	if not SwampPlankKit.deck(h, size, along_x, rng):
		_box(h, size, Transform3D(Basis.IDENTITY, Vector3(0, -size.y * 0.5, 0)), _wood(Color(0.5, 0.38, 0.26)))


func _box(parent: Node3D, sz: Vector3, xf: Transform3D, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)


func _shape(sz: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	_gen(cs)
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.transform = xf
	add_child(cs)


## Cọc chống: đầu cọc ở `top`, cắm xuống tới đáy bùn
func _post(root: Node3D, top: Vector3, _unused: float, rng: RandomNumberGenerator) -> void:
	var h := top.y + global_position.y - BED_Y + 0.6
	if Engine.is_editor_hint() and not is_inside_tree():
		return
	if SwampPlankKit.material():
		SwampPlankKit.post(root, top, h, 0.17, rng, Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)))
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.18
		cm.height = h
		mi.mesh = cm
		mi.material_override = _wood(Color(0.3, 0.24, 0.17))
		mi.position = top + Vector3(0, -h * 0.5, 0)
		root.add_child(mi)


## Cọc nhô lên (tay vịn, cọc buộc): đầu cọc ở `top`, cao `h`
func _post_up(root: Node3D, top: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	if SwampPlankKit.material():
		SwampPlankKit.post(root, top, h, 0.09, rng)
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.09
		cm.height = h
		mi.mesh = cm
		mi.material_override = _wood(Color(0.3, 0.24, 0.17))
		mi.position = top + Vector3(0, -h * 0.5, 0)
		root.add_child(mi)


func _rope(root: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	# dây võng nhẹ: 3 đoạn
	var mid := (a + b) * 0.5 + Vector3(0, -0.12, 0)
	for seg in [[a, mid], [mid, b]]:
		var p0: Vector3 = seg[0]
		var p1: Vector3 = seg[1]
		var d := p1 - p0
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.025
		cm.bottom_radius = 0.025
		cm.height = d.length()
		cm.radial_segments = 5
		mi.mesh = cm
		mi.material_override = mat
		var up := d.normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		mi.basis = Basis(side, up, side.cross(up)).orthonormalized()
		mi.position = (p0 + p1) * 0.5
		root.add_child(mi)


func _lantern(root: Node3D, at: Vector3) -> void:
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(1.0, 0.8, 0.45)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.72, 0.36)
	lm.emission_energy_multiplier = 2.2
	_box(root, Vector3(0.24, 0.3, 0.24), Transform3D(Basis.IDENTITY, at), lm)
	_box(root, Vector3(0.32, 0.06, 0.32), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.18, 0)), _wood(Color(0.25, 0.2, 0.14)))
	if Engine.is_editor_hint():
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.42)
	l.light_energy = 0.9
	l.omni_range = 5.0
	l.position = at
	root.add_child(l)
