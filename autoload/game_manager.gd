extends Node

## Luồng game (GDD 8.1, 9.6 – GameManager):
##   Menu chính → Bản đồ thế giới (chọn màn) → Gameplay ⇄ Tạm dừng; hoàn thành màn → Bản đồ thế giới.
## - Danh sách 10 màn (GDD 6.2), tiến trình mở khóa / đã hoàn thành (lưu qua SaveManager).
## - Khi màn hiện tại là một `Level`: tự hiện HUD (thanh máu + nút bánh răng) và menu tạm dừng (Esc),
##   không cần thêm node nào vào scene màn chơi.

signal progress_changed

const TITLE_SCENE := "res://ui/title/title_screen.tscn"
const LEVEL_SELECT_SCENE := "res://ui/level_select/level_select.tscn"
const GAME_HUD := preload("res://ui/hud/game_hud.gd")
const PAUSE_MENU := preload("res://ui/pause/pause_menu.gd")

## Thời gian chờ sau khi về đích rồi mới quay lại Bản đồ thế giới (đọc thông báo hoàn thành).
const RETURN_DELAY := 3.0

## 10 màn theo GDD 6.2. `scene` rỗng = màn chưa làm (mở khóa rồi vẫn báo "sắp ra mắt").
const LEVELS: Array[Dictionary] = [
	{"code": "1-1", "name": "Rừng rậm", "scene": "res://levels/forest/jungle.tscn"},
	{"code": "1-B", "name": "Ký sinh Gai", "scene": ""},
	{"code": "2-1", "name": "Sa mạc", "scene": "res://levels/desert/desert_region.tscn"},
	{"code": "2-B", "name": "Sâu Khoan", "scene": ""},
	{"code": "3-1", "name": "Đầm lầy", "scene": ""},
	{"code": "3-B", "name": "Cóc Ký sinh", "scene": ""},
	{"code": "4-1", "name": "Núi đá", "scene": ""},
	{"code": "4-B", "name": "Golem Núi", "scene": ""},
	{"code": "5", "name": "Màn cuối", "scene": ""},
	{"code": "6", "name": "Vô tận", "scene": ""},
]

## Số màn đã mở khóa (màn 1 luôn mở).
var unlocked_count := 1
## Chỉ số các màn đã hoàn thành (khu vực "đã hồi sinh" trên bản đồ).
var completed: Array = []
## Chỉ số màn đang chơi (-1 = không ở trong màn nào của danh sách).
var current_level := -1

var _hud: CanvasLayer
var _pause: CanvasLayer
var _last_scene: Node
var _returning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()
	_hud = GAME_HUD.new()
	_hud.name = "GameHud"
	add_child(_hud)
	_pause = PAUSE_MENU.new()
	_pause.name = "PauseMenu"
	add_child(_pause)
	_set_in_level(false)


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _last_scene:
		_last_scene = scene
		_on_scene_changed(scene)


# --- Tiến trình -------------------------------------------------------------

func is_level_unlocked(index: int) -> bool:
	return index >= 0 and index < unlocked_count


func is_level_completed(index: int) -> bool:
	return completed.has(index)


func has_scene(index: int) -> bool:
	return index >= 0 and index < LEVELS.size() and LEVELS[index]["scene"] != "" \
			and ResourceLoader.exists(LEVELS[index]["scene"])


## Đã có tiến trình để "Tiếp tục" chưa (đã bấm Chơi mới ít nhất một lần).
func has_progress() -> bool:
	return SaveManager.get_value("progress", "started", false)


## Mở khóa tới màn `index` (tính từ 0) và lưu lại.
func unlock_up_to(index: int) -> void:
	var count := clampi(index + 1, 1, LEVELS.size())
	if count > unlocked_count:
		unlocked_count = count
		_save_progress()


func complete_level(index: int) -> void:
	if index < 0:
		return
	if not completed.has(index):
		completed.append(index)
	unlock_up_to(index + 1)
	_save_progress()


## Xóa tiến trình (chỉ còn màn 1 mở).
func reset_progress() -> void:
	unlocked_count = 1
	completed = []
	SaveManager.set_value("progress", "started", false)
	_save_progress()


func _load_progress() -> void:
	unlocked_count = clampi(SaveManager.get_value("progress", "unlocked", 1), 1, LEVELS.size())
	completed = SaveManager.get_value("progress", "completed", []).duplicate()


func _save_progress() -> void:
	SaveManager.set_value("progress", "unlocked", unlocked_count)
	SaveManager.set_value("progress", "completed", completed)
	progress_changed.emit()


# --- Menu chính -------------------------------------------------------------

## Chơi mới: xóa tiến trình cũ, bắt đầu từ màn 1.
func new_game() -> void:
	reset_progress()
	SaveManager.set_value("progress", "started", true)
	go_to_level_select()


## Tiếp tục: về Bản đồ thế giới với tiến trình đã lưu.
func continue_game() -> void:
	_load_progress()
	go_to_level_select()


func quit_game() -> void:
	get_tree().quit()


# --- Chuyển màn hình --------------------------------------------------------

## Vào màn `index`. Trả về false nếu màn còn khóa hoặc chưa có scene.
func start_level(index: int) -> bool:
	if not is_level_unlocked(index) or not has_scene(index):
		return false
	current_level = index
	_change_scene(LEVELS[index]["scene"])
	return true


func go_to_title() -> void:
	current_level = -1
	_change_scene(TITLE_SCENE)


## Về Bản đồ thế giới (màn chọn màn).
func go_to_level_select() -> void:
	current_level = -1
	_change_scene(LEVEL_SELECT_SCENE)


## Mở / đóng menu tạm dừng (nút bánh răng trên HUD gọi hàm này).
func toggle_pause() -> void:
	_pause.toggle()


## Tạm dừng → "Chơi lại từ checkpoint": đưa Foxy về checkpoint mới nhất, hồi đầy máu.
func restart_from_checkpoint() -> void:
	_unpause()
	var level := get_tree().current_scene as Level
	if level and level.player:
		level.respawn_player()


func _change_scene(path: String) -> void:
	_unpause()
	_returning = false
	get_tree().change_scene_to_file(path)


func _unpause() -> void:
	if _pause and _pause.has_method("close"):
		_pause.close()
	get_tree().paused = false


# --- Khi đổi scene ----------------------------------------------------------

func _on_scene_changed(scene: Node) -> void:
	var is_level := scene is Level
	_set_in_level(is_level)
	if not is_level:
		return
	# Mở màn bằng F6 (không qua menu) thì vẫn nhận ra màn nào trong danh sách
	if current_level == -1:
		current_level = _index_of_scene(scene.scene_file_path)
	scene.level_completed.connect(_on_level_completed)


func _set_in_level(value: bool) -> void:
	_hud.visible = value
	_pause.set("enabled", value)
	if not value:
		_unpause()


func _on_level_completed() -> void:
	if _returning:
		return
	_returning = true
	complete_level(current_level)
	await get_tree().create_timer(RETURN_DELAY, true).timeout
	if _returning:
		go_to_level_select()


func _index_of_scene(path: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i]["scene"] == path:
			return i
	return -1
