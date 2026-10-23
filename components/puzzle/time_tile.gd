class_name TimeTile
extends DayNightBlock

## Khối ngày/đêm đơn giản cho màn thử đèn đảo nghịch: ô Mặt trời (DAY, vàng) / ô Mặt trăng (NIGHT, xanh).
## Tạo bằng TimeTile.make(...) trong builder (mesh + va chạm lưu sẵn trong scene).
## Giờ của ô xét tại GỐC node (tâm khối) → nên dùng ô nhỏ ~2 m để đèn đảo nghịch tác dụng từng ô.


static func make(n: String, center: Vector3, size: Vector3, day: bool, shrink := true) -> TimeTile:
	var t := TimeTile.new()
	t.name = n
	t.position = center
	t.active_time = ActiveTime.DAY if day else ActiveTime.NIGHT
	t.shrink_when_inactive = shrink
	t.ghost_alpha = 0.2
	var vis := Node3D.new()
	vis.name = "Visual"
	t.add_child(vis)
	var col := Color(1.0, 0.78, 0.3) if day else Color(0.4, 0.5, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.25
	var mi := MeshInstance3D.new()
	mi.name = "Box"
	var bm := BoxMesh.new()
	bm.size = size - Vector3(0.06, 0.0, 0.06)
	mi.mesh = bm
	mi.set_surface_override_material(0, mat)
	vis.add_child(mi)
	# Biểu tượng trên mặt: đĩa sáng (mặt trời) / đĩa nhạt (mặt trăng)
	var mark := StandardMaterial3D.new()
	mark.albedo_color = Color(1.0, 0.55, 0.15) if day else Color(0.9, 0.93, 1.0)
	mark.emission_enabled = true
	mark.emission = mark.albedo_color
	mark.emission_energy_multiplier = 0.8
	var dm := MeshInstance3D.new()
	dm.name = "Mark"
	var cm := CylinderMesh.new()
	cm.top_radius = minf(size.x, size.z) * 0.22
	cm.bottom_radius = cm.top_radius
	cm.height = 0.04
	cm.radial_segments = 12
	dm.mesh = cm
	dm.position.y = size.y / 2.0 + 0.02
	dm.set_surface_override_material(0, mark)
	vis.add_child(dm)
	var body := StaticBody3D.new()
	body.name = "Body"
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	t.add_child(body)
	return t
