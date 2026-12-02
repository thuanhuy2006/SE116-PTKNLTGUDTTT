@tool
class_name SwampPerch
extends StaticBody3D

## Chỗ đứng của Ếch phun độc giữa nước, cách bè ≥ 10 m (nhảy + lướt không tới – chỉ Súng với được):
## `kind` 0 khúc gỗ nổi · 1 gò bùn lau sậy · 2 xác thuyền chìm. Mặt chỗ đứng cao `top_y` so với gốc (gốc = mặt nước).
## Dựng lúc `_ready`, bập bềnh nhẹ (chỉ phần hình).

@export_range(0, 2) var kind := 0:
	set(v):
		kind = v
		_rebuild()
@export var top_y := 0.3

var _vis: Node3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("bullet_pass_through")   # đạn Súng bắn ếch đứng trên chỗ nấp không bị khối nấp chặn
	_rebuild()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _vis == null:
		return
	_t += delta
	_vis.position.y = sin(_t * 1.3 + position.x) * 0.05


func stand_point() -> Vector3:
	return global_position + Vector3.UP * top_y


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("gen"):
			remove_child(c)
			c.free()
	_vis = Node3D.new()
	_vis.set_meta("gen", true)
	add_child(_vis)
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 1.0, 2.4)
	cs.shape = bs
	cs.position.y = top_y - 0.5
	add_child(cs)
	var bark := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		bark.albedo_texture = tex
		bark.uv1_triplanar = true
		bark.uv1_scale = Vector3.ONE * 0.6
	bark.albedo_color = Color(0.45, 0.36, 0.26)
	var mud := StandardMaterial3D.new()
	mud.albedo_color = Color(0.3, 0.27, 0.18)
	mud.roughness = 1.0
	match kind:
		0:
			var lg := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.75
			c.bottom_radius = 0.8
			c.height = 4.2
			c.radial_segments = 12
			lg.mesh = c
			lg.material_override = bark
			lg.rotation = Vector3(0, 0.4, PI * 0.5)
			lg.position.y = top_y - 0.7
			_vis.add_child(lg)
			# cành gãy
			var br := MeshInstance3D.new()
			var bc := CylinderMesh.new()
			bc.top_radius = 0.05
			bc.bottom_radius = 0.16
			bc.height = 1.4
			br.mesh = bc
			br.material_override = bark
			br.position = Vector3(1.3, top_y + 0.2, -0.4)
			br.rotation = Vector3(0.3, 0, -0.6)
			_vis.add_child(br)
		1:
			var mo := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.6
			sm.height = 1.4
			mo.mesh = sm
			mo.material_override = mud
			mo.position.y = top_y - 0.7
			_vis.add_child(mo)
			var reeds := load("res://assets/models/jungle/grass/reeds.tscn") as PackedScene
			if reeds:
				for i in 6:
					var r: Node3D = reeds.instantiate()
					var a := TAU * i / 6.0
					r.position = Vector3(cos(a) * 1.1, top_y - 0.1, sin(a) * 1.1 - 0.3)
					r.scale = Vector3.ONE * 1.3
					_vis.add_child(r)
		2:
			# xác thuyền: thân nghiêng nửa chìm + ván sàn mũi
			var hull := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(1.8, 1.0, 4.4)
			hull.mesh = hb
			hull.material_override = bark
			hull.position = Vector3(0, top_y - 0.55, 0.4)
			hull.rotation = Vector3(-0.12, 0.3, 0.1)
			_vis.add_child(hull)
			for s in [-1, 1]:
				var rib := MeshInstance3D.new()
				var rb := BoxMesh.new()
				rb.size = Vector3(0.12, 1.1, 0.12)
				rib.mesh = rb
				rib.material_override = bark
				rib.position = Vector3(0.95 * s, top_y + 0.2, -1.2)
				rib.rotation.z = 0.3 * s
				_vis.add_child(rib)
