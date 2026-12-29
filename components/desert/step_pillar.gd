@tool
class_name StepPillar
extends StaticBody3D

## Cột đá bậc nhảy trên vực bão khu 5 (29/12/2026): đứng yên, mặt trên phẳng phủ cát sáng, chân cột chìm trong bão. Gốc = giữa mặt trên.
## `small`: bậc nhỏ của nhánh phụ lấy rương – đứng được nhưng phải nhắm kỹ.

const BIG := preload("res://assets/models/desert/remake_kit/step_pillar_a_mesh.res")
const SMALL := preload("res://assets/models/desert/remake_kit/step_pillar_b_mesh.res")
## Bán kính mặt trên (cỡ 1)
const R_BIG := 2.35
const R_SMALL := 1.3

@export var small := false
@export var wide := 1.0
## Xoay hình cho mỗi cột một dáng (độ)
@export var turn := 0.0


func radius() -> float:
	return (R_SMALL if small else R_BIG) * wide


func _ready() -> void:
	collision_mask = 0
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	var mi := MeshInstance3D.new()
	mi.set_meta(&"gen", true)
	mi.mesh = SMALL if small else BIG
	mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3(wide, 1.0, wide)), Vector3.ZERO)
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.set_meta(&"gen", true)
	var cy := CylinderShape3D.new()
	cy.radius = radius()
	cy.height = 9.0
	cs.shape = cy
	cs.position.y = -4.5
	add_child(cs)
