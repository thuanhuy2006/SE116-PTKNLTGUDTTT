extends SceneTree

## Phòng Pharaoh + Hỏa Long không phình lại: số tam giác, số khối phải vẽ, đèn không chiếu lên hiệu ứng; và cả dự án không
## dùng quả cầu mặc định của Godot (64 × 32 = 4.224 tam giác) làm hạt bay.
##   godot --headless --fixed-fps 60 --path . --script res://tests/boss_room_perf_autotest.gd

const FlashLight := preload("res://components/perf/flash_light.gd")
const Warm := preload("res://components/perf/shader_warmup.gd")
const PHARAOH := "res://levels/desert/pyramid_boss_room.tscn"
const DRAGON := "res://levels/mountain/mountain_boss.tscn"

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func tris(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3 if mesh != null else 0


## Hạt + MultiMesh đang hiện: số tam giác nặng nhất của một vật
func heaviest(room: Node) -> Array:
	var best := [0, ""]
	for g: Node in room.find_children("*", "GeometryInstance3D", true, false):
		var n := 0
		if g is CPUParticles3D:
			n = tris(g.mesh) * g.amount
		elif g is MultiMeshInstance3D and g.multimesh != null and g.is_visible_in_tree():
			n = tris(g.multimesh.mesh) * g.multimesh.instance_count
		if n > best[0]:
			best = [n, String(g.name)]
	return best


func scan_spheres(dir: String, bad: PackedStringArray) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not (dir == "res://" and d in ["tools", "tests", "docs"]):
			scan_spheres(dir.path_join(d), bad)
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		var lines := FileAccess.get_file_as_string(dir.path_join(f)).split("\n")
		for i in lines.size():
			if not lines[i].contains("SphereMesh.new()"):
				continue
			var near := "\n".join(lines.slice(maxi(0, i - 22), i + 22))
			if not (near.contains("Particles3D") or near.contains("MultiMesh")):
				continue
			if not "\n".join(lines.slice(i, i + 10)).contains("radial_segments"):
				bad.append("%s:%d" % [f, i + 1])


func open_room(path: String) -> Node:
	change_scene_to_file(path)
	await frames(20)
	return current_scene


func check_lights(room: Node, title: String) -> void:
	var lamps: Array = room.find_children("*", "OmniLight3D", true, false)
	check(lamps.size() > 0 and lamps.all(func(l: OmniLight3D) -> bool: return l.light_cull_mask & 1 == 0), "%s: %d đèn không chiếu lớp hiệu ứng" % [title, lamps.size()])
	var fx := MeshInstance3D.new()
	fx.mesh = BoxMesh.new()
	room.add_child(fx)
	check(not FlashLight.is_marked(fx), "%s: hiệu ứng sinh giữa trận không nhận đèn" % title)
	fx.free()
	var flash := OmniLight3D.new()
	room.add_child(flash)
	check(flash.light_cull_mask == FlashLight.LAYER, "%s: đèn chớp chiếu lớp đã đánh dấu" % title)
	flash.free()
	var skins: Array = room.player.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.skin != null)
	check(skins.size() > 0 and skins.all(FlashLight.is_marked), "%s: Foxy vẫn nhận đèn" % title)
	var boss: Node = get_first_node_in_group("boss")
	check(boss != null and boss.find_children("*", "MeshInstance3D", true, false).any(FlashLight.is_marked), "%s: Boss vẫn nhận đèn" % title)


func _run() -> void:
	var bad := PackedStringArray()
	scan_spheres("res://", bad)
	check(bad.is_empty(), "hạt bay không dùng quả cầu mặc định %s" % [bad])

	var room := await open_room(DRAGON)
	var h := heaviest(room)
	check(h[0] < 260000, "Hỏa Long: hạt / mây nặng nhất %d tam giác (%s)" % h)
	var embers: CPUParticles3D = room.get_node("Environment/Embers")
	check(tris(embers.mesh) <= 60 and embers.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "tàn lửa: %d tam giác / hạt, không đổ bóng" % tris(embers.mesh))
	check_lights(room, "Hỏa Long")
	var floor_mesh: MeshInstance3D = room.get_node("Arena/ArenaFloor/FloorMesh")
	check(floor_mesh.layers & FlashLight.LAYER != 0 and floor_mesh.layers & FlashLight.PLACED == 0, "sàn nhận chớp lửa nhưng bỏ qua đèn dung nham nằm dưới sàn")
	check(room.get_node("Backdrop/LavaGlow").light_cull_mask == FlashLight.PLACED, "đèn đặt sẵn chỉ chiếu đồ đạc trong phòng")

	room = await open_room(PHARAOH)
	check_lights(room, "Pharaoh")
	check(FlashLight.is_marked(room.get_node("Architecture/ArenaFloor/Mesh")), "sàn Pharaoh vẫn nhận ánh đuốc")
	for path: String in ["Architecture/WallColumns", "Architecture/NorthVaultColumns", "Architecture/Weathering", "Architecture/SunkenChasm"]:
		var n := room.get_node(path).find_children("*", "MeshInstance3D", true, false).size()
		check(n > 0 and n <= 22, "%s: còn %d khối phải vẽ" % [path.get_file(), n])
	var we: WorldEnvironment = room.get_node("Environment/WorldEnvironment")
	var calm: float = we.environment.ambient_light_energy
	var ctrl: Node = room.find_children("*", "PyramidBossRoomController", true, false)[0]
	ctrl._apply_room_lighting(true)
	await frames(80)
	ctrl._apply_room_lighting(false)
	await frames(80)
	check(is_equal_approx(we.environment.ambient_light_energy, calm), "đổi giai đoạn rồi trở lại: ánh sáng nền về đúng mức của phòng (%.2f / %.2f)" % [we.environment.ambient_light_energy, calm])
	check(room.get_node("Architecture/WallColumns").find_children("*", "CollisionShape3D", true, false).size() == 18, "cột vẫn chắn đường như cũ")

	# --- màn tải: vật luôn nằm trong ánh đuốc chỉ cần bản có đèn
	var w: Node = Warm.new()
	room.add_child(w)
	w._collect(room)
	var only_lit: int = w._items.filter(func(it: Dictionary) -> bool: return it.get("omni", false) and not it.get("plain", true)).size()
	check(only_lit >= 6, "%d vật liệu của phòng chỉ vẽ trước bản có đèn" % only_lit)
	# Bóng mặt trời: phần đứng yên vẽ bóng bằng MỘT khối, không phải từng mảnh
	var own := 0
	for m: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh != null and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			own += m.mesh.get_surface_count()
	check(own <= 190, "mảnh tự vẽ bóng mặt trời: %d (≤ 190, trước 330)" % own)
	var proxy := room.get_node_or_null("ShadowProxy") as MeshInstance3D
	check(proxy != null and proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and proxy.mesh.get_surface_count() <= 2, "một khối vô hình đổ bóng thay phần đứng yên")
	for path: String in ["Architecture/WallSouth_2", "Architecture/WallColumns/WallCol_EastTomb_S", "Architecture/EntranceDoubleDoors"]:
		var keeps := room.get_node(path).find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		check(keeps, "%s (mờ đi / di chuyển) vẫn tự đổ bóng" % path.get_file())

	# Trụ Hồi Máu mọc giữa trận: vẫn nhận ánh đuốc, và bản có đèn của nó đã vẽ trước
	var pillar: Node3D = load("res://entities/enemies/desert/tomb_healing_pillar.gd").new()
	room.add_child(pillar)
	var stones: Array = pillar.find_children("*", "MeshInstance3D", true, false).filter(FlashLight.is_marked)
	check(stones.size() > 0, "Trụ Hồi Máu nhận ánh đuốc (%d mảnh)" % stones.size())
	var ready := {}
	for it: Dictionary in w._items:
		if it.get("omni", false):
			ready[it.mat.shader if it.mat is ShaderMaterial else it.mat] = true
	var cold := 0   # so theo thứ trụ đang DÙNG (shader tan rã), không phải vật liệu gốc trong .glb
	for m: MeshInstance3D in stones:
		for i in m.mesh.get_surface_count():
			cold += int(not ready.has((m.get_active_material(i) as ShaderMaterial).shader))
	check(cold == 0, "Trụ Hồi Máu: vật liệu có đèn đã vẽ trước (thiếu %d)" % cold)
	pillar.free()
	w.free()
	print("KẾT QUẢ: %d FAIL" % fails)
	quit(1 if fails > 0 else 0)
