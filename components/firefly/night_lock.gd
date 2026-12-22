class_name NightLock
extends Node

## Map chỉ có ban đêm (Rừng đêm): khóa DayNight = đêm ngay khi vào map (trước khi Sun / NightFog đọc trạng thái),
## trả lại ban ngày khi rời map (map khác không bị kẹt đêm). Không có phím đổi giờ.
## `fresh_start`: mỗi lần mở map đều chơi lại từ đầu – xuất phát ở checkpoint đầu, chưa có đàn đom đóm, đèn / gai /
## cây khô / quái về trạng thái ban đầu (xóa mọi tiến trình đã lưu của map này TRƯỚC khi Level đọc). Rơi / hết sáng /
## chết giữa lượt chơi vẫn về checkpoint gần nhất như thường (trạng thái trong lượt chơi không bị xóa).

@export var fresh_start := true

## Lời thoại của map (data/dialogue/forest.json) phát lại mỗi lượt chơi mới
const TUTORIAL_LINES := ["forest.arrive", "forest.mother_tree",
	"forest.guide_move", "forest.guide_jump_log", "forest.guide_attack", "forest.guide_dash"]


func _enter_tree() -> void:
	DayNight.is_switching = false
	DayNight.auto_cycle_length = 0.0
	DayNight.is_night = true


## Xóa tiến trình trong _ready (không phải _enter_tree): chạy thẳng scene (F6) thì scene vào cây TRƯỚC khi autoload
## SaveManager kịp đọc file lưu (_ready của nó) – xóa lúc đó là xóa trên dữ liệu rỗng, rồi Level vẫn đọc checkpoint cũ.
## _ready của node con chạy sau _ready của autoload và trước Level._ready (cha) → Level luôn thấy dữ liệu đã xóa.
func _ready() -> void:
	if fresh_start and not Engine.is_editor_hint():
		_reset_progress()


func _exit_tree() -> void:
	DayNight.is_night = false


func _reset_progress() -> void:
	var path := get_parent().scene_file_path if get_parent() else ""
	if path == "":
		return
	var r: Variant = SaveManager.get_value("resume", "checkpoint", null)
	if r is Array and (r as Array).size() >= 1 and r[0] == path:
		SaveManager.set_value("resume", "checkpoint", null)
	var prefix := path + "::"
	var list: Array = SaveManager.get_value("progress_world", "cleared_nodes", [])
	var kept := list.filter(func(k: Variant) -> bool: return not str(k).begins_with(prefix))
	if kept.size() != list.size():
		SaveManager.set_value("progress_world", "cleared_nodes", kept)
	var states: Dictionary = SaveManager.get_value("progress_world", "node_states", {})
	var st2 := {}
	for k in states:
		if not str(k).begins_with(prefix):
			st2[k] = states[k]
	if st2.size() != states.size():
		SaveManager.set_value("progress_world", "node_states", st2)
	SaveManager.set_value(FireflySwarm.SAVE_SECTION, FireflySwarm.SAVE_KEY, null)
	# lời thoại hướng dẫn của map này phát lại mỗi lượt chơi mới
	for id in TUTORIAL_LINES:
		SaveManager.set_value("dialogue", id, null)
