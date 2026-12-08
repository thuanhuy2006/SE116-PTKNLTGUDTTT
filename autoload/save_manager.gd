extends Node

## Lưu / tải tiến trình và cài đặt vào user://save.cfg (GDD 9.8).
## Dùng: SaveManager.get_value("progress", "unlocked", 1) / SaveManager.set_value(...) (tự ghi file).

const SAVE_PATH := "user://save.cfg"

var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(SAVE_PATH)  # chưa có file thì bắt đầu rỗng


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
		_cfg.set_value(section, key, value)
	_cfg.save(SAVE_PATH)

## Xóa cả một mục (vd "dialogue", "story") – dùng khi Chơi mới.
func clear_section(section: String) -> void:
	if _cfg.has_section(section):
		_cfg.erase_section(section)
		_cfg.save(SAVE_PATH)


func clear() -> void:
	_cfg = ConfigFile.new()
	_cfg.save(SAVE_PATH)

func node_key(node: Node) -> String:
	var sc := node.get_tree().current_scene if node.is_inside_tree() else null
	var sp := sc.scene_file_path if sc else ""
	return "%s::%s" % [sp, String(node.get_path())]


func is_cleared(node: Node) -> bool:
	var list: Array = get_value("progress_world", "cleared_nodes", [])
	return list.has(node_key(node))


func mark_cleared(node: Node) -> void:
	var list: Array = (get_value("progress_world", "cleared_nodes", []) as Array).duplicate()
	var k := node_key(node)
	if not list.has(k):
		list.append(k)
		set_value("progress_world", "cleared_nodes", list)


func get_node_state(node: Node, default: Variant = null) -> Variant:
	var dict: Dictionary = get_value("progress_world", "node_states", {})
	var k := node_key(node)
	return dict.get(k, default)


func set_node_state(node: Node, value: Variant) -> void:
	var dict: Dictionary = (get_value("progress_world", "node_states", {}) as Dictionary).duplicate()
	var k := node_key(node)
	if value == null:
		dict.erase(k)
	else:
		dict[k] = value
	set_value("progress_world", "node_states", dict)
