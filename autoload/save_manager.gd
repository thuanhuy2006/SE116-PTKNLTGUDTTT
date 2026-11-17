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


## Xóa toàn bộ dữ liệu đã lưu (dùng khi test).
func clear() -> void:
	_cfg = ConfigFile.new()
	_cfg.save(SAVE_PATH)
