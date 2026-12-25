extends SceneTree

## Sân Vua Đầm Lầy nhẹ hơn (12/2026): pha 1 không vẽ khu sông của pha 2, pha 2 không vẽ hang; vật nhỏ gộp lượt vẽ.
##   godot --headless --fixed-fps 60 --path . --script res://tests/swamp_boss_stage_autotest.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


## Số bề mặt đang hiện (≈ lượt vẽ khi nằm trọn trong khung hình, chưa kể bóng)
func surfaces(n: Node) -> int:
	var out := 0
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		if not (g as Node3D).is_visible_in_tree():
			continue
		if g is MeshInstance3D and g.mesh != null:
			out += (g.mesh as Mesh).get_surface_count()
		elif g is MultiMeshInstance3D and g.multimesh != null:
			out += (g.multimesh.mesh as Mesh).get_surface_count()
	return out


func _run() -> void:
	var st: Node3D = load("res://components/swamp/swamp_boss_stage.gd").new()
	root.add_child(st)
	for i in 5:
		await process_frame
	var den := st.get_node("Den") as Node3D
	var river := st.get_node("River") as Node3D
	check(den.visible and not river.visible, "pha 1: chỉ vẽ hang")
	check(surfaces(den) <= 110, "hang: %d bề mặt" % surfaces(den))
	check(not st.get_tree().get_nodes_in_group("raft_shield").is_empty(), "khiên trên bè vẫn có sẵn")
	st.crack_floor(Vector3.ZERO)
	check(river.visible, "nền nứt: sông hiện ra trước khi rơi")
	st.collapse_den(Vector3.ZERO)
	for i in 30:
		await process_frame
	check(den.visible, "đang sụp: hang còn vẽ")
	st.start_river()
	check(river.visible and not den.visible, "pha 2: chỉ vẽ sông")
	check(surfaces(river) <= 120, "sông: %d bề mặt" % surfaces(river))
	var a: Node3D = st._drifting[0]
	var z := a.position.z
	for i in 30:
		await process_frame
	check(absf(a.position.z - z) > 1.0, "cảnh hai bờ vẫn trôi")
	print("KẾT QUẢ: %d FAIL" % fails)
	quit(1 if fails > 0 else 0)
