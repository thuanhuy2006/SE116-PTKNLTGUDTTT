class_name CameraOcclusionController
extends Node

## Universal whole-object smooth occlusion fader.
## Detects any world geometry blocking the tight Camera3D -> player sightline and smoothly fades
## entire logical objects (stonework, gates, buildings, water inside aqueducts, trees, foliage,
## cave roofs, and cliff chunks) to translucent alpha, then restores exact original materials.

const DESERT_TERRAIN_FADE_SHADER := preload("res://assets/shaders/desert_terrain_fade.gdshader")
const DESERT_TERRAIN_FADE_LITE_SHADER := preload("res://assets/shaders/desert_terrain_fade_lite.gdshader")
const FOREST_TERRAIN_FADE_SHADER := preload("res://assets/shaders/forest_terrain_fade.gdshader")
const FOREST_TERRAIN_FADE_LITE_SHADER := preload("res://assets/shaders/forest_terrain_fade_lite.gdshader")
const MOUNTAIN_TERRAIN_FADE_SHADER := preload("res://assets/shaders/mountain_terrain_fade.gdshader")
const MOUNTAIN_TERRAIN_FADE_LITE_SHADER := preload("res://assets/shaders/mountain_terrain_fade_lite.gdshader")
const DESERT_FOLIAGE_FADE_SHADER := preload("res://assets/shaders/desert_foliage_fade.gdshader")

const CELL_SIZE := 16.0
## Vật che do chiêu dựng ra giữa trận (tảng đá của Búa – DragonRockWall): lưới tam giác + bản mờ dựng sẵn ở màn tải. Để tới
## lúc đá mọc mới dựng thì phải đọc ngược mesh từ GPU – web khựng ~0,8 s.
const SPAWNED_OCCLUDERS: Array[PackedScene] = [preload("res://entities/objects/mountain/mountain_slate_boulder.tscn")]

@export var min_alpha: float = 0.12
@export var occlude_radius: float = 1.05
@export var fade_in_speed: float = 7.5
@export var fade_out_speed: float = 5.5
@export var focus_height: float = 1.0
## Vật mảnh (dây thừng, lan can, cột nhỏ…): cạnh lớn thứ hai của khung bao < giá trị này (m) → không tính là vật che
@export var thin_size: float = 0.35
## Số điểm trên thân Foxy (trong 5) phải bị khuất mới bắt đầu làm mờ – vật chỉ che một góc nhỏ thì bỏ qua.
## Đang mờ thì chỉ cần còn che 1 điểm là giữ mờ (tránh nhấp nháy ở mép).
@export var min_blocked_samples: int = 2
## Dò lại vật che mỗi chừng này giây (không phải mỗi khung – rừng dày có hàng trăm mesh dọc tia nhìn, dò bằng
## GDScript tốn ~0,8 ms / khung trên máy tính, ~5 ms trên điện thoại; 12/2026). Độ mờ vẫn chuyển mượt mỗi khung.
@export var check_interval: float = 0.1

var _player: Node3D
var _mesh_grid: Dictionary = {}       # Vector2i -> Array (MeshInstance3D)
var _indexed_ids: Dictionary = {}     # int (mi id) -> true
var _mesh_obj_ids: Dictionary = {}    # int (mi id) -> int (obj_root id)
var _object_meshes: Dictionary = {}   # int (obj_root id) -> Array (MeshInstance3D)
var _terrain_chunks: Array = []       # Array (MeshInstance3D)
var _template_cache: Dictionary = {}  # Vector2i(orig_mat id, variant) -> Material
## MeshInstance3D (thường ẩn) thuộc group này: vật liệu của nó được dựng sẵn bản mờ lúc màn tải dù chưa phải vật che –
## cho vật che sinh ra lúc đang chơi (`prepare()` chỉ thấy vật đã có trong màn)
const FADE_WARM_GROUP := &"fade_warm"
var _tri_mesh_cache: Dictionary = {}  # int (mesh instance_id) -> Variant (TriangleMesh hoặc null)
var _active_entries: Dictionary = {}  # int (mi id) -> Dictionary
var _pending_nodes: Array = []
var _needs_initial_scan: bool = true
var _occ_cache: Dictionary = {}       # kết quả lần dò gần nhất (int mi id -> MeshInstance3D)
var _mobile: bool = false
var _occ_wait: float = 0.0            # giây còn lại tới lần dò kế tiếp


func _ready() -> void:
	if not is_in_group(&"camera_occlusion_controller"):
		add_to_group(&"camera_occlusion_controller")
	_player = get_parent() as Node3D
	if get_tree() != null and not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	_needs_initial_scan = true
	var sm := get_tree().root.get_node_or_null(^"SettingsManager")
	_mobile = sm != null and bool(sm.call(&"is_mobile"))


func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	for entry_id in _active_entries.keys():
		_deactivate_entry(_active_entries[entry_id])
	_active_entries.clear()
	_tri_mesh_cache.clear()


func _on_node_added(node: Node) -> void:
	if _needs_initial_scan or node == null or _player == null:
		return
	if node == _player or _player.is_ancestor_of(node):
		return
	if node is MeshInstance3D or node is Node3D:
		_pending_nodes.append(node)


func rebuild_index() -> void:
	_mesh_grid.clear()
	_indexed_ids.clear()
	_mesh_obj_ids.clear()
	_object_meshes.clear()
	_terrain_chunks.clear()
	_tri_mesh_cache.clear()
	_pending_nodes.clear()
	_needs_initial_scan = false
	var scan_root := _find_scan_root()
	if scan_root != null:
		_scan_subtree(scan_root, scan_root)


func _find_scan_root() -> Node:
	if get_tree() != null and get_tree().current_scene != null:
		return get_tree().current_scene
	if _player != null:
		var cur: Node = _player
		var root_vp: Node = get_tree().root if get_tree() != null else null
		while cur.get_parent() != null and cur.get_parent() != root_vp:
			cur = cur.get_parent()
		return cur
	return null


## Gọi lúc màn tải còn hiện (Level._warmup): lập chỉ mục + dựng sẵn lưới tam giác của mọi vật có thể che Foxy.
## `generate_triangle_mesh` đọc ngược mesh từ GPU – để tới lần đầu đi ngang sau cây cổ thụ mới dựng thì khựng.
## `defer` (điện thoại): lưới tam giác dựng dần sau khi vào màn, vật gần Foxy trước (`_build_tris_later`) – mỗi lưới là một
## lần đọc ngược GPU, cả màn tốn 1–5 s trên web điện thoại.
func prepare(defer := false) -> void:
	if _player == null or not _player.is_inside_tree():
		return
	rebuild_index()
	var gm := get_tree().root.get_node_or_null("GameManager")
	if gm != null:
		gm.call("loading_mark", "vật che: lập chỉ mục")
	for s: MeshInstance3D in _spawned_samples():
		if not s.mesh.has_meta(&"occ_tri"):
			s.mesh.set_meta(&"occ_tri", s.mesh.generate_triangle_mesh())   # giữ trên mesh dùng chung: qua màn khác vẫn còn
		s.free()
	if defer:
		_build_tris_later()
		if ShaderWarmup.opt_background:   # bản mờ chỉ có ích khi còn được vẽ trước trong nền (mặc định tắt)
			_fade_warmup_later()
		return
	var prof := get_tree().has_meta(&"occ_prof")
	var cost := {}
	for bucket: Array in _mesh_grid.values():
		for mi: MeshInstance3D in bucket:
			var t0 := Time.get_ticks_usec()
			var fresh := mi.mesh != null and not _tri_mesh_cache.has(mi.mesh.get_instance_id())
			_get_triangle_mesh(mi.mesh)
			if prof and fresh:
				var k := mi.mesh.resource_path.get_file() if mi.mesh.resource_path != "" else "%s<%s" % [mi.name, mi.get_parent().name]
				var c: Array = cost.get(k, [0, 0, 0])
				cost[k] = [c[0] + Time.get_ticks_usec() - t0, c[1] + 1, mi.mesh.get_faces().size() / 3 if c[1] == 0 else c[2]]
	if prof:
		get_tree().set_meta(&"occ_prof", cost)
	if gm != null:
		gm.call("loading_mark", "vật che: lưới tam giác")
	_add_fade_warmup()


## Dựng dần lưới tam giác (điện thoại): chỉ vật trong `TRI_NEAR_RADIUS` quanh Foxy (vật xa không che được camera lúc này),
## quét lại mỗi `TRI_RESCAN` khung khi Foxy đi tới chỗ mới; mỗi khung tối đa `TRI_BUDGET_MS`. Trước 13/12 dựng cho MỌI vật
## trong màn với 3 ms / khung – Sa mạc mất ~30–45 s sau khi vào màn, FPS hụt dưới 30 suốt lúc đó. Vật chưa có lưới mà che
## Foxy thì dựng ngay khi cần như cũ.
const TRI_BUDGET_MS := 1.5
const TRI_NEAR_RADIUS := 36.0
const TRI_RESCAN := 20


func _build_tris_later() -> void:
	var gm := get_tree().root.get_node_or_null("GameManager")
	while gm != null and bool(gm.call("is_loading_open")):
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
	var queue: Array = []
	var queued := {}
	var frame := 0
	var last_cell := Vector2i(1 << 30, 0)
	while is_instance_valid(self) and is_inside_tree():
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree() or _player == null or not is_instance_valid(_player):
			return
		frame += 1
		if not _player.is_inside_tree():
			continue
		var pp := _player.global_position
		var cell := Vector2i(floori(pp.x / CELL_SIZE), floori(pp.z / CELL_SIZE))
		if queue.is_empty() and (cell == last_cell or frame % TRI_RESCAN != 0):
			continue
		if cell != last_cell and frame % TRI_RESCAN == 0:
			last_cell = cell
			var r := ceili(TRI_NEAR_RADIUS / CELL_SIZE)
			var found: Array = []
			for cx in range(cell.x - r, cell.x + r + 1):
				for cz in range(cell.y - r, cell.y + r + 1):
					var bucket: Variant = _mesh_grid.get(Vector2i(cx, cz))
					if bucket == null:
						continue
					for mi_v: Variant in bucket:
						if not is_instance_valid(mi_v):
							continue
						var mi := mi_v as MeshInstance3D
						if mi.mesh == null:
							continue
						var mid := mi.mesh.get_instance_id()
						if queued.has(mid) or _tri_mesh_cache.has(mid):
							continue
						var d2 := mi.global_position.distance_squared_to(pp)
						if d2 > TRI_NEAR_RADIUS * TRI_NEAR_RADIUS:
							continue
						queued[mid] = true
						found.append([d2, mi.mesh])
			found.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
			queue.append_array(found)
		var t0 := Time.get_ticks_usec()
		while not queue.is_empty() and (Time.get_ticks_usec() - t0) < TRI_BUDGET_MS * 1000.0:
			var m: Variant = queue.pop_front()[1]
			if is_instance_valid(m):
				_get_triangle_mesh(m as Mesh)


## Bản mờ (trong suốt) của vật liệu vật che là biến thể shader KHÁC bản thường – trước 12/2026 chưa được vẽ trước nên
## lần đầu một cột / tường che Foxy thì trình duyệt điện thoại biên dịch thêm ~100 ms mỗi vật liệu (màn boss Sa mạc:
## khựng 333–410 ms khi chạy quanh sàn). Dựng sẵn bản mờ – mỗi tổ hợp tính năng một mẫu – vào các ô ẩn dưới node
## `FadeWarmup` để ShaderWarmup (chạy ngay sau, cùng lúc màn tải) vẽ trước.
## Ngân sách mỗi khung (ms) khi dựng bản mờ sau khi màn tải đóng
const FADE_BUDGET_MS := 3.0


## Điện thoại: bản mờ của vật che dựng dần SAU khi màn tải đóng (Sa mạc ~1,2 s trên máy thử), rồi đưa vào phần shader đang
## vẽ dần (ShaderWarmup.enqueue). Vật che trước lúc đó vẫn mờ được – bản mờ dựng ngay khi cần như cũ.
func _fade_warmup_later() -> void:
	var gm := get_tree().root.get_node_or_null("GameManager")
	while gm != null and bool(gm.call("is_loading_open")):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await _add_fade_warmup(FADE_BUDGET_MS)
	var holder := get_node_or_null("FadeWarmup")
	if holder != null:
		ShaderWarmup.enqueue(holder)


## Bản mẫu (ngoài cây, chỉ có hình) của từng mesh trong SPAWNED_OCCLUDERS – nơi gọi tự giải phóng
func _spawned_samples() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for ps in SPAWNED_OCCLUDERS:
		var n := ps.instantiate()
		var list := n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D:
			list.append(n)
		for mi: MeshInstance3D in list:
			if mi.mesh == null:
				continue
			var copy := MeshInstance3D.new()
			copy.mesh = mi.mesh
			copy.material_override = mi.material_override
			for i in mi.get_surface_override_material_count():
				copy.set_surface_override_material(i, mi.get_surface_override_material(i))
			out.append(copy)
		n.free()
	return out


## `budget_ms` > 0: dựng dần, mỗi khung tối đa chừng đó ms (gọi bằng await)
func _add_fade_warmup(budget_ms := 0.0) -> void:
	var old := get_node_or_null("FadeWarmup")
	if old != null:
		old.free()
	var holder := Node3D.new()
	holder.name = "FadeWarmup"
	holder.visible = false
	var seen := {}
	var quad := QuadMesh.new()
	var meshes: Array = _terrain_chunks.duplicate()
	for bucket: Array in _mesh_grid.values():
		meshes.append_array(bucket)
	# vật che chỉ sinh ra giữa trận (hoa hạt của Elderroot…): mẫu ẩn thuộc group `fade_warm` để dựng sẵn bản mờ
	for n: Node in get_tree().get_nodes_in_group(FADE_WARM_GROUP):
		if n is MeshInstance3D:
			meshes.append(n)
	for s: MeshInstance3D in _spawned_samples():
		holder.add_child(s)
		meshes.append(s)
	var done_mi := {}
	var done_mat := {}   # vật liệu gốc đã xét (cùng vật liệu dùng chung cho hàng nghìn mesh – xét 1 lần)
	var tf := Time.get_ticks_usec()
	for mi_v: Variant in meshes:
		if budget_ms > 0.0 and Time.get_ticks_usec() - tf > budget_ms * 1000.0:
			await get_tree().process_frame
			if not is_inside_tree():
				holder.free()
				return
			tf = Time.get_ticks_usec()
		if not is_instance_valid(mi_v):
			continue
		var mi := mi_v as MeshInstance3D
		if mi == null or not is_instance_valid(mi) or done_mi.has(mi.get_instance_id()):
			continue
		done_mi[mi.get_instance_id()] = true
		var is_chunk := _is_terrain_chunk(mi)
		var mats: Array[Material] = []
		if mi.material_override != null:
			mats.append(mi.material_override)
		elif mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(si)
				mats.append(m if m != null else mi.mesh.surface_get_material(si))
		for m in mats:
			if m == null:
				continue
			var mk := Vector2i(m.get_instance_id(), 1 if is_chunk else 0)
			if done_mat.has(mk):
				continue
			done_mat[mk] = true
			if not _can_convert_material(m, not is_chunk):
				continue
			var t := _get_or_build_template(m, is_chunk, not is_chunk)
			if t == null:
				continue
			var key := _feature_key(t)
			if seen.has(key):
				continue
			seen[key] = true
			var w := MeshInstance3D.new()
			w.mesh = quad
			w.material_override = t
			holder.add_child(w)
	add_child(holder)


## Tổ hợp tính năng của vật liệu (StandardMaterial3D cùng cờ / cùng chỗ có ảnh dùng chung một shader); ShaderMaterial
## theo shader.
static func _feature_key(m: Material) -> String:
	if m is ShaderMaterial:
		return "sh%d" % ((m as ShaderMaterial).shader.get_instance_id() if (m as ShaderMaterial).shader else 0)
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


## `runtime`: node sinh ra lúc đang chơi – chỉ tính công trình có thân va chạm (tường đá, cột, cầu…). Hiệu ứng chiêu, đạn,
## mảnh vụn không phải vật che; trước 12/2026 chúng cũng bị dựng lưới tam giác (Rồng Gió: khựng 1,2 s trên điện thoại).
func _scan_subtree(root_node: Node, scan_root: Node, runtime := false) -> void:
	var stack: Array = [root_node]
	while not stack.is_empty():
		var cur_v: Variant = stack.pop_back()
		if not is_instance_valid(cur_v):
			continue
		var cur := cur_v as Node
		if cur == null or not cur.is_inside_tree() or cur == _player:
			continue
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if not _indexed_ids.has(mi.get_instance_id()) \
					and not (runtime and not _has_structure_ancestor(mi, scan_root) and not _is_terrain_chunk(mi)) \
					and not _is_excluded_mesh(mi, scan_root):
				_register_mesh(mi, scan_root)
		for child in cur.get_children():
			stack.append(child)


func _is_terrain_chunk(mi: MeshInstance3D) -> bool:
	if mi.name.begins_with("TerrainChunk_"):
		return true
	var p := mi.get_parent()
	if p != null and (p.name == "Terrain" or p is ForestTerrain):
		return true
	return false


func _has_structure_ancestor(mi: MeshInstance3D, scan_root: Node) -> bool:
	var cur: Node = mi.get_parent()
	while cur != null and cur != scan_root:
		if cur is StaticBody3D or cur is AnimatableBody3D or cur is RootGate or cur is CaveRoofFader:
			return true
		cur = cur.get_parent()
	return false


func _resolve_object_root(mi: MeshInstance3D, scan_root: Node) -> Node:
	var cur: Node = mi.get_parent()
	while cur != null and cur != scan_root:
		if (
			cur is StaticBody3D
			or cur is AnimatableBody3D
			or cur is RootGate
			or cur is CaveRoofFader
			or not cur.scene_file_path.is_empty()
		):
			return cur
		cur = cur.get_parent()
	return mi


func _is_excluded_mesh(mi: MeshInstance3D, scan_root: Node) -> bool:
	if mi.mesh == null:
		return true
	var cur: Node = mi
	while cur != null:
		if cur == _player or cur is CharacterBody3D:
			return true
		if (
			cur.is_in_group(&"player")
			or cur.is_in_group(&"enemy")
			or cur.is_in_group(&"enemies")
			or cur.is_in_group(&"xray_ignore")
			or cur.is_in_group(&"pickup")
			or cur.is_in_group(&"amber")
			or cur.is_in_group(&"chest")
		):
			return true
		var lname := cur.name.to_lower()
		if (
			lname.begins_with("chest")
			or lname.begins_with("amber")
			or lname.begins_with("seed_")
			or lname.begins_with("checkpoint")
			or lname.begins_with("gunbullet")
			or lname.begins_with("fantornado")
			or lname.begins_with("swordstorm")
			or lname.begins_with("weapon_")
			or lname.begins_with("vfx")
		):
			return true
		if cur == scan_root:
			break
		cur = cur.get_parent()
	var allow_water := _has_structure_ancestor(mi, scan_root)
	return not _has_any_convertible_material(mi, allow_water)


func _has_any_convertible_material(mi: MeshInstance3D, allow_water: bool) -> bool:
	if mi.material_override != null:
		return _can_convert_material(mi.material_override, allow_water)
	if mi.mesh == null:
		return false
	for s in range(mi.mesh.get_surface_count()):
		var mat := mi.get_surface_override_material(s)
		if mat == null:
			mat = mi.mesh.surface_get_material(s)
		if mat != null and _can_convert_material(mat, allow_water):
			return true
	return false


func _is_dynamic_moving_ancestor(mi: MeshInstance3D) -> bool:
	var cur: Node = mi.get_parent()
	while cur != null:
		var scr := cur.get_script() as Script
		if (
			cur is RootGate
			or cur is AnimatableBody3D
			or (scr != null and (
				# so tên file thay vì `is AqueductRotatableTrough`: script đó gọi autoload SaveManager trực tiếp →
				# tham chiếu kiểu làm Foxy3D không biên dịch được trong autotest (--script)
				String(scr.resource_path).ends_with("aqueduct_rotatable_trough.gd")
				or String(scr.resource_path).ends_with("lift_platform.gd")
				or String(scr.resource_path).ends_with("source_driven_bridge.gd")
			))
		):
			return true
		cur = cur.get_parent()
	return false


func _register_mesh(mi: MeshInstance3D, scan_root: Node) -> void:
	var id := mi.get_instance_id()
	_indexed_ids[id] = true
	if _is_terrain_chunk(mi):
		_terrain_chunks.append(mi)
		return

	var obj_root := _resolve_object_root(mi, scan_root)
	var obj_id := obj_root.get_instance_id()
	_mesh_obj_ids[id] = obj_id
	if not _object_meshes.has(obj_id):
		_object_meshes[obj_id] = []
	(_object_meshes[obj_id] as Array).append(mi)

	var pad := 3.5 if _is_dynamic_moving_ancestor(mi) else 0.35
	var waabb: AABB = mi.global_transform * mi.get_aabb()
	var min_cx := floori((waabb.position.x - pad) / CELL_SIZE)
	var max_cx := floori((waabb.end.x + pad) / CELL_SIZE)
	var min_cz := floori((waabb.position.z - pad) / CELL_SIZE)
	var max_cz := floori((waabb.end.z + pad) / CELL_SIZE)
	for cx in range(min_cx, max_cx + 1):
		for cz in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if not _mesh_grid.has(key):
				_mesh_grid[key] = []
			(_mesh_grid[key] as Array).append(mi)


func _get_active_camera() -> Camera3D:
	if get_viewport() != null:
		var vp_cam := get_viewport().get_camera_3d()
		if vp_cam != null and is_instance_valid(vp_cam):
			return vp_cam
	if _player != null:
		var piv_cam := _player.get_node_or_null("CameraPivot/Camera3D") as Camera3D
		if piv_cam != null and is_instance_valid(piv_cam):
			return piv_cam
	return null


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	var scan_root := _find_scan_root()
	if _needs_initial_scan:
		rebuild_index()
	elif not _pending_nodes.is_empty():
		var batch := _pending_nodes.duplicate()
		_pending_nodes.clear()
		for n_v in batch:
			if not is_instance_valid(n_v):
				continue
			var n := n_v as Node
			if n != null and n.is_inside_tree():
				_scan_subtree(n, scan_root, true)

	var cam := _get_active_camera()
	if cam == null or not cam.is_inside_tree():
		return

	var feet_pos := _player.global_position
	var target_pos := feet_pos + Vector3(0.0, focus_height, 0.0)
	var cam_pos := cam.global_position
	var to_p := target_pos - cam_pos
	var L := to_p.length()
	var cam_fwd := -cam.global_transform.basis.z
	var along := to_p.dot(cam_fwd)
	var cos_ang := along / maxf(L, 0.001)
	var camera_tracking_player := along > 0.5 and along < 80.0 and cos_ang > 0.72

	RenderingServer.global_shader_parameter_set(&"xray_player_pos", target_pos)

	var occluding_ids: Dictionary = _occ_cache
	_occ_wait -= delta
	if _occ_wait > 0.0:
		pass   # dùng lại kết quả lần dò trước
	elif not (camera_tracking_player and L > 0.5):
		occluding_ids = {}
		_occ_cache = occluding_ids
	else:
		occluding_ids = {}
		_occ_cache = occluding_ids
		_occ_wait = maxf(check_interval, 0.2) if _mobile else check_interval   # mỗi lượt dò ~1,7 ms trên điện thoại
		var cam_dir := to_p / L
		var cam_fwd_xz := Vector3(cam_dir.x, 0.0, cam_dir.z)
		if cam_fwd_xz.length() > 0.001:
			cam_fwd_xz = cam_fwd_xz.normalized()
		else:
			cam_fwd_xz = Vector3(0.0, 0.0, -1.0)
		var cam_right_xz := Vector3(cam.global_transform.basis.x.x, 0.0, cam.global_transform.basis.x.z)
		if cam_right_xz.length() > 0.001:
			cam_right_xz = cam_right_xz.normalized()
		else:
			cam_right_xz = Vector3(1.0, 0.0, 0.0)

		_collect_grid_occluders(occluding_ids, cam_pos, feet_pos, target_pos, cam_fwd_xz, cam_right_xz, scan_root)
		_collect_cave_fader_occluders(occluding_ids)
		_collect_terrain_occluders(occluding_ids, cam_pos, feet_pos, target_pos, cam_fwd_xz, cam_right_xz)

	for id_v in occluding_ids.keys():
		if not _active_entries.has(id_v):
			var raw_mi: Variant = occluding_ids[id_v]
			if not is_instance_valid(raw_mi):
				continue
			var mi := raw_mi as MeshInstance3D
			var entry := _activate_mesh(mi, scan_root)
			if not entry.is_empty():
				_active_entries[id_v] = entry

	var to_remove: Array[int] = []
	for id_v in _active_entries.keys():
		var id := int(id_v)
		var entry: Dictionary = _active_entries[id]
		var raw_mi: Variant = entry.get("mi")
		if not is_instance_valid(raw_mi):
			to_remove.append(id)
			continue
		var mi := raw_mi as MeshInstance3D
		if mi == null or not mi.is_inside_tree():
			_deactivate_entry(entry)
			to_remove.append(id)
			continue
		var is_occ := occluding_ids.has(id)
		var target_fade := 1.0 if is_occ else 0.0
		var speed := fade_in_speed if is_occ else fade_out_speed
		var fade := move_toward(float(entry["fade"]), target_fade, speed * delta)
		entry["fade"] = fade
		var current_alpha := lerpf(1.0, min_alpha, fade)
		_apply_entry_fade(mi, entry, current_alpha)
		if not is_occ and fade <= 0.001:
			_deactivate_entry(entry)
			to_remove.append(id)

	for id in to_remove:
		_active_entries.erase(id)


func _mark_object_group(out: Dictionary, obj_id: int) -> void:
	if not _object_meshes.has(obj_id):
		return
	var group_arr: Array = _object_meshes[obj_id]
	var has_dead := false
	for m_v in group_arr:
		if not is_instance_valid(m_v):
			has_dead = true
			continue
		var m := m_v as MeshInstance3D
		if m != null and m.is_inside_tree() and m.is_visible_in_tree():
			out[m.get_instance_id()] = m
	if has_dead:
		var alive: Array = []
		for x in group_arr:
			if is_instance_valid(x):
				alive.append(x)
		if alive.is_empty():
			_object_meshes.erase(obj_id)
		else:
			_object_meshes[obj_id] = alive


func _get_triangle_mesh(mesh: Mesh) -> TriangleMesh:
	if mesh == null:
		return null
	var mid := mesh.get_instance_id()
	if _tri_mesh_cache.has(mid):
		return _tri_mesh_cache[mid] as TriangleMesh
	# mesh dựng bằng code có thể gắn sẵn lưới tam giác (meta `occ_tri`) – khỏi đọc ngược từ GPU
	var tm: TriangleMesh = mesh.get_meta(&"occ_tri") if mesh.has_meta(&"occ_tri") else mesh.generate_triangle_mesh()
	_tri_mesh_cache[mid] = tm
	return tm


func _build_body_samples(feet_pos: Vector3, cam_right_xz: Vector3, expanded: bool) -> Array[Vector3]:
	var samples: Array[Vector3] = [
		feet_pos + Vector3(0.0, 0.95, 0.0),
		feet_pos + Vector3(0.0, 1.65, 0.0),
		feet_pos + Vector3(0.0, 0.50, 0.0),
		feet_pos + Vector3(0.0, 1.05, 0.0) - cam_right_xz * 0.24,
		feet_pos + Vector3(0.0, 1.05, 0.0) + cam_right_xz * 0.24,
	]
	if expanded:
		samples.append(feet_pos + Vector3(0.0, 1.05, 0.0) - cam_right_xz * 0.32)
		samples.append(feet_pos + Vector3(0.0, 1.05, 0.0) + cam_right_xz * 0.32)
	return samples


func _collect_grid_occluders(
	out: Dictionary,
	cam_pos: Vector3,
	feet_pos: Vector3,
	target_pos: Vector3,
	cam_fwd_xz: Vector3,
	cam_right_xz: Vector3,
	_scan_root: Node
) -> void:
	var min_x := minf(cam_pos.x, target_pos.x) - 4.0
	var max_x := maxf(cam_pos.x, target_pos.x) + 4.0
	var min_z := minf(cam_pos.z, target_pos.z) - 4.0
	var max_z := maxf(cam_pos.z, target_pos.z) + 4.0
	var min_cx := floori(min_x / CELL_SIZE)
	var max_cx := floori(max_x / CELL_SIZE)
	var min_cz := floori(min_z / CELL_SIZE)
	var max_cz := floori(max_z / CELL_SIZE)
	var seen_meshes: Dictionary = {}
	var triggered_objs: Dictionary = {}
	var base_samples := _build_body_samples(feet_pos, cam_right_xz, false)
	var expanded_samples := _build_body_samples(feet_pos, cam_right_xz, true)

	for cx in range(min_cx, max_cx + 1):
		for cz in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if not _mesh_grid.has(key):
				continue
			var bucket: Array = _mesh_grid[key]
			var has_dead := false
			for mi_v in bucket:
				if not is_instance_valid(mi_v):
					has_dead = true
					continue
				var mi := mi_v as MeshInstance3D
				if mi == null or not mi.is_inside_tree():
					continue
				var id := mi.get_instance_id()
				if seen_meshes.has(id):
					continue
				seen_meshes[id] = true
				if not mi.is_visible_in_tree():
					continue
				var obj_id := int(_mesh_obj_ids.get(id, id))
				if triggered_objs.has(obj_id):
					continue
				var already := _active_entries.has(id)
				var samples := expanded_samples if already else base_samples
				var need := 1 if already else min_blocked_samples
				if _mesh_blocks_sightline(mi, cam_pos, feet_pos, samples, cam_fwd_xz, need):
					triggered_objs[obj_id] = true
					if _object_meshes.has(obj_id):
						_mark_object_group(out, obj_id)
					else:
						out[id] = mi
			if has_dead:
				var alive: Array = []
				for x in bucket:
					if is_instance_valid(x):
						alive.append(x)
				if alive.is_empty():
					_mesh_grid.erase(key)
				else:
					_mesh_grid[key] = alive


func _collect_cave_fader_occluders(out: Dictionary) -> void:
	if get_tree() == null:
		return
	for f_v in get_tree().get_nodes_in_group(&"cave_roof_fader"):
		if not is_instance_valid(f_v):
			continue
		var fader := f_v as Node
		if fader == null or not fader.has_method(&"is_player_inside_cave"):
			continue
		if not bool(fader.call(&"is_player_inside_cave")):
			continue
		var roof_np = fader.get("roof_mesh_path")
		if roof_np is NodePath:
			var rmi := fader.get_node_or_null(roof_np) as MeshInstance3D
			if rmi != null and is_instance_valid(rmi) and rmi.is_inside_tree():
				out[rmi.get_instance_id()] = rmi
		var extra_paths = fader.get("extra_fade_paths")
		if extra_paths is Array:
			for np_v in extra_paths:
				if not (np_v is NodePath):
					continue
				var enode := fader.get_node_or_null(np_v as NodePath)
				if enode == null:
					continue
				var emi := enode as MeshInstance3D
				if emi == null:
					emi = enode.get_node_or_null("Mesh") as MeshInstance3D
				if emi != null and is_instance_valid(emi) and emi.is_inside_tree():
					var eid := emi.get_instance_id()
					var obj_id := int(_mesh_obj_ids.get(eid, eid))
					if _object_meshes.has(obj_id):
						_mark_object_group(out, obj_id)
					else:
						out[eid] = emi


func _collect_terrain_occluders(
	out: Dictionary,
	cam_pos: Vector3,
	feet_pos: Vector3,
	_target_pos: Vector3,
	cam_fwd_xz: Vector3,
	cam_right_xz: Vector3
) -> void:
	if _terrain_chunks.is_empty():
		return
	var ray_targets := _build_body_samples(feet_pos, cam_right_xz, false)
	var space := _player.get_world_3d().direct_space_state if _player.get_world_3d() != null else null
	if space != null:
		var base_exclude: Array[RID] = []
		if _player is CollisionObject3D:
			base_exclude.append((_player as CollisionObject3D).get_rid())
		for rt in ray_targets:
			var ray_vec := rt - cam_pos
			var seg_len := ray_vec.length()
			if seg_len <= 0.7:
				continue
			var seg_end := rt - (ray_vec / seg_len) * 0.14
			var excl := base_exclude.duplicate()
			for _hop in range(4):
				var q := PhysicsRayQueryParameters3D.create(cam_pos, seg_end, 1, excl)
				var res := space.intersect_ray(q)
				if res.is_empty():
					break
				var col_obj := res["collider"] as Object
				if col_obj == null:
					break
				var is_terrain := (col_obj is Node) and (
					(col_obj as Node).name == "TerrainBody"
					or (col_obj as Node).get_parent() is ForestTerrain
				)
				if is_terrain:
					var hit_pos: Vector3 = res["position"]
					if hit_pos.y > feet_pos.y + 0.45 and (rt - hit_pos).dot(cam_fwd_xz) > 0.12:
						_mark_chunks_near_point(out, hit_pos)
					break
				if col_obj is CollisionObject3D:
					excl.append((col_obj as CollisionObject3D).get_rid())
				else:
					break

	var inside_cave := false
	if get_tree() != null:
		for f_v in get_tree().get_nodes_in_group(&"cave_roof_fader"):
			if not is_instance_valid(f_v):
				continue
			var fader := f_v as Node
			if fader != null and fader.has_method(&"is_player_inside_cave") and bool(fader.call(&"is_player_inside_cave")):
				inside_cave = true
				break
	if inside_cave:
		var exp_targets := _build_body_samples(feet_pos, cam_right_xz, true)
		for ch_v in _terrain_chunks:
			if not is_instance_valid(ch_v):
				continue
			var chunk := ch_v as MeshInstance3D
			if chunk == null or not chunk.is_inside_tree() or not chunk.is_visible_in_tree():
				continue
			var cid := chunk.get_instance_id()
			if out.has(cid):
				continue
			var waabb: AABB = chunk.global_transform * chunk.get_aabb()
			if waabb.end.y > feet_pos.y + 2.5:
				var samples := exp_targets if _active_entries.has(cid) else ray_targets
				if _mesh_blocks_sightline(chunk, cam_pos, feet_pos, samples, cam_fwd_xz):
					out[cid] = chunk


func _mark_chunks_near_point(out: Dictionary, pt: Vector3) -> void:
	for ch_v in _terrain_chunks:
		if not is_instance_valid(ch_v):
			continue
		var chunk := ch_v as MeshInstance3D
		if chunk == null or not chunk.is_inside_tree() or not chunk.is_visible_in_tree():
			continue
		var waabb: AABB = chunk.global_transform * chunk.get_aabb()
		if (
			pt.x >= waabb.position.x - 3.0 and pt.x <= waabb.end.x + 3.0
			and pt.z >= waabb.position.z - 3.0 and pt.z <= waabb.end.z + 3.0
		):
			out[chunk.get_instance_id()] = chunk


func _mesh_blocks_sightline(
	mi: MeshInstance3D,
	cam_pos: Vector3,
	feet_pos: Vector3,
	samples: Array[Vector3],
	cam_fwd_xz: Vector3,
	need := 1
) -> bool:
	# Kiểm tra chính xác theo tia Camera -> thân Player (OBB + TriangleMesh), tránh ẩn oan khi chỉ đứng sát tường/vật thể.
	# Chỉ tính là che khi ít nhất `need` điểm trên thân bị khuất; vật mảnh (dây, lan can, cột nhỏ) không bao giờ tính.
	var local_aabb := mi.get_aabb()
	var gxf := mi.global_transform
	var waabb: AABB = gxf * local_aabb
	if waabb.end.y <= feet_pos.y + 0.40:
		return false
	var dims := [waabb.size.x, waabb.size.y, waabb.size.z]
	dims.sort()
	if float(dims[1]) < thin_size:
		return false
	if absf(gxf.basis.determinant()) < 1e-6:
		return false

	var inv_xf := gxf.affine_inverse()
	var candidates: Array = []
	for sp in samples:
		var ray_vec := sp - cam_pos
		var seg_len := ray_vec.length()
		if seg_len <= 0.7:
			continue
		var ray_dir := ray_vec / seg_len
		var seg_start := cam_pos + ray_dir * 0.50
		var seg_end := sp - ray_dir * 0.14
		var local_start: Vector3 = inv_xf * seg_start
		var local_end: Vector3 = inv_xf * seg_end
		var aabb_hit: Variant = local_aabb.intersects_segment(local_start, local_end)
		if aabb_hit == null and not local_aabb.has_point(local_start):
			continue
		candidates.append([sp, local_start, local_end, aabb_hit])

	if candidates.is_empty():
		return false

	if candidates.size() < need:
		return false
	var blocked := 0
	var tm := _get_triangle_mesh(mi.mesh)
	if tm != null:
		for c_v in candidates:
			var c: Array = c_v
			var sp: Vector3 = c[0]
			var hit: Dictionary = tm.intersect_segment(c[1] as Vector3, c[2] as Vector3)
			if hit.is_empty():
				continue
			var hit_world: Vector3 = gxf * (hit["position"] as Vector3)
			if hit_world.y > feet_pos.y + 0.35 and (sp - hit_world).dot(cam_fwd_xz) > 0.12:
				blocked += 1
				if blocked >= need:
					return true
		return false

	for c_v in candidates:
		var c: Array = c_v
		if c[3] is Vector3:
			var sp: Vector3 = c[0]
			var hit_world: Vector3 = gxf * (c[3] as Vector3)
			if hit_world.y > feet_pos.y + 0.35 and (sp - hit_world).dot(cam_fwd_xz) > 0.12:
				blocked += 1
				if blocked >= need:
					return true
	return false


func _can_convert_material(mat: Material, allow_water: bool) -> bool:
	if mat is StandardMaterial3D:
		var std := mat as StandardMaterial3D
		if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			return false
		if std.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return false
		return true
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader == null:
			return false
		var sp := sm.shader.resource_path
		if (
			sp.ends_with("desert_terrain_mesh.gdshader")
			or sp.ends_with("desert_terrain_fade.gdshader")
			or sp.ends_with("desert_terrain_lite.gdshader")
			or sp.ends_with("desert_terrain_fade_lite.gdshader")
			or sp.ends_with("forest_terrain_mesh.gdshader")
			or sp.ends_with("forest_terrain_fade.gdshader")
			or sp.ends_with("forest_terrain_lite.gdshader")
			or sp.ends_with("forest_terrain_fade_lite.gdshader")
			or sp.ends_with("mountain_terrain_mesh.gdshader")
			or sp.ends_with("mountain_terrain_fade.gdshader")
			or sp.ends_with("mountain_terrain_lite.gdshader")
			or sp.ends_with("mountain_terrain_fade_lite.gdshader")
			or sp.ends_with("desert_foliage.gdshader")
			or sp.ends_with("desert_foliage_fade.gdshader")
		):
			return true
		if allow_water and (
			sp.ends_with("flow_water.gdshader")
			or sp.ends_with("flow_water_lite.gdshader")
			or sp.ends_with("flow_water_opaque_lite.gdshader")
			or sp.ends_with("flow_waterfall.gdshader")
			or sp.ends_with("flow_waterfall_pool.gdshader")
		):
			return true
	return false


func _get_or_build_template(orig_mat: Material, is_chunk: bool, allow_water: bool) -> Material:
	var oid := orig_mat.get_instance_id()
	var cache_key := Vector2i(oid, 1 if is_chunk else 0)
	if _template_cache.has(cache_key):
		return _template_cache[cache_key] as Material

	var tmpl: Material = null
	if orig_mat is StandardMaterial3D:
		var std := orig_mat as StandardMaterial3D
		if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or std.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return null
		var dup := std.duplicate(false) as StandardMaterial3D
		dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmpl = dup
	elif orig_mat is ShaderMaterial:
		var sm := orig_mat as ShaderMaterial
		if sm.shader == null:
			return null
		var sp := sm.shader.resource_path
		if sp.ends_with("desert_terrain_mesh.gdshader") or sp.ends_with("desert_terrain_fade.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = DESERT_TERRAIN_FADE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			d.set_shader_parameter(&"clip_above_player", is_chunk)
			tmpl = d
		elif sp.ends_with("desert_terrain_lite.gdshader") or sp.ends_with("desert_terrain_fade_lite.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = DESERT_TERRAIN_FADE_LITE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			d.set_shader_parameter(&"clip_above_player", is_chunk)
			tmpl = d
		elif sp.ends_with("forest_terrain_mesh.gdshader") or sp.ends_with("forest_terrain_fade.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = FOREST_TERRAIN_FADE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			d.set_shader_parameter(&"clip_above_player", is_chunk)
			tmpl = d
		elif sp.ends_with("forest_terrain_lite.gdshader") or sp.ends_with("forest_terrain_fade_lite.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = FOREST_TERRAIN_FADE_LITE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			d.set_shader_parameter(&"clip_above_player", is_chunk)
			tmpl = d
		elif sp.ends_with("mountain_terrain_mesh.gdshader") or sp.ends_with("mountain_terrain_fade.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = MOUNTAIN_TERRAIN_FADE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			d.set_shader_parameter(&"clip_above_player", is_chunk)
			tmpl = d
		elif sp.ends_with("mountain_terrain_lite.gdshader") or sp.ends_with("mountain_terrain_fade_lite.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = MOUNTAIN_TERRAIN_FADE_LITE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			d.set_shader_parameter(&"clip_above_player", is_chunk)
			tmpl = d
		elif sp.ends_with("desert_foliage.gdshader") or sp.ends_with("desert_foliage_fade.gdshader"):
			var d := sm.duplicate(false) as ShaderMaterial
			d.shader = DESERT_FOLIAGE_FADE_SHADER
			d.set_shader_parameter(&"fade_alpha", 1.0)
			tmpl = d
		elif allow_water and (
			sp.ends_with("flow_water.gdshader")
			or sp.ends_with("flow_water_lite.gdshader")
			or sp.ends_with("flow_water_opaque_lite.gdshader")
			or sp.ends_with("flow_waterfall.gdshader")
			or sp.ends_with("flow_waterfall_pool.gdshader")
		):
			var d := sm.duplicate(false) as ShaderMaterial
			if sp.ends_with("flow_water_opaque_lite.gdshader"):   # nước không trong suốt: bản mờ dùng bản nhẹ có ALPHA
				d.shader = load("res://assets/shaders/flow_water_lite.gdshader")
			d.set_shader_parameter(&"fade_alpha", 1.0)
			tmpl = d

	if tmpl != null:
		_template_cache[cache_key] = tmpl
	return tmpl


func _is_live_water_shader(mat: Material) -> bool:
	if not (mat is ShaderMaterial):
		return false
	var sm := mat as ShaderMaterial
	if sm.shader == null:
		return false
	var sp := sm.shader.resource_path
	return (
		sp.ends_with("flow_water.gdshader")
		or sp.ends_with("flow_water_lite.gdshader")
			or sp.ends_with("flow_water_opaque_lite.gdshader")
		or sp.ends_with("flow_waterfall.gdshader")
		or sp.ends_with("flow_waterfall_pool.gdshader")
	)


func _make_mat_record(orig_mat: Material, is_chunk: bool, allow_water: bool) -> Dictionary:
	if allow_water and _is_live_water_shader(orig_mat):
		return {
			"mat": orig_mat,
			"kind": &"shader",
			"in_place": true,
			"base_alpha": 1.0,
		}
	var tmpl := _get_or_build_template(orig_mat, is_chunk, allow_water)
	if tmpl == null:
		return {}
	if tmpl is StandardMaterial3D:
		var s := tmpl.duplicate(false) as StandardMaterial3D
		return {
			"mat": s,
			"kind": &"std",
			"in_place": false,
			"base_alpha": (orig_mat as StandardMaterial3D).albedo_color.a,
		}
	var sh := tmpl.duplicate(false) as ShaderMaterial
	sh.set_shader_parameter(&"fade_alpha", 1.0)
	return {
		"mat": sh,
		"kind": &"shader",
		"in_place": false,
		"base_alpha": 1.0,
	}


func _activate_mesh(mi: MeshInstance3D, scan_root: Node) -> Dictionary:
	if mi == null or not is_instance_valid(mi):
		return {}
	var is_chunk := _is_terrain_chunk(mi)
	var allow_water := not is_chunk and _has_structure_ancestor(mi, scan_root)
	var orig_shadow := mi.cast_shadow
	var mat_records: Array = []

	if mi.material_override != null:
		var rec := _make_mat_record(mi.material_override, is_chunk, allow_water)
		if rec.is_empty():
			return {}
		var orig_ov := mi.material_override
		if not bool(rec.get("in_place", false)):
			mi.material_override = rec["mat"] as Material
		mat_records.append(rec)
		return {
			"mi": mi,
			"fade": 0.0,
			"orig_shadow": orig_shadow,
			"use_override": true,
			"orig_override": orig_ov,
			"orig_surfaces": [],
			"mat_records": mat_records,
		}

	if mi.mesh == null:
		return {}
	var orig_surfaces: Array = []
	for s in range(mi.mesh.get_surface_count()):
		var orig_surf_ov := mi.get_surface_override_material(s)
		var eff_mat: Material = orig_surf_ov if orig_surf_ov != null else mi.mesh.surface_get_material(s)
		if eff_mat == null:
			continue
		var rec := _make_mat_record(eff_mat, is_chunk, allow_water)
		if rec.is_empty():
			continue
		var mat_inst := rec["mat"] as Material
		if not bool(rec.get("in_place", false)):
			mi.set_surface_override_material(s, mat_inst)
			orig_surfaces.append({
				"surface": s,
				"orig": orig_surf_ov,
				"active": mat_inst,
			})
		mat_records.append(rec)

	if mat_records.is_empty():
		return {}
	return {
		"mi": mi,
		"fade": 0.0,
		"orig_shadow": orig_shadow,
		"use_override": false,
		"orig_override": null,
		"orig_surfaces": orig_surfaces,
		"mat_records": mat_records,
	}


func _apply_entry_fade(mi: MeshInstance3D, entry: Dictionary, current_alpha: float) -> void:
	var orig_shadow := entry.get("orig_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON) as GeometryInstance3D.ShadowCastingSetting
	if orig_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		mi.cast_shadow = orig_shadow if current_alpha >= 0.75 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat_records: Array = entry.get("mat_records", [])
	for r_v in mat_records:
		var r: Dictionary = r_v
		var m: Variant = r.get("mat")
		if r["kind"] == &"std" and m is StandardMaterial3D:
			var std := m as StandardMaterial3D
			var col := std.albedo_color
			col.a = float(r["base_alpha"]) * current_alpha
			std.albedo_color = col
		elif m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter(&"fade_alpha", current_alpha)


func _deactivate_entry(entry: Dictionary) -> void:
	var mat_records: Array = entry.get("mat_records", [])
	for r_v in mat_records:
		var r: Dictionary = r_v
		if bool(r.get("in_place", false)) and r.get("mat") is ShaderMaterial:
			var sm := r["mat"] as ShaderMaterial
			if is_instance_valid(sm):
				sm.set_shader_parameter(&"fade_alpha", 1.0)
	var raw_mi: Variant = entry.get("mi")
	if not is_instance_valid(raw_mi):
		return
	var mi := raw_mi as MeshInstance3D
	if mi == null:
		return
	mi.cast_shadow = entry.get("orig_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON) as GeometryInstance3D.ShadowCastingSetting
	if bool(entry.get("use_override", false)):
		if not mat_records.is_empty() and not bool((mat_records[0] as Dictionary).get("in_place", false)) and mi.material_override == (mat_records[0] as Dictionary).get("mat"):
			mi.material_override = entry.get("orig_override") as Material
	else:
		var orig_surfaces: Array = entry.get("orig_surfaces", [])
		for rec_v in orig_surfaces:
			var rec: Dictionary = rec_v
			var s := int(rec["surface"])
			if mi.get_surface_override_material(s) == rec["active"]:
				mi.set_surface_override_material(s, rec["orig"] as Material)


func get_active_occluder_count() -> int:
	return _active_entries.size()


func is_mesh_occluding(mi: MeshInstance3D) -> bool:
	if mi == null or not is_instance_valid(mi):
		return false
	return _active_entries.has(mi.get_instance_id())


func get_mesh_fade(mi: MeshInstance3D) -> float:
	if mi == null or not is_instance_valid(mi):
		return 0.0
	var id := mi.get_instance_id()
	if not _active_entries.has(id):
		return 0.0
	return float((_active_entries[id] as Dictionary).get("fade", 0.0))


func get_mesh_alpha(mi: MeshInstance3D) -> float:
	if mi == null or not is_instance_valid(mi):
		return 1.0
	var id := mi.get_instance_id()
	if not _active_entries.has(id):
		return 1.0
	return lerpf(1.0, min_alpha, float((_active_entries[id] as Dictionary).get("fade", 0.0)))
