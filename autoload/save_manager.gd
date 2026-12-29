extends Node

## Lưu / tải tiến trình và cài đặt vào user://save.cfg (GDD 9.8).
## Dùng: SaveManager.get_value("progress", "unlocked", 1) / SaveManager.set_value(...) (tự ghi file).

const SAVE_PATH := "user://save.cfg"

var _cfg := ConfigFile.new()
var _dirty := false
var _flush_queued := false


func _ready() -> void:
	_cfg.load(SAVE_PATH)  # chưa có file thì bắt đầu rỗng


func _exit_tree() -> void:
	flush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		flush()


func _is_autotest() -> bool:
	return get_tree() != null and get_tree().get_script() != null


func flush() -> void:
	if not _dirty:
		return
	_dirty = false
	_flush_queued = false
	_cfg.save(SAVE_PATH)


func _flush_deferred() -> void:
	flush()


func _mark_dirty() -> void:
	_dirty = true
	if _is_autotest() or not is_inside_tree():
		flush()
	elif not _flush_queued:
		_flush_queued = true
		_flush_deferred.call_deferred()


func get_value(section: String, key: String, default: Variant = null) -> Variant:
	if not _cfg.has_section_key(section, key):
		return default
	return _cfg.get_value(section, key, default)


## value = null → xóa khóa đó.
func set_value(section: String, key: String, value: Variant) -> void:
	if value == null:
		if _cfg.has_section_key(section, key):
			_cfg.erase_section_key(section, key)
		else:
			return
	else:
		_cfg.set_value(section, key, value)
	_mark_dirty()

## Xóa cả một mục (vd "dialogue", "story") – dùng khi Chơi mới.
func clear_section(section: String) -> void:
	if _cfg.has_section(section):
		_cfg.erase_section(section)
		_mark_dirty()


func clear() -> void:
	_cfg = ConfigFile.new()
	_dirty = true
	flush()

# --- Checkpoint đang chơi dở của từng map ---------------------------------
# "resume/checkpoint" = [scene, tên checkpoint] chạm gần nhất (map đang chơi); sang map khác chạm checkpoint thì cái cũ
# được cất vào "resume/other_maps" {scene chính của map: [scene, tên]} → mỗi map nhớ checkpoint riêng của nó.

## Scene chính của map chứa `scene` (màn boss / hang Núi → map của nó)
func _map_of(scene: String) -> String:
	var gm := get_node_or_null("/root/GameManager")
	var i: int = gm.call("_index_of_scene", scene) if gm != null else -1
	return str((gm.get("LEVELS") as Array)[i]["scene"]) if i >= 0 else scene


func save_checkpoint(scene: String, checkpoint: String) -> void:
	var map := _map_of(scene)
	var others: Dictionary = (get_value("resume", "other_maps", {}) as Dictionary).duplicate()
	var last: Variant = get_value("resume", "checkpoint", null)
	if last is Array and (last as Array).size() >= 2 and _map_of(str(last[0])) != map:
		others[_map_of(str(last[0]))] = last
	others.erase(map)
	set_value("resume", "other_maps", others if not others.is_empty() else null)
	set_value("resume", "checkpoint", [scene, checkpoint])


## [scene, tên checkpoint] gần nhất của map chứa `scene`; [] nếu map chưa có điểm lưu
func checkpoint_of(scene: String) -> Array:
	var map := _map_of(scene)
	var last: Variant = get_value("resume", "checkpoint", null)
	if last is Array and (last as Array).size() >= 2 and _map_of(str(last[0])) == map:
		return last
	var other: Variant = (get_value("resume", "other_maps", {}) as Dictionary).get(map)
	return other if other is Array and (other as Array).size() >= 2 else []


func clear_checkpoint(scene: String) -> void:
	var map := _map_of(scene)
	var last: Variant = get_value("resume", "checkpoint", null)
	if last is Array and (last as Array).size() >= 1 and _map_of(str(last[0])) == map:
		set_value("resume", "checkpoint", null)
	var others: Dictionary = (get_value("resume", "other_maps", {}) as Dictionary).duplicate()
	if others.erase(map):
		set_value("resume", "other_maps", others if not others.is_empty() else null)


## Khóa lưu "<đường dẫn màn>::<đường dẫn node>". Màn = node tổ tiên nằm ngay dưới root
## (không dùng `current_scene`: RegionTravel thêm màn mới vào root TRƯỚC khi đổi
## current_scene, nên `_ready` của màn vừa nạp sẽ lấy nhầm đường dẫn màn cũ / "").
## Tổ tiên đó không có scene_file_path (node gắn thẳng vào root – autotest) → dùng current_scene như cũ.
func node_key(node: Node) -> String:
	return "%s::%s" % [scene_path_of(node), String(node.get_path())]


## Đường dẫn .tscn của màn chứa `node` (xem `node_key`).
static func scene_path_of(node: Node) -> String:
	if node == null or not node.is_inside_tree():
		return ""
	var tree := node.get_tree()
	var top := node
	while top.get_parent() != null and top.get_parent() != tree.root:
		top = top.get_parent()
	if top.get_parent() == tree.root and top.scene_file_path != "":
		return top.scene_file_path
	var sc := tree.current_scene
	return sc.scene_file_path if sc else ""


## Màn chứa `node` đang tắt lưu tiến trình (`Level.save_progress` = false)
static func _not_saved(node: Node) -> bool:
	var n := node
	while n != null:
		if &"save_progress" in n:      # node gốc màn (Level) – không gọi tên lớp ở autoload
			return not bool(n.get(&"save_progress"))
		n = n.get_parent()
	return false


func is_cleared(node: Node) -> bool:
	if _not_saved(node):
		return false
	var list: Array = get_value("progress_world", "cleared_nodes", [])
	return list.has(node_key(node))


func mark_cleared(node: Node) -> void:
	if _not_saved(node):
		return
	var list: Array = (get_value("progress_world", "cleared_nodes", []) as Array).duplicate()
	var k := node_key(node)
	if not list.has(k):
		list.append(k)
		set_value("progress_world", "cleared_nodes", list)


func get_node_state(node: Node, default: Variant = null) -> Variant:
	if _not_saved(node):
		return default
	var dict: Dictionary = get_value("progress_world", "node_states", {})
	var k := node_key(node)
	return dict.get(k, default)


func set_node_state(node: Node, value: Variant) -> void:
	if _not_saved(node):
		return
	var dict: Dictionary = (get_value("progress_world", "node_states", {}) as Dictionary).duplicate()
	var k := node_key(node)
	if value == null:
		dict.erase(k)
	else:
		dict[k] = value
	set_value("progress_world", "node_states", dict)
