extends Node

## Luồng game (GDD 8.1, 9.6 – GameManager):
##   Menu chính → Bản đồ thế giới (chọn màn) → Gameplay; hoàn thành màn → Bản đồ thế giới.
## - Danh sách 10 màn (GDD 6.2), tiến trình mở khóa / đã hoàn thành (lưu qua SaveManager).
## - HUD KHÔNG nằm ở đây (HUD trong game dùng bản ui/hud/ của nhánh dev).
## - Cài đặt trong lúc chơi: Esc trong màn chơi (Level) mở đúng lớp phủ Cài đặt của menu chính
##   (ui/options/options_screen.tscn) và dừng game tới khi đóng (xem `_open_ingame_options`); cả Đấu trường Vô tận.

signal progress_changed

const TITLE_SCENE := "res://ui/title/title_screen.tscn"
const LEVEL_SELECT_SCENE := "res://ui/level_select/level_select.tscn"
const INVENTORY_SCENE := "res://ui/inventory/inventory_ui.tscn"
const OPTIONS_SCENE := "res://ui/options/options_screen.tscn"
## Lớp vẽ của Cài đặt trong lúc chơi: trên HUD / túi đồ (20) / bảng kỹ năng (70), dưới màn tối ScreenFade (90).
const OPTIONS_LAYER := 80
## Đấu trường Vô tận không phải Level nhưng cũng mở được Cài đặt bằng Esc (= EndlessRunManager.ARENA_SCENE).
const ENDLESS_ARENA_SCENE := "res://levels/endless/endless_arena.tscn"

## Thời gian chờ sau khi về đích rồi mới quay lại Bản đồ thế giới (đọc thông báo hoàn thành).
const RETURN_DELAY := 3.0

## Các map hiện có (mỗi map hiện một ô trên Bản đồ thế giới). Màn boss là scene riêng nhưng THUỘC map (`boss`):
## đánh boss xong mới tính hoàn thành map, mở map kế. `scene` rỗng = map chưa làm (mở khóa rồi vẫn báo "sắp ra mắt").
## `parts`: scene khác cũng thuộc map (hang Núi – đi qua cửa hang bằng RegionTravel; nửa sau Rừng đêm – qua cổng Cây Trăng). Checkpoint
## gần nhất nằm trong scene phụ thì `start_level` vào thẳng scene đó.
## 26/12/2026: map 1 là RỪNG ĐÊM (forest_night) – màn rừng cũ `levels/forest/forest.tscn` không còn trong luồng chơi, chỉ giữ để tham khảo.
const LEVELS: Array[Dictionary] = [
	{"code": "1", "name": "Rừng rậm", "scene": "res://levels/forest/forest_night.tscn", "boss": "res://levels/forest/forest_boss.tscn",
		"parts": ["res://levels/forest/forest_night_2.tscn"],
		"grants": "weapon_fan"},
	{"code": "2", "name": "Sa mạc", "scene": "res://levels/desert/desert.tscn", "boss": "res://levels/desert/pyramid_boss_room.tscn",
		"grants": "weapon_gun"},
	# Đầm lầy chưa có boss: về đích ở miệng mặt tượng (lối hầm boss) là xong map → nhận Búa, mở Núi
	{"code": "3", "name": "Đầm lầy", "scene": "res://levels/swamp/swamp.tscn", "boss": "res://levels/swamp/swamp_boss.tscn", "grants": "weapon_hammer"},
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
## Chế độ chuột trước khi mở Cài đặt trong lúc chơi (trận Rồng khóa chuột giữa màn hình) – trả lại khi đóng.
var _options_mouse_mode := Input.MOUSE_MODE_VISIBLE


## Tài nguyên mọi map đều dùng – nạp 1 lần lúc khởi động và giữ suốt lượt chơi, mỗi lần vào map khỏi nạp lại. Đo 12/2026:
## riêng `foxy_3d.tscn` (script Foxy + các script hiệu ứng nó nạp theo) ~40% thời gian nạp scene của mọi map (máy tính
## 1,4–1,9 s, điện thoại nhiều lần hơn). Bản web không có luồng phụ nên nạp lúc khởi động (màn khởi động của engine).
const COMMON_RESOURCES := [
	"res://entities/player_3d/foxy_3d.tscn",
	"res://entities/enemies/forest/forest_enemy.gd",
	"res://ui/hud/hud_host.gd",
	"res://ui/hud/game_hud.tscn",
	"res://ui/touch/touch_controls.tscn",
]
var _common: Array[Resource] = []
## Thời gian nạp sẵn lúc khởi động (ms) – công cụ đo
var common_load_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()
	if get_tree().get_script() == null:   # không nạp trong autotest (--script)
		var t0 := Time.get_ticks_msec()
		for path: String in COMMON_RESOURCES:
			var r := load(path)
			if r != null:
				_common.append(r)
		common_load_ms = Time.get_ticks_msec() - t0
	# ?fps=1 (web) / -- fps: ô FPS để đo trên máy thật
	var fps_overlay: Script = load("res://components/perf/fps_overlay.gd")
	if fps_overlay.call("wanted"):
		get_tree().root.add_child.call_deferred(fps_overlay.new())
	var touch_trace: Script = load("res://components/perf/touch_trace.gd")
	if touch_trace.call("wanted"):
		get_tree().root.add_child.call_deferred(touch_trace.new())
	# ?bench=<số map>: đo hiệu năng tự động trên máy thật (components/perf/perf_bench.gd)
	var bench_script: Script = load("res://components/perf/perf_bench.gd")
	var bench_map: int = bench_script.call("requested_map")
	if bench_map >= 0:
		var bench: Node = bench_script.new()
		bench.set("map_index", bench_map)
		get_tree().root.add_child.call_deferred(bench)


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
	SaveManager.clear_section("resume")
	SaveManager.clear_section("run")   # save cũ: mốc nguyên liệu đầu lượt chơi (không còn dùng)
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
	if LoadingScreen.is_open():   # đang tải màn khác (bấm 2 lần)
		return false
	SaveManager.set_value("progress", "started", true)
	current_level = index
	direct_launch = false
	var path: String = LEVELS[index]["scene"]
	# checkpoint đã lưu nằm trong scene phụ của map (hang Núi) → vào thẳng scene đó (Level đặt Foxy tại checkpoint)
	var r: Array = SaveManager.checkpoint_of(path)
	if r.size() >= 2 and (LEVELS[index].get("parts", []) as Array).has(str(r[0])) \
			and ResourceLoader.exists(str(r[0])):
		path = str(r[0])
	_change_scene(path, true)
	return true


## Thoát màn chơi hiện tại về Menu chính, đảm bảo lưu tiến trình (Cốt truyện & Chế độ Vô Tận).
func exit_to_title() -> void:
	var scene := get_tree().current_scene
	var erm := get_node_or_null("/root/EndlessRunManager")
	if erm != null and bool(erm.get("is_active")):
		var st := int(erm.get("state"))
		# Chỉ ghi đè save ở pha an toàn; giữa đợt quái / boss giữ bản auto-save trước trận.
		if st == EndlessRunManager.RunState.SELECT_WEAPON or st == EndlessRunManager.RunState.SELECT_AUGMENT \
				or st == EndlessRunManager.RunState.SELECT_ECHO or st == EndlessRunManager.RunState.SHOP:
			erm.call("save_run")
		SaveManager.flush()
		erm.call("leave_run")
	elif scene is Level:
		SaveManager.set_value("progress", "started", true)
		var player := get_tree().get_first_node_in_group("player")
		if player != null and "current_weapon" in player:
			SaveManager.set_value("progress", "current_weapon", String(player.get("current_weapon")))
		SaveManager.flush()
	else:
		SaveManager.flush()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	go_to_title()


func go_to_title() -> void:
	current_level = -1
	_change_scene(TITLE_SCENE)


## Về Bản đồ thế giới (màn chọn màn).
func go_to_level_select() -> void:
	current_level = -1
	_change_scene(LEVEL_SELECT_SCENE)


## `loading`: hiện màn tải (LoadingScreen) và nạp màn chạy nền – dùng khi vào màn chơi; menu thì đổi thẳng.
func _change_scene(path: String, loading := false) -> void:
	get_tree().paused = false
	_returning = false
	RegionTravel.clear_kept()   # bỏ các màn đang giữ để đi qua lại bằng Cổng Rễ (map rừng / màn boss)
	if loading:
		LoadingScreen.change_scene(get_tree(), path)
	else:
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


func _ensure_inventory_layer(scene: Node) -> Control:
	var existing := scene.get_node_or_null("InventoryLayer/InventoryUI") as Control
	if existing != null:
		return existing
	if not ResourceLoader.exists(INVENTORY_SCENE):
		return null
	var packed := load(INVENTORY_SCENE) as PackedScene
	if packed == null:
		return null
	var layer := CanvasLayer.new()
	layer.name = "InventoryLayer"
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.visible = false
	var inv := packed.instantiate() as Control
	inv.name = "InventoryUI"
	inv.visible = false
	layer.add_child(inv)
	scene.add_child(layer)
	if inv.has_signal("closed"):
		inv.connect("closed", func() -> void:
			if is_instance_valid(layer):
				layer.visible = false
		)
	return inv


# --- Cài đặt trong lúc chơi (Esc) ---------------------------------------------

## Lớp phủ Cài đặt của màn chơi (tạo lần đầu cần dùng). Cùng scene với Cài đặt ở menu chính.
func _ingame_options(scene: Node) -> OptionsScreen:
	var existing := scene.get_node_or_null("OptionsLayer/OptionsScreen") as OptionsScreen
	if existing != null:
		return existing
	var packed := load(OPTIONS_SCENE) as PackedScene
	if packed == null:
		return null
	var layer := CanvasLayer.new()
	layer.name = "OptionsLayer"
	layer.layer = OPTIONS_LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var options := packed.instantiate() as OptionsScreen
	options.name = "OptionsScreen"
	options.visible = false
	layer.add_child(options)
	scene.add_child(layer)
	options.closed.connect(_on_ingame_options_closed)
	return options


## Cài đặt trong lúc chơi đang mở?
func is_ingame_options_open() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var options := scene.get_node_or_null("OptionsLayer/OptionsScreen") as Control
	return options != null and options.visible


## Esc trong màn chơi → mở Cài đặt, dừng game. Không mở khi game đang dừng vì thứ khác (khung thoại, cắt cảnh,
## chiêu cuối, túi đồ…), đang chuyển màn hoặc Foxy đã gục (màn đang tối dần về Menu) – trả về false để Esc giữ
## nguyên tác dụng cũ (vd giữ Esc bỏ qua lời thoại).
func _open_ingame_options(scene: Node) -> bool:
	if get_tree().paused or RegionTravel.busy or is_ingame_options_open() or _player_down():
		return false
	var options := _ingame_options(scene)
	if options == null:
		return false
	_options_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	options.open(true)
	return true


func _player_down() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	var health := player.get_node_or_null("Health") if player else null
	return health != null and int(health.get("hp")) <= 0


func _on_ingame_options_closed() -> void:
	get_tree().paused = false
	Input.mouse_mode = _options_mouse_mode


func _unhandled_input(event: InputEvent) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var is_level := scene is Level
	if not is_level and scene.scene_file_path != ENDLESS_ARENA_SCENE:
		return
	# Esc khi Cài đặt đang mở do lớp phủ tự xử lý (đóng) – tới đây chỉ còn Esc lúc đang chơi
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _open_ingame_options(scene):
			get_viewport().set_input_as_handled()
		return
	if not is_level or is_ingame_options_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if (code == KEY_TAB or code == KEY_B) and toggle_inventory():
			get_viewport().set_input_as_handled()


## Mở Cài đặt giữa trận như bấm Esc (nút bánh răng của điều khiển cảm ứng). false nếu không mở được lúc này.
func open_pause_menu() -> bool:
	var scene := get_tree().current_scene
	if scene == null or (not scene is Level and scene.scene_file_path != ENDLESS_ARENA_SCENE):
		return false
	return _open_ingame_options(scene)


func _in_endless_run() -> bool:
	var erm := get_node_or_null("/root/EndlessRunManager")
	return erm != null and bool(erm.get("is_active"))


## Mở / đóng túi đồ như phím Tab / B (nút túi của điều khiển cảm ứng). false nếu màn không có túi đồ.
func toggle_inventory() -> bool:
	var scene := get_tree().current_scene
	if is_ingame_options_open():
		return false
	if scene != null and scene.has_method("request_shop"):      # Đấu trường Vô Tận: nút Túi = quầy thợ rèn
		return bool(scene.call("request_shop"))
	if not scene is Level:
		return false
	if _in_endless_run():      # màn Boss Vô Tận: túi đồ / cây kỹ năng cốt truyện không dùng ở đây
		return false
	var inv := _ensure_inventory_layer(scene)
	if inv == null or not inv.has_method("toggle"):
		return false
	var layer := inv.get_parent() as CanvasLayer
	if layer != null:
		layer.visible = true
	inv.call("toggle", AmberPickup.total)
	if layer != null and not inv.visible:
		layer.visible = false
	return true


## Mở / đóng Cây kỹ năng (tab "skills" trong InventoryUI – phím K hoặc nút HUD). Tránh vỡ khi InventoryLayer nạp lười.
func toggle_skill_tree() -> bool:
	var scene := get_tree().current_scene
	if not scene is Level or is_ingame_options_open() or _in_endless_run():
		return false
	var inv := _ensure_inventory_layer(scene)
	if inv == null:
		return false
	var layer := inv.get_parent() as CanvasLayer
	if inv.visible and str(inv.get("tab")) == "skills":
		inv.call("close")
		return true
	if layer != null:
		layer.visible = true
	inv.call("open_skills")
	if layer != null and not inv.visible:
		layer.visible = false
	return true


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
