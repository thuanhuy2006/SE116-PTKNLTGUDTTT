extends SceneTree

## Chụp ảnh kiểm tra 3 Ấn Ký ngoài trời (Ấn 1 + Mine1Gate, Ấn 2 sông dung nham, Ấn 3 + xưởng rèn đổ nát ForgeRuins)
## + Cổng Đại Lò Rèn (vách đóng / 1 đĩa sáng / mở) của Map Núi (CẦN renderer, không --headless):
##   godot --path . -s tools/capture_mountain_seal_sites.gd -- <thư mục ra> [caves]
## Thêm đối số `caves` → chụp Lõi Nhiệt Đỉnh, nhánh Tây Mỏ Dung Nham, Lõi Cộng Hưởng, khe dung nham Xe Goòng, màn chắn
## cầu bản lề Mỏ 1, màn chắn sông Hang Pha Lê + khe Bia Súng trong mountain_caves.tscn. Đối số `bridges` → chỉ chụp màn
## chắn cột đổ Tầng 1 + cầu Secret02 + màn phía dung nham Secret02 ngoài trời.
## Mỗi khu đặt một Camera3D riêng ở `tâm + CAM_OFFSET` nhìn tâm – đúng góc camera game của Foxy3D (CameraPivot/Camera3D:
## lệch (0; 16,2; 12,9), chúc 50°, FOV 40) – Foxy đứng cạnh để so tỉ lệ, chờ vài khung rồi lưu PNG. Kèm ảnh `<khu>_top`
## nhìn gần thẳng từ trên xuống để đọc bố cục. Cổng Đại Lò Rèn chụp 3 trạng thái: vách đóng, 1 đĩa sáng
## (`set_seal_lit`), cổng mở sau `reveal(true)`.
## Không ghi gì vào save: tạm xóa "progress_world/cleared_nodes" + điểm lưu rồi trả lại lúc xong.

const SCENE_PATH := "res://levels/mountain/mountain_region.tscn"
const CAVES_PATH := "res://levels/mountain/mountain_caves.tscn"
const PUZ := "Gameplay/MainPuzzles/"
const CAM_OFFSET := Vector3(0.0, 16.2, 12.9)
const TOP_OFFSET := Vector3(0.0, 30.0, 3.0)
const WAIT_FRAMES := 20
const SHOT_SIZE := Vector2i(1600, 900)

var scene: Node3D
var foxy: Node3D
var cam: Camera3D
var out_dir := ""
var caves_mode := false
var bridges_mode := false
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
	caves_mode = args.size() > 1 and args[1] == "caves"
	bridges_mode = args.size() > 1 and args[1] == "bridges"
	var packed := ResourceLoader.load(CAVES_PATH if caves_mode else SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Không nạp được scene")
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

	if caves_mode:
		await _run_caves()
	elif bridges_mode:
		await _run_bridges()
	else:
		await _run_region()
	_restore_save()
	print("=== ĐÃ CHỤP XONG: ", out_dir, " ===")
	quit(0)


func _run_region() -> void:
	var s1 := _centroid(["Seal1_Site/Seal1_Stake_A", "Seal1_Site/Seal1_Stake_B", "Seal1_Site/Seal1_Stake_C", "Seal1_Site"])
	var s2 := _centroid(["Seal2_Stake_A", "Seal2_Stake_B", "Seal2_Stake_C"])
	var s3 := _centroid(["Seal3_Stake_A", "Seal3_Stake_B", "Seal3_Stake_C"])
	var ruins := Vector3.ZERO
	var rn := scene.get_node_or_null(PUZ + "ForgeRuins")
	if rn != null and rn.get_child_count() > 0:
		for c in rn.get_children():
			if c is Node3D:
				ruins += (c as Node3D).global_position
		ruins /= float(rn.get_child_count())
	var m1 := _pos("Mine1Gate")
	var fg: Vector3 = scene.get_node(PUZ + "GreatForge").call("gate_transform").origin

	await _shot("seal1", s1, CAM_OFFSET, s1 + Vector3(-1.5, 0.0, 2.0))
	await _shot("seal1_top", s1, TOP_OFFSET, s1 + Vector3(-1.5, 0.0, 2.0))
	await _shot("mine1_gate", m1, CAM_OFFSET * 1.2, m1 + Vector3(0.0, 0.0, 6.0))
	await _shot("seal2", s2, CAM_OFFSET, s2 + Vector3(0.0, 0.0, 5.0))
	await _shot("seal2_top", s2, TOP_OFFSET, s2 + Vector3(0.0, 0.0, 5.0))
	await _shot("seal3", s3, CAM_OFFSET, s3 + Vector3(0.0, 0.0, 4.0))
	await _shot("seal3_top", s3, TOP_OFFSET, s3 + Vector3(0.0, 0.0, 4.0))
	await _shot("forge_ruins", ruins, CAM_OFFSET * 1.3, ruins + Vector3(0.0, 0.0, 6.0))
	await _shot("forge_ruins_top", ruins, TOP_OFFSET * 1.3, ruins + Vector3(0.0, 0.0, 6.0))
	var gate := scene.get_node_or_null(PUZ + "GreatForge")
	var gcam := Vector3(0.0, 8.5, 18.0)
	await _shot("forge_gate_closed", fg + Vector3(0, 0, 0.15), gcam, fg + Vector3(0.0, 0.0, 9.0))
	await _shot("forge_gate_top", fg, TOP_OFFSET, fg + Vector3(0.0, 0.0, 9.0))
	if gate != null and gate.has_method("set_seal_lit"):
		gate.call("set_seal_lit", 0, true)
	await _shot("forge_gate_1lit", fg + Vector3(0, 0, 0.15), gcam, fg + Vector3(0.0, 0.0, 9.0))
	if gate != null and gate.has_method("set_seal_lit"):
		gate.call("set_seal_lit", 1, true)
		gate.call("set_seal_lit", 2, true)
	if gate != null and gate.has_method("reveal"):
		gate.call("reveal", true)
	await _frames(200)
	await _shot("forge_gate_open", fg + Vector3(0, 0, 0.15), gcam, fg + Vector3(0.0, 0.0, 9.0))


## Khe 15 m của cột đổ Tầng 1 và cầu bản lề Secret02 (ngoài trời): cầu còn dựng rồi đã hạ.
func _run_bridges() -> void:
	var pillar := scene.get_node_or_null("Gameplay/MainPuzzles/MountainTopplePillar_NW") as Node3D
	var nw := _pos("MountainTopplePillar_NW")
	await _shot("nw_pillar", nw + Vector3(0.0, 0.0, -6.0), CAM_OFFSET * 1.5, nw + Vector3(3.0, 0.0, 2.0))
	if pillar != null:
		pillar.call("_apply_toppled", true)
		await _shot("nw_pillar_down", nw + Vector3(0.0, 0.0, -7.0), CAM_OFFSET * 1.5, nw + Vector3(3.0, 0.0, 2.0))
	var s2n := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_HammerAndGunChasmTarget/Secret02_HingedRamp") as Node3D
	if s2n != null:
		var s2 := Vector3(68.0, 31.0, -5.0)
		await _shot("secret02", s2, CAM_OFFSET * 1.5, Vector3(57.5, 31.0, -2.5))
		s2n.call("_apply_dropped", true)
		await _shot("secret02_down", s2, CAM_OFFSET * 1.5, Vector3(57.5, 31.0, -2.5))
	var s2b := Vector3(86.2, 31.0, -5.0)
	await _shot("secret02_lava", s2b, CAM_OFFSET * 1.3, s2b + Vector3(-3.5, 0.0, 2.0))


func _run_caves() -> void:
	var cave := scene.get_node_or_null("Gameplay/Cave3_MagmaMine") as Node3D
	var core := Vector3(153.0, 9.0, -100.0)
	var src := cave.get_node_or_null("CoreFlame_Source") as Node3D if cave != null else null
	if src != null:
		core = Vector3(153.0, src.global_position.y, -100.0)
	await _shot("core_flame", core, CAM_OFFSET, core + Vector3(-5.0, 0.0, 3.0))
	await _shot("core_flame_top", core, TOP_OFFSET, core + Vector3(-5.0, 0.0, 3.0))
	var wb := Vector3(141.5, core.y, -96.0)
	await _shot("west_branch", wb, CAM_OFFSET, wb + Vector3(0.0, 0.0, 2.0))
	await _shot("west_branch_top", wb, TOP_OFFSET * 1.3, wb + Vector3(0.0, 0.0, 2.0))
	# Lõi Cộng Hưởng (Hang Pha Lê): rương giữa bệ đá + 2 trụ pha lê + Bệ Thu
	var res := Vector3(36.0, 11.0, -78.0)
	await _shot("resonance_core", res, CAM_OFFSET * 1.3, res + Vector3(-4.0, 0.0, 4.0))
	# Khe dung nham trước khu Xe Goòng (cầu bản lề chưa hạ / đã hạ) + đường ray trên bờ Tây
	var rail := Vector3(191.0, 3.0, -86.0)
	await _shot("rail_lava", rail, CAM_OFFSET * 1.5, Vector3(201.5, 3.0, -86.0))
	var rail_ramp := scene.get_node_or_null("Gameplay/Cave3_MagmaMine/Magma_RailRamp")
	if rail_ramp != null:
		rail_ramp.call("_apply_dropped", true)
		await _shot("rail_lava_down", rail, CAM_OFFSET * 1.5, Vector3(201.5, 3.0, -86.0))
		await _shot("rail_on_bridge", Vector3(191.0, 4.5, -84.5), CAM_OFFSET, Vector3(191.0, 4.5, -84.5))
	var west_rail := Vector3(181.0, 3.0, -90.0)
	await _shot("rail_west_bank", west_rail, CAM_OFFSET, west_rail + Vector3(0.6, 0.0, 4.5))
	# Suối ngầm 15 m + cầu bản lề Mỏ 1
	var se1 := Vector3(-181.0, 3.0, -54.0)
	await _shot("mine1_stream", se1, CAM_OFFSET * 1.5, Vector3(-170.0, 3.0, -52.5))
	var se1_ramp := scene.get_node_or_null("Gameplay/Cave1_Mine1/MountainHingedRamp_SE1")
	if se1_ramp != null:
		se1_ramp.call("_apply_dropped", true)
		await _shot("mine1_stream_down", se1, CAM_OFFSET * 1.5, Vector3(-181.0, 4.5, -54.0))
	# Sông giữa Hang Pha Lê + khe dung nham trước Bia Súng (nhánh Tây Mỏ Dung Nham)
	var cry := Vector3(-11.0, 3.0, -59.5)
	await _shot("crystal_mid", cry, CAM_OFFSET * 1.5, cry + Vector3(9.0, 0.0, 2.0))
	var gun := Vector3(144.5, 3.0, -71.5)
	await _shot("gun_slot", gun, CAM_OFFSET, gun + Vector3(0.0, 0.0, 4.0))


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
