@tool
class_name SandCactus
extends StaticBody3D

## Xương rồng gai ở bãi quái khu 1 (27/12/2026): vật cản đứng yên, không chữ, không co giật. Quạt đẩy quái đập vào thì choáng theo luật
## chung của game (`ForestEnemy._check_wall_slam`). Gốc node = gốc cây, ngang mặt đất.

const MESH := preload("res://assets/models/desert/remake_kit/barrel_cactus_mesh.res")
const ROCK := preload("res://assets/models/desert/remake_kit/edge_rock_a_mesh.res")
const RUBBLE := preload("res://assets/models/desert/remake_kit/edge_rubble_mesh.res")
const BUSH := preload("res://assets/models/desert/remake_kit/edge_bush_dry_mesh.res")

@export var size := 1.0
## Gò giữa bãi đánh: đá phân tầng làm lõi, xương rồng mọc bám bên, đất đá vụn quanh chân – to nên dễ đẩy quái trúng
@export var mound := false


func _ready() -> void:
	collision_mask = 0
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	# [hình, chỗ đặt, góc, cỡ]
	var parts := [[MESH, Vector3.ZERO, 0.0, 1.0]]
	# [chỗ đặt, bán kính, cao]
	var solids := [[Vector3.ZERO, 1.0, 1.9], [Vector3(1.12, 0, 0.42), 0.55, 1.0]]
	if mound:
		parts = [[ROCK, Vector3(-0.75, 0, -0.15), 0.0, 1.15], [MESH, Vector3(0.75, 0, 0.35), 35.0, 0.78], [BUSH, Vector3(-0.35, 0, 1.15), 20.0, 0.62],
				[RUBBLE, Vector3(-0.2, 0.0, 0.5), 60.0, 1.35]]
		solids = [[Vector3(-0.75, 0, -0.15), 1.05, 1.5], [Vector3(0.42, 0, -0.5), 0.6, 1.3], [Vector3(0.75, 0, 0.35), 0.8, 1.5]]
	for q: Array in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.position = (q[1] as Vector3) * size
		mi.rotation_degrees.y = q[2]
		mi.scale = Vector3.ONE * size * float(q[3])
		mi.set_meta(&"gen", true)
		add_child(mi)
	for q: Array in solids:
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = float(q[1]) * size
		cy.height = float(q[2]) * size
		cs.shape = cy
		cs.position = (q[0] as Vector3) * size + Vector3.UP * cy.height * 0.5
		cs.set_meta(&"gen", true)
		add_child(cs)
