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
	print("DONE fails=", fails)
	quit()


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
