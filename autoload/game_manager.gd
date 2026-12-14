extends Node

## Luồng game (GDD 8.1, 9.6 – GameManager):
##   Menu chính → Bản đồ thế giới (chọn màn) → Gameplay; hoàn thành màn → Bản đồ thế giới.
## - Danh sách 10 màn (GDD 6.2), tiến trình mở khóa / đã hoàn thành (lưu qua SaveManager).
## - HUD và menu tạm dừng KHÔNG nằm ở đây (HUD trong game dùng bản ui/hud/ của nhánh dev).

signal progress_changed

const TITLE_SCENE := "res://ui/title/title_screen.tscn"
const LEVEL_SELECT_SCENE := "res://ui/level_select/level_select.tscn"
const INVENTORY_SCENE := "res://ui/inventory/inventory_ui.tscn"

## Thời gian chờ sau khi về đích rồi mới quay lại Bản đồ thế giới (đọc thông báo hoàn thành).
const RETURN_DELAY := 3.0

## Các map hiện có (mỗi map hiện một ô trên Bản đồ thế giới). Màn boss là scene riêng nhưng THUỘC map (`boss`):
## đánh boss xong mới tính hoàn thành map, mở map kế. `scene` rỗng = map chưa làm (mở khóa rồi vẫn báo "sắp ra mắt").
## `parts`: scene khác cũng thuộc map (hang Núi – đi qua cửa hang bằng RegionTravel).
const LEVELS: Array[Dictionary] = [
	{"code": "1", "name": "Rừng rậm", "scene": "res://levels/forest/forest.tscn", "boss": "res://levels/forest/forest_boss.tscn",
		"grants": "weapon_fan"},
	{"code": "2", "name": "Sa mạc", "scene": "res://levels/desert/desert.tscn", "boss": "res://levels/desert/pyramid_boss_room.tscn",
		"grants": "weapon_gun"},
	# Đầm lầy chưa có boss: về đích ở miệng mặt tượng (lối hầm boss) là xong map → nhận Búa, mở Núi
	{"code": "3", "name": "Đầm lầy", "scene": "res://levels/swamp/swamp.tscn", "boss": "", "grants": "weapon_hammer"},
	{"code": "4", "name": "Núi", "scene": "res://levels/mountain/mountain_region.tscn", "boss": "res://levels/mountain/mountain_boss.tscn",
		"parts": ["res://levels/mountain/mountain_caves.tscn"]},
]

## Số màn đã mở khóa (màn 1 luôn mở).
var unlocked_count := 1
## Chỉ số các màn đã hoàn thành (khu vực "đã hồi sinh" trên bản đồ).
var completed: Array = []
## Chỉ số màn đang chơi (-1 = không ở trong màn nào của danh sách).
var current_level := -1
## Màn được mở thẳng (F6 / test – không qua Bản đồ thế giới). Bản debug: vũ khí có theo map (WeaponSkills)
var direct_launch := false

var _last_scene: Node
var _returning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _last_scene:
		_last_scene = scene
		_on_scene_changed(scene)


# --- Tiến trình -------------------------------------------------------------

func is_level_unlocked(index: int) -> bool:
	if index < 0 or index >= LEVELS.size():
		return false
	# 12/2026: Đầm lầy hoàn thành được (đích ở lối hầm boss) → mọi map mở theo thứ tự (xong map trước mới mở)
	return index < unlocked_count


func is_level_completed(index: int) -> bool:
	return completed.has(index)


func has_scene(index: int) -> bool:
	return index >= 0 and index < LEVELS.size() and LEVELS[index]["scene"] != "" \
			and ResourceLoader.exists(LEVELS[index]["scene"])


## Đã có tiến trình để "Tiếp tục" chưa (đã vào chơi ít nhất một màn).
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
	SaveManager.set_value("progress", "started", true)
	# vũ khí thưởng của map (lưới an toàn – Quạt / Súng thường đã nhận lúc hạ boss; Búa nhận ở đây)
	if index < LEVELS.size():
		var g := str(LEVELS[index].get("grants", ""))
		if g != "" and not bool(SaveManager.get_value("progress", g, false)):
			SaveManager.set_value("progress", g, true)
	unlock_up_to(index + 1)
	_save_progress()


## Xóa tiến trình (chỉ còn màn 1 mở).
func reset_progress() -> void:
	unlocked_count = 1
	completed = []
	AmberPickup.total = 0
	SaveManager.set_value("progress", "amber", 0)
	GameMaterials.reset_all()
	WeaponSkills.reset_all()
	SaveManager.set_value("progress", "started", false)
	SaveManager.set_value("progress", "weapon_fan", null)
	SaveManager.set_value("progress", "weapon_gun", null)
	SaveManager.set_value("progress", "weapon_hammer", null)
	# Bí kíp Hộ Vệ (Bác Thợ Rèn trao sau khi cứu sóc) – chơi mới thì nhận lại theo cốt truyện
	SaveManager.set_value("progress", "skill_book", null)
	# lời thoại đã xem + mức hồi phục tinh linh (DialogueManager) – chơi lại từ đầu cốt truyện
	SaveManager.clear_section("dialogue")
	SaveManager.clear_section("story")
	# bài dạy cơ chế đã học (MechanicLesson – thổi lửa / ray đẩy bóng ở map Sa mạc)
	SaveManager.clear_section("lessons")
	var dm := get_node_or_null("/root/DialogueManager")
	if dm and dm.has_method("reset"):
		dm.call("reset")
	SaveManager.set_value("progress", "current_weapon", null)
	SaveManager.set_value("progress_chests", "opened", null)
	SaveManager.set_value("resume", "checkpoint", null)
	SaveManager.set_value("progress_world", "cleared_nodes", null)
	SaveManager.set_value("progress_world", "node_states", null)
	_save_progress()


func _load_progress() -> void:
	unlocked_count = clampi(SaveManager.get_value("progress", "unlocked", 1), 1, LEVELS.size())
	completed = SaveManager.get_value("progress", "completed", []).duplicate()
	# save cũ: map đã hoàn thành mà chưa có cờ vũ khí thưởng của map đó → bù cờ
	for i in completed:
		if int(i) >= 0 and int(i) < LEVELS.size():
			var g := str(LEVELS[int(i)].get("grants", ""))
			if g != "" and not bool(SaveManager.get_value("progress", g, false)):
				SaveManager.set_value("progress", g, true)
	AmberPickup.total = int(SaveManager.get_value("progress", "amber", 0))
	GameMaterials.load_saved(SaveManager)
	WeaponSkills.load_saved()


func _save_progress() -> void:
	SaveManager.set_value("progress", "unlocked", unlocked_count)
	SaveManager.set_value("progress", "completed", completed)
	progress_changed.emit()


# --- Menu chính -------------------------------------------------------------

## Chơi mới: xóa tiến trình cũ, mở Bản đồ thế giới (chỉ lưu tiến trình khi vào màn).
func new_game() -> void:
	reset_progress()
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
	SaveManager.set_value("progress", "started", true)
	current_level = index
	direct_launch = false
	var path: String = LEVELS[index]["scene"]
	# checkpoint đã lưu nằm trong scene phụ của map (hang Núi) → vào thẳng scene đó (Level đặt Foxy tại checkpoint)
	var r: Variant = SaveManager.get_value("resume", "checkpoint", null)
	if r is Array and (r as Array).size() >= 2 and (LEVELS[index].get("parts", []) as Array).has(str(r[0])) \
			and ResourceLoader.exists(str(r[0])):
		path = str(r[0])
	_change_scene(path)
	return true


func go_to_title() -> void:
	current_level = -1
	_change_scene(TITLE_SCENE)


## Về Bản đồ thế giới (màn chọn màn).
func go_to_level_select() -> void:
	current_level = -1
	_change_scene(LEVEL_SELECT_SCENE)


func _change_scene(path: String) -> void:
	get_tree().paused = false
	_returning = false
	RegionTravel.clear_kept()   # bỏ các màn đang giữ để đi qua lại bằng Cổng Rễ (map rừng / màn boss)
	get_tree().change_scene_to_file(path)


# --- Khi đổi scene ----------------------------------------------------------

func _on_scene_changed(scene: Node) -> void:
	if not (scene is Level):
		return
	# Mở màn bằng F6 (không qua menu) thì vẫn nhận ra màn nào trong danh sách
	if current_level == -1:
		current_level = _index_of_scene(scene.scene_file_path)
		direct_launch = true
	# màn boss / map rừng đi qua lại bằng Cổng Rễ (RegionTravel) → cùng một màn có thể thành current_scene nhiều lần
	if not scene.level_completed.is_connected(_on_level_completed):
		scene.level_completed.connect(_on_level_completed)
	_ensure_inventory_layer(scene)


func _ensure_inventory_layer(scene: Node) -> void:
	if scene.get_node_or_null("InventoryLayer") != null:
		return
	if not ResourceLoader.exists(INVENTORY_SCENE):
		return
	var packed := load(INVENTORY_SCENE) as PackedScene
	if packed == null:
		return
	var layer := CanvasLayer.new()
	layer.name = "InventoryLayer"
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var inv := packed.instantiate() as Control
	inv.name = "InventoryUI"
	inv.visible = false
	layer.add_child(inv)
	scene.add_child(layer)


func _unhandled_input(event: InputEvent) -> void:
	var scene := get_tree().current_scene
	if not (scene is Level):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_TAB or code == KEY_B:
			var inv := scene.get_node_or_null("InventoryLayer/InventoryUI")
			if inv != null and inv.has_method("toggle"):
				get_viewport().set_input_as_handled()
				inv.call("toggle", AmberPickup.total)


func _on_level_completed() -> void:
	if _returning:
		return
	_returning = true
	complete_level(current_level)
	await get_tree().create_timer(RETURN_DELAY, true).timeout
	if _returning:
		go_to_level_select()


## Map chứa scene `path` (chính map, màn boss hoặc một phần khác của map – `parts`)
func _index_of_scene(path: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i]["scene"] == path or (str(LEVELS[i].get("boss", "")) != "" and LEVELS[i]["boss"] == path):
			return i
		if (LEVELS[i].get("parts", []) as Array).has(path):
			return i
	return -1
