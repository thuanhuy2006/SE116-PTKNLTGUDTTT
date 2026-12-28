@tool
class_name NightDebugStart
extends DebugStart

## CHỈ ĐỂ TEST TRONG EDITOR (map Rừng đêm, cùng kiểu DebugStart của map Đầm lầy): chọn `start_at` trong Inspector (node `DebugStart` ngay đầu cây scene)
## rồi chạy ĐÚNG scene đó bằng F6 → Foxy bắt đầu ở khu đã chọn, mọi thứ phía trước coi như đã làm xong: quái đã hạ, đèn đã thắp, gai / cổng đã mở, lồng và
## rương đã mở, Hổ phách đã nhặt, Bí kíp và chiêu đúng như người chơi thật lúc tới đó. Khu đã chọn trở đi thì còn nguyên.
##   · "Không" = chơi tiếp tiến trình đã lưu trên máy (lồng, đèn, cổng đã mở từ lần chạy trước vẫn mở). · Khu 1 = chơi lại từ đầu (như Chơi mới).
##   · Mỗi lần bấm chạy chỉ áp dụng MỘT lần, lúc mở map lần đầu. Sau đó lưu như thường: qua lại hai nửa, chết rồi vào lại đều giữ nguyên.
##   · Tiến trình khu Rừng đang lưu trên máy bị thay bằng tiến trình của khu đã chọn. Game đã xuất bỏ qua hoàn toàn.
## Node này đứng ĐẦU cây scene: `_ready` của nó phải chạy trước mọi đèn / gai / rương / quái (chúng đọc file lưu trong `_ready`) và sau autoload.
## Dời câu đố / rương sang khu khác thì sửa các bảng dưới đây (không cần dựng lại map). Test: tests/night_debug_start_autotest.gd

const MAP := "res://levels/forest/forest_night.tscn"

## Những thứ làm xong khi qua từng chặng (đường dẫn dưới `Gameplay`, tính cả node con)
const STEPS_1 := [
	["Z0_Start", "Z1_BiaRung"],
	["Fireflies/Cages/Cage01", "Z2_LoiSuong"],
	["Z3_SuoiGay", "Chests/Chest_12_132"],
	["Fireflies/Cages/Cage02", "Z4_ThungLung"],
	["Z5_ThoRen"],
	["Fireflies/Cages/Cage03", "Z6_RungNam", "Chests/Chest_164_146"],
	["Fireflies/Cages/Cage04", "Z7_TramNghi"],
	["Z8_HoTrang", "Z9_CayTrang"],
]
const STEPS_2 := [
	["Fireflies/Cages/Cage01", "Z8_RungGia", "Chests/Chest_151_50"],
	["Fireflies/Cages/Cage02", "Fireflies/Cages/Cage03", "Z10_CongGai"],
]

## [tên hiển thị, chỗ đứng (tên checkpoint / node hoặc toạ độ), số chặng đã xong, checkpoint đã lưu, chiêu Kiếm đã học]
const PART_1 := [
	["1 Bìa rừng – chơi lại từ đầu", "Checkpoint01", 0, "", []],
	["2 Lối sương đầu P1 (chưa mở lồng đom đóm)", Vector3(86, 1.6, 148), 1, "Checkpoint01", []],
	["3 Suối gãy P2", "Checkpoint02", 2, "Checkpoint02", []],
	["4 Thung lũng sương P3", Vector3(34, 1.6, 88.5), 3, "Checkpoint02", []],
	["5 Trại Thợ rèn (chưa nhận Bí kíp)", "Checkpoint03", 4, "Checkpoint03", []],
	["6 Rừng nấm P4", Vector3(101, 1.6, 95), 5, "Checkpoint03", ["e"]],
	["7 Trạm nghỉ trước Bướm đêm", "Checkpoint05", 6, "Checkpoint05", ["e"]],
	["8 Bướm đêm (ngay trước cổng sân)", Vector3(169, 1.6, 71.5), 7, "Checkpoint05", ["e", "hold"]],
	["9 Cây Trăng đã nở (đã hạ Bướm)", Vector3(160, 1.6, 30), 8, "Checkpoint05", ["e", "hold"]],
]
const PART_2 := [
	["7 Đầu nửa sau – lối mòn cánh hoa", "SpawnPoint", 0, "Checkpoint05", ["e", "hold"]],
	["7 Trạm nghỉ trước Rừng già P5", "Checkpoint05", 0, "Checkpoint05", ["e", "hold"]],
	["8 Trạm nghỉ sau Rừng già", "Checkpoint08", 1, "Checkpoint08", ["e", "hold"]],
	["10 Sân Cổng gai cổ P6", "Checkpoint06", 1, "Checkpoint06", ["e", "hold"]],
	["10 Bãi đánh P6", Vector3(54, 1.6, 36.3), 1, "Checkpoint06", ["e", "hold"]],
	["10 Nhánh sương P6", Vector3(60, 1.6, 35), 1, "Checkpoint06", ["e", "hold"]],
	["11 Cổ thụ Mẹ (cổng gai đã mở, trước hốc sang boss)", "Checkpoint07", 2, "Checkpoint07", ["e", "hold"]],
]

## Từ chặng này là đã nhận Bí kíp (qua Trại Thợ rèn)
const BOOK_STEP := 5
## Tổng Hổ phách nửa đầu (gai + rương + viên đặt sẵn + quái rơi) – test tự so với map
const AMBER_1 := 140
const LINES_START := ["forest.arrive", "forest.guide_move", "forest.guide_jump_log", "forest.guide_attack", "forest.guide_dash"]

## Đã mở Rừng đêm lần nào trong lượt chạy này chưa
static var _used := false

## Nửa đầu (1) hay nửa sau (2)
@export var part := 1:
	set(v):
		part = v
		points = PART_2 if v == 2 else PART_1
		notify_property_list_changed()


func _init() -> void:
	points = PART_1


## Danh sách khu lấy từ bảng trong script, không lưu vào scene
func _validate_property(p: Dictionary) -> void:
	super._validate_property(p)
	if p.name == "points":
		p.usage = PROPERTY_USAGE_NONE


func _ready() -> void:
	if Engine.is_editor_hint() or not enabled():
		return
	var lv := get_parent()
	var first := not _used
	_used = true
	# bước qua lối cánh hoa từ nửa kia là ĐI TIẾP, không phải mở map
	if not first or lv == null or lv.has_meta(&"via_portal") or start_at <= 0 or start_at > points.size():
		return
	_prepare(lv)
	_go.call_deferred(lv)


## Ghi file lưu như thể đã chơi tới khu `start_at`
func _prepare(lv: Node) -> void:
	var q: Array = points[start_at - 1]
	Level.reset_map_progress(SaveManager, MAP)
	var nodes: Array = []
	var chests: Array = []
	var amber := 0
	if part == 2:
		_first_half(nodes, chests)
		amber = AMBER_1
	var steps: Array = STEPS_2 if part == 2 else STEPS_1
	for i in int(q[2]):
		for path: String in steps[i]:
			var n := lv.get_node_or_null("Gameplay/" + path)
			if n == null:
				push_warning("NightDebugStart: map không còn 'Gameplay/%s'" % path)
				continue
			amber += _collect(n, nodes, chests)
	SaveManager.set_value("progress_world", "cleared_nodes", (SaveManager.get_value("progress_world", "cleared_nodes", []) as Array) + nodes)
	SaveManager.set_value("progress_chests", "opened", (SaveManager.get_value("progress_chests", "opened", []) as Array) + chests)
	if str(q[3]) != "":
		SaveManager.save_checkpoint(lv.scene_file_path, str(q[3]))
	# lối sương đầu: lồng còn đóng nên Foxy chưa có đàn đom đóm
	var swarm := part == 2 or int(q[2]) >= 2
	SaveManager.set_value(FireflySwarm.SAVE_SECTION, FireflySwarm.SAVE_KEY, true if swarm else null)
	_hero(q, amber)
	_lines(q)


## Bí kíp, chiêu Kiếm, Hổ phách (đã trừ tiền học chiêu)
func _hero(q: Array, amber: int) -> void:
	var learned: Array = q[4]
	for nd: Dictionary in WeaponSkills.nodes(&"Sword"):
		var id := str(nd["id"])
		if id != "basic":
			WeaponSkills.set_owned(&"Sword", id, learned.has(id))
		if learned.has(id):
			amber -= int((nd["cost"] as Dictionary).get("amber", 0))
	GameMaterials.set_count("amber", amber)
	SaveManager.set_value("progress", "skill_book", true if part == 2 or int(q[2]) >= BOOK_STEP else null)


## Hướng dẫn của các khu đã qua coi như đã xem; khu đã chọn trở đi thì nói lại từ đầu
func _lines(q: Array) -> void:
	var step := 99 if part == 2 else int(q[2])
	var seen := {"forest.guide_book": step >= BOOK_STEP, "forest.guide_bee": step >= 6, "forest.mother_tree": false,
		"common.guide_skill": not (q[4] as Array).is_empty()}
	for id: String in LINES_START:
		seen[id] = step >= 1
	for id: String in seen:
		SaveManager.set_value("dialogue", id, true if seen[id] else null)


## Gom khóa lưu của `n` và mọi node con, trả về số Hổ phách nhặt được ở đó
static func _collect(n: Node, nodes: Array, chests: Array) -> int:
	var sum := 0
	if n is TreasureChest:
		chests.append(SaveManager.node_key(n))
		sum += int(n.get("amber"))
	elif n.get_script() != null:
		nodes.append(SaveManager.node_key(n))
		if n is AmberPickup:
			sum += int(n.get("amount"))
		elif n is ShadowBramble:
			sum += int(n.get("amber"))
		elif n is ForestEnemy and n.get("drops_material") and n.get("material_drop") != 0:
			sum += int(GameMaterials.enemy_drop(n)[1])
	for c in n.get_children():
		sum += _collect(c, nodes, chests)
	return sum


## Bắt đầu ở nửa sau: nửa đầu coi như đã xong hết (đi ngược về vẫn thấy hoa nở, cổng mở). Đọc danh sách node từ file scene, không dựng map ra
static func _first_half(nodes: Array, chests: Array) -> void:
	var st := (load(MAP) as PackedScene).get_state()
	var groups: Array = []
	for s: Array in STEPS_1:
		groups.append_array(s)
	for i in st.get_node_count():
		var path := String(st.get_node_path(i)).trim_prefix("./")
		if not groups.any(func(g: String) -> bool: return path == "Gameplay/" + g or path.begins_with("Gameplay/" + g + "/")):
			continue
		var key := "%s::/root/%s/%s" % [MAP, st.get_node_name(0), path]
		if String(st.get_node_name(i)).begins_with("Chest_"):
			chests.append(key)
		else:
			nodes.append(key)


func _go(lv: Node) -> void:
	for i in 2:
		await get_tree().physics_frame
	if not is_instance_valid(lv) or not lv.is_inside_tree():
		return
	var q: Array = points[start_at - 1]
	if start_at > 1 or part == 2:
		load("res://components/debug/debug_warp.gd").call("warp_to", lv, q[1], part == 2 or int(q[2]) >= 2)
	while GameManager.is_loading_open():
		await get_tree().process_frame
	if is_inside_tree():
		get_tree().call_group("hud", "flash_message", "DEBUG – bắt đầu ở: %s" % q[0], 3.0)


## Autotest: map sạch từ đầu, không theo `start_at` đang chọn trong scene. Gọi TRƯỚC khi thêm map vào cây
static func clean(lv: Node) -> void:
	Level.reset_map_progress(SaveManager, MAP)
	SaveManager.set_value(FireflySwarm.SAVE_SECTION, FireflySwarm.SAVE_KEY, null)
	for id: String in LINES_START + ["forest.guide_bee", "forest.mother_tree"]:
		SaveManager.set_value("dialogue", id, null)
	lv.get_node("DebugStart").set("start_at", 0)
