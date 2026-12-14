extends SceneTree
# Kiểm tra TreeBatcher (components/perf/tree_batcher.gd – gộp cây thành MultiMesh theo khung hình, bản điện thoại):
# đi khắp map Rừng, mọi phần cây (thân / tán / bụi) có góc khung bao lọt vào màn hình phải nằm trong ô đang gộp; số bản
# sao gộp = số phần cây của các ô đó; phóng camera ra xa vẫn đủ; tắt / bật gộp trả đúng trạng thái hiện của cây gốc.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/tree_batcher_autotest.gd
#   (có cửa sổ thì thêm --resolution 1280x720 bỏ --headless – khung hình giống máy thật hơn)

const BATCHER := "res://components/perf/tree_batcher.gd"
## Các chỗ đi được trải khắp map (lấy từ forest_v2_autotest): xuất phát, bãi ong, Ngã ba, thung lũng, mê cung, cầu
## treo, đấu trường, bãi Cổ thụ Mẹ, khu ẩn H1, tháp canh H2
const SPOTS := [
	Vector2(8, 149), Vector2(11.2, 124), Vector2(34, 96.8), Vector2(76.7, 79), Vector2(179.5, 94.5),
	Vector2(91, 53.2), Vector2(23.8, 27.4), Vector2(70.1, -11.1), Vector2(121.6, -14), Vector2(151.5, 11.7),
	Vector2(156, -39), Vector2(-13, 84), Vector2(193.2, -2.2),
]

var lvl: Node3D
var p: CharacterBody3D
var fails := 0


func _initialize() -> void:
	get_root().get_node("SaveManager").call("clear")
	lvl = load("res://levels/forest/forest.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	p.set("cinematic_lock", true)
	p.get_node("Health").set("immune", true)
	await frames(10)
	check_strip_parts()
	var made: Array = load(BATCHER).call("batch_level", lvl, true)
	check(made.size() >= 1, "tạo được bộ gộp cây (%d bộ)" % made.size())
	var bt: Node = made[0] if made.size() > 0 else null
	if bt == null:
		print("DONE fails=", fails + 1)
		quit()
		return
	var parts: Array = bt.get("_parts")
	check(parts.size() > 3000, "gom đủ phần cây của rừng (%d phần, %d kiểu)" % [parts.size(), int(bt.call("kind_count"))])
	var hidden := true
	for mi in parts:
		if (mi as MeshInstance3D).visible:
			hidden = false
			break
	check(hidden, "cây gốc bị ẩn khi đang gộp")

	var cam := get_root().get_camera_3d()
	# hướng pháp tuyến hình chóp: Foxy ở trong, điểm sau lưng camera ở ngoài
	await tp(SPOTS[0])
	var planes: Array[Plane] = load(BATCHER).call("frustum_planes", cam)
	var inside: bool = load(BATCHER).call("aabb_in_frustum", AABB(p.global_position, Vector3.ONE * 0.2), planes, 0.0)
	var behind: bool = load(BATCHER).call("aabb_in_frustum", AABB(cam.global_position + cam.global_basis.z * 30.0, Vector3.ONE * 0.2), planes, 0.0)
	check(inside and not behind, "hình chóp nhìn đúng chiều (Foxy trong, sau camera ngoài)")

	# tự cập nhật theo camera (không gọi refresh tay)
	for s in SPOTS:
		await tp(s)
		check(coverage(bt, cam, false), "tự cập nhật đủ cây quanh (%.0f, %.0f)" % [s.x, s.y])
	# phóng camera ra xa (đấu trường / trường bắn)
	p.call("set_camera_zoom", 1.4, 0.0)
	for s in [SPOTS[1], SPOTS[9], SPOTS[12]]:
		await tp(s)
		check(coverage(bt, cam, true), "camera xa ×1,4 đủ cây quanh (%.0f, %.0f)" % [s.x, s.y])
	p.call("set_camera_zoom", 1.0, 0.0)

	# tắt / bật gộp
	bt.call("set_batched", false)
	var shown_all := true
	for mi in parts:
		if not (mi as MeshInstance3D).visible:
			shown_all = false
			break
	check(shown_all and int(bt.call("shown_instances")) == 0, "tắt gộp: hiện lại cây gốc, MultiMesh trống")
	bt.call("set_batched", true)
	await frames(3)
	check(coverage(bt, cam, true), "bật lại gộp: đủ cây trong khung")
	# đổi cạnh ô (công cụ đo dùng) vẫn đúng
	bt.call("set_cell_size", 4.0)
	await frames(3)
	check(coverage(bt, cam, true), "ô 4 m: đủ cây trong khung")
	# cây bỏ node hình lúc vào cây (điện thoại): chỉ còn dữ liệu, bộ gộp vẫn vẽ đúng
	var tree_script: Script = load("res://entities/objects/trees/forest_tree.gd")
	tree_script.set("strip_test", true)
	var nt: Node3D = load("res://entities/objects/trees/forest_tree.tscn").instantiate()
	nt.set("size", 2)
	nt.position = Vector3(p.global_position.x + 3.0, p.global_position.y, p.global_position.z - 3.0)
	var forest_parent: Node = (parts[0] as Node).get_parent()
	while forest_parent != null and not (forest_parent.get_script() == tree_script):
		forest_parent = forest_parent.get_parent()
	forest_parent = forest_parent.get_parent() if forest_parent != null else lvl
	forest_parent.add_child(nt)
	tree_script.set("strip_test", false)
	var left := nt.find_children("*", "MeshInstance3D", true, false).size()
	var mp: Array = nt.get("mobile_parts")
	check(left == 0 and mp.size() >= 2, "cây mới bỏ node hình lúc vào cây (còn %d mesh, %d phần dữ liệu)" % [left, mp.size()])
	var made2: Array = load(BATCHER).call("batch_level", forest_parent, true)
	var bt2: Node = null
	for b2: Node in made2:
		if b2.get_parent() == forest_parent and (b2.get("_trees") as Array).has(nt):
			bt2 = b2
	check(bt2 != null and int(bt2.call("kind_count")) > 0, "bộ gộp nhận cây chỉ có dữ liệu")
	if bt2 != null:
		await frames(3)
		bt2.call("refresh", cam)
		check(int(bt2.call("shown_instances")) >= mp.size(), "cây chỉ có dữ liệu được vẽ (%d bản sao)" % int(bt2.call("shown_instances")))
	print("DONE fails=", fails)
	quit()


## Dữ liệu từ mẫu (ForestTree.strip_parts – dùng khi bỏ node hình trên điện thoại) khớp đúng phần hình đang hiện của
## từng cây thật: cùng mesh, cùng vật liệu, cùng transform
func check_strip_parts() -> void:
	var trees := 0
	var bad := 0
	var first_bad := ""
	for n in lvl.find_children("*", "StaticBody3D", true, false):
		if not n.has_method("strip_parts"):
			continue
		trees += 1
		var actual: Array = []
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or mi.mesh.get_surface_count() != 1 or not _shown_under(mi, n):
				continue
			var mat := mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(0)
			if mat == null:
				mat = mi.mesh.surface_get_material(0)
			actual.append([mi.mesh, mat, mi.global_transform])
		var expected: Array = n.call("strip_parts")
		var ok := actual.size() == expected.size()
		if ok:
			for e: Array in expected:
				var hit := false
				for a: Array in actual:
					if a[0] == e[0] and a[1] == e[1] and (a[2] as Transform3D).is_equal_approx(e[2]):
						hit = true
						break
				if not hit:
					ok = false
					break
		if not ok:
			bad += 1
			if first_bad == "":
				first_bad = "%s: thật %d phần, mẫu %d phần" % [n.name, actual.size(), expected.size()]
	check(trees > 2000 and bad == 0, "dữ liệu cây từ mẫu khớp phần hình thật (%d cây, sai %d %s)" % [trees, bad, first_bad])


func _shown_under(mi: Node, top: Node) -> bool:
	var cur := mi
	while cur != null and cur != top:
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return cur == top


## Mọi phần cây lọt màn hình nằm trong ô đang gộp; số bản sao = số phần cây của các ô đang gộp
func coverage(bt: Node, cam: Camera3D, force_refresh: bool) -> bool:
	if force_refresh:
		bt.call("refresh", cam)
	var shown := {}
	for ci in bt.call("shown_cells"):
		shown[ci] = true
	var vp := cam.get_viewport().get_visible_rect().size
	var on_screen := 0
	var missing := 0
	var expected := 0
	for m in bt.get("_parts"):
		var mi := m as MeshInstance3D
		var ci: int = bt.call("cell_index_at", mi.global_position)
		if shown.has(ci):
			expected += 1
		if _on_screen(cam, mi.global_transform * mi.get_aabb(), vp):
			on_screen += 1
			if not shown.has(ci):
				missing += 1
	var inst := int(bt.call("shown_instances"))
	print("  ô ", shown.size(), " · phần cây lọt khung ", on_screen, " · gộp ", inst, " / cần ", expected, " · thiếu ", missing)
	return on_screen > 0 and missing == 0 and inst == expected


func _on_screen(cam: Camera3D, box: AABB, vp: Vector2) -> bool:
	for i in 8:
		var c := box.get_endpoint(i)
		if cam.is_position_behind(c):
			continue
		var sp := cam.unproject_position(c)
		if sp.x >= 0.0 and sp.y >= 0.0 and sp.x <= vp.x and sp.y <= vp.y:
			return true
	return false


func tp(s: Vector2) -> void:
	var q := PhysicsRayQueryParameters3D.create(Vector3(s.x, 40.0, s.y), Vector3(s.x, -20.0, s.y), 1)
	q.exclude = [p.get_rid()]
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	p.global_position = Vector3(s.x, (hit.position.y if hit else 1.0) + 0.1, s.y)
	p.velocity = Vector3.ZERO
	await frames(40)


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame
