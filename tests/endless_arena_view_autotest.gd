extends SceneTree

## Kiểm tra tự động phần hình Đấu trường Hộ Vệ (levels/endless/guardian_arena.tscn):
## - Không vật nào che sàn / Foxy ở mọi chỗ đứng (tia thật từ camera game tới điểm sàn); chỉ rào giáo thanh mảnh được
##   phép cắt ngang, và dải 0,7 m sát bờ Nam.
## - Trong sân không có vật nhô lên; cả cảnh không có va chạm.
## - Ấn sáng đúng vùng, vết nứt theo mức tha hóa; số lần vẽ của cảnh tĩnh ≤ 40.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_arena_view_autotest.gd

const SCENE := "res://levels/endless/guardian_arena.tscn"
const RADIUS := 18.0
const CAM := Vector3(0, 16.2, 12.9)
const ASPECT := 21.0 / 9.0

var passes := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if cond else "  FAIL  ", label)


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	check(packed != null, "có cảnh guardian_arena.tscn")
	if packed != null:
		var a := packed.instantiate() as Node3D
		root.add_child(a)
		await process_frame
		for n in ["Floor", "Seal", "Ground", "Fence", "GateNorth", "PropsNorth", "PropsEast", "PropsSouth", "PropsWest", "Soft", "Glow", "River", "Fires"]:
			check(a.has_node(n), "có phần %s" % n)
		t_floor(a)
		t_empty(a)
		t_view(a)
		await t_state(a)
		a.queue_free()
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("   - ", f)
	quit(0 if failures.is_empty() else 1)


func meshes(a: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in a.find_children("*", "MeshInstance3D", true, false):
		out.append(n)
	return out


## Sàn + Ấn phải quay mặt lên (Godot: mặt trước = chiều kim đồng hồ) và phủ kín sân – sai chiều thì người chơi thấy trời.
func t_floor(a: Node3D) -> void:
	var up := 0.0
	var down := 0.0
	for n in ["Floor", "Seal"]:
		var f := (a.get_node(n) as MeshInstance3D).mesh.get_faces()
		for i in range(0, f.size(), 3):
			var y := (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).y * 0.5
			if y < 0.0:
				up -= y
			else:
				down += y
	check(down < 0.01 and up > PI * RADIUS * RADIUS, "sàn quay mặt lên, phủ kín sân (lên %.0f m², xuống %.0f m²)" % [up, down])


func t_empty(a: Node3D) -> void:
	check(a.find_children("*", "CollisionObject3D", true, false).is_empty(), "cảnh hình không có va chạm nào")
	check(a.find_children("*", "Light3D", true, false).is_empty(), "không thêm đèn")
	var worst := 0.0
	var draws := 0
	for mi in meshes(a):
		draws += mi.mesh.get_surface_count()
		for v in mi.mesh.get_faces():
			var p := mi.global_transform * v
			if Vector2(p.x, p.z).length() < RADIUS - 0.01 and not mi.is_in_group("arena_fire"):
				worst = maxf(worst, absf(p.y))
	check(worst < 0.02, "trong sân chỉ có mặt sàn phẳng (nhô nhất %.3f m)" % worst)
	check(draws <= 40, "cảnh tĩnh ≤ 40 lần vẽ (%d)" % draws)


func t_view(a: Node3D) -> void:
	var solids: Array = []
	for mi in meshes(a):
		if String(mi.name) in ["Fence", "Floor", "Seal"]:
			continue
		var tm := mi.mesh.generate_triangle_mesh()
		if tm != null:
			solids.append([tm, mi.global_transform.affine_inverse(), mi.name])
	var tv := tan(deg_to_rad(20.0))
	var fwd := Vector3(0, -sin(deg_to_rad(50.0)), -cos(deg_to_rad(50.0)))
	var up := Vector3(0, cos(deg_to_rad(50.0)), -sin(deg_to_rad(50.0)))
	var rays := 0
	var blocked := 0
	var sample := ""
	for fx in range(-17, 18, 3):
		for fz in range(-17, 18, 3):
			if Vector2(fx, fz).length() > RADIUS - 0.3:
				continue
			for h: float in [0.0, 3.0]:
				var cam := Vector3(fx, h, fz) + CAM
				for x in range(-17, 18, 2):
					for z in range(-17, 18, 2):
						var r := Vector2(x, z).length()
						if r > RADIUS - 0.3 or (z > 0 and r > RADIUS - 0.7):
							continue
						var p := Vector3(x, 0.02, z)
						var d := p - cam
						var depth := d.dot(fwd)
						if absf(d.dot(up)) > depth * tv or absf(d.x) > depth * tv * ASPECT:
							continue
						rays += 1
						for s in solids:
							var tm: TriangleMesh = s[0]
							var inv: Transform3D = s[1]
							if not tm.intersect_segment(inv * cam, inv * p).is_empty():
								blocked += 1
								sample = "%s che điểm (%d, %d) khi Foxy ở (%d, %d)" % [s[2], x, z, fx, fz]
								break
	check(rays > 20000 and solids.size() >= 6 and blocked == 0, "không vật nào che sàn: %d tia, %d bị che %s" % [rays, blocked, sample])


func t_state(a: Node3D) -> void:
	# con sông: cách bờ đá ít nhất 2 m, đổi màu theo Boss rồi về màu thường
	var near := INF
	var ri := a.get_node("River") as MeshInstance3D
	for v in ri.mesh.get_faces():
		near = minf(near, Vector2(v.x, v.z).length())
	check(near > 21.3, "sông cách bờ đá ≥ 2 m (gần nhất %.1f m từ tâm)" % near)
	a.set_river({"deep": Color(0.3, 0.05, 0.01), "glow": 0.25}, false)
	check(is_equal_approx(ri.material_override.get_shader_parameter("glow"), 0.25), "trận Hỏa Long: sông thành dung nham phát sáng")
	a.set_river(a.RIVER, false)
	check(is_zero_approx(ri.material_override.get_shader_parameter("glow")), "hết trận: sông về nước thường")
	for i in 4:
		a.call("set_region", i, false)
		var g: Vector4 = a.call("region_glow")
		var ok := true
		for k in 4:
			ok = ok and is_equal_approx(g[k], 1.0 if k == i else 0.0)
		check(ok, "vùng %d: Dấu Hộ Vệ nhận đúng màu vùng đó %s" % [i, g])
	a.call("set_region", -1, false)
	check(a.call("region_glow") == Vector4.ZERO, "vùng -1: tắt hết")
	a.call("set_corruption", 0.5, false)
	check(is_equal_approx(a.call("corruption"), 0.5), "mức tha hóa đặt ngay")
	a.call("set_region", 2, true)
	for i in 120:
		await process_frame
	check((a.call("region_glow") as Vector4).z > 0.99, "đổi vùng có chuyển dần rồi sáng hẳn")
