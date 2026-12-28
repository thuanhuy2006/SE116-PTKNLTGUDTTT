extends SceneTree

## Foxy đang nhấp nháy vì trúng đòn mà game dừng (cắt cảnh, hội thoại), lia camera, hoặc được hồi đầy máu → không được mất hình.
## godot --headless --fixed-fps 60 --path . --script res://tests/hurt_blink_autotest.gd

var fails := 0
var p: Node3D
var h: Node
var vis: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	fails += int(not ok)
	print(("  OK   " if ok else "  FAIL ") + msg)


## Trúng đòn rồi chờ tới đúng khung hình đang bị ẩn
func hurt_hidden() -> bool:
	h.set("_invuln", 0.0)
	h.call("heal_full")
	await physics_frame
	h.call("damage", 1, p.global_position + Vector3.RIGHT)
	for i in 60:
		await physics_frame
		if not vis.visible:
			return true
	return false


func _run() -> void:
	var lvl: Node3D = load("res://levels/forest/forest_night.tscn").instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	h = p.get_node("Health")
	vis = p.get_node("VisualRoot")
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 90:
		await physics_frame
	check(await hurt_hidden(), "trúng đòn → có nhấp nháy")
	paused = true
	await process_frame
	await process_frame
	check(vis.visible, "game dừng đúng nhịp đang ẩn → Foxy vẫn hiện")
	paused = false
	for i in 90:
		await physics_frame
	check(vis.visible, "chạy tiếp, hết bất tử → hiện")
	check(await hurt_hidden(), "nhấp nháy lần nữa")
	h.call("heal_full")
	check(vis.visible, "hồi đầy máu (checkpoint) đúng nhịp đang ẩn → vẫn hiện")
	check(await hurt_hidden(), "nhấp nháy lần nữa")
	p.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	check(vis.visible, "Foxy bị tắt xử lý → vẫn hiện")
	p.process_mode = Node.PROCESS_MODE_INHERIT
	check(await hurt_hidden(), "nhấp nháy lần nữa")
	p.call("focus_camera_on", p.global_position + Vector3(20, 0, 0), 0.5)
	await physics_frame
	await physics_frame
	var gone := 0
	for i in 120:
		await physics_frame
		gone += int(p.get("cinematic_lock") == true and not vis.visible)
	check(gone == 0, "lia camera: không khung nào mất hình (%d)" % gone)
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)
