@tool
class_name StepPillar
extends StaticBody3D

## Bệ đá bậc nhảy trên vực bão khu 5 (29/12/2026): khối sa thạch cùng chất với vách vực, mép vỡ không đều, chân chìm trong bão. Gốc = giữa mặt trên;
## xoay node để bệ nghiêng nhẹ. Va chạm bám đúng đường viền mặt trên (meta "outline" của mesh). `deco`: vải rách + dây thừng vướng ở mép. `small`: bậc nhỏ của nhánh phụ lấy rương – đứng được nhưng phải nhắm kỹ.

const BIG := [preload("res://assets/models/desert/remake_kit/step_pillar_a_mesh.res"), preload("res://assets/models/desert/remake_kit/step_pillar_b_mesh.res"),
		preload("res://assets/models/desert/remake_kit/step_pillar_c_mesh.res")]
const SMALL := preload("res://assets/models/desert/remake_kit/step_pillar_s_mesh.res")
const DECO := [preload("res://assets/models/desert/remake_kit/step_deco_a_mesh.res"), preload("res://assets/models/desert/remake_kit/step_deco_b_mesh.res"),
		preload("res://assets/models/desert/remake_kit/step_deco_c_mesh.res")]
const DEPTH := 9.0
## Bán kính mặt trên (cỡ 1)
const R_BIG := 2.35
const R_SMALL := 1.3

@export var small := false
@export var wide := 1.0
## Dáng đá (bậc lớn có 3 dáng) và góc xoay hình (độ)
@export_range(0, 2) var shape := 0
@export var turn := 0.0
## Vải + dây dựng sẵn cho đúng dáng đá và đúng góc xoay (dáng a: 28°, b: -20°, c: -30° – gió thổi về nam); đổi `turn` thì dựng lại bằng build_remake_kit.py
@export var deco := false


func radius() -> float:
	return (R_SMALL if small else R_BIG) * wide


func _ready() -> void:
	collision_mask = 0
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	var mi := MeshInstance3D.new()
	mi.set_meta(&"gen", true)
	mi.mesh = SMALL if small else BIG[shape]
	mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3(wide, 1.0, wide)), Vector3.ZERO)
	add_child(mi)
	if deco and not small:
		var d := MeshInstance3D.new()
		d.set_meta(&"gen", true)
		d.mesh = DECO[shape]
		d.transform = mi.transform
		d.add_to_group("xray_ignore")
		add_child(d)
	# đường viền đá → các khối lồi ghép lại
	var line := PackedVector2Array()
	for p: Vector2 in mi.mesh.get_meta(&"outline"):
		line.append((p * wide).rotated(-deg_to_rad(turn)))
	for part in Geometry2D.decompose_polygon_in_convex(line):
		var pts := PackedVector3Array()
		for p in part:
			pts.append(Vector3(p.x, 0.0, p.y))
			pts.append(Vector3(p.x, -DEPTH, p.y))
		var box := ConvexPolygonShape3D.new()
		box.points = pts
		var cs := CollisionShape3D.new()
		cs.set_meta(&"gen", true)
		cs.shape = box
		add_child(cs)
