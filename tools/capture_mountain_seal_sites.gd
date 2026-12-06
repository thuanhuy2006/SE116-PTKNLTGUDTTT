extends SceneTree

## Chụp ảnh kiểm tra 3 Ấn Ký ngoài trời + Đài Phong Ấn + Cổng Đại Lò Rèn của Map Núi (CẦN renderer, không --headless):
##   godot --path . -s tools/capture_mountain_seal_sites.gd -- <thư mục ra>
## Mỗi khu đặt một Camera3D riêng ở `tâm + CAM_OFFSET` nhìn tâm – đúng góc camera game của Foxy3D (CameraPivot/Camera3D:
## lệch (0; 16,2; 12,9), chúc 50°, FOV 40) – Foxy đứng cạnh để so tỉ lệ, chờ vài khung rồi lưu PNG. Kèm ảnh `<khu>_top`
## nhìn gần thẳng từ trên xuống để đọc bố cục. Chụp thêm Cổng Đại Lò Rèn sau `reveal(true)` (cổng mở) và
## 2 ảnh rộng đầu Tây hàng tường cổng (sông dung nham Tây cổng – kiểm có nhảy vòng qua cổng được không).
## Không ghi gì vào save: tạm xóa "progress_world/cleared_nodes" + điểm lưu rồi trả lại lúc xong.

const SCENE_PATH := "res://levels/mountain/mountain_region.tscn"
const PUZ := "Gameplay/MainPuzzles/"
const CAM_OFFSET := Vector3(0.0, 16.2, 12.9)
const TOP_OFFSET := Vector3(0.0, 30.0, 3.0)
const WAIT_FRAMES := 20
const SHOT_SIZE := Vector2i(1600, 900)

var scene: Node3D
var foxy: Node3D
var cam: Camera3D
var out_dir := ""
var _saved_cleared: Array = []
var _saved_resume: Variant = null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://seal_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(SHOT_SIZE)
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("get_value") and sm.has_method("set_value"):
		_saved_cleared = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
		sm.call("set_value", "progress_world", "cleared_nodes", [])
		_saved_resume = sm.call("get_value", "resume", "checkpoint", null)
		sm.call("set_value", "resume", "checkpoint", null)
	var packed := ResourceLoader.load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Không nạp được " + SCENE_PATH)
		quit(1)
		return
	scene = packed.instantiate() as Node3D
	root.add_child(scene)
	foxy = scene.get_node_or_null("Player") as Node3D
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _pos(path: String) -> Vector3:
	var n := scene.get_node_or_null(PUZ + path) as Node3D
	if n == null:
		push_warning("Thiếu node " + path)
		return Vector3.ZERO
	return n.global_position


func _centroid(paths: Array) -> Vector3:
	var s := Vector3.ZERO
	for p in paths:
		s += _pos(p)
	return s / float(paths.size())


func _run() -> void:
	await _frames(10)
	if foxy != null and "camera_focus_enabled" in foxy:
		foxy.set("camera_focus_enabled", false)
	var hud := scene.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 400.0
	scene.add_child(cam)

	var s1 := _centroid(["Seal1_Site/Seal1_Stake_A", "Seal1_Site/Seal1_Stake_B", "Seal1_Site/Seal1_Stake_C", "Seal1_Site"])
	var s2 := _centroid(["Seal2_Stake_A", "Seal2_Stake_B", "Seal2_Stake_C"])
	var s3 := _centroid(["Seal3_Stake_A", "Seal3_Stake_B", "Seal3_Stake_C", "SealAltar"])
	var fg := _pos("ForgeGate")
	var fw := Vector3(48.0, fg.y, fg.z)

	await _shot("seal1", s1, CAM_OFFSET, s1 + Vector3(-1.5, 0.0, 2.0))
	await _shot("seal1_top", s1, TOP_OFFSET, s1 + Vector3(-1.5, 0.0, 2.0))
	await _shot("seal2", s2, CAM_OFFSET, s2 + Vector3(0.0, 0.0, 5.0))
	await _shot("seal3_altar", s3, CAM_OFFSET, s3 + Vector3(0.0, 0.0, 4.0))
	await _shot("seal3_altar_top", s3, TOP_OFFSET, s3 + Vector3(0.0, 0.0, 4.0))
	await _shot("forge_gate", fg, CAM_OFFSET * 1.3, fg + Vector3(0.0, 0.0, 5.0))
	await _shot("forge_gate_west", fw, CAM_OFFSET * 1.3, fw + Vector3(4.0, 0.0, 4.0))
	await _shot("forge_gate_west_top", fw, TOP_OFFSET * 1.2, fw + Vector3(4.0, 0.0, 4.0))

	var gate := scene.get_node_or_null(PUZ + "ForgeGate")
	if gate != null and gate.has_method("reveal"):
		gate.call("reveal", true)
	await _shot("forge_gate_open", fg, CAM_OFFSET * 1.3, fg + Vector3(0.0, 0.0, 5.0))

	_restore_save()
	print("=== ĐÃ CHỤP XONG: ", out_dir, " ===")
	quit(0)


## Đặt camera ở `center + offset` nhìn `center`, Foxy đứng ở `foxy_at` (rơi xuống đất), chờ rồi lưu PNG.
func _shot(shot_name: String, center: Vector3, offset: Vector3, foxy_at: Vector3) -> void:
	if foxy != null:
		foxy.global_position = foxy_at + Vector3(0.0, 1.5, 0.0)
		if foxy is CharacterBody3D:
			(foxy as CharacterBody3D).velocity = Vector3.ZERO
	cam.look_at_from_position(center + offset, center, Vector3.UP)
	cam.make_current()
	await _frames(WAIT_FRAMES)
	cam.make_current()
	await _frames(3)
	var img := root.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("Ảnh %s: %s (mã %d)" % [shot_name, path, err])


func _restore_save() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "progress_world", "cleared_nodes", _saved_cleared)
		sm.call("set_value", "resume", "checkpoint", _saved_resume)
