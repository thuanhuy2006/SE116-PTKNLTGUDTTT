extends SceneTree

## Checkpoint (mọi map): vào màn thì checkpoint đầu tự kích hoạt · đi ngang cách trụ ~4 m là dính · bị vách che thì không.
## godot --headless --fixed-fps 60 --path . --script res://tests/checkpoint_autotest.gd [-- <tên map>]

const SAVE := "user://save.cfg"
## [scene, checkpoint đầu ("" = màn không có)]
const MAPS := {
	"forest_night": ["res://levels/forest/forest_night.tscn", "Checkpoint01"],
	"forest": ["res://levels/forest/forest.tscn", "Checkpoint01"],
	"desert": ["res://levels/desert/desert.tscn", "Checkpoint_VillageGate"],
	"swamp": ["res://levels/swamp/swamp.tscn", ""],
	"mountain": ["res://levels/mountain/mountain_region.tscn", "Checkpoint_Hub"],
	"caves": ["res://levels/mountain/mountain_caves.tscn", ""],
}

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("  OK   " if ok else "  FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var backup := FileAccess.get_file_as_bytes(SAVE) if FileAccess.file_exists(SAVE) else PackedByteArray()
	var want := OS.get_cmdline_user_args()
	for k: String in MAPS:
		if want.is_empty() or k in want:
			await _map(k, MAPS[k][0], MAPS[k][1])
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_buffer(backup)
	f.close()
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)


func _map(k: String, path: String, first: String) -> void:
	print("== ", k)
	root.get_node("SaveManager").call("clear_checkpoint", path)
	Checkpoint._current = null
	var lvl: Node3D = load(path).instantiate()
	if lvl.has_node("NightLock"):
		load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	var p: Node3D = lvl.get("player")
	p.set("camera_focus_enabled", false)
	p.get_node("Health").set("immune", true)
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(60)
	if first != "":
		check(Checkpoint._current != null and Checkpoint._current.name == first, "vào màn: %s tự kích hoạt (%s)" % [first, Checkpoint._current])
		check(str((root.get_node("SaveManager").call("checkpoint_of", path) as Array).back()) == first, "đã lưu")
	else:
		check(Checkpoint._current == null, "không có checkpoint cạnh chỗ xuất phát → không kích hoạt nhầm")
	for c in get_nodes_in_group("checkpoint"):
		var cp := c as Checkpoint
		if cp == null or cp.name == first or not cp.is_visible_in_tree():
			continue
		# 8 hướng quanh trụ, cách 4 m: chỗ nào đứng được thì phải kích hoạt
		var tried := 0
		var got := 0
		for i in 8:
			var a := TAU * i / 8.0
			var at := cp.global_position + Vector3(cos(a), 0, sin(a)) * 4.0
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0, 1)
			var hit := cp.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or absf(hit.position.y - cp.global_position.y) > 0.6:
				continue
			tried += 1
			Checkpoint._current = null
			p.global_position = cp.global_position + Vector3(0, 60, 0)
			p.set("velocity", Vector3.ZERO)
			await frames(2)
			p.global_position = hit.position + Vector3.UP * 0.1
			p.set("velocity", Vector3.ZERO)
			await frames(6)
			if Checkpoint._current == cp:
				got += 1
		check(tried == 0 or got >= 1 and got >= tried - 2, "%s: đứng cách 4 m dính %d / %d hướng" % [cp.name, got, tried])
	current_scene = null
	lvl.queue_free()
	await frames(5)
