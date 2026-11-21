@tool
class_name LilyStep
extends Node3D

## Bậc hoa súng (khu ẩn H2 – Súng): nụ hoa khép ló chóp trên mặt nước (không có lá).
## Nguồn `source` bật (ví dụ mắt công tắc WeaponObstacle EYE_SWITCH) → nụ trồi lên trên cuống tới đúng độ cao
## của node (mặt đứng = đế nhụy giữa hoa), rồi nở xòe các lớp cánh → thành một bậc đứng được. Đã nở thì giữ mãi.
## Gốc node ở MẶT ĐỨNG khi đã nở; `water_y` là độ cao mặt nước (thế giới). Hình dựng bằng code lúc `_ready`
## (không lưu vào scene) – sửa thông số thì hình đổi ngay trong editor.

@export var source: NodePath
## Độ cao mặt nước (y thế giới) – nụ khép ló chóp lên khỏi mặt nước
@export var water_y := 0.4:
	set(v):
		water_y = v
		_rebuild()
@export var petal_color := Color(0.93, 0.45, 0.6):
	set(v):
		petal_color = v
		_rebuild()
## Bán kính mặt đứng (va chạm) khi nở
@export var platform_radius := 1.05
@export var rise_time := 0.9
@export var bloom_time := 0.8
## Xem trước trong editor: 0 = nụ khép trên mặt nước, 1 = đã trồi lên và nở
@export_range(0.0, 1.0) var preview := 1.0:
	set(v):
		preview = v
		if Engine.is_editor_hint() and _built:
			_apply(clampf(v * 2.0, 0.0, 1.0), clampf(v * 2.0 - 1.0, 0.0, 1.0))

## Các lớp cánh: [số cánh, dài (m), rộng (m), bán kính gốc (m), góc khép (độ), góc nở (độ), lệch xoay]
const ROWS := [
	[12, 1.0, 0.62, 0.3, 16.0, 72.0, 0.0],
	[12, 0.86, 0.56, 0.25, 10.0, 52.0, 0.5],
	[10, 0.64, 0.46, 0.2, 5.0, 32.0, 0.25],
]
const BUD_SINK := 0.25   # nụ khép: đế nhụy nằm dưới mặt nước chừng này (chỉ ló chóp nụ)

var is_up := false
var _built := false
var _src: Node
var _body: AnimatableBody3D
var _flower: Node3D
var _stem: MeshInstance3D
var _shape: CollisionShape3D
var _petals: Array = []   # [node, góc khép, góc nở]
var _rise := 0.0
var _bloom := 0.0
var _top_y := 0.0


func _ready() -> void:
	_top_y = global_position.y if is_inside_tree() else position.y
	_build()
	_src = get_node_or_null(source) if not source.is_empty() else null
	if Engine.is_editor_hint():
		_apply(clampf(preview * 2.0, 0.0, 1.0), clampf(preview * 2.0 - 1.0, 0.0, 1.0))
	else:
		_apply(0.0, 0.0)


func _rebuild() -> void:
	if _built and is_inside_tree():
		_build()
		_apply(_rise, _bloom)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or is_up:
		return
	if _src == null or not bool(_src.get("is_on")):
		return
	if _rise < 1.0:
		_rise = minf(1.0, _rise + delta / rise_time)
	else:
		_bloom = minf(1.0, _bloom + delta / bloom_time)
		if _bloom >= 1.0:
			is_up = true
	_apply(_rise, _bloom)


## rise: 0 nụ trên mặt nước → 1 ở độ cao bậc; bloom: 0 khép → 1 nở
func _apply(rise: float, bloom: float) -> void:
	_rise = rise
	_bloom = bloom
	if not _built:
		return
	var low := water_y - BUD_SINK - _top_y   # độ cao (cục bộ) của đế nhụy khi còn là nụ
	var r := ease(rise, -2.0)                # chậm – nhanh – chậm
	var y := lerpf(low, 0.0, r)
	_body.position.y = y
	# cuống từ mặt nước tới đáy hoa
	var stem_len := maxf(0.05, y - (water_y - _top_y) + 0.05)
	_stem.scale = Vector3(1.0, stem_len, 1.0)
	_stem.position.y = y - stem_len * 0.5 - 0.05
	_stem.visible = rise > 0.02
	var b := ease(bloom, -1.6)
	# nở hơi quá rồi về (cánh bung ra)
	var over := sin(clampf(bloom, 0.0, 1.0) * PI) * 0.08 * (1.0 - bloom)
	for p in _petals:
		(p[0] as Node3D).rotation.x = deg_to_rad(lerpf(p[1], p[2], b)) + over
	_shape.disabled = rise < 0.98


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_petals.clear()
	var tree_y := global_position.y if is_inside_tree() else position.y
	_top_y = tree_y
	# Cuống
	_stem = MeshInstance3D.new()
	_stem.name = "Stem"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.11
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	_stem.mesh = cyl
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.22, 0.45, 0.2)
	_stem.material_override = sm
	add_child(_stem)
	# Thân động (hoa + va chạm) – trồi lên
	_body = AnimatableBody3D.new()
	_body.name = "Body"
	_body.sync_to_physics = false
	add_child(_body)
	_shape = CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = platform_radius
	cs.height = 0.5
	_shape.shape = cs
	_shape.position.y = -0.25
	_body.add_child(_shape)
	_flower = Node3D.new()
	_flower.name = "Flower"
	_body.add_child(_flower)
	_build_flower()
	_built = true


func _build_flower() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = petal_color
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# đài hoa (đáy) + đế nhụy
	var base := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.38
	bm.height = 0.5
	bm.radial_segments = 14
	bm.rings = 6
	base.mesh = bm
	base.position.y = -0.2
	base.scale = Vector3(1.0, 0.6, 1.0)
	var basem := StandardMaterial3D.new()
	basem.albedo_color = petal_color.darkened(0.25)
	base.material_override = basem
	_flower.add_child(base)
	for ri in ROWS.size():
		var row: Array = ROWS[ri]
		var mesh := _petal_mesh(row[1], row[2], ri)
		var n: int = row[0]
		for i in n:
			var pivot := Node3D.new()
			var az: float = TAU * (i + float(row[6])) / n
			pivot.rotation.y = az
			pivot.position = Vector3(sin(az), 0.0, cos(az)) * row[3] + Vector3(0, -0.12 + ri * 0.03, 0)
			_flower.add_child(pivot)
			var tilt := Node3D.new()
			pivot.add_child(tilt)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			tilt.add_child(mi)
			_petals.append([tilt, row[4], row[5]])
	# nhụy vàng
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.3
	dm.bottom_radius = 0.26
	dm.height = 0.1
	dm.radial_segments = 14
	disc.mesh = dm
	disc.position.y = -0.04
	var ym := StandardMaterial3D.new()
	ym.albedo_color = Color(0.98, 0.72, 0.15)
	ym.emission_enabled = true
	ym.emission = Color(0.9, 0.55, 0.05)
	ym.emission_energy_multiplier = 0.25
	disc.material_override = ym
	_flower.add_child(disc)
	var stamens := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sc := CylinderMesh.new()
	sc.top_radius = 0.03
	sc.bottom_radius = 0.015
	sc.height = 0.2
	sc.radial_segments = 4
	sc.rings = 1
	mm.mesh = sc
	mm.instance_count = 26
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in mm.instance_count:
		var a := TAU * i / mm.instance_count + rng.randf_range(-0.1, 0.1)
		var rr := rng.randf_range(0.1, 0.27)
		var dir := Vector3(sin(a) * 0.45, 1.0, cos(a) * 0.45).normalized()
		var x := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.99 else Vector3.RIGHT
		var z := x.cross(dir)
		mm.set_instance_transform(i, Transform3D(Basis(x, dir, z), Vector3(sin(a) * rr, 0.06, cos(a) * rr)))
	stamens.multimesh = mm
	stamens.material_override = ym
	_flower.add_child(stamens)


## Cánh hoa: gốc ở (0,0,0) mọc theo +Y, lòng cánh lõm về phía −Z (vào tâm hoa); xoay quanh X để ngả ra ngoài (+Z)
func _petal_mesh(length: float, width: float, row: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 6
	var nv := 9
	var grid := []
	for j in nv + 1:
		var t := float(j) / nv
		var w := width * pow(sin(PI * pow(t, 0.68)), 0.6) * 0.5
		var line := []
		for i in nu + 1:
			var s := float(i) / nu * 2.0 - 1.0
			var x := s * w
			var cup := -0.26 * width * (s * s)        # mép cánh cong vào lòng
			var curl := -0.16 * length * t * t        # đầu cánh khum vào trong
			var y := t * length
			var shade := lerpf(1.0, 0.86, t) * (1.0 - 0.06 * row)
			line.append([Vector3(x, y, cup + curl), Color(shade, shade, shade)])
		grid.append(line)
	for j in nv:
		for i in nu:
			var a = grid[j][i]
			var b = grid[j][i + 1]
			var c = grid[j + 1][i + 1]
			var d = grid[j + 1][i]
			for v in [a, b, c, a, c, d]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()
