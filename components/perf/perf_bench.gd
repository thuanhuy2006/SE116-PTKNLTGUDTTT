class_name PerfBench
extends Node

## Đo hiệu năng tự động trên máy thật (PROCESS.md A5): `?bench=<số map>` trên URL bản web (hoặc `-- bench=<số>`),
## tùy chọn `&q=0|1|2` ép mức đồ họa (không lưu vào save). GameManager thêm node này vào /root lúc khởi động.
## Vào thẳng map (bỏ menu, không lời thoại – meta `no_dialogue`), Foxy bất tử, khóa điều khiển (`cinematic_lock` –
## nút cảm ứng ẩn, chạm / bàn phím không làm Foxy chạy) đứng ở điểm xuất phát. Mỗi bước đo theo CẶP: đo nguyên trạng
## ngay trước rồi đo khi đã đổi (điện thoại dao động mạnh theo thời gian – so với 1 lần đo gốc đầu tiên thì sai).
## Mỗi lần đo tách: script (_process), khối vật lý (_physics_process + Jolt, số bước / khung), CPU vẽ, draw call.
## Kết quả: console + bảng trên màn hình + `document.title` (đọc qua adb:
## `adb forward tcp:9222 localabstract:chrome_devtools_remote` rồi `curl localhost:9222/json/list`).

const SETTLE := 2.0
const MEASURE := 4.0

var map_index := 0
var quality := -1
var _lines: PackedStringArray = []
var _label: Label

var _scene: Node
var _foxy: Node
var _scale0 := 1.0
var _parts: Array[Node3D] = []
var _groups: Array[Node3D] = []
var _saved_modes := {}
var _saved := {}
var _ticks0 := 60
var _nocap := false

# --- đo trong khung (ghi bởi 2 node mốc _Edge chạy đầu / cuối mọi _process của cây) ---
var _recording := false
var _frame_t := 0          # usec lúc bắt đầu _process khung trước
var _proc_t0 := 0
var _phys_t0 := 0
var _phys_open := false
var _ticks := 0
var _ticks_frame := 0
var _acc_script := 0.0
var _acc_phys := 0.0
var _frame_ms: PackedFloat32Array = []
## Bản ghi từng khung khi `_rec_frames`: [thời gian khung, vật lý, số bước, script, vẽ CPU] (ms)
var _rec_frames := false
var _frames: Array = []
var _cur_phys := 0.0
var _cur_ticks := 0
var _cur_script := 0.0
## `walk=1`: Foxy tự chạy vòng tròn (bán kính `WALK_R` m, `WALK_SPEED` m/s) quanh chỗ đứng – lộ các việc chỉ chạy khi
## di chuyển (chọn lại ô cây, dò vật che, quái thức dậy, camera bám)
const WALK_R := 7.0
const WALK_SPEED := 5.5
var _walk := false
var _walk_c := Vector3.ZERO
var _walk_a := 0.0


## Mốc thời gian: node chạy ĐẦU (first) hoặc CUỐI mọi _process / _physics_process của cây
class _Edge extends Node:
	var bench: PerfBench
	var first := true

	func _init(b: PerfBench, is_first: bool) -> void:
		bench = b
		first = is_first
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -1000000 if is_first else 1000000
		process_physics_priority = -1000000 if is_first else 1000000

	func _process(_d: float) -> void:
		bench._edge_process(first)

	func _physics_process(_d: float) -> void:
		if first:
			bench._edge_physics()
		else:
			bench._edge_physics_end()


static func requested_map() -> int:
	var v := _param("bench")
	return int(v) if v.is_valid_int() else -1


static var _param_cache := {}   # bản web đọc tham số qua JavaScript (~0,3 ms / lần) – đọc lại mỗi bước vật lý thì hỏng số đo


static func _param(key: String) -> String:
	if not _param_cache.has(key):
		_param_cache[key] = _read_param(key)
	return _param_cache[key]


static func _read_param(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('%s') || ''" % key, true)
		return str(v) if v != null else ""
	return ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_meta("no_dialogue", true)
	if not OS.has_feature("web"):   # máy tính: cửa sổ đo không giành bàn phím, nằm ngoài màn hình (khỏi phiền người đang dùng máy)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-6000, 100))
	if _param("nocap") != "":   # `nocap=1`: bỏ khóa FPS (điện thoại khóa 30) – đo được giới hạn thật
		_nocap = true
	if _param("lights") != "":   # `lights=1`: giữ đèn điểm ở điện thoại mức Thấp (so với khi tắt)
		get_tree().set_meta("keep_point_lights", true)
	if _param("missmat") != "" and not OS.has_feature("web"):
		get_tree().set_meta("warmup_keys", true)
	if _param("wprof") != "":   # `wprof=<chuỗi>`: vẽ trước từng mục một, in mục có mô tả chứa chuỗi đó
		load("res://components/perf/shader_warmup.gd").set("opt_profile", true)
	if _param("leafkeep").is_valid_int():   # tán lá điện thoại: giữ 1 / N lá (ForestTree.MOBILE_KEEP)
		get_tree().set_meta("leaf_keep", int(_param("leafkeep")))
	if _param("nocore") != "":   # `nocore=1`: tán điện thoại không có lõi đặc (ForestTree.core_mesh)
		get_tree().set_meta("no_leaf_core", true)
	if _param("nobark") != "":   # `nobark=1`: thân cây điện thoại giữ vật liệu đầy đủ
		get_tree().set_meta("no_bark_lite", true)
	if _param("nosort") != "":   # `nosort=1`: cây gộp không xếp gần → xa
		get_tree().set_meta("no_tree_sort", true)
	if _param("leafgrow").is_valid_float():   # tán lá điện thoại: phóng lá ×x (ForestTree.MOBILE_GROW)
		get_tree().set_meta("leaf_grow", float(_param("leafgrow")))
	if _param("nolite") != "":   # `nolite=1`: tán lá điện thoại giữ shader đầy đủ (so với bản không tính đèn)
		get_tree().set_meta("no_leaf_lite", true)
	if _param("mistlite").is_valid_int():   # `mistlite=0|1`: ép sương đầy đủ / bản nhẹ (MistLite)
		load("res://components/fx/mist_lite.gd").set("force", int(_param("mistlite")))
	if _param("terrainlite").is_valid_int():   # `terrainlite=0|1`: ép shader mặt đất đầy đủ / bản nhẹ
		load("res://components/terrain/forest_terrain.gd").set("lite_force", int(_param("terrainlite")))
	if _param("nomerge") != "":   # `nomerge=1`: không gộp mesh (MeshMerge) – so với khi chưa gộp
		get_tree().set_meta("no_mesh_merge", true)
	var q := _param("q")
	quality = int(q) if q.is_valid_int() else -1
	var layer := CanvasLayer.new()
	layer.layer = 121
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12, 40)
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color(1, 1, 0.7))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_label)
	add_child(_Edge.new(self, true))
	add_child(_Edge.new(self, false))
	_run.call_deferred()


## Thời gian _physics_process của các node (từ node đầu tới node cuối) trong lượt đo – phần còn lại của "vật lý" là bước
## Jolt, tín hiệu va chạm (flush), tín hiệu process_frame
var _phys_nodes_acc := 0.0
var _phys_step_t0 := 0


func _edge_physics_end() -> void:
	if _recording and _phys_step_t0 > 0:
		_phys_nodes_acc += (Time.get_ticks_usec() - _phys_step_t0) / 1000.0


func _edge_physics() -> void:
	_phys_step_t0 = Time.get_ticks_usec()
	if not _recording:
		return
	if not _phys_open:
		_phys_open = true
		_phys_t0 = Time.get_ticks_usec()
	_ticks += 1
	_ticks_frame += 1


func _edge_process(first: bool) -> void:
	var now := Time.get_ticks_usec()
	if first:
		var phys := (now - _phys_t0) / 1000.0 if _phys_open else 0.0
		if _recording:
			if _frame_t > 0:
				_frame_ms.append((now - _frame_t) / 1000.0)
				if _rec_frames:
					_frames.append([(now - _frame_t) / 1000.0, _cur_phys, _cur_ticks, _cur_script,
						RenderingServer.viewport_get_measured_render_time_cpu(get_tree().root.get_viewport_rid()),
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
					_added.append(_added_frame.duplicate())
					_added_frame.clear()
			_acc_phys += phys
		_cur_phys = phys
		_cur_ticks = _ticks_frame
		_ticks_frame = 0
		_phys_open = false
		_frame_t = now
		_proc_t0 = now
	elif _recording:
		_acc_script += (now - _proc_t0) / 1000.0
		_cur_script = (now - _proc_t0) / 1000.0


var _ready_cost: Array = []   # [ms, tên] – `loadprof=1`
var _ready_last := 0
var _ready_sum := {}
var _ready_cnt := {}


## `loadprof=1`: mỗi node vừa vào cây → nghe tín hiệu `ready` của nó; thời gian giữa 2 lần `ready` liên tiếp ≈ _ready của
## node sau (các con đã xong trước) – gán cho node đó
## Cũng đo lúc VÀO CÂY: `node_added` phát ngay sau khi node vào cây (thứ tự trước – sau), khoảng giữa 2 sự kiện liên tiếp
## (vào cây / ready) ≈ việc của node này lúc vào cây (đăng ký vào renderer, thân vật lý…) – gộp theo lớp / script
var _enter_sum := {}
var _enter_top: Array = []
var _enter_cnt := {}


func _on_load_node_added(n: Node) -> void:
	n.ready.connect(_on_load_node_ready.bind(n), CONNECT_ONE_SHOT)
	var now := Time.get_ticks_usec()
	var gm := get_node_or_null("/root/GameManager")
	var tr: Array = gm.get("loading_trace") if gm != null else []
	if not tr.is_empty() and str(tr[-1][1]) == "tạo node" and _ready_last > 0:
		var key := (n.get_script() as Script).resource_path.get_file() if n.get_script() != null else n.get_class()
		var edt := (now - _ready_last) / 1000.0
		_enter_sum[key] = float(_enter_sum.get(key, 0.0)) + edt
		_enter_cnt[key] = int(_enter_cnt.get(key, 0)) + 1
		if edt >= 8.0:
			var pth := str(n.name)
			var par := n.get_parent()
			for k in 3:
				if par == null:
					break
				pth = str(par.name) + "/" + pth
				par = par.get_parent()
			_enter_top.append([int(edt), pth])
	_ready_last = now


func _on_load_node_ready(n: Node) -> void:
	var now := Time.get_ticks_usec()
	var gm := get_node_or_null("/root/GameManager")
	var tr: Array = gm.get("loading_trace") if gm != null else []
	if tr.is_empty() or str(tr[-1][1]) != "tạo node":   # chỉ đo trong lúc các node của màn chạy _ready
		_ready_last = now
		return
	if _ready_last > 0:
		var dt := (now - _ready_last) / 1000.0
		# gộp theo script (không script: theo lớp) – nhiều node nhỏ (cây, đồ trang trí) cộng lại mới thấy
		var key := (n.get_script() as Script).resource_path.get_file() if n.get_script() != null else n.get_class()
		_ready_sum[key] = float(_ready_sum.get(key, 0.0)) + dt
		_ready_cnt[key] = int(_ready_cnt.get(key, 0)) + 1
		if dt >= 5:
			var nm := str(n.name)
			if n.get_script() != null:
				nm += "(" + str((n.get_script() as Script).resource_path.get_file()) + ")"
			if n.get_parent() != null:
				nm = str(n.get_parent().name) + "/" + nm
			_ready_cost.append([int(dt), nm])
	_ready_last = now


func _out(line: String) -> void:
	print("BENCH ", line)
	_lines.append(line)
	_label.text = "\n".join(_lines)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.title = %s" % JSON.stringify("BENCH|" + " ; ".join(_lines)))


func _wait(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _run() -> void:
	for i in 30:
		await get_tree().process_frame
	var tree := get_tree()
	var sm := get_node_or_null("/root/SettingsManager")
	if quality >= 0 and sm != null:
		# đặt thẳng, không qua set_graphics_quality → không ghi vào save của người chơi
		sm.set("graphics_quality", clampi(quality, 0, 2))
		sm.call("_apply_graphics_global")
	var gm := get_node_or_null("/root/GameManager")
	var levels: Array = gm.get("LEVELS")
	if map_index < 0 or map_index >= levels.size():
		_out("map %d không có" % map_index)
		return
	gm.set("current_level", map_index)
	_pick_mobs()
	var t0 := Time.get_ticks_msec()
	# `boss=1`: vào màn boss của map (rỗng → map)
	var path := str(levels[map_index]["scene"])
	if _param("boss") != "" and str(levels[map_index].get("boss", "")) != "":
		path = str(levels[map_index]["boss"])
	var parts: Array = levels[map_index].get("parts", [])
	if _param("part").is_valid_int() and int(_param("part")) < parts.size():   # `part=<i>`: scene phụ của map (hang Núi: part=0)
		path = str(parts[int(_param("part"))])
	if _param("nostrip") != "":   # `nostrip=1`: cây điện thoại giữ node hình (ForestTree._strip_visuals) – so sánh
		tree.set_meta(&"no_tree_strip", true)
	if _param("rectcol") != "":   # `rectcol=1`: va chạm mặt đất dạng lưới chữ nhật như cũ (không đệm vuông)
		ForestTerrain.square_collision = false
	if _param("bg") != "":   # `bg=1|0`: vẽ dần phần shader còn lại trong lúc chơi (mặc định tắt – chỉ biên dịch khi vật hiện ra)
		ShaderWarmup.opt_background = _param("bg") != "0"
	if _param("pnow") != "":   # `pnow=0|1`: hiệu ứng chiêu của Foxy vẽ ở màn tải (mặc định bật) hay chờ lúc dùng lần đầu
		ShaderWarmup.opt_player_now = _param("pnow") != "0"
	if _param("nowarm") != "":   # `nowarm=1`: bỏ vẽ trước shader (Level._warmup) – đo phần còn lại của thời gian vào màn
		tree.set_meta(&"no_warmup", true)
	if _param("loadprof") != "":   # `loadprof=1`: đo _ready từng node lúc vào màn, in các node lâu nhất
		tree.node_added.connect(_on_load_node_added)
		tree.set_meta(&"occ_prof", true)
	if gm != null:
		gm.call("change_scene_with_loading", path)
	var limit := Time.get_ticks_msec() + 900000
	while Time.get_ticks_msec() < limit:
		if tree.current_scene is Level and not (gm != null and bool(gm.call("is_loading_open"))):
			break
		await tree.process_frame
	_scene = tree.current_scene
	_foxy = _scene.get("player")
	if _foxy != null:
		_foxy.set("cinematic_lock", true)
		var hp := _foxy.get_node_or_null("Health")
		if hp != null:
			hp.set("immune", true)
		var at := _param("at")   # `at=<tên node>` (vd Checkpoint05) hoặc `at=<x>,<z>`: đứng ở chỗ khác thay chỗ bắt đầu
		if at != "":
			var spot := Vector3.INF
			var named := _scene.find_child(at, true, false) as Node3D
			if named != null:
				spot = named.global_position + Vector3(0.0, 0.0, 2.5)
			elif at.split(",").size() == 2:
				spot = Vector3(float(at.split(",")[0]), 0.0, float(at.split(",")[1]))
			if spot != Vector3.INF:
				var q := PhysicsRayQueryParameters3D.create(Vector3(spot.x, spot.y + 30.0, spot.z), Vector3(spot.x, spot.y - 40.0, spot.z), 1)
				q.exclude = [(_foxy as CollisionObject3D).get_rid()]
				var hit := (_foxy as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
				(_foxy as Node3D).global_position = (hit.position as Vector3) + Vector3(0, 0.1, 0) if hit else spot
				await _wait(1.0)
	if _param("night") != "":   # `night=1`: đổi sang đêm (cùng `at=` trong Rừng trăng)
		var dn := get_node_or_null(^"/root/DayNight")
		if dn != null:
			dn.call("set_night", true)
			await _wait(3.0)
	if _param("snap") != "" and not OS.has_feature("web"):   # `snap=<file.png>`: chụp 1 ảnh chỗ đang đứng rồi thoát
		_label.visible = false
		await _wait(1.0)
		get_viewport().get_texture().get_image().save_png(_param("snap"))
		get_tree().quit()
		return
	if _nocap:
		Engine.max_fps = 0
	if _param("cap").is_valid_int():   # `cap=<n>`: khóa FPS ở n (thử 45 trên điện thoại)
		Engine.max_fps = int(_param("cap"))
	if _param("hz").is_valid_int():   # `hz=<n>`: số bước vật lý / giây (điện thoại mặc định 30)
		Engine.physics_ticks_per_second = int(_param("hz"))
	if _param("nohl") != "" and _foxy != null:   # `nohl=1`: tắt viền sáng vật tương tác (InteractHighlight)
		var ih := (_foxy as Node).get_node_or_null("InteractHighlight")
		if ih != null:
			ih.process_mode = Node.PROCESS_MODE_DISABLED
	if _param("interp") != "":   # `interp=1|0`: bật / tắt nội suy vật lý (vật lý 30 Hz mà khung hình cao hơn vẫn mượt)
		get_tree().physics_interpolation = _param("interp") != "0"
	if _param("walk") != "" and _foxy != null:
		_walk = true
		_walk_c = (_foxy as Node3D).global_position - Vector3(WALK_R, 0.0, 0.0)
	for hn in _param("hidenode").split("+", false):   # `hidenode=A+B`: ẩn các node đó (tìm trong cả cây) suốt lượt đo
		var hnode := get_tree().root.find_child(hn, true, false)
		if hnode is CanvasLayer:
			(hnode as CanvasLayer).visible = false
		elif hnode is Node3D or hnode is CanvasItem:
			hnode.set("visible", false)
	if _param("mtest") != "":   # `mtest=1`: đặt vật liệu thử cạnh Foxy (trong tầm đèn checkpoint), đo khung vẽ đầu
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		var cat: Array = load("res://data/perf/runtime_materials.tres").get("materials")
		var tests := {"mẫu3": cat[3], "new": null}
		for tname: String in ["mẫu3", "new", "new2"]:
			var tm: StandardMaterial3D = tests.get(tname)
			if tm == null:
				tm = StandardMaterial3D.new()
				tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				tm.albedo_color = Color(0.86, 0.82, 0.74, 0.52)
			var mi := MeshInstance3D.new()
			var sph := SphereMesh.new()
			mi.mesh = sph
			mi.material_override = tm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			get_tree().current_scene.add_child(mi)
			mi.global_position = pl.global_position + Vector3(0.8, 0.6, 0.5)
			var tm0 := Time.get_ticks_usec()
			await get_tree().process_frame
			await get_tree().process_frame
			_out("thử vật liệu %s: %.0f ms" % [tname, (Time.get_ticks_usec() - tm0) / 1000.0])
			mi.queue_free()
			await get_tree().process_frame
	if _param("wprof") != "":
		var st: Dictionary = load("res://components/perf/shader_warmup.gd").get("last_stats")
		var hits := []
		var prof: Array = st.get("profile", []).duplicate()
		prof.sort_custom(func(x: Variant, y: Variant) -> bool: return float(x[0]) > float(y[0]))
		var sum := 0.0
		for e: Variant in prof:
			sum += float(e[0])
			if str(e[1]).contains(_param("wprof")):
				hits.append("%.0fms %s" % [float(e[0]), str(e[1])])
		_out("vẽ trước: tổng các mục %.0f ms / %d mục" % [sum, prof.size()])
		_out("vẽ trước có '%s': %d mục · %s" % [_param("wprof"), hits.size(), " | ".join(hits.slice(0, 40))])
	if _param("wcheck") != "":   # `wcheck=<tên node>`: vật liệu của node đó (và con) có nằm trong danh sách đã vẽ trước?
		var kept := {}
		for arr: Variant in (load("res://components/perf/shader_warmup.gd").get("_keep") as Dictionary).values():
			for km: Variant in arr:
				kept[km] = true
		var wn := get_tree().current_scene.find_child(_param("wcheck"), true, false)
		var rep := []
		if wn:
			for g in wn.find_children("*", "GeometryInstance3D", true, false):
				var ms := []
				if g is CPUParticles3D and (g as CPUParticles3D).mesh:
					ms.append((g as CPUParticles3D).mesh.surface_get_material(0))
				elif g is MeshInstance3D and (g as MeshInstance3D).mesh:
					ms.append((g as MeshInstance3D).get_active_material(0))
				for mm: Variant in ms:
					rep.append("%s:%s" % [g.name, "có" if kept.has(mm) else "THIẾU"])
		_out("vẽ trước %s: %s (giữ %d vật liệu)" % [_param("wcheck"), ", ".join(rep), kept.size()])
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		var ls := []
		for l in get_tree().current_scene.find_children("*", "Light3D", true, false):
			var d := (l as Node3D).global_position.distance_to(pl.global_position) if pl else -1.0
			if l is DirectionalLight3D or d < 30.0:
				ls.append("%s/%s %s d%.0f r%.0f bóng%s hiện%s" % [l.get_parent().name, l.name, l.get_class(), d,
					(l as OmniLight3D).omni_range if l is OmniLight3D else 0.0, (l as Light3D).shadow_enabled,
					(l as Light3D).is_visible_in_tree()])
		_out("đèn gần Foxy: " + " ; ".join(ls))
	if _param("off") != "":   # `off=<tên node>`: tắt xử lý node đó suốt lượt đo (tìm nguồn giật)
		var off_n := get_tree().current_scene.find_child(_param("off"), true, false)
		if off_n:
			off_n.process_mode = Node.PROCESS_MODE_DISABLED
	if _param("noenemy") != "":   # `noenemy=1`: dừng mọi quái suốt lượt đo (tìm nguồn giật)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			_set_disabled(e, true)
	if _param("touchvis") != "":   # `touchvis=1`: hiện nút cảm ứng suốt lượt đo (như lúc chơi thật trên điện thoại)
		var tc := get_tree().root.find_child("TouchControls", true, false) as CanvasItem
		if tc != null:
			tc.visible = true
	if _param("hud") != "":   # `hud=1`: phần tử 2D đang hiện – vật liệu shader, phần tử to (≥ 15% màn), _draw riêng
		var vp := get_viewport().get_visible_rect().size
		var rows := []
		for c in get_tree().root.find_children("*", "CanvasItem", true, false):
			var ci := c as CanvasItem
			if not ci.is_visible_in_tree() or ci.get_parent() == _label.get_parent():
				continue
			var notes := []
			var mat := ci.material
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
				notes.append("shader " + (mat as ShaderMaterial).shader.resource_path.get_file())
			var area := 0.0
			if ci is Control:
				var r := (ci as Control).get_global_rect()
				area = r.size.x * r.size.y / maxf(1.0, vp.x * vp.y)
				if area >= 0.15:
					notes.append("%.0f%% màn" % (area * 100.0))
			var scr := ci.get_script() as Script
			if scr != null and ci.has_method("_draw"):
				notes.append("_draw " + scr.resource_path.get_file())
			var a := ci.modulate.a * ci.self_modulate.a
			var p := ci.get_parent() as CanvasItem
			while p != null:
				a *= p.modulate.a
				p = p.get_parent() as CanvasItem
			if a < 0.01:
				notes.append("TRONG SUỐT (vẫn vẽ)")
			if not notes.is_empty():
				rows.append("%s: %s" % [ci.name, ", ".join(notes)])
		_out("2D đáng chú ý (%d): " % rows.size() + " ; ".join(rows.slice(0, 60)))
		var per := []
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			var n := 0
			for it in c.find_children("*", "CanvasItem", true, false):
				if (it as CanvasItem).is_visible_in_tree():
					n += 1
			if (c as CanvasLayer).visible:
				per.append("%s %d" % [c.name, n])
		_out("phần tử đang hiện theo lớp: " + ", ".join(per))
	if _param("layers") != "":   # in các CanvasLayer đang hiện + số Control bên trong
		var ls := []
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if (c as CanvasLayer).visible and c != _label.get_parent():
				ls.append("%s(%d)" % [c.name, c.find_children("*", "CanvasItem", true, false).size()])
		_out("lớp 2D: " + ", ".join(ls))
	_out("map %d vào màn %.1f s · vẽ trước %s" % [map_index, (Time.get_ticks_msec() - t0) / 1000.0, str(load("res://components/perf/shader_warmup.gd").get("last_stats"))])
	var gm_tr := tree.root.get_node_or_null("GameManager")
	var tr: Array = gm_tr.get("loading_trace") if gm_tr != null else []
	var phases := []
	for i in range(1, tr.size()):
		phases.append("%s %.1f" % [tr[i][1], (int(tr[i][0]) - int(tr[i - 1][0])) / 1000.0])
	_out("các bước vào màn (s): " + " · ".join(phases))
	var gm_boot := tree.root.get_node_or_null("GameManager")
	if gm_boot != null and gm_boot.get("common_load_ms") != null:
		_out("nạp sẵn lúc khởi động: %d ms" % int(gm_boot.get("common_load_ms")))
	if tree.node_added.is_connected(_on_load_node_added):
		tree.node_added.disconnect(_on_load_node_added)
		_ready_cost.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var top := []
		for e: Array in _ready_cost.slice(0, 30):
			top.append("%s %d" % [e[1], e[0]])
		var total := 0
		for e: Array in _ready_cost:
			total += int(e[0])
		_out("_ready lâu nhất (ms, tổng %d / %d node): %s" % [total, _ready_cost.size(), " · ".join(top)])
		var keys := _ready_sum.keys()
		keys.sort_custom(func(x: Variant, y: Variant) -> bool: return float(_ready_sum[x]) > float(_ready_sum[y]))
		var by := []
		for k: Variant in keys.slice(0, 30):
			by.append("%s %d×%d" % [k, int(_ready_sum[k]), int(_ready_cnt[k])])
		_out("_ready theo script (ms × số node): " + " · ".join(by))
		var ek := _enter_sum.keys()
		ek.sort_custom(func(x: Variant, y: Variant) -> bool: return float(_enter_sum[x]) > float(_enter_sum[y]))
		var eb := []
		var et := 0.0
		for k: Variant in ek:
			et += float(_enter_sum[k])
		for k: Variant in ek.slice(0, 25):
			eb.append("%s %d×%d" % [k, int(_enter_sum[k]), int(_enter_cnt[k])])
		_out("vào cây theo lớp (ms × số node, tổng %d): %s" % [int(et), " · ".join(eb)])
		_enter_top.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var et2 := []
		for e: Array in _enter_top.slice(0, 40):
			et2.append("%s %d" % [e[1], e[0]])
		_out("vào cây lâu nhất (ms, %d node ≥ 8 ms): %s" % [_enter_top.size(), " · ".join(et2)])
		var oc: Variant = tree.get_meta(&"occ_prof", null)
		if oc is Dictionary:
			var ok := (oc as Dictionary).keys()
			ok.sort_custom(func(x: Variant, y: Variant) -> bool: return int(oc[x][0]) > int(oc[y][0]))
			var tot := 0
			for k: Variant in ok:
				tot += int(oc[k][0])
			var lines := []
			for k: Variant in ok.slice(0, 25):
				lines.append("%s %d ms (%d tg)" % [k, int(oc[k][0]) / 1000, int(oc[k][2])])
			_out("lưới vật che: %d mesh, %d ms · %s" % [ok.size(), tot / 1000, " · ".join(lines)])
	var root := tree.root
	var dpr: Variant = JavaScriptBridge.eval("window.devicePixelRatio", true) if OS.has_feature("web") else 1.0
	var q_now: int = int(sm.get("graphics_quality")) if sm != null else -1
	_out("cửa sổ %dx%d dpr %s · mức %d · scale %.2f → 3D %dx%d · %d node" % [root.size.x, root.size.y, str(dpr),
		q_now, root.scaling_3d_scale, int(root.size.x * root.scaling_3d_scale),
		int(root.size.y * root.scaling_3d_scale), tree.get_node_count()])
	_out(_processing_summary())
	var bts := get_tree().get_nodes_in_group(&"tree_batcher")
	if not bts.is_empty():
		var kinds := 0
		var inst := 0
		var cells := 0
		var build := 0.0
		var full := 0
		var same := 0
		var cam := get_viewport().get_camera_3d()
		for bt in bts:
			kinds += int(bt.call("kind_count"))
			inst += int(bt.call("shown_instances"))
			cells += (bt.call("shown_cells") as PackedInt32Array).size()
			build += float(bt.get("build_ms"))
			bt.call("set_batched", true)   # nạp lại mọi bộ đệm
			bt.call("refresh", cam)
			full += int(bt.get("refresh_us"))
			bt.set("_shown", PackedInt32Array())   # chọn lại ô, bộ đệm không đổi
			bt.call("refresh", cam)
			same += int(bt.get("refresh_us"))
		_out("gộp cây: %d bộ · %d kiểu · %d ô · %d bản sao · dựng %.0f ms · chọn ô %.2f ms (nạp hết %.2f ms)" % [bts.size(), kinds, cells, inst, build, same / 1000.0, full / 1000.0])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _wait(3.0)
	if _param("trees") != "":   # `trees=1`: tam giác của cây trong khung hình theo kiểu cây
		_tree_report()
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("split") != "":   # `split=<nhóm>`: ẩn lần lượt từng con của nhóm (2 cấp), đo số lần vẽ bớt đi
		await _split_report(_param("split"))
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("meshes") != "":   # `meshes=<nhóm>`: vật nào trong nhóm gồm nhiều mesh nhất (mỗi mesh ≥ 1 lần vẽ)
		var grp := _scene.get_node_or_null(_param("meshes"))
		var rows := []
		if grp != null:
			for area in grp.get_children():
				for obj in area.get_children():
					var n := 0
					for g in obj.find_children("*", "GeometryInstance3D", true, false):
						if (g as GeometryInstance3D).is_visible_in_tree():
							n += 1
					if n >= 12:
						rows.append([n, "%s/%s (%s)" % [area.name, obj.name, _kind_name(obj, area) if obj.scene_file_path.is_empty() else obj.scene_file_path.get_file().get_basename()]])
		rows.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))
		_out("vật nhiều mesh: " + " ; ".join(rows.slice(0, 30).map(func(e: Array) -> String: return "%s %d" % [e[1], e[0]])))
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("play") != "" and _foxy != null:   # `play=1`: chơi tự do (thử nút cảm ứng), ghi trạng thái Foxy mỗi lần đổi
		_foxy.set("cinematic_lock", false)
		_foxy.set("passive_stacks", 20)
		_walk = false
		for k in int(_param("foes")) if _param("foes").is_valid_int() else 0:   # `foes=<n>`: n Thỏ vây quanh Foxy
			var mob: Node3D = (load("res://entities/enemies/forest/rabbit.gd") as Script).new()
			_scene.add_child(mob)
			mob.global_position = (_foxy as Node3D).global_position + Vector3(cos(k * 2.1), 0.1, sin(k * 2.1)) * 4.0
		var last := ""
		var moved := false
		while is_instance_valid(_foxy):
			var st := _fight_state()
			var run := Input.get_action_strength("right") > 0.5
			if st != last or run != moved:
				last = st
				moved = run
				_out("%d:%s%s x=%.1f" % [Time.get_ticks_msec(), st, "+phải" if run else "", (_foxy as Node3D).global_position.x])
			await get_tree().process_frame
		return
	if _param("portal") != "" and _foxy != null:   # `portal=<tên>`: đi vào cổng đó (RegionPortal), chờ màn tới vào xong
		var gate := get_tree().current_scene.find_child(_param("portal"), true, false) as Node3D
		if gate == null:
			_out("không có cổng %s" % _param("portal"))
		else:
			var from := get_tree().current_scene
			var tg := Time.get_ticks_msec()
			(_foxy as Node3D).global_position = gate.global_position + Vector3(0.0, 0.3, 0.0)
			while get_tree().current_scene == from and Time.get_ticks_msec() - tg < 30000:
				await get_tree().process_frame
			var gm_p := get_tree().root.get_node_or_null("GameManager")
			while gm_p != null and bool(gm_p.call("is_loading_open")) and Time.get_ticks_msec() - tg < 90000:
				await get_tree().process_frame
			var sc := get_tree().current_scene
			_out("qua cổng %s → %s sau %.1f s" % [_param("portal"), sc.scene_file_path.get_file() if sc != null else "-",
				(Time.get_ticks_msec() - tg) / 1000.0])
			await _wait(5.0)
			_out("5 s sau: %d khung · Foxy %s" % [Engine.get_frames_drawn(), str((_foxy as Node3D).global_position.round())
				if is_instance_valid(_foxy) and (_foxy as Node3D).is_inside_tree() else "(Foxy mới)"])
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("pre").is_valid_float():   # `pre=<giây>`: chờ thêm trước khi đo (qua lúc shader còn biên dịch dần)
		await _wait(float(_param("pre")))
	if _param("dist") != "":   # `dist=<giây>`: phân bố thời gian khung + khung chậm vì đâu – đứng yên rồi chạy vòng
		var sec := float(_param("dist")) if _param("dist").is_valid_float() else 12.0
		_walk = false
		var dmiss: Node = null
		if _param("missmat") != "" and not OS.has_feature("web"):   # vật liệu hiện ra lúc đứng / chạy mà chưa vẽ trước
			dmiss = (load("res://" + "tools/perf/missing_mats.gd") as Script).new() as Node
			add_child(dmiss)
			dmiss.call("start")
		var glz0 := _gl_programs()
		await _dist_report(sec)
		if glz0 >= 0:
			_out("  biên dịch shader lúc đứng: %d" % (_gl_programs() - glz0))
		if _foxy != null:
			_walk = true
			_walk_c = (_foxy as Node3D).global_position - Vector3(WALK_R, 0.0, 0.0)
			glz0 = _gl_programs()
			await _dist_report(sec * 2.0)
			if glz0 >= 0:
				_out("  biên dịch shader lúc chạy: %d" % (_gl_programs() - glz0))
		if dmiss != null:
			var df: Dictionary = dmiss.get("found")
			for k: String in df:
				print("CHƯA VẼ TRƯỚC: %s\n    %s" % [df[k], k])
			_out("chưa vẽ trước: %d vật liệu" % df.size())
		_out("XONG")
		if _param("linger").is_valid_float():   # `linger=<giây>`: máy tính – chạy tiếp chừng đó giây rồi mới thoát
			await _wait(float(_param("linger")))
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("micro") != "":   # `micro=1`: bấm giờ từng hàm nặng lúc đánh (µs / lần) – tìm chỗ tốn của bước vật lý
		_walk = false
		await _micro_report()
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("ui") != "":   # `ui=1`: đổi ngày đêm, khung thoại, bong bóng nhắc, túi đồ – từng phần một (`uisel=<chuỗi>` chọn lượt)
		_walk = false
		await _ui_report()
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("acts") != "":   # `acts=1` (nên kèm `nocap=1`): tách riêng từng hành động – trúng đòn, máu thấp, chém, giữ, E, R
		_walk = false
		await _acts_report()
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("fight") != "":   # `fight=<giây mỗi vũ khí>`: tự đánh quái bằng từng vũ khí (chém, E, R), 2 vòng
		# vòng 1 = hiệu ứng hiện lần đầu (giật vì biên dịch shader?), vòng 2 = đã hiện rồi (giật vì việc khác)
		var fsec := float(_param("fight")) if _param("fight").is_valid_float() else 12.0
		_walk = false
		_growth_report()
		var miss: Node = null
		if _param("missmat") != "" and not OS.has_feature("web"):   # `missmat=1`: vật liệu hiện ra lúc đánh mà chưa vẽ trước
			miss = (load("res://" + "tools/perf/missing_mats.gd") as Script).new() as Node   # ngoài gói xuất
			add_child(miss)
			miss.call("start")
		for lap in 2:
			for w: String in ["Sword", "Fan", "Gun", "Hammer"]:
				_foxy.call("switch_weapon", StringName(w))
				_dist_label = "đánh %s vòng %d" % [w, lap + 1]
				_fight = fsec
				_fight_t = 0.0
				await _dist_report(fsec)
				_fight = 0.0
				_fight_release()
				_fight_cost_restore()
				# chờ chiêu R (cắt cảnh dừng game) xong hẳn rồi mới đổi vũ khí
				var wait0 := Time.get_ticks_msec()
				var wait_end := wait0 + 20000
				while Time.get_ticks_msec() < wait_end and (get_tree().paused or _fight_state() in ["ultimate", "skille"]):
					await get_tree().process_frame
				if Time.get_ticks_msec() - wait0 > 300:
					_out("  chờ hết chiêu %.1f s · %s" % [(Time.get_ticks_msec() - wait0) / 1000.0, _ult_phase_text()])
				if _param("dcsrc") != "":
					_src_report()
				else:
					_growth_report()
		_dist_label = ""
		if miss != null:
			var f: Dictionary = miss.get("found")
			for k: String in f:
				print("CHƯA VẼ TRƯỚC: %s\n    %s" % [f[k], k])
			_out("chưa vẽ trước: %d vật liệu" % f.size())
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("pcost") != "":   # `pcost=1`: bấm giờ _process / _physics_process của từng node (gọi thẳng 3 lần, lấy ít nhất)
		_process_cost_report()
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("draws") != "":   # `draws=<nhóm>`: ước lượng lần vẽ của nhóm con trong khung hình theo loại vật
		_draw_report(_param("draws"))
		_out("XONG")
		if not OS.has_feature("web"):
			get_tree().quit()
		return
	if _param("prof") != "":   # `prof=1`: chi phí script / vật lý của từng node (tắt lần lượt, so cặp)
		await _node_profile()
		return
	if _param("pause") != "":   # `pause=1`: tạm dừng game 2 s rồi chạy lại – vật nào hiện thêm / ẩn đi?
		await _pause_report()
		return
	if _param("leak") != "":   # `leak=<giây>`: tìm thứ tích tụ theo thời gian (node tăng dần) thay vì đo
		await _leak_report(float(_param("leak")))
		return
	_scale0 = root.scaling_3d_scale
	for cls in ["CPUParticles3D", "GPUParticles3D"]:
		for p in _scene.find_children("*", cls, true, false):
			if (p as Node3D).visible:
				_parts.append(p as Node3D)
	for c in _scene.get_children():
		if c is Node3D and (c as Node3D).visible and c != _foxy and c.name != "Environment":
			_groups.append(c as Node3D)
	# bước chỉ đổi hình trước, bước tắt xử lý (CPU) sau cùng
	var steps: Array[String] = []
	var plan := _param("steps")
	if plan != "":   # `steps=a,b+c,...` (dấu cách viết _): chọn bước đo
		for st in plan.split(","):
			steps.append(st.replace("_", " "))
	else:
		for g in _groups:
			steps.append("ẩn " + String(g.name))
		steps.append_array(["ẩn hết", "tắt hạt", "nửa độ phân giải", "vật lý 30Hz", "dừng quái", "dừng Gameplay"])
	_label.visible = false   # bảng chữ dài cũng tốn draw call – ẩn trong lúc đo (kết quả vẫn ghi vào tiêu đề tab)
	for st in steps:
		await _pair(st)
	_label.visible = true
	_out("XONG")
	if not OS.has_feature("web"):   # chạy trên máy tính (`-- bench=N`): đo xong thì thoát
		get_tree().quit()


## Đếm node đang chạy _process / _physics_process theo script (chỗ tốn CPU tiềm năng)
func _processing_summary() -> String:
	var counts := {}
	var pc := {}
	var total_p := 0
	var total_ph := 0
	var stack: Array[Node] = [_scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var p := n.is_processing()
		var ph := n.is_physics_processing()
		if n is CollisionObject3D and (n as CollisionObject3D).is_inside_tree():
			var co := n as CollisionObject3D
			var k := "vùng" if co is Area3D else ("di động" if co is AnimatableBody3D else ("nhân vật" if co is CharacterBody3D else ("tĩnh" if co is StaticBody3D else "khác")))
			if co is Area3D and not (co as Area3D).monitoring and not (co as Area3D).monitorable:
				k = "vùng tắt"
			elif co.process_mode == Node.PROCESS_MODE_DISABLED or co.get_parent() == null:
				k = "tắt"
			pc[k] = int(pc.get(k, 0)) + 1
			var sh := 0
			for o in co.get_shape_owners():
				if not co.is_shape_owner_disabled(o):
					sh += co.shape_owner_get_shape_count(o)
			pc[k + " hình"] = int(pc.get(k + " hình", 0)) + sh
		if p or ph:
			total_p += int(p)
			total_ph += int(ph)
			var s: Script = n.get_script()
			var key := s.resource_path.get_file().get_basename() if s != null and s.resource_path != "" else n.get_class()
			counts[key] = int(counts.get(key, 0)) + 1
		for c in n.get_children():
			stack.append(c)
	var keys := counts.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(counts[a]) > int(counts[b]))
	var top: PackedStringArray = []
	for k in keys.slice(0, 10):
		top.append("%s %d" % [k, counts[k]])
	var pcs: PackedStringArray = []
	for k in pc.keys():
		pcs.append("%s %d" % [k, pc[k]])
	_out("thân va chạm: " + ", ".join(pcs))
	return "đang xử lý: %d _process, %d _physics · %s · vật lý: %d vật hoạt động, %d cặp va chạm, %d đảo" % [total_p,
		total_ph, ", ".join(top), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)]


## So số node theo (lớp | script | cha) trước / sau `sec` giây: in các nhóm tăng / giảm nhiều nhất.
func _leak_report(sec: float) -> void:
	var s1 := _snapshot()
	var n1 := get_tree().get_node_count()
	var d1 := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var cam := get_viewport().get_camera_3d()
	var t_end := Time.get_ticks_msec() + int(maxf(sec, 5.0) * 1000.0)
	while Time.get_ticks_msec() < t_end:
		await _wait(10.0)
		_out("  %ds: %d draw · %dk tg · cam %s · foxy %s" % [int(Time.get_ticks_msec() / 1000),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000,
			str(cam.global_position.round()) if cam != null else "-",
			str((_foxy as Node3D).global_position.round()) if _foxy != null else "-"])
	var s2 := _snapshot()
	_out("node %d→%d · draw %d→%d sau %.0f s" % [n1, get_tree().get_node_count(), int(d1),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), sec])
	var diffs: Array = []
	for k in s2:
		var d := int(s2[k]) - int(s1.get(k, 0))
		if d != 0:
			diffs.append([d, k])
	for k in s1:
		if not s2.has(k):
			diffs.append([-int(s1[k]), k])
	diffs.sort_custom(func(x: Array, y: Array) -> bool: return absi(x[0]) > absi(y[0]))
	for d in diffs.slice(0, 25):
		_out("%+d  %s" % [d[0], d[1]])
	_out("XONG")
	if not OS.has_feature("web"):
		get_tree().quit()


func _pause_report() -> void:
	var v1 := _visible_geo()
	var t1 := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if _param("pause") == "2":   # tắt xử lý nhóm Gameplay (như bước "dừng Gameplay")
		_set_disabled(_scene.get_node("Gameplay"), true)
		await _wait(6.0)
		_set_disabled(_scene.get_node("Gameplay"), false)
	else:
		get_tree().paused = true
		await _wait(2.0)
		get_tree().paused = false
	await _wait(3.0)
	var v2 := _visible_geo()
	_out("tam giác %dk→%dk sau khi tạm dừng" % [t1 / 1000,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
	var diffs: Array = []
	for k in v2:
		var d := int(v2[k]) - int(v1.get(k, 0))
		if d != 0:
			diffs.append([d, k])
	for k in v1:
		if not v2.has(k):
			diffs.append([-int(v1[k]), k])
	diffs.sort_custom(func(x: Array, y: Array) -> bool: return absi(x[0]) > absi(y[0]))
	for d in diffs.slice(0, 25):
		_out("%+d  %s" % [d[0], d[1]])
	_out("XONG")
	if not OS.has_feature("web"):
		get_tree().quit()


## Cây trong khung hình (theo tâm gốc cây, nới 6 m): số cây + tam giác theo (mesh / lớp) – tán đầy hay tán nhẹ
func _tree_report() -> void:
	var cam := get_viewport().get_camera_3d()
	var forest := _scene.get_node_or_null("Forest")
	if cam == null or forest == null:
		_out("không có camera / Forest")
		return
	var per := {}
	var n_in := 0
	var n_all := 0
	for t in forest.find_children("*", "StaticBody3D", true, false):
		n_all += 1
		var p := (t as Node3D).global_position
		var inside := false
		for off in [Vector3.ZERO, Vector3(0, 6, 0), Vector3(6, 3, 0), Vector3(-6, 3, 0), Vector3(0, 3, 6), Vector3(0, 3, -6)]:
			if cam.is_position_in_frustum(p + off):
				inside = true
				break
		if not inside:
			continue
		n_in += 1
		for g in (t as Node).find_children("*", "MeshInstance3D", true, false):
			var mi := g as MeshInstance3D
			if not mi.is_visible_in_tree() or mi.mesh == null:
				continue
			var tris := 0
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var key := "%s/%s" % [mi.mesh.resource_path.get_file() if mi.mesh.resource_path != "" else "?", mi.name]
			var e: Array = per.get(key, [0, 0])
			per[key] = [e[0] + 1, e[1] + tris]
	_out("cây trong khung %d / %d" % [n_in, n_all])
	var keys := per.keys()
	keys.sort_custom(func(x: Variant, y: Variant) -> bool: return int(per[x][1]) > int(per[y][1]))
	for k in keys.slice(0, 16):
		_out("  %s: %d mesh · %dk tg (%d / mesh)" % [k, per[k][0], int(per[k][1]) / 1000, int(per[k][1]) / maxi(1, int(per[k][0]))])


## Ước lượng lần vẽ của các vật trong nhóm `group_name` (con trực tiếp của màn) đang lọt khung hình: mỗi bề mặt 1 lần
## + mỗi next_pass + material_overlay; gom theo loại vật (scene / script gần nhất) và theo con cấp 1 của nhóm
func _draw_report(group_name: String) -> void:
	var cam := get_viewport().get_camera_3d()
	var grp := _scene.get_node_or_null(group_name)
	if cam == null or grp == null:
		_out("không có camera / nhóm " + group_name)
		return
	var tb: Script = load("res://components/perf/tree_batcher.gd")
	var planes: Array[Plane] = tb.call("frustum_planes", cam)
	var by_kind := {}
	var by_area := {}
	var total := 0
	var n := 0
	for g in grp.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var box: AABB = gi.global_transform * gi.get_aabb()
		if not bool(tb.call("aabb_in_frustum", box, planes, 0.0)):
			continue
		var d := _draws_of(gi)
		if d == 0:
			continue
		n += 1
		total += d
		var kind := _kind_name(gi, grp)
		if gi is MultiMeshInstance3D:
			var mm := (gi as MultiMeshInstance3D).multimesh
			var mat := gi.material_override if gi.material_override else (mm.mesh.surface_get_material(0) if mm.mesh else null)
			var sh := ""
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
				sh = (mat as ShaderMaterial).shader.resource_path.get_file()
			kind = "MM %s [%s] %d bản sao × %d đỉnh" % [mm.mesh.resource_path.get_file().get_basename() if mm.mesh else "?", sh,
				mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count,
				mm.mesh.surface_get_array_len(0) if mm.mesh else 0]
		var e: Array = by_kind.get(kind, [0, 0])
		by_kind[kind] = [e[0] + 1, e[1] + d]
		var area := gi as Node
		while area.get_parent() != grp:
			area = area.get_parent()
		by_area[area.name] = int(by_area.get(area.name, 0)) + d
	_out("%s: %d vật · ~%d lần vẽ trong khung" % [group_name, n, total])
	var keys := by_kind.keys()
	keys.sort_custom(func(x: Variant, y: Variant) -> bool: return int(by_kind[x][1]) > int(by_kind[y][1]))
	for k in keys.slice(0, 22):
		_out("  %s: %d vật · %d lần vẽ" % [k, by_kind[k][0], by_kind[k][1]])
	var areas := by_area.keys()
	areas.sort_custom(func(x: Variant, y: Variant) -> bool: return int(by_area[x]) > int(by_area[y]))
	_out("  theo khu: " + ", ".join(areas.slice(0, 8).map(func(a: Variant) -> String: return "%s %d" % [a, by_area[a]])))
	# đèn điểm / đèn chiếu: renderer Compatibility vẽ thêm 1 lượt cho mỗi vật nằm trong tầm đèn CÓ BẬT BÓNG
	var pl: Vector3 = (_foxy as Node3D).global_position if _foxy else cam.global_position
	var lights := []
	for l in _scene.find_children("*", "Light3D", true, false):
		var lt := l as Light3D
		if lt is DirectionalLight3D or not lt.is_visible_in_tree():
			continue
		var r: float = lt.get("omni_range") if lt is OmniLight3D else float(lt.get("spot_range"))
		var dist := lt.global_position.distance_to(pl)
		if dist > r + 40.0:
			continue
		lights.append([dist, "%s %s r%.0f cách %.0f%s%s" % [_kind_name(lt, _scene), lt.name, r, dist, " BÓNG" if lt.shadow_enabled else "", " (mờ xa)" if lt.distance_fade_enabled else ""]])
	lights.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	_out("đèn gần (%d): " % lights.size() + " ; ".join(lights.slice(0, 14).map(func(e: Array) -> String: return e[1])))


## Chi phí script mỗi khung của từng node: gọi thẳng hàm xử lý (bỏ qua máy đo, node của engine không có script).
## Gọi thêm 3 lần / node nên trạng thái game chạy nhanh lên 3 khung – chỉ dùng để đo.
func _process_cost_report() -> void:
	var dt := 1.0 / maxf(1.0, Engine.get_frames_per_second())
	var pdt := 1.0 / float(Engine.physics_ticks_per_second)
	var rows := []
	var by_kind := {}
	var total_p := 0.0
	var total_f := 0.0
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n == self or n is _Edge or n.get_script() == null or not n.can_process():
			continue
		for which in [&"_process", &"_physics_process"]:
			var on: bool = n.is_processing() if which == &"_process" else n.is_physics_processing()
			if not on or not n.has_method(which):
				continue
			var best := INF
			for i in 3:
				var t0 := Time.get_ticks_usec()
				n.call(which, dt if which == &"_process" else pdt)
				best = minf(best, float(Time.get_ticks_usec() - t0))
			var ms := best / 1000.0
			if which == &"_process":
				total_f += ms
			else:
				total_p += ms
			var kind := (n.get_script() as Script).resource_path.get_file().get_basename()
			var e: Array = by_kind.get(kind, [0, 0.0])
			by_kind[kind] = [e[0] + 1, e[1] + ms]
			rows.append([ms, "%s%s %s" % ["" if which == &"_process" else "vl:", kind, n.name]])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	_out("script mỗi khung: _process %.2f ms + _physics_process %.2f ms / bước" % [total_f, total_p])
	_out("node: " + " ; ".join(rows.slice(0, 18).map(func(r: Array) -> String: return "%s %.2f" % [r[1], r[0]])))
	var kinds := by_kind.keys()
	kinds.sort_custom(func(x: Variant, y: Variant) -> bool: return float(by_kind[x][1]) > float(by_kind[y][1]))
	_out("loại: " + " ; ".join(kinds.slice(0, 14).map(func(k: Variant) -> String: return "%s ×%d %.2f" % [k, by_kind[k][0], by_kind[k][1]])))


var _stack_cnt := {}
var _src_sum := {}      # `dcsrc=1`: lần vẽ ước lượng theo nguồn, cộng dồn qua các mẫu trong trận đánh
var _src_n := 0
var _src_peak := [0, {}]


## Mẫu lần vẽ của mọi vật KHÔNG thuộc map tĩnh (quái, Foxy, hiệu ứng) đang trong khung hình, gom theo nguồn.
func _src_sample() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var tb: Script = load("res://components/perf/tree_batcher.gd")
	var planes: Array[Plane] = tb.call("frustum_planes", cam)
	var re := RegEx.create_from_string("[@0-9]+")
	var one := {}
	var tot := 0
	for top in _scene.get_children():
		if str(top.name) in ["Gameplay", "Decor", "Terrain", "Environment", "Forest", "Water", "Landmarks", "Props"]:
			continue
		for g in [top] + top.find_children("*", "GeometryInstance3D", true, false):
			if not (g is GeometryInstance3D) or not (g as Node3D).is_visible_in_tree():
				continue
			var gi := g as GeometryInstance3D
			if not bool(tb.call("aabb_in_frustum", gi.global_transform * gi.get_aabb(), planes, 0.0)):
				continue
			var d := _draws_of(gi)
			if d == 0:
				continue
			var sc: Variant = top.get_script()
			var tn := re.sub(str(top.name), "#", true)
			if sc is Script and (sc as Script).resource_path != "":
				tn = (sc as Script).resource_path.get_file()
			var leaf := re.sub(str(gi.name), "#", true)
			if gi != top and gi.get_parent() != top:
				leaf = re.sub(str(gi.get_parent().name), "#", true) + "/" + leaf
			var mesh := ""
			if gi is MeshInstance3D and (gi as MeshInstance3D).mesh and leaf.ends_with("#"):
				mesh = " " + (gi as MeshInstance3D).mesh.get_class()
			var key := "%s » %s%s" % [tn, leaf if gi != top else "(chính nó)", mesh]
			one[key] = int(one.get(key, 0)) + d
			tot += d
	for k: String in one:
		_src_sum[k] = int(_src_sum.get(k, 0)) + int(one[k])
	_src_n += 1
	if tot > int(_src_peak[0]):
		_src_peak = [tot, one]


func _src_report() -> void:
	if not _stack_cnt.is_empty():
		var ks := _stack_cnt.keys()
		ks.sort_custom(func(x: Variant, y: Variant) -> bool: return int(_stack_cnt[x]) > int(_stack_cnt[y]))
		_out("  mesh tạo lúc chơi: " + " ; ".join(ks.slice(0, 25).map(func(k: Variant) -> String: return "%d %s" % [_stack_cnt[k], k])))
		_stack_cnt = {}
	if _src_n == 0:
		return
	for pair: Array in [["trung bình", _src_sum, float(_src_n)], ["lúc cao nhất (%d)" % _src_peak[0], _src_peak[1], 1.0]]:
		var rows := []
		for k: String in pair[1]:
			rows.append([float(pair[1][k]) / pair[2], k])
		rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		_out("  nguồn lần vẽ %s: %s" % [pair[0], " ; ".join(rows.slice(0, 22).map(func(e: Array) -> String: return "%.0f %s" % [e[0], e[1]]))])
	_src_sum = {}
	_src_n = 0
	_src_peak = [0, {}]


var _growth_base := {}
var _fight_kills := 0


func _fight_state() -> String:
	var f: Variant = _foxy.get("fsm")
	return str(f.get("current_state").name).to_lower() if f != null and f.get("current_state") != null else "?"


## Đánh xong một lượt: node nào còn lại nhiều hơn lần báo cáo trước (rò rỉ / tích tụ)? Đếm vật đang hiện theo nhánh.
func _growth_report() -> void:
	var now := {}
	for n in get_tree().root.find_children("*", "", true, false):
		var vis := (n is GeometryInstance3D and (n as Node3D).is_visible_in_tree()) \
				or (n is CanvasItem and (n as CanvasItem).is_visible_in_tree())
		if not vis:
			continue
		# nhánh: tổ tiên ngay dưới màn / root, bỏ số tự sinh trong tên
		var top: Node = n
		var mid: Node = n
		while top.get_parent() != null and top.get_parent() != get_tree().root and top.get_parent() != get_tree().current_scene:
			mid = top
			top = top.get_parent()
		var sc: Variant = top.get_script()
		var re := RegEx.create_from_string("[@0-9]+")
		var key := "%s%s/%s" % [re.sub(str(top.name), "#", true), ("(" + (sc as Script).resource_path.get_file() + ")") if sc is Script else "",
			re.sub(str(mid.name), "#", true)]
		now[key] = int(now.get(key, 0)) + 1
	var rows := []
	for k: String in now:
		var d := int(now[k]) - int(_growth_base.get(k, 0))
		if d != 0 and not _growth_base.is_empty():
			rows.append([d, "%s %+d (=%d)" % [k, d, now[k]]])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))
	_out("  tăng thêm: " + " ; ".join(rows.slice(0, 12).map(func(e: Array) -> String: return e[1])))
	_out("  trạng thái Foxy: %s · dừng %s · khóa %s · quái %d · đã hạ %d" % [_fight_state(), get_tree().paused,
		_foxy.get("cinematic_lock"), _fight_mobs.size(), _fight_kills])
	_growth_base = now


## Quái gọi ra khi đánh thử – quái của map đang đo (`mobs=<a,b,…>` – đường dẫn dưới entities/enemies/, bỏ ".gd").
const REGION_MOBS := [
	["forest/rabbit", "forest/rabbit", "forest/boar", "forest/spider"],
	["desert/desert_scarab", "desert/desert_scorpion", "desert/desert_sand_lizard", "desert/desert_sandstone_golem"],
	["swamp/swamp_leech", "swamp/swamp_mire_blob", "swamp/swamp_mud_croc", "swamp/swamp_moss_phantom"],
	["mountain/mountain_pangolin", "mountain/mountain_mole", "mountain/mountain_crystal_beast", "mountain/mountain_crystal_golem"],
]
var FIGHT_MOBS: Array = []


func _mob_script(kind: String) -> Script:
	return load("res://entities/enemies/%s.gd" % kind) as Script


func _pick_mobs() -> void:
	if _param("mobs") == "0":   # `mobs=0`: không thả quái thêm (đánh boss của màn)
		FIGHT_MOBS = []
	elif _param("mobs") != "":
		FIGHT_MOBS = Array(_param("mobs").split(","))
	else:
		FIGHT_MOBS = REGION_MOBS[clampi(map_index, 0, REGION_MOBS.size() - 1)]
var _dist_label := ""
var _fight := 0.0        # > 0: đang tự đánh, = số giây của lượt
var _fight_t := 0.0
var _fight_mobs: Array[Node3D] = []


var _act := ""            # hành động đang lặp trong `acts`
var _act_t := 0.0


## Mỗi hành động một lượt đo riêng. `actsel=<chuỗi>`: chỉ chạy lượt có tên chứa chuỗi đó (+ lượt "trống" đầu / cuối).
## Gọi `fn` n lần trong một bước vật lý, trả quái / Foxy về chỗ cũ sau mỗi lần
func _micro(label: String, body: Node3D, fn: Callable, n := 24) -> void:
	await get_tree().physics_frame
	var xf := body.global_transform if body != null else Transform3D.IDENTITY
	var vel: Variant = body.get("velocity") if body != null else null
	var us := 0
	for i in n:
		var t := Time.get_ticks_usec()
		fn.call()
		us += Time.get_ticks_usec() - t
		if body != null:
			body.global_transform = xf
			if vel != null:
				body.set("velocity", vel)
	_out("  %-34s %6d µs" % [label, us / n])


func _micro_report() -> void:
	var foxy := _foxy as CharacterBody3D
	foxy.set("cinematic_lock", false)
	var mobs: Array[CharacterBody3D] = []
	for i in 4:
		var mob := _mob_script(FIGHT_MOBS[i]).new() as CharacterBody3D
		get_tree().current_scene.add_child(mob)
		var ang := float(i) * TAU / 4.0
		mob.global_position = foxy.global_position + Vector3(cos(ang) * 3.0, 0.3, sin(ang) * 3.0)
		mobs.append(mob)
	await get_tree().create_timer(1.2).timeout
	for m in mobs:
		m.set_physics_process(false)
	foxy.set_physics_process(false)
	var d := 1.0 / Engine.physics_ticks_per_second
	for round_i in 2:
		_out("— lượt %d" % (round_i + 1))
		await _micro("(gọi rỗng)", null, func() -> void: pass)
		for m: CharacterBody3D in [mobs[0], mobs[1]]:
			var nm := (m.get_script() as Script).resource_path.get_file().get_basename()
			m.velocity = (foxy.global_position - m.global_position).normalized() * 3.0
			for sl: int in [6, 2, 1]:
				m.max_slides = sl
				await _micro("%s move_and_slide ×%d" % [nm, sl], m, func() -> void: m.move_and_slide())
			m.max_slides = 6
			var snap := m.floor_snap_length
			m.floor_snap_length = 0.0
			await _micro(nm + " move_and_slide không bám sàn", m, func() -> void: m.move_and_slide())
			m.floor_snap_length = snap
			await _micro(nm + " cả _physics_process", m, func() -> void: m.call("_physics_process", d))
			await _micro(nm + " _move", m, func() -> void: m.call("_move", Vector3.RIGHT, d))
			await _micro(nm + " _apply_separation", m, func() -> void: m.call("_apply_separation"))
			await _micro(nm + " _ground_ahead", m, func() -> void: m.call("_ground_ahead", Vector3.RIGHT))
			await _micro(nm + " _do_chase", m, func() -> void: m.call("_do_chase", d))
			await _micro(nm + " _anim_update", m, func() -> void: m.call("_anim_update", d, 3.0))
			await _micro(nm + " _status_update", m, func() -> void: m.call("_status_update", d))
			await _micro(nm + " _hold_player_outside", m, func() -> void: m.call("_hold_player_outside", d))
			await _micro(nm + " _weak_point + _flash", m, func() -> void: m.call("_weak_point_update"); m.call("_flash_update", d))
			var an := m.get("anim") as AnimationPlayer
			if an != null:
				await _micro(nm + " AnimationPlayer.advance", null, func() -> void: an.advance(0.001))
			await _micro(nm + " đổi chỗ + xoay", m, func() -> void: m.global_position += Vector3(0.01, 0, 0))
		await _micro("Foxy cả _physics_process", foxy, func() -> void: foxy.call("_physics_process", d))
		foxy.velocity = Vector3(3, -1, 0)
		await _micro("Foxy move_and_slide", foxy, func() -> void: foxy.move_and_slide())
		await _micro("Foxy _update_movement", foxy, func() -> void: foxy.call("_update_movement", d))
		await _micro("Foxy đổi chỗ", foxy, func() -> void: foxy.global_position += Vector3(0.01, 0, 0))
		for fn_name: String in ["_update_stamina", "_update_passive_regen", "_update_facing", "_update_gun_e_hold", "_update_screen_shake", "tick_abilities"]:
			await _micro("Foxy " + fn_name, foxy, func() -> void: foxy.call(fn_name, d))
		for n in get_tree().root.find_children("*", "AnimationPlayer", true, false):
			if foxy.is_ancestor_of(n) and (n as AnimationPlayer).is_playing():
				var fa := n as AnimationPlayer
				await _micro("Foxy AnimationPlayer.advance", null, func() -> void: fa.advance(0.001))
		for n in get_tree().root.find_children("*", "", true, false):
			var sc := n.get_script() as Script
			if sc == null:
				continue
			match sc.resource_path.get_file():
				"interact_highlight.gd":
					await _micro("viền sáng _scan", null, func() -> void: n.call("_scan"), 8)
					await _micro("viền sáng _process", null, func() -> void: n.set("_scan_t", 9.0); n.call("_process", d), 8)
				"camera_occlusion_controller.gd":
					await _micro("vật che: dò lưới", null, func() -> void: n.call("_process", 1.0), 8)
				"tree_batcher.gd":
					await _micro("gộp cây refresh", null, func() -> void: n.call("refresh", get_viewport().get_camera_3d()), 8)
				"weapon_slash_trail.gd":
					for w: StringName in [&"Sword", &"Hammer"]:
						var cfg: Dictionary = (n.get("weapon_configs") as Dictionary)[w]
						var st := []
						for k in 8:
							var rot := Basis(Vector3.UP, 0.3 * k)
							st.append({"style": cfg.style, "base": foxy.global_position + rot * Vector3(1, 1, 0), "tip": foxy.global_position + rot * Vector3(2.4, 1.4, 0),
								"age": 0.2 - 0.025 * k, "lifetime": 0.3, "color": cfg.color, "core": cfg.core,
								"radius_radial": 0.64, "radius_perp": 0.5, "volume_scale": 1.0})
						var strokes: Array[Array] = [st]
						n.set("_strokes", strokes)
						await _micro("vệt chém %s (8 điểm)" % w, null, func() -> void: n.call("_rebuild_mesh"), 8)
					n.call("clear_trail")
		# cả bước vật lý khi 4 quái + Foxy đứng im
	for m in mobs:
		m.queue_free()


func _acts_report() -> void:
	var list := [["trống", "Sword", 0], ["máu thấp", "Sword", 0], ["trúng đòn", "Sword", 0], ["trống", "Sword", 0], ["quái vây", "Sword", 4]]
	for w: String in ["Sword", "Fan", "Gun", "Hammer"]:
		list.append_array([["chém", w, 0], ["chém", w, 4], ["E", w, 4], ["R", w, 4]])
	list.append(["trống", "Sword", 0])
	var only := _param("actsel")
	get_viewport().set_disable_input(true)   # ai chạm vào máy giữa chừng thì số đo hỏng
	var spot := (_foxy as Node3D).global_position
	for k in list.size():
		var e: Array = list[k]
		var name := "%s %s%s" % [e[0], e[1], " + %d quái" % e[2] if int(e[2]) > 0 else ""]
		if only != "" and k != 0 and k != list.size() - 1 and not name.contains(only):
			continue
		_foxy.call("switch_weapon", StringName(str(e[1])))
		_foxy.set("cinematic_lock", false)
		(_foxy as Node3D).global_position = spot   # mọi lượt đứng cùng chỗ, cùng khung cảnh
		_foxy.set("velocity", Vector3.ZERO)
		for i in int(e[2]):
			var mob := _mob_script(FIGHT_MOBS[i]).new() as Node3D
			get_tree().current_scene.add_child(mob)
			var ang := float(i) * TAU / 4.0
			mob.global_position = (_foxy as Node3D).global_position + Vector3(cos(ang) * 2.4, 0.3, sin(ang) * 2.4)
			mob.set("hp", 99999)   # không chết giữa lượt
			_fight_mobs.append(mob)
		await _wait(1.0)
		_act = str(e[0])
		_act_t = 0.0
		_dist_label = name
		await _dist_report(float(_param("actsec")) if _param("actsec").is_valid_float() else (7.0 if _act == "R" else 4.0))
		_act = ""
		_fight_release()
		var vfx: Object = _foxy.get_node_or_null("CombatFeelVfx")
		if vfx == null:
			vfx = _foxy.get("combat_vfx")
		if vfx != null:
			vfx.set("_low_hp_target", 0.0)
		var wait_end := Time.get_ticks_msec() + 15000
		while Time.get_ticks_msec() < wait_end and (get_tree().paused or _fight_state() in ["ultimate", "skille", "skill_e"]):
			await get_tree().process_frame
		for m in _fight_mobs:
			if is_instance_valid(m):
				m.queue_free()
		_fight_mobs.clear()
		await _wait(2.5)
	_dist_label = ""


## Một lượt đo của `ui=1`: gọi `start` rồi ghi khung hình `sec` giây
func _ui_lap(label: String, sec: float, start := Callable()) -> void:
	var only := _param("uisel")
	if start.is_valid():
		start.call()
	if only != "" and not label.contains(only):
		await _wait(sec)
		return
	var glz := _gl_programs()
	_dist_label = label
	await _dist_report(sec)
	_dist_label = ""
	if glz >= 0:
		_out("  chương trình shader biên dịch thêm: %d" % (_gl_programs() - glz))


func _gl_programs() -> int:
	if not OS.has_feature("web"):
		return -1
	var v: Variant = JavaScriptBridge.eval("window.__glz ? window.__glz.linked : -1")
	return int(v) if v != null else -1


func _ui_report() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # khung thoại / túi đồ dừng game
	get_viewport().set_disable_input(true)
	_foxy.set("cinematic_lock", false)
	await _wait(2.0)
	await _ui_lap("trống", 3.0)
	# --- ngày đêm (lần 1 = lần đầu trong lượt chơi, lần 2 = đã đổi rồi)
	var dn := get_node(^"/root/DayNight")
	for k in 2:
		await _ui_lap("ngày sang đêm lần %d" % (k + 1), 4.0, dn.set_night.bind(true))
		await _ui_lap("đêm đứng yên %d" % (k + 1), 2.0)
		await _ui_lap("đêm sang ngày lần %d" % (k + 1), 4.0, dn.set_night.bind(false))
	# --- lời thoại
	var dm := get_node(^"/root/DialogueManager")
	get_tree().remove_meta("no_dialogue")
	dm.call("_on_scene_changed")
	var txt := "Cảm ơn em đã tới, Foxy. Khu rừng này đang yếu dần, [b]Lõi Sự sống[/b] bị bọn chúng bám kín. Em hãy đi theo tiếng gió, ta sẽ chỉ đường cho em tới chỗ Cổ thụ Mẹ."
	for k in 2:
		await _ui_lap("khung thoại lần %d" % (k + 1), 5.0, dm.say.bind("sylph", txt, false))
		if k == 1:
			var box: Object = dm.get("_box")
			var sp: Node3D = dm.get("_spirit")
			if sp != null:
				await _ui_lap("khung thoại ẩn tinh linh", 2.0, sp.set_process.bind(false) if not sp.visible else sp.hide)
			(box.get("_frame") as Control).hide()
			await _ui_lap("khung thoại ẩn khung", 2.0)
			(box.get("_frame") as Control).show()
		(dm.get("_box") as Object).call("close")
		await _wait(1.5)
	await _ui_lap("bong bóng nhắc", 4.0, dm.say.bind("sylph", "Cẩn thận, phía trước có tổ ong!", true))
	await _wait(3.0)
	get_tree().set_meta("no_dialogue", true)
	# --- túi đồ
	var gm := get_node(^"/root/GameManager")
	for k in 2:
		await _ui_lap("mở túi đồ lần %d" % (k + 1), 1.0, gm.toggle_inventory)
		await _ui_lap("túi đồ đang mở %d" % (k + 1), 3.0)
		if k == 1:
			var inv: Node = get_tree().current_scene.get_node("InventoryLayer/InventoryUI")
			for nm in ["BookRoughPaper*", "Page?*", "PageStack*"]:
				for c in inv.find_children(nm, "CanvasItem", true, false):
					(c as CanvasItem).hide()
				await _ui_lap("túi đồ ẩn %s" % nm, 2.0)
			get_viewport().disable_3d = true
			await _ui_lap("túi đồ tắt cảnh 3D", 2.0)
			get_viewport().disable_3d = false
		gm.toggle_inventory()
		await _wait(1.5)
	await _ui_lap("trống cuối", 3.0)


func _act_step(delta: float) -> void:
	var before := _act_t
	_act_t += delta
	var foxy := _foxy as Node3D
	var hp := foxy.get_node_or_null("Health")
	if hp:
		hp.set("immune", true)
	foxy.set("passive_stacks", 20)
	var vfx: Object = foxy.get_node_or_null("CombatFeelVfx")
	if vfx == null:
		vfx = foxy.get("combat_vfx")
	match _act:
		"máu thấp":
			vfx.set("_low_hp_target", 0.85)
		"trúng đòn":
			if before == 0.0 or int(_act_t) != int(before):
				vfx.call("on_player_damaged", 60, 100)
		"chém":
			_fight_tap("attack", fmod(_act_t, 0.4) < 0.25)
		"E":
			_fight_tap("skill_e", fmod(_act_t, 4.0) < 0.1)   # dài hơn 4 s thì tung lại
		"R":
			if before == 0.0:
				foxy.set("ultimate_charge", foxy.get("ultimate_charge_max"))
			_fight_tap("ultimate", _act_t < 0.1)


## Pha chiêu R đang chạy (tìm chiêu kẹt): trạng thái, pha Súng, thời gian trong pha, time_scale
func _ult_phase_text() -> String:
	var fsm: Variant = _foxy.get("fsm")
	var st: Object = null
	if fsm != null:
		var states: Variant = (fsm as Object).get("states")
		if states is Dictionary:
			st = (states as Dictionary).get("ultimate")
	if st == null:
		return "trạng thái %s" % _fight_state()
	return "trạng thái %s · súng %s pha %s · trong pha %.1f s · time_scale %.2f · dừng %s · vũ khí %s" % [_fight_state(),
		str(st.get("_is_gun_ultimate")), str(st.get("_gun_ult_phase")), float(st.get("_phase_elapsed")), Engine.time_scale,
		str(get_tree().paused), str(_foxy.get("current_weapon"))]


func _fight_release() -> void:
	for act: String in ["attack", "skill_e", "ultimate"]:
		if InputMap.has_action(act):
			Input.action_release(act)


## Tự đánh: giữ đủ quái quanh Foxy, chém đều 0,25 s bấm / 0,15 s nhả, E ở 30% và 50%, R ở 65% thời gian. Foxy bất tử.
## `fcost=1`: trong trận, máy đo tự gọi _physics_process của Foxy và từng quái để bấm giờ → tách Foxy / quái / phần còn lại
var _fc := [0, 0, 0, 0, 0, 0]   # bước, µs Foxy, µs quái, µs cả bước, µs Foxy lớn nhất, số lần con quái
var _fc_spikes := PackedStringArray()   # bước Foxy > 7 ms: giây trong trận, trạng thái trước → sau


func _fight_cost(delta: float) -> void:
	var t := Time.get_ticks_usec()
	_foxy.set_physics_process(false)
	var st0 := _fight_state()
	_foxy.call("_physics_process", delta)
	var f := Time.get_ticks_usec() - t
	_fc[1] += f
	_fc[4] = maxi(_fc[4], f)
	if f > 7000:
		_fc_spikes.append("%.1fs %s→%s %d ms" % [_fight_t, st0, _fight_state(), f / 1000])
	for m in _fight_mobs:
		if not is_instance_valid(m) or not (m as Node).is_inside_tree():
			continue
		(m as Node).set_physics_process(false)
		t = Time.get_ticks_usec()
		(m as Node).call("_physics_process", delta)
		_fc[2] += Time.get_ticks_usec() - t
		_fc[5] += 1
	_fc[0] += 1


## Hết vòng đánh: trả lại vật lý cho Foxy + quái mà `_fight_cost` đã tắt để tự bấm giờ (không thì lúc chờ giữa 2 vòng
## Foxy đứng hình – chiêu R kẹt mãi, vòng sau bắt đầu giữa chiêu R của vũ khí trước)
func _fight_cost_restore() -> void:
	if _param("fcost") == "":
		return
	if _foxy != null and is_instance_valid(_foxy):
		_foxy.set_physics_process(true)
	for m in _fight_mobs:
		if is_instance_valid(m):
			(m as Node).set_physics_process(true)


func _fight_step(delta: float) -> void:
	var before := _fight_t
	_fight_t += delta
	var foxy := _foxy as Node3D
	var hp := foxy.get_node_or_null("Health")
	if hp:
		hp.set("immune", true)
	foxy.set("cinematic_lock", false)   # máy đo khóa Foxy từ đầu cho đứng yên – lúc đánh thì mở
	if int(foxy.get("passive_stacks")) < 10:
		foxy.set("passive_stacks", 10)
	for i in range(_fight_mobs.size() - 1, -1, -1):
		if not is_instance_valid(_fight_mobs[i]) or bool(_fight_mobs[i].call("is_dead")):
			_fight_mobs.remove_at(i)
			_fight_kills += 1
	if int(_fight_t * 2.0) != int(before * 2.0) and _fight_mobs.size() < FIGHT_MOBS.size():
		var kind: String = FIGHT_MOBS[randi() % FIGHT_MOBS.size()]
		var mob := _mob_script(kind).new() as Node3D
		get_tree().current_scene.add_child(mob)
		var ang := randf() * TAU
		mob.global_position = foxy.global_position + Vector3(cos(ang) * 3.0, 0.3, sin(ang) * 3.0)
		_fight_mobs.append(mob)
	if _param("dcsrc") != "" and int(_fight_t * 3.0) != int(before * 3.0):
		_src_sample()
	if _param("shot") != "" and not OS.has_feature("web") and int(_fight_t * 5.0) != int(before * 5.0):   # ảnh giữa trận, 5 tấm / giây
		get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [_param("shot"), _dist_label.replace(" ", "_"), int(_fight_t * 5.0)])
	_fight_tap("attack", fmod(_fight_t, 0.4) < 0.25)
	var k := _fight_t / _fight
	_fight_tap("skill_e", (k > 0.3 and k < 0.32) or (k > 0.5 and k < 0.52))
	if k > 0.65 and before / _fight <= 0.65:
		foxy.set("ultimate_charge", foxy.get("ultimate_charge_max"))
	_fight_tap("ultimate", k > 0.65 and k < 0.67)


func _fight_tap(act: String, down: bool) -> void:
	if not InputMap.has_action(act):
		return
	if down and not Input.is_action_pressed(act):
		Input.action_press(act)
	elif not down and Input.is_action_pressed(act):
		Input.action_release(act)


var _portals_off := false


func _physics_process(delta: float) -> void:
	if _fight > 0.0 and _foxy != null and is_instance_valid(_foxy):
		_fight_step(delta)
		if _param("fcost") != "":
			_fight_cost(delta)
		return
	if _act != "" and _foxy != null and is_instance_valid(_foxy):
		_act_step(delta)
		return
	if not _walk or _foxy == null or not is_instance_valid(_foxy) or not (_foxy as Node).is_inside_tree():
		return
	if not _portals_off:   # vòng chạy thử không lọt vào cửa sang màn khác (Hang Núi: Foxy cũ bị tách khỏi màn → bản web sập)
		_portals_off = true
		for rp: Node in get_tree().root.find_children("*", "Area3D", true, false):
			if rp is RegionPortal:
				(rp as RegionPortal).set_enabled(false)
	_walk_a += WALK_SPEED / WALK_R * delta
	var p := _walk_c + Vector3(cos(_walk_a), 0.0, sin(_walk_a)) * WALK_R
	var f := _foxy as Node3D
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, f.global_position.y + 6.0, p.z), Vector3(p.x, f.global_position.y - 12.0, p.z), 1)
	q.exclude = [(_foxy as CollisionObject3D).get_rid()]
	var hit := f.get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		f.global_position = (hit.position as Vector3) + Vector3(0, 0.05, 0)
		if f.has_method("face_direction"):
			f.call("face_direction", Vector3(-sin(_walk_a), 0.0, cos(_walk_a)), true)


## Phân bố thời gian khung trong `sec` giây + so khung chậm (> 34 ms) với khung thường
var _added := []        # node vừa thêm vào cây trong lúc ghi khung (tên + loại), theo khung
var _added_frame := []


## `matdump=<tên>`: 2 khung sau khi node tên chứa chuỗi đó sinh ra, in vật liệu thật của các mesh con (khác mặc định)
func _dump_mats(n: Node) -> void:
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(n):
		return
	var seen := {}
	for g in n.find_children("*", "GeometryInstance3D", true, false) + [n]:
		if not (g is GeometryInstance3D):
			continue
		var gi := g as GeometryInstance3D
		var m: Material = gi.material_override
		var txt := "%s trong_suốt=%.2f vr_end=%.0f vr_fade=%d phủ=%s" % [gi.get_class(), gi.transparency,
			gi.visibility_range_end, gi.visibility_range_fade_mode, str(gi.material_overlay)]
		if m:
			var def: Object = ClassDB.instantiate(m.get_class())
			for p: Dictionary in m.get_property_list():
				var pn := str(p["name"])
				if int(p["usage"]) & PROPERTY_USAGE_STORAGE and m.get(pn) != def.get(pn):
					txt += " %s=%s" % [pn, str(m.get(pn))]
		if not seen.has(txt):
			seen[txt] = true
			_out("  vật liệu %s: %s" % [n.name, txt])


func _on_node_added_rec(n: Node) -> void:
	if _param("stacks") != "" and n is MeshInstance3D:   # `stacks=1`: mesh tạo lúc chơi đến từ hàm nào (bản debug)
		for fr: Dictionary in get_stack():
			if not str(fr["source"]).ends_with("perf_bench.gd"):
				var who := "%s:%s" % [str(fr["source"]).get_file(), fr["function"]]
				_stack_cnt[who] = int(_stack_cnt.get(who, 0)) + 1
				break
	if _param("matdump") != "" and str(n.name).contains(_param("matdump")):
		_dump_mats(n)
	if _rec_frames:
		var sc: Variant = n.get_script()
		var par := n.get_parent()
		_added_frame.append("%s:%s<%s%s" % [n.get_class(), n.name, par.name if par else "",
			(" " + (sc as Script).resource_path.get_file()) if sc is Script else ""])


func _geo_mats(g: Node) -> String:   # vật liệu / mesh đang dùng (đổi → có thể biên dịch shader mới)
	var out := ""
	if g is OmniLight3D:   # đèn: tầm chiếu (vật mới lọt vào tầm → thêm 1 lượt vẽ chiếu đèn)
		return "r%.0f s%s" % [(g as OmniLight3D).omni_range * 2.0, (g as Light3D).shadow_enabled]
	if g is SpotLight3D:
		return "r%.0f s%s" % [(g as SpotLight3D).spot_range * 2.0, (g as Light3D).shadow_enabled]
	if g is Light3D:
		return "s%s" % (g as Light3D).shadow_enabled
	if g is CanvasItem:
		var m := (g as CanvasItem).material
		return str(m.get_instance_id()) if m != null else ""
	var gi := g as GeometryInstance3D
	for m in [gi.material_override, gi.material_overlay]:
		out += str((m as Material).get_instance_id() if m != null else 0) + ","
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		out += str(mi.mesh.get_instance_id() if mi.mesh != null else 0)
		for k in mi.get_surface_override_material_count():
			var sm := mi.get_surface_override_material(k)
			out += "," + str(sm.get_instance_id() if sm != null else 0)
	return out


func _aabb_in_frustum(box: AABB, planes: Array[Plane]) -> bool:
	for pl in planes:   # mặt phẳng hình chóp nhìn của Godot hướng ra ngoài
		var c := box.get_center()
		var e := box.size * 0.5
		var r := absf(pl.normal.x) * e.x + absf(pl.normal.y) * e.y + absf(pl.normal.z) * e.z
		if pl.distance_to(c) > r:
			return false
	return true


func _geo_on(g: Node) -> bool:
	if g is Light3D:
		return (g as Light3D).is_visible_in_tree() and (g as Light3D).light_energy > 0.01
	if g is CanvasItem:
		return (g as CanvasItem).is_visible_in_tree()
	if not (g as Node3D).is_visible_in_tree():
		return false
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm == null:
			return false
		return (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count) > 0
	if g is CPUParticles3D:
		return (g as CPUParticles3D).emitting
	if g is GPUParticles3D:
		return (g as GPUParticles3D).emitting
	return true


func _dist_report(sec: float) -> void:
	_frames.clear()
	_added.clear()
	_added_frame.clear()
	_phys_nodes_acc = 0.0
	if not get_tree().node_added.is_connected(_on_node_added_rec):
		get_tree().node_added.connect(_on_node_added_rec)
	_rec_frames = true
	_recording = true
	_frame_t = 0
	_phys_open = false
	_label.visible = false   # bảng chữ kết quả cũng tốn lần vẽ (mỗi dòng ~25)
	var watch := _param("vischg") != ""   # `vischg=1`: ghi vật hình học vừa hiện / bắt đầu phát hạt (tìm nguồn giật)
	var geos: Array[Node] = []
	var was_on := {}
	if watch:
		var c0 := get_viewport().get_camera_3d()
		for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			if c0 == null or (g as Node3D).global_position.distance_to(c0.global_position) < 90.0:
				geos.append(g)
		geos.append_array(get_tree().root.find_children("*", "CanvasItem", true, false))
		geos.append_array(get_tree().root.find_children("*", "Light3D", true, false))
		for g in geos:
			var on0 := _geo_on(g)
			var st0 := _geo_mats(g) if on0 else ""
			if g is Light3D and on0:
				st0 += " p" + str(Vector3i(((g as Light3D).global_position * 2.0).round()))
			was_on[g] = [on0, st0]
	var end := Time.get_ticks_usec() + int(sec * 1e6)
	var win := [0.0, 0, Time.get_ticks_usec(), []]   # FPS thật từng nửa giây – đúng nhịp ô FPS (`?fps=1`) hiện
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		var now_w := Time.get_ticks_usec()
		win[0] += (now_w - int(win[2])) / 1e6
		win[2] = now_w
		win[1] += 1
		if win[0] >= 0.5:
			win[3].append(roundi(win[1] / win[0]))
			win[0] = 0.0
			win[1] = 0
		if watch:
			var cam := get_viewport().get_camera_3d()
			var cam_planes: Array[Plane] = []
			var cam_pos := Vector3.ZERO
			if cam:
				cam_planes.assign(cam.get_frustum())
				cam_pos = cam.global_position
			for g in geos:
				if not is_instance_valid(g):
					continue
				var on := _geo_on(g)
				if on and g is GeometryInstance3D and cam_planes.size() > 0:   # vật đi vào khung hình cũng tính là "hiện"
					var gi := g as GeometryInstance3D
					if gi.global_position.distance_squared_to(cam_pos) < 90.0 * 90.0:
						on = _aabb_in_frustum(gi.global_transform * gi.get_aabb(), cam_planes)
				var st := _geo_mats(g) if on else ""
				if g is Light3D and on:
					st += " p" + str(Vector3i(((g as Light3D).global_position * 2.0).round()))
				var old: Array = was_on.get(g, [false, ""])
				if on and not bool(old[0]):
					_added_frame.append("hiện:%s/%s" % [g.get_parent().name if g.get_parent() else "", g.name])
				elif on and st != String(old[1]):
					_added_frame.append("đổi vl:%s/%s" % [g.get_parent().name if g.get_parent() else "", g.name])
				was_on[g] = [on, st]
	_recording = false
	_rec_frames = false
	_label.visible = true
	for i in mini(2, _frames.size()):   # 2 khung đầu dính việc tính báo cáo của lượt trước
		_frames.remove_at(0)
		if not _added.is_empty():
			_added.remove_at(0)
	var n := _frames.size()
	if n < 10:
		_out("quá ít khung")
		return
	var ft := PackedFloat32Array()
	for fr in _frames:
		ft.append(float(fr[0]))
	var srt := ft.duplicate()
	srt.sort()
	var total := 0.0
	for v in ft:
		total += v
	var slow := [0, 0.0, 0.0, 0.0, 0.0, 0.0]   # số khung, khung, vật lý, bước, script, vẽ
	var fast := [0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var over50 := 0
	for fr in _frames:
		var bucket: Array = slow if float(fr[0]) > 34.0 else fast
		bucket[0] += 1
		for k in 5:
			bucket[k + 1] += float(fr[k])
		if float(fr[0]) > 50.0:
			over50 += 1
	_out("%s: %d khung · %.1f FPS · p50 %.0f · p90 %.0f · p99 %.0f · max %.0f ms · >34 ms %d%% · >50 ms %d%%" % [
		_dist_label if _dist_label != "" else ("đang chạy" if _walk else "đứng yên"), n, n / (total / 1000.0), srt[n / 2], srt[int(n * 0.9)],
		srt[mini(n - 1, int(n * 0.99))], srt[n - 1], 100 * int(slow[0]) / n, 100 * over50 / n])
	_out("  FPS thật mỗi nửa giây: thấp nhất %s · %s" % [str((win[3] as Array).min()), " ".join(PackedStringArray((win[3] as Array).map(str)))])
	var tot_ph := 0.0
	for fr: Array in _frames:
		tot_ph += float(fr[1])
	_out("  vật lý / khung: %.1f ms = node _physics_process %.1f + còn lại (Jolt, tín hiệu, việc đầu khung) %.1f" % [
		tot_ph / maxf(1.0, _frames.size()), _phys_nodes_acc / maxf(1.0, _frames.size()),
		(tot_ph - _phys_nodes_acc) / maxf(1.0, _frames.size())])
	var dcv := PackedInt32Array()
	for fr in _frames:
		if (fr as Array).size() > 5:
			dcv.append(int(fr[5]))
	if not dcv.is_empty() and _foxy != null and is_instance_valid(_foxy):
		var d0 := dcv[0]
		dcv.sort()
		if int(_fc[0]) > 0:
			var st: float = _fc[0]
			_out("  bước vật lý: Foxy %.2f ms (lớn nhất %.1f) · quái %.2f ms (%.1f con, %.2f ms / con) · số bước %d" % [_fc[1] / st / 1000.0, _fc[4] / 1000.0,
				_fc[2] / st / 1000.0, _fc[5] / st, _fc[2] / maxf(_fc[5], 1) / 1000.0, _fc[0]])
			if not _fc_spikes.is_empty():
				_out("  bước Foxy > 7 ms: " + " · ".join(_fc_spikes))
			_fc_spikes.clear()
			_fc = [0, 0, 0, 0, 0, 0]
		_out("  lần vẽ: đầu %d · giữa %d · nhiều nhất %d · Foxy ở %s" % [d0, dcv[dcv.size() / 2], dcv[dcv.size() - 1],
			str(Vector3i((_foxy as Node3D).global_position.round()))])
	var worst := []
	var tsum := 0.0
	for i in n:
		tsum += float(_frames[i][0])
		if float(_frames[i][0]) > (90.0 if _param("vischg") != "" else 45.0):
			var news: Array = []
			for k in [i - 3, i - 2, i - 1, i]:   # node thêm / vật đổi ở mấy khung trước / trong khung giật
				if k >= 0 and k < _added.size():
					news.append_array(_added[k])
			var dcs := ""   # số lần vẽ 2 khung trước → khung giật → khung sau (có vật mới hiện / mất?)
			for k in [i - 2, i - 1, i, i + 1]:
				if k >= 0 and k < _frames.size() and (_frames[k] as Array).size() > 5:
					dcs += ("/" if dcs != "" else "") + str(int(_frames[k][5]))
			worst.append("%.1fs:%.0f=lý %.0f×%d+kịch %.0f+vẽ %.0f(dc %s)%s" % [tsum / 1000.0, float(_frames[i][0]), float(_frames[i][1]), int(_frames[i][2]),
				float(_frames[i][3]), float(_frames[i][4]), dcs,
				(" [" + ",".join(news.slice(0, 6)) + "]") if not news.is_empty() else ""])
	_out("  khung > 45 ms (giây:ms): " + " ".join(worst.slice(0, 30)))
	if _param("vischg") != "":   # mọi node thêm vào cây trong lượt ghi, theo giây
		var adds := []
		var ts := 0.0
		for i2 in mini(_added.size(), n):
			ts += float(_frames[i2][0])
			if not (_added[i2] as Array).is_empty():
				adds.append("%.1fs:%s" % [ts / 1000.0, ",".join((_added[i2] as Array).slice(0, 4))])
		_out("  node thêm: " + " | ".join(adds.slice(0, 20)))
	for pair in [["khung chậm", slow], ["khung thường", fast]]:
		var b: Array = pair[1]
		var c := maxf(1.0, float(b[0]))
		_out("  %s (%d): khung %.1f · vật lý %.1f (%.2f bước) · script %.1f · vẽ %.1f · còn lại %.1f ms" % [pair[0], b[0],
			b[1] / c, b[2] / c, b[3] / c, b[4] / c, b[5] / c, (b[1] - b[2] - b[4] - b[5]) / c])


func _dc_now() -> float:
	var t := 0.0
	for i in 4:
		await get_tree().process_frame
		t += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	return t / 4.0


func _split_report(group_name: String) -> void:
	var grp := _scene.get_node_or_null(group_name)
	if grp == null:
		_out("không có nhóm " + group_name)
		return
	var base: float = await _dc_now()
	var rows := []
	for c in grp.get_children():
		if not (c is Node3D) or not (c as Node3D).visible:
			continue
		(c as Node3D).visible = false
		var d: float = base - await _dc_now()
		(c as Node3D).visible = true
		await _dc_now()
		if d >= 2.0:
			rows.append([d, c])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	_out("%s: %.0f lần vẽ cả màn" % [group_name, base])
	for r in rows.slice(0, 6):
		var c: Node = r[1]
		var sub := []
		for cc in c.get_children():
			if not (cc is Node3D) or not (cc as Node3D).visible:
				continue
			var b0: float = await _dc_now()
			(cc as Node3D).visible = false
			var dd: float = b0 - await _dc_now()
			(cc as Node3D).visible = true
			if dd >= 2.0:
				sub.append("%s %.0f (%s)" % [cc.name, dd, _kind_name(cc, c) if cc.scene_file_path.is_empty() else cc.scene_file_path.get_file().get_basename()])
		_out("  %s −%.0f: %s" % [c.name, float(r[0]), ", ".join(sub.slice(0, 10))])


func _draws_of(gi: GeometryInstance3D) -> int:
	var extra := 1 if gi.material_overlay != null else 0
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
	elif gi is MultiMeshInstance3D:
		var mm := (gi as MultiMeshInstance3D).multimesh
		if mm == null or mm.visible_instance_count == 0 or mm.instance_count == 0:
			return 0
		mesh = mm.mesh
	elif gi is CPUParticles3D:
		mesh = (gi as CPUParticles3D).mesh
		if not (gi as CPUParticles3D).emitting:
			return 0
	elif gi is GPUParticles3D:
		return (gi as GPUParticles3D).draw_passes + extra
	else:
		return 1 + extra   # Sprite3D, Label3D, CSG…
	if mesh == null:
		return 0
	var d := 0
	for si in mesh.get_surface_count():
		var mat: Material = gi.material_override
		if mat == null and gi is MeshInstance3D:
			mat = (gi as MeshInstance3D).get_surface_override_material(si)
		if mat == null:
			mat = mesh.surface_get_material(si)
		d += 1 + extra
		while mat != null and mat.next_pass != null:
			d += 1
			mat = mat.next_pass
	return d


func _kind_name(n: Node, top: Node) -> String:
	var cur := n
	while cur != null and cur != top:
		if not cur.scene_file_path.is_empty():
			return cur.scene_file_path.get_file().get_basename()
		var scr := cur.get_script() as Script
		if scr != null and cur != n:
			return scr.resource_path.get_file().get_basename()
		cur = cur.get_parent()
	return n.get_class() + "/" + n.name


## Đếm GeometryInstance3D đang hiện theo 3 cấp đường dẫn đầu (dưới màn)
func _visible_geo() -> Dictionary:
	var counts := {}
	for g in _scene.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var path := String(_scene.get_path_to(gi)).split("/")
		var key := "/".join(path.slice(0, mini(3, path.size() - 1))) + " · " + gi.get_class()
		counts[key] = int(counts.get(key, 0)) + 1
	return counts


func _snapshot() -> Dictionary:
	var counts := {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var sc: Script = n.get_script()
		var key := "%s | %s | cha=%s" % [n.get_class(), sc.resource_path.get_file() if sc != null else "",
			String(n.get_parent().name) if n.get_parent() != null else ""]
		counts[key] = int(counts.get(key, 0)) + 1
		for c in n.get_children():
			stack.append(c)
	return counts


## Bật (on = true) / trả lại (on = false) thay đổi của một bước (nhiều thay đổi nối bằng "+")
func _apply(step: String, on: bool) -> void:
	var parts := step.split("+")
	if not on:
		parts.reverse()
	for part in parts:
		_apply_one(part.strip_edges(), on)


var _mesh_saved := {}
var _mesh_cache := {}


func _apply_one(step: String, on: bool) -> void:
	if step.begins_with("dpr "):   # đổi hệ số mật độ điểm ảnh của canvas web (Godot đọc lại mỗi khung)
		if OS.has_feature("web"):
			if on:
				JavaScriptBridge.eval("window.__dpr0 = window.__dpr0 || window.devicePixelRatio; window.devicePixelRatio = %s;" % step.substr(4))
			else:
				JavaScriptBridge.eval("if (window.__dpr0) { window.devicePixelRatio = window.__dpr0; }")
		return
	if step == "tán nhẹ" or step == "tán 1/3":
		_swap_canopies(step == "tán 1/3", on)
		return
	if step.begins_with("ô cây "):   # cạnh ô của TreeBatcher (m)
		for bt in get_tree().get_nodes_in_group(&"tree_batcher"):
			if on:
				bt.set_meta("bench_cell0", bt.get("cell_size"))
			bt.call("set_cell_size", float(step.substr(6)) if on else float(bt.get_meta("bench_cell0", 8.0)))
		return
	if step.begins_with("scale "):
		get_tree().root.scaling_3d_scale = float(step.substr(6)) if on else _scale0
		return
	if step in ["ẩn tán", "ẩn thân", "tán 1 lá", "lá đặc"]:
		_tree_parts(step, on)
		return
	match step:
		"nửa độ phân giải":
			get_tree().root.scaling_3d_scale = _scale0 * (0.5 if on else 1.0)
		"vật lý 30Hz":
			if on:
				_ticks0 = Engine.physics_ticks_per_second
			Engine.physics_ticks_per_second = 30 if on else _ticks0
		"cây không bóng":
			var forest := _scene.get_node_or_null("Forest")
			if forest != null:
				for g in forest.find_children("*", "GeometryInstance3D", true, false):
					var gi := g as GeometryInstance3D
					if on:
						_saved[gi] = gi.cast_shadow
						gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					elif _saved.has(gi):
						gi.cast_shadow = _saved[gi]
				if not on:
					_saved.clear()
		"gộp cây", "bỏ gộp cây":   # TreeBatcher: "gộp cây" tạo bộ gộp nếu chưa có (máy tính), "bỏ gộp cây" vẽ từng cây
			var want := (step == "gộp cây") == on
			var batchers := get_tree().get_nodes_in_group(&"tree_batcher")
			if batchers.is_empty() and want:
				batchers = load("res://components/perf/tree_batcher.gd").call("batch_level", _scene, true)
			for b in batchers:
				b.call("set_batched", want)
		"dừng che":   # bộ làm mờ vật che camera (CameraOcclusionController)
			for c in get_tree().get_nodes_in_group(&"camera_occlusion_controller"):
				_set_disabled(c, on)
		"che mỗi khung":
			for c in get_tree().get_nodes_in_group(&"camera_occlusion_controller"):
				c.set("check_interval", 0.0 if on else 0.1)
		"dừng quái":
			for e in get_tree().get_nodes_in_group(&"enemy"):
				_set_disabled(e, on)
		"dừng Gameplay":
			var gp := _scene.get_node_or_null("Gameplay")
			if gp != null:
				_set_disabled(gp, on)
		"tắt hạt":
			for p in _parts:
				p.visible = not on
		"tắt bóng trời":   # bóng đổ của DirectionalLight3D (mức Vừa / Cao bật)
			for l in _scene.find_children("*", "DirectionalLight3D", true, false):
				if on:
					_saved[l] = (l as Light3D).shadow_enabled
					(l as Light3D).shadow_enabled = false
				elif _saved.has(l):
					(l as Light3D).shadow_enabled = _saved[l]
		"tắt glow":
			for w in _scene.find_children("*", "WorldEnvironment", true, false):
				var env := (w as WorldEnvironment).environment
				if env == null:
					continue
				if on:
					_saved[env] = env.glow_enabled
					env.glow_enabled = false
				elif _saved.has(env):
					env.glow_enabled = _saved[env]
		"tắt đèn điểm":   # OmniLight3D / SpotLight3D không chiếu lên vật nào (như điện thoại mức Thấp)
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				if not (l is OmniLight3D or l is SpotLight3D):
					continue
				if on:
					_saved[l] = (l as Light3D).light_cull_mask
					(l as Light3D).light_cull_mask = 0
				elif _saved.has(l):
					(l as Light3D).light_cull_mask = _saved[l]
		"ẩn ánh lửa":   # khối ánh lửa fire_glow (đọc bộ đệm độ sâu) của StylizedFire / lửa phụt
			for g in _scene.find_children("*", "MeshInstance3D", true, false):
				var sm := (g as MeshInstance3D).material_override as ShaderMaterial
				if sm != null and sm.shader != null and sm.shader.resource_path.get_file().begins_with("fire_glow"):
					if on:
						_saved[g] = (g as Node3D).visible
						(g as Node3D).visible = false
					elif _saved.has(g):
						(g as Node3D).visible = _saved[g]
		"ẩn hết":
			for g in _groups:
				g.visible = not on
		"ẩn HUD":   # mọi CanvasLayer dưới root (HUD, nút cảm ứng, số sát thương…) trừ bảng chữ của máy đo
			for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
				if c == _label.get_parent():
					continue
				if on:
					_saved[c] = (c as CanvasLayer).visible
					(c as CanvasLayer).visible = false
				elif _saved.has(c):
					(c as CanvasLayer).visible = _saved[c]
		"tắt vùng", "tắt va cây", "tắt va đất", "dừng bước vật lý", "dừng vật nổi", "dừng script trừ vật nổi":   # chi phí bước vật lý: Area3D dò / thân cây / địa hình / _physics_process (vật nổi = AnimatableBody3D)
			for n in get_tree().root.find_children("*", "", true, false):
				if step == "tắt vùng" and n is Area3D:
					if on:
						_saved[n] = (n as Area3D).monitoring
						(n as Area3D).monitoring = false
					elif _saved.has(n):
						(n as Area3D).monitoring = _saved[n]
				elif step == "tắt va cây" and n is ForestTree or step == "tắt va đất" and n is StaticBody3D and n.has_meta("terrain_generated"):
					for c in n.get_children():
						if c is CollisionShape3D:
							(c as CollisionShape3D).disabled = on
				elif (step == "dừng bước vật lý" or step == "dừng vật nổi" and n is AnimatableBody3D
						or step == "dừng script trừ vật nổi" and not (n is AnimatableBody3D)) and n != self and n != _foxy and not (n is _Edge):
					if on and n.is_physics_processing():
						_saved[n] = true
						n.set_physics_process(false)
					elif not on and _saved.has(n):
						n.set_physics_process(true)
		"tán đặc gộp":   # tán cây gộp vẽ bằng vật liệu đặc (không cắt viền lá) – thử chi phí tô điểm ảnh
			for bt in get_tree().get_nodes_in_group(&"tree_batcher"):
				for mmi in (bt as Node).get_children():
					if not (mmi is MultiMeshInstance3D):
						continue
					var gi := mmi as MultiMeshInstance3D
					var m := gi.material_override as ShaderMaterial
					if on and m != null and m.shader != null and m.shader.resource_path.get_file() in ["tree.gdshader", "tree_mobile.gdshader"]:
						if _solid_shader == null:   # cùng shader, bỏ phần cắt viền lá
							_solid_shader = Shader.new()
							var keep_lines := PackedStringArray()
							for ln in m.shader.code.split("\n"):
								if not ln.strip_edges().begins_with("ALPHA"):
									keep_lines.append(ln)
							_solid_shader.code = "\n".join(keep_lines)
						_saved[gi] = m
						var sol := m.duplicate() as ShaderMaterial
						sol.shader = _solid_shader
						gi.material_override = sol
					elif not on and _saved.has(gi):
						gi.material_override = _saved[gi]
		"ẩn thân gộp", "ẩn tán gộp", "ẩn bụi gộp":   # phần cây trong TreeBatcher
			var part := {"ẩn thân gộp": "Cylinder", "ẩn tán gộp": "Icosphere", "ẩn bụi gộp": "Bush"}[step] as String
			for bt in get_tree().get_nodes_in_group(&"tree_batcher"):
				bt.call("set_part_hidden", part, on)
		"ẩn cỏ", "ẩn hoa", "ẩn dương xỉ":   # MultiMesh trang trí theo tên mesh
			var keys: Array = {"ẩn cỏ": ["grass", "reeds"], "ẩn hoa": ["flower", "clover"], "ẩn dương xỉ": ["fern", "ivy"]}[step]
			var dec := _scene.get_node_or_null("Decor")
			if dec != null:
				for m in dec.find_children("*", "MultiMeshInstance3D", true, false):
					var mm := (m as MultiMeshInstance3D).multimesh
					var nm := mm.mesh.resource_path.get_file() if mm != null and mm.mesh != null else ""
					for k in keys:
						if nm.contains(k):
							if on:
								_saved[m] = (m as Node3D).visible
								(m as Node3D).visible = false
							elif _saved.has(m):
								(m as Node3D).visible = _saved[m]
							break
		"hiện nút chạm":   # nút cảm ứng (TouchHost ẩn khi Foxy bị khóa – máy đo khóa Foxy)
			var tc := get_tree().root.find_child("TouchControls", true, false) as CanvasItem
			if tc != null:
				tc.visible = on
		"dừng HUD":   # dừng xử lý mọi CanvasLayer (HUD vẫn hiện, không cập nhật)
			for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
				if c != _label.get_parent():
					_set_disabled(c, on)
		"dừng màn":   # dừng mọi xử lý của màn (cả Foxy, quái, vật lý trong màn) – camera vẫn vẽ
			_set_disabled(_scene, on)
		"vật lý 60Hz":
			if on:
				_ticks0 = Engine.physics_ticks_per_second
			Engine.physics_ticks_per_second = 60 if on else _ticks0
		_:
			if step.begins_with("ẩn 2d "):   # ẩn 1 phần tử 2D theo tên node (vd PlayerCluster, Avatar)
				var ci := get_tree().root.find_child(step.substr(6), true, false) as CanvasItem
				if ci != null:
					ci.visible = not on
				return
			if step.begins_with("ẩn lớp "):   # ẩn 1 CanvasLayer theo tên node
				for c in get_tree().root.find_children(step.substr(7), "CanvasLayer", true, false):
					(c as CanvasLayer).visible = not on
				return
			if step.begins_with("ẩn nút "):   # ẩn 1 node theo đường dẫn trong màn (vd Decor/Mangroves)
				var nd := _scene.get_node_or_null(NodePath(step.substr(7))) as Node3D
				if nd != null:
					nd.visible = not on
				return
			if step.begins_with("ẩn "):
				for g in _groups:
					if String(g.name) == step.substr(3):
						g.visible = not on


var _tiny_mesh: Mesh
var _solid_mat: StandardMaterial3D
var _solid_shader: Shader


## Thí nghiệm trên cây: ẩn tán / ẩn thân / tán còn 1 lá (giữ draw call) / lá vật liệu đặc (không cắt alpha)
func _tree_parts(step: String, on: bool) -> void:
	var forest := _scene.get_node_or_null("Forest")
	if forest == null:
		return
	var node_name := "Cylinder" if step == "ẩn thân" else "Icosphere"
	if _tiny_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.01, 0.01)
		_tiny_mesh = q
		_solid_mat = StandardMaterial3D.new()
		_solid_mat.albedo_color = Color(0.15, 0.55, 0.2)
	for g in forest.find_children(node_name, "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		match step:
			"ẩn tán", "ẩn thân":
				mi.visible = not on
			"tán 1 lá":
				if on:
					if not _mesh_saved.has(mi):
						_mesh_saved[mi] = mi.mesh
					mi.mesh = _tiny_mesh
				elif _mesh_saved.has(mi):
					mi.mesh = _mesh_saved[mi]
			"lá đặc":
				mi.material_override = _solid_mat if on else null
	if not on and step == "tán 1 lá":
		_mesh_saved.clear()


## Tắt xử lý từng node (cả xử lý nội bộ: AnimationPlayer, hạt…) trong 30 khung, so với 30 khung bật:
## in các node tốn script (_process) / vật lý (_physics_process + Jolt) nhiều nhất. Chạy trên máy tính (ít nhiễu).
func _node_profile() -> void:
	var nodes: Array[Node] = []
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n != self and not (n is _Edge) and not (n is Viewport) and not (n is Camera3D) and (n.is_processing()
				or n.is_physics_processing() or n.is_processing_internal() or n.is_physics_processing_internal()):
			nodes.append(n)
		for c in n.get_children():
			stack.append(c)
	_out("đo %d node" % nodes.size())
	var rows: Array = []
	for n in nodes:
		if not is_instance_valid(n):
			continue
		var on := await _measure_frames(30)
		var st := [n.is_processing(), n.is_physics_processing(), n.is_processing_internal(), n.is_physics_processing_internal()]
		n.set_process(false)
		n.set_physics_process(false)
		n.set_process_internal(false)
		n.set_physics_process_internal(false)
		var off := await _measure_frames(30)
		if is_instance_valid(n):
			n.set_process(st[0])
			n.set_physics_process(st[1])
			n.set_process_internal(st[2])
			n.set_physics_process_internal(st[3])
		var s: Script = n.get_script() if is_instance_valid(n) else null
		var label := "%s (%s)" % [String(n.name), s.resource_path.get_file() if s != null else n.get_class()]
		rows.append([on.x - off.x, on.y - off.y, label])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] + x[1] > y[0] + y[1])
	for r in rows.slice(0, 25):
		_out("%+.3f script %+.3f vật lý  %s" % [r[0], r[1], r[2]])
	_out("XONG")
	if not OS.has_feature("web"):
		get_tree().quit()


## Trung bình script / khối vật lý (ms / khung) trong n khung
func _measure_frames(n: int) -> Vector2:
	_acc_script = 0.0
	_acc_phys = 0.0
	_ticks = 0
	_frame_ms.clear()
	_frame_t = 0
	_phys_open = false
	_recording = true
	for i in n:
		await get_tree().process_frame
	_recording = false
	var f := maxf(1.0, _frame_ms.size())
	return Vector2(_acc_script / f, _acc_phys / f)


## Đổi tán lá cây trong Forest: bản nhẹ (`<kiểu>_lite_canopy.res`) hoặc chỉ giữ 1/3 số lá của bản nhẹ (lá to ra)
func _swap_canopies(third: bool, on: bool) -> void:
	var forest := _scene.get_node_or_null("Forest")
	if forest == null:
		return
	if not on:
		for mi in _mesh_saved:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).mesh = _mesh_saved[mi]
		_mesh_saved.clear()
		return
	for g in forest.find_children("Icosphere", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null:
			continue
		var src := mi.mesh
		var path := src.resource_path
		if path.ends_with("_canopy.res") and not path.ends_with("_lite_canopy.res"):
			var lite_path := path.replace("_canopy.res", "_lite_canopy.res")
			if ResourceLoader.exists(lite_path):
				src = load(lite_path)
		if third:
			if not _mesh_cache.has(src):
				_mesh_cache[src] = ForestTree.decimate_canopy(src, 3, 1.45)
			src = _mesh_cache[src]
		if src != mi.mesh:
			if not _mesh_saved.has(mi):
				_mesh_saved[mi] = mi.mesh
			mi.mesh = src


func _set_disabled(n: Node, on: bool) -> void:
	if on:
		_saved_modes[n] = n.process_mode
		n.process_mode = Node.PROCESS_MODE_DISABLED
	elif _saved_modes.has(n):
		n.process_mode = _saved_modes[n]
		_saved_modes.erase(n)


func _pair(label: String) -> void:
	var a := await _measure()
	_apply(label, true)
	await _wait(SETTLE)
	if _param("shot") != "" and not OS.has_feature("web"):   # `shot=<thư mục>`: chụp màn hình mỗi bước (máy tính)
		_label.visible = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_param("shot"), label.replace("/", "-").replace(" ", "_")])
	var b := await _measure()
	_apply(label, false)
	await _wait(SETTLE)
	# chỉ khi có bộ đếm thời gian GPU (Chrome điện thoại không có – trả số rác rất lớn)
	var gpu_ok: bool = a.rgpu > 0.0 and a.rgpu < 1000.0 and b.rgpu > 0.0 and b.rgpu < 1000.0
	var gpu := "|gpu %.1f>%.1f" % [a.rgpu, b.rgpu] if gpu_ok else ""
	_out("%s: %.1f>%.1f fps|tv %.0f>%.0f p90 %.0f>%.0f ms|sc %.1f>%.1f|vl %.1f>%.1f (%.1f>%.1f)|vẽ %.1f>%.1f%s|%d>%d dc|%dk>%dk" % [
		label, a.fps, b.fps, a.med, b.med, a.p90, b.p90, a.script, b.script, a.phys, b.phys, a.ticks, b.ticks, a.rcpu, b.rcpu, gpu,
		a.draws, b.draws, a.tris, b.tris])


func _measure() -> Dictionary:
	var rid := get_tree().root.get_viewport_rid()
	_acc_script = 0.0
	_acc_phys = 0.0
	_ticks = 0
	_frame_ms.clear()
	_frame_t = 0
	_phys_open = false
	_recording = true
	var rcpu := 0.0
	var rgpu := 0.0
	var draws := 0.0
	var prims := 0.0
	var n := 0
	var end := Time.get_ticks_usec() + int(MEASURE * 1e6)
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		n += 1
		rcpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		rgpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_recording = false
	var f := maxf(1.0, _frame_ms.size())
	var total := 0.0
	for v in _frame_ms:
		total += v
	var sorted := _frame_ms.duplicate()
	sorted.sort()
	var nn := maxf(1.0, n)
	return {
		"fps": f / maxf(total / 1000.0, 0.001),
		"med": sorted[sorted.size() / 2] if sorted.size() > 0 else 0.0,
		"p90": sorted[int(sorted.size() * 0.9)] if sorted.size() > 0 else 0.0,
		"script": _acc_script / f,
		"phys": _acc_phys / f,
		"ticks": _ticks / f,
		"rcpu": rcpu / nn,
		"rgpu": rgpu / nn,
		"draws": int(draws / nn),
		"tris": int(prims / nn / 1000.0),
	}
