class_name ShaderWarmup
extends Node3D

## Vẽ trước (biên dịch sẵn) shader của một màn trong lúc màn hình còn tối – B1 trong PROCESS.md.
##
## Vì sao: renderer Compatibility biên dịch shader lúc vật được vẽ LẦN ĐẦU. Bộ đệm shader trống (bản web thì lần nào
## cũng trống – WebGL không lưu shader đã biên dịch) → khung đầu của map đứng 5–23 s, quái / hiệu ứng / đèn hiện ra lần
## đầu giữa trận lại khựng.
##
## Cách làm:
##   - Gom vật liệu: mọi GeometryInstance3D trong màn (kể cả node đang ẩn – quái đợt sau, hiệu ứng chờ), vật liệu 2D,
##     và tài nguyên trong HẰNG SỐ của script gắn trên node (preload shader / vật liệu / mesh / scene hiệu ứng – đi đệ
##     quy qua script cha, script và scene được preload; bỏ qua scene của màn khác).
##   - Camera riêng đặt rất cao trên màn (không thấy vật nào của màn) + từng lô ô vuông nhỏ trước camera, mỗi ô một vật
##     liệu, dùng chung World3D / môi trường / mặt trời có bóng của màn → biên dịch đúng biến thể màn cần (lượt cơ bản,
##     lượt mặt trời có bóng, bóng đổ, độ sâu; bản instancing cho MultiMesh / hạt).
##   - Mỗi lô vẽ 2 khung: không / có đèn điểm ở gần (đèn điểm không bóng vẽ chung lượt cơ bản → biến thể riêng; hiệu
##     ứng chiêu, checkpoint… bật đèn điểm lúc chạy). Khung có đèn CHỈ cho vật liệu cần (`_needs_omni`): Foxy, quái, mặt
##     đất (ForestTerrain) và vật nằm trong tầm một OmniLight3D có sẵn trong màn – mỗi biến thể tốn ~0,1–0,3 s biên dịch.
##   - Vật liệu lấy từ hằng số script (hiệu ứng) chỉ vẽ bản thường, không đèn; bỏ shader / vật liệu của vùng khác (tên
##     file bắt đầu `desert_`, `mountain_`… khi đang ở map Rừng – chủ yếu shader địa hình / tán cây mà
##     CameraOcclusionController nạp sẵn cho mọi map), trừ vùng có shader đang dùng trong màn.
##   - Cỡ lô tự chỉnh theo thời gian khung → trang web không treo, có % tiến độ.
##   - Giữ tham chiếu vật liệu / shader đã vẽ của các scene thuộc cùng một map (`_keep`, nhóm `keep_key`) → chết / chơi
##     lại / ra Menu rồi vào lại / đi map ↔ màn boss không phải biên dịch lại (shader GL bị xóa khi không còn vật liệu
##     nào dùng). Sang map khác thì nhả.
##   - Vật liệu tạo bằng code lúc chạy (StandardMaterial3D.new()…): theo danh mục `RUNTIME_CATALOG` – mỗi script
##     trong màn kéo theo các tổ hợp tính năng vật liệu nó tạo (dựng lại danh mục khi sửa code tạo vật liệu).
## Không bắt được: ShaderMaterial / Shader tạo bằng code (Shader.new() + code chuỗi), script chỉ được gọi qua
## class_name mà không gắn / preload trong màn – những thứ này vẫn biên dịch lúc hiện ra lần đầu.
##
## Dùng: `await ShaderWarmup.warm(level, func(t: float): …, "map0")` – Level tự gọi khi vào màn (`warmup_shaders`).
##
## `split` (điện thoại, 12/2026): màn tải CHỈ chờ phần cần ngay – 2D, sprite / chữ 3D / hạt, vật liệu không thử độ sâu,
## rồi 2 khung vẽ bằng camera thật ở chỗ xuất phát (mọi thứ trong khung hình biên dịch luôn). Phần còn lại vẽ dần trong
## lúc chơi (`_background`): vài vật liệu mỗi khung, đặt dọc tia nhìn của camera thật nhưng chôn sâu dưới mặt đất chỗ
## Foxy đứng (vẫn được vẽ → biên dịch đúng biến thể của màn, nhưng bị mặt đất che), khung nào có biên dịch thì nghỉ vài
## khung. Đo trên điện thoại (Mali-G57): mỗi chương trình shader ~55–70 ms, mỗi map 136–195 chương trình → vẽ trước
## hết thì màn tải thêm 10–15 s; phần nhìn thấy lúc vào màn chỉ ~50 chương trình.

const FlashLight := preload("res://components/perf/flash_light.gd")
## Ô vuông mỗi lô: tối đa COLS × COLS
const COLS := 8
const SPACING := 0.55
const DISTANCE := 6.0
## Camera vẽ trước đặt cao hơn gốc màn chừng này (ngoài tầm mọi vật của màn)
const HEIGHT := 3000.0
const BATCH_START := 6
const BATCH_MAX := 64
## Lô vẽ nhanh hơn ngưỡng này (ms, cả 2 khung) thì tăng gấp đôi cỡ lô, chậm hơn FRAME_SLOW_MS thì giảm nửa
const FRAME_FAST_MS := 80.0
const FRAME_SLOW_MS := 500.0
## Không đi sâu quá chừng này lớp hằng số script / scene lồng nhau
const MAX_DEPTH := 8
const SPRITE_PROPS := ["billboard", "shaded", "double_sided", "transparent", "alpha_cut", "no_depth_test",
	"fixed_size", "texture_filter", "alpha_antialiasing_mode"]
const INSTANCED_TYPES := ["MultiMeshInstance3D", "CPUParticles3D", "GPUParticles3D"]
const PC_SHADERS := ["fire_glow.gdshader", "flow_water.gdshader", "screen_vfx_overlay.gdshader", "forest_terrain_mesh.gdshader", "forest_terrain_fade.gdshader",
	"desert_terrain_mesh.gdshader", "desert_terrain_fade.gdshader", "mountain_terrain_mesh.gdshader", "mountain_terrain_fade.gdshader"]
const MOBILE_SHADERS := ["fire_glow_lite.gdshader", "flow_water_lite.gdshader", "flow_water_opaque_lite.gdshader", "screen_vfx_overlay_lite.gdshader", "forest_terrain_lite.gdshader", "forest_terrain_fade_lite.gdshader",
	"desert_terrain_lite.gdshader", "desert_terrain_fade_lite.gdshader", "tree_mobile.gdshader", "tree_core_mobile.gdshader", "tree_bark_mobile.gdshader", "mountain_terrain_lite.gdshader", "mountain_terrain_fade_lite.gdshader"]
## Shader 2D vẽ trên lưới (OverlayGrid) – bản dựng cho mesh khác bản dựng cho ô vuông nên phải vẽ trước bằng lưới
const OverlayGrid := preload("res://components/perf/overlay_grid.gd")
const GRID_SHADERS := ["screen_vfx_overlay_lite.gdshader"]
const RUNTIME_CATALOG := "res://data/perf/runtime_materials.tres"

static var _running := 0
static var _keep_group := ""
static var _keep: Dictionary = {}   # đường dẫn scene → [vật liệu]
static var _quad: QuadMesh
static var _white: ImageTexture
## Số liệu lần chạy gần nhất (cho công cụ đo): items, canvas, frames, ms
static var last_stats := {}
static var last_keys: Array[String] = []
## Tùy chọn (công cụ đo bật / tắt để so): vẽ thêm khung có đèn điểm; đọc hằng số script; vẽ cả bản instancing cho
## vật liệu lấy từ hằng số script
static var opt_omni := true
## Phần chờ (split) có được vẽ dần trong lúc chơi không. TẮT (đo 13/12 trên điện thoại, map Rừng mức Vừa): mỗi lần biên
## dịch chặn ~140 ms (máy thử không có KHR_parallel_shader_compile), vẽ dần ~190 chương trình làm khựng 150–850 ms liên tục
## 20–30 s sau khi vào màn (18 FPS). Tắt đi: shader chỉ biên dịch khi vật thật sự hiện ra – đứng / chạy 32–36 FPS, chỉ
## khựng lần đầu tung một chiêu / gặp một loại quái. Bật lại để thử: `bg=1` (PerfBench).
static var opt_background := false
## Phần chờ (split): hiệu ứng vũ khí / chiêu của Foxy (mọi thứ đọc từ hằng số script trong entities/player_3d/) vẫn vẽ ở
## màn tải – chắc chắn dùng tới, lần đầu vẽ trên điện thoại khựng 150–420 ms (trình điều khiển biên dịch lúc vẽ thật).
static var opt_player_now := true
static var opt_scripts := true
static var opt_script_instanced := false
## Vẽ trước cả vật liệu tạo bằng code lúc chạy (danh mục RUNTIME_CATALOG)
static var opt_runtime := true
static var _catalog: Resource
## Công cụ đo: lô 1 mục, ghi thời gian từng mục vào last_stats["profile"] = [[ms, mô tả], …]
static var opt_profile := false
## Vẽ dần trong lúc chơi: lô tối đa / khung chậm hơn chừng này (ms – có biên dịch) thì nghỉ `BG_COOL` khung
## Phần chờ (split): số khung tối đa vẽ bằng camera thật
const SPLIT_MAX_FRAMES := 10
const BG_MAX := 16
const BG_MAX_COMPILE := 4
const BG_SLOW_MS := 40.0
const BG_COOL := 3
const BG_COOL_MOBILE := 5
## Điểm đặt: dọc tia nhìn, xa hơn Foxy chừng này (m) – dưới mặt đất chỗ Foxy đứng; thu nhỏ lô (vật lọt ra cũng chỉ ~1 px)
const BG_BURY := 30.0
const BG_SCALE := 0.05
## Phần vẽ dần đang chạy (công cụ đo / test): {"items", "done", "ms", "slow"}
static var bg_stats := {}

var runtime_added := 0          # số mẫu vật liệu tạo lúc chạy đã thêm (để đo)
var _items: Array = []          # {"mat", "inst", "shadow", "omni"} | {"node": GeometryInstance3D, "omni"}
var _from_script := false       # đang đọc hằng số script → mục mới không vẽ khung có đèn
var _player_scan := false       # đang đọc script của Foxy (entities/player_3d/) → mục vẽ ngay cả khi split
var _item_of: Dictionary = {}   # khóa vật liệu → chỉ số trong _items
var _canvas: Array = []
var _canvas_keys: Dictionary = {}
var _sprite_keys: Dictionary = {}
var _seen: Dictionary = {}      # script / scene / mesh đã duyệt (instance id)
var _skip_scenes: Dictionary = {}
var _active := false
var _omni_all := false           # mục mới của vật đang duyệt cần biến thể có đèn
var _lights: Array = []          # [vị trí, tầm] của OmniLight3D trong màn
var _later: Array = []           # split: mục vẽ dần trong lúc chơi
var _prof_linked := 0            # opt_profile: số chương trình đã biên dịch ở mục trước
var _cur_d := -1.0               # khoảng cách tới Foxy của vật đang duyệt (−1: hằng số script – vẽ dần trước tiên)
var _player_pos := Vector3.ZERO
var _has_player := false
var _other_regions: Array = []   # tên vùng khác (lọc hằng số script)
var _now_roots: Array[Node] = []
var _future_lights: Array = []
## Màn dùng `FlashLight` (sân Vô Tận): đèn chỉ chiếu vật đã đánh dấu → chỉ vật đó cần biến thể có đèn
var _marked_only := false
var _force_omni := false         # đang đọc `WARM_LIT` của một script
var _always_lit := false         # vật đang duyệt đứng yên trong tầm một đèn đặt sẵn → không bao giờ cần bản không đèn
var _steady: Array = []          # [vị trí, tầm] đèn phủ cả phòng, lúc nào cũng bật (`FlashLight.STEADY_GROUP`)
var _region_used := {}           # tên file shader / vật liệu vùng khác mà màn đang dùng (không lọc)
const REGIONS := ["forest", "desert", "swamp", "mountain", "endless"]


static func is_running() -> bool:
	return _running > 0


## Vẽ trước shader của `level` (đã ở trong cây). `progress.call(t)` với t 0..1 sau mỗi lô. `keep_key` = nhóm giữ
## shader (vd map + màn boss + hang của nó); rỗng = không giữ. Trả về số mục đã vẽ.
## `now_roots`: vật dưới các node này vẽ ngay cả khi `split` (quái sắp ra trận). `future_lights`: [[vị trí, tầm]…] đèn điểm
## sẽ bật lúc chơi (chớp của chiêu) – màn chưa có đèn nào thì mặt sàn, cảnh vật cũng phải vẽ trước biến thể có đèn.
static func warm(level: Node, progress := Callable(), keep_key := "", split := false, now_roots: Array[Node] = [],
		future_lights: Array = []) -> int:
	var w := ShaderWarmup.new()
	w._now_roots = now_roots
	w._future_lights = future_lights
	w.name = "ShaderWarmup"
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	w.add_to_group(&"no_distance_cull")   # DistanceCuller không đặt tầm ẩn cho ô vẽ dần (nhỏ, ở xa)
	w.add_to_group(&"xray_ignore")
	level.add_child(w)
	var n: int = await w._run(level, progress, keep_key, split)
	if is_instance_valid(w):
		if w._later.is_empty() or not opt_background:
			w.queue_free()
		else:
			w._background()   # tự giải phóng khi xong
	return n


func _run(level: Node, progress: Callable, keep_key: String, split := false) -> int:
	_running += 1
	_active = true
	var t0 := Time.get_ticks_msec()
	_skip_scenes = _level_scene_paths()
	var pl := get_tree().get_first_node_in_group(&"player") as Node3D
	_has_player = pl != null and pl.is_inside_tree()
	if _has_player:
		_player_pos = pl.global_position
	var region := ""
	var sp := level.scene_file_path
	if sp.begins_with("res://levels/"):
		region = sp.trim_prefix("res://levels/").get_slice("/", 0)
	for r: String in REGIONS:
		if r != region and region != "":
			_other_regions.append(r)
	_collect(level)
	var gm := get_tree().root.get_node_or_null("GameManager")
	if gm != null:
		gm.call("loading_mark", "shader: gom vật liệu")
	var now: Array = _items
	if split:
		now = []
		for it: Dictionary in _items:
			if it.has("node") or _no_depth(it["mat"]) or (opt_player_now and bool(it.get("player", false))):
				now.append(it)
			else:
				_later.append(it)
		_later.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.get("d", -1.0)) < float(y.get("d", -1.0)))
	var vp := get_viewport()
	var prev_cam := vp.get_camera_3d()
	var cam := Camera3D.new()
	cam.name = "WarmCamera"
	if prev_cam:
		cam.fov = prev_cam.fov
		cam.near = prev_cam.near
		cam.far = prev_cam.far
		cam.cull_mask = prev_cam.cull_mask
		cam.environment = prev_cam.environment
		cam.attributes = prev_cam.attributes
		cam.projection = prev_cam.projection
		cam.size = prev_cam.size
	add_child(cam)
	var origin := (level as Node3D).global_position if level is Node3D else Vector3.ZERO
	cam.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3.UP * HEIGHT)
	cam.make_current()
	var lamp := OmniLight3D.new()
	lamp.name = "WarmLamp"
	lamp.omni_range = DISTANCE
	lamp.light_energy = 0.6
	lamp.shadow_enabled = false
	lamp.visible = false
	cam.add_child(lamp)
	lamp.light_cull_mask = 0xFFFFF   # FlashLight vừa giới hạn đèn mới – ô mẫu nằm ở lớp 1
	lamp.position = Vector3(0, 0, -DISTANCE + 1.5)
	# 2D: vẽ một lần ở lớp dưới màn tối, giữ tới cuối
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	for k in _canvas.size():
		var cm := _canvas[k] as ShaderMaterial
		var on_grid := cm != null and cm.shader.resource_path.get_file() in GRID_SHADERS
		var r: Control = (OverlayGrid.new() as Control) if on_grid else ColorRect.new()
		r.size = Vector2(8, 8)
		r.position = Vector2(8 + (k % 40) * 10, 8 + (k / 40) * 10)
		r.material = _canvas[k]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(r)
	# điện thoại mức Thấp + Vừa: đèn điểm không chiếu lên vật nào (SettingsManager.point_lights_off) → khỏi vẽ lượt có đèn
	var settings := get_node_or_null("/root/SettingsManager")
	var use_omni := opt_omni and not (settings != null and settings.has_method("point_lights_off") \
			and bool(settings.call("point_lights_off")))
	var total := now.size()
	var done := 0
	var batch := BATCH_START
	var frames := 0
	var profile: Array = []
	_prof_linked = _glz_linked()
	if opt_profile:
		batch = 1
	# khung đầu sau khi đổi camera chỉ vẽ lượt bóng, chưa vẽ lượt màu → bỏ một khung, không thì mục đầu tiên bị sót
	await _next_frame()
	frames += 1
	while done < total:
		var group := Node3D.new()
		cam.add_child(group)
		var end := mini(done + batch, total)
		var no_lamp: Array[Node] = []
		var nodes: Array[Node] = []
		var lit := 0
		for k in range(done, end):
			var node := _place(group, now[k], k - done)
			nodes.append(node)
			if now[k].get("omni", false):
				lit += 1
			else:
				no_lamp.append(node)
		var f0 := Time.get_ticks_usec()
		lamp.visible = false
		for k in range(done, end):   # chỉ cần bản có đèn → khung không đèn thì ẩn
			if use_omni and now[k].get("omni", false) and not now[k].get("plain", true):
				(nodes[k - done] as Node3D).visible = false
		await _next_frame()
		frames += 1
		if use_omni and lit > 0:
			for k in range(done, end):
				if now[k].get("omni", false):
					(nodes[k - done] as Node3D).visible = true
			for node in no_lamp:
				node.free()
			lamp.visible = true
			await _next_frame()
			frames += 1
		var dt := (Time.get_ticks_usec() - f0) / 1000.0
		group.free()
		if opt_profile:
			profile.append([dt, "%s (+%d chương trình)" % [_describe(now[done]), _glz_linked() - _prof_linked]])
			_prof_linked = _glz_linked()
		done = end
		if opt_profile:
			batch = 1
		elif dt < FRAME_FAST_MS:
			batch = mini(batch * 2, BATCH_MAX)
		elif dt > FRAME_SLOW_MS:
			batch = maxi(batch / 2, 1)
		if progress.is_valid():
			progress.call(float(done) / float(total))
	if is_instance_valid(prev_cam) and vp.get_camera_3d() == cam:
		prev_cam.make_current()
	cam.free()
	layer.free()   # ô 2D mồi đã vẽ – không để hiện trong lúc chơi (phần vẽ dần giữ node này)
	if gm != null:
		gm.call("loading_mark", "shader: vẽ vật liệu")
	if split:
		# khung nhìn thật ở chỗ xuất phát (game đang dừng – bộ gộp cây chưa tự chọn ô): vật liệu trong khung hình biên dịch
		var game_cam := vp.get_camera_3d()
		if game_cam != null:
			get_tree().call_group(&"tree_batcher", &"refresh", game_cam)
		# cho game chạy vài khung dưới màn tải (hạt bắt đầu bay, quái cử động…) tới khi 2 khung liền không biên dịch gì
		var tree := get_tree()
		var was_paused := tree.paused
		tree.paused = false
		var calm := 0
		var linked := _glz_linked()
		for i in SPLIT_MAX_FRAMES:
			var f1 := Time.get_ticks_usec()
			await _next_frame()
			frames += 1
			if not is_instance_valid(self):
				return total
			# web: khung yên = không biên dịch chương trình mới (máy chậm thì khung nào cũng > BG_SLOW_MS – hang Núi từng
			# chạy đủ SPLIT_MAX_FRAMES); nền khác: theo thời gian khung
			var now_linked := _glz_linked()
			var quiet := now_linked == linked if now_linked >= 0 else (Time.get_ticks_usec() - f1) / 1000.0 < BG_SLOW_MS
			if opt_profile:
				profile.append([(Time.get_ticks_usec() - f1) / 1000.0, "khung thật #%d (+%d chương trình)" % [i, now_linked - linked]])
			linked = now_linked
			calm = calm + 1 if quiet else 0
			var calm_need := 1 if now_linked >= 0 else 2
			if calm >= calm_need and i >= 2:
				break
		tree.paused = was_paused
		if gm != null:
			gm.call("loading_mark", "shader: khung thật (%d)" % frames)
		if progress.is_valid():
			progress.call(1.0)
	_remember(keep_key, level.scene_file_path)
	last_stats = {"items": total, "canvas": _canvas.size(), "frames": frames, "ms": Time.get_ticks_msec() - t0,
		"runtime": runtime_added}
	if split:
		last_stats["later"] = _later.size()
		last_stats["player_now"] = now.filter(func(it: Dictionary) -> bool: return bool(it.get("player", false))).size()
		var kinds := {}
		for it: Dictionary in now:
			var k := (it["node"] as Node).get_class() if it.has("node") else _describe(it)
			kinds[k] = int(kinds.get(k, 0)) + 1
		last_stats["now_kinds"] = kinds
	if opt_profile:
		last_stats["profile"] = profile
	_active = false
	_running -= 1
	return total


## Tổ hợp tính năng của BaseMaterial3D (cờ / kiểu / có ảnh hay không) – cùng tổ hợp thì cùng shader
static func _feature_key(m: Material) -> String:
	var parts := PackedStringArray([m.get_class()])
	for p: Dictionary in m.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE):
			continue
		var t := int(p["type"])
		if t == TYPE_BOOL or t == TYPE_INT:
			parts.append("%s=%s" % [p["name"], m.get(p["name"])])
		elif t == TYPE_OBJECT:
			parts.append("%s:%d" % [p["name"], int(m.get(p["name"]) != null)])
	return ",".join(parts)


## Vẽ dần vật liệu của một cảnh SẼ xuất hiện sau (Boss Vô Tận) ngay trong lúc chơi, từng cái một, chỉ khi `may_run` trả về
## true (bảng chọn / Cửa hàng đang mở – một nhịp dịch shader không ai thấy). `root` ngoài cây cũng được (đèn trong đó bị bỏ);
## xong thì `root` được giải phóng. Trả về bộ đang chạy.
static func trickle(level: Node, root: Node, may_run: Callable) -> ShaderWarmup:
	var w := ShaderWarmup.new()
	w.name = "ShaderTrickle"
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	w.add_to_group(&"no_distance_cull")
	w.add_to_group(&"xray_ignore")
	w._may_run = may_run
	level.add_child(w)
	w._skip_scenes = _level_scene_paths()
	for l: Node in root.find_children("*", "Light3D", true, false):
		l.free()
	root.add_to_group(FlashLight.GROUP)      # vật nhận đèn chớp = vật đã đánh dấu (như cả sân)
	w._collect(root)
	root.queue_free()
	w._later = w._items.duplicate()
	w._background()
	return w


## Thêm vật dưới `root` vào phần đang vẽ dần (split) – vd. bản mờ của vật che dựng sau khi màn tải đóng. Trả về false nếu
## không còn phần vẽ dần nào đang chạy.
static func enqueue(root: Node) -> bool:
	if _bg_inst == null or not is_instance_valid(_bg_inst) or root == null:
		return false
	var w := _bg_inst
	var n0 := w._items.size()
	w._collect(root)
	for k in range(n0, w._items.size()):
		w._later.append(w._items[k])
	bg_stats["items"] = w._later.size()
	return true


static var _bg_inst: ShaderWarmup = null
var _may_run := Callable()


## Số chương trình shader đã biên dịch (lớp đệm WebGL `tools/web/gl_lazy.js`), −1 nếu không có
static func _glz_linked() -> int:
	if not OS.has_feature("web"):
		return -1
	var v: Variant = JavaScriptBridge.eval("window.__glz ? window.__glz.linked : -1", true)
	return int(v) if v != null else -1


## Vật liệu không thử độ sâu (vẽ đè lên mọi thứ) – chôn dưới đất cũng hiện → vẽ trước luôn trong màn tải
static func _no_depth(m: Material) -> bool:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).no_depth_test
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		return (m as ShaderMaterial).shader.code.contains("depth_test_disabled")
	return false


## Vẽ dần phần còn lại trong lúc chơi (split). Mỗi khung một lô nhỏ đặt dọc tia nhìn của camera đang dùng, chôn dưới mặt
## đất chỗ Foxy đứng; khung có biên dịch (chậm) → lô nhỏ lại + nghỉ vài khung, khung nhanh → lô gấp đôi.
func _background() -> void:
	var t0 := Time.get_ticks_msec()
	var i := 0
	var batch := 1
	var slow := 0
	bg_stats = {"items": _later.size(), "done": 0, "ms": 0, "slow": 0}
	_bg_inst = self
	# đợi màn tải đóng hẳn – không chen vào lúc màn tải đang mờ đi (người chơi vẫn đang chờ)
	var gm := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	while gm != null and bool(gm.call("is_loading_open")):
		await _next_frame()
		if not is_instance_valid(self):
			return
	t0 = Time.get_ticks_msec()
	while i < _later.size():
		if not is_instance_valid(self):
			return
		if not is_inside_tree():   # màn tạm tách khỏi cây (RegionTravel giữ màn) – chờ
			if DisplayServer.get_name() == "headless":
				await (Engine.get_main_loop() as SceneTree).process_frame
			else:
				await RenderingServer.frame_post_draw
			continue
		var cam := get_viewport().get_camera_3d()
		if cam == null or not cam.is_inside_tree() or (_may_run.is_valid() and not _may_run.call()):
			await _next_frame()
			continue
		var group := Node3D.new()
		add_child(group)
		group.top_level = true
		var fwd := -cam.global_basis.z
		var d := 12.0
		var pl := get_tree().get_first_node_in_group(&"player") as Node3D
		if pl != null and pl.is_inside_tree():
			d = cam.global_position.distance_to(pl.global_position)
		group.global_transform = Transform3D(cam.global_basis.orthonormalized().scaled(Vector3.ONE * BG_SCALE),
				cam.global_position + fwd * (d + BG_BURY))
		var end := mini(i + batch, _later.size())
		var lit := false
		for k in range(i, end):
			_place(group, _later[k], k - i)
			lit = lit or bool(_later[k].get("omni", false))
		var prev_linked := _glz_linked()
		var f0 := Time.get_ticks_usec()
		await _next_frame()
		if not is_instance_valid(self):
			return
		if lit and _may_run.is_valid() and not _lights_off():      # bản có đèn chớp chiếu vào
			var lamp := OmniLight3D.new()
			group.add_child(lamp)
			lamp.light_cull_mask = 0xFFFFF
			lamp.position = Vector3(0, 0, -DISTANCE + 1.5)
			lamp.omni_range = DISTANCE * BG_SCALE
			await _next_frame()
			if not is_instance_valid(self):
				return
		var dt := (Time.get_ticks_usec() - f0) / 1000.0
		var now_linked := _glz_linked()
		group.free()
		i = end
		bg_stats["done"] = i
		var compiled := prev_linked >= 0 and now_linked > prev_linked
		if compiled or dt > BG_SLOW_MS:
			slow += 1
			batch = 1
			for c in BG_COOL_MOBILE:
				await _next_frame()
				if not is_instance_valid(self):
					return
		elif dt < 20.0:
			batch = mini(batch + 1, BG_MAX_COMPILE)
	bg_stats["ms"] = Time.get_ticks_msec() - t0
	bg_stats["slow"] = slow
	queue_free()


## Điện thoại mức Thấp + Vừa: đèn điểm không chiếu lên vật nào.
func _lights_off() -> bool:
	var settings := get_node_or_null("/root/SettingsManager")
	return settings != null and settings.has_method("point_lights_off") and bool(settings.call("point_lights_off"))


## Chờ tới khi khung vừa đặt vật đã được vẽ xong. Bản headless (server / autotest) không vẽ khung nào nên
## frame_post_draw không bao giờ phát → chờ khung xử lý thay (không biên dịch gì, chỉ chạy đúng luồng).
func _next_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


# --- Gom vật liệu ------------------------------------------------------------

func _collect(root: Node) -> void:
	_lights.clear()
	_steady.clear()
	_marked_only = root.is_in_group(FlashLight.GROUP)
	var settings := get_node_or_null("/root/SettingsManager")
	var lights_off := settings != null and settings.has_method("point_lights_off") and bool(settings.call("point_lights_off"))
	if not lights_off:
		for l: Node in root.find_children("*", "OmniLight3D", true, false):
			var o := l as OmniLight3D
			if not o.shadow_enabled and o.light_energy > 0.0:
				_lights.append([o.global_position, o.omni_range])
				if o.is_in_group(FlashLight.STEADY_GROUP):
					_steady.append(_lights.back())
		_lights.append_array(_future_lights)
	var scripts: Array[Script] = []
	var script_ids := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == self:
			continue
		stack.append_array(n.get_children())
		if n is GeometryInstance3D:
			_omni_all = _needs_omni(n as GeometryInstance3D) or (not _marked_only and (n is CPUParticles3D or n is GPUParticles3D))   # hạt bay vào tầm đèn bất kỳ lúc nào
			_cur_d = (n as Node3D).global_position.distance_to(_player_pos) if _has_player and (n as Node3D).is_inside_tree() else 0.0
			_always_lit = _in_steady_light(n as GeometryInstance3D)
			_player_scan = _now_roots.any(func(r: Node) -> bool: return r.is_ancestor_of(n))
			_from_geometry(n as GeometryInstance3D)
			_player_scan = false
			_omni_all = false
			_always_lit = false
		elif n is CanvasItem:
			_add_canvas((n as CanvasItem).material)
		var s: Variant = n.get_script()
		if s is Script and not script_ids.has((s as Script).get_instance_id()):
			script_ids[(s as Script).get_instance_id()] = true
			scripts.append(s)
	if not opt_scripts:
		return
	# shader / vật liệu vùng khác mà màn đang dùng (vd Rừng dùng desert_foliage của rương / cầu treo, Đầm lầy dùng
	# forest_terrain_mesh) thì không lọc – cả bản mờ khi che camera của nó (`_fade`, `_fade_lite`); shader khác của vùng đó vẫn lọc
	# (trước đây dùng 1 shader là bỏ lọc cả vùng: map Rừng vẽ trước desert_terrain_fade_lite ~110 ms trên điện thoại)
	for it: Dictionary in _items:
		if not it.has("mat"):
			continue
		var m: Material = it["mat"]
		var path := (m as ShaderMaterial).shader.resource_path if m is ShaderMaterial else m.resource_path
		var file := path.get_file()
		for r: String in _other_regions:
			if file.begins_with(r + "_"):
				var base := file.get_basename()
				_region_used[file] = true
				_region_used[base + "_fade." + file.get_extension()] = true
				if base.ends_with("_lite"):
					_region_used[base.trim_suffix("_lite") + "_fade_lite." + file.get_extension()] = true
	_from_script = true
	_cur_d = -1.0
	# script của Foxy trước: hiệu ứng dùng chung với quái vẫn được đánh dấu "của Foxy" (vẽ ngay khi split)
	scripts.sort_custom(func(a: Script, b: Script) -> bool: return _is_player_script(a) and not _is_player_script(b))
	for s: Script in scripts:
		_player_scan = _is_player_script(s)
		_scan_script(s, 0)
	_player_scan = false
	_from_script = false


func _from_geometry(g: GeometryInstance3D) -> void:
	var shadow := g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if g is Label3D or g is SpriteBase3D:
		_add_sprite_like(g, false)
		if g.material_override:
			_add_mat(g.material_override, false, shadow)
		return
	var inst := g is MultiMeshInstance3D or g is CPUParticles3D or g is GPUParticles3D
	_add_mat(g.material_overlay, inst, false)
	if g.material_override:
		_add_mat(g.material_override, inst, shadow)
		return
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(i) if i < mi.get_surface_override_material_count() else null
				_add_mat(m if m else mi.mesh.surface_get_material(i), false, shadow)
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm:
			_add_mesh(mm.mesh, true, shadow)
	elif g is CPUParticles3D:
		_add_mesh((g as CPUParticles3D).mesh, true, shadow)
	elif g is GPUParticles3D:
		var gp := g as GPUParticles3D
		for i in gp.draw_passes:
			_add_mesh(gp.get_draw_pass_mesh(i), true, shadow)


func _add_mesh(mesh: Mesh, inst: bool, shadow: bool) -> void:
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		_add_mat(mesh.surface_get_material(i), inst, shadow)


static func _is_lit(m: Material) -> bool:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and not (m as ShaderMaterial).shader.code.contains("unshaded")


static func _is_player_script(s: Script) -> bool:
	return s != null and s.resource_path.begins_with("res://entities/player_3d/")


func _add_mat(m: Material, inst: bool, shadow: bool) -> void:
	if m == null:
		return
	var key := ""
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh == null:
			return
		match sh.get_mode():
			Shader.MODE_SPATIAL:
				key = "s%d_%d" % [sh.get_instance_id(), int(inst)]
			Shader.MODE_CANVAS_ITEM:
				_add_canvas(m)
				return
			_:
				return
	elif m is BaseMaterial3D:
		key = "m%d_%d" % [m.get_instance_id(), int(inst)]
		if (m as BaseMaterial3D).no_depth_test:
			# vật liệu vẽ đè (thanh máu, dấu "!" của từng quái…): mỗi con một bản chỉ khác màu, cùng shader → vẽ 1 bản
			# (Sa mạc: 140 thanh máu từng tốn ~2 s màn tải trên điện thoại)
			key = "nd%s_%d" % [_feature_key(m).md5_text(), int(inst)]
	elif m is CanvasItemMaterial:
		_add_canvas(m)
		return
	else:
		return
	# hiệu ứng chiêu của Foxy có tính đèn: chớp sáng của chính chiêu đó luôn chiếu lên nó
	var omni := _force_omni or (_omni_all and not _from_script) or (_player_scan and _from_script and not _marked_only and _is_lit(m))
	if _item_of.has(key):
		var it: Dictionary = _items[_item_of[key]]
		if shadow:
			it["shadow"] = true
		if omni:
			it["omni"] = true
		if not _always_lit:
			it["plain"] = true
		it["d"] = minf(float(it["d"]), _cur_d)
		if _player_scan:
			it["player"] = true
	else:
		_item_of[key] = _items.size()
		_items.append({"mat": m, "inst": inst, "shadow": shadow, "omni": omni, "plain": not _always_lit, "d": _cur_d, "player": _player_scan})
	if m.next_pass:
		_add_mat(m.next_pass, inst, false)


func _add_canvas(m: Material) -> void:
	if m == null:
		return
	var key := ""
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh == null or sh.get_mode() != Shader.MODE_CANVAS_ITEM:
			return
		key = "s%d" % sh.get_instance_id()
	elif m is CanvasItemMaterial:
		var c := m as CanvasItemMaterial
		key = "c%d_%d_%d" % [c.blend_mode, c.light_mode, int(c.particles_animation)]
	else:
		return
	if not _canvas_keys.has(key):
		_canvas_keys[key] = true
		_canvas.append(m)


## Label3D / Sprite3D: vật liệu do engine sinh theo cờ (billboard, shaded, alpha cut…) → vẽ một bản sao mỗi bộ cờ
func _add_sprite_like(g: GeometryInstance3D, owned: bool) -> void:
	var is_label := g is Label3D
	var key := "L" if is_label else "S"
	for p: String in SPRITE_PROPS:
		key += "|" + str(g.get(p))
	if is_label:
		key += "|%d" % ((g as Label3D).font.get_instance_id() if (g as Label3D).font else 0)
	if not _sprite_keys.has(key):
		_sprite_keys[key] = true
		var copy: GeometryInstance3D
		if is_label:
			var l := Label3D.new()
			l.text = "Ag"
			l.font = (g as Label3D).font
			l.font_size = 32
			l.outline_size = (g as Label3D).outline_size
			copy = l
		else:
			var sp := Sprite3D.new()
			sp.texture = _white_tex()
			copy = sp
		for p: String in SPRITE_PROPS:
			var v: Variant = g.get(p)
			if v != null:
				copy.set(p, v)
		copy.pixel_size = 0.02 if is_label else 0.4
		_items.append({"node": copy, "omni": false})
	if owned:
		g.free()


func _scan_script(s: Script, depth: int) -> void:
	if s == null or depth > MAX_DEPTH or _seen.has(s.get_instance_id()):
		return
	_seen[s.get_instance_id()] = true
	_add_runtime_materials(s.resource_path)
	for v: Variant in s.get_script_constant_map().values():
		_scan_value(v, depth + 1)
	# `const WARM_INSTANCED := [scene / mesh]`: vật script vẽ bằng MultiMesh lúc chạy → vẽ trước cả bản instancing
	for v: Variant in s.get_script_constant_map().get("WARM_INSTANCED", []):
		if v is Mesh:
			_add_mesh(v, true, true)
		elif v is PackedScene:
			var inst := (v as PackedScene).instantiate()
			for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
				_add_mesh(mi.mesh, true, true)
			inst.free()
	# `const WARM_LIT := [shader / vật liệu]`: vật sinh ra giữa trận ở phòng `FlashLight` mà vẫn nhận đèn → vẽ trước cả bản
	# có đèn (khai đúng shader vật đó DÙNG lúc chạy, không phải vật liệu gốc trong .glb)
	for v: Variant in s.get_script_constant_map().get("WARM_LIT", []):
		_force_omni = true
		_scan_value(v, depth + 1)
		_force_omni = false
	# `static func warm_materials() -> Array[Material]`: vật liệu danh mục không suy ra được (tạo qua hàm rồi sửa tiếp);
	# `static func warm_instanced_materials()`: như trên nhưng vẽ theo instancing (vật liệu mesh của CPUParticles3D / MultiMesh)
	for m: Dictionary in s.get_script_method_list():
		var mname := str(m["name"])
		if mname == "warm_materials" or mname == "warm_instanced_materials":
			for v: Variant in s.call(mname):
				var solid := v is BaseMaterial3D and _is_lit(v) and (v as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
				_add_mat(v as Material, mname == "warm_instanced_materials", solid)   # khối đặc có tính sáng thì đổ bóng
	_scan_script(s.get_base_script(), depth + 1)


## Vật liệu tạo bằng code lúc chạy của script này (danh mục `RUNTIME_CATALOG` – dựng bằng
## tools/build_runtime_material_catalog.gd): mỗi tổ hợp tính năng một mẫu. Mẫu có tính đèn thì vẽ cả khung có đèn điểm
## (khúc gỗ lăn qua đèn lồng…), mẫu đặc thì đổ bóng.
func _add_runtime_materials(path: String) -> void:
	if not opt_runtime or path == "":
		return
	if _catalog == null:
		_catalog = load(RUNTIME_CATALOG) if ResourceLoader.exists(RUNTIME_CATALOG) else Resource.new()
		if _catalog.has_method("restore"):
			_catalog.call("restore")
	var by: Variant = _catalog.get("by_script")
	if not (by is Dictionary) or not (by as Dictionary).has(path):
		return
	var mats: Array = _catalog.get("materials")
	var inst: PackedByteArray = _catalog.get("instanced")
	for k: int in (by as Dictionary)[path]:
		if k >= mats.size():
			continue
		var m := mats[k] as BaseMaterial3D
		if m == null:
			continue
		var lit := m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
		var solid := m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		var is_inst := k < inst.size() and inst[k] == 1
		_add_mat(m, is_inst, lit and solid)
		var key := "m%d_%d" % [m.get_instance_id(), int(is_inst)]
		if _item_of.has(key) and not _marked_only:
			_items[_item_of[key]]["omni"] = true
		runtime_added += 1


## Shader chỉ dùng trên máy tính / chỉ dùng trên điện thoại (cặp đầy đủ ↔ bản nhẹ): script giữ cả hai trong hằng số,
## mỗi máy chỉ vẽ trước bản của mình.
func _other_device(v: Variant) -> bool:
	var sh := v as Shader if v is Shader else ((v as ShaderMaterial).shader if v is ShaderMaterial else null)
	if sh == null:
		return false
	var settings := get_node_or_null("/root/SettingsManager")
	var mobile := settings != null and bool(settings.call("is_mobile"))
	return sh.resource_path.get_file() in (PC_SHADERS if mobile else MOBILE_SHADERS)


## Hằng số script (hiệu ứng, đạn…): vẽ bản thường; bản instancing chỉ khi bật opt_script_instanced
func _scan_value(v: Variant, depth: int) -> void:
	if depth > MAX_DEPTH:
		return
	if (v is Shader or v is Material) and (_other_region(v) or _other_device(v)):
		return
	if v is Material:
		_add_mat(v, false, true)
		if opt_script_instanced:
			_add_mat(v, true, false)
	elif v is Shader:
		var sh := v as Shader
		if sh.get_mode() == Shader.MODE_SPATIAL:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			_add_mat(sm, false, true)
			if opt_script_instanced:
				_add_mat(sm, true, false)
		elif sh.get_mode() == Shader.MODE_CANVAS_ITEM:
			var cm := ShaderMaterial.new()
			cm.shader = sh
			_add_canvas(cm)
	elif v is Mesh:
		if not _seen.has((v as Mesh).get_instance_id()):
			_seen[(v as Mesh).get_instance_id()] = true
			_add_mesh(v, false, true)
	elif v is PackedScene:
		_scan_scene(v, depth)
	elif v is Script:
		_scan_script(v, depth)
	elif v is Array:
		for x: Variant in v:
			_scan_value(x, depth + 1)
	elif v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			_scan_value(x, depth + 1)


## Scene được preload (hiệu ứng, đạn, quái gọi ra…): đọc vật liệu từ SceneState, không tạo node (không chạy script)
func _scan_scene(ps: PackedScene, depth: int) -> void:
	if ps == null or depth > MAX_DEPTH or _seen.has(ps.get_instance_id()):
		return
	_seen[ps.get_instance_id()] = true
	if _skip_scenes.has(ps.resource_path):
		return
	var st := ps.get_state()
	for i in st.get_node_count():
		var type := st.get_node_type(i)
		var inst := INSTANCED_TYPES.has(type)
		var sub := st.get_node_instance(i)
		if sub:
			_scan_scene(sub, depth + 1)
		var sprite: GeometryInstance3D = null
		if type == "Label3D" or type == "Sprite3D" or type == "AnimatedSprite3D":
			sprite = Label3D.new() if type == "Label3D" else Sprite3D.new()
		for j in st.get_node_property_count(i):
			var v: Variant = st.get_node_property_value(i, j)
			var pname := st.get_node_property_name(i, j)
			if sprite and (SPRITE_PROPS.has(pname) or pname == "font"):
				sprite.set(pname, v)
			if v is Script:
				_scan_script(v, depth + 1)
			elif v is Material:
				_add_mat(v, inst, true)
			elif v is Mesh:
				_add_mesh(v, inst, true)
			elif v is MultiMesh:
				_add_mesh((v as MultiMesh).mesh, true, true)
			elif v is PackedScene:
				_scan_scene(v, depth + 1)
		if sprite:
			_add_sprite_like(sprite, true)


## Foxy, quái, mặt đất và vật trong tầm đèn điểm có sẵn → cần biến thể có đèn điểm
func _needs_omni(g: GeometryInstance3D) -> bool:
	if _marked_only:
		return FlashLight.is_marked(g)
	var a: Node = g
	while a != null:
		if a.is_in_group("player") or a.is_in_group("enemy") or a is CharacterBody3D:
			return true
		var sc: Variant = a.get_script()
		if sc is Script and (sc as Script).get_global_name() == &"ForestTerrain":
			return true
		a = a.get_parent()
	return _touches(g, _lights)


## Vật đứng yên (không phải nhân vật) đã đánh dấu, nằm trong tầm một đèn đặt sẵn luôn bật
func _in_steady_light(g: GeometryInstance3D) -> bool:
	if _steady.is_empty() or not (g.layers & FlashLight.PLACED) or not g.is_visible_in_tree():
		return false
	var a: Node = g
	while a != null:
		if a is CharacterBody3D or a is AnimatableBody3D:
			return false
		a = a.get_parent()
	return _touches(g, _steady)


func _touches(g: GeometryInstance3D, lights: Array) -> bool:
	if lights.is_empty():
		return false
	var box := g.global_transform * g.get_aabb()
	for l: Array in lights:
		var p: Vector3 = l[0]
		var r: float = l[1]
		var c := p.clamp(box.position, box.end)
		if c.distance_squared_to(p) <= r * r:
			return true
	return false


## Shader / vật liệu (lấy từ hằng số script) của vùng khác: tên file (của nó hoặc shader của nó) bắt đầu `desert_`…
func _other_region(r: Resource) -> bool:
	if _other_regions.is_empty():
		return false
	var files := [r.resource_path.get_file()]
	if r is ShaderMaterial and (r as ShaderMaterial).shader:
		files.append((r as ShaderMaterial).shader.resource_path.get_file())
	for f: String in files:
		if _region_used.has(f):
			return false
	for reg: String in _other_regions:
		for f: String in files:
			if f.begins_with(reg + "_"):
				return true
	return false


## Đường dẫn scene của các màn (map / boss / phần) – hằng số script trỏ tới màn khác thì không vẽ trước màn đó
static func _level_scene_paths() -> Dictionary:
	var out := {}
	var ml := Engine.get_main_loop() as SceneTree
	var gm: Node = ml.root.get_node_or_null("GameManager") if ml else null
	if gm == null:
		return out
	for e: Variant in gm.get("LEVELS"):
		if e is Dictionary:
			for k: String in ["scene", "boss"]:
				if str(e.get(k, "")) != "":
					out[str(e[k])] = true
			for p: Variant in e.get("parts", []):
				out[str(p)] = true
	return out


# --- Vẽ ------------------------------------------------------------------------

func _place(group: Node3D, item: Dictionary, slot: int) -> Node:
	var pos := Vector3((slot % COLS - (COLS - 1) * 0.5) * SPACING, (slot / COLS - (COLS - 1) * 0.5) * SPACING, -DISTANCE)
	if item.has("node"):
		var node: GeometryInstance3D = item["node"]
		var dup := node.duplicate(0) as GeometryInstance3D
		dup.position = pos
		if dup is CPUParticles3D:   # hạt: có sẵn vài hạt sống ngay khung đầu, gần camera
			var cp := dup as CPUParticles3D
			cp.visible = true
			cp.local_coords = true
			cp.one_shot = false
			cp.emitting = true
			cp.preprocess = minf(cp.lifetime, 1.0)
			cp.scale = Vector3.ONE * 0.3
		group.add_child(dup)
		return dup
	var gi: GeometryInstance3D
	if item["inst"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _quad_mesh()
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		gi = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = _quad_mesh()
		gi = mi
	gi.material_override = item["mat"]
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if item["shadow"] \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.position = pos
	group.add_child(gi)
	return gi


func _describe(it: Dictionary) -> String:
	if it.has("node"):
		return "%s (sprite)" % (it["node"] as Node).get_class()
	var m: Material = it["mat"]
	var what := ""
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		what = "shader " + (sh.resource_path if sh.resource_path != "" else "built-in %d" % sh.get_instance_id())
	else:
		what = "%s %s" % [m.get_class(), m.resource_path if m.resource_path != "" else m.resource_name]
	return "%s%s%s%s" % [what, " INST" if it["inst"] else "", " SHADOW" if it["shadow"] else "", " OMNI" if it["omni"] else ""]


func _remember(keep_key: String, scene_path: String) -> void:
	if keep_key == "":
		return
	if keep_key != _keep_group:
		_keep.clear()
		_keep_group = keep_key
	var keep: Array = []
	var miss: Script = null   # công cụ đo `missmat=1` (PerfBench, không có trong gói xuất): khóa của từng mục đã vẽ
	if get_tree().has_meta("warmup_keys"):
		miss = load("res://" + "tools/perf/missing_mats.gd")
		last_keys.clear()
	for it: Dictionary in _items:
		if it.has("mat"):
			keep.append(it["mat"])
			if miss != null:
				last_keys.append(str(miss.call("key_of", it["mat"])) + (" |INST" if it["inst"] else ""))
	keep.append_array(_canvas)
	_keep[scene_path] = keep


## Nhả shader đang giữ (vd khi cần bộ nhớ)
static func release_kept() -> void:
	_keep.clear()
	_keep_group = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for it: Dictionary in _items:
			if it.has("node") and is_instance_valid(it["node"]):
				(it["node"] as Node).free()
		_items.clear()
		if _active:   # màn bị giải phóng giữa chừng
			_active = false
			_running -= 1


static func _quad_mesh() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.45, 0.45)
	return _quad


static func _white_tex() -> ImageTexture:
	if _white == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white
