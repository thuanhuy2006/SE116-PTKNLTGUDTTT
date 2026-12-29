extends Node

## Luồng game (GDD 8.1, 9.6 – GameManager):
##   Menu chính → Bản đồ thế giới (chọn màn) → Gameplay; hoàn thành màn → Bản đồ thế giới.
## - Danh sách 10 màn (GDD 6.2), tiến trình mở khóa / đã hoàn thành (lưu qua SaveManager).
## - HUD KHÔNG nằm ở đây (HUD trong game dùng bản ui/hud/ của nhánh dev).
## - Cài đặt trong lúc chơi: Esc trong màn chơi (Level) mở đúng lớp phủ Cài đặt của menu chính
##   (ui/options/options_screen.tscn) và dừng game tới khi đóng (xem `_open_ingame_options`); cả Đấu trường Vô tận.

signal progress_changed
signal loading_opened
signal loading_closed

const TITLE_SCENE := "res://ui/title/title_screen.tscn"
const LEVEL_SELECT_SCENE := "res://ui/level_select/level_select.tscn"
const INVENTORY_SCENE := "res://ui/inventory/inventory_ui.tscn"
const OPTIONS_SCENE := "res://ui/options/options_screen.tscn"
const LOADING_SCENE := "res://ui/loading/loading_screen.tscn"
const LOADING_LAYER := 110
const LOADING_LOAD_SHARE := 0.3
const LOADING_FADE_OUT := 0.3
## Lớp vẽ của Cài đặt trong lúc chơi: trên HUD / túi đồ (20) / bảng kỹ năng (70), dưới màn tối ScreenFade (90).
const OPTIONS_LAYER := 80
## Đấu trường Vô tận không phải Level nhưng cũng mở được Cài đặt bằng Esc (= EndlessRunManager.ARENA_SCENE).
const ENDLESS_ARENA_SCENE := "res://levels/endless/endless_arena.tscn"

## Danh mục nguyên liệu và vật phẩm cốt truyện hiển thị trong túi đồ (host sở hữu nội dung – ADR 0006).
const INVENTORY_MATERIALS: Array[Dictionary] = [
	{
		"id": "amber",
		"name": "Hổ Phách Rừng",
		"count": 0,
		"drop_location": "Vị trí rơi: Rừng Rậm · Quái rừng & Rương",
		"effect": "Nguyên liệu kết tinh sinh khí của Rừng Rậm. Rơi từ quái rừng (Thỏ, Ong, Lợn rừng, Sói đêm…) ở bất kỳ map nào và từ rương ở Rừng Rậm. Dùng để nâng cấp kỹ năng vũ khí.",
		"icon_type": "amber",
	},
	{
		"id": "sand_gem",
		"name": "Ngọc Sa Thạch",
		"count": 0,
		"drop_location": "Vị trí rơi: Sa Mạc · Quái sa mạc & Rương",
		"effect": "Viên ngọc xanh ngọc kết lại trong lòng đá cát. Rơi từ quái sa mạc (Bọ hung, Bọ cạp, Golem…) ở bất kỳ map nào và từ rương ở Sa Mạc. Dùng để nâng cấp kỹ năng vũ khí.",
		"icon_type": "crystal",
	},
	{
		"id": "swamp_scale",
		"name": "Vảy Đầm",
		"count": 0,
		"drop_location": "Vị trí rơi: Đầm Lầy · Quái đầm & Rương",
		"effect": "Mảnh vảy ánh rêu cứng như sừng. Rơi từ quái đầm lầy (Đỉa, Ếch phun độc, Cá sấu bùn) ở bất kỳ map nào và từ rương ở Đầm Lầy. Dùng để nâng cấp kỹ năng vũ khí.",
		"icon_type": "scale",
	},
	{
		"id": "fire_stone",
		"name": "Đá Hỏa Tinh",
		"count": 0,
		"drop_location": "Vị trí rơi: Núi Đá · Quái núi & Rương",
		"effect": "Khối đá núi lửa còn ấm, lõi đỏ rực như than hồng. Rơi từ quái núi (Dơi, Tê tê, Golem pha lê…) ở bất kỳ map nào và từ rương ở Núi Đá. Dùng để nâng cấp kỹ năng Búa.",
		"icon_type": "fire_stone",
	},
]

const SKILL_BOOK_ITEM := {
	"id": "skill_book",
	"name": "Bí Kíp Hộ Vệ",
	"count": 1,
	"drop_location": "Nhận từ: Bác Thợ Rèn · Ngã ba, Rừng Rậm",
	"effect": "Cuốn sổ các Hộ Vệ đời trước gửi lại Bác Thợ Rèn, ghi chiêu thức của cả dòng tộc. Bấm K để mở Cây kỹ năng.",
	"icon_type": "book",
}

const SKILL_KIND_LABEL := {
	"basic": "Tấn công thường",
	"hold": "Trọng kích",
	"dash": "Tấn công khi lướt",
	"e": "Chiến kỹ",
	"ult": "Tuyệt kỹ",
}

const SKILL_MAT_ORDER: Array[String] = ["amber", "sand_gem", "swamp_scale", "fire_stone"]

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
## Trạng thái host cho InventoryUI & SkillTreePage thụ động (ADR 0006).
var _inv_ui: InventoryUI
var _inv_layer: CanvasLayer
var _inv_did_pause := false
var _inv_skill_weapon: StringName = &"Sword"
var _inv_skill_selected: String = "basic"
var inv_animate_transitions := true
var inv_force_animate_in_headless := false

## Trạng thái host màn tải thụ động (ADR 0006): nạp chạy nền, làm mượt tiến độ và chặn đầu vào.
var loading_trace: Array = []
var _loading_layer: _LoadingHostLayer
var _loading_ui: LoadingScreen
var _loading_hold := 0
var _loading_target := 0.0
var _loading_shown := 0.0
var _loading_closing := false
var _loading_full_t := 0.0
var _loading_fading := false
var _loading_tween: Tween
var _loading_vp_bound := false
var _region_loading_backdrops: Dictionary = {}


class _LoadingHostLayer extends CanvasLayer:
	var screen: LoadingScreen

	func _input(_event: InputEvent) -> void:
		if visible and screen != null and is_instance_valid(screen) and screen.get_fade_alpha() > 0.01:
			get_viewport().set_input_as_handled()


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


func _process(delta: float) -> void:
	_tick_loading(delta)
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
	if is_loading_open():   # đang tải màn khác (bấm 2 lần)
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
	_inv_did_pause = false
	_returning = false
	RegionTravel.clear_kept()   # bỏ các màn đang giữ để đi qua lại bằng Cổng Rễ (map rừng / màn boss)
	if loading:
		change_scene_with_loading(path)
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


func _ensure_inventory_layer(scene: Node) -> InventoryUI:
	var existing := scene.get_node_or_null("InventoryLayer/InventoryUI") as InventoryUI
	if existing != null:
		bind_inventory(existing, existing.get_parent() as CanvasLayer)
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
	var inv := packed.instantiate() as InventoryUI
	inv.name = "InventoryUI"
	inv.visible = false
	layer.add_child(inv)
	scene.add_child(layer)
	bind_inventory(inv, layer)
	return inv


## Nối toàn bộ nút tương tác nội tại của InventoryUI và SkillTreePage vào host (idempotent).
func bind_inventory(inv: InventoryUI, layer: CanvasLayer = null) -> void:
	if inv == null:
		return
	_inv_ui = inv
	_inv_layer = layer if layer != null else (inv.get_parent() as CanvasLayer)
	if _inv_layer != null:
		_inv_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_inv_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_inventory_viewport):
		vp.size_changed.connect(_sync_inventory_viewport)
	_sync_inventory_viewport()

	var slots := _inv_ui.get_slots()
	for i in slots.size():
		var slot := slots[i]
		var cb := _on_inventory_slot_pressed.bind(i)
		if slot != null and not slot.pressed.is_connected(cb):
			slot.pressed.connect(cb)

	var close_btn := _inv_ui.get_close_button()
	if close_btn != null and not close_btn.pressed.is_connected(close_inventory):
		close_btn.pressed.connect(close_inventory)

	for tab_id: String in [InventoryUI.TAB_ITEMS, InventoryUI.TAB_SKILLS]:
		var tb := _inv_ui.get_tab_button(tab_id)
		var tab_cb := _on_inventory_tab_pressed.bind(tab_id)
		if tb != null and not tb.pressed.is_connected(tab_cb):
			tb.pressed.connect(tab_cb)

	var page := _inv_ui.get_skill_page()
	if page != null:
		if page.close_button != null and not page.close_button.pressed.is_connected(close_inventory):
			page.close_button.pressed.connect(close_inventory)
		if page.unlock_button != null and not page.unlock_button.pressed.is_connected(_on_skill_unlock_pressed):
			page.unlock_button.pressed.connect(_on_skill_unlock_pressed)
		var wtabs := page.get_weapon_tabs()
		for w: StringName in wtabs:
			var wb := wtabs[w] as Button
			var wcb := select_skill_weapon.bind(w)
			if wb != null and not wb.pressed.is_connected(wcb):
				wb.pressed.connect(wcb)
		var nodes := page.get_node_buttons()
		for id: String in nodes:
			var nb := nodes[id] as Button
			var ncb := select_skill_node.bind(id)
			if nb != null and not nb.pressed.is_connected(ncb):
				nb.pressed.connect(ncb)


func _sync_inventory_viewport() -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	var vp := _inv_ui.get_viewport() if _inv_ui.is_inside_tree() else get_viewport()
	if vp != null:
		_inv_ui.apply_viewport_size(vp.get_visible_rect().size)


func _touch_words(text: String) -> String:
	var dm := get_node_or_null("/root/DialogueManager")
	return str(dm.call("touch_text", text)) if dm != null else text


func _inv_should_animate() -> bool:
	return inv_animate_transitions and (DisplayServer.get_name() != "headless" or inv_force_animate_in_headless)


func _acquire_inventory_pause() -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui) or not _inv_ui.is_inside_tree():
		return
	if get_tree().current_scene == _inv_ui:
		return
	if not get_tree().paused:
		get_tree().paused = true
		_inv_did_pause = true


func _release_inventory_pause() -> void:
	if _inv_ui != null and is_instance_valid(_inv_ui) and _inv_ui.is_book_open():
		return
	if _inv_did_pause and is_inside_tree():
		get_tree().paused = false
	_inv_did_pause = false


func _on_inventory_hide_finished() -> void:
	if _inv_layer != null and is_instance_valid(_inv_layer):
		_inv_layer.visible = false
	# Nhả pause ở cuối khung để cú click nút X không lọt xuống Foxy3D.
	_release_inventory_pause.call_deferred()


func _on_inventory_slot_pressed(index: int) -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	_inv_ui.select_slot(index)


func _on_inventory_tab_pressed(tab_id: String) -> void:
	set_inventory_tab(tab_id)


func sync_inventory_state(amber_override: int = -1) -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	var live_amber := amber_override
	if live_amber < 0:
		live_amber = int(SaveManager.get_value("progress", "amber", -1))
	var have: Array[Dictionary] = []
	for item in INVENTORY_MATERIALS:
		var entry := item.duplicate()
		var id := String(entry["id"])
		if id == GameMaterials.AMBER:
			entry["count"] = maxi(live_amber, 0) if live_amber >= 0 else GameMaterials.count(id)
		else:
			entry["count"] = GameMaterials.count(id)
		entry["effect"] = _touch_words(String(entry["effect"]))
		if int(entry["count"]) > 0:
			have.append(entry)
	if SaveManager.get_value("progress", "skill_book", false) == true:
		var book := SKILL_BOOK_ITEM.duplicate()
		book["effect"] = _touch_words(String(book["effect"]))
		have.append(book)
	_inv_ui.set_materials(have)
	_inv_ui.set_footer_hint(_touch_words("[Chuột trái] Chọn vật phẩm   •   [B] Đóng túi"))


func sync_skill_tree_state() -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	var page := _inv_ui.get_skill_page()
	if page == null:
		return
	var counts := {}
	var tooltips := {}
	for k: String in SKILL_MAT_ORDER:
		counts[k] = GameMaterials.count(k)
		tooltips[k] = GameMaterials.display_name(k)
	page.set_material_counts(counts, tooltips)

	var tab_states := {}
	var wtabs := page.get_weapon_tabs()
	for w: StringName in WeaponSkills.WEAPONS:
		var locked := not WeaponSkills.has_weapon(w)
		tab_states[w] = {
			"locked": locked,
			"glow": SkillIcons.glow_color(w),
			"tooltip": WeaponSkills.locked_text(w) if locked else "",
		}
		var wb := wtabs.get(w) as Button
		if wb != null:
			wb.disabled = locked
	page.set_weapon_tabs_state(_inv_skill_weapon, tab_states)

	var avail := WeaponSkills.tree_available()
	page.set_tree_available(avail, "Cây kỹ năng còn bị phong ấn.\nNhận Bí kíp Hộ Vệ từ Bác Thợ Rèn (Ngã ba, Rừng Rậm) để mở.")
	page.set_hint_text(_touch_words("[Chuột trái] Chọn kỹ năng   •   [K] Đóng"))
	if not avail:
		return

	var glow := SkillIcons.glow_color(_inv_skill_weapon)
	var node_states := {}
	for nd in WeaponSkills.nodes(_inv_skill_weapon):
		var id := String(nd["id"])
		node_states[id] = {
			"owned": WeaponSkills.owned(_inv_skill_weapon, id),
			"reachable": WeaponSkills.reqs_met(_inv_skill_weapon, id),
			"affordable": WeaponSkills.can_afford(_inv_skill_weapon, id),
			"icon": WeaponSkills.icon_texture(_inv_skill_weapon, id),
			"name": String(nd["name"]),
			"kind": String(SKILL_KIND_LABEL.get(id, "")),
		}
	page.set_tree_state(node_states, _inv_skill_selected, glow)

	var cur := WeaponSkills.node(_inv_skill_weapon, _inv_skill_selected)
	if cur.is_empty():
		return
	var is_owned := WeaponSkills.owned(_inv_skill_weapon, _inv_skill_selected)
	var lines: Array[String] = []
	if _inv_skill_selected == "basic":
		lines.append("[color=#3E6B2E]Kỹ năng gốc – có sẵn[/color]")
	elif is_owned:
		lines.append("[color=#3E6B2E]Đã học[/color]")
	else:
		var cost: Dictionary = cur["cost"]
		for k in cost:
			var have_n := GameMaterials.count(str(k))
			var col := "#3E6B2E" if have_n >= int(cost[k]) else "#A3321F"
			lines.append("Cần [color=%s]%s %d / %d[/color]" % [col, GameMaterials.display_name(str(k)), have_n, int(cost[k])])
		if not WeaponSkills.reqs_met(_inv_skill_weapon, _inv_skill_selected):
			lines.append("[color=#A3321F]%s[/color]" % str(WeaponSkills.check(_inv_skill_weapon, _inv_skill_selected)[1]))
	var learned := is_owned or _inv_skill_selected == "basic"
	var can_unlock := bool(WeaponSkills.check(_inv_skill_weapon, _inv_skill_selected)[0])
	page.set_detail_state({
		"available": true,
		"owned": is_owned,
		"reachable": WeaponSkills.reqs_met(_inv_skill_weapon, _inv_skill_selected),
		"affordable": WeaponSkills.can_afford(_inv_skill_weapon, _inv_skill_selected),
		"glow": glow,
		"icon": WeaponSkills.icon_texture(_inv_skill_weapon, _inv_skill_selected),
		"name": String(cur["name"]),
		"kind": String(SKILL_KIND_LABEL.get(_inv_skill_selected, "")),
		"desc": String(cur["desc"]),
		"cost_bbcode": "[center]%s[/center]" % "\n".join(lines),
		"cost_lines": lines.size(),
		"learned": learned,
		"unlock_text": "Mở khóa",
	})
	if page.unlock_button != null:
		page.unlock_button.disabled = not can_unlock


func _default_skill_weapon() -> StringName:
	var w: StringName = &"Sword"
	var foxy := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if foxy != null and "current_weapon" in foxy:
		w = StringName(foxy.get("current_weapon"))
	return w if WeaponSkills.has_weapon(w) else &"Sword"


func open_inventory(tab_id: String = InventoryUI.TAB_ITEMS, amber_override: int = -1) -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	if _inv_layer != null and is_instance_valid(_inv_layer):
		_inv_layer.visible = true
	sync_inventory_state(amber_override)
	_inv_ui.set_tab(tab_id)
	if tab_id == InventoryUI.TAB_SKILLS:
		_inv_skill_weapon = _default_skill_weapon()
		_inv_skill_selected = "basic"
		sync_skill_tree_state()
	_acquire_inventory_pause()
	_sync_inventory_viewport()
	_inv_ui.show_book(_inv_should_animate())


func close_inventory() -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	if not _inv_ui.visible and not _inv_ui.is_book_open():
		return
	_inv_ui.hide_book(_inv_should_animate(), _on_inventory_hide_finished)


func set_inventory_tab(tab_id: String) -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui):
		return
	if tab_id == _inv_ui.tab and _inv_ui.is_inside_tree():
		return
	if tab_id == InventoryUI.TAB_SKILLS:
		_inv_ui.set_tab(tab_id)
		_inv_skill_weapon = _default_skill_weapon()
		_inv_skill_selected = "basic"
		sync_skill_tree_state()
	else:
		sync_inventory_state()
		_inv_ui.set_tab(tab_id)
	Sfx.play(&"ui_click", -5.0, 0.04)


func select_skill_weapon(w: StringName) -> void:
	if not WeaponSkills.has_weapon(w):
		return
	_inv_skill_weapon = w
	_inv_skill_selected = "basic"
	sync_skill_tree_state()


func select_skill_node(id: String) -> void:
	_inv_skill_selected = id
	Sfx.play(&"ui_click", -6.0, 0.04)
	sync_skill_tree_state()


func _on_skill_unlock_pressed() -> void:
	if not WeaponSkills.unlock(_inv_skill_weapon, _inv_skill_selected):
		Sfx.play(&"ui_click", -8.0, 0.02, 0.7)
		return
	Sfx.play(&"ult_ready", -4.0, 0.0, 1.2)
	var page := _inv_ui.get_skill_page() if (_inv_ui != null and is_instance_valid(_inv_ui)) else null
	if page != null:
		page.flash_unlocked(_inv_skill_selected)
	sync_skill_tree_state()
	sync_inventory_state()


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


func _input(event: InputEvent) -> void:
	if _inv_ui == null or not is_instance_valid(_inv_ui) or not _inv_ui.visible or not _inv_ui.is_book_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_TAB or code == KEY_B or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_inventory()
		elif code == KEY_K:
			get_viewport().set_input_as_handled()
			if _inv_ui.tab == InventoryUI.TAB_SKILLS:
				close_inventory()
			else:
				set_inventory_tab(InventoryUI.TAB_SKILLS)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_inventory()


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
	if inv == null:
		return false
	Sfx.play(&"ui_click", -4.0, 0.04)
	if inv.visible and inv.is_book_open():
		close_inventory()
	else:
		open_inventory(InventoryUI.TAB_ITEMS, AmberPickup.total)
	return true


## Mở / đóng Cây kỹ năng (tab "skills" trong InventoryUI – phím K hoặc nút HUD). Tránh vỡ khi InventoryLayer nạp lười.
func toggle_skill_tree() -> bool:
	var scene := get_tree().current_scene
	if not scene is Level or is_ingame_options_open() or _in_endless_run():
		return false
	var inv := _ensure_inventory_layer(scene)
	if inv == null:
		return false
	if inv.visible and inv.is_book_open() and inv.tab == InventoryUI.TAB_SKILLS:
		close_inventory()
		return true
	open_inventory(InventoryUI.TAB_SKILLS, AmberPickup.total)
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


# --- Host màn tải (LoadingScreen) --------------------------------------------

func loading_mark(label: String) -> void:
	loading_trace.append([Time.get_ticks_msec(), label])


func is_loading_open() -> bool:
	return current_loading_screen() != null


func current_loading_screen() -> LoadingScreen:
	if _loading_layer != null and is_instance_valid(_loading_layer) and not _loading_layer.is_queued_for_deletion() \
			and _loading_ui != null and is_instance_valid(_loading_ui):
		return _loading_ui
	return null


func loading_hold_count() -> int:
	return _loading_hold


func loading_progress() -> float:
	return _loading_target


## Đăng ký tranh nền màn tải riêng cho từng vùng (ví dụ "desert", "swamp", "mountain").
func set_region_loading_backdrop(region_key: String, tex: Texture2D) -> void:
	if region_key == "":
		return
	if tex == null:
		_region_loading_backdrops.erase(region_key)
	else:
		_region_loading_backdrops[region_key] = tex


func loading_backdrop_for_scene(scene_path: String) -> Texture2D:
	if scene_path.begins_with("res://levels/"):
		var region := scene_path.trim_prefix("res://levels/").get_slice("/", 0)
		if _region_loading_backdrops.has(region):
			return _region_loading_backdrops[region] as Texture2D
	return null


func _sync_loading_viewport() -> void:
	if _loading_ui == null or not is_instance_valid(_loading_ui):
		return
	var vp := get_viewport()
	if vp != null:
		_loading_ui.apply_viewport_size(vp.get_visible_rect().size)


## Mở (hoặc giữ thêm) màn tải thụ động ở cuối /root để chặn input trước menu/level.
func open_loading(fade := 0.3, target_scene_path := "") -> LoadingScreen:
	var ls := current_loading_screen()
	if ls == null:
		_loading_target = 0.0
		_loading_shown = 0.0
		_loading_closing = false
		_loading_full_t = 0.0
		_loading_fading = false
		var packed := load(LOADING_SCENE) as PackedScene
		ls = packed.instantiate() as LoadingScreen
		_loading_ui = ls
		_loading_layer = _LoadingHostLayer.new()
		_loading_layer.name = "LoadingScreen"
		_loading_layer.layer = LOADING_LAYER
		_loading_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		_loading_layer.screen = ls
		_loading_layer.add_child(ls)
		get_tree().root.add_child(_loading_layer)
		get_tree().root.move_child(_loading_layer, -1)
		ls.set_fade_alpha(0.0)
		ls.set_progress(0.0)
		var vp := get_viewport()
		if vp != null and not _loading_vp_bound:
			_loading_vp_bound = true
			vp.size_changed.connect(_sync_loading_viewport)
		_sync_loading_viewport()
		ls.set_backdrop_texture(loading_backdrop_for_scene(target_scene_path))
	else:
		get_tree().root.move_child(_loading_layer, -1)
		var custom_bg := loading_backdrop_for_scene(target_scene_path)
		if custom_bg != null:
			ls.set_backdrop_texture(custom_bg)
	_loading_hold += 1
	_show_loading(fade)
	return ls


func _show_loading(fade: float) -> void:
	_loading_closing = false
	_loading_full_t = 0.0
	if _loading_tween != null and _loading_tween.is_valid():
		_loading_tween.kill()
	_loading_fading = false
	if _loading_layer != null:
		_loading_layer.visible = true
	if _loading_ui == null:
		loading_opened.emit()
		return
	var alpha := _loading_ui.get_fade_alpha()
	if fade <= 0.0 or alpha >= 0.999:
		_loading_ui.set_fade_alpha(1.0)
		loading_opened.emit()
		return
	_loading_fading = true
	_loading_tween = create_tween().set_ignore_time_scale(true)
	_loading_tween.tween_method(_loading_ui.set_fade_alpha, alpha, 1.0, fade * (1.0 - alpha))
	_loading_tween.finished.connect(func() -> void:
		_loading_fading = false
		loading_opened.emit())


func wait_loading_opened() -> void:
	if _loading_fading:
		await loading_opened
	await get_tree().process_frame
	await get_tree().process_frame


func report_loading(t: float) -> void:
	_loading_target = maxf(_loading_target, clampf(t, 0.0, 1.0))


func release_loading() -> void:
	_loading_hold = maxi(_loading_hold - 1, 0)
	if _loading_hold == 0:
		_loading_closing = true
		_loading_full_t = 0.0


func can_load_in_background() -> bool:
	var tree := get_tree()
	if OS.has_feature("web") and (OS.has_feature("nothreads") or not OS.has_feature("threads")):
		return false
	return tree.get_script() == null or tree.has_meta("loading_test")


func load_packed_with_loading(path: String, lo: float, hi: float) -> PackedScene:
	if ResourceLoader.has_cached(path) or not can_load_in_background():
		var res := load(path) as PackedScene
		report_loading(hi)
		return res
	var err := ResourceLoader.load_threaded_request(path, "PackedScene")
	if err != OK:
		var res := load(path) as PackedScene
		report_loading(hi)
		return res
	var arr := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, arr)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if arr.size() > 0:
				report_loading(lerpf(lo, hi, float(arr[0])))
			await get_tree().process_frame
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			report_loading(hi)
			return ResourceLoader.load_threaded_get(path) as PackedScene
		push_error("GameManager: không nạp được %s (trạng thái %d)" % [path, st])
		return null
	return null


func change_scene_with_loading(path: String) -> void:
	loading_trace.clear()
	loading_mark("bắt đầu")
	open_loading(0.15, path)
	await wait_loading_opened()
	loading_mark("màn tải hiện")
	var packed := await load_packed_with_loading(path, 0.0, LOADING_LOAD_SHARE)
	loading_mark("nạp scene")
	var tree := get_tree()
	if packed == null:
		release_loading()
		tree.change_scene_to_file(path)
		return
	if tree.change_scene_to_packed(packed) != OK:
		push_error("GameManager: không đổi được sang %s" % path)
		release_loading()
		return
	loading_mark("tạo node")
	await tree.scene_changed
	loading_mark("vào cây")
	await tree.process_frame
	release_loading()


func _tick_loading(delta: float) -> void:
	var ls := current_loading_screen()
	if ls == null:
		return
	var dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	if _loading_closing:
		_loading_target = 1.0
	var gap := _loading_target - _loading_shown
	if gap > 0.0:
		var speed := gap * (10.0 if _loading_closing else 3.0) + (1.5 if _loading_closing else 0.08)
		_loading_shown = minf(_loading_shown + speed * dt, _loading_target)
	ls.set_progress(_loading_shown)
	ls.advance_visuals(dt)
	if _loading_closing and not _loading_fading and _loading_shown >= 0.999:
		_loading_full_t += dt
		if _loading_full_t >= 0.05:
			_close_loading()


func _close_loading() -> void:
	if _loading_ui == null or not is_instance_valid(_loading_ui):
		_loading_fading = false
		return
	_loading_fading = true
	if _loading_tween != null and _loading_tween.is_valid():
		_loading_tween.kill()
	_loading_tween = create_tween().set_ignore_time_scale(true)
	_loading_tween.tween_method(_loading_ui.set_fade_alpha, _loading_ui.get_fade_alpha(), 0.0, LOADING_FADE_OUT)
	_loading_tween.finished.connect(func() -> void:
		_loading_fading = false
		if _loading_hold > 0:
			_show_loading(0.0)
			return
		loading_mark("màn tải đóng")
		var old_layer := _loading_layer
		_loading_layer = null
		_loading_ui = null
		_loading_target = 0.0
		_loading_shown = 0.0
		_loading_closing = false
		_loading_full_t = 0.0
		loading_closed.emit()
		if old_layer != null and is_instance_valid(old_layer):
			old_layer.queue_free())
