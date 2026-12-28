class_name NightLock
extends Node

## Map chỉ có ban đêm (Rừng đêm): khóa DayNight = đêm ngay khi vào map (trước khi Sun / NightFog đọc trạng thái),
## trả lại ban ngày khi rời map (map khác không bị kẹt đêm). Không có phím đổi giờ.
## LƯU GAME (26/12/2026): map này theo đúng luật chung của `Level` – chết / thoát ra rồi vào lại thì đứng ở checkpoint gần nhất, mọi thứ đã làm
## giữ nguyên; chỉ khi HOÀN THÀNH khu Rừng (hạ Elderroot) thì lần sau mới chơi lại từ đầu. Muốn test từ đầu / từ một khu bất kỳ: node `DebugStart`.

## Nửa đầu map (forest_night) hay nửa sau (forest_night_2). Sang nửa sau qua cổng Cây Trăng thì đàn đom đóm đi theo Foxy – không xóa
@export var first_part := true


func _enter_tree() -> void:
	DayNight.is_switching = false
	DayNight.auto_cycle_length = 0.0
	DayNight.is_night = true


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if first_part and SaveManager.checkpoint_of(get_parent().scene_file_path).is_empty():
		# chưa có điểm lưu = bắt đầu lượt mới (Chơi mới, hoặc chơi lại sau khi đã hoàn thành): Foxy chưa có đàn đom đóm
		SaveManager.set_value(FireflySwarm.SAVE_SECTION, FireflySwarm.SAVE_KEY, null)


func _exit_tree() -> void:
	DayNight.is_night = false
